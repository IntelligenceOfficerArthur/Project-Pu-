class_name ActorSystem
extends RefCounted
## Actors with goals (GDD section 2.2). Every month, people's grievances shift
## and some start plans; every day, plans whose current step is due advance.
## Plans leave traces (for milestone C) and, when they complete, change the
## world: a coup topples the government, a foreign agent leaks secrets, a rival
## turns the leader against the Director.
##
## Treason is a big leap (see Motives): most ambition ends in legal intrigue,
## and even real conspiracies often fall apart on their own.

signal news(report: Dictionary)
## An actor left a trace: {tick, plan_id, character_id, kind}. The service may notice it.
signal trace_left(trace: Dictionary)
## Trust or other service values changed.
signal service_changed()
## A coup succeeded. If the Director was replaced, the session's end_reason is set.
signal government_changed(old_leader_id: String, new_leader_id: String)

const PLOT_ROLES := ["general", "military_intelligence_chief", "police_chief", "minister"]
const JOIN_ROLES := ["general", "military_intelligence_chief", "police_chief", "minister", "intelligence_officer"]
const RIVAL_ROLES := ["minister", "intelligence_officer", "military_intelligence_chief"]
const MILITARY_ROLES := ["general", "military_intelligence_chief", "police_chief"]

const GRIEVANCE_DRIFT := 0.15
const GRIEVANCE_NOISE := 4.0
## Each month, a small chance that someone suffers a career setback.
const SETBACK_CHANCE := 0.04
const SETBACK_GRIEVANCE := 25.0

const COUP_START_CHANCE := 0.12
const RIVAL_START_CHANCE := 0.12
const RIVAL_AMBITION := 60
const RIVAL_GRIEVANCE := 40.0
## Rivals only move when the Director looks weak, and the leader brushes them
## off if trust is high by the time they push.
const RIVAL_TRUST_BELOW := 55
const RIVAL_IGNORED_AT_TRUST := 60
## After an intrigue, the same person waits a year, anyone else six months.
const RIVAL_PERSONAL_COOLDOWN_DAYS := 365
const RIVAL_GLOBAL_COOLDOWN_DAYS := 180
const FOREIGN_START_CHANCE := 0.25
const MAX_AGENTS_PER_SERVICE := 2

const NERVE_LOSS := 0.05
const NERVE_LOSS_TIMID := 0.15
const SOUND_OUT_EXPOSURE := 0.06
const PREPARE_EXPOSURE_PER_MEMBER := 0.04
const RECRUIT_APPROACHES := 3
const SPONSOR_CHANCE := 0.5
const LEAK_CHANCE := 0.15

const TRUST_RIVAL_PUSH := -10
const TRUST_PLOT_FOUND_BY_OTHERS := -5
const TRUST_COUP_FAILED := -10
## Leaks are mild until the player can hunt agents (milestones C and D).
const TRUST_LEAK := -2
const KEEP_DIRECTOR_CHANCE := 0.45
const KEPT_DIRECTOR_TRUST := 40

var sim: Simulation
var data: DataRegistry
var characters: CharacterGenerator


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data
	characters = CharacterGenerator.new(p_sim.session.rng, p_data)


func _state() -> ActorState:
	return sim.session.actors


func _world() -> World:
	return sim.session.world


## Sets everyone's starting grievance. Call once for a new game.
func initialize() -> void:
	for c in _home_people():
		_state().grievance[c.id] = clampf(baseline(c) + sim.session.rng.rand_normal(0.0, 8.0), 0.0, 100.0)


func grievance_of(c: Character) -> float:
	return float(_state().grievance.get(c.id, baseline(c)))


## Where a person's grievance settles: their own nature, plus the country's
## habits (an army that has seized power before is quicker to resent).
func baseline(c: Character) -> float:
	var g := Motives.grievance_baseline(c)
	if MILITARY_ROLES.has(c.role):
		g += sim.session.mod("army_grievance", 0.0)
	return g


