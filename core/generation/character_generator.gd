class_name CharacterGenerator
extends RefCounted
## Creates characters: name, age, gender, factions, traits and attributes.
## Uses data/roles.json, cultures.json, traits.json and character_attributes.json.

const MIN_TRAITS := 2
const MAX_TRAITS := 4
const SECONDARY_FACTION_CHANCE := 0.3

var rng: GameRandom
var data: DataRegistry
var names: NameGenerator


func _init(p_rng: GameRandom, p_data: DataRegistry) -> void:
	rng = p_rng
	data = p_data
	names = NameGenerator.new(p_rng)


## Creates a character, adds it to the world and returns it.
## forced_factions are added before the role's own factions.
func generate(world: World, country: Country, role_id: String, current_year: int, forced_factions: Array = []) -> Character:
	var role := data.get_entry("roles", role_id)
	assert(not role.is_empty(), "unknown role: " + role_id)
	var culture := data.get_entry("cultures", country.culture_id)
	assert(not culture.is_empty(), "unknown culture: " + country.culture_id)

	var c := Character.new()
	c.id = world.new_id("char")
	c.country_id = country.id
	c.role = role_id
	c.gender = "female" if rng.chance(float(role.get("female_chance", 0.0))) else "male"
	c.given_name = names.given_name(culture, c.gender)
	c.family_name = names.family_name(culture, c.gender)
	c.birth_year = current_year - rng.rand_int(int(role.get("min_age", 30)), int(role.get("max_age", 60)))
	_assign_factions(c, role, forced_factions)
	_assign_traits(c)
	_assign_attributes(c)
	world.add_character(c)
	return c


func _assign_factions(c: Character, role: Dictionary, forced_factions: Array) -> void:
	for f in forced_factions:
		_add_faction(c, str(f))
	var primary: Array = role.get("factions", [])
	if c.faction_ids.is_empty() and not primary.is_empty():
		_add_faction(c, str(rng.pick(primary)))
	var secondary: Array = role.get("secondary_factions", [])
	if not secondary.is_empty() and rng.chance(SECONDARY_FACTION_CHANCE):
		_add_faction(c, str(rng.pick(secondary)))


func _add_faction(c: Character, faction_id: String) -> void:
	if not c.faction_ids.has(faction_id):
		c.faction_ids.append(faction_id)


func _assign_traits(c: Character) -> void:
	var count := rng.rand_int(MIN_TRAITS, MAX_TRAITS)
	var pool: Array = data.get_all("traits")
	rng.shuffle(pool)
	for t: Dictionary in pool:
		if c.trait_ids.size() >= count:
			break
		if not _conflicts(c, t):
			c.trait_ids.append(str(t["id"]))


## A trait conflicts if it is the opposite of one the character has,
## or if it would be a second health trait.
func _conflicts(c: Character, t: Dictionary) -> bool:
	for opposite in t.get("opposites", []):
		if c.trait_ids.has(str(opposite)):
			return true
	if t.get("category") == "health":
		for existing in c.trait_ids:
			if data.get_entry("traits", existing).get("category") == "health":
				return true
	return false


## Random base values, plus trait modifiers, clamped to each attribute's range.
func _assign_attributes(c: Character) -> void:
	var definitions := data.get_all("character_attributes")
	for a in definitions:
		var only: Array = a.get("roles", [])
		if not only.is_empty() and not only.has(c.role):
			continue   # e.g. the intelligence skills
		var value := rng.rand_int(-30, 30) if int(a["min"]) < 0 else rng.rand_int(25, 60)
		c.attributes[str(a["id"])] = value
	for trait_id in c.trait_ids:
		var modifiers: Dictionary = data.get_entry("traits", trait_id).get("modifiers", {})
		for key in modifiers:
			if c.attributes.has(str(key)):
				c.attributes[str(key)] = int(c.attributes[str(key)]) + int(modifiers[key])
	for a in definitions:
		var key := str(a["id"])
		if c.attributes.has(key):
			c.attributes[key] = clampi(int(c.attributes[key]), int(a["min"]), int(a["max"]))
