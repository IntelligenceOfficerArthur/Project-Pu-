class_name HistoryGenerator
extends RefCounted
## Simulates the world's history year by year from 1478 to 1948, in the spirit
## of Dwarf Fortress's world generation. What survives in 1948 is the world the
## game starts in.
##
## Each map region is a PROVINCE with a fixed people (culture). POLITIES (states)
## hold provinces and change over time:
##   1478       kingdoms, principalities, city republics and a few empires
##   every year rulers die (succession crises), neighbours go to war (provinces
##              change hands, small states are annexed), provinces whose people
##              differ from their rulers rebel
##   1500-1900  Western-style sea powers found colonies on other continents
##   1789-      revolutions: kingdoms become republics; from 1917 also
##              socialist people's republics; dictatorships between the wars
##   1830-1890  states of the same people unify
##   two great wars in the 20th century: the losers' crowns fall, empires break up
##   1945-      the two strongest victors become the superpowers; colonies win
##              independence (some through wars); young states suffer coups
##
## PEOPLES: each province's people is a culture on a continent ("the Krasnians").
## A people ruled by a state of another people is a minority, and its treatment
## is simulated: repression by era (land seizures, religious persecution,
## language bans, mass arrests, deportations, and in wartime massacres),
## concessions, national awakenings led by poets and scholars, and uprisings,
## crushed or successful. Repression makes uprisings more likely.
##
## FIGURES: famous people arise along the way: generals, revolutionaries, rebel
## leaders, fathers of nations, coup leaders, poets, notorious oppressors, and
## great rulers. Events name them.
##
## All randomness comes from the given GameRandom, so a seed gives the same history.

const START_YEAR := History.START_YEAR
const END_YEAR := History.END_YEAR

## Chances per polity per year unless stated.
const STRONGMAN_FALL := 0.05
const SUCCESSION_CRISIS := 0.08
const WAR_CHANCE := 0.022
const WAR_CHANCE_AFTER_1945 := 0.006
const STALEMATE := 0.3
const ANNEX_RATIO := 2.5
const COLONISE := 0.03
const COLONY_TARGET_RATIO := 0.35
const UNIFY := 0.012
const DECOLONISE_EARLY := 0.05
const DECOLONISE_LATE := 0.12
const INDEPENDENCE_WAR := 0.3
const COUP_BASE := 0.015
const COUP_YOUNG_STATE := 0.03
const COUP_TRAP := 0.02

var rng: GameRandom
var data: DataRegistry
var map: MapData
var names: NameGenerator
var h: History

var _owner: Dictionary = {}          ## region -> polity id
var _wars: Array[Dictionary] = []     ## {a, b, start, end, name, kind}
var _next_id := 1
var _used_names: Dictionary = {}
var _great_wars: Array[Dictionary] = []   ## {start, end, name, number}
var _year := START_YEAR
var _next_figure := 1

## Minority policy.
const OPPRESSION_DECAY := 0.5
const REPRESSION := 0.008
const REPRESSION_STEP := 30.0
const CONCESSION := 0.003
const CONCESSION_STEP := 30.0
const AWAKENING := 0.01
const UPRISING_CRUSHED := 0.6
const MASSACRE_SHARE := 0.12

## What repression looks like, by era. {target} is the people, {province} the province.
const REPRESSION_ACTS := {
	1478: ["seized the lands of the {adj} nobility in {province}", "persecuted the faith of the {target} in {province}",
			"raised crushing taxes on the {target} of {province}"],
	1800: ["banned the {adj} language in the schools of {province}", "closed the {adj} newspapers of {province}",
			"forbade the {target} of {province} to own land"],
	1914: ["arrested the {adj} leaders of {province} by the hundreds", "deported thousands of {target} from {province}",
			"banned the {adj} language in {province} altogether"],
}
const CONCESSIONS := {
	1478: ["granted the {target} of {province} the right to keep their own customs"],
	1800: ["allowed the {target} of {province} their own schools", "granted the {target} of {province} an assembly of their own"],
	1914: ["granted {province} autonomy within the state", "recognised the {adj} language as official in {province}"],
}


func _init(p_rng: GameRandom, p_data: DataRegistry, p_map: MapData) -> void:
	rng = p_rng
	data = p_data
	map = p_map
	names = NameGenerator.new(p_rng)


func generate() -> History:
	h = History.new()
	_setup_provinces()
	_setup_polities()
	var gw1 := 1914 + rng.rand_int(-3, 2)
	var gw2 := 1939 + rng.rand_int(-3, 2)
	_great_wars = [
		{"start": gw1, "end": gw1 + rng.rand_int(3, 5), "number": 1, "name": "the Great War"},
		{"start": gw2, "end": gw2 + rng.rand_int(5, 6), "number": 2, "name": "the Second Great War"},
	]
	for year in range(START_YEAR, END_YEAR + 1):
		_simulate_year(year)
	_finish()
	return h


# --- Setup -------------------------------------------------------------------

func _setup_provinces() -> void:
	if map.has_authored_peoples():
		_setup_authored_provinces()
		return
	var culture_ids: Array = data.get_all("cultures").map(func(c: Dictionary) -> String: return c["id"])
	rng.shuffle(culture_ids)
	# Each continent has up to three peoples: a main one and two others.
	var main := {}
	var others := {}
	var k := 0
	for r in map.regions:
		var continent: int = r["continent"]
		if not main.has(continent):
			main[continent] = culture_ids[k % culture_ids.size()]
			others[continent] = [rng.pick(culture_ids), rng.pick(culture_ids)]
			k += 1
	var used := {}
	for r in map.regions:
		var continent: int = r["continent"]
		var culture_id: String = rng.weighted_pick([main[continent], others[continent][0], others[continent][1]], [55, 30, 15])
		var culture := data.get_entry("cultures", culture_id)
		var province := str(r.get("name", ""))
		if province == "":
			province = names.city_name(culture)
			for attempt in 20:
				if not used.has(province):
					break
				province = names.city_name(culture)
		used[province] = true
		var people_id := _people_for(culture_id, int(r["continent"]))
		h.peoples[people_id]["provinces"].append(int(r["index"]))
		h.provinces[int(r["index"])] = {"name": province, "culture": culture_id, "continent": int(r["continent"]),
				"people": people_id, "oppression": 0.0, "uprisings": 0}


