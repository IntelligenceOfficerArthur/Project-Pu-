class_name Country
extends RefCounted
## A country of the game world. See GDD section 3.

## How much of the country is simulated (GDD section 3.2).
enum Detail {
	BACKGROUND,   ## abstract values only
	ACTIVE,       ## key characters, local security service (you have a presence)
	FULL,         ## everything: the home country
}

var id: String = ""
var name: String = ""
var adjective: String = ""       ## "Valdorian"
var culture_id: String = ""
var regime_type: String = ""     ## id in data/regime_types.json
var bloc: String = ""            ## id in data/blocs.json
var is_superpower: bool = false
var detail: int = Detail.BACKGROUND
var capital: String = ""
var population_millions: float = 0.0
var stability: int = 50          ## 0..100
var counterintel_strength: int = 50   ## 0..100: how hard it is to operate there
var leader_id: String = ""
## Region index of the country's capital province on the world map (1..N),
## 0 = not on the map.
var map_index: int = 0
## All the provinces (map regions) the country holds, capital included.
var map_indices: Array[int] = []
## The polity in the world's History this country descends from ("" if none).
var history_id: String = ""


func to_dict() -> Dictionary:
	return {
		"id": id, "name": name, "adjective": adjective, "culture": culture_id,
		"regime_type": regime_type, "bloc": bloc, "is_superpower": is_superpower,
		"detail": Detail.find_key(detail), "capital": capital,
		"population_millions": population_millions, "stability": stability,
		"counterintel_strength": counterintel_strength,
		"leader_id": leader_id, "map_index": map_index, "map_indices": map_indices.duplicate(),
		"history_id": history_id,
	}


static func from_dict(d: Dictionary) -> Country:
	var c := Country.new()
	c.id = str(d.get("id", ""))
	c.name = str(d.get("name", ""))
	c.adjective = str(d.get("adjective", ""))
	c.culture_id = str(d.get("culture", ""))
	c.regime_type = str(d.get("regime_type", ""))
	c.bloc = str(d.get("bloc", ""))
	c.is_superpower = bool(d.get("is_superpower", false))
	c.detail = Detail.get(str(d.get("detail", "BACKGROUND")), Detail.BACKGROUND)
	c.capital = str(d.get("capital", ""))
	c.population_millions = float(d.get("population_millions", 0.0))
	c.stability = int(d.get("stability", 50))
	c.counterintel_strength = int(d.get("counterintel_strength", 50))
	c.leader_id = str(d.get("leader_id", ""))
	c.map_index = int(d.get("map_index", 0))
	for i in d.get("map_indices", []):
		c.map_indices.append(int(i))
	if c.map_indices.is_empty() and c.map_index > 0:
		c.map_indices.append(c.map_index)
	c.history_id = str(d.get("history_id", ""))
	return c
