class_name Dossier
extends VBoxContainer
## The open file: a sheet of paper (DocumentView) and, under it, what the
## Director can do about it (ActionBar). Used by the map (docked on the right)
## and by the desk. Files: {"kind": country, character, group, opportunity,
## report, order, agenda, archives, plots, thread, agency, stations, ci; "id"}.
## Panels it opens (a new station, a case, a section chief) are added to the
## current scene.

signal changed()                       ## something was done: refresh resources and lists
signal status_changed(text: String)
signal file_opened(what: Dictionary)

var _doc: DocumentView
var _order_bar: ActionBar
var _status_label: Label
var _shown: Dictionary = {}
## The group the next actions belong to (ActionBar menus).
var _group := ""


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	_doc = DocumentView.new()
	add_child(_doc)
	_order_bar = ActionBar.new()
	add_child(_order_bar)
	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color("#c9ccd1"))
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status_label)


func shown() -> Dictionary:
	return _shown


func refresh() -> void:
	if not _shown.is_empty():
		_refresh_document()


## Refreshes only if the open file is of one of these kinds.
func refresh_if(kinds: Array) -> void:
	if _shown.get("kind", "") in kinds:
		_refresh_document()


func _status(text: String) -> void:
	_status_label.text = text
	status_changed.emit(text)


func _changed() -> void:
	changed.emit()


## A proposal: approve, approve without a warrant, or reject.
func _opportunity_buttons() -> void:
	var o: Dictionary = GameState.session.opportunities.get_opportunity(int(_shown["id"]))
	if o.is_empty() or o["status"] != OpportunityBoard.OPEN:
		return
	var opp: OpportunitySystem = GameState.opportunities
	var short := opp.shortfall(o)
	var id := int(o["id"])
	_order_bar.add("Approve", func() -> void:
		if opp.accept(id):
			_status("Approved: %s" % o["title"])
			_changed()
			_refresh_document(), short != "", short)
	if short != "" and opp.shortfall_without_warrant(o) == "":
		_order_bar.add("Approve without a warrant", func() -> void:
			if opp.accept(id, true):
				_status("Approved without a warrant: %s" % o["title"])
				_changed()
				_refresh_document(), false, "Illegal: if it ever comes out, it will cost the service dearly.")
	_order_bar.add("Reject", func() -> void:
		if opp.decline(id):
			_status("Rejected: %s" % o["title"])
			_changed()
			show_file({"kind": "agenda", "id": ""}))


# --- Files and their actions (moved from the desk) ---------------------------

func show_file(what: Dictionary) -> void:
	_shown = what
	_refresh_document()
	file_opened.emit(what)


func _show(what: Dictionary) -> void:
	show_file(what)


func _refresh_document() -> void:
	var world: World = GameState.session.world
	match _shown.get("kind", ""):
		"country":
			_doc.show_document(DocumentWriter.country(world.get_country(_shown["id"])))
		"character":
			_doc.show_document(DocumentWriter.person(world.get_character(_shown["id"])))
		"group":
			_doc.show_document(DocumentWriter.group(world.get_group(_shown["id"])))
		"opportunity":
			_doc.show_document(DocumentWriter.opportunity(GameState.session.opportunities.get_opportunity(_shown["id"])))
		"report":
			for r in GameState.session.knowledge.reports:
				if int(r["id"]) == int(_shown["id"]):
					_doc.show_document(DocumentWriter.report(r))
		"order":
			var found := {}
			for o in GameState.session.service.orders:
				if int(o["id"]) == int(_shown["id"]):
					found = o
			_doc.show_document(DocumentWriter.order(found) if not found.is_empty() else {"title": "Order completed", "body": "[i]See the reports.[/i]"})
		"agenda":
			_doc.show_document(DocumentWriter.agenda())
		"archives":
			match str(_shown.get("id", "")):
				"peoples":
					_doc.show_document(DocumentWriter.peoples_document())
				"figures":
					_doc.show_document(DocumentWriter.figures_document())
				_:
					_doc.show_document(DocumentWriter.archives())
		"plots":
			_doc.show_document(_plots_document())
		"thread":
			_doc.show_document(DocumentWriter.case_file(GameState.session.story.get_thread(int(_shown["id"]))))
		"agency":
			_doc.show_document(DocumentWriter.agency_document())
		"stations":
			_doc.show_document(DocumentWriter.stations_document())
		"ci":
			_doc.show_document(DocumentWriter.counter_intelligence())
		_:
			_doc.show_document({})
	_refresh_order_bar()


## Buttons for the orders the Director can give about the open document.
func _refresh_order_bar() -> void:
	_order_bar.clear_actions()
	_group = ""
	_fill_order_bar()
	_order_bar.commit()