## A hand-made world: the map names every province and says who lives there.
func _setup_authored_provinces() -> void:
	for people in map.peoples:
		h.peoples[people["id"]] = {"id": people["id"], "name": people["name"], "adjective": people["adjective"],
				"culture": people["culture"], "continent": -1, "provinces": [], "awakened": 0}
	for r in map.regions:
		var people_id := str(r["people"])
		if not h.peoples.has(people_id):
			push_error("HistoryGenerator: province %d has unknown people '%s'" % [r["index"], people_id])
			people_id = str(map.peoples[0]["id"])
		var people: Dictionary = h.peoples[people_id]
		people["provinces"].append(int(r["index"]))
		if int(people["continent"]) < 0:
			people["continent"] = int(r["continent"])
		var name := str(r.get("name", ""))
		if name == "":
			name = names.city_name(data.get_entry("cultures", people["culture"]))
		h.provinces[int(r["index"])] = {"name": name, "culture": str(people["culture"]), "continent": int(r["continent"]),
				"people": people_id, "oppression": 0.0, "uprisings": 0}
	for id in h.peoples.keys():
		if h.peoples[id]["provinces"].is_empty():
			h.peoples.erase(id)


## One people per culture and continent: "the Krasnians".
func _people_for(culture_id: String, continent: int) -> String:
	var id := "people_%s_%d" % [culture_id, continent]
	if not h.peoples.has(id):
		var adjective := str(names.country_name(data.get_entry("cultures", culture_id))["adjective"])
		var plural := adjective if adjective.ends_with("ish") or adjective.ends_with("i") else adjective + "s"
		h.peoples[id] = {"id": id, "name": "the " + plural, "adjective": adjective, "culture": culture_id,
				"continent": continent, "provinces": [], "awakened": 0}
	return id


func _setup_polities() -> void:
	_setup_anchors()
	var order: Array = map.regions.map(func(r: Dictionary) -> int: return int(r["index"]))
	rng.shuffle(order)
	for start in order:
		if _owner.has(start):
			continue
		# Sized to the map: on a map of a few hundred provinces, states start larger.
		var scale := maxf(1.0, map.regions.size() / 110.0)
		var size: int = roundi(float(rng.weighted_pick([1, 2, 3, 4, 5], [35, 30, 20, 10, 5])) * scale)
		var regions: Array = [start]
		var frontier: Array = [start]
		while regions.size() < size and not frontier.is_empty():
			var current: int = frontier.pop_front()
			var options: Array = map.region(current)["neighbours"].filter(func(n: int) -> bool:
				return not _owner.has(n) and not regions.has(n) and map.region(n)["continent"] == map.region(start)["continent"])
			rng.shuffle(options)
			for n in options:
				if regions.size() < size:
					regions.append(n)
					frontier.append(n)
		var government := "kingdom"
		if regions.size() >= roundi(4 * scale):
			government = "empire"
		elif rng.chance(0.1):
			government = "republic"
		var p := _new_polity(start, government, START_YEAR)
		for r in regions:
			_give(r, p)


## Fixed anchors of a hand-made world: the future superpowers' heartlands
## start as one strong state each and are never swallowed by others.
func _setup_anchors() -> void:
	for role in ["western_superpower", "eastern_superpower"]:
		var provinces: Array = map.anchors.get(role, []).filter(func(i: int) -> bool:
				return h.provinces.has(i) and not _owner.has(i))
		if provinces.is_empty():
			continue
		# The capital is the anchor's largest province.
		provinces.sort_custom(func(a: int, b: int) -> bool: return float(map.region(a)["area"]) > float(map.region(b)["area"]))
		var p := _new_polity(provinces[0], "empire" if provinces.size() >= 4 else "kingdom", START_YEAR)
		p["anchor"] = role
		p["heartland"] = provinces.duplicate()
		p["vigour"] = 1.25
		for r in provinces:
			_give(r, p)


func _is_anchor(p: Dictionary) -> bool:
	return str(p.get("anchor", "")) != ""


## A province of an anchor's heartland: no war or treaty takes it away
## (its own people may still rise up there).
func _in_heartland(p: Dictionary, r: int) -> bool:
	return p.get("heartland", []).has(r)


func _anchor(role: String) -> Dictionary:
	for p in h.alive_polities():
		if str(p.get("anchor", "")) == role:
			return p
	return {}


func _new_polity(capital: int, government: String, year: int) -> Dictionary:
	var culture_id: String = h.provinces[capital]["culture"]
	var culture := data.get_entry("cultures", culture_id)
	var n := names.country_name(culture)
	for attempt in 30:
		if not _used_names.has(n["name"]):
			break
		n = names.country_name(culture)
	_used_names[n["name"]] = true
	var p := {
		"id": "polity_%d" % _next_id, "name": n["name"], "adjective": n["adjective"],
		"culture": culture_id, "capital": capital, "regions": [], "colonies": [],
		"people": str(h.provinces[capital]["people"]),
		"government": government, "founded": year, "ended": -1, "end_reason": "",
		"rulers": [], "ruler": {}, "dynasty": names.family_name(culture),
		"colonial_master": "", "independence_year": 0, "coups": 0, "coup_years": [],
		"revolutions": [], "wars": [], "socialist": government == "peoples_republic", "superpower": "",
		"vigour": rng.rand_float_range(0.8, 1.25), "republic_since": year if _is_republic(government) else 0,
	}
	_next_id += 1
	h.polities[p["id"]] = p
	_new_ruler(p, year, false)
	return p


# --- Rulers ------------------------------------------------------------------

func _new_ruler(p: Dictionary, year: int, same_dynasty: bool) -> void:
	var culture := data.get_entry("cultures", p["culture"])
	var monarchy := _is_monarchy(p["government"])
	var female := rng.chance(0.08 if monarchy else 0.05)
	var gender := "female" if female else "male"
	var given := names.given_name(culture, gender)
	var family: String = p["dynasty"] if monarchy and same_dynasty else names.family_name(culture, gender)
	if monarchy and not same_dynasty:
		p["dynasty"] = family
	var display := given
	if monarchy:
		var count := 1
		for r in p["rulers"]:
			if str(r["given"]) == given:
				count += 1
		display = "%s %s" % [given, _roman(count)] if count > 1 else given
	else:
		display = "%s %s" % [given, family]
	var age := rng.rand_int(16, 45) if monarchy else rng.rand_int(40, 65)
	p["ruler"] = {
		"given": given, "family": family, "gender": gender, "name": display,
		"title": _title(p["government"], gender, year), "from": year, "gains": 0, "losses": 0,
		"born": year - age,
	}


