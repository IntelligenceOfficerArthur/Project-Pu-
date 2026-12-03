class_name AgencySystem
extends RefCounted
## Founding the agency, choosing its chiefs, replacing them, and building up its
## directorates. See Agency (the saved state) and GDD section 4.0.
##
## The player plays the agency. Its chief is chosen from three candidates, each
## with a background (career officer, army officer, businessman, party official,
## diplomat, police commissioner, professor) and a short biography drawn from the
## country's history. A dismissed chief does not end the game: three new
## candidates are offered. After MAX_DISMISSALS the agency is dissolved.

## A new chief is needed: the game pauses until one is appointed.
signal chief_needed(reason: String)
signal agency_changed()

const CANDIDATES := 3
const NEW_CHIEF_TRUST := 45
## A deputy who succeeds a fallen Director starts with this much less confidence.
const TAINT := 10
const UPGRADE_MONEY_PER_LEVEL := 25 * ServiceState.MONEY_SCALE

var sim: Simulation
var data: DataRegistry


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data


func _agency() -> Agency:
	return sim.session.agency


# --- Candidates --------------------------------------------------------------

## Generates candidates for the chief's post (different backgrounds) and
## returns their character ids. They exist in the world until one is chosen.
func offer_candidates() -> Array[String]:
	var session := sim.session
	var world := session.world
	var home := world.home_country()
	var backgrounds: Array = data.get_all("chief_backgrounds").duplicate()
	session.rng.shuffle(backgrounds)
	var gen := CharacterGenerator.new(session.rng, data)
	_agency().candidates.clear()
	_agency().candidate_backgrounds.clear()
	for bg: Dictionary in backgrounds.slice(0, CANDIDATES):
		var c := gen.generate(world, home, "intelligence_chief", session.date.year)
		c.status = "candidate"
		c.title = ""
		# One trait that fits the career.
		var fitting: Array = bg.get("traits", [])
		if not fitting.is_empty():
			var t := str(session.rng.pick(fitting))
			if not c.has_trait(t):
				if c.trait_ids.size() >= 3:
					c.trait_ids.pop_back()
				c.trait_ids.append(t)
		c.heritage = biography(c, bg)
		var bias: Dictionary = bg.get("director", {})
		for id in Agency.DIRECTOR_ATTRIBUTES:
			c.attributes[id] = clampi(session.rng.rand_int(30, 70) + int(bias.get(id, 0)), 5, 95)
		session.actors.grievance[c.id] = 20.0
		_agency().candidate_backgrounds[c.id] = str(bg["id"])
		_agency().candidates.append(c.id)
	return _agency().candidates.duplicate()


func background_of(character_id: String) -> String:
	if _agency().candidate_backgrounds.has(character_id):
		return str(_agency().candidate_backgrounds[character_id])
	for c in _agency().chiefs:
		if str(c["character_id"]) == character_id:
			return str(c["background"])
	return ""


