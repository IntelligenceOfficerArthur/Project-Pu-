class_name WorldGenerator
extends RefCounted
## Generates the world for a new run: the home country, two superpowers, other
## countries, their leaders, the home country's key people and the player.
##
## Country geography is not generated: the world map will be hand-made. Until it
## exists, countries have no position. See GDD section 3.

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


func generate(year: int, country_count: int = DEFAULT_COUNTRY_COUNT) -> World:
	assert(country_count >= 3, "need at least the home country and two superpowers")
	var world := World.new()
	var used_names := {}

	var home := _make_country(world, used_names)
	home.detail = Country.Detail.FULL
	world.home_country_id = home.id

	var superpowers: Array[Country] = []
	for bloc in data.get_all("blocs"):
		if bloc.has("superpower_regime"):
			superpowers.append(_make_superpower(world, used_names, bloc))

	while world.countries.size() < country_count:
		_make_country(world, used_names)

	for country: Country in world.countries.values():
		_make_leader(world, country, year)

	for role in data.get_all("roles"):
		for i in int(role.get("home_count", 0)):
			characters.generate(world, home, str(role["id"]), year)

	world.player_character_id = characters.generate(world, home, "intelligence_chief", year).id

	for sp in superpowers:
		characters.generate(world, sp, "foreign_intelligence_chief", year)
	return world


func _make_country(world: World, used_names: Dictionary, bloc_id: String = "", regime_id: String = "") -> Country:
	var culture: Dictionary = rng.pick(data.get_all("cultures"))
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
	c.bloc = bloc_id if bloc_id != "" else _pick_bloc()
	c.regime_type = regime_id if regime_id != "" else _pick_regime(c.bloc)
	c.population_millions = snappedf(rng.rand_float_range(2.0, 60.0), 0.1)
	c.stability = rng.rand_int(20, 80)
	c.wealth = rng.rand_int(10, 70)
	c.counterintel_strength = rng.rand_int(20, 70)
	world.add_country(c)
	return c


func _make_superpower(world: World, used_names: Dictionary, bloc: Dictionary) -> Country:
	var c := _make_country(world, used_names, str(bloc["id"]), str(bloc["superpower_regime"]))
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
	country.leader_id = characters.generate(world, country, "head_of_state", year, forced).id


func _pick_bloc() -> String:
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
