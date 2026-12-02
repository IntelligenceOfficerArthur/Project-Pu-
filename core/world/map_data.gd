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
##               area: float (share of land), neighbours: Array[int], coastal: bool,
##               name: String ("" = generated), people: String ("" = generated)}
var regions: Array[Dictionary] = []

## HAND-MADE WORLD (optional; empty on the placeholder map). The map and its
## peoples are fixed; the history and politics are still generated each game.
## Each people: {id, name ("the Aquians"), adjective ("Aquian"), culture (naming style)}.
var peoples: Array[Dictionary] = []
## Fixed anchors: role -> provinces. Roles: "western_superpower", "eastern_superpower".
## An anchor's provinces form one state in 1478 that survives the history and
## becomes that superpower in 1945.
var anchors: Dictionary = {}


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
			"name": str(r.get("name", "")),
			"people": str(r.get("people", "")),
		})
	for p in parsed.get("peoples", []):
		m.peoples.append({
			"id": str(p["id"]), "name": str(p["name"]), "adjective": str(p["adjective"]),
			"culture": str(p["culture"]),
		})
	var raw_anchors: Variant = parsed.get("anchors", {})
	if typeof(raw_anchors) == TYPE_DICTIONARY:
		for role in raw_anchors:
			var provinces: Array[int] = []
			for i in raw_anchors[role]:
				provinces.append(int(i))
			if not provinces.is_empty():
				m.anchors[str(role)] = provinces
	return m


## True when the map comes with its own peoples (a hand-made world).
func has_authored_peoples() -> bool:
	if peoples.is_empty():
		return false
	for r in regions:
		if str(r["people"]) == "":
			return false
	return true


## Region by index (cached lookup; maps have hundreds of provinces).
var _by_index: Dictionary = {}


func region(index: int) -> Dictionary:
	if _by_index.size() != regions.size():
		_by_index.clear()
		for r in regions:
			_by_index[int(r["index"])] = r
	return _by_index.get(index, {})


func region_count() -> int:
	return regions.size()