## A short career, drawn from the country's history.
func biography(c: Character, bg: Dictionary) -> String:
	var session := sim.session
	var rng := session.rng
	var world := session.world
	var home := world.home_country()
	var born := c.birth_year
	var y := func(age: int) -> int: return mini(born + age + rng.rand_int(0, 3), session.date.year - 1)
	var abroad := _a_foreign_capital()
	var war := _a_war()
	var province := home.capital
	if world.history != null and not home.map_indices.is_empty():
		province = world.history.province_name(int(rng.pick(home.map_indices)))
	match str(bg["id"]):
		"career_officer":
			return "Born %d. Joined the service in %d. Head of station in %s, %d-%d. Deputy head of counter-intelligence since %d." % [
					born, y.call(24), abroad, y.call(32), y.call(37), y.call(44)]
		"army_officer":
			var service := "fought in %s" % war if war != "" else "served on the frontier"
			return "Born %d. Commissioned in %d; %s. Commanded a division from %d. Promoted general in %d." % [
					born, y.call(21), service, y.call(38), y.call(46)]
		"businessman":
			var trade: String = rng.pick(["shipping", "construction", "textiles", "imports and exports", "mining"])
			return "Born %d. Studied in %s. Built a fortune in %s from %d. Sits on the boards of three banks." % [
					born, _superpower_capital(), trade, y.call(28)]
		"party_official":
			return "Born %d. Joined the ruling movement in %d. Party secretary for %s, %d-%d. Deputy minister of the interior since %d." % [
					born, y.call(19), province, y.call(30), y.call(38), y.call(42)]
		"diplomat":
			return "Born %d. Entered the foreign service in %d. Counsellor in %s; ambassador to %s from %d." % [
					born, y.call(25), _superpower_capital(), abroad, y.call(42)]
		"police_commissioner":
			return "Born %d. Joined the police in %d. Head of the criminal police in %s from %d. Commissioner of the capital's police since %d." % [
					born, y.call(20), province, y.call(33), y.call(43)]
		"professor":
			var subject := "the history of the state"
			if world.history != null:
				var figures := world.history.figures_where("people", str(world.history.polity(home.history_id).get("people", "")))
				if not figures.is_empty():
					subject = "the life of %s" % rng.pick(figures)["name"]
			return "Born %d. Professor at the university of %s from %d. Author of a celebrated book on %s. Adviser to the government on security since %d." % [
					born, home.capital, y.call(34), subject, y.call(45)]
	return "Born %d." % born


func _a_foreign_capital() -> String:
	var options: Array = sim.session.world.countries.values().filter(func(c: Country) -> bool:
		return c.id != sim.session.world.home_country_id)
	return (sim.session.rng.pick(options) as Country).capital if not options.is_empty() else "a foreign capital"


func _superpower_capital() -> String:
	for c: Country in sim.session.world.countries.values():
		if c.is_superpower and c.bloc == sim.session.world.home_country().bloc:
			return c.capital
	for c: Country in sim.session.world.countries.values():
		if c.is_superpower:
			return c.capital
	return "abroad"


func _a_war() -> String:
	var world := sim.session.world
	if world.history == null:
		return ""
	var wars: Array = world.history.polity(world.home_country().history_id).get("wars", [])
	return str(wars[-1]) if not wars.is_empty() else ""


# --- Appointing and dismissing ------------------------------------------------

## Makes one of the candidates the chief. The others leave the world.
## first: the founding chief (no trust reset).
func appoint(character_id: String, first: bool = false) -> bool:
	var session := sim.session
	var world := session.world
	var agency := _agency()
	if not agency.candidates.has(character_id):
		return false
	var chosen := world.get_character(character_id)
	var bg_id := background_of(character_id)
	var bg := data.get_entry("chief_backgrounds", bg_id)
	var tainted := agency.tainted_deputy
	agency.tainted_deputy = ""
	for id in agency.candidates:
		if id != character_id and id != tainted:
			world.characters.erase(id)
			session.actors.grievance.erase(id)
	agency.candidates.clear()
	agency.candidate_backgrounds.clear()
	var old := world.get_character(world.player_character_id)
	if old != null and old != chosen:
		if first:
			world.characters.erase(old.id)   # the generator's placeholder Director
		elif old.status == "active":
			old.status = "retired"
	chosen.status = "active"
	chosen.title = "Director"
	world.player_character_id = chosen.id
	agency.chief_background = bg_id
	agency.chiefs.append({"character_id": chosen.id, "name": chosen.full_name(), "background": bg_id,
			"from": session.tick, "to": -1, "reason": ""})
	var service := session.service
	if not first:
		service.trust = NEW_CHIEF_TRUST
		service.end_reason = ""
	if character_id == tainted:
		# The deputy steps up: tainted by the fall, but he knows the house.
		service.trust = NEW_CHIEF_TRUST - TAINT
		for g: Group in world.groups_in(world.home_country_id):
			if g.commander_id == chosen.id:
				var successor := CharacterGenerator.new(session.rng, data).generate(world, world.home_country(), "intelligence_officer", session.date.year)
				successor.title = "Head of the officer corps"
				g.commander_id = successor.id
		chosen.role = "intelligence_chief"
	var effects: Dictionary = bg.get("effects", {})
	service.money = maxi(service.money + int(effects.get("money", 0)) * ServiceState.MONEY_SCALE, 0)
	service.trust = clampi(service.trust + int(effects.get("trust", 0)), 15, 95)
	agency.recompute(data, sim.session.world.get_character(sim.session.world.player_character_id))
	agency_changed.emit()
	return true


