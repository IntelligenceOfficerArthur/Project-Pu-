class_name CommunitySystem
extends RefCounted
## The intelligence community: where the service came from (its origin), how it
## is organised (one to three branches, each with an organisational form,
## duties and its own tradecraft), what it specialises in (capabilities), and
## how it lives: programmes that build capabilities, train and hire officers;
## capabilities that need renewing; dark money and its laundering; cuts the
## government demands when trust runs low; and reform after repeated failure.
## State is in Agency (and ServiceState.illicit). See GDD section 29.

signal community_changed()
signal report_received(report: Dictionary)
signal resources_changed()

const MAX_PROGRAMMES := 2
const CAPABILITY_COST := 120          ## thousands, x the level being reached
const CAPABILITY_DAYS := 60           ## x the level being reached
const TECHNICAL_CAP_SMALL := 2        ## technical capabilities in a small country
const SMALL_COUNTRY_MILLIONS := 10.0
const TRAINING_COST := 100
const TRAINING_DAYS := 90
const TRAINING_GAIN := 10.0
const MAX_TRADECRAFT := 90.0
const HIRING_COST := 150
const HIRING_DAYS := 60
const HIRING_HOURS := 6
const HIRING_DILUTION := 4.0
## Every month, a capability of level 2+ may need fresh money (equipment, people).
const RENEWAL_CHANCE := 0.05
const RENEWAL_DAYS := 60
const RENEWAL_COST := 50              ## thousands, x the level
const LAUNDER_RATE := 0.7
const LAUNDER_SKELETON := 0.25
const RESTRUCTURE_COST := 300
const RESTRUCTURE_TRUST := -3
const RESTRUCTURE_TURMOIL := 5.0
const RESTRUCTURE_DAYS := 365
## The government demands cuts below this trust, at most once a year.
const DOWNSIZE_TRUST := 25
const DOWNSIZE_DAYS := 30
const DOWNSIZE_GAP_DAYS := 365
const SCAPEGOAT_TRUST := 6
const CUT_TRUST := 8
const CUT_HOURS := 10
const REFUSE_TRUST := -4
## Layouts of the community: which duties each branch holds.
const LAYOUTS := [
	[["home", "foreign", "military", "signals"]],
	[["home"], ["foreign", "military", "signals"]],
	[["home"], ["foreign", "military"], ["signals"]],
]
const LAYOUT_NAMES := ["One service for everything", "A service at home, a service abroad", "Home, abroad, and a signals agency"]

var sim: Simulation
var data: DataRegistry
var politics: PoliticsSystem = null


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data


func _agency() -> Agency:
	return sim.session.agency


func _service() -> ServiceState:
	return sim.session.service


func _days(n: int) -> int:
	return n * GameSession.HOURS_PER_DAY


func _recompute() -> void:
	_agency().recompute(data, sim.session.world.get_character(sim.session.world.player_character_id))
	community_changed.emit()
	resources_changed.emit()


# --- Origins and forms ----------------------------------------------------------

## The great power that would pay a patron-funded service: the superpower of our
## bloc, or any superpower for the non-aligned. "" for a superpower itself.
func patron() -> Country:
	var home := sim.session.world.home_country()
	if home.is_superpower:
		return null
	var any: Country = null
	for c: Country in sim.session.world.countries.values():
		if c.is_superpower:
			if c.bloc == home.bloc:
				return c
			if any == null:
				any = c
	return any


func _fits(entry: Dictionary) -> bool:
	var regimes: Array = entry.get("regimes", [])
	if not regimes.is_empty() and not regimes.has(sim.session.world.home_country().regime_type):
		return false
	if entry.get("needs_patron", false) and patron() == null:
		return false
	return true


func available_origins() -> Array:
	return data.get_all("agency_origins").filter(_fits)


func available_forms() -> Array:
	return data.get_all("agency_forms").filter(_fits)