func _end_reign(p: Dictionary, year: int, how: String) -> void:
	var r: Dictionary = p["ruler"]
	if r.is_empty():
		return
	var epithet := ""
	if int(r["gains"]) >= 3:
		epithet = "the Great"
	elif int(r["gains"]) >= 1 and int(r["losses"]) == 0:
		epithet = "the Conqueror" if rng.chance(0.3) else ""
	elif int(r["losses"]) >= 2:
		epithet = "the Unlucky"
	elif year - int(r["from"]) >= 40:
		epithet = "the Old"
	p["rulers"].append({
		"name": r["name"], "given": r["given"], "family": r.get("family", ""), "title": r["title"],
		"from": r["from"], "to": year, "epithet": epithet, "how": how,
	})
	if epithet == "the Great" or epithet == "the Conqueror":
		_figure("%s %s %s" % [r["title"], r["name"], epithet], "ruler", str(p["people"]), p["id"], year, 2,
				"Ruled %s from %d to %d and enlarged it by conquest." % [p["name"], int(r["from"]), year], int(r.get("born", int(r["from"]) - 30)), year)


func ruler_label(p: Dictionary) -> String:
	return "%s %s" % [p["ruler"]["title"], p["ruler"]["name"]]


static func _title(government: String, gender: String, year: int) -> String:
	match government:
		"kingdom":
			return "Queen" if gender == "female" else "King"
		"empire":
			return "Empress" if gender == "female" else "Emperor"
		"republic":
			return "Consul" if year < 1789 else "President"
		"peoples_republic":
			return "Chairman"
		"junta":
			return "General"
		_:
			return "President"


static func _roman(n: int) -> String:
	var numerals := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII", "XIII", "XIV", "XV"]
	return numerals[n] if n < numerals.size() else str(n)


static func _is_monarchy(government: String) -> bool:
	return government == "kingdom" or government == "empire"


static func _is_republic(government: String) -> bool:
	return government == "republic"


# --- One year ----------------------------------------------------------------

func _simulate_year(year: int) -> void:
	_year = year
	_rulers(year)
	_end_wars(year)
	_great_war(year)
	_start_wars(year)
	if year >= 1500 and year <= 1900:
		_colonise(year)
	_peoples(year)
	_rebellions(year)
	if year >= 1830 and year <= 1890:
		_unify(year)
	if year >= 1789:
		_revolutions(year)
	if year >= 1945:
		_decolonise(year)
	if year >= 1946:
		_coups(year)


func _rulers(year: int) -> void:
	for p in h.alive_polities():
		var g: String = p["government"]
		var age := year - int(p["ruler"].get("born", year - 40))
		if _is_monarchy(g):
			# The older the monarch, the likelier their death; nobody reaches 100.
			if age >= 95 or rng.chance(0.01 + 0.005 * maxi(age - 45, 0)):
				var old_ruler := ruler_label(p)
				_end_reign(p, year, "died")
				if rng.chance(SUCCESSION_CRISIS) and p["regions"].size() >= 2:
					_succession_crisis(p, year, old_ruler)
				else:
					_new_ruler(p, year, rng.chance(0.85))
		elif g == "republic":
			if year - int(p["ruler"]["from"]) >= rng.rand_int(4, 8):
				_end_reign(p, year, "term ended")
				_new_ruler(p, year, false)
		elif age >= 90 or rng.chance(STRONGMAN_FALL * 0.6 + 0.004 * maxi(age - 55, 0)):
			_end_reign(p, year, "died")
			_new_ruler(p, year, false)


func _succession_crisis(p: Dictionary, year: int, old_ruler: String) -> void:
	_new_ruler(p, year, false)
	var outer: Array = p["regions"].filter(func(r: int) -> bool:
		return r != int(p["capital"]) and not p["colonies"].has(r) and not _in_heartland(p, r))
	if outer.is_empty():
		return
	var region: int = rng.pick(outer)
	var rival := _new_polity(region, "kingdom", year)
	_give(region, rival)
	_event(year, "crisis", 2, "On the death of %s, the succession of %s was disputed. %s broke away as the Kingdom of %s." % [
			old_ruler, p["name"], h.province_name(region), rival["name"]], [p["id"], rival["id"]], [region])


# --- Wars --------------------------------------------------------------------

func _at_war(p: Dictionary) -> bool:
	for w in _wars:
		if w["a"] == p["id"] or w["b"] == p["id"]:
			return true
	return false