# --- Simulation hooks --------------------------------------------------------

func on_month(_sim: Simulation) -> void:
	_update_grievances()
	_maybe_start_coup_plot()
	_maybe_start_rivalry()
	_maybe_start_foreign_recruitment()


func on_day(_sim: Simulation) -> void:
	for plan in _state().active_plans():
		if int(plan["step_due"]) <= sim.session.tick and plan["status"] == "active":
			_resolve_step(plan)


# --- Motives -----------------------------------------------------------------

## Active people at home who can act: not the leader, not the player.
func _home_people() -> Array[Character]:
	var world := _world()
	var leader_id := world.home_country().leader_id
	var result: Array[Character] = []
	for c in world.characters_in(world.home_country_id):
		if c.status == "active" and c.id != leader_id and c.id != world.player_character_id:
			result.append(c)
	return result


func _update_grievances() -> void:
	var rng := sim.session.rng
	for c in _home_people():
		var g := grievance_of(c)
		g += (baseline(c) - g) * GRIEVANCE_DRIFT + rng.rand_normal(0.0, GRIEVANCE_NOISE)
		if rng.chance(SETBACK_CHANCE):
			g += SETBACK_GRIEVANCE
			_trace(0, c.id, "passed_over")
		_state().grievance[c.id] = clampf(g, 0.0, 100.0)


# --- Starting plans ----------------------------------------------------------

func _free(c: Character) -> bool:
	return _state().plan_involving(c.id).is_empty()


func _maybe_start_coup_plot() -> void:
	if not _state().active_plans("coup_plot").is_empty():
		return
	for c in _home_people():
		if PLOT_ROLES.has(c.role) and _free(c) and Motives.would_plot_coup(c, grievance_of(c)) \
				and sim.session.rng.chance(COUP_START_CHANCE):
			start_plan("coup_plot", c.id)
			return


func _maybe_start_rivalry() -> void:
	if not _state().active_plans("undermine_director").is_empty() or sim.session.service.trust >= RIVAL_TRUST_BELOW:
		return
	var now := sim.session.tick
	var day := GameSession.HOURS_PER_DAY
	var recent_owners := {}
	for p: Dictionary in _state().plans.values():
		if p["type"] != "undermine_director":
			continue
		var age := now - int(p["started"])
		if age < RIVAL_GLOBAL_COOLDOWN_DAYS * day:
			return
		if age < RIVAL_PERSONAL_COOLDOWN_DAYS * day:
			recent_owners[p["owner_id"]] = true
	for c in _home_people():
		if recent_owners.has(c.id):
			continue
		if RIVAL_ROLES.has(c.role) and _free(c) and c.get_attribute("ambition") >= RIVAL_AMBITION \
				and grievance_of(c) >= RIVAL_GRIEVANCE and sim.session.rng.chance(RIVAL_START_CHANCE):
			start_plan("undermine_director", c.id)
			return


## Superpower services hostile to the home country try to recruit officials.
func _maybe_start_foreign_recruitment() -> void:
	var world := _world()
	var home := world.home_country()
	for g: Group in world.groups.values():
		if g.type_id != "foreign_service":
			continue
		var service_country := world.get_country(g.country_id)
		if service_country.bloc == home.bloc:
			continue
		var running := _state().active_plans("recruit_official").filter(
				func(p: Dictionary) -> bool: return p["sponsor_id"] == service_country.id)
		if running.size() >= MAX_AGENTS_PER_SERVICE or not sim.session.rng.chance(FOREIGN_START_CHANCE * sim.session.mod("recruit_mult", 1.0)):
			continue
		var candidates: Array = []
		var weights: Array = []
		for c in _home_people():
			if c.secret_employer == "" and _free(c):
				candidates.append(c)
				weights.append(pow(Motives.espionage_readiness(c) / 10.0, 2))
		var target: Character = sim.session.rng.weighted_pick(candidates, weights)
		if target != null:
			start_plan("recruit_official", g.commander_id, {"target_id": target.id, "sponsor_id": service_country.id})


