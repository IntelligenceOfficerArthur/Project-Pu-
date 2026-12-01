class_name Likelihood
extends RefCounted
## Turns a numeric estimate (mean and uncertainty) into words, so the player
## never sees numbers. Uses the "words of estimative probability" that Sherman
## Kent proposed for CIA analysts in 1964.
##
## An attribute's range is split into five equal bands (very low ... very high).
## The probability that the true value lies in each band is computed from a
## normal distribution, and the most likely band is described in words.

const BANDS: Array[String] = ["very low", "low", "moderate", "high", "very high"]

## [minimum probability, word], checked from the top.
const CONFIDENCE_WORDS := [
	[0.87, "almost certainly"],
	[0.63, "probably"],
	[0.40, "possibly"],
]
## A second band is mentioned if it is at least this likely.
const ALTERNATIVE_THRESHOLD := 0.2
const UNKNOWN := "unknown"


## Probability (0..1) that the true value lies in each of the five bands.
static func band_probabilities(mean: float, sd: float, min_value: float, max_value: float) -> Array[float]:
	var width := (max_value - min_value) / BANDS.size()
	var result: Array[float] = []
	var previous := 0.0
	for i in BANDS.size():
		# The outer bands also take everything beyond the range.
		var upper := 1.0 if i == BANDS.size() - 1 else _cdf(min_value + width * (i + 1), mean, sd)
		result.append(upper - previous)
		previous = upper
	return result


## e.g. "almost certainly high", "probably low, perhaps moderate", "unknown".
static func describe(mean: float, sd: float, min_value: float, max_value: float) -> String:
	var probs := band_probabilities(mean, sd, min_value, max_value)
	var best := _index_of_max(probs, -1)
	var word := confidence_word(probs[best])
	if word == "":
		return UNKNOWN
	var text := "%s %s" % [word, BANDS[best]]
	var second := _index_of_max(probs, best)
	if probs[best] < CONFIDENCE_WORDS[0][0] and probs[second] >= ALTERNATIVE_THRESHOLD:
		text += ", perhaps %s" % BANDS[second]
	return text


## The Kent word for a probability, or "" if too uncertain to say anything.
static func confidence_word(probability: float) -> String:
	for entry in CONFIDENCE_WORDS:
		if probability >= entry[0]:
			return entry[1]
	return ""


static func _index_of_max(values: Array[float], exclude: int) -> int:
	var best := -1
	for i in values.size():
		if i != exclude and (best == -1 or values[i] > values[best]):
			best = i
	return best


static func _cdf(x: float, mean: float, sd: float) -> float:
	return 0.5 * (1.0 + _erf((x - mean) / (maxf(sd, 0.001) * sqrt(2.0))))


## Abramowitz-Stegun approximation of the error function (max error 1.5e-7).
static func _erf(x: float) -> float:
	var s := signf(x)
	var a := absf(x)
	var t := 1.0 / (1.0 + 0.3275911 * a)
	var poly := ((((1.061405429 * t - 1.453152027) * t + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t
	return s * (1.0 - poly * exp(-a * a))