func _neighbours_of(p: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen := {}
	for r in p["regions"]:
		for n in map.region(r)["neighbours"]:
			var other_id: String = _owner.get(n, "")
			if other_id != "" and other_id != p["id"] and not seen.has(other_id):
				seen[other_id] = true
				result.append(h.polity(other_id))
	return result


func _start_wars(year: int) -> void:
	var chance := WAR_CHANCE_AFTER_1945 if year >= 1945 else WAR_CHANCE
	for p in h.alive_polities():
		if _at_war(p) or not rng.chance(chance * (1.3 if p["government"] == "empire" else 1.0)):
			continue
		var targets := _neighbours_of(p).filter(func(o: Dictionary) -> bool: return not _at_war(o) and o["superpower"] == "")
		if targets.is_empty() or p["superpower"] != "":
			continue
		var target: Dictionary = rng.pick(targets)
		var war_name := "the %s-%s War" % [p["adjective"], target["adjective"]]
		_wars.append({"a": p["id"], "b": target["id"], "start": year, "end": year + rng.rand_int(1, 5), "name": war_name, "kind": "war"})
		p["wars"].append(war_name)
		target["wars"].append(war_name)
		_event(year, "war", 1, "%s attacked %s: %s began." % [p["name"], target["name"], war_name], [p["id"], target["id"]], [])


func _end_wars(year: int) -> void:
	for w in _wars.duplicate():
		if int(w["end"]) > year or w["kind"] != "war":
			continue
		_wars.erase(w)
		var a := h.polity(w["a"])
		var b := h.polity(w["b"])
		if int(a["ended"]) >= 0 or int(b["ended"]) >= 0:
			continue
		if rng.chance(STALEMATE):
			_event(year, "peace", 1, "%s ended without a victor." % _cap(w["name"]), [a["id"], b["id"]], [])
			continue
		var sa := _strength(a) * rng.rand_float_range(0.7, 1.3)
		var sb := _strength(b) * rng.rand_float_range(0.7, 1.3)
		var winner := a if sa >= sb else b
		var loser := b if sa >= sb else a
		_conquer(winner, loser, year, w["name"])


## The winner takes a border province of the loser, or the whole loser if it is
## small and much weaker.
func _conquer(winner: Dictionary, loser: Dictionary, year: int, war_name: String) -> void:
	if loser["regions"].size() <= _small_state() and _strength(winner) > ANNEX_RATIO * _strength(loser) and not _is_anchor(loser):
		var region: int = loser["regions"][0]
		for r in loser["regions"].duplicate():
			_give(r, winner)
		winner["ruler"]["gains"] = int(winner["ruler"]["gains"]) + 1
		_end_polity(loser, year, "annexed by " + winner["name"])
		_event(year, "annexation", 2, "%s ended in the defeat of %s, which was annexed by %s." % [
				_cap(war_name), loser["name"], winner["name"]], [winner["id"], loser["id"]], [region])
		return
	var border: Array = loser["regions"].filter(func(r: int) -> bool:
		if r == int(loser["capital"]) or _in_heartland(loser, r):
			return false
		for n in map.region(r)["neighbours"]:
			if _owner.get(n, "") == winner["id"]:
				return true
		return false)
	if border.is_empty():
		border = loser["colonies"].duplicate()
	if border.is_empty():
		_event(year, "peace", 1, "%s ended in a victory for %s, without a change of borders." % [_cap(war_name), winner["name"]], [winner["id"], loser["id"]], [])
		return
	if rng.chance(0.25):
		var culture := data.get_entry("cultures", winner["culture"])
		_figure("General " + names.person_name(culture, "male"), "general", str(winner["people"]), winner["id"], year, 1,
				"Victor of %s (%d) for %s." % [war_name, year, winner["name"]], year - rng.rand_int(35, 60))
	var region: int = rng.pick(border)
	var was_colony: bool = loser["colonies"].has(region)
	_give(region, winner, was_colony)
	winner["ruler"]["gains"] = int(winner["ruler"]["gains"]) + 1
	loser["ruler"]["losses"] = int(loser["ruler"]["losses"]) + 1
	_event(year, "conquest", 1, "%s ended in victory for %s, which took %s from %s." % [
			_cap(war_name), winner["name"], h.province_name(region), loser["name"]], [winner["id"], loser["id"]], [region])


func _strength(p: Dictionary) -> float:
	var s := 0.0
	for r in p["regions"]:
		var area := float(map.region(r)["area"])
		s += (area * 100.0 + 2.0) * (0.3 if p["colonies"].has(r) else 1.0)
	return s * float(p["vigour"])


# --- The great wars ----------------------------------------------------------

func _great_war(year: int) -> void:
	for gw in _great_wars:
		if year == int(gw["start"]):
			_begin_great_war(gw, year)
		elif year == int(gw["end"]):
			_end_great_war(gw, year)


func _begin_great_war(gw: Dictionary, year: int) -> void:
	var powers := h.alive_polities()
	powers.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _strength(x) > _strength(y))
	powers = powers.slice(0, 10)
	if powers.size() < 2:
		return
	var side_a: Array = [powers[0]]
	var side_b: Array = []
	for p in powers.slice(1):
		var with_a := _affinity(p, powers[0], int(gw["number"]))
		if side_b.is_empty() and not with_a:
			side_b.append(p)
		elif with_a and _side_strength(side_a) <= _side_strength(side_b) * 1.3:
			side_a.append(p)
		else:
			side_b.append(p)
	if side_b.is_empty():
		side_b.append(side_a.pop_back())
	gw["a"] = side_a.map(func(p: Dictionary) -> String: return p["id"])
	gw["b"] = side_b.map(func(p: Dictionary) -> String: return p["id"])
	var ids: Array = gw["a"] + gw["b"]
	for id in ids:
		h.polity(id)["wars"].append(gw["name"])
	_event(year, "great_war", 3, "%s began: %s against %s." % [_cap(gw["name"]),
			_list_names(side_a), _list_names(side_b)], ids, [])


## Would p side with the leader? First war: by culture group; second: by
## government (republics and people's republics against the rest).
func _affinity(p: Dictionary, leader: Dictionary, number: int) -> bool:
	if number == 1:
		return _group(p) == _group(leader)
	var free := func(g: String) -> bool: return g == "republic" or g == "peoples_republic"
	return free.call(p["government"]) == free.call(leader["government"])


func _side_strength(side: Array) -> float:
	var total := 0.0
	for p in side:
		total += _strength(p)
	return total


func _end_great_war(gw: Dictionary, year: int) -> void:
	if not gw.has("a"):
		return
	var side_a: Array = gw["a"].map(func(id: String) -> Dictionary: return h.polity(id)).filter(func(p: Dictionary) -> bool: return int(p["ended"]) < 0)
	var side_b: Array = gw["b"].map(func(id: String) -> Dictionary: return h.polity(id)).filter(func(p: Dictionary) -> bool: return int(p["ended"]) < 0)
	if side_a.is_empty() or side_b.is_empty():
		return
	var a_wins := _side_strength(side_a) * rng.rand_float_range(0.8, 1.2) >= _side_strength(side_b) * rng.rand_float_range(0.8, 1.2)
	var winners: Array = side_a if a_wins else side_b
	var losers: Array = side_b if a_wins else side_a
	var lead: Dictionary = winners[0]
	var marshal := _figure("Marshal " + names.person_name(data.get_entry("cultures", lead["culture"]), "male"), "general",
			str(lead["people"]), lead["id"], year, 3, "Commanded the armies of %s to victory in %s." % [lead["name"], gw["name"]],
			year - rng.rand_int(45, 65))
	_event(year, "great_war", 3, "%s ended in victory for %s, whose armies were led by %s." % [_cap(gw["name"]), _list_names(winners), marshal["name"]],
			gw["a"] + gw["b"], [])
	for loser in losers:
		# Lost provinces: peoples of other cultures go free, colonies change hands.
		for r in loser["regions"].duplicate():
			if r == int(loser["capital"]) or _in_heartland(loser, r):
				continue
			if loser["colonies"].has(r):
				if rng.chance(0.5):
					_give(r, rng.pick(winners), true)
			elif h.provinces[r]["people"] != loser["people"] and loser["regions"].has(r) and rng.chance(0.6):
				var freed := _new_polity(r, "republic", year)
				for other in _breakaway(loser, r, true):
					_give(other, freed)
				freed["independence_year"] = year
				_event(year, "independence", 2, "After %s, %s won its freedom from %s as the Republic of %s." % [
						gw["name"], h.province_name(r), loser["name"], freed["name"]], [freed["id"], loser["id"]], [r])
		if _is_monarchy(loser["government"]) and rng.chance(0.5):
			var to := "peoples_republic" if _group(loser) == "eastern" and rng.chance(0.5) else "republic"
			_revolution(loser, year, to, "defeat in " + gw["name"])
		elif int(gw["number"]) == 2 and loser["government"] in ["junta", "dictatorship"]:
			_revolution(loser, year, "republic", "defeat in " + gw["name"])
	if int(gw["number"]) == 2:
		_choose_superpowers(year, winners)
		_post_war_settlement(losers, year)


