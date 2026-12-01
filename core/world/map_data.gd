class_name MapData
extends RefCounted
## The fixed world map: regions (country slots) from assets/map/map.json.
## The images (heightmap.png, countries.png) are used by the map renderer;
## countries.png stores each pixel's region index (1..N, 0 = sea).

const DEFAULT_PATH := "res://assets/map/map.json"

var width: int = 0
var height: int = 0
var placeholder: bool = true
## Each region: {index: int, label: Vector2 (0..1), area: float (share of land),
##               neighbours: Array[int], coastal: bool}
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
	for r in parsed.get("regions", []):
		var neighbours: Array[int] = []
		for n in r.get("neighbours", []):
			neighbours.append(int(n))
		m.regions.append({
			"index": int(r["index"]),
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