func _fill_order_bar() -> void:
	var world: World = GameState.session.world
	var actions: ActionSystem = GameState.actions
	var person: Character = null
	match _shown.get("kind", ""):
		"archives":
			for section in [["", "Chronicle"], ["peoples", "Peoples of the world"], ["figures", "Who's who"]]:
				var button := Button.new()
				button.text = section[1]
				button.disabled = str(_shown.get("id", "")) == section[0]
				button.pressed.connect(_show.bind({"kind": "archives", "id": section[0]}))
				_order_bar.add_button(button, _group)
		"opportunity":
			_opportunity_buttons()
		"agency":
			_community_buttons()
			_group = "Expand"
			for d in Data.get_all("directorates"):
				var id := str(d["id"])
				var cost: Dictionary = GameState.agency.upgrade_cost(id)
				var blocker: String = GameState.agency.upgrade_blocker(id)
				var button := Button.new()
				button.text = "Expand %s  (%s)" % [d["name"], ServiceText.cost_short(cost)]
				button.disabled = blocker != ""
				button.tooltip_text = "%s%s" % [d["description"], ("\n" + blocker) if blocker != "" else ""]
				button.pressed.connect(func() -> void:
					if GameState.agency.upgrade(id):
						_status("%s expanded." % d["name"])
						_changed()
						_refresh_document())
				_order_bar.add_button(button, _group)
			_signal_buttons()
		"thread":
			var t: Dictionary = GameState.session.story.get_thread(int(_shown["id"]))
			for c in GameState.story.choices(t):
				var cost: Dictionary = GameState.story.choice_cost(c)
				var button := Button.new()
				button.text = "%s  (%s)" % [c["label"], ServiceText.cost_short(cost)]
				var missing: String = GameState.story.shortfall(cost)
				button.disabled = missing != ""
				button.tooltip_text = "%s, about %d day(s).%s" % [ServiceText.cost_line(cost), int(c.get("days", 7)), ("\n" + missing) if missing != "" else ""]
				var choice_id := str(c["id"])
				button.pressed.connect(func() -> void:
					if GameState.story.choose(int(t["id"]), choice_id):
						_status("Decided: %s." % c["label"])
						_refresh_document())
				_order_bar.add_button(button, _group)
			var subject := world.get_character(str(t.get("roles", {}).get("subject", "")))
			if subject != null:
				person = subject
		"country":
			_group = "Station"
			_station_buttons(world.get_country(_shown["id"]))
			_group = "Operations"
			_operation_buttons(str(_shown["id"]), ["bugging"])
			_group = ""
			if str(GameState.escalation.pending().get("country_id", "")) == str(_shown["id"]):
				_assessment_buttons()
		"stations":
			_section_buttons()
		"ci":
			_group = "Look into"
			_threat_buttons()
		"character":
			person = world.get_character(_shown["id"])
		"group":
			person = world.get_character(world.get_group(_shown["id"]).commander_id)
		"report":
			for r in GameState.session.knowledge.reports:
				if int(r["id"]) == int(_shown["id"]):
					if str(r.get("assessment", "")) != "" and str(GameState.escalation.pending().get("country_id", "")) == str(r["assessment"]):
						_assessment_buttons()
					var blocker := actions.report_blocker(r)
					if r.get("kind", "") == "intel" and (str(r.get("sign", "")) != "" or r.get("confirmed", false) or int(r.get("source_id", 0)) > 0):
						_add_order_button("reexamine", blocker, actions.cost_for("reexamine"),
								func() -> void: _give_order(actions.reexamine(r), "Re-examine the source"))
	if person == null or person.id == world.player_character_id:
		return
	if not GameState.captives.captive_of(person.id).is_empty():
		_group = "Prisoner"
		_captive_buttons(person)
		return
	_group = "Operations"
	_operation_buttons(person.id, ["burglary", "snatch"])
	_group = "Secrets"
	_secret_buttons(person)
	if person.status != "active":
		return
	_group = "Hold"
	_hold_buttons(person)
	_group = "Sections"
	_investigate_buttons(person)
	_group = "Politics"
	_contact_button(person)
	if person.country_id != world.home_country_id:
		_group = "Source"
		_source_buttons(person)
		return
	_group = "Case"
	_case_buttons(person)
	_group = "Orders"
	for action_id in ["arrest", "turn", "warn"]:
		var blocker := actions.person_blocker(action_id, person)
		if blocker == "The service has no grounds for this.":
			continue   # only show orders the service has grounds for
		var order_name := str(Data.get_entry("actions", action_id).get("name", action_id))
		var id: String = action_id
		_add_order_button(id, blocker, actions.cost_for(id, person),
				func() -> void: _give_order(actions.order_against(id, person), order_name))
		var cost := actions.cost_for(id, person)
		if blocker == "" and int(cost["red_tape"]) > GameState.session.service.red_tape:
			var free := cost.duplicate()
			free["red_tape"] = 0
			var why := actions.shortfall(free)
			_small_button("%s without a warrant" % order_name, func() -> void:
				_give_order(actions.order_against(id, person, true), order_name + " (no warrant)"), why != "",
				"Illegal. No warrant is spent, but if it ever comes out, it will cost the service dearly.\n" + why)