## Applies an origin at founding: branches, capabilities, money, trust, secrets.
## layout: -1 keeps the origin's own structure; forms overrides branch forms.
func apply_origin(origin_id: String, layout: int = -1, forms: Array = []) -> void:
	var o := data.get_entry("agency_origins", origin_id)
	if o.is_empty():
		return
	var agency := _agency()
	var service := _service()
	var adj := sim.session.world.home_country().adjective
	agency.origin = origin_id
	agency.branches.clear()
	for b: Dictionary in o.get("branches", []):
		var duties: Array[String] = []
		for d in b["duties"]:
			duties.append(str(d))
		agency.branches.append({"name": _named(str(b["name"]), adj), "form": str(b["form"]),
				"duties": duties, "tradecraft": float(b["tradecraft"])})
	if layout >= 0 and layout < LAYOUTS.size():
		_relayout(layout, forms)
	agency.capabilities.clear()
	var caps: Dictionary = o.get("capabilities", {})
	for id in caps:
		agency.capabilities[str(id)] = mini(int(caps[id]), cap_limit(str(id)))
	service.money = maxi(service.money + int(o.get("money", 0)), 0)
	service.trust = clampi(service.trust + int(o.get("trust", 0)), 10, 95)
	for what in o.get("skeletons", []):
		PoliticsSystem.record(service, 0, str(what), "illegal")
	_recompute()


static func _named(pattern: String, adjective: String) -> String:
	return pattern % adjective if pattern.contains("%s") else pattern


## Splits or merges the branches into a layout. Tradecraft carries over from
## whichever branch held each duty; forms come from `forms` or the old branch.
func _relayout(layout: int, forms: Array) -> void:
	var agency := _agency()
	var old: Array[Dictionary] = agency.branches.duplicate(true)
	var adj := sim.session.world.home_country().adjective
	agency.branches.clear()
	var groups: Array = LAYOUTS[layout]
	for i in groups.size():
		var duties: Array[String] = []
		for d in groups[i]:
			duties.append(str(d))
		var craft := 0.0
		var form := ""
		var name := ""
		for d in duties:
			var src := _holder(old, d)
			craft += float(src.get("tradecraft", 40.0))
			if form == "":
				form = str(src.get("form", "independent"))
				name = str(src.get("name", ""))
		craft /= maxf(duties.size(), 1.0)
		if i < forms.size() and str(forms[i]) != "" and _form_allowed(str(forms[i])):
			form = str(forms[i])
		if groups.size() > 1 or name == "":
			name = _branch_name(duties, adj)
		agency.branches.append({"name": name, "form": form, "duties": duties, "tradecraft": craft})


func _holder(branches: Array[Dictionary], duty: String) -> Dictionary:
	for b in branches:
		if (b["duties"] as Array).has(duty):
			return b
	return branches[0] if not branches.is_empty() else {}


func _form_allowed(form_id: String) -> bool:
	return available_forms().any(func(f: Dictionary) -> bool: return str(f["id"]) == form_id)


func _branch_name(duties: Array[String], adj: String) -> String:
	if duties.size() >= 3 and duties.has("home"):
		return "%s Intelligence Service" % adj
	if duties == ["home"]:
		return "%s State Security Office" % adj
	if duties == ["signals"]:
		return "%s Signals Agency" % adj
	return "%s Foreign Intelligence Service" % adj


## The current layout (index into LAYOUTS), or -1 if none matches.
func layout() -> int:
	for i in LAYOUTS.size():
		var groups: Array = LAYOUTS[i]
		if groups.size() != _agency().branches.size():
			continue
		var same := true
		for j in groups.size():
			var duties: Array = _agency().branches[j]["duties"]
			if duties.size() != (groups[j] as Array).size() or not (groups[j] as Array).all(func(d: Variant) -> bool: return duties.has(d)):
				same = false
		if same:
			return i
	return -1


func restructure_blocker(new_layout: int) -> String:
	if new_layout == layout():
		return "Already organised that way."
	if sim.session.tick - _agency().restructured < _days(RESTRUCTURE_DAYS):
		return "The last reorganisation is barely a year old."
	if _service().money < RESTRUCTURE_COST:
		return "Not enough money."
	return ""


## Reorganises the community in play: money, a little trust, and turmoil.
func restructure(new_layout: int, forms: Array = []) -> bool:
	if restructure_blocker(new_layout) != "":
		return false
	_service().money -= RESTRUCTURE_COST
	_service().trust = clampi(_service().trust + RESTRUCTURE_TRUST, 0, 100)
	_relayout(new_layout, forms)
	for b in _agency().branches:
		b["tradecraft"] = maxf(float(b["tradecraft"]) - RESTRUCTURE_TURMOIL, 10.0)
	_agency().restructured = sim.session.tick
	_report("The service reorganised", "The service is now organised as: %s." % LAYOUT_NAMES[new_layout].to_lower() +
			" Officers are still finding their desks; work will be a little rougher for a while.")
	_recompute()
	return true