func start_plan(type: String, owner_id: String, extra: Dictionary = {}) -> Dictionary:
	var plan := {
		"id": _state().new_plan_id(), "type": type, "owner_id": owner_id,
		"target_id": str(extra.get("target_id", "")), "sponsor_id": str(extra.get("sponsor_id", "")),
		"members": [], "step": 0, "step_due": 0, "status": "active", "started": sim.session.tick, "log": [],
	}
	_state().plans[plan["id"]] = plan
	_schedule_step(plan)
	_log(plan, "Plan started.")
	return plan


func _steps(plan: Dictionary) -> Array:
	return data.get_entry("actor_plans", plan["type"]).get("steps", [])


func _schedule_step(plan: Dictionary) -> void:
	var step: Dictionary = _steps(plan)[plan["step"]]
	var days: Array = step.get("days", [1, 1])
	plan["step_due"] = sim.session.tick + sim.session.rng.rand_int(int(days[0]), int(days[1])) * GameSession.HOURS_PER_DAY


# --- Advancing plans ---------------------------------------------------------

func _resolve_step(plan: Dictionary) -> void:
	var steps := _steps(plan)
	var step: Dictionary = steps[plan["step"]]
	var actor_id: String = plan["target_id"] if plan["type"] == "recruit_official" else plan["owner_id"]
	# Someone who knows they are watched lies low: the step waits.
	if _state().is_alerted(actor_id, sim.session.tick) and step["id"] != "launch":
		plan["step_due"] = int(_state().alerted[actor_id]) + sim.session.rng.rand_int(5, 20) * GameSession.HOURS_PER_DAY
		_log(plan, "Lying low: they know someone is watching.")
		return
	_trace(plan["id"], actor_id, str(step.get("trace", "")))
	_log(plan, "Step: %s." % step["name"])

	match plan["type"]:
		"coup_plot":
			_coup_step(plan, str(step["id"]))
		"undermine_director":
			_rival_step(plan, str(step["id"]))
		"recruit_official":
			_recruit_step(plan, str(step["id"]))
	if plan["status"] != "active":
		return
	if step.get("repeat", false):
		_schedule_step(plan)
		return
	plan["step"] += 1
	if plan["step"] >= steps.size():
		plan["status"] = "succeeded"
	else:
		_schedule_step(plan)


func _coup_step(plan: Dictionary, step_id: String) -> void:
	var rng := sim.session.rng
	var owner := _world().get_character(plan["owner_id"])
	if owner == null or owner.status != "active":
		plan["status"] = "ended"
		return
	if step_id != "launch":
		var timid := owner.has_trait("cautious") or owner.has_trait("cowardly")
		if rng.chance(NERVE_LOSS_TIMID if timid else NERVE_LOSS):
			plan["status"] = "aborted"
			_log(plan, "The plotter lost their nerve.")
			return
	match step_id:
		"sound_out":
			if rng.chance(SOUND_OUT_EXPOSURE):
				_expose(plan, null)
		"recruit":
			_recruit_conspirators(plan)
		"sponsor":
			if rng.chance(SPONSOR_CHANCE):
				var home := _world().home_country()
				for c: Country in _world().countries.values():
					if c.is_superpower and c.bloc != home.bloc:
						plan["sponsor_id"] = c.id
						_log(plan, "Found a sponsor: %s." % c.name)
						break
		"prepare":
			for member_id in plan["members"]:
				if rng.chance(PREPARE_EXPOSURE_PER_MEMBER):
					_expose(plan, null)
					return
		"launch":
			_launch_coup(plan)


