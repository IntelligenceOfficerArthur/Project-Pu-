class_name Character
extends RefCounted
## A person in the game world. Attributes, traits and factions are defined in
## data/ and documented in docs/characters-traits-factions.md.

var id: String = ""
var title: String = ""             ## rank or office shown before the name: "General", "Colonel"
var given_name: String = ""
var family_name: String = ""
var gender: String = "male"       ## "male" / "female"
var birth_year: int = 1930
var country_id: String = ""
var role: String = ""              ## id in data/roles.json
var status: String = "active"      ## active / retired / arrested / exiled / dead ...
var trait_ids: Array[String] = []
var faction_ids: Array[String] = []
var attributes: Dictionary = {}    ## attribute id -> int
## Hidden truth: the id of the country whose intelligence service this person
## secretly works for, or "" if none.
var secret_employer: String = ""
## Public family background from the world's history, e.g. "Of the house of
## Sokolov, which ruled Volgaria from 1520 to 1612." ("" if unremarkable)
var heritage: String = ""


func full_name() -> String:
	return given_name if family_name == "" else "%s %s" % [given_name, family_name]


## "General Marberio Valluez" (or just the name if there is no title).
func display_name() -> String:
	return full_name() if title == "" else "%s %s" % [title, full_name()]


func age_in(year: int) -> int:
	return year - birth_year


func has_trait(trait_id: String) -> bool:
	return trait_ids.has(trait_id)


func in_faction(faction_id: String) -> bool:
	return faction_ids.has(faction_id)


## False for attributes this person does not have (the intelligence skills belong
## only to intelligence people).
func has_attribute(attribute_id: String) -> bool:
	return attributes.has(attribute_id)


func get_attribute(attribute_id: String, default_value: int = 0) -> int:
	return int(attributes.get(attribute_id, default_value))


func to_dict() -> Dictionary:
	return {
		"id": id, "title": title, "given_name": given_name, "family_name": family_name,
		"gender": gender, "birth_year": birth_year, "country_id": country_id,
		"role": role, "status": status, "traits": trait_ids.duplicate(),
		"factions": faction_ids.duplicate(), "attributes": attributes.duplicate(),
		"secret_employer": secret_employer, "heritage": heritage,
	}


static func from_dict(d: Dictionary) -> Character:
	var c := Character.new()
	c.id = str(d.get("id", ""))
	c.title = str(d.get("title", ""))
	c.given_name = str(d.get("given_name", ""))
	c.family_name = str(d.get("family_name", ""))
	c.gender = str(d.get("gender", "male"))
	c.birth_year = int(d.get("birth_year", 1930))
	c.country_id = str(d.get("country_id", ""))
	c.role = str(d.get("role", ""))
	c.status = str(d.get("status", "active"))
	c.secret_employer = str(d.get("secret_employer", ""))
	c.heritage = str(d.get("heritage", ""))
	for t in d.get("traits", []):
		c.trait_ids.append(str(t))
	for f in d.get("factions", []):
		c.faction_ids.append(str(f))
	var attrs: Dictionary = d.get("attributes", {})
	for key in attrs:
		c.attributes[str(key)] = int(attrs[key])
	return c
