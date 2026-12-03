extends SceneTree
## Balance check: 10 worlds x N game years (default 5) with a sensible player who
## follows the directive, decides every case, keeps two stations staffed and acts on
## suspicions at "probably". Run from the project folder:
##   godot --headless -s tools/balance_sim.gd -- 5
var THRESHOLD := 0.63
var YEARS := 5

func _initialize() -> void:
	_run()

func _relevant(gs, o) -> bool:
	var t = root.get_node("Data").get_entry("opportunities", o["template"])
	if not t.get("trace", []).is_empty() or o.has("station_id"):
		return true
	for obj in gs.session.service.agenda.get("objectives", []):
		if gs.agenda.is_met(obj):
			continue
		var target = gs.session.world.get_character(o["target_id"])
		if obj["type"] == "assess" and obj["target_id"] == o["target_id"]:
			return true
		if obj["type"] != "follow_signs" and obj["type"] != "assess" and gs.agenda.matching_people(obj).has(target):
			return true
	return false

func _act(gs, tot, accused) -> void:
	var k = gs.session.knowledge
	for c in gs.session.world.characters_in(gs.session.world.home_country_id):
		if c.status != "active" or accused.has(c.id):
			continue
		var fa = k.suspicion(c.id, "foreign_agent")
		var co = k.suspicion(c.id, "conspiracy")
		var it = k.suspicion(c.id, "intrigue")
		var order = {}
		if fa >= THRESHOLD and fa >= co:
			order = gs.actions.order_against("turn", c)
			if order.is_empty():
				order = gs.actions.order_against("arrest", c)
		elif co >= THRESHOLD or it >= THRESHOLD:
			order = gs.actions.order_against("warn", c)
		if not order.is_empty():
			accused[c.id] = true
			var guilty = c.secret_employer != "" or not gs.opportunities.involvement(c, "conspiracy").is_empty() or not gs.opportunities.involvement(c, "intrigue").is_empty()
			tot["accused_guilty" if guilty else "accused_innocent"] += 1

