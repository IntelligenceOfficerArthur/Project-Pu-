class_name WorldGenerator
extends RefCounted
## Generates the world for a new run: the home country, two superpowers, other
## countries, their leaders, the player, and the groups (data/groups.json): each
## group is one named commander plus background member names.
##
## Geography comes from the fixed world map (MapData): each country is placed
## in one map region. The two largest regions that do not border each other
## become the superpowers; the home country is a mid-sized region. Without a
## map, countries are generated without geography. See GDD section 3.
##
## Cultures (data/cultures.json) give names their flavour. With a map, each
## continent gets a main and a second culture, so neighbours sound alike.
## A country's bloc follows its culture's bloc_weights (Western-sounding
## countries mostly join the Western bloc). The superpowers always have a
## culture of their own bloc's group.

const DEFAULT_COUNTRY_COUNT := 12   ## including home country and superpowers
## How many countries the player can choose from at the start.
const HOME_CANDIDATES := 4
const MAX_NAME_ATTEMPTS := 30

var rng: GameRandom
var data: DataRegistry
var names: NameGenerator
var characters: CharacterGenerator


func _init(p_rng: GameRandom, p_data: DataRegistry) -> void:
	rng = p_rng
	data = p_data
	names = NameGenerator.new(p_rng)
	characters = CharacterGenerator.new(p_rng, p_data)


## home_history_id: the history polity the player chose to serve (see
## home_candidates); "" = the first candidate.
func generate(year: int, country_count: int = DEFAULT_COUNTRY_COUNT, map: MapData = null, history: History = null,
		home_history_id: String = "") -> World:
	if history != null and map != null:
		return _generate_from_history(year, map, history, home_history_id)
	var slots: Array[int] = []
	var slot_cultures: Array[String] = []
	if map != null:
		slots = _plan_slots(map)
		slot_cultures = _plan_cultures(map, slots)
		country_count = slots.size()
	assert(country_count >= 3, "need at least the home country and two superpowers")
	var world := World.new()
	var used_names := {}

	var home := _make_country(world, used_names, "", "", _slot_culture(slot_cultures, 0))
	home.detail = Country.Detail.FULL
	world.home_country_id = home.id

	var superpowers: Array[Country] = []
	for bloc in data.get_all("blocs"):
		if bloc.has("superpower_regime"):
			superpowers.append(_make_superpower(world, used_names, bloc))

	while world.countries.size() < country_count:
		_make_country(world, used_names, "", "", _slot_culture(slot_cultures, world.countries.size()))

	# Countries were created in slot order: home, superpowers, the rest.
	if not slots.is_empty():
		var i := 0
		for c: Country in world.countries.values():
			c.map_index = slots[i]
			i += 1

	for country: Country in world.countries.values():
		_make_leader(world, country, year)

	var player := characters.generate(world, home, "intelligence_chief", year)
	player.title = "Director"
	world.player_character_id = player.id

	for group_type in data.get_all("groups"):
		match str(group_type.get("scope", "")):
			"home":
				_make_group(world, home, group_type, year)
			"superpower":
				for sp in superpowers:
					_make_group(world, sp, group_type, year)
	return world


## A group = one generated commander (full character) + background member names.
func _make_group(world: World, country: Country, group_type: Dictionary, year: int) -> Group:
	var role_id := str(group_type["commander_role"])
	var commander := characters.generate(world, country, role_id, year)
	commander.title = str(rng.pick(group_type.get("commander_titles", [""])))

	var g := Group.new()
	g.id = world.new_id("group")
	g.type_id = str(group_type["id"])
	g.country_id = country.id
	g.name = str(group_type["name"])
	g.commander_id = commander.id

	var culture := data.get_entry("cultures", country.culture_id)
	var female_chance := float(data.get_entry("roles", role_id).get("female_chance", 0.0))
	var count_range: Array = group_type.get("member_count", [0, 0])
	var member_titles: Array = group_type.get("member_titles", [""])
	for i in rng.rand_int(int(count_range[0]), int(count_range[1])):
		var gender := "female" if rng.chance(female_chance) else "male"
		var member_name := names.person_name(culture, gender)
		var member_title := str(rng.pick(member_titles))
		g.member_names.append(member_name if member_title == "" else "%s %s" % [member_title, member_name])
	world.add_group(g)
	return g