## The fate of the greatest defeated power after the Second Great War (every
## history has one): DIVIDED into a western and an eastern state of the same
## people (60%), NEUTRALISED and disarmed (25%), or DISMEMBERED among the
## victors (15%).
func _post_war_settlement(losers: Array, year: int) -> void:
	var candidates: Array = losers.filter(func(p: Dictionary) -> bool:
		return int(p["ended"]) < 0 and str(p["superpower"]) == "" and p["regions"].size() >= 1)
	if candidates.is_empty():
		return
	candidates.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _strength(x) > _strength(y))
	var loser: Dictionary = candidates[0]
	var west := h.polity(str(h.superpowers.get("western", "")))
	var east := h.polity(str(h.superpowers.get("eastern", "")))
	var core: Array = loser["regions"].filter(func(r: int) -> bool: return not loser["colonies"].has(r))
	var roll := rng.rand_float()
	var old_name: String = loser["name"]
	var ruler := ruler_label(loser)
	var dictator := _figure(ruler, "dictator", str(loser["people"]), loser["id"], year, 3,
			"Led %s into the Second Great War, and to defeat." % old_name, int(loser["ruler"].get("born", year - 50)))
	dictator["died"] = year
	if roll < 0.6 and core.size() >= 2 and not west.is_empty() and not east.is_empty():
		_divide(loser, core, west, east, year)
	elif roll < 0.85 or core.size() < 2:
		_revolution(loser, year, "republic", "occupation after the Second Great War")
		loser["patron"] = "non_aligned"
		loser["disarmed"] = true
		h.settlement = {"kind": "neutralised", "polity": loser["id"], "year": year}
		_event(year, "settlement", 3, "%s was occupied by the victors and released as a neutral republic, forbidden an army. %s died in the ruins of %s." % [
				old_name, ruler, h.province_name(int(loser["capital"]))], [loser["id"]], [])
	else:
		var taken: Array[String] = []
		for r in core.duplicate():
			if r == int(loser["capital"]):
				continue
			var victor: Dictionary = west if rng.chance(0.5) and not west.is_empty() else east
			if victor.is_empty():
				continue
			_give(r, victor)
			taken.append(h.province_name(r))
		_revolution(loser, year, "junta", "occupation after the Second Great War")
		h.settlement = {"kind": "dismembered", "polity": loser["id"], "year": year}
		_event(year, "settlement", 3, "%s was dismembered by the victors%s. %s was hanged." % [
				old_name, (": they took " + ", ".join(taken)) if not taken.is_empty() else "", ruler], [loser["id"]], [])


## Divides a defeated state: provinces nearer the western superpower stay with
## the West, the rest become an eastern people's republic.
func _divide(loser: Dictionary, core: Array, west: Dictionary, east: Dictionary, year: int) -> void:
	var w_pos: Vector2 = map.region(int(west["capital"]))["label"]
	var e_pos: Vector2 = map.region(int(east["capital"]))["label"]
	var western: Array = []
	var eastern: Array = []
	for r in core:
		var pos: Vector2 = map.region(r)["label"]
		if pos.distance_to(w_pos) <= pos.distance_to(e_pos):
			western.append(r)
		else:
			eastern.append(r)
	if western.is_empty() or eastern.is_empty():   # split by longitude instead
		var sorted := core.duplicate()
		sorted.sort_custom(func(a: int, b: int) -> bool: return map.region(a)["label"].x < map.region(b)["label"].x)
		var west_first: bool = w_pos.x <= e_pos.x
		var half := sorted.size() / 2
		western = sorted.slice(0, half) if west_first else sorted.slice(half)
		eastern = sorted.slice(half) if west_first else sorted.slice(0, half)
	var old_name: String = loser["name"]
	var ruler := ruler_label(loser)
	# The West keeps the old state (as a republic); the East becomes a new one.
	if eastern.has(int(loser["capital"])):
		loser["capital"] = western[0]
	_revolution(loser, year, "republic", "the defeat in the Second Great War")
	var red := _new_polity(int(eastern[0]), "peoples_republic", year)
	red["name"] = "East " + old_name
	red["adjective"] = loser["adjective"]
	red["people"] = loser["people"]
	red["socialist"] = true
	red["patron"] = "eastern"
	for r in eastern:
		_give(r, red)
	loser["name"] = "West " + old_name
	loser["patron"] = "western"
	loser["twin"] = red["id"]
	red["twin"] = loser["id"]
	loser["divided"] = year
	red["divided"] = year
	h.settlement = {"kind": "divided", "polity": loser["id"], "twin": red["id"], "year": year, "name": old_name}
	_event(year, "settlement", 3, "%s was divided by the victors. %s, in the west, was placed under the protection of %s; %s, in the east, under %s. %s died in the ruins of the old capital." % [
			old_name, loser["name"], west["name"], red["name"], east["name"], ruler], [loser["id"], red["id"], west["id"], east["id"]], [])


func _choose_superpowers(year: int, winners: Array) -> void:
	var by_strength := h.alive_polities()
	by_strength.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _strength(x) > _strength(y))
	var west := _anchor("western_superpower")
	var east := _anchor("eastern_superpower")
	if not west.is_empty() or not east.is_empty():
		_crown_superpowers(year, west, east, by_strength)
		return
	for p in winners + by_strength:
		if east.is_empty() and p["socialist"]:
			east = p
	for p in winners + by_strength:
		if west.is_empty() and p != east and _group(p) == "western" and not p["socialist"]:
			west = p
	# A superpower must be one of the strong: if the obvious candidate is small,
	# a big state of the right kind takes its place (with a revolution if needed).
	var top := _strength(by_strength[0])
	if not east.is_empty() and _strength(east) < 0.5 * top:
		east = {}
	if not west.is_empty() and _strength(west) < 0.5 * top:
		west = {}
	if east.is_empty():
		for p in by_strength:
			if p != west and _group(p) == "eastern":
				east = p
				break
		if east.is_empty() or _strength(east) < 0.5 * top:
			east = by_strength[0] if by_strength[0] != west else by_strength[1]
		if east["government"] != "peoples_republic":
			_revolution(east, year, "peoples_republic", "the turmoil after the war")
	if west.is_empty():
		for p in by_strength:
			if p != east and _group(p) == "western":
				west = p
				break
	if west.is_empty():
		for p in by_strength:
			if p != east:
				west = p
				break
	_crown_superpowers(year, west, east, by_strength)


## Makes west and east the superpowers (an empty one is the strongest state left).
func _crown_superpowers(year: int, west: Dictionary, east: Dictionary, by_strength: Array) -> void:
	for p in by_strength:
		if west.is_empty() and p != east:
			west = p
		if east.is_empty() and p != west:
			east = p
	if east["government"] != "peoples_republic":
		_revolution(east, year, "peoples_republic", "the turmoil after the war")
	if west["government"] != "republic":
		_revolution(west, year, "republic", "the end of the war")
	west["superpower"] = "western"
	east["superpower"] = "eastern"
	h.superpowers["western"] = west["id"]
	h.superpowers["eastern"] = east["id"]
	_event(year + 1, "blocs", 3, "The world divided into two camps: the free nations around %s, and the socialist nations around %s." % [
			west["name"], east["name"]], [west["id"], east["id"]], [])