## The plotter approaches the most likely allies. Each one either joins or
## refuses, and a refusal may be reported, which exposes the plot.
func _recruit_conspirators(plan: Dictionary) -> void:
	var rng := sim.session.rng
	var candidates: Array = []
	for c in _home_people():
		if JOIN_ROLES.has(c.role) and c.id != plan["owner_id"] and _free(c):
			candidates.append(c)
	candidates.sort_custom(func(a: Character, b: Character) -> bool:
		return Motives.coup_readiness(a, grievance_of(a)) > Motives.coup_readiness(b, grievance_of(b)))
	for c: Character in candidates.slice(0, RECRUIT_APPROACHES):
		if Motives.coup_readiness(c, grievance_of(c)) + rng.rand_float_range(-5.0, 5.0) >= Motives.JOIN_READINESS:
			plan["members"].append(c.id)
			_log(plan, "%s joined." % c.display_name())
		else:
			_log(plan, "%s refused." % c.display_name())
			if rng.chance(Motives.report_chance(c)):
				_expose(plan, c)
				return
	if plan["members"].is_empty():
		plan["status"] = "aborted"
		_log(plan, "No one would join. The plot was quietly dropped.")


func _launch_coup(plan: Dictionary) -> void:
	var owner := _world().get_character(plan["owner_id"])
	var home := _world().home_country()
	var proofing := float(data.get_entry("regime_types", home.regime_type).get("base_coup_proofing", 2))
	var p: float = 0.25 + 0.12 * plan["members"].size() + owner.get_attribute("popularity_with_troops") / 400.0 \
			+ (0.1 if plan["sponsor_id"] != "" else 0.0) - 0.06 * proofing
	p = clampf(p, 0.1, 0.8)
	if sim.session.rng.chance(p):
		plan["status"] = "succeeded"
		_change_government(owner, plan)
	else:
		plan["status"] = "failed"
		_arrest_plotters(plan)
		home.stability = maxi(home.stability - 10, 0)
		_change_trust(TRUST_COUP_FAILED)
		_news(owner.id, "Coup attempt crushed",
				"%s tried to seize power with %d fellow conspirators. Loyal units stopped them and the plotters were arrested.\nThe government asks why the service gave no warning." % [owner.display_name(), plan["members"].size()])


func _rival_step(plan: Dictionary, step_id: String) -> void:
	var owner := _world().get_character(plan["owner_id"])
	if owner == null or owner.status != "active":
		plan["status"] = "ended"
		return
	if step_id == "push":
		if sim.session.service.trust >= RIVAL_IGNORED_AT_TRUST:
			_log(plan, "The leader brushed the complaints aside.")
			return
		_change_trust(TRUST_RIVAL_PUSH)
		_news(owner.id, "Intrigue against the service",
				"%s has told the leader that the service is failing and that it needs new leadership.\nGovernment trust falls." % owner.display_name())


func _recruit_step(plan: Dictionary, step_id: String) -> void:
	var rng := sim.session.rng
	var target := _world().get_character(plan["target_id"])
	var sponsor := _world().get_country(plan["sponsor_id"])
	if target == null or target.status != "active":
		plan["status"] = "ended"
		return
	match step_id:
		"approach":
			if Motives.espionage_readiness(target) + rng.rand_float_range(-5.0, 5.0) >= Motives.ESPIONAGE_READINESS:
				target.secret_employer = sponsor.id
				_log(plan, "%s accepted." % target.display_name())
			else:
				plan["status"] = "failed"
				_log(plan, "%s refused." % target.display_name())
				if rng.chance(Motives.report_chance(target)):
					_news(target.id, "Approach reported",
							"%s has reported being approached by a %s diplomat who offered money for information." % [target.display_name(), sponsor.adjective])
		"run_agent":
			if sim.session.service.double_agents.has(target.id):
				_log(plan, "%s passes only what we let through." % target.display_name())
				return
			if rng.chance(LEAK_CHANCE):
				_change_trust(TRUST_LEAK)
				_news(target.id, "Secrets leaked abroad",
						"Confidential government papers have surfaced in %s. Someone with access is passing secrets.\nGovernment trust falls." % sponsor.name)