func change_form_blocker(branch: int, form_id: String) -> String:
	if branch < 0 or branch >= _agency().branches.size():
		return "No such branch."
	if str(_agency().branches[branch]["form"]) == form_id:
		return "Already so."
	if not _form_allowed(form_id):
		return "Not possible here."
	if _service().money < RESTRUCTURE_COST:
		return "Not enough money."
	return ""


func change_form(branch: int, form_id: String) -> bool:
	if change_form_blocker(branch, form_id) != "":
		return false
	_service().money -= RESTRUCTURE_COST
	_service().trust = clampi(_service().trust + RESTRUCTURE_TRUST, 0, 100)
	var b: Dictionary = _agency().branches[branch]
	b["form"] = form_id
	b["tradecraft"] = maxf(float(b["tradecraft"]) - RESTRUCTURE_TURMOIL, 10.0)
	_report("%s reformed" % b["name"], "%s is now a %s." % [b["name"], str(data.get_entry("agency_forms", form_id).get("name", form_id)).to_lower()])
	_recompute()
	return true


# --- Capabilities and programmes ----------------------------------------------------

## Technical capabilities need a big country or a great power behind it.
func cap_limit(id: String) -> int:
	var c := data.get_entry("capabilities", id)
	var home := sim.session.world.home_country()
	if c.get("technical", false) and not home.is_superpower and home.population_millions < SMALL_COUNTRY_MILLIONS:
		return TECHNICAL_CAP_SMALL
	return Agency.MAX_CAPABILITY


func running(kind: String, target: String = "", branch: int = -1) -> bool:
	for p in _agency().programmes:
		if p["kind"] == kind and (target == "" or p.get("target", "") == target) and (branch < 0 or int(p["branch"]) == branch):
			return true
	return false


func capability_cost(id: String) -> int:
	return CAPABILITY_COST * (_agency().capability(id) + 1)


func capability_blocker(id: String) -> String:
	if data.get_entry("capabilities", id).is_empty():
		return "Unknown."
	if _agency().capability(id) >= cap_limit(id):
		return "As far as it can go here." if cap_limit(id) < Agency.MAX_CAPABILITY else "Already at its best."
	if running("capability", id):
		return "Already being built up."
	if _agency().programmes.size() >= MAX_PROGRAMMES:
		return "Two programmes are already running."
	if _service().money < capability_cost(id):
		return "Not enough money."
	return ""


func start_capability(id: String) -> bool:
	if capability_blocker(id) != "":
		return false
	var cost := capability_cost(id)
	_service().money -= cost
	var level := _agency().capability(id) + 1
	_agency().programmes.append({"kind": "capability", "target": id, "branch": 0, "cost": cost,
			"done": sim.session.tick + _days(roundi(CAPABILITY_DAYS * level * sim.session.mod("programme_mult", 1.0)))})
	community_changed.emit()
	resources_changed.emit()
	return true


func training_blocker(branch: int) -> String:
	if branch < 0 or branch >= _agency().branches.size():
		return "No such branch."
	if float(_agency().branches[branch]["tradecraft"]) >= MAX_TRADECRAFT:
		return "As good as officers get."
	if running("training", "", branch):
		return "Already in training."
	if _agency().programmes.size() >= MAX_PROGRAMMES:
		return "Two programmes are already running."
	if _service().money < TRAINING_COST:
		return "Not enough money."
	return ""


func start_training(branch: int) -> bool:
	if training_blocker(branch) != "":
		return false
	_service().money -= TRAINING_COST
	_agency().programmes.append({"kind": "training", "target": "", "branch": branch, "cost": TRAINING_COST,
			"done": sim.session.tick + _days(roundi(TRAINING_DAYS * sim.session.mod("programme_mult", 1.0)))})
	community_changed.emit()
	resources_changed.emit()
	return true


func hiring_blocker(branch: int) -> String:
	if branch < 0 or branch >= _agency().branches.size():
		return "No such branch."
	if running("hiring", "", branch):
		return "A hiring campaign is already on."
	if _agency().programmes.size() >= MAX_PROGRAMMES:
		return "Two programmes are already running."
	if _service().money < HIRING_COST:
		return "Not enough money."
	return ""