# --- Empires, peoples and revolutions ----------------------------------------

func _colonise(year: int) -> void:
	for p in h.alive_polities():
		if _group(p) != "western" or not map.region(int(p["capital"]))["coastal"] or not rng.chance(COLONISE):
			continue
		var home_continent: int = h.provinces[int(p["capital"])]["continent"]
		var targets: Array = []
		for r in map.regions:
			var idx := int(r["index"])
			var owner := h.polity(_owner.get(idx, ""))
			if int(r["continent"]) == home_continent or not r["coastal"] or owner.is_empty() or owner == p or _is_anchor(owner):
				continue
			if _strength(owner) < COLONY_TARGET_RATIO * _strength(p) and owner["colonies"].is_empty():
				targets.append(idx)
		if targets.is_empty():
			continue
		var region: int = rng.pick(targets)
		var victim := h.polity(_owner[region])
		_give(region, p, true)
		p["ruler"]["gains"] = int(p["ruler"]["gains"]) + 1
		if victim["regions"].is_empty():
			_end_polity(victim, year, "colonised by " + p["name"])
			_event(year, "colony", 2, "%s conquered %s overseas and made it a colony." % [p["name"], victim["name"]], [p["id"], victim["id"]], [region])
		else:
			_event(year, "colony", 1, "%s seized %s from %s and made it a colony." % [p["name"], h.province_name(region), victim["name"]], [p["id"], victim["id"]], [region])


func _rebellions(year: int) -> void:
	var chance := 0.003
	if year >= 1789:
		chance = 0.007
	if year >= 1914:
		chance = 0.01
	for p in h.alive_polities():
		for r in p["regions"].duplicate():
			var province: Dictionary = h.provinces[r]
			if r == int(p["capital"]) or province["people"] == p["people"]:
				continue
			var people: Dictionary = h.peoples[province["people"]]
			var c := chance * (0.4 if p["colonies"].has(r) and year < 1900 else 1.0)
			c *= 1.0 + float(province["oppression"]) / 40.0
			if int(people["awakened"]) > 0:
				c *= 1.5
			if p["superpower"] != "":
				c *= 0.3
			if not rng.chance(c):
				continue
			province["uprisings"] = int(province["uprisings"]) + 1
			var leader_gender := "male" if rng.chance(0.9) else "female"
			var leader := _figure(names.person_name(data.get_entry("cultures", people["culture"]), leader_gender),
					"rebel leader", people["id"], "", year, 1, "", year - rng.rand_int(22, 45))
			leader["gender"] = leader_gender
			leader["family"] = str(leader["name"]).split(" ")[-1]
			var crush := UPRISING_CRUSHED if p["regions"].size() >= 3 else (0.3 if p["regions"].size() == 2 else 0.0)
			if rng.chance(crush):
				_crush_uprising(p, r, people, leader, year)
				continue
			var free := _new_polity(r, "republic" if year >= 1789 else "kingdom", year)
			free["independence_year"] = year
			if p["colonies"].has(r):
				free["colonial_master"] = p["name"]
			# The rising carries the people's neighbouring provinces with it.
			for other in _breakaway(p, r, true):
				_give(other, free)
			_make_founder(free, leader, year)
			p["ruler"]["losses"] = int(p["ruler"]["losses"]) + 1
			leader["polity"] = free["id"]
			leader["fame"] = 2
			leader["deeds"].append("Led the %s of %s against %s in %d and founded %s." % [people["name"].trim_prefix("the "), province["name"], p["name"], year, _state_name(free)])
			_event(year, "rebellion", 2, "The %s of %s rose against %s under %s and founded %s." % [
					people["name"].trim_prefix("the "), h.province_name(r), p["name"], leader["name"], _state_name(free)], [p["id"], free["id"]], [r])


func _crush_uprising(p: Dictionary, r: int, people: Dictionary, leader: Dictionary, year: int) -> void:
	var province: Dictionary = h.provinces[r]
	province["oppression"] = minf(float(province["oppression"]) + 20.0, 100.0)
	leader["died"] = year
	leader["deeds"].append("Led the %s rising in %s in %d; executed when it was crushed." % [people["adjective"], province["name"], year])
	if rng.chance(MASSACRE_SHARE):
		var butcher := _oppressor(p, r, year)
		_event(year, "massacre", 3, "The %s rising in %s, led by %s, was crushed by %s. %s had the rebels and thousands of villagers killed; %s was executed." % [
				people["adjective"], province["name"], leader["name"], p["name"], butcher["name"], leader["name"]], [p["id"]], [r])
	else:
		_event(year, "uprising", 2, "The %s rising in %s, led by %s, was crushed by %s. %s was executed." % [
				people["adjective"], province["name"], leader["name"], p["name"], leader["name"]], [p["id"]], [r])


func _unify(year: int) -> void:
	for p in h.alive_polities():
		if int(p["ended"]) >= 0 or p["regions"].size() > 3 * _small_state() or not rng.chance(UNIFY):
			continue
		for other in _neighbours_of(p):
			if other["culture"] == p["culture"] and other["superpower"] == "" and other["regions"].size() <= 3 * _small_state() \
					and int(other["ended"]) < 0 and not (_is_anchor(p) or _is_anchor(other)):
				var big: Dictionary = p if _strength(p) >= _strength(other) else other
				var small: Dictionary = other if big == p else p
				for r in small["regions"].duplicate():
					_give(r, big, small["colonies"].has(r))
				_end_polity(small, year, "united with " + big["name"])
				_event(year, "unification", 2, "%s and %s united as one state under the name of %s." % [
						big["name"], small["name"], big["name"]], [big["id"], small["id"]], [])
				break


func _revolutions(year: int) -> void:
	for p in h.alive_polities():
		var g: String = p["government"]
		if _is_monarchy(g):
			var chance := 0.002
			if year >= 1848:
				chance = 0.003
			if year >= 1914:
				chance = 0.008
			if year >= 1946:
				chance = 0.003
			if rng.chance(chance):
				var to := "republic"
				if year >= 1917 and (_group(p) == "eastern" or rng.chance(0.25)):
					to = "peoples_republic"
				_revolution(p, year, to, "revolution")
		elif g == "republic" and year >= 1919 and year <= 1940 and p["superpower"] == "" and rng.chance(0.01):
			_revolution(p, year, "dictatorship", "the collapse of the republic")


