class_name HistoryGenerator
extends RefCounted
## Simulates the world's history year by year from 1478 to 1977, in the spirit
## of Dwarf Fortress's world generation. What survives in 1977 is the world the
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
## All randomness comes from the given GameRandom, so a seed gives the same history.

const START_YEAR := History.START_YEAR
const END_YEAR := History.END_YEAR

## Chances per polity per year unless stated.
const MONARCH_DEATH := 0.035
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
	var culture_ids: Array = data.get_all("cultures").map(func(c: Dictionary) -> String: return c["id"])
	rng.shuffle(culture_ids)
	var main := {}
	var second := {}
	var k := 0
	for r in map.regions:
		var continent: int = r["continent"]
		if not main.has(continent):
			main[continent] = culture_ids[k % culture_ids.size()]
			second[continent] = rng.pick(culture_ids)
			k += 1
	var used := {}
	for r in map.regions:
		var culture_id: String = main[r["continent"]] if rng.chance(0.75) else second[r["continent"]]
		var culture := data.get_entry("cultures", culture_id)
		var province := names.city_name(culture)
		for attempt in 20:
			if not used.has(province):
				break
			province = names.city_name(culture)
		used[province] = true
		h.provinces[int(r["index"])] = {"name": province, "culture": culture_id, "continent": int(r["continent"])}


func _setup_polities() -> void:
	var order: Array = map.regions.map(func(r: Dictionary) -> int: return int(r["index"]))
	rng.shuffle(order)
	for start in order:
		if _owner.has(start):
			continue
		var size: int = rng.weighted_pick([1, 2, 3, 4, 5], [35, 30, 20, 10, 5])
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
		if regions.size() >= 4:
			government = "empire"
		elif rng.chance(0.1):
			government = "republic"
		var p := _new_polity(start, government, START_YEAR)
		for r in regions:
			_give(r, p)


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
	p["ruler"] = {
		"given": given, "family": family, "gender": gender, "name": display,
		"title": _title(p["government"], gender, year), "from": year, "gains": 0, "losses": 0,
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
		"name": r["name"], "given": r["given"], "title": r["title"], "from": r["from"], "to": year,
		"epithet": epithet, "how": how,
	})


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
		if _is_monarchy(g):
			if rng.chance(MONARCH_DEATH):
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
		elif rng.chance(STRONGMAN_FALL):
			_end_reign(p, year, "died")
			_new_ruler(p, year, false)


func _succession_crisis(p: Dictionary, year: int, old_ruler: String) -> void:
	_new_ruler(p, year, false)
	var outer: Array = p["regions"].filter(func(r: int) -> bool: return r != int(p["capital"]) and not p["colonies"].has(r))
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
	if loser["regions"].size() == 1 and _strength(winner) > ANNEX_RATIO * _strength(loser):
		var region: int = loser["regions"][0]
		_give(region, winner)
		winner["ruler"]["gains"] = int(winner["ruler"]["gains"]) + 1
		_end_polity(loser, year, "annexed by " + winner["name"])
		_event(year, "annexation", 2, "%s ended in the defeat of %s, which was annexed by %s." % [
				_cap(war_name), loser["name"], winner["name"]], [winner["id"], loser["id"]], [region])
		return
	var border: Array = loser["regions"].filter(func(r: int) -> bool:
		if r == int(loser["capital"]):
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
	_event(year, "great_war", 3, "%s ended in victory for %s." % [_cap(gw["name"]), _list_names(winners)],
			gw["a"] + gw["b"], [])
	for loser in losers:
		# Lost provinces: peoples of other cultures go free, colonies change hands.
		for r in loser["regions"].duplicate():
			if r == int(loser["capital"]):
				continue
			if loser["colonies"].has(r):
				if rng.chance(0.5):
					_give(r, rng.pick(winners), true)
			elif h.provinces[r]["culture"] != loser["culture"] and rng.chance(0.6):
				var freed := _new_polity(r, "republic", year)
				_give(r, freed)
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


func _choose_superpowers(year: int, winners: Array) -> void:
	var by_strength := h.alive_polities()
	by_strength.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _strength(x) > _strength(y))
	var west := {}
	var east := {}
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
			if int(r["continent"]) == home_continent or not r["coastal"] or owner.is_empty() or owner == p:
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
	var chance := 0.004
	if year >= 1789:
		chance = 0.012
	if year >= 1914:
		chance = 0.018
	for p in h.alive_polities():
		for r in p["regions"].duplicate():
			if r == int(p["capital"]) or h.provinces[r]["culture"] == p["culture"]:
				continue
			var c := chance * (0.4 if p["colonies"].has(r) and year < 1900 else 1.0)
			if p["superpower"] != "":
				c *= 0.3
			if not rng.chance(c):
				continue
			var free := _new_polity(r, "republic" if year >= 1789 else "kingdom", year)
			free["independence_year"] = year
			if p["colonies"].has(r):
				free["colonial_master"] = p["name"]
			_give(r, free)
			p["ruler"]["losses"] = int(p["ruler"]["losses"]) + 1
			_event(year, "rebellion", 2, "The people of %s rose against %s and founded %s." % [
					h.province_name(r), p["name"], _state_name(free)], [p["id"], free["id"]], [r])


func _unify(year: int) -> void:
	for p in h.alive_polities():
		if int(p["ended"]) >= 0 or p["regions"].size() > 3 or not rng.chance(UNIFY):
			continue
		for other in _neighbours_of(p):
			if other["culture"] == p["culture"] and other["superpower"] == "" and other["regions"].size() <= 3 \
					and int(other["ended"]) < 0:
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
	if to == "dictatorship" or to == "junta":
		_event(year, "revolution", 2, "%s: %s fell, and %s ruled %s alone." % [
				_cap(cause), from, ruler_label(p), p["name"]], [p["id"]], [])
	else:
		_event(year, "revolution", 2, "%s: %s became %s. %s took power." % [
				_cap(cause), from, _state_name(p), ruler_label(p)], [p["id"]], [])


func _decolonise(year: int) -> void:
	var chance := DECOLONISE_EARLY if year < 1956 else DECOLONISE_LATE
	if year >= 1975:
		chance = 1.0
	for p in h.alive_polities():
		for r in p["colonies"].duplicate():
			if not rng.chance(chance):
				continue
			var government: String = rng.weighted_pick(["republic", "peoples_republic", "kingdom", "junta", "dictatorship"], [42, 18, 16, 12, 12])
			var free := _new_polity(r, government, year)
			free["colonial_master"] = p["name"]
			free["independence_year"] = year
			_give(r, free)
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
		_event(year, "coup", 2, "Coup d'état in %s: %s seized power." % [p["name"], ruler_label(p)], [p["id"]], [])


func _finish() -> void:
	h.events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["year"]) < int(b["year"]))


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