## The Director's one personal contact.
func _contact_button(person: Character) -> void:
	var politics: PoliticsSystem = GameState.politics
	var why := politics.contact_blocker(person)
	if why.begins_with("Only") or why.begins_with("Abroad") or why.begins_with("Out of"):
		return
	_small_button("Make a personal contact  (%s)" % ServiceText.millions(politics.contact_cost()), func() -> void:
		if politics.cultivate_contact(person):
			_status("The Director begins to cultivate %s. Any other personal contact is set aside." % person.display_name())
		_changed()
		_refresh_document(), why != "",
		"The Director's own contact, two months to build; only one at a time. At home: a friend in government. Abroad: a back channel.\n" + why)


## On the Agency page: messages without words to services we are fighting.
func _signal_buttons() -> void:
	var politics: PoliticsSystem = GameState.politics
	_group = "Buy silence"
	var hidden := politics.hidden_skeletons()
	for i in hidden.size():
		var sk: Dictionary = hidden[i]
		if sk.has("knowers") and (sk["knowers"] as Array).is_empty():
			continue
		var index := i
		var poor := not GameState.session.service.can_pay_covert(politics.silence_cost())
		_small_button("Buy silence (%s): %s" % [ServiceText.millions(politics.silence_cost()), str(sk["what"]) if str(sk["what"]).length() <= 40 else str(sk["what"]).left(38) + "..."], func() -> void:
			if politics.buy_silence(index):
				_status("Those who know have been looked after.")
			_changed()
			_refresh_document(), poor, "A promotion, a quiet posting, an envelope: those who know will be less inclined to talk.")
	_group = "Signals"
	for id in politics.fights():
		var country := GameState.session.world.get_country(id)
		var why := politics.signal_blocker(id)
		for kind in ["calm", "warn"]:
			var k: String = kind
			_small_button("%s the %s service" % ["Calm" if k == "calm" else "Warn", country.adjective], func() -> void:
				_status(politics.send_signal(id, k))
				_refresh_document(), why != "",
				("A quiet gesture. It may end the quarrel, or be read as weakness." if k == "calm" else "Show them we know their people. Works if we hold something over them; otherwise it may escalate.") + ("\n" + why if why != "" else ""))


## Abroad: cultivate a person, or run (and end) a source we have.
func _source_buttons(person: Character) -> void:
	var sources: SourceSystem = GameState.sources
	var src := sources.source_of(person.id)
	var redo := func() -> void:
		_changed()
		_refresh_document()
	if src.is_empty():
		var why := sources.cultivate_blocker(person)
		_small_button("Cultivate as a contact  (%s)" % ServiceText.cost_short(sources.cultivate_cost()), func() -> void:
			if not sources.cultivate(person).is_empty():
				_status("Our officers begin cultivating %s." % person.display_name())
			redo.call(), why != "", why)
		return
	var id := int(src["id"])
	var why_test := sources.test_blocker(src)
	_small_button("Test the source (barium meal, %s)" % ServiceText.cost_short(sources.test_cost()), func() -> void:
		sources.test_source(id)
		redo.call(), why_test != "", "Feed a marked detail only to this source and listen for it on the other side.\n" + why_test)
	var why_ex := sources.exit_blocker(src, "exfiltrate")
	_small_button("Bring them out  (%s)" % ServiceText.cost_short(sources.exfil_cost()), func() -> void:
		sources.exfiltrate(id)
		redo.call(), why_ex != "", "Exfiltrate: a last full debrief at home. Riskier the more exposed they are.\n" + why_ex)
	var why_burn := sources.exit_blocker(src, "burn")
	_small_button("Burn them", func() -> void:
		sources.burn(id)
		_status("One last haul from %s." % SourceSystem.codename(src))
		redo.call(), why_burn != "", "One last reckless haul of everything they can reach. They will be lost.\n" + why_burn)
	_small_button("Drop them", func() -> void:
		sources.drop(id)
		redo.call(), sources.exit_blocker(src, "drop") != "", "End the contact. A resentful source may report us.")


## Counter-intelligence: open a case on a suspect, or steer the one that is open.
func _case_buttons(person: Character) -> void:
	var inv: InvestigationSystem = GameState.investigations
	var case := inv.case_on(person.id)
	var redo := func() -> void:
		_changed()
		_refresh_document()
	if case.is_empty():
		var why := inv.open_blocker(person, "learn")
		if why == "The service has no grounds for this.":
			return
		_small_button("Open a counter-intelligence case...", _open_case_panel.bind(person), why != "", why)
		return
	var id := int(case["id"])
	for g in Data.get_all("ci_goals"):
		var goal := str(g["id"])
		if goal == str(case["goal"]):
			continue
		_small_button("Goal: %s" % g["name"], func() -> void:
			inv.set_goal(id, goal)
			redo.call(), goal != "bury" and not inv._has_grounds(person, goal), str(g["description"]))
	var aggr := int(case["aggression"])
	_small_button("More discreet", func() -> void:
		inv.set_aggression(id, aggr - 1)
		redo.call(), aggr <= 1)
	_small_button("More aggressive (now %d of 5)" % aggr, func() -> void:
		inv.set_aggression(id, aggr + 1)
		redo.call(), aggr >= 5)