## More officers (man-hours), but new men lower the branch's average craft.
func start_hiring(branch: int) -> bool:
	if hiring_blocker(branch) != "":
		return false
	_service().money -= HIRING_COST
	_agency().programmes.append({"kind": "hiring", "target": "", "branch": branch, "cost": HIRING_COST,
			"done": sim.session.tick + _days(roundi(HIRING_DAYS * sim.session.mod("programme_mult", 1.0)))})
	community_changed.emit()
	resources_changed.emit()
	return true


func _finish(p: Dictionary) -> void:
	var agency := _agency()
	match str(p["kind"]):
		"capability":
			var id := str(p["target"])
			agency.capabilities[id] = mini(agency.capability(id) + 1, cap_limit(id))
			var c := data.get_entry("capabilities", id)
			_report("Programme complete: %s" % c.get("name", id),
					"The service's %s is now %s. %s" % [str(c.get("name", id)).to_lower(), level_words(agency.capability(id)), c.get("description", "")])
		"training":
			var b: Dictionary = agency.branches[clampi(int(p["branch"]), 0, agency.branches.size() - 1)]
			b["tradecraft"] = minf(float(b["tradecraft"]) + TRAINING_GAIN, MAX_TRADECRAFT)
			_report("Training complete: %s" % b["name"], "The officers of %s have finished their course. Their craft is now %s." % [b["name"], craft_words(float(b["tradecraft"]))])
		"hiring":
			var b: Dictionary = agency.branches[clampi(int(p["branch"]), 0, agency.branches.size() - 1)]
			var rebuilt := mini(agency.cut_hours, HIRING_HOURS)
			agency.cut_hours -= rebuilt
			agency.hired_hours += HIRING_HOURS - rebuilt
			b["tradecraft"] = maxf(float(b["tradecraft"]) - HIRING_DILUTION, 10.0)
			_report("New officers: %s" % b["name"], "A new intake has joined %s: more hands, though green ones. Their craft is now %s." % [b["name"], craft_words(float(b["tradecraft"]))])
	_recompute()


# --- Monthly ----------------------------------------------------------------------

func on_day(_sim: Simulation) -> void:
	var agency := _agency()
	var done: Array[Dictionary] = []
	for p in agency.programmes:
		if sim.session.tick >= int(p["done"]):
			done.append(p)
	for p in done:
		agency.programmes.erase(p)
		_finish(p)
	for id in agency.renewals.keys():
		if sim.session.tick >= int(agency.renewals[id]):
			agency.renewals.erase(id)
			agency.capabilities[id] = maxi(agency.capability(id) - 1, 0)
			var c := data.get_entry("capabilities", str(id))
			_report("Run down: %s" % c.get("name", id), "Without the money it needed, the service's %s has run down. It is now %s." % [
					str(c.get("name", id)).to_lower(), level_words(agency.capability(str(id)))])
			_recompute()
	if not agency.downsizing.is_empty() and sim.session.tick - int(agency.downsizing["since"]) >= _days(DOWNSIZE_DAYS):
		answer_downsizing("refuse")


func on_month(_sim: Simulation) -> void:
	var agency := _agency()
	var service := _service()
	var rng := sim.session.rng
	# Dark money and a patron's envelopes.
	var dark := int(sim.session.mod("illicit_income", 0.0))
	if dark > 0:
		service.illicit += dark
	var patron_money := int(sim.session.mod("patron_money", 0.0))
	if patron_money > 0 and patron() != null:
		service.money += patron_money
	# Capabilities that need fresh money.
	for id in agency.capabilities:
		if agency.capability(id) >= 2 and not agency.renewals.has(id) and rng.chance(RENEWAL_CHANCE):
			agency.renewals[id] = sim.session.tick + _days(RENEWAL_DAYS)
			var c := data.get_entry("capabilities", str(id))
			_report("Needs money: %s" % c.get("name", id), "The service's %s needs %s within %d days (%s), or it will run down." % [
					str(c.get("name", id)).to_lower(), _m(renewal_cost(str(id))), RENEWAL_DAYS, _renewal_reason(str(id))])
	if sim.session.date.month == 1:
		_director_year()
	# The government's patience.
	if agency.downsizing.is_empty() and service.trust < DOWNSIZE_TRUST and sim.session.tick - agency.last_downsizing >= _days(DOWNSIZE_GAP_DAYS):
		agency.downsizing = {"since": sim.session.tick}
		agency.last_downsizing = sim.session.tick
		_report("The government demands cuts", "The government's confidence in the service is low, and it wants heads or savings. The Director may offer a scapegoat, accept cuts in the officer corps, or refuse. An answer is expected within %d days." % DOWNSIZE_DAYS,
				{"stamp": "DEMAND"})
	resources_changed.emit()