# --- The world of 1978, from 500 years of history -----------------------------

## Every polity still alive in the history becomes a country, with its name,
## provinces, people and government. The superpowers are the history's; the home
## country is a small or mid-sized state. Leaders are the history's last rulers.
func _generate_from_history(year: int, map: MapData, history: History, home_history_id: String = "") -> World:
	var world := World.new()
	world.history = history
	world.map = map
	var polity_of := {}
	for p in history.alive_polities():
		var c := Country.new()
		c.id = world.new_id("country")
		c.history_id = p["id"]
		c.name = p["name"]
		c.adjective = p["adjective"]
		c.culture_id = p["culture"]
		c.capital = history.province_name(int(p["capital"]))
		c.map_index = int(p["capital"])
		var indices: Array = p["regions"].duplicate()
		indices.sort()
		for i in indices:
			c.map_indices.append(int(i))
		var area := 0.0
		for i in c.map_indices:
			area += float(map.region(i)["area"])
		c.is_superpower = str(p["superpower"]) != ""
		c.regime_type = _regime_from_history(p)
		c.bloc = str(p["superpower"]) if c.is_superpower else _bloc_from_history(p, history)
		c.population_millions = snappedf(maxf(area * 4200.0 * rng.rand_float_range(0.6, 1.4), 0.8), 0.1)
		c.stability = _stability_from_history(p, c, history)
		c.counterintel_strength = rng.rand_int(20, 70) + (15 if c.regime_type == "one_party_state" else 0)
		if c.is_superpower:
			c.population_millions = maxf(c.population_millions, rng.rand_float_range(150.0, 250.0))
			c.stability = rng.rand_int(60, 85)
			c.counterintel_strength = rng.rand_int(85, 98)
		world.add_country(c)
		polity_of[c.id] = p

	# Countries the player may choose to serve. Everything above is the same
	# whichever is chosen, so the choice can be made after seeing them.
	world.home_candidates = _home_candidates(world, map)
	var home := world.get_country(world.home_candidates[0])
	for c: Country in world.countries.values():
		if home_history_id != "" and c.history_id == home_history_id and not c.is_superpower:
			home = c
	home.detail = Country.Detail.FULL
	world.home_country_id = home.id

	for country: Country in world.countries.values():
		_make_leader(world, country, year)
		var ruler: Dictionary = polity_of[country.id]["ruler"]
		var leader := world.get_character(country.leader_id)
		if not ruler.is_empty() and leader != null:
			leader.gender = str(ruler["gender"])
			var monarch := country.regime_type == "monarchy"
			leader.given_name = str(ruler["name"]) if monarch else str(ruler["given"])
			leader.family_name = "" if monarch else str(ruler["family"])
			leader.title = str(data.get_entry("regime_types", country.regime_type).get("leader_title", {}).get(leader.gender, leader.title))

	var player := characters.generate(world, home, "intelligence_chief", year)
	player.title = "Director"
	world.player_character_id = player.id
	var superpowers: Array[Country] = []
	for c: Country in world.countries.values():
		if c.is_superpower:
			superpowers.append(c)
	for group_type in data.get_all("groups"):
		match str(group_type.get("scope", "")):
			"home":
				_make_group(world, home, group_type, year)
			"superpower":
				for sp in superpowers:
					_make_group(world, sp, group_type, year)
	for country: Country in world.countries.values():
		if country.id != home.id:
			_make_foreign_cast(world, country, year)
	_give_heritage(world, history, polity_of[home.id])
	return world


## Every foreign country has a small cast of people who matter: a minister, the
## army's chief, the head of its security service, a businessman, and an
## opposition leader (in democracies) or an editor. Stations report on them,
## leads can concern them, and a coup there is led by its general.
const FOREIGN_CAST := [
	["minister", "Minister"], ["general", "General"], ["police_chief", "Director"], ["industrialist", ""],
]


