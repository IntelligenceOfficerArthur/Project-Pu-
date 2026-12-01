class_name NameGenerator
extends RefCounted
## Builds names from a culture (data/cultures.json):
## - first names are picked from lists of real-sounding names;
## - surnames are a root plus an ending ("Sokol" + "ov"), with a female form
##   where the culture has one ("Sokolova");
## - countries and cities are a place root plus an ending ("Krasn" + "ovia").

var rng: GameRandom


func _init(p_rng: GameRandom) -> void:
	rng = p_rng


func given_name(culture: Dictionary, gender: String) -> String:
	return str(rng.pick(culture["given_female"] if gender == "female" else culture["given_male"]))


func family_name(culture: Dictionary, gender: String = "male") -> String:
	var ending := str(rng.pick(culture["family_endings"]))
	if gender == "female":
		ending = str(culture.get("female_family_endings", {}).get(ending, ending))
	return str(rng.pick(culture["family_roots"])) + ending


## A random person's name, e.g. for background members: "Viktor Sokolov".
func person_name(culture: Dictionary, gender: String) -> String:
	return "%s %s" % [given_name(culture, gender), family_name(culture, gender)]


func city_name(culture: Dictionary) -> String:
	return str(rng.pick(culture["place_roots"])) + str(rng.pick(culture["city_endings"]))


## Returns {"name": "Krasnovia", "adjective": "Krasnian"}.
func country_name(culture: Dictionary) -> Dictionary:
	var root := str(rng.pick(culture["place_roots"]))
	return {
		"name": root + str(rng.pick(culture["country_endings"])),
		"adjective": root + str(culture["adjective_suffix"]),
	}
