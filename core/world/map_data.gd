class_name MapData
extends RefCounted
## The fixed world map: regions (country slots) from assets/map/map.json.
## The images (heightmap.png, countries.png) are used by the map renderer;
## countries.png stores each pixel's region index (1..N, 0 = sea).

const DEFAULT_PATH := "res://assets/map/map.json"

var width: int = 0
var height: int = 0
var placeholder: bool = true
## Share of the map that is land (0..1).
var land_fraction: float = 0.33
## Each continent: {id: int, label: Vector2, area: float}
var continents: Array[Dictionary] = []
## Each region: {index: int, continent: int, label: Vector2 (0..1),
##               label_radius: float (how much room the label has, share of map width),
##               area: float (share of land), neighbours: Array[int], coastal: bool}
var regions: Array[Dictionary] = []


static func load_from(path: String = DEFAULT_PATH) -> MapData:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("MapData: cannot read " + path)
		return null
	var m := MapData.new()
	m.width = int(parsed.get("width", 0))
	m.height = int(parsed.get("height", 0))
	m.placeholder = bool(parsed.get("placeholder", false))
	m.land_fraction = float(parsed.get("land_fraction", 0.33))
	for c in parsed.get("continents", []):
		m.continents.append({
			"id": int(c["id"]),
			"label": Vector2(float(c["label"][0]), float(c["label"][1])),
			"area": float(c.get("area", 0.0)),
		})
	for r in parsed.get("regions", []):
		var neighbours: Array[int] = []
		for n in r.get("neighbours", []):
			neighbours.append(int(n))
		m.regions.append({
			"index": int(r["index"]),
			"continent": int(r.get("continent", 0)),
			"label_radius": float(r.get("label_radius", 0.0)),
			"label": Vector2(float(r["label"][0]), float(r["label"][1])),
			"area": float(r.get("area", 0.0)),
			"neighbours": neighbours,
			"coastal": bool(r.get("coastal", false)),
		})
	return m


func region(index: int) -> Dictionary:
	for r in regions:
		if r["index"] == index:
			return r
	return {}


func region_count() -> int:
	return regions.size()