func _make_foreign_cast(world: World, country: Country, year: int) -> void:
	for entry in FOREIGN_CAST:
		var c := characters.generate(world, country, str(entry[0]), year)
		c.title = str(entry[1])
	var democracy := country.regime_type in ["established_democracy", "fragile_democracy"]
	var voice := characters.generate(world, country, "opposition_leader" if democracy else "journalist", year)
	voice.title = "" if democracy else "Editor"


## Some people of 1978 descend from the history: aristocrats from old ruling
## houses of their people, activists and journalists from national heroes.
func _give_heritage(world: World, history: History, home_polity: Dictionary) -> void:
	var people_id := str(home_polity["people"])
	var houses: Array = []
	for p: Dictionary in history.polities.values():
		if str(p.get("people", "")) != people_id:
			continue
		var spans := {}
		for r in p["rulers"]:
			var family := str(r.get("family", ""))
			if family == "" or not (str(r["title"]) in ["King", "Queen", "Emperor", "Empress"]):
				continue
			if not spans.has(family):
				spans[family] = [int(r["from"]), int(r["to"])]
			spans[family][0] = mini(spans[family][0], int(r["from"]))
			spans[family][1] = maxi(spans[family][1], int(r["to"]))
		for family in spans:
			houses.append({"family": family, "state": p["name"], "from": spans[family][0], "to": spans[family][1]})
	var heroes: Array = history.figures_where("people", people_id).filter(func(f: Dictionary) -> bool:
		return f["role"] in ["rebel leader", "father of the nation", "poet", "scholar", "revolutionary"] and int(f["fame"]) >= 2)
	for c in world.characters_in(world.home_country_id):
		if c.id == world.player_character_id or c.id == world.home_country().leader_id:
			continue
		var noble := c.has_trait("old_money") or c.in_faction("aristocracy") or c.in_faction("royal_court") or c.in_faction("landowners")
		if noble and not houses.is_empty() and rng.chance(0.6):
			var house: Dictionary = rng.pick(houses)
			c.family_name = str(house["family"])
			c.heritage = "Of the house of %s, which ruled %s from %d to %d." % [house["family"], house["state"], int(house["from"]), int(house["to"])]
		elif c.role in ["opposition_leader", "journalist", "union_leader"] and not heroes.is_empty() and rng.chance(0.35):
			var hero: Dictionary = rng.pick(heroes)
			c.family_name = str(hero.get("family", str(hero["name"]).split(" ")[-1]))
			c.heritage = "A descendant of %s. %s" % [hero["name"], hero["deeds"][0] if not hero["deeds"].is_empty() else ""]


func _regime_from_history(p: Dictionary) -> String:
	match str(p["government"]):
		"kingdom", "empire":
			return "monarchy"
		"peoples_republic":
			return "one_party_state"
		"junta":
			return "military_junta"
		"dictatorship":
			return "personalist_dictatorship"
	var western := str(data.get_entry("cultures", p["culture"]).get("group", "")) == "western"
	var old_republic := int(p.get("republic_since", 9999)) <= 1920 and int(p["coups"]) == 0
	if p["superpower"] == "western" or (western and old_republic):
		return "established_democracy"
	return "fragile_democracy"


## Socialist states lean East; former colonies mostly stay non-aligned; the
## rest follow their people's culture.
func _bloc_from_history(p: Dictionary, history: History) -> String:
	if str(p.get("patron", "")) != "":
		return str(p["patron"])   # set by the post-war settlement
	if p["government"] == "peoples_republic":
		return "eastern" if rng.chance(0.85) else "non_aligned"
	if str(p["colonial_master"]) != "":
		var master_bloc := "western"
		for other in history.polities.values():
			if other["name"] == p["colonial_master"] and str(other["superpower"]) != "":
				master_bloc = str(other["superpower"])
		var other_bloc := "eastern" if master_bloc == "western" else "western"
		return str(rng.weighted_pick(["non_aligned", master_bloc, other_bloc], [55, 30, 15]))
	return _pick_bloc(data.get_entry("cultures", p["culture"]))


