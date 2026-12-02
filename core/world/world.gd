class_name World
extends RefCounted
## Container for everything that exists in the game world.

var countries: Dictionary = {}     ## id -> Country (insertion order is kept)
var characters: Dictionary = {}    ## id -> Character
var groups: Dictionary = {}        ## id -> Group
var home_country_id: String = ""
## The player: chief of the home country's intelligence service.
var player_character_id: String = ""
var _next_ids: Dictionary = {}     ## prefix -> next number
## The 500 years of history this world came from (null for test worlds).
var history: History = null
## Countries offered to the player at the start (not saved; only used before
## the game begins).
var home_candidates: Array[String] = []
## The map this world sits on (not saved; reloaded from the file when needed).
var map: MapData = null


## Returns a new unique id such as "country_3" or "char_41".
func new_id(prefix: String) -> String:
	var n: int = _next_ids.get(prefix, 1)
	_next_ids[prefix] = n + 1
	return "%s_%d" % [prefix, n]


func add_country(country: Country) -> void:
	assert(country.id != "" and not countries.has(country.id), "country needs a unique id")
	countries[country.id] = country


func add_character(character: Character) -> void:
	assert(character.id != "" and not characters.has(character.id), "character needs a unique id")
	characters[character.id] = character


func add_group(group: Group) -> void:
	assert(group.id != "" and not groups.has(group.id), "group needs a unique id")
	groups[group.id] = group


func get_country(country_id: String) -> Country:
	return countries.get(country_id)


func get_character(character_id: String) -> Character:
	return characters.get(character_id)


func get_group(group_id: String) -> Group:
	return groups.get(group_id)


func home_country() -> Country:
	return get_country(home_country_id)


func player_character() -> Character:
	return get_character(player_character_id)


func characters_in(country_id: String) -> Array[Character]:
	var result: Array[Character] = []
	for c: Character in characters.values():
		if c.country_id == country_id:
			result.append(c)
	return result


func groups_in(country_id: String) -> Array[Group]:
	var result: Array[Group] = []
	for g: Group in groups.values():
		if g.country_id == country_id:
			result.append(g)
	return result


func to_dict() -> Dictionary:
	var country_list: Array = []
	for c: Country in countries.values():
		country_list.append(c.to_dict())
	var character_list: Array = []
	for c: Character in characters.values():
		character_list.append(c.to_dict())
	var group_list: Array = []
	for g: Group in groups.values():
		group_list.append(g.to_dict())
	return {
		"home_country_id": home_country_id,
		"player_character_id": player_character_id,
		"next_ids": _next_ids.duplicate(),
		"countries": country_list,
		"characters": character_list,
		"groups": group_list,
		"history": history.to_dict() if history != null else {},
	}


static func from_dict(d: Dictionary) -> World:
	var w := World.new()
	w.home_country_id = str(d.get("home_country_id", ""))
	w.player_character_id = str(d.get("player_character_id", ""))
	var ids: Dictionary = d.get("next_ids", {})
	for key in ids:
		w._next_ids[str(key)] = int(ids[key])
	for c in d.get("countries", []):
		w.add_country(Country.from_dict(c))
	for c in d.get("characters", []):
		w.add_character(Character.from_dict(c))
	for g in d.get("groups", []):
		w.add_group(Group.from_dict(g))
	var hist: Dictionary = d.get("history", {})
	if not hist.is_empty():
		w.history = History.from_dict(hist)
	return w