## A new case: its goal and how hard to push.
func _open_case_panel(person: Character) -> void:
	var inv: InvestigationSystem = GameState.investigations
	var box := _new_panel("A COUNTER-INTELLIGENCE CASE: %s" % person.display_name().to_upper())
	var ink := Color("#e3e1db")
	var aggr_state := [2]
	var info := Label.new()
	info.add_theme_color_override("font_color", ink)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var describe := func() -> void:
		var cost := inv.open_cost(aggr_state[0])
		info.text = "Working %s (%d of 5): %s. Harder work is faster, and more likely to be noticed." % [
				InvestigationSystem.aggression_words(aggr_state[0]), aggr_state[0], ServiceText.cost_line(cost)]
	var slider := HSlider.new()
	slider.min_value = 1
	slider.max_value = 5
	slider.step = 1
	slider.value = 2
	slider.custom_minimum_size = Vector2(300, 24)
	slider.value_changed.connect(func(v: float) -> void:
		aggr_state[0] = int(v)
		describe.call())
	box.add_child(slider)
	describe.call()
	box.add_child(info)
	for g in Data.get_all("ci_goals"):
		var goal := str(g["id"])
		if goal == "bury":
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var text := Label.new()
		text.text = "%s. %s" % [g["name"], g["description"]]
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(560, 0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_color_override("font_color", ink)
		row.add_child(text)
		var b := Button.new()
		b.text = "Open"
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var why := inv.open_blocker(person, goal)
		b.disabled = why != ""
		b.tooltip_text = why
		b.pressed.connect(func() -> void:
			var short := inv.shortfall(inv.open_cost(aggr_state[0]))
			if short != "":
				_status(short)
				return
			inv.open_case(person, goal, aggr_state[0])
			_panel_done("A case is opened on %s: %s." % [person.display_name(), str(g["name"]).to_lower()]))
		row.add_child(b)
		box.add_child(row)
	_close_panel_button(box)


## Launch an operation against this target, or steer the one under way.
func _operation_buttons(target_id: String, types: Array) -> void:
	var ops: OperationSystem = GameState.operations
	var redo := func() -> void:
		_changed()
		_refresh_document()
	var op := ops.operation_on(target_id)
	if not op.is_empty():
		var id := int(op["id"])
		for pace in OperationSystem.PACES:
			var p: String = pace
			_small_button("Pace: " + OperationSystem.pace_words(p), func() -> void:
				ops.set_pace(id, p)
				redo.call(), op["pace"] == p, "Fast: done sooner, seen more. Lying low: slow, but hard to notice.")
		var why_bribe := ops.bribe_blocker(op)
		_small_button("Bribe a guard  (%s)" % ServiceText.millions(OperationSystem.BRIBE_COST * ServiceState.MONEY_SCALE), func() -> void:
			ops.bribe(id)
			redo.call(), why_bribe != "", "Safer at the next risk point. A guard may also sell us out.\n" + why_bribe)
		_small_button("Call it off", func() -> void:
			ops.abort(id)
			redo.call(), false, "Before the action it simply stops; after, the team must still get out.")
		return
	var country_id := ""
	for type_id in types:
		var t: String = type_id
		var why := ops.blocker(t, target_id)
		if why.begins_with("Only") or why == "Not possible." or why == "Nobody to take.":
			continue
		var data := Data.get_entry("operations", t)
		country_id = ops.where(t, target_id)
		var cost := ops.cost_for(t)
		var warrant := ops.needs_warrant(t, country_id)
		if warrant:
			cost["red_tape"] = 1
		_small_button("%s  (%s)" % [data["name"], ServiceText.cost_short(cost)], func() -> void:
			if not ops.launch(t, target_id).is_empty():
				_status("Operation launched: %s." % data["name"])
			redo.call(), why != "", str(data["description"]) + ("\n" + why if why != "" else ""))
		if warrant and why == "Not enough warrants.":
			var why_illegal := ops.blocker(t, target_id, true)
			_small_button("%s without a warrant" % data["name"], func() -> void:
				if not ops.launch(t, target_id, true).is_empty():
					_status("Operation launched, without a warrant.")
				redo.call(), why_illegal != "", "Illegal: a skeleton in the service's closet.\n" + why_illegal)


## What we hold on a person: leak it, or hand it to the government.
func _secret_buttons(person: Character) -> void:
	var secrets: SecretSystem = GameState.secrets
	var home := person.country_id == GameState.session.world.home_country_id
	for item: Dictionary in secrets.secrets_on(person.id):
		var kind := str(item["kind"])
		var why := secrets.leak_blocker(person.id, kind)
		_small_button("Leak: " + secrets._deed(kind, item), func() -> void:
			secrets.leak(person.id, kind)
			_changed()
			_refresh_document(), why != "", "Give it to the press. If it is true, it may end them; if not, it will end on us.\n" + why)
		if home:
			var why_give := secrets.give_blocker(person.id, kind)
			_small_button("Tell the government", func() -> void:
				secrets.give_to_government(person.id, kind)
				_changed()
				_refresh_document(), why_give != "", "Quietly: the government will be grateful.\n" + why_give)
		var why_extort := secrets.extort_blocker(person.id, kind)
		_small_button("Make them pay  (%s dark money)" % ServiceText.millions(secrets.extort_value(person.id, kind)), func() -> void:
			secrets.extort(person.id, kind)
			_changed()
			_refresh_document(), why_extort != "", "Blackmail: money for bribes and silence, a bitter enemy, and an illegal act in our own files.\n" + why_extort)


## Hold over a person: build it (retainer, pressure) and use it (nudges).
func _hold_buttons(person: Character) -> void:
	var holds: HoldSystem = GameState.holds
	if holds == null:
		return
	var done := func() -> void:
		_changed()
		_refresh_document()
	if bool(GameState.session.service.holds.get(person.id, {}).get("retainer", false)):
		_small_button("Stop the retainer", func() -> void:
			holds.stop_retainer(person)
			done.call(), false, "No more money; the hold it bought goes with it.")
	else:
		var why := holds.retainer_blocker(person)
		_small_button("Put on a retainer  (%s a month)" % ServiceText.millions(holds.retainer_cost(person)), func() -> void:
			holds.start_retainer(person)
			done.call(), why != "", "Money every month, dark money first: +%d hold while it is paid.\n%s" % [HoldSystem.RETAINER, why])
	var why_lean := holds.lean_blocker(person)
	_small_button("Lean on them", func() -> void:
		holds.lean_on(person)
		done.call(), why_lean != "", "Remind them what we hold: +%d hold, fading over months. They will resent it.\n%s" % [HoldSystem.PRESSURE, why_lean])
	for n: Dictionary in holds.nudges_for(person):
		var why_n := holds.nudge_blocker(person, n)
		var id := str(n["id"])
		_small_button("%s  (hold %d+, %s, %d%% risk)" % [n["name"], int(n["min_hold"]), ServiceText.millions(holds.nudge_cost(person, n)), roundi(100.0 * holds.exposure_chance(person, n))], func() -> void:
			var result: Dictionary = holds.nudge(person, id)
			_status(str(result["text"]))
			done.call(), why_n != "", str(n["description"]) + ("\n" + why_n if why_n != "" else ""))


## The government wants our reading of a great power's move.
func _assessment_buttons() -> void:
	for how in EscalationSystem.ANSWERS:
		var h: String = how
		_small_button("Tell them: " + EscalationSystem.answer_words(h), func() -> void:
			GameState.escalation.answer(h)
			_changed()
			_refresh_document(), false, "Check what our stations, sections and sources in that country say first (its brief).")


## A foreign agent in our hands: what to do with them.
func _captive_buttons(person: Character) -> void:
	var cap: CaptiveSystem = GameState.captives
	var captive := cap.captive_of(person.id)
	var id := person.id
	var done := func(ok: bool, text: String) -> void:
		if ok:
			_status(text)
		_changed()
		_refresh_document()
	var cost := ServiceText.cost_short(cap.interrogate_cost())
	var choices := [
		["interrogate", "Interrogate  (%s)" % cost, "Two weeks of questioning: names, handlers, planted reports.",
				func() -> void: done.call(cap.interrogate(id), "The questioning of %s begins." % person.display_name())],
		["harsh", "Harsh interrogation  (%s)" % cost, "Yields more. A grey act; illegal in a democracy. A broken prisoner may name an innocent.",
				func() -> void: done.call(cap.interrogate(id, true), "The questioning of %s begins. Harshly." % person.display_name())],
		["trial", "Put on trial", "A public trial: the government's confidence grows; their service stays angry longer.",
				func() -> void: done.call(cap.trial(id), "")],
		["turn", "Offer a way out (turn)", "Released as if for lack of evidence, as our double agent. They may refuse.",
				func() -> void: done.call(cap.turn(id), "")],
		["exchange", "Exchange", "For one of ours they hold.",
				func() -> void: done.call(cap.exchange(id), "")],
		["release", "Release quietly", "A gesture to their service: it may end a quarrel.",
				func() -> void: done.call(cap.release(id), "")],
		["execute", "Execute", "A long, bitter fight with their service follows; they may answer in kind.",
				func() -> void: done.call(cap.execute(id), "")],
	]
	for choice in choices:
		var why := cap.blocker(captive, str(choice[0]))
		_small_button(str(choice[1]), choice[3], why != "", str(choice[2]) + ("\n" + why if why != "" else ""))


## On the counter-intelligence page: look into indications nobody is named in yet.
func _threat_buttons() -> void:
	var inv: InvestigationSystem = GameState.investigations
	for f: Dictionary in inv.open_threat_files():
		if int(f["level"]) >= 2:
			continue
		var why := inv.look_into_blocker(f)
		var plan_id := int(f["plan_id"])
		_small_button("Look into: %s  (%s)" % [inv.threat_title(f), ServiceText.cost_short(inv.look_into_cost())], func() -> void:
			if inv.look_into(plan_id):
				_status("Officers are going over the indication.")
			_changed()
			_refresh_document(), why != "", why)


## Put a section on this person: it investigates him, travelling to his
## country's capital first if it is elsewhere.
func _investigate_buttons(person: Character) -> void:
	var sections: SectionSystem = GameState.sections
	var country := GameState.session.world.get_country(person.country_id)
	if sections == null or country == null:
		return
	for s: Dictionary in sections.all_sections():
		if str(s["target_id"]) == person.id:
			continue
		var section_id := int(s["id"])
		var here: bool = s["country_id"] == country.id and not sections.travelling(s)
		var days := 0 if here else sections.travel_days(int(s["region"]), country.map_index)
		var b := Button.new()
		b.text = "%s: investigate him%s" % [s["name"], "" if here else " (%d days away)" % days]
		b.tooltip_text = "The section watches %s closely: reports on him, and signs if he hides something." % person.display_name()
		b.pressed.connect(func() -> void:
			if not here:
				sections.order_move(section_id, country.map_index)
			sections.set_mission(section_id, "investigation", person.id)
			_status("The %s is on %s." % [s["name"], person.display_name()])
			_refresh_document())
		_order_bar.add_button(b, _group)


## The community's choices: cuts, renewals, programmes, organisation, dark money.
func _community_buttons() -> void:
	var community: CommunitySystem = GameState.community
	if community == null:
		return
	var agency: Agency = GameState.session.agency
	_group = ""
	if community.downsizing_pending():
		for o in [["scapegoat", "Offer a scapegoat", "An officer is thrown out. Trust recovers a little; the officers resent it."],
				["cut", "Accept the cuts", "%d man-hours a week fewer, until hiring rebuilds them. Trust recovers." % CommunitySystem.CUT_HOURS],
				["refuse", "Refuse", "Trust falls further."]]:
			var how: String = o[0]
			_small_button(o[1], func() -> void:
				community.answer_downsizing(how)
				_status("Answered the government.")
				_changed()
				_refresh_document(), false, o[2])
	for id in agency.renewals:
		var cap_id := str(id)
		var blocker := community.renew_blocker(cap_id)
		_small_button("Pay for %s  (%s)" % [str(Data.get_entry("capabilities", cap_id).get("name", cap_id)).to_lower(), ServiceText.millions(community.renewal_cost(cap_id))], func() -> void:
			if community.renew(cap_id):
				_status("Paid.")
				_changed()
				_refresh_document(), blocker != "", blocker)
	_group = "Capabilities"
	for c in Data.get_all("capabilities"):
		var cap_id := str(c["id"])
		var blocker := community.capability_blocker(cap_id)
		var level := agency.capability(cap_id)
		if level >= community.cap_limit(cap_id):
			continue
		_small_button("%s → %s  (%s, %d days)" % [c["name"], CommunitySystem.level_words(level + 1), ServiceText.millions(community.capability_cost(cap_id)), CommunitySystem.CAPABILITY_DAYS * (level + 1)], func() -> void:
			if community.start_capability(cap_id):
				_status("Programme started: %s." % c["name"])
				_changed()
				_refresh_document(), blocker != "", "%s%s" % [c["description"], ("\n" + blocker) if blocker != "" else ""])
	_group = "Officers"
	for i in agency.branches.size():
		var branch := i
		var bname := str(agency.branches[i]["name"])
		var tb := community.training_blocker(branch)
		_small_button("Train: %s  (%s, %d days)" % [bname, ServiceText.millions(CommunitySystem.TRAINING_COST), CommunitySystem.TRAINING_DAYS], func() -> void:
			if community.start_training(branch):
				_status("Training started.")
				_changed()
				_refresh_document(), tb != "", "Better craft: safer, sharper work in this branch's duties.%s" % (("\n" + tb) if tb != "" else ""))
		var hb := community.hiring_blocker(branch)
		_small_button("Hire: %s  (%s, %d days)" % [bname, ServiceText.millions(CommunitySystem.HIRING_COST), CommunitySystem.HIRING_DAYS], func() -> void:
			if community.start_hiring(branch):
				_status("Hiring campaign started.")
				_changed()
				_refresh_document(), hb != "", "%d more man-hours a week; the new men lower the branch's craft a little.%s" % [CommunitySystem.HIRING_HOURS, ("\n" + hb) if hb != "" else ""])
	_group = "Organisation"
	for l in CommunitySystem.LAYOUTS.size():
		var layout_index := l
		var rb := community.restructure_blocker(layout_index)
		if rb == "Already organised that way.":
			continue
		_small_button("Reorganise: %s  (%s)" % [CommunitySystem.LAYOUT_NAMES[l].to_lower(), ServiceText.millions(CommunitySystem.RESTRUCTURE_COST)], func() -> void:
			if community.restructure(layout_index):
				_status("Reorganised.")
				_changed()
				_refresh_document(), rb != "", "A little trust and some craft are lost in the upheaval.%s" % (("\n" + rb) if rb != "" else ""))
	for i in agency.branches.size():
		for f in community.available_forms():
			var branch := i
			var form_id := str(f["id"])
			if str(agency.branches[i]["form"]) == form_id:
				continue
			var fb := community.change_form_blocker(branch, form_id)
			_small_button("Make %s a %s  (%s)" % [agency.branches[i]["name"], str(f["name"]).to_lower(), ServiceText.millions(CommunitySystem.RESTRUCTURE_COST)], func() -> void:
				if community.change_form(branch, form_id):
					_status("Reformed.")
					_changed()
					_refresh_document(), fb != "", "%s%s" % [f["description"], ("\n" + fb) if fb != "" else ""])
	if GameState.session.service.illicit > 0:
		_group = ""
		_small_button("Launder dark money  (%s → %s)" % [ServiceText.millions(GameState.session.service.illicit), ServiceText.millions(roundi(GameState.session.service.illicit * CommunitySystem.LAUNDER_RATE))], func() -> void:
			community.launder()
			_status("Laundered.")
			_changed()
			_refresh_document(), false, "Into the official funds, at a loss; a trail may be left.")


func _add_order_button(action_id: String, blocker: String, cost: Dictionary, callback: Callable) -> void:
	var action := Data.get_entry("actions", action_id)
	var button := Button.new()
	button.text = "%s  (%s)" % [action.get("name", action_id), ServiceText.cost_short(cost)]
	var missing: String = GameState.actions.shortfall(cost)
	button.disabled = blocker != "" or missing != ""
	var why := blocker if blocker != "" else missing
	button.tooltip_text = "%s\n%s%s" % [action.get("description", ""), ServiceText.cost_line(cost), ("\n" + why) if why != "" else ""]
	button.pressed.connect(callback)
	_order_bar.add_button(button, _group)


func _give_order(order: Dictionary, order_name: String) -> void:
	if order.is_empty():
		_status("The order could not be given.")
		return
	_status("Order given: %s. Expected by %s." % [order_name, GameState.session.date_at(int(order["completes"])).format_long()])
	_changed()
	_refresh_document()


## Developer view only: every hidden plan with its log.
func _plots_document() -> Dictionary:
	if not GameState.debug_reveal:
		return {"title": "Not available", "body": "[i]Plans are hidden.[/i]"}
	var world: World = GameState.session.world
	var state: ActorState = GameState.session.actors
	var lines: Array[String] = []
	var plans: Array = state.plans.values()
	plans.reverse()
	for p: Dictionary in plans:
		var def := Data.get_entry("actor_plans", p["type"])
		var owner := world.get_character(p["owner_id"])
		var header := "[b]%s[/b] by %s: %s" % [def.get("name", p["type"]), owner.display_name() if owner else "?", p["status"]]
		if p["target_id"] != "":
			header += ", target %s" % world.get_character(p["target_id"]).display_name()
		if not p["members"].is_empty():
			header += ", %d conspirators" % p["members"].size()
		lines.append(header)
		if p["status"] == "active":
			lines.append("  Now: %s (due %s)" % [def["steps"][p["step"]]["name"], GameState.session.date_at(int(p["step_due"])).format_long()])
		for entry in p["log"]:
			lines.append("  " + str(entry))
		lines.append("")
	if lines.is_empty():
		lines.append("[i]No plans yet.[/i]")
	return {"classification": "DEVELOPER VIEW", "title": "Hidden plans", "body": "[color=%s]%s[/color]" % [DocumentWriter.DEBUG_COLOR, "\n".join(lines)]}


# --- Stations -------------------------------------------------------------------

var _station_panel: PanelContainer = null


func _small_button(text: String, callback: Callable, disabled: bool = false, tip: String = "") -> void:
	_order_bar.add(text, callback, disabled, tip, _group)


## Under a country's brief: open a station there, or run the one we have.
func _station_buttons(country: Country) -> void:
	var system: StationSystem = GameState.stations
	var s := system.station_in(country.id)
	if s.is_empty():
		_small_button("Open a station in %s..." % country.name, _open_station_panel.bind(country))
		return
	var id := int(s["id"])
	var size := int(s["size"])
	var aggr := int(s["aggression"])
	var redo := func() -> void:
		_changed()
		_refresh_document()
	_small_button("Smaller", func() -> void:
		system.set_posture(id, size - 1, aggr)
		redo.call(), size <= 1)
	_small_button("Larger (%s)" % ServiceText.millions(int(system.open_cost(country.id, mini(size + 1, 3))["money"]) - int(system.open_cost(country.id, size)["money"])), func() -> void:
		system.set_posture(id, size + 1, aggr)
		redo.call(), size >= 3)
	_small_button("Aggressiveness -", func() -> void:
		system.set_posture(id, size, aggr - 1)
		redo.call(), aggr <= 1)
	_small_button("Aggressiveness + (now %d)" % aggr, func() -> void:
		system.set_posture(id, size, aggr + 1)
		redo.call(), aggr >= 10)
	_small_button("Close the station", func() -> void:
		system.close_station(id)
		redo.call())


## Under the Stations page: raise a section, or give a leaderless one a chief.
func _section_buttons() -> void:
	var sections: SectionSystem = GameState.sections
	_small_button("Raise a new section (%s)..." % ServiceText.millions(SectionSystem.RAISE_COST), _open_chief_panel.bind(-1))
	for s: Dictionary in sections.all_sections():
		if str(s["chief_id"]) == "":
			_small_button("A chief for the %s..." % s["name"], _open_chief_panel.bind(int(s["id"])))


## A centred panel in a scroll box no taller than the window.
func _new_panel(title_text: String) -> VBoxContainer:
	if _station_panel != null:
		_station_panel.queue_free()
	_station_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#191d23")
	style.set_border_width_all(2)
	style.border_color = Palette.ACCENT
	style.set_content_margin_all(16)
	_station_panel.add_theme_stylebox_override("panel", style)
	get_tree().current_scene.add_child(_station_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(740, mini(560, int(get_viewport_rect().size.y) - 120))
	_station_panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var title := Label.new()
	title.text = title_text
	title.add_theme_color_override("font_color", Palette.ACCENT)
	box.add_child(title)
	return box


func _close_panel_button(box: VBoxContainer) -> void:
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(func() -> void:
		_station_panel.queue_free()
		_station_panel = null)
	box.add_child(cancel)
	_station_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)


func _panel_done(text: String) -> void:
	_status(text)
	_station_panel.queue_free()
	_station_panel = null
	_changed()
	_refresh_document()


## A new station: its size and aggressiveness.
func _open_station_panel(country: Country) -> void:
	var system: StationSystem = GameState.stations
	var box := _new_panel("A NEW STATION IN %s" % country.name.to_upper())
	var ink := Color("#e3e1db")
	var size_state := [2]
	var aggr_state := [5]
	var info := Label.new()
	info.add_theme_color_override("font_color", ink)
	var describe := func() -> void:
		info.text = "Size: %s (%s to open) · aggressiveness %d of 10   (more aggressive: more results, more risk)" % [
				StationSystem.size_words(size_state[0]), ServiceText.millions(int(system.open_cost(country.id, size_state[0])["money"])), aggr_state[0]]
	var size_row := HBoxContainer.new()
	box.add_child(size_row)
	for n in [1, 2, 3]:
		var b := Button.new()
		b.text = "%s (%s, %d h/week)" % [StationSystem.size_words(n), ServiceText.millions(int(system.open_cost(country.id, n)["money"])), StationSystem.MAN_HOURS[n]]
		b.pressed.connect(func() -> void:
			size_state[0] = n
			describe.call())
		size_row.add_child(b)
	var slider := HSlider.new()
	slider.min_value = 1
	slider.max_value = 10
	slider.step = 1
	slider.value = 5
	slider.custom_minimum_size = Vector2(300, 24)
	slider.value_changed.connect(func(v: float) -> void:
		aggr_state[0] = int(v)
		describe.call())
	box.add_child(slider)
	describe.call()
	box.add_child(info)
	var hint := Label.new()
	hint.text = "A career head of station runs it; its informers grow month by month. Our sections work better in a country where we have a station."
	hint.add_theme_color_override("font_color", ink)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	var open := Button.new()
	open.text = "Open the station"
	open.pressed.connect(func() -> void:
		var why := system.open_blocker(country.id, size_state[0])
		if why != "":
			_status(why)
			return
		system.open_station(country.id, size_state[0], aggr_state[0])
		_panel_done("A station is opened in %s." % country.name))
	box.add_child(open)
	_close_panel_button(box)


## Choose a Section Chief: for a new section (-1) or one run by its deputy.
func _open_chief_panel(section_id: int) -> void:
	var sections: SectionSystem = GameState.sections
	if sections.candidates().is_empty():
		sections.offer_candidates()
	var section := sections.get_section(section_id)
	var box := _new_panel("A NEW SECTION" if section.is_empty() else "A NEW CHIEF FOR THE %s" % str(section["name"]).to_upper())
	var ink := Color("#e3e1db")
	var hint := Label.new()
	hint.text = "Choose the Section Chief. He brings his officers; what he is worth, we will learn from his work." \
			+ (" The section forms in the capital." if section.is_empty() else "")
	hint.add_theme_color_override("font_color", ink)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	for id in sections.candidates():
		var c := GameState.session.world.get_character(str(id))
		if c == null:
			continue
		# The summary as wrapped text with its own button: a Button that wraps
		# its text measures itself far too tall.
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var text := Label.new()
		var skills: Array[String] = []
		for skill_id in ["analysis", "tradecraft", "management", "nerve"]:
			if c.has_attribute(skill_id):
				var attribute := Data.get_entry("character_attributes", skill_id)
				skills.append("%s %s" % [attribute["name"], DocumentWriter.estimate_number(c, attribute)])
		text.text = sections.chief_summary(c) + ("\nSkills as we know them: " + " · ".join(skills) if not skills.is_empty() else "")
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(560, 0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_color_override("font_color", ink)
		row.add_child(text)
		var b := Button.new()
		b.text = "Choose"
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
		var chief_id := str(id)
		b.pressed.connect(func() -> void:
			if section.is_empty():
				var why := sections.raise_blocker(chief_id)
				if why != "":
					_status(why)
					return
				var raised := sections.raise_section(chief_id)
				_panel_done("The %s is formed under %s." % [raised["name"], c.display_name()])
			elif sections.appoint_chief(section_id, chief_id):
				_panel_done("%s takes command of the %s." % [c.display_name(), section["name"]]))
		box.add_child(row)
		box.add_child(HSeparator.new())
	_close_panel_button(box)