## The chief is out (lost the government's confidence, or a new government
## wanted its own man). The agency goes on with a new chief, unless it has
## lost too many.
func dismiss_chief(reason: String) -> void:
	var session := sim.session
	var agency := _agency()
	var chief := agency.current_chief()
	if not chief.is_empty():
		chief["to"] = session.tick
		chief["reason"] = reason
	var old := session.world.get_character(session.world.player_character_id)
	if old != null:
		old.status = "retired"
	agency.dismissals += 1
	if agency.dismissals >= Agency.MAX_DISMISSALS and agency.reforms == 0:
		# Once, the government remakes the service rather than abolishing it.
		reason = "%s\n%s" % [reason, CommunitySystem.reform(session, data)]
		agency.recompute(data, null)
	if agency.dismissals >= Agency.MAX_DISMISSALS:
		session.service.end_reason = "%s\nThe government has lost patience with the %s itself, and has dissolved it. Its work passes to the Interior Ministry." % [reason, agency.name]
		session.phase = GamePhase.Id.GAME_OVER
		agency_changed.emit()
		return
	offer_candidates()
	# The deputy is offered too: a known quantity, tainted by the fall. After a
	# coup, the new rulers want a clean break.
	if not reason.begins_with("A coup"):
		var deputy := _deputy()
		if deputy != null and deputy.status == "active":
			agency.candidates.append(deputy.id)
			agency.candidate_backgrounds[deputy.id] = "career_officer"
			agency.tainted_deputy = deputy.id
	agency_changed.emit()
	chief_needed.emit(reason)


## The deputy: head of the service's officer corps.
func _deputy() -> Character:
	var world := sim.session.world
	for g: Group in world.groups_in(world.home_country_id):
		if g.type_id == "intelligence_officers":
			return world.get_character(g.commander_id)
	return null


func needs_chief() -> bool:
	return not _agency().candidates.is_empty() and sim.session.phase != GamePhase.Id.GAME_OVER


# --- Directorates -------------------------------------------------------------

func upgrade_cost(directorate_id: String) -> Dictionary:
	return {"money": UPGRADE_MONEY_PER_LEVEL * (_agency().level(directorate_id) + 1)}


## Why a directorate cannot be expanded now, or "".
func upgrade_blocker(directorate_id: String) -> String:
	if _agency().level(directorate_id) >= Agency.MAX_LEVEL:
		return "Already at full strength."
	var cost := upgrade_cost(directorate_id)
	if int(cost["money"]) > sim.session.service.money:
		return "Not enough money."
	return ""


func upgrade(directorate_id: String) -> bool:
	if upgrade_blocker(directorate_id) != "":
		return false
	var cost := upgrade_cost(directorate_id)
	sim.session.service.money -= int(cost["money"])
	_agency().levels[directorate_id] = _agency().level(directorate_id) + 1
	_agency().recompute(data, sim.session.world.get_character(sim.session.world.player_character_id))
	agency_changed.emit()
	return true


