class_name GameRandom
extends RefCounted
## Seeded, saveable random number generator.
##
## All game randomness must go through an instance of this class (owned by the
## GameSession), never through the global randi()/randf() functions. That way a
## seed plus the player's commands always reproduce the same run.

var seed_value: int = 0
var _rng := RandomNumberGenerator.new()


func _init(p_seed: int = 0) -> void:
	reseed(p_seed)


func reseed(p_seed: int) -> void:
	seed_value = p_seed
	_rng.seed = p_seed


## Float in [0, 1).
func rand_float() -> float:
	return _rng.randf()


## Integer in [from, to], both inclusive.
func rand_int(from: int, to: int) -> int:
	return _rng.randi_range(from, to)


func rand_float_range(from: float, to: float) -> float:
	return _rng.randf_range(from, to)


## Normally distributed float.
func rand_normal(mean: float = 0.0, deviation: float = 1.0) -> float:
	return _rng.randfn(mean, deviation)


## Returns true with the given probability (0..1).
func chance(probability: float) -> bool:
	return _rng.randf() < probability


## Random element of the array, or null if empty.
func pick(items: Array) -> Variant:
	if items.is_empty():
		return null
	return items[_rng.randi_range(0, items.size() - 1)]


## Random element chosen proportionally to its weight. Items with weight <= 0
## are never chosen. Returns null if there is nothing to choose.
func weighted_pick(items: Array, weights: Array) -> Variant:
	assert(items.size() == weights.size(), "weighted_pick: items and weights differ in size")
	var total := 0.0
	for w in weights:
		total += maxf(float(w), 0.0)
	if total <= 0.0:
		return null
	var roll := _rng.randf() * total
	var last_valid: Variant = null
	for i in items.size():
		var w := maxf(float(weights[i]), 0.0)
		if w <= 0.0:
			continue
		last_valid = items[i]
		roll -= w
		if roll < 0.0:
			return items[i]
	return last_valid


## Shuffles the array in place (Fisher-Yates). Use this instead of
## Array.shuffle(), which uses the global, unseeded generator.
func shuffle(items: Array) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp: Variant = items[i]
		items[i] = items[j]
		items[j] = tmp


## 64-bit values are stored as strings: JSON numbers are doubles and would lose precision.
func to_dict() -> Dictionary:
	return {
		"seed": str(seed_value),
		"state": str(_rng.state),
	}


func load_dict(data: Dictionary) -> void:
	reseed(str(data.get("seed", "0")).to_int())
	_rng.state = str(data.get("state", "0")).to_int()