func _run() -> void:
	await process_frame
	var args = OS.get_cmdline_user_args()
	if args.size() > 0:
		YEARS = int(args[0])
	var tot := {"accused_guilty": 0, "accused_innocent": 0, "dismissals": 0, "dissolved": 0, "rolled_up": 0,
			"broke_months": 0, "leads": 0, "events": 0, "home_coups": 0, "coups_abroad": 0, "fled": 0, "final_money": 0, "final_trust": 0}
	var offset := int(OS.get_environment("SEED_OFFSET")) if OS.get_environment("SEED_OFFSET") != "" else 0
	for seed_value in range(1 + offset, 11 + offset):
		var gs = root.get_node("GameState")
		gs.new_game(seed_value, "", seed_value if OS.get_environment("ORIGINS") != "" else -1)
		var demands := 0
		var w = gs.session.world
		var hostile = null
		for c in w.countries.values():
			if c.is_superpower and (c.bloc != w.home_country().bloc or w.home_country().bloc == "non_aligned"):
				hostile = c
		# A medium station in the hostile power; the starting section stays at home on
		# counter-intelligence; a second section investigates in the hostile capital.
		gs.stations.open_station(hostile.id, 2, 5)
		if OS.get_environment("ONE_SECTION") == "":
			var second = gs.sections.raise_section(str(gs.sections.offer_candidates()[0]))
			if not second.is_empty():   # a poor origin may not afford it
				gs.sections.order_move(int(second["id"]), hostile.map_index)
				gs.sections.set_mission(int(second["id"]), "investigation")
		var accused := {}
		var broke := 0
		for day in 365 * YEARS:
			gs.advance_hours(24)
			if gs.session.phase == 3:
				break
			if gs.agency.needs_chief():
				gs.appoint_chief(gs.session.agency.candidates[0])
			for o in gs.session.opportunities.with_status("open"):
				if _relevant(gs, o) and gs.opportunities.accept(o["id"]):
					tot["leads"] += 1
			for t in gs.session.story.open_threads():
				for c in gs.story.choices(t):
					if gs.story.choose(t["id"], c["id"]):
						break
			for sec in gs.sections.all_sections():
				if str(sec["chief_id"]) == "":
					gs.sections.appoint_chief(int(sec["id"]), str(gs.sections.offer_candidates()[0]))
			# The government's requests about the great powers: answer from our reading.
			var a: Dictionary = gs.escalation.pending()
			if not a.is_empty():
				var est := roundi(float(gs.escalation.state_of(str(a["country_id"]))["estimate"]))
				gs.escalation.answer("bluff" if est < int(a["shown"]) else ("hiding" if est > int(a["shown"]) else "real"))
			if day % 7 == 0:
				_act(gs, tot, accused)
			# The community: answer cuts, pay renewals, build when there is money to spare.
			if gs.community.downsizing_pending():
				demands += 1
				gs.community.answer_downsizing("cut")
			for id in gs.session.agency.renewals.keys():
				gs.community.renew(str(id))
			if day % 30 == 0 and gs.session.service.money > 700:
				for cap in ["persuasion", "criminal", "signals", "direct_action", "politics"]:
					if gs.community.start_capability(cap):
						break
			if day % 30 == 15 and gs.session.service.money > 600:
				gs.community.start_training(0)
			if day % 30 == 0 and gs.session.service.money < 60:
				broke += 1
		var rolled := 0
		for r in gs.session.knowledge.reports:
			if str(r["title"]).contains("rolled up") or str(r["title"]).contains("exposed in"): rolled += 1
			if r.has("event"): tot["events"] += 1
			if str(r["title"]).begins_with("Coup in"): tot["coups_abroad"] += 1
			if str(r["title"]).contains("has left the country"): tot["fled"] += 1
		for p in gs.session.actors.plans.values():
			if p["type"] == "coup_plot" and p["status"] in ["succeeded", "failed"]: tot["home_coups"] += 1
		var asked := 0
		var right := 0
		var found := 0
		for r in gs.session.knowledge.reports:
			if str(r.get("stamp", "")) == "URGENT": asked += 1
			if str(r.get("stamp", "")) == "ASSESSED" and str(r["body"]).contains("bore the service out"): right += 1
			if str(r.get("stamp", "")) == "HIDDEN": found += 1
		print("   great powers: asked %d, right %d, hidden found %d" % [asked, right, found])
		var caps := []
		for id in gs.session.agency.capabilities:
			if int(gs.session.agency.capabilities[id]) > 0:
				caps.append("%s %d" % [id, gs.session.agency.capabilities[id]])
		print("   community: %s, %d branch(es), craft %s, caps [%s], dark %.2fM, cut demands %d, reforms %d" % [gs.session.agency.origin, gs.session.agency.branches.size(),
				", ".join(gs.session.agency.branches.map(func(b): return "%.0f" % b["tradecraft"])), ", ".join(caps), gs.session.service.illicit / 1000.0, demands, gs.session.agency.reforms])
		tot["rolled_up"] += rolled
		tot["broke_months"] += broke
		tot["dismissals"] += gs.session.agency.dismissals
		tot["dissolved"] += 1 if gs.session.phase == 3 else 0
		tot["final_money"] += gs.session.service.money
		tot["final_trust"] += gs.session.service.trust
		print("seed %2d  trust %3d  money %s  chiefs %d  stations %d  rolled %d  broke-months %d %s" % [seed_value, gs.session.service.trust,
				"%.2fM" % (gs.session.service.money / 1000.0), gs.session.agency.chiefs.size(), gs.stations.all_stations().size(), rolled, broke,
				"DISSOLVED" if gs.session.phase == 3 else ""])
	tot["final_money"] = tot["final_money"] / 10
	tot["final_trust"] = tot["final_trust"] / 10
	print(tot)
	quit()