# --- Outcomes ----------------------------------------------------------------

func _expose(plan: Dictionary, reporter: Character) -> void:
	plan["status"] = "exposed"
	var owner := _world().get_character(plan["owner_id"])
	var how := "was reported by %s" % reporter.display_name() if reporter != null else "came to light"
	_arrest_plotters(plan)
	_change_trust(TRUST_PLOT_FOUND_BY_OTHERS)
	_news(owner.id, "Conspiracy uncovered",
			"A conspiracy led by %s %s. The plotters have been arrested.\nThe service did not detect it." % [owner.display_name(), how])


func _arrest_plotters(plan: Dictionary) -> void:
	var ids: Array = [plan["owner_id"]] + plan["members"]
	for id in ids:
		var c := _world().get_character(id)
		if c != null:
			c.status = "arrested"
			_replace_commander(c)


## A coup succeeded: the plotter becomes the head of state.
func _change_government(new_leader: Character, plan: Dictionary) -> void:
	var world := _world()
	var home := world.home_country()
	var old_leader := world.get_character(home.leader_id)
	var old_leader_id := home.leader_id
	_replace_commander(new_leader)
	if old_leader != null:
		old_leader.status = "exiled"
	home.regime_type = "military_junta" if MILITARY_ROLES.has(new_leader.role) else "personalist_dictatorship"
	new_leader.role = "head_of_state"
	new_leader.title = str(data.get_entry("regime_types", home.regime_type).get("leader_title", {}).get(new_leader.gender, ""))
	home.leader_id = new_leader.id
	home.stability = maxi(home.stability - 15, 0)
	for id in plan["members"]:
		_state().grievance[id] = 10.0   # rewarded

	var body := "%s has seized power. %s has fled the country." % [new_leader.display_name(), old_leader.display_name() if old_leader != null else "The old leader"]
	if sim.session.rng.chance(KEEP_DIRECTOR_CHANCE):
		sim.session.service.trust = KEPT_DIRECTOR_TRUST
		body += "\nThe new government keeps the Director in office, for now."
	else:
		sim.session.service.end_reason = "A coup brought %s to power, and the new government replaced the Director with one of its own." % new_leader.display_name()
		sim.session.phase = GamePhase.Id.GAME_OVER
		body += "\nThe new government replaces the Director."
	_news(new_leader.id, "Coup d'état", body)
	service_changed.emit()
	government_changed.emit(old_leader_id, new_leader.id)


## If c commanded a group, a new commander takes over.
func _replace_commander(c: Character) -> void:
	var world := _world()
	for g: Group in world.groups.values():
		if g.commander_id != c.id:
			continue
		var group_type := data.get_entry("groups", g.type_id)
		var successor := characters.generate(world, world.get_country(g.country_id), str(group_type["commander_role"]), sim.session.date.year)
		successor.title = str(sim.session.rng.pick(group_type.get("commander_titles", [""])))
		g.commander_id = successor.id
		_state().grievance[successor.id] = baseline(successor)


func _change_trust(amount: int) -> void:
	sim.session.service.trust = clampi(sim.session.service.trust + amount, 0, 100)
	service_changed.emit()


func _news(character_id: String, title: String, body: String) -> void:
	var report := sim.session.knowledge.add_report(sim.session.tick, character_id, title, body, {"kind": "news"})
	news.emit(report)


func _trace(plan_id: int, character_id: String, kind: String) -> void:
	if kind != "":
		var trace := {"tick": sim.session.tick, "plan_id": plan_id, "character_id": character_id, "kind": kind}
		_state().traces.append(trace)
		trace_left.emit(trace)


func _log(plan: Dictionary, text: String) -> void:
	plan["log"].append("%s: %s" % [sim.session.date.format_iso(), text])
