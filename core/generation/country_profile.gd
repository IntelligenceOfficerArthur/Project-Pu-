class_name CountryProfile
extends RefCounted
## What makes a country easy or hard to serve: its strengths and weaknesses
## (data/country_traits.json), read from its situation at the start and its history.
## The player sees them when choosing a country; once chosen, their effects
## are applied to the session (GameSession.profile).
##
## Effects:
##   money, trust               added at the start
##   red_tape                   warrants per month, more or fewer
##   officers                   intelligence officers added or removed (man-hours)
##   army_grievance             added to the grievance of generals and security chiefs
##   plant_mult, recruit_mult   hostile services plant false leads / recruit officials
##                              more or less often
##   unrest_mult                minority unrest events, more or less often
##   enemy_activity             an old enemy next door (border incidents, sabotage)

const RICH_POPULATION := 90.0
const POOR_POPULATION := 30.0
const MULT_KEYS := ["plant_mult", "recruit_mult", "unrest_mult"]


## The traits of a country, strengths first.
static func traits_for(c: Country, world: World, data: DataRegistry) -> Array[String]:
	var history := world.history
	var p: Dictionary = history.polity(c.history_id) if history != null and c.history_id != "" else {}
	var ids: Array[String] = []
	var dictatorship := c.regime_type in ["military_junta", "personalist_dictatorship", "one_party_state", "monarchy"]
	var democracy := c.regime_type in ["established_democracy", "fragile_democracy"]
	var coups := 0
	var revolutions_since_1946 := 0
	if not p.is_empty():
		coups = Array(p["coup_years"]).size()
		revolutions_since_1946 = Array(p["revolutions"]).filter(func(y: Variant) -> bool: return int(y) >= 1946).size()
	# Strengths.
	if c.population_millions >= RICH_POPULATION:
		ids.append("generous_treasury")
	if c.is_superpower:
		ids.append("great_power")
	elif c.bloc in ["western", "eastern"]:
		ids.append("superpower_patron")
	if dictatorship:
		ids.append("few_questions")
	if not p.is_empty() and int(p["founded"]) <= 1800 and int(p["independence_year"]) == 0:
		ids.append("old_institutions")
	if not p.is_empty() and coups == 0 and revolutions_since_1946 == 0:
		ids.append("loyal_army")
	if c.regime_type == "established_democracy" or c.stability >= 65:
		ids.append("government_confidence")
	if c.bloc == "non_aligned":
		ids.append("courted_by_both")
	var minorities := minority_provinces(c, world)
	if history != null and minorities.is_empty():
		ids.append("one_people")
	# Weaknesses.
	if coups > 0:
		ids.append("coup_tradition")
	if minorities.any(func(r: int) -> bool: return float(history.provinces[r]["oppression"]) >= 30.0):
		ids.append("restless_minorities")
	if not p.is_empty() and int(p["independence_year"]) >= 1945:
		ids.append("young_state")
	if democracy:
		ids.append("watchful_parliament")
	if c.population_millions <= POOR_POPULATION:
		ids.append("thin_budget")
	if c.is_superpower:
		ids.append("everyones_target")
	elif c.bloc in ["western", "eastern"] and _borders_other_camp(c, world):
		ids.append("front_line")
	if c.stability < 40:
		ids.append("shaky_government")
	if old_enemy(c, world) != "":
		ids.append("old_enemy")
	if not p.is_empty() and str(p.get("twin", "")) != "":
		ids.append("divided_nation")
	return ids.filter(func(id: String) -> bool: return not data.get_entry("country_traits", id).is_empty())


## Provinces of c whose people is not the state's own.
static func minority_provinces(c: Country, world: World) -> Array[int]:
	var result: Array[int] = []
	var history := world.history
	if history == null or c.history_id == "":
		return result
	var own := str(history.polity(c.history_id).get("people", ""))
	for r in c.map_indices:
		if history.provinces.has(r) and str(history.provinces[r]["people"]) != own:
			result.append(r)
	return result


## Countries whose provinces touch c's (needs the history's map of provinces).
static func neighbours(c: Country, world: World) -> Array[Country]:
	var result: Array[Country] = []
	var map := world.map
	if map == null and world.history != null:
		map = MapData.load_from()
		world.map = map
	if map == null:
		return result
	var owner := {}
	for other: Country in world.countries.values():
		for r in other.map_indices:
			owner[r] = other
	for r in c.map_indices:
		for n in map.region(r).get("neighbours", []):
			var other: Country = owner.get(int(n))
			if other != null and other != c and not result.has(other):
				result.append(other)
	return result