func _revolution(p: Dictionary, year: int, to: String, cause: String) -> void:
	var from := _state_name(p)
	_end_reign(p, year, "overthrown")
	p["government"] = to
	p["revolutions"].append(year)
	if to == "peoples_republic":
		p["socialist"] = true
	if to == "republic":
		p["republic_since"] = year
	_new_ruler(p, year, false)
	var fame := 3 if p["superpower"] != "" or (to == "peoples_republic" and p["regions"].size() >= 4) else 2
	_figure(ruler_label(p), "revolutionary" if to in ["republic", "peoples_republic"] else "dictator", str(p["people"]), p["id"], year, fame,
			"Took power in %s in %d after %s." % [p["name"], year, cause], year - rng.rand_int(30, 55))
	if to == "dictatorship" or to == "junta":
		_event(year, "revolution", 2, "%s: %s fell, and %s ruled %s alone." % [
				_cap(cause), from, ruler_label(p), p["name"]], [p["id"]], [])
	else:
		_event(year, "revolution", 2, "%s: %s became %s. %s took power." % [
				_cap(cause), from, _state_name(p), ruler_label(p)], [p["id"]], [])


## Provinces of p connected to start that leave with it: for a rising, those of
## the same people; for a colony, the connected colonies (up to a colony's size).
## Never the capital. Includes start.
func _breakaway(p: Dictionary, start: int, same_people: bool) -> Array:
	var limit := maxi(1, roundi(map.regions.size() / 60.0))
	var people := str(h.provinces[start]["people"])
	var result: Array = [start]
	var frontier: Array = [start]
	while not frontier.is_empty() and result.size() < limit:
		var current: int = frontier.pop_front()
		for n in map.region(current).get("neighbours", []):
			var ni := int(n)
			if result.has(ni) or ni == int(p["capital"]) or not p["regions"].has(ni):
				continue
			if same_people and str(h.provinces[ni]["people"]) != people:
				continue
			if not same_people and not p["colonies"].has(ni):
				continue
			result.append(ni)
			frontier.append(ni)
			if result.size() >= limit:
				break
	return result


## How many provinces count as a small state on this map (1 on a map of ~110).
func _small_state() -> int:
	return maxi(1, roundi(map.regions.size() / 110.0))


func _decolonise(year: int) -> void:
	var chance := DECOLONISE_EARLY if year < 1956 else DECOLONISE_LATE
	if year >= 1975:
		chance = 1.0
	for p in h.alive_polities():
		for r in p["colonies"].duplicate():
			if not rng.chance(chance):
				continue
			var government: String = rng.weighted_pick(["republic", "peoples_republic", "kingdom", "junta", "dictatorship"], [42, 18, 16, 12, 12])
			if not p["colonies"].has(r):
				continue   # already freed with a neighbouring colony this year
			var free := _new_polity(r, government, year)
			free["colonial_master"] = p["name"]
			free["independence_year"] = year
			# A colony goes free as a whole: its connected colonial provinces.
			for other in _breakaway(p, r, false):
				_give(other, free)
			_figure(ruler_label(free), "father of the nation", str(free["people"]), free["id"], year, 2,
					"Led %s to independence from %s in %d." % [free["name"], p["name"], year], year - rng.rand_int(30, 55))
			if rng.chance(INDEPENDENCE_WAR):
				var war_name := "the %s War of Independence" % free["adjective"]
				free["wars"].append(war_name)
				p["wars"].append(war_name)
				_event(year, "independence", 2, "After %s, %s won its freedom from %s as %s." % [
						war_name, h.province_name(r), p["name"], _state_name(free)], [p["id"], free["id"]], [r])
			else:
				_event(year, "independence", 2, "%s gave %s its independence, as the new state of %s." % [
						p["name"], h.province_name(r), free["name"]], [p["id"], free["id"]], [r])


func _coups(year: int) -> void:
	for p in h.alive_polities():
		if p["superpower"] != "":
			continue
		var chance := COUP_BASE
		if int(p["independence_year"]) >= 1945:
			chance += COUP_YOUNG_STATE
		if int(p["coups"]) > 0:
			chance += COUP_TRAP
		if p["government"] == "peoples_republic":
			chance *= 0.25
		elif _is_monarchy(p["government"]):
			chance *= 0.4
		if not rng.chance(chance):
			continue
		_end_reign(p, year, "overthrown")
		p["government"] = "junta" if rng.chance(0.65) else "dictatorship"
		p["coups"] = int(p["coups"]) + 1
		p["coup_years"].append(year)
		_new_ruler(p, year, false)
		_figure(ruler_label(p), "coup leader", str(p["people"]), p["id"], year, 1,
				"Seized power in %s in the coup of %d." % [p["name"], year], year - rng.rand_int(35, 55))
		_event(year, "coup", 2, "Coup d'état in %s: %s seized power." % [p["name"], ruler_label(p)], [p["id"]], [])


func _finish() -> void:
	h.events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["year"]) < int(b["year"]))


# --- Peoples -----------------------------------------------------------------

## How states treat the peoples they rule over.
func _peoples(year: int) -> void:
	var at_war := {}
	for w in _wars:
		at_war[w["a"]] = true
		at_war[w["b"]] = true
	for gw in _great_wars:
		if year >= int(gw["start"]) and year <= int(gw["end"]):
			for id in gw.get("a", []) + gw.get("b", []):
				at_war[id] = true
	for p in h.alive_polities():
		for r in p["regions"]:
			var province: Dictionary = h.provinces[r]
			if province["people"] == p["people"]:
				province["oppression"] = maxf(float(province["oppression"]) - OPPRESSION_DECAY * 2.0, 0.0)
				continue
			province["oppression"] = maxf(float(province["oppression"]) - OPPRESSION_DECAY, 0.0)
			var people: Dictionary = h.peoples[province["people"]]
			if rng.chance(_repression_chance(p, province, at_war.has(p["id"]))):
				_repress(p, r, people, year, at_war.has(p["id"]))
			elif float(province["oppression"]) > 20.0 and rng.chance(_concession_chance(p)):
				province["oppression"] = maxf(float(province["oppression"]) - CONCESSION_STEP, 0.0)
				var act := str(rng.pick(_by_era(CONCESSIONS, year)))
				_event(year, "concession", 1, "%s %s." % [p["name"], _fill(act, people, province)], [p["id"]], [r])
			if year >= 1800 and year <= 1910 and int(people["awakened"]) == 0 and rng.chance(AWAKENING):
				_awaken(people, r, year)


func _repression_chance(p: Dictionary, province: Dictionary, at_war: bool) -> float:
	var c := REPRESSION
	match str(p["government"]):
		"empire":
			c *= 1.5
		"dictatorship", "junta", "peoples_republic":
			c *= 1.8
		"republic":
			c *= 0.6 if _year >= 1800 else 1.0
	c *= 1.0 + 0.5 * int(province["uprisings"])
	if at_war:
		c *= 2.0
	return c