## Sets the founding name and directorate levels (START_LEVEL each plus the
## points given in extra: directorate id -> points).
## extra may also hold "origin" (id), "layout" (int) and "forms" (Array).
func found(agency_name: String, extra: Dictionary) -> void:
	var agency := _agency()
	agency.name = agency_name.strip_edges() if agency_name.strip_edges() != "" else default_name()
	agency.levels.clear()
	var spent := 0
	for d in data.get_all("directorates"):
		var points := clampi(int(extra.get(d["id"], 0)), 0, Agency.MAX_LEVEL - Agency.START_LEVEL)
		points = mini(points, Agency.FOUNDING_POINTS - spent)
		spent += points
		agency.levels[str(d["id"])] = Agency.START_LEVEL + points
	var community := CommunitySystem.new(sim, data)
	var origin := str(extra.get("origin", ""))
	if origin != "" and community.available_origins().any(func(o: Dictionary) -> bool: return str(o["id"]) == origin):
		community.apply_origin(origin, int(extra.get("layout", -1)), extra.get("forms", []))
	else:
		# No origin chosen: one plain independent service of average craft.
		var duties: Array[String] = []
		duties.assign(Agency.DUTIES)
		agency.branches = [{"name": agency.name, "form": "independent", "duties": duties, "tradecraft": 50.0}]
	agency.recompute(data, sim.session.world.get_character(sim.session.world.player_character_id))


func default_name() -> String:
	var home := sim.session.world.home_country()
	var options := ["%s State Security Service", "%s Intelligence Bureau", "Directorate of %s Intelligence", "%s Security Agency"]
	return str(options[absi(home.name.hash()) % options.size()]) % home.adjective


## A one-page file on a candidate for the chief's post.
## "Analysis 62 · Tradecraft 55 · Management 48 · Nerve 70": the
## professional record, which a personnel file shows plainly.
func skill_numbers(c: Character) -> String:
	var parts: Array[String] = []
	for id in ["analysis", "tradecraft", "management", "nerve"]:
		if c.has_attribute(id):
			parts.append("%s %d" % [data.get_entry("character_attributes", id).get("name", id), c.get_attribute(id)])
	return " · ".join(parts) if not parts.is_empty() else "no record"


## "Standing 62 · Staying Power 40 · ...": the five numbers of a Director.
func director_numbers(c: Character) -> String:
	var parts: Array[String] = []
	for id in Agency.DIRECTOR_ATTRIBUTES:
		if c.has_attribute(id):
			parts.append("%s %d" % [data.get_entry("character_attributes", id).get("name", id), c.get_attribute(id)])
	return " · ".join(parts)


func candidate_dossier(character_id: String) -> Dictionary:
	var c := sim.session.world.get_character(character_id)
	var bg := data.get_entry("chief_backgrounds", background_of(character_id))
	var traits: Array[String] = []
	for t in c.trait_ids:
		var entry := data.get_entry("traits", t)
		if str(entry.get("visibility", "")) == "public":
			traits.append(str(entry.get("name", t)))
	var lines: Array[String] = [
		"[b]Age:[/b] %d" % (sim.session.date.year - c.birth_year),
		"[b]Background:[/b] %s" % bg.get("name", ""),
		"[b]Known for:[/b] %s" % (", ".join(traits) if not traits.is_empty() else "nothing in particular"),
		"[b]As Director:[/b] %s" % director_numbers(c),
		"[b]Skills:[/b] %s" % skill_numbers(c),
		"",
		"[b]CAREER[/b]",
		c.heritage,
		"",
		"[b]STRENGTH[/b]",
		str(bg.get("strength", "")),
		"",
		"[b]WEAKNESS[/b]",
		str(bg.get("weakness", "")),
		"",
		"[i]What he is like in private, the service will learn in time.[/i]" if c.gender == "male" \
				else "[i]What she is like in private, the service will learn in time.[/i]",
	]
	if character_id == _agency().tainted_deputy:
		lines.insert(0, "[b]THE DEPUTY.[/b] Served under the fallen Director and knows the house, but the government links the name to the fall: the service would start with less of its confidence.\n")
	return {
		"classification": "SECRET",
		"file": "PERSONNEL",
		"date": sim.session.date.format_long(),
		"title": c.full_name(),
		"subject": "Candidate for Director",
		"body": "\n".join(lines),
		"signature": "Office of the Head of Government",
	}