## Officers grow by doing: a clean operation raises the craft of the branch
## that ran it a little; the Director may sharpen their flair. A blown one
## dents the Director's standing.
const CRAFT_FROM_SUCCESS := 1.0
const FLAIR_CHANCE := 0.3


static func learn_by_doing(session: GameSession, data_registry: DataRegistry, duty: String, success: bool) -> void:
	var agency := session.agency
	var chief := session.world.get_character(session.world.player_character_id)
	if success:
		if not agency.branches.is_empty():
			var b: Dictionary = agency.branches[agency.branch_for(duty)]
			b["tradecraft"] = minf(float(b["tradecraft"]) + CRAFT_FROM_SUCCESS, MAX_TRADECRAFT)
		if chief != null and chief.has_attribute("flair") and session.rng.chance(FLAIR_CHANCE):
			chief.attributes["flair"] = mini(chief.get_attribute("flair") + 1, 100)
	elif chief != null and chief.has_attribute("standing"):
		chief.attributes["standing"] = maxi(chief.get_attribute("standing") - 1, 0)
	agency.recompute(data_registry, chief)


## A year in office: two of the Director's attributes grow by 1 to 3.
func _director_year() -> void:
	var chief := sim.session.world.get_character(sim.session.world.player_character_id)
	if chief == null or not chief.has_attribute("standing"):
		return
	var ids: Array = Agency.DIRECTOR_ATTRIBUTES.duplicate()
	sim.session.rng.shuffle(ids)
	var grown: Array[String] = []
	for id in ids.slice(0, 2):
		var gain := sim.session.rng.rand_int(1, 3)
		chief.attributes[id] = mini(chief.get_attribute(id) + gain, 100)
		grown.append("%s %+d (now %d)" % [data.get_entry("character_attributes", id).get("name", id), gain, chief.get_attribute(id)])
	sim.session.knowledge.set_exact(chief.id, data.get_entry("character_attributes", ids[0]), chief.get_attribute(ids[0]))
	sim.session.knowledge.set_exact(chief.id, data.get_entry("character_attributes", ids[1]), chief.get_attribute(ids[1]))
	_report("A year in office", "Another year at the head of the service has taught the Director something: %s." % ", ".join(grown))
	_recompute()


func _renewal_reason(id: String) -> String:
	return {"signals": "new receivers and cipher machines", "science": "laboratory equipment", "direct_action": "weapons and safe houses",
			"irregular": "the camps and the smugglers' pay", "finance": "a front company in trouble", "press": "friendly editors' expenses",
			"military": "attachés' expenses", "persuasion": "the recruiters' expenses", "politics": "dinners and favours",
			"criminal": "the laboratory and the archives", "ideology": "the schools and the lecturers", "deep_state": "our people's pensions"}.get(id, "running costs")


func renewal_cost(id: String) -> int:
	return RENEWAL_COST * _agency().capability(id)


func renew_blocker(id: String) -> String:
	if not _agency().renewals.has(id):
		return "Nothing is due."
	if _service().money < renewal_cost(id):
		return "Not enough money."
	return ""


func renew(id: String) -> bool:
	if renew_blocker(id) != "":
		return false
	_service().money -= renewal_cost(id)
	_agency().renewals.erase(id)
	community_changed.emit()
	resources_changed.emit()
	return true


# --- Dark money ---------------------------------------------------------------------

func launder_blocker() -> String:
	return "No dark money to launder." if _service().illicit <= 0 else ""


## Moves all dark money into the official funds, at a loss, and maybe a trail.
func launder() -> int:
	if launder_blocker() != "":
		return 0
	var amount := _service().illicit
	var clean := roundi(amount * LAUNDER_RATE)
	_service().illicit = 0
	_service().money += clean
	if sim.session.rng.chance(LAUNDER_SKELETON):
		PoliticsSystem.record(_service(), sim.session.tick, "laundered %s of dark money through a front company" % _m(amount), "illegal")
	resources_changed.emit()
	return clean


# --- Cuts and reform ------------------------------------------------------------------

