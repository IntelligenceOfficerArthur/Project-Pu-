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


func generate(year: int, country_count: int = DEFAULT_COUNTRY_COUNT, map: MapData = null) -> World:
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
	c.wealth = rng.rand_int(10, 70)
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
	c.wealth = rng.rand_int(80, 95)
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