func _stability_from_history(p: Dictionary, c: Country, history: History = null) -> int:
	var s := rng.rand_int(35, 75)
	# Repressed minorities make a country less stable.
	if history != null:
		var penalty := 0
		for r in p["regions"]:
			var province: Dictionary = history.provinces[r]
			if province["people"] != p["people"] and float(province["oppression"]) >= 50.0:
				penalty += 5
		s -= mini(penalty, 20)
	for y in p["coup_years"]:
		if int(y) >= 1946:
			s -= 7
	for w in p["wars"]:
		if str(w).contains("War of Independence"):
			s -= 8
	for y in p["revolutions"]:
		if int(y) >= 1960:
			s -= 8
	if c.regime_type == "established_democracy":
		s += 12
	return clampi(s, 10, 90)


## Up to HOME_CANDIDATES small or mid-sized states that are not superpowers,
## as different from each other as possible (government and alignment).
func _home_candidates(world: World, map: MapData) -> Array[String]:
	var pool: Array = []
	for c: Country in world.countries.values():
		if not c.is_superpower and c.map_indices.size() <= 3:
			pool.append(c)
	if pool.size() < HOME_CANDIDATES:
		for c: Country in world.countries.values():
			if not c.is_superpower and not pool.has(c):
				pool.append(c)
	rng.shuffle(pool)
	# One offer, if possible, is a country with minorities: a different game.
	for c: Country in pool:
		if not CountryProfile.minority_provinces(c, world).is_empty():
			pool.erase(c)
			pool.push_front(c)
			break
	var chosen: Array[String] = []
	var seen := {}
	for strict in [true, false]:
		for c: Country in pool:
			if chosen.size() >= HOME_CANDIDATES or chosen.has(c.id):
				continue
			var key := c.regime_type + "/" + c.bloc
			if strict and (seen.has(c.regime_type) or seen.has(key)):
				continue
			seen[c.regime_type] = true
			seen[key] = true
			chosen.append(c.id)
	if chosen.is_empty():
		chosen.append(_pick_home(world, map).id)
	return chosen


## A small or mid-sized state that is not a superpower.
func _pick_home(world: World, map: MapData) -> Country:
	var candidates: Array = []
	for c: Country in world.countries.values():
		if not c.is_superpower and c.map_indices.size() <= 3:
			candidates.append(c)
	if candidates.is_empty():
		for c: Country in world.countries.values():
			if not c.is_superpower:
				candidates.append(c)
	var area_of := func(c: Country) -> float:
		var a := 0.0
		for i in c.map_indices:
			a += float(map.region(i)["area"])
		return a
	candidates.sort_custom(func(a: Country, b: Country) -> bool: return area_of.call(a) < area_of.call(b))
	var middle := candidates.slice(candidates.size() / 4, maxi(candidates.size() * 3 / 4, candidates.size() / 4 + 1))
	return rng.pick(middle)


## Map region order for: [home, superpower 1, superpower 2, everyone else].
func _plan_slots(map: MapData) -> Array[int]:
	var by_area := map.regions.duplicate()
	by_area.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["area"] > b["area"])
	var first: Dictionary = by_area[0]
	var second: Dictionary = by_area[1]
	for r in by_area.slice(1):
		if not first["neighbours"].has(r["index"]):
			second = r
			break
	var rest: Array = map.regions.filter(func(r: Dictionary) -> bool:
		return r["index"] != first["index"] and r["index"] != second["index"])
	# Home: a mid-sized region (between the 25th and 75th percentile of area).
	rest.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["area"] < b["area"])
	var middle := rest.slice(rest.size() / 4, max(rest.size() * 3 / 4, rest.size() / 4 + 1))
	var home: Dictionary = rng.pick(middle)
	var slots: Array[int] = [int(home["index"]), int(first["index"]), int(second["index"])]
	for r in map.regions:
		if not slots.has(int(r["index"])):
			slots.append(int(r["index"]))
	return slots