func downsizing_pending() -> bool:
	return not _agency().downsizing.is_empty()


## scapegoat: an officer is thrown out; cut: fewer officers; refuse.
func answer_downsizing(how: String) -> bool:
	var agency := _agency()
	if agency.downsizing.is_empty():
		return false
	var service := _service()
	var world := sim.session.world
	var lines: Array[String] = []
	match how:
		"scapegoat":
			var officers := world.characters_in(world.home_country_id).filter(func(c: Character) -> bool:
				return c.status == "active" and c.role == "intelligence_officer" and c.id != world.player_character_id)
			var deputy := politics.deputy() if politics != null else null
			officers = officers.filter(func(c: Character) -> bool: return deputy == null or c.id != deputy.id)
			if not officers.is_empty():
				var c: Character = sim.session.rng.pick(officers)
				c.status = "retired"
				lines.append("%s has been dismissed and blamed for the service's failures." % c.display_name())
			else:
				lines.append("A junior officer has been dismissed and blamed for the service's failures.")
			service.trust = clampi(service.trust + SCAPEGOAT_TRUST, 0, 100)
			for c: Character in world.characters_in(world.home_country_id):
				if c.status == "active" and c.role == "intelligence_officer":
					sim.session.actors.grievance[c.id] = minf(float(sim.session.actors.grievance.get(c.id, 50.0)) + 10.0, 100.0)
			lines.append("The government is satisfied, for now. The officers are not.")
		"cut":
			agency.cut_hours += CUT_HOURS
			service.trust = clampi(service.trust + CUT_TRUST, 0, 100)
			lines.append("The officer corps has been cut by %d man-hours a week. The government is satisfied, for now." % CUT_HOURS)
		_:
			service.trust = clampi(service.trust + REFUSE_TRUST, 0, 100)
			lines.append("The service has refused the government's demand. Its confidence has fallen further.")
	agency.downsizing = {}
	_report("Cuts: the answer", " ".join(lines))
	_recompute()
	return true


## After repeated failure the government does not abolish the service but
## remakes it: one ministry branch, purged files, weaker capabilities and craft.
static func reform(session: GameSession, data: DataRegistry) -> String:
	var agency := session.agency
	agency.reforms += 1
	var craft := 0.0
	for b in agency.branches:
		craft += float(b["tradecraft"])
	craft = craft / maxf(agency.branches.size(), 1.0) - 15.0
	var form := "ministry"
	agency.branches.clear()
	var duties: Array[String] = []
	duties.assign(Agency.DUTIES)
	agency.branches.append({"name": "%s Directorate of State Intelligence" % session.world.home_country().adjective, "form": form,
			"duties": duties, "tradecraft": maxf(craft, 20.0)})
	for id in agency.capabilities:
		agency.capabilities[id] = maxi(int(agency.capabilities[id]) - 1, 0)
	agency.programmes.clear()
	agency.renewals.clear()
	agency.downsizing = {}
	agency.cut_hours = 0
	agency.hired_hours = 0
	for s in session.service.skeletons:
		s["out"] = true   # the files were burned in the purge
	agency.dismissals = 1
	return "The government has not abolished the service but remade it: it is now a single directorate under a ministry, its files purged, its specialists scattered."


static func _m(thousands: int) -> String:
	return "%.2fM" % (thousands / 1000.0)


# --- Words --------------------------------------------------------------------------

## "2/3 (capable)": the number first, the word after.
static func level_words(level: int) -> String:
	var l := clampi(level, 0, Agency.MAX_CAPABILITY)
	return "%d/%d (%s)" % [l, Agency.MAX_CAPABILITY, ["absent", "basic", "capable", "excellent"][l]]


## "62 (experienced)": the officers' tradecraft out of 100, then a word.
static func craft_words(craft: float) -> String:
	return "%d (%s)" % [roundi(craft), _craft_word(craft)]


static func _craft_word(craft: float) -> String:
	if craft >= 75.0:
		return "first-rate"
	if craft >= 60.0:
		return "experienced"
	if craft >= 45.0:
		return "competent"
	if craft >= 30.0:
		return "green"
	return "amateurish"


func _report(title: String, body: String, extra: Dictionary = {}) -> void:
	var fields := {"kind": "order"}
	fields.merge(extra, true)
	var report := sim.session.knowledge.add_report(sim.session.tick, "", title, body, fields)
	report_received.emit(report)
