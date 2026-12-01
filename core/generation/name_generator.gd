class_name NameGenerator
extends RefCounted
## Builds names from the syllables and endings of a culture (data/cultures.json).

var rng: GameRandom


func _init(p_rng: GameRandom) -> void:
	rng = p_rng


func given_name(culture: Dictionary, gender: String) -> String:
	var endings: Array = culture["female_endings"] if gender == "female" else culture["male_endings"]
	return _capitalise(_root(culture, 1, 2) + str(rng.pick(endings)))


## A random person's name, e.g. for background members: "Valar Dorberal".
func person_name(culture: Dictionary, gender: String) -> String:
	return "%s %s" % [given_name(culture, gender), family_name(culture)]


func family_name(culture: Dictionary) -> String:
	return _capitalise(_root(culture, 1, 2) + str(rng.pick(culture["family_endings"])))


func city_name(culture: Dictionary) -> String:
	return _capitalise(_root(culture, 2, 2) + str(rng.pick(culture["place_endings"])))


## Returns {"name": "Valdoria", "adjective": "Valdoran"}.
func country_name(culture: Dictionary) -> Dictionary:
	var root := _root(culture, 1, 2)
	return {
		"name": _capitalise(root + str(rng.pick(culture["place_endings"]))),
		"adjective": _capitalise(root + str(culture["adjective_suffix"])),
	}


func _root(culture: Dictionary, min_syllables: int, max_syllables: int) -> String:
	var result := ""
	for i in rng.rand_int(min_syllables, max_syllables):
		result += str(rng.pick(culture["syllables"]))
	return result


static func _capitalise(text: String) -> String:
	return text.substr(0, 1).to_upper() + text.substr(1)