func _concession_chance(p: Dictionary) -> float:
	match str(p["government"]):
		"republic":
			return CONCESSION * (2.0 if _year >= 1848 else 1.0)
		"dictatorship", "junta":
			return 0.0
	return CONCESSION


func _repress(p: Dictionary, r: int, people: Dictionary, year: int, at_war: bool) -> void:
	var province: Dictionary = h.provinces[r]
	province["oppression"] = minf(float(province["oppression"]) + REPRESSION_STEP, 100.0)
	if year >= 1900 and at_war and rng.chance(MASSACRE_SHARE):
		var butcher := _oppressor(p, r, year)
		_event(year, "massacre", 3, "In the war, %s's forces under %s killed thousands of %s in %s." % [
				p["name"], butcher["name"], people["name"].trim_prefix("the "), province["name"]], [p["id"]], [r])
		return
	var act := str(rng.pick(_by_era(REPRESSION_ACTS, year)))
	var importance := 2 if float(province["oppression"]) >= 70.0 else 1
	_event(year, "repression", importance, "%s %s." % [p["name"], _fill(act, people, province)], [p["id"]], [r])


## A notorious official remembered for repression.
func _oppressor(p: Dictionary, r: int, year: int) -> Dictionary:
	var culture := data.get_entry("cultures", p["culture"])
	var title := "General" if year >= 1800 else "Governor"
	var f := _figure("%s %s" % [title, names.person_name(culture, "male")], "oppressor", str(p["people"]), p["id"], year, 2,
			"Remembered as the Butcher of %s for what was done there in %d." % [h.province_name(r), year], year - rng.rand_int(35, 55))
	return f


func _awaken(people: Dictionary, r: int, year: int) -> void:
	people["awakened"] = year
	var culture := data.get_entry("cultures", people["culture"])
	var role := "poet" if rng.chance(0.6) else "scholar"
	var f := _figure(names.person_name(culture, "female" if rng.chance(0.2) else "male"), role, people["id"], "", year, 2,
			"Gave the %s a voice: the %s of their national awakening." % [people["name"].trim_prefix("the "), role], year - rng.rand_int(25, 45))
	var work := "a book of poems in the %s language" % people["adjective"] if role == "poet" else "a history of the %s people" % people["adjective"]
	_event(year, "awakening", 2, "%s published %s. The %s began to speak of a nation of their own." % [
			f["name"], work, people["name"].trim_prefix("the ")], [], [r])


func _by_era(table: Dictionary, year: int) -> Array:
	var best := 1478
	for start in table:
		if year >= int(start) and int(start) >= best:
			best = int(start)
	return table[best]


func _fill(act: String, people: Dictionary, province: Dictionary) -> String:
	return act.replace("{target}", people["name"].trim_prefix("the ")).replace("{adj}", people["adjective"]).replace("{province}", province["name"])


# --- Figures -----------------------------------------------------------------

func _figure(name: String, role: String, people_id: String, polity_id: String, year: int, fame: int,
		deed: String, born: int = -1, died: int = -1) -> Dictionary:
	var f := {
		"id": "figure_%d" % _next_figure, "name": name, "role": role, "people": people_id, "polity": polity_id,
		"born": born if born > 0 else year - rng.rand_int(25, 55),
		"died": died if died > 0 else mini(year + rng.rand_int(3, 35), END_YEAR + 50),
		"fame": fame, "deeds": [] if deed == "" else [deed],
	}
	_next_figure += 1
	if int(f["died"]) > END_YEAR:
		f["died"] = 0   # still alive when the game starts
	h.figures[f["id"]] = f
	return f


## The rebel leader becomes the new state's first ruler.
func _make_founder(p: Dictionary, leader: Dictionary, year: int) -> void:
	var parts := str(leader["name"]).split(" ")
	var gender := str(leader.get("gender", "male"))
	p["ruler"]["given"] = parts[0]
	p["ruler"]["family"] = parts[-1] if parts.size() > 1 else ""
	p["ruler"]["name"] = leader["name"] if not _is_monarchy(p["government"]) else parts[0]
	p["ruler"]["gender"] = gender
	p["ruler"]["title"] = _title(p["government"], gender, year)
	p["ruler"]["from"] = year
	p["ruler"]["born"] = int(leader["born"])
	if _is_monarchy(p["government"]):
		p["dynasty"] = p["ruler"]["family"]
	leader["name"] = ruler_label(p)


# --- Helpers -----------------------------------------------------------------

## Moves a province to a new owner (as a colony or as a core province).
func _give(region: int, to: Dictionary, as_colony: bool = false) -> void:
	var previous := h.polity(_owner.get(region, ""))
	if not previous.is_empty():
		previous["regions"].erase(region)
		previous["colonies"].erase(region)
		if previous["regions"].is_empty() and int(previous["ended"]) < 0:
			_end_polity(previous, -1, "lost its last province")
		elif int(previous["capital"]) == region and not previous["regions"].is_empty():
			previous["capital"] = previous["regions"][0]
	_owner[region] = to["id"]
	to["regions"].append(region)
	if as_colony:
		to["colonies"].append(region)


func _end_polity(p: Dictionary, year: int, reason: String) -> void:
	if int(p["ended"]) >= 0:
		return
	var y := year if year >= 0 else _year
	p["ended"] = y
	p["end_reason"] = reason
	_end_reign(p, y, "fell")
	for w in _wars.duplicate():
		if w["a"] == p["id"] or w["b"] == p["id"]:
			_wars.erase(w)


func _group(p: Dictionary) -> String:
	return str(data.get_entry("cultures", p["culture"]).get("group", ""))


func _state_name(p: Dictionary) -> String:
	match p["government"]:
		"kingdom":
			return "the Kingdom of %s" % p["name"]
		"empire":
			return "the %s Empire" % p["adjective"]
		"republic":
			return "the Republic of %s" % p["name"]
		"peoples_republic":
			return "the People's Republic of %s" % p["name"]
		_:
			return str(p["name"])


func _list_names(side: Array) -> String:
	var n: Array = side.map(func(p: Dictionary) -> String: return p["name"])
	if n.size() == 1:
		return n[0]
	return "%s and %s" % [", ".join(n.slice(0, n.size() - 1)), n[-1]]


func _event(year: int, kind: String, importance: int, text: String, polity_ids: Array, regions: Array) -> void:
	h.events.append({"year": year, "kind": kind, "importance": importance, "text": text,
			"polities": polity_ids.duplicate(), "regions": regions.duplicate()})


static func _cap(text: String) -> String:
	return text.substr(0, 1).to_upper() + text.substr(1)