## For each slot: the culture of its continent (main culture 75%, second 25%).
func _plan_cultures(map: MapData, slots: Array[int]) -> Array[String]:
	var culture_ids: Array = data.get_all("cultures").map(func(c: Dictionary) -> String: return c["id"])
	rng.shuffle(culture_ids)
	var main_culture := {}
	var second_culture := {}
	var k := 0
	for r in map.regions:
		var continent: int = r["continent"]
		if not main_culture.has(continent):
			main_culture[continent] = culture_ids[k % culture_ids.size()]
			second_culture[continent] = rng.pick(culture_ids)
			k += 1
	var result: Array[String] = []
	for index in slots:
		var continent: int = map.region(index)["continent"]
		result.append(main_culture[continent] if rng.chance(0.75) else second_culture[continent])
	return result


func _slot_culture(slot_cultures: Array[String], i: int) -> String:
	return slot_cultures[i] if i < slot_cultures.size() else ""


func _make_country(world: World, used_names: Dictionary, bloc_id: String = "", regime_id: String = "", culture_id: String = "") -> Country:
	var culture: Dictionary = data.get_entry("cultures", culture_id) if culture_id != "" else rng.pick(data.get_all("cultures"))
	var c := Country.new()
	c.id = world.new_id("country")
	c.culture_id = str(culture["id"])
	for attempt in MAX_NAME_ATTEMPTS:
		var n := names.country_name(culture)
		c.name = n["name"]
		c.adjective = n["adjective"]
		if not used_names.has(c.name):
			break
	used_names[c.name] = true
	c.capital = names.city_name(culture)
	c.bloc = bloc_id if bloc_id != "" else _pick_bloc(culture)
	c.regime_type = regime_id if regime_id != "" else _pick_regime(c.bloc)
	c.population_millions = snappedf(rng.rand_float_range(2.0, 60.0), 0.1)
	c.stability = rng.rand_int(20, 80)
	c.counterintel_strength = rng.rand_int(20, 70)
	world.add_country(c)
	return c


func _make_superpower(world: World, used_names: Dictionary, bloc: Dictionary) -> Country:
	var own_cultures := data.get_all("cultures").filter(func(cu: Dictionary) -> bool: return cu.get("group") == bloc["id"])
	var culture_id := str(rng.pick(own_cultures)["id"]) if not own_cultures.is_empty() else ""
	var c := _make_country(world, used_names, str(bloc["id"]), str(bloc["superpower_regime"]), culture_id)
	c.is_superpower = true
	c.population_millions = snappedf(rng.rand_float_range(150.0, 280.0), 0.1)
	c.stability = rng.rand_int(60, 85)
	c.counterintel_strength = rng.rand_int(85, 98)
	return c


func _make_leader(world: World, country: Country, year: int) -> void:
	var regime := data.get_entry("regime_types", country.regime_type)
	var leader_factions: Array = regime.get("leader_factions", [])
	var forced: Array = [] if leader_factions.is_empty() else [rng.pick(leader_factions)]
	var leader := characters.generate(world, country, "head_of_state", year, forced)
	leader.title = str(regime.get("leader_title", {}).get(leader.gender, ""))
	country.leader_id = leader.id


## The culture's bloc_weights decide; without them, the blocs' member_weight.
func _pick_bloc(culture: Dictionary) -> String:
	var culture_weights: Dictionary = culture.get("bloc_weights", {})
	if not culture_weights.is_empty():
		return str(rng.weighted_pick(culture_weights.keys(), culture_weights.values()))
	var ids: Array = []
	var weights: Array = []
	for bloc in data.get_all("blocs"):
		ids.append(bloc["id"])
		weights.append(float(bloc.get("member_weight", 1.0)))
	return str(rng.weighted_pick(ids, weights))


func _pick_regime(bloc_id: String) -> String:
	var regime_weights: Dictionary = data.get_entry("blocs", bloc_id).get("regime_weights", {})
	if regime_weights.is_empty():
		return str(rng.pick(data.get_all("regime_types"))["id"])
	return str(rng.weighted_pick(regime_weights.keys(), regime_weights.values()))