static func _borders_other_camp(c: Country, world: World) -> bool:
	var other_bloc := "eastern" if c.bloc == "western" else "western"
	for n in neighbours(c, world):
		if n.bloc == other_bloc:
			return true
	return false


## A neighbouring country c has fought since 1900, or "".
static func old_enemy(c: Country, world: World) -> String:
	var history := world.history
	if history == null or c.history_id == "":
		return ""
	for n in neighbours(c, world):
		for e in history.events_of(c.history_id):
			if int(e["year"]) >= 1900 and str(e["kind"]) in ["war", "conquest", "annexation"] and e["polities"].has(n.history_id):
				return n.id
	return ""


## The combined effects of a list of traits.
static func effects_of(ids: Array, data: DataRegistry) -> Dictionary:
	var mods := {}
	for id in ids:
		var effects: Dictionary = data.get_entry("country_traits", str(id)).get("effects", {})
		for key in effects:
			if MULT_KEYS.has(key):
				mods[key] = float(mods.get(key, 1.0)) * float(effects[key])
			else:
				mods[key] = float(mods.get(key, 0.0)) + float(effects[key])
	return mods


## Gives the session its home country's profile and applies the starting effects.
static func apply(session: GameSession, data: DataRegistry) -> void:
	var world := session.world
	var home := world.home_country()
	var ids := traits_for(home, world, data)
	var mods := effects_of(ids, data)
	session.profile = {"traits": ids, "mods": mods, "enemy_id": old_enemy(home, world)}
	var service := session.service
	service.money = maxi(service.money + int(mods.get("money", 0)) * ServiceState.MONEY_SCALE, 50)
	service.trust = clampi(service.trust + int(mods.get("trust", 0)), 20, 90)
	var officers := int(mods.get("officers", 0))
	for g: Group in world.groups_in(home.id):
		if g.type_id != "intelligence_officers":
			continue
		var names := NameGenerator.new(session.rng)
		var culture := data.get_entry("cultures", home.culture_id)
		for i in maxi(officers, 0):
			g.member_names.append("Officer " + names.person_name(culture, "male"))
		for i in maxi(-officers, 0):
			if g.member_names.size() > 2:
				g.member_names.pop_back()


## A one-page dossier on a country the player may choose to serve.
static func dossier(c: Country, world: World, data: DataRegistry) -> Dictionary:
	var history := world.history
	var p: Dictionary = history.polity(c.history_id) if history != null else {}
	var regime := data.get_entry("regime_types", c.regime_type)
	var lines: Array[String] = [
		"[b]Capital:[/b] %s" % c.capital,
		"[b]Government:[/b] %s" % regime.get("name", c.regime_type),
		"[b]Alignment:[/b] %s" % data.get_entry("blocs", c.bloc).get("name", c.bloc),
		"[b]Population:[/b] about %d million" % maxi(1, roundi(c.population_millions)),
	]
	if not p.is_empty() and not p["ruler"].is_empty():
		lines.append("[b]Head of state:[/b] %s %s" % [p["ruler"]["title"], p["ruler"]["name"]])
	lines.append("")
	var ids := traits_for(c, world, data)
	for kind in ["strength", "weakness"]:
		lines.append("[b]%s[/b]" % ("STRENGTHS" if kind == "strength" else "WEAKNESSES"))
		var any := false
		for id in ids:
			var t := data.get_entry("country_traits", id)
			if t["kind"] == kind:
				lines.append("- [b]%s.[/b] %s" % [t["name"], t["text"]])
				any = true
		if not any:
			lines.append("- None of note.")
		lines.append("")
	if not p.is_empty():
		var origin: String = "An old state, already in the records of %d." % History.START_YEAR if int(p["founded"]) <= History.START_YEAR \
				else "A state since %d." % int(p["founded"])
		lines.append("[b]BACKGROUND[/b]")
		lines.append(origin)
		if str(p["colonial_master"]) != "":
			lines.append("Formerly ruled by %s; independent since %d." % [p["colonial_master"], int(p["independence_year"])])
		var coups: Array = Array(p["coup_years"])
		if not coups.is_empty():
			lines.append("Coups d'état: %s." % ", ".join(coups.map(func(y: Variant) -> String: return str(int(y)))))
	return {
		"classification": "SECRET",
		"file": "APPOINTMENT",
		"date": "January %d" % GameSession.START_YEAR,
		"title": c.name,
		"subject": "The post of Director of the intelligence service",
		"body": "\n".join(lines),
		"signature": "Office of the Head of Government",
	}
