class_name DocumentWriter
extends RefCounted
## Turns game data into documents for DocumentView: what the player reads.
##
## The rule: the player reads what an intelligence service would write.
## Hidden numbers (attributes, stability, evidence weights, readiness) drive the
## simulation but never appear; they become words. Unknowns are listed as gaps
## in the file. The truth is only shown in debug mode (F12, GameState.debug_reveal).

const DEBUG_COLOR := "#1d4f91"


# --- Personal files ----------------------------------------------------------

static func person(c: Character) -> Dictionary:
	var world: World = GameState.session.world
	var stamp := ""
	if c.status == "arrested":
		stamp = "ARRESTED"
	elif c.status == "exiled":
		stamp = "IN EXILE"
	elif _max_suspicion(c) >= 0.63:
		stamp = "UNDER SUSPICION"
	return {
		"classification": "SECRET",
		"file": "PERSONAL FILE No. %s" % _number(c.id),
		"date": GameState.session.date.format_long(),
		"title": "Personal file",
		"subject": c.display_name(),
		"body": person_body(c),
		"signature": "Records Section, Counter-Intelligence Directorate",
		"stamp": stamp,
	}


static func person_body(c: Character) -> String:
	var world: World = GameState.session.world
	var country := world.get_country(c.country_id)
	var lines: Array[String] = []
	lines.append("[b]Name:[/b] %s" % c.full_name())
	lines.append("[b]Position:[/b] %s" % _position(c))
	lines.append("[b]Country:[/b] %s" % country.name)
	lines.append("[b]Born:[/b] %d" % c.birth_year)
	lines.append("[b]Influence:[/b] %d/100" % Influence.of(c, Data.registry, GameState.session))
	if GameState.holds != null and c.id != world.player_character_id:
		lines.append("[b]Our hold:[/b] " + hold_line(c))
	var factions: Array[String] = []
	for f in c.faction_ids:
		factions.append(str(Data.get_entry("factions", f).get("name", f)))
	if not factions.is_empty():
		lines.append("[b]Circles:[/b] %s" % _join(factions))
	if c.heritage != "":
		lines.append("[b]Family:[/b] %s" % c.heritage)
	if c.status != "active":
		lines.append("[b]Status:[/b] %s" % c.status)
	if GameState.sources != null:
		var src: Dictionary = GameState.sources.source_of(c.id)
		if not src.is_empty():
			lines.append("[b]Ours:[/b] %s" % source_line(src))
	if GameState.investigations != null:
		var case: Dictionary = GameState.investigations.case_on(c.id)
		if not case.is_empty():
			lines.append("[b]Under investigation:[/b] case %d, goal: %s, %s." % [int(case["id"]),
					GameState.investigations.goal_name(str(case["goal"])).to_lower(), GameState.investigations.progress_words(case)])
	if GameState.secrets != null:
		var items: Array = GameState.secrets.secrets_on(c.id)
		if not items.is_empty():
			lines.append("[b]What we hold on them:[/b] " + "; ".join(items.map(func(e: Dictionary) -> String: return GameState.secrets.line(c.id, e))) + ".")
	if GameState.operations != null:
		var op: Dictionary = GameState.operations.operation_on(c.id)
		if not op.is_empty():
			lines.append("[b]Operation under way:[/b] %s. %s" % [GameState.operations.type_name(str(op["type"])).to_lower(), GameState.operations.status_words(op)])
	if GameState.captives != null:
		var captive: Dictionary = GameState.captives.captive_of(c.id)
		if not captive.is_empty():
			lines.append("[b]In our custody[/b] since %s. Questioned %d time(s)%s." % [GameState.session.date_at(int(captive["since"])).format_long(),
					int(captive["rounds"]), ", being questioned now" if captive.get("busy", false) else ""])

	if c.has_attribute("standing"):
		lines.append("")
		lines.append("[b]AS DIRECTOR[/b]")
		lines.append(skill_table(c, true))

	lines.append("")
	lines.append("[b]SKILLS[/b]")
	lines.append(skill_table(c))

	lines.append("")
	lines.append("[b]ASSESSMENT[/b]")
	lines.append(assessment(c))

	var habits := known_traits(c)
	if habits != "":
		lines.append("")
		lines.append("[b]CHARACTER AND HABITS[/b]")
		lines.append(habits)

	var suspicions := suspicion_prose(c)
	if suspicions != "":
		lines.append("")
		lines.append("[b]SUSPICIONS[/b]")
		lines.append(suspicions)

	var gaps := unknowns(c)
	if gaps != "":
		lines.append("")
		lines.append("[b]GAPS IN THE FILE[/b]")
		lines.append(gaps)

	var refs := file_references(c)
	if refs != "":
		lines.append("")
		lines.append("[b]FILE REFERENCES[/b]")
		lines.append(refs)

	if GameState.debug_reveal:
		lines.append("")
		lines.append(_debug_person(c))
	return "\n".join(lines)


static func _position(c: Character) -> String:
	var role := str(Data.get_entry("roles", c.role).get("name", c.role))
	if c.id == GameState.session.world.player_character_id:
		return "Director of the %s (the agency's chief)" % GameState.session.agency.name
	for g: Group in GameState.session.world.groups.values():
		if g.commander_id == c.id:
			var position := str(Data.get_entry("groups", g.type_id).get("commander_position", ""))
			var country := GameState.session.world.get_country(g.country_id)
			if position != "":
				return position.replace("{adj}", country.adjective if country != null else "")
			return "Head of the %s" % g.name
	return role


## "45/100 (our source 45, retainer 15)", plus a foreign hold once we suspect it.
static func hold_line(c: Character) -> String:
	var b: Dictionary = GameState.holds.breakdown(c)
	var parts: Array[String] = []
	var p: Dictionary = b["parts"]
	for key in p:
		parts.append("%s %d" % [key, roundi(float(p[key]))])
	var text := "%d/100" % int(b["total"])
	if not parts.is_empty():
		text += " (%s)" % ", ".join(parts)
	if bool(b["burned"]):
		text += " [i]burned: they know we used them[/i]"
	if int(b["foreign"]) > 0 and GameState.session.knowledge.suspicion(c.id, "foreign_agent") >= 0.5:
		var country: Country = GameState.session.world.get_country(str(b["foreign_country"]))
		text += ". [b]Held by the %s service[/b] (about %d)" % [country.adjective if country != null else "a foreign", int(b["foreign"])]
	return text


## One attribute as the service knows it: "62" when certain, "62 ±8" with
## the uncertainty, "?" while it is still no better than a guess.
static func estimate_number(c: Character, attribute: Dictionary) -> String:
	var e := GameState.session.knowledge.get_estimate(c.id, attribute)
	var prior_sd := sqrt(float(Knowledge.prior(attribute)[1]))
	if float(e["sd"]) > prior_sd * 0.8:
		return "?"
	var value := roundi(float(e["mean"]))
	var text := ("%+d" % value) if float(attribute["min"]) < 0.0 else str(value)
	if float(e["sd"]) >= 1.5:
		text += " ±%d" % roundi(float(e["sd"]))
	return text


## Attributes as numbers, two to a row (one line, so it stays one table).
## director: only the Director's five attributes; otherwise everything else.
static func skill_table(c: Character, director: bool = false) -> String:
	var cells: Array[String] = []
	var own := c.id == GameState.session.world.player_character_id
	for a in Data.get_all("character_attributes"):
		if not c.has_attribute(str(a["id"])) or bool(a.get("director", false)) != director:
			continue
		var number := str(c.get_attribute(str(a["id"]))) if own and director else estimate_number(c, a)
		var shown := "[color=#%s]%s[/color]" % [Palette.TEXT_DIM.to_html(false), number] if number == "?" else "[b]%s[/b]" % number
		cells.append("[cell]%s  [/cell][cell]%s      [/cell]" % [a["name"], shown])
	if cells.is_empty():
		return ""
	return "[table=4]%s[/table]" % "".join(cells)


## "He is almost certainly loyal to the government and in good health. He is
## probably open to money. He may be careless with secrets."
static func assessment(c: Character) -> String:
	var knowledge: Knowledge = GameState.session.knowledge
	var by_word := {"almost certainly": [], "probably": [], "possibly": []}
	for entry in Data.get_all("attribute_phrases"):
		if not c.has_attribute(str(entry["id"])):
			continue
		var attribute := Data.get_entry("character_attributes", entry["id"])
		var e := knowledge.get_estimate(c.id, attribute)
		var probs := Likelihood.band_probabilities(e["mean"], e["sd"], float(attribute["min"]), float(attribute["max"]))
		var best := 0
		for i in probs.size():
			if probs[i] > probs[best]:
				best = i
		var word := Likelihood.confidence_word(probs[best])
		if word != "" and best != 2:   # "moderate" says little; leave it out
			by_word[word].append(str(entry["bands"][best]))
	var he := _pronoun(c)
	var sentences: Array[String] = []
	if not by_word["almost certainly"].is_empty():
		sentences.append("%s is almost certainly %s." % [he, _join(by_word["almost certainly"])])
	if not by_word["probably"].is_empty():
		sentences.append("%s is probably %s." % [he, _join(by_word["probably"])])
	if not by_word["possibly"].is_empty():
		sentences.append("%s may be %s." % [he, _join(by_word["possibly"])])
	if sentences.is_empty():
		return "The service has no reliable assessment yet."
	return " ".join(sentences)


static func unknowns(c: Character) -> String:
	if c.id == GameState.session.world.player_character_id:
		return ""
	var knowledge: Knowledge = GameState.session.knowledge
	var topics: Array[String] = []
	for entry in Data.get_all("attribute_phrases"):
		if not c.has_attribute(str(entry["id"])):
			continue
		var attribute := Data.get_entry("character_attributes", entry["id"])
		if knowledge.describe(c.id, attribute) == Likelihood.UNKNOWN:
			topics.append(str(entry["topic"]))
	if topics.is_empty():
		return ""
	return "Not yet established: %s %s." % [_possessive(c), _join(topics)]


static func known_traits(c: Character) -> String:
	var knowledge: Knowledge = GameState.session.knowledge
	var known: Array[String] = []
	for t in c.trait_ids:
		var entry := Data.get_entry("traits", t)
		if knowledge.knows_trait(c.id, entry):
			known.append(str(entry.get("name", t)).to_lower())
	var text := ""
	if not known.is_empty():
		text = "Known to the service: %s." % _join(known)
	if c.id != GameState.session.world.player_character_id:
		text += ("\n" if text != "" else "") + "[i]Other habits and secrets may not yet be known.[/i]"
	return text


static func suspicion_prose(c: Character) -> String:
	var knowledge: Knowledge = GameState.session.knowledge
	var he := _pronoun(c)
	var sentences: Array[String] = []
	for kind_entry in Data.get_all("suspicions"):
		var kind := str(kind_entry["id"])
		var level := knowledge.suspicion(c.id, kind)
		if level <= 0.0:
			continue
		var what := str(kind_entry["name"]).to_lower()
		if kind == "foreign_agent":
			var detail := knowledge.suspicion_detail(c.id, kind)
			var country: Country = GameState.session.world.get_country(detail) if detail != "" else null
			what = "working for the %s intelligence service" % country.adjective if country != null else "working for a foreign intelligence service"
		var word := Knowledge.suspicion_words(level)
		match word:
			"almost certainly", "probably":
				sentences.append("%s is %s %s." % [he, word, what])
			"possibly":
				sentences.append("%s may be %s." % [he, what])
			_:
				sentences.append("There are faint signs that %s is %s." % [he.to_lower(), what])
	return " ".join(sentences)


static func file_references(c: Character) -> String:
	var lines: Array[String] = []
	for r in GameState.session.knowledge.reports_on(c.id):
		if r.get("kind", "intel") in ["intel", "mishap"]:
			lines.append("%s   %s   (IR-%s)" % [GameState.session.date_at(r["tick"]).format_iso(), r["title"], _pad(int(r["id"]))])
	return "\n".join(lines)


static func _debug_person(c: Character) -> String:
	var lines: Array[String] = ["[color=%s][b]DEBUG: HIDDEN TRUTH (F12)[/b]" % DEBUG_COLOR]
	var traits: Array[String] = []
	for t in c.trait_ids:
		traits.append(str(Data.get_entry("traits", t).get("name", t)))
	lines.append("True traits: %s" % ", ".join(traits))
	var g: float = GameState.actors.grievance_of(c)
	lines.append("Grievance %d · coup readiness %d (plots at %d) · espionage readiness %d (sells out at %d)" % [
			roundi(g), roundi(Motives.coup_readiness(c, g)), roundi(Motives.COUP_READINESS),
			roundi(Motives.espionage_readiness(c)), roundi(Motives.ESPIONAGE_READINESS)])
	if c.secret_employer != "":
		lines.append("SECRETLY WORKS FOR: %s" % GameState.session.world.get_country(c.secret_employer).name)
	var plan: Dictionary = GameState.session.actors.plan_involving(c.id)
	if not plan.is_empty():
		lines.append("Involved in: %s (%s)" % [Data.get_entry("actor_plans", plan["type"]).get("name", ""), plan["status"]])
	var state: ActorState = GameState.session.actors
	var last: Dictionary = state.last_needs.get(c.id, {})
	if not last.is_empty():
		var n: Dictionary = last["needs"]
		lines.append("Needs: survival %d · growth %d · impact %d · motivation %.1f (acts from %d)" % [
				roundi(n["survival"]), roundi(n["growth"]), roundi(n["impact"]), float(last["motivation"]), roundi(Needs.MOTIVATION_TO_ACT)])
		var seen: Dictionary = last.get("seen", {})
		lines.append("Sees ahead: government falls %d%% · crackdown %d%% · Director replaced %d%%" % [
				roundi(100 * float(seen.get("fall", 0))), roundi(100 * float(seen.get("crackdown", 0))), roundi(100 * float(seen.get("director", 0)))])
	if state.fear.get(c.id, 0.0) > 0.0 or state.influence.get(c.id, 0.0) > 0.0:
		lines.append("Fear %.2f · influence %d" % [float(state.fear.get(c.id, 0.0)), roundi(float(state.influence.get(c.id, 0.0)))])
	if not state.conduct.get(c.id, []).is_empty():
		lines.append("Did: %s" % "; ".join(state.conduct[c.id]))
	if not state.experience.get(c.id, {}).is_empty():
		var learned: Array[String] = []
		for a in state.experience[c.id]:
			learned.append("%s %+.1f" % [a, float(state.experience[c.id][a])])
		lines.append("Learned: %s" % ", ".join(learned))
	var attrs: Array[String] = []
	for a in Data.get_all("character_attributes"):
		if not c.has_attribute(str(a["id"])):
			continue
		attrs.append("%s %d" % [a["name"], c.get_attribute(str(a["id"]))])
	lines.append(", ".join(attrs))
	lines.append("[/color]")
	return "\n".join(lines)


# --- Units and countries -----------------------------------------------------

static func group(g: Group) -> Dictionary:
	var world: World = GameState.session.world
	var commander := world.get_character(g.commander_id)
	var lines: Array[String] = [
		"[i]%s[/i]" % Data.get_entry("groups", g.type_id).get("description", ""),
		"",
		"[b]Commanding:[/b] %s" % commander.display_name(),
		"[b]Also serving:[/b] %s" % _join(Array(g.member_names)),
		"",
		"[b]PERSONAL FILE OF THE COMMANDER[/b]",
		"",
		person_body(commander),
	]
	return {
		"classification": "SECRET",
		"file": "UNIT FILE No. %s" % _number(g.id),
		"date": GameState.session.date.format_long(),
		"title": g.name,
		"subject": "Unit file",
		"body": "\n".join(lines),
		"signature": "Records Section",
		"stamp": "UNDER SUSPICION" if _max_suspicion(commander) >= 0.63 else "",
	}


static func country(c: Country) -> Dictionary:
	var world: World = GameState.session.world
	var leader := world.get_character(c.leader_id)
	var lines: Array[String] = [
		"[b]Capital:[/b] %s" % c.capital,
		"[b]Government:[/b] %s" % Data.get_entry("regime_types", c.regime_type).get("name", c.regime_type),
		"[b]Head of state:[/b] %s" % (leader.display_name() if leader != null else "unknown"),
		"[b]Alignment:[/b] %s" % Data.get_entry("blocs", c.bloc).get("name", c.bloc),
		"[b]Population:[/b] about %d million" % maxi(1, roundi(c.population_millions)),
		"",
		"[b]SITUATION[/b]",
		"The country is %s." % situation_words(c.stability),
		"Its security service is %s." % security_words(c.counterintel_strength),
	]
	if GameState.aims != null:
		lines.append("")
		lines.append("[b]NATIONAL AIMS[/b]")
		lines.append(("The government wants to: %s." if c.id == world.home_country_id else "As far as we can tell, its government wants to: %s.") % GameState.aims.describe(c.id))
	if GameState.stations != null and DocumentWriter.station_line(c) != "":
		lines.append(DocumentWriter.station_line(c))
	if c.id == world.home_country_id:
		lines.append("This is our own country.")
		var traits: Array = GameState.session.profile.get("traits", [])
		if not traits.is_empty():
			lines.append("")
			lines.append("[b]OUR POSITION[/b]")
			for id in traits:
				var t := Data.get_entry("country_traits", str(id))
				lines.append("- %s [b]%s.[/b] %s" % ["Strength:" if t.get("kind") == "strength" else "Weakness:", t.get("name", id), t.get("text", "")])
	if c.is_superpower:
		if c.id != world.home_country_id:
			lines.append("One of the two great powers.")
		if GameState.escalation != null:
			lines.append("")
			lines.append("[b]THE GREAT POWERS[/b]")
			lines.append(GameState.escalation.text())
			if GameState.debug_reveal:
				var st: Dictionary = GameState.escalation.state_of(c.id)
				lines.append("[color=%s]DEBUG: real %d, shown %d, estimate %.1f, taboo %d[/color]" % [DEBUG_COLOR, int(st["real"]), int(st["shown"]), float(st["estimate"]), int(st["taboo"])])
	var peoples := country_peoples(c)
	if peoples != "":
		lines.append("")
		lines.append("[b]PEOPLES[/b]")
		lines.append(peoples)
	var past := country_history(c)
	if past != "":
		lines.append("")
		lines.append("[b]HISTORY[/b]")
		lines.append(past)
	return {
		"classification": "CONFIDENTIAL",
		"file": "COUNTRY BRIEF",
		"date": GameState.session.date.format_long(),
		"title": c.name,
		"subject": "Country brief",
		"body": "\n".join(lines),
		"signature": "Analysis Directorate",
	}


## The country's past, from the world's History: origins, colonial past,
## revolutions, coups, rulers and notable events.
static func country_history(c: Country) -> String:
	var history: History = GameState.session.world.history
	if history == null or c.history_id == "":
		return ""
	var p := history.polity(c.history_id)
	if p.is_empty():
		return ""
	var lines: Array[String] = []
	var origin := "Its history as a state begins in %d" % int(p["founded"])
	if int(p["founded"]) <= History.START_YEAR:
		origin = "One of the old states, already in the records of %d" % History.START_YEAR
	lines.append(origin + ".")
	if str(p["colonial_master"]) != "":
		lines.append("Formerly ruled by %s; independent since %d." % [p["colonial_master"], int(p["independence_year"])])
	elif int(p["independence_year"]) > 0:
		lines.append("Independent since %d." % int(p["independence_year"]))
	if str(p.get("twin", "")) != "":
		lines.append("Divided after the Second Great War, in %d. The other half: %s." % [int(p.get("divided", 0)), history.polity(str(p["twin"])).get("name", "?")])
	if p.get("disarmed", false):
		lines.append("Occupied after the Second Great War and left neutral, without an army.")
	if not p["revolutions"].is_empty():
		lines.append("Revolutions: %s." % ", ".join(Array(p["revolutions"]).map(func(y: Variant) -> String: return str(int(y)))))
	var coups: Array = Array(p["coup_years"])
	if not coups.is_empty():
		lines.append("Coups d'état: %s." % ", ".join(coups.map(func(y: Variant) -> String: return str(int(y)))))
	var wars: Array = Array(p["wars"])
	if not wars.is_empty():
		lines.append("Wars fought: %d, the last %s." % [wars.size(), wars[-1]])
	var rulers: Array = Array(p["rulers"])
	if not rulers.is_empty():
		var notable: Array[String] = []
		for r in rulers.slice(maxi(0, rulers.size() - 4)):
			var label := "%s %s" % [r["title"], r["name"]]
			if str(r.get("epithet", "")) != "":
				label += " " + str(r["epithet"])
			notable.append("%s (%d-%d)" % [label, int(r["from"]), int(r["to"])])
		lines.append("Recent rulers: %s." % "; ".join(notable))
	var remembered := history.figures_where("polity", c.history_id).slice(0, 4)
	if not remembered.is_empty():
		var names: Array[String] = []
		for f in remembered:
			names.append("%s (%s)" % [f["name"], f["role"]])
		lines.append("Remembered: %s." % "; ".join(names))
	var events := history.events_of(c.history_id).filter(func(e: Dictionary) -> bool: return int(e["importance"]) >= 2)
	if not events.is_empty():
		lines.append("")
		for e in events.slice(maxi(0, events.size() - 8)):
			lines.append("%d   %s" % [int(e["year"]), e["text"]])
	return "\n".join(lines)


## Who lives in the country, and how minorities are treated.
static func country_peoples(c: Country) -> String:
	var history: History = GameState.session.world.history
	if history == null or c.history_id == "":
		return ""
	var p := history.polity(c.history_id)
	var by_people := {}
	for r in c.map_indices:
		var people_id := str(history.provinces[r]["people"])
		if not by_people.has(people_id):
			by_people[people_id] = []
		by_people[people_id].append(r)
	var lines: Array[String] = []
	var ruling: Dictionary = history.peoples.get(str(p["people"]), {})
	if not ruling.is_empty():
		lines.append("The state belongs to %s." % ruling["name"])
	for people_id in by_people:
		if people_id == str(p["people"]):
			continue
		var people: Dictionary = history.peoples[people_id]
		var worst := 0.0
		var provinces: Array[String] = []
		for r in by_people[people_id]:
			worst = maxf(worst, float(history.provinces[r]["oppression"]))
			provinces.append(history.province_name(r))
		lines.append("%s of %s %s." % [_cap(str(people["name"])), _join(provinces), History.oppression_words(worst)])
	return "\n".join(lines)


static func _cap(text: String) -> String:
	return text.substr(0, 1).to_upper() + text.substr(1)


## The world's chronicle: the major events of 500 years, by century.
static func archives() -> Dictionary:
	var history: History = GameState.session.world.history
	if history == null:
		return {"classification": "RESTRICTED", "title": "Archives", "body": "[i]No history was recorded for this world.[/i]"}
	var lines: Array[String] = [
		"A chronicle of the world from %d to %d, compiled by the service's historians. Only events of note are recorded here; country briefs hold each nation's own history." % [History.START_YEAR, History.END_YEAR],
	]
	var century := -1
	for e in history.events:
		if int(e["importance"]) < 2:
			continue
		var c := int(e["year"]) / 100
		if c != century:
			century = c
			lines.append("")
			lines.append("[b]THE %s[/b]" % _century_name(c))
		var text := str(e["text"])
		if int(e["importance"]) >= 3:
			text = "[b]%s[/b]" % text
		lines.append("%d   %s" % [int(e["year"]), text])
	return {
		"classification": "RESTRICTED",
		"file": "ARCHIVES",
		"date": GameState.session.date.format_long(),
		"title": "Chronicle of the world",
		"subject": "%d-%d" % [History.START_YEAR, History.END_YEAR],
		"body": "\n".join(lines),
		"signature": "Historical Section, Analysis Directorate",
	}


## The peoples of the world: homelands, where they live in 1978, how they are
## treated, and the turning points of their history.
static func peoples_document() -> Dictionary:
	var world: World = GameState.session.world
	var history: History = world.history
	if history == null:
		return {"title": "Peoples of the world", "body": "[i]No records.[/i]"}
	var lines: Array[String] = ["The peoples of the world, their states and their treatment, as of %s." % GameState.session.date.format_long()]
	var country_of := {}
	for c: Country in world.countries.values():
		for r in c.map_indices:
			country_of[r] = c
	for people: Dictionary in history.peoples.values():
		lines.append("")
		lines.append("[b]%s[/b]" % str(people["name"]).to_upper())
		var own: Array[String] = []
		var minorities: Array[String] = []
		for r in people["provinces"]:
			var c: Country = country_of.get(r)
			if c == null:
				continue
			var owner := history.polity(c.history_id)
			if str(owner.get("people", "")) == people["id"]:
				if not own.has(c.name):
					own.append(c.name)
			else:
				minorities.append("in %s (%s), where they %s" % [c.name, history.province_name(r),
						History.oppression_words(float(history.provinces[r]["oppression"]))])
		if not own.is_empty():
			lines.append("States of their own: %s." % _join(own))
		else:
			lines.append("No state of their own.")
		if not minorities.is_empty():
			lines.append("Living under others: %s." % "; ".join(minorities))
		if int(people["awakened"]) > 0:
			lines.append("National awakening: %d." % int(people["awakened"]))
		var turning: Array = history.events.filter(func(e: Dictionary) -> bool:
			return e["kind"] in ["massacre", "uprising", "rebellion", "awakening"] and not e["regions"].is_empty() \
					and people["provinces"].has(int(e["regions"][0])))
		for e in turning.slice(maxi(0, turning.size() - 4)):
			lines.append("  %d   %s" % [int(e["year"]), e["text"]])
	return {
		"classification": "RESTRICTED", "file": "ARCHIVES", "date": GameState.session.date.format_long(),
		"title": "Peoples of the world", "subject": "Ethnographic survey", "body": "\n".join(lines),
		"signature": "Historical Section, Analysis Directorate",
	}


## Who's who: the famous figures of 500 years.
static func figures_document() -> Dictionary:
	var history: History = GameState.session.world.history
	if history == null:
		return {"title": "Who's who", "body": "[i]No records.[/i]"}
	var famous: Array = history.figures.values().filter(func(f: Dictionary) -> bool: return int(f["fame"]) >= 2)
	famous.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["born"]) < int(b["born"]))
	var lines: Array[String] = ["Figures of note in the history of the world, in order of birth."]
	for f in famous:
		var people: Dictionary = history.peoples.get(str(f["people"]), {})
		var life := "%d-%d" % [int(f["born"]), int(f["died"])] if int(f["died"]) > 0 else "born %d, living" % int(f["born"])
		lines.append("")
		lines.append("[b]%s[/b]  (%s)  %s%s" % [f["name"], life, f["role"], (", " + str(people.get("adjective", ""))) if not people.is_empty() else ""])
		for d in f["deeds"]:
			lines.append("  " + str(d))
	return {
		"classification": "RESTRICTED", "file": "ARCHIVES", "date": GameState.session.date.format_long(),
		"title": "Who's who", "subject": "Figures of history", "body": "\n".join(lines),
		"signature": "Historical Section, Analysis Directorate",
	}


static func _century_name(c: int) -> String:
	return "%dTH CENTURY" % (c + 1)


static func situation_words(stability: int) -> String:
	if stability < 25:
		return "unstable, with open unrest"
	if stability < 45:
		return "restless"
	if stability < 65:
		return "calm on the surface"
	return "stable"


static func security_words(strength: int) -> String:
	if strength < 35:
		return "weak"
	if strength < 60:
		return "capable"
	if strength < 80:
		return "formidable"
	return "among the most formidable in the world"


# --- The agency ----------------------------------------------------------------

static func agency_document() -> Dictionary:
	var session: GameSession = GameState.session
	var agency := session.agency
	var world := session.world
	var words := ["skeleton", "modest", "solid", "strong", "formidable"]
	var lines: Array[String] = []
	var chief := world.get_character(world.player_character_id)
	var bg := Data.get_entry("chief_backgrounds", agency.chief_background)
	lines.append("[b]Director:[/b] %s (%s)" % [chief.full_name() if chief != null else "vacant", bg.get("name", "")])
	if chief != null and chief.has_attribute("standing"):
		lines.append(GameState.agency.director_numbers(chief))
	if chief != null and chief.heritage != "":
		lines.append(chief.heritage)
	if not bg.is_empty():
		lines.append("[i]Strength:[/i] %s" % bg.get("strength", ""))
		lines.append("[i]Weakness:[/i] %s" % bg.get("weakness", ""))
	if GameState.aims != null:
		lines.append("")
		lines.append("[b]NATIONAL AIMS[/b]")
		lines.append("Judged at every review, %+d each met, %+d each missed: %s." % [AimsSystem.TRUST_MET, -AimsSystem.TRUST_MISSED, GameState.aims.describe(world.home_country_id)])
	lines.append("")
	lines.append(community_text())
	lines.append("")
	lines.append("[b]DIRECTORATES[/b]")
	for d in Data.get_all("directorates"):
		var level := agency.level(str(d["id"]))
		lines.append("[b]%s[/b]: %d/%d (%s). %s" % [d["name"], level, words.size() - 1, words[level], d["description"]])
	lines.append("")
	lines.append("Officers: %d man-hours a week." % ServiceState.man_hours_capacity(world, int(session.mod("man_hours"))))
	if agency.chiefs.size() > 1:
		lines.append("")
		lines.append("[b]PAST DIRECTORS[/b]")
		for c in agency.chiefs:
			if int(c["to"]) >= 0:
				lines.append("%s (%s), %s to %s. %s" % [c["name"], Data.get_entry("chief_backgrounds", c["background"]).get("name", ""),
						session.date_at(int(c["from"])).format_long(), session.date_at(int(c["to"])).format_long(), c["reason"]])
		lines.append("Directors dismissed: %d. After %d, the government will dissolve the agency." % [agency.dismissals, Agency.MAX_DISMISSALS])
	if GameState.politics != null:
		lines.append("")
		lines.append(politics_text())
	return {
		"classification": "TOP SECRET",
		"file": "THE AGENCY",
		"date": session.date.format_long(),
		"title": agency.name,
		"subject": "Organisation and leadership",
		"body": "\n".join(lines),
		"signature": "Office of the Director",
	}


## The community: origin, branches, capabilities, programmes, dark money.
static func community_text() -> String:
	var session: GameSession = GameState.session
	var agency := session.agency
	var lines: Array[String] = []
	var origin := Data.get_entry("agency_origins", agency.origin)
	if not origin.is_empty():
		lines.append("[b]ORIGIN[/b]")
		lines.append("[b]%s.[/b] %s" % [origin["name"], origin["description"]])
		lines.append("")
	lines.append("[b]BRANCHES[/b]")
	for b: Dictionary in agency.branches:
		var form := Data.get_entry("agency_forms", str(b["form"]))
		var duties: Array = (b["duties"] as Array).map(func(d: Variant) -> String: return str(Agency.DUTY_NAMES.get(str(d), d)))
		lines.append("[b]%s[/b]: %s for %s. Tradecraft %s." % [b["name"], str(form.get("name", b["form"])).to_lower(),
				", ".join(duties), CommunitySystem.craft_words(float(b["tradecraft"]))])
	if agency.branches.size() > 1:
		lines.append("[i]Several branches: a scandal in one does not sink the others, but each needs its own officers, and foreign services have more doors to knock on.[/i]")
	if agency.cut_hours > 0:
		lines.append("The government has cut %d man-hours a week from the officer corps; hiring rebuilds it." % agency.cut_hours)
	lines.append("")
	lines.append("[b]CAPABILITIES[/b]")
	var any := false
	for c in Data.get_all("capabilities"):
		var level := agency.capability(str(c["id"]))
		if level <= 0:
			continue
		any = true
		var due := ""
		if agency.renewals.has(str(c["id"])):
			due = "  [color=#d9573f]Needs money by %s.[/color]" % session.date_at(int(agency.renewals[str(c["id"])])).format_long()
		lines.append("[b]%s[/b]: %s. %s%s" % [c["name"], CommunitySystem.level_words(level), c["description"], due])
	if not any:
		lines.append("[i]None yet: the service does the basics and nothing more.[/i]")
	if not agency.programmes.is_empty():
		lines.append("")
		lines.append("[b]PROGRAMMES UNDER WAY[/b]")
		for p: Dictionary in agency.programmes:
			var what := ""
			match str(p["kind"]):
				"capability":
					what = "Building up %s" % str(Data.get_entry("capabilities", str(p["target"])).get("name", p["target"])).to_lower()
				"training":
					what = "Training the officers of %s" % agency.branches[mini(int(p["branch"]), agency.branches.size() - 1)]["name"]
				"hiring":
					what = "Hiring for %s" % agency.branches[mini(int(p["branch"]), agency.branches.size() - 1)]["name"]
			lines.append("%s, until %s." % [what, session.date_at(int(p["done"])).format_long()])
	if session.service.illicit > 0:
		lines.append("")
		lines.append("Dark money: %s, for bribes and silence; laundering it loses a third and may leave a trail." % ServiceText.millions(session.service.illicit))
	if not agency.downsizing.is_empty():
		lines.append("")
		lines.append("[color=#d9573f][b]The government demands cuts.[/b] An answer is expected by %s.[/color]" % session.date_at(int(agency.downsizing["since"]) + CommunitySystem.DOWNSIZE_DAYS * GameSession.HOURS_PER_DAY).format_long())
	return "\n".join(lines)


## The Director's position at home and our quarrels with other services.
static func politics_text() -> String:
	var session: GameSession = GameState.session
	var politics: PoliticsSystem = GameState.politics
	var world := session.world
	var lines: Array[String] = ["[b]THE DIRECTOR'S POSITION[/b]"]
	lines.append("Need: %s." % _cap(PoliticsSystem.need_words(session.service.need)))
	lines.append("Attention: the Director %s (%.0f matters followed personally, %.0f with full care). Cases, sources, orders, sections, a contact being cultivated and case files awaiting a decision all take some." % [
			Attention.words(session), Attention.used(session), Attention.capacity(session)])
	var deputy := politics.deputy()
	if deputy != null:
		lines.append("Deputy: %s, head of the officer corps. Should the Director fall, the deputy would be offered the post, tainted by the fall." % deputy.display_name())
	var pc: Dictionary = session.service.personal_contact
	if pc.is_empty():
		lines.append("Personal contact: none. [i](From a minister's, general's or chief of police's file, or a foreign service chief's: \"Make a personal contact\". One at a time.)[/i]")
	else:
		var c := world.get_character(str(pc["character_id"]))
		lines.append("Personal contact: %s, %s." % [c.display_name() if c != null else "?",
				("a friend in government" if c != null and c.country_id == world.home_country_id else "a back channel to their service") if pc.get("established", false) else "still being cultivated"])
	lines.append("Skeletons: %s" % PoliticsSystem.skeleton_words(politics.hidden_skeletons().size()))
	for sk: Dictionary in politics.hidden_skeletons():
		var knowers: Array = sk.get("knowers", []).map(func(id: Variant) -> String:
			var k := GameState.session.world.get_character(str(id))
			return k.display_name() if k != null else "?")
		lines.append("   %s: the service %s.%s" % [GameState.session.date_at(int(sk["tick"])).format_long(), sk["what"],
				(" Known to %s." % " and ".join(knowers)) if not knowers.is_empty() else (" Those who know have been looked after." if sk.has("knowers") else "")])
	var fights := politics.fights()
	if not fights.is_empty():
		lines.append("")
		lines.append("[b]QUARRELS WITH OTHER SERVICES[/b]  [i](send a message without words: calm, or a warning)[/i]")
		for id in fights:
			var country := world.get_country(id)
			lines.append("The %s service, until %s: %s%s." % [country.adjective,
					session.date_at(int(session.actors.retaliation[id])).format_long(),
					PoliticsSystem.signal_words(session.service.signals_in.get(id, {})),
					"; we hold something over them" if politics.leverage_over(id) else ""])
	if GameState.debug_reveal:
		lines.append("[color=%s]DEBUG: need %.0f, skeletons %d hidden[/color]" % [DEBUG_COLOR, session.service.need, politics.hidden_skeletons().size()])
	return "\n".join(lines)


# --- Stations ------------------------------------------------------------------

static func stations_document() -> Dictionary:
	var session: GameSession = GameState.session
	var system: StationSystem = GameState.stations
	var sections: SectionSystem = GameState.sections
	var world := session.world
	var lines: Array[String] = []
	lines.append("[b]INTELLIGENCE SECTIONS[/b]  [i](select one on the map, then click a province to send it)[/i]")
	for s: Dictionary in sections.all_sections():
		var chief := world.get_character(str(s["chief_id"]))
		lines.append("[b]%s[/b], under %s: %s." % [s["name"],
				chief.display_name() if chief != null else "its deputy (no Section Chief)", sections.status_line(s)])
		if GameState.debug_reveal:
			lines.append("[color=%s]DEBUG: familiarity %.0f, effectiveness %.2f, embezzling %s[/color]" % [DEBUG_COLOR,
					float(s["familiarity"]), sections.effectiveness(s, "analysis"), str(s.get("embezzling", false))])
	if sections.all_sections().is_empty():
		lines.append("[i]No sections. Raise one from the Stations page.[/i]")
	lines.append("")
	lines.append("[b]STATIONS[/b]")
	var list := system.all_stations()
	if list.is_empty():
		lines.append("[i]The agency has no stations yet. Open one from any country's brief.[/i]")
	for s: Dictionary in list:
		var country := world.get_country(s["country_id"])
		lines.append("[b]%s[/b]: %s station, aggressiveness %d of 10. Network: %s. Upkeep %s a month." % [country.name,
				StationSystem.size_words(int(s["size"])), int(s["aggression"]),
				StationSystem.network_words(float(s["network"])), ServiceText.millions(system.upkeep(s))])
		if GameState.debug_reveal:
			lines.append("[color=%s]DEBUG: network %.0f[/color]" % [DEBUG_COLOR, float(s["network"])])
	lines.append("")
	lines.append("[b]SOURCES[/b]  [i](cultivate one from a foreign person's file, where we have a station or a section)[/i]")
	if session.service.active_sources().is_empty():
		lines.append("[i]No sources.[/i]")
	for src: Dictionary in session.service.active_sources():
		var person := world.get_character(str(src["character_id"]))
		lines.append("[b]%s[/b]: %s." % [person.display_name() if person != null else "?", source_line(src)])
		if GameState.debug_reveal and src["dangle"]:
			lines.append("[color=%s]DEBUG: a dangle of the %s service[/color]" % [DEBUG_COLOR, src["dangle_by"]])
	lines.append("")
	lines.append(operations_text())
	return {
		"classification": "TOP SECRET", "file": "STATIONS", "date": session.date.format_long(),
		"title": "Sections and stations", "subject": "Our people in the field", "body": "\n".join(lines),
		"signature": "Foreign Operations Directorate",
	}


## Operations under way and lately ended, and the embassies we listen to.
static func operations_text() -> String:
	var session: GameSession = GameState.session
	var ops: OperationSystem = GameState.operations
	if ops == null:
		return ""
	var lines: Array[String] = ["[b]OPERATIONS[/b]  [i](launch one from a person's file, or a country's for an embassy)[/i]"]
	var shown := 0
	for i in range(session.service.operations.size() - 1, -1, -1):
		var op: Dictionary = session.service.operations[i]
		var recent: bool = op["status"] == "active" or int(op["log"][-1]["tick"]) > session.tick - 30 * GameSession.HOURS_PER_DAY
		if not recent or shown >= 8:
			continue
		shown += 1
		lines.append("[b]%s[/b] (%s): %s" % [ops.type_name(str(op["type"])), ops._target_name(str(op["target_id"])), ops.status_words(op)])
		if GameState.debug_reveal and op["status"] == "active":
			lines.append("[color=%s]DEBUG: readiness %.0f, detection %.0f, failure at the next point %.0f%%[/color]" % [DEBUG_COLOR,
					float(op["readiness"]), float(op["detection"]), 100.0 * ops.failure_chance(op, "action" if op["phase"] in ["prepare", "approach"] else str(op["phase"]))])
	if shown == 0:
		lines.append("[i]None.[/i]")
	var posts: Array[String] = []
	for key in session.service.listening_posts:
		if not str(key).ends_with(":fed") and int(session.service.listening_posts[key]) > session.tick:
			var c := session.world.get_country(str(key))
			posts.append("the %s embassy (until %s)" % [c.adjective if c != null else "?", session.date_at(int(session.service.listening_posts[key])).format_long()])
	if not posts.is_empty():
		lines.append("Listening to: %s." % ", ".join(posts))
	return "\n".join(lines)


## "source HERON, an agent in place (B: usually reliable); moved by money; unsuspected"
static func source_line(src: Dictionary) -> String:
	var country: Country = GameState.session.world.get_country(str(src["country_id"]))
	var text := "%s in %s, code name %s" % [SourceSystem.rank_words(str(src["rank"])), country.name if country != null else "?", SourceSystem.codename(src)]
	if src["rank"] == "contact":
		return text + "; the pitch is still to come"
	return "%s (%s: %s); moved by %s; %s%s" % [text, SourceSystem.reliability_letter(src), SourceSystem.reliability_words(src),
			SourceSystem.motive_words(str(src["motive"])), SourceSystem.exposure_words(float(src["exposure"])),
			"; " + {"exfiltrate": "being brought out", "test": "being tested"}.get(str(src.get("busy", "")), "") if str(src.get("busy", "")) != "" else ""]


static func station_line(c: Country) -> String:
	var parts: Array[String] = []
	var s: Dictionary = GameState.stations.station_in(c.id)
	if not s.is_empty():
		parts.append("Our station: %s, aggressiveness %d/10; network %s." % [StationSystem.size_words(int(s["size"])),
				int(s["aggression"]), StationSystem.network_words(float(s["network"]))])
	for sec: Dictionary in GameState.sections.sections_in(c.id):
		parts.append("Our %s: %s." % [sec["name"], GameState.sections.status_line(sec)])
	return " ".join(parts)


# --- Counter-intelligence ----------------------------------------------------

## Open counter-intelligence cases and the threat files (what / who / how).
static func counter_intelligence() -> Dictionary:
	var session: GameSession = GameState.session
	var inv: InvestigationSystem = GameState.investigations
	var world := session.world
	var lines: Array[String] = []
	lines.append("[b]THREAT FILES[/b]  [i](what we know of hidden plans: what, who, how)[/i]")
	var files := inv.open_threat_files()
	if files.is_empty():
		lines.append("[i]No indications of hidden plans.[/i]")
	for f: Dictionary in files:
		lines.append("[b]%s[/b] (since %s)" % [inv.threat_title(f), session.date_at(int(f["opened"])).format_long()])
		lines.append(inv.threat_text(f) + (" [i]Being looked into.[/i]" if f.get("busy", false) else ""))
	lines.append("")
	lines.append("[b]CASES[/b]  [i](open one from a suspect's personal file)[/i]")
	var any := false
	for case: Dictionary in session.service.open_cases():
		var c := world.get_character(str(case["character_id"]))
		if c == null or InvestigationSystem.is_holder(case):
			continue
		any = true
		lines.append("[b]Case %d: %s[/b]. Goal: %s; working %s; %s. Officers: %d h a week." % [int(case["id"]), c.display_name(),
				inv.goal_name(str(case["goal"])).to_lower(), InvestigationSystem.aggression_words(int(case["aggression"])),
				inv.progress_words(case), int(case["man_hours"])])
		for entry in case["log"].slice(-3):
			lines.append("   %s. %s" % [session.date_at(int(entry["tick"])).format_long(), entry["text"]])
	if not any:
		lines.append("[i]No cases open.[/i]")
	lines.append("")
	lines.append("[b]PRISONERS[/b]  [i](decide from their personal file)[/i]")
	var held: Array = session.service.captives.filter(func(x: Dictionary) -> bool: return x["status"] == "held")
	for captive: Dictionary in held:
		var c := world.get_character(str(captive["character_id"]))
		var employer := world.get_country(str(captive["employer"]))
		lines.append("[b]%s[/b], %s agent, held since %s%s." % [c.display_name(), employer.adjective if employer != null else "foreign",
				session.date_at(int(captive["since"])).format_long(), " (being questioned)" if captive.get("busy", false) else ""])
	if held.is_empty():
		lines.append("[i]None.[/i]")
	lines.append("")
	lines.append("[b]OURS HELD ABROAD[/b]")
	var ours: Array = session.service.held_abroad.filter(func(x: Dictionary) -> bool: return x["status"] == "held")
	for entry: Dictionary in ours:
		var c := world.get_character(str(entry["character_id"]))
		var where := world.get_country(str(entry["country_id"]))
		lines.append("%s, our %s, held in %s since %s." % [c.display_name() if c != null else "Unknown", "source" if entry["what"] == "source" else "officer",
				where.name if where != null else "?", session.date_at(int(entry["since"])).format_long()])
	if ours.is_empty():
		lines.append("[i]None.[/i]")
	return {
		"classification": "TOP SECRET", "file": "CI", "date": session.date.format_long(),
		"title": "Counter-intelligence", "subject": "Threats at home and the cases against them", "body": "\n".join(lines),
		"signature": "Counter-Intelligence Directorate",
	}


# --- Case files --------------------------------------------------------------

## A case file: its notes so far, and the decision it waits for.
static func case_file(t: Dictionary) -> Dictionary:
	var session: GameSession = GameState.session
	var story: StorySystem = GameState.story
	var lines: Array[String] = []
	lines.append("[b]Opened:[/b] %s" % session.date_at(int(t["opened"])).format_long())
	lines.append("[b]Status:[/b] %s" % ("closed" if t["status"] != "open" else "open"))
	lines.append("")
	lines.append("[b]CASE NOTES[/b]")
	for n in t["notes"]:
		lines.append("[b]%s.[/b] %s" % [session.date_at(int(n["tick"])).format_long(), n["text"]])
	if t["status"] == "open" and int(t["busy_until"]) > 0:
		var c := story.choice_def(t, str(t["choice"]))
		lines.append("")
		lines.append("[b]UNDER WAY[/b]")
		lines.append("%s. Expected by %s." % [c.get("label", ""), session.date_at(int(t["busy_until"])).format_long()])
	elif t["status"] == "open" and str(t["stage"]) != "":
		lines.append("")
		lines.append("[b]DECISION NEEDED BY %s[/b]" % session.date_at(int(t["decide_by"])).format_long().to_upper())
		for c in story.choices(t):
			var days := int(c.get("days", 7))
			lines.append("- %s  [i](%s, %s)[/i]" % [c["label"], ServiceText.cost_line(story.choice_cost(c)), "a day" if days <= 1 else "about %d days" % days])
		var def: Dictionary = story.choice_def(t, str(Data.get_entry("threads", t["type"]).get("stages", {}).get(t["stage"], {}).get("default", "")))
		if not def.is_empty():
			lines.append("If no decision is taken: %s." % str(def["label"]).to_lower())
	if GameState.debug_reveal:
		lines.append("")
		lines.append("[color=%s][b]DEBUG, the hidden truth:[/b] %s[/color]" % [DEBUG_COLOR, JSON.stringify(t["facts"])])
	return {
		"classification": "SECRET",
		"file": "CASE %s" % _pad(int(t["id"])),
		"date": session.date.format_long(),
		"title": str(t["title"]),
		"subject": "Case file",
		"body": "\n".join(lines),
		"signature": "Registry",
		"stamp": "CLOSED" if t["status"] != "open" else "",
	}


# --- Reports and proposals ---------------------------------------------------

static func report(r: Dictionary) -> Dictionary:
	var session: GameSession = GameState.session
	var subject := session.world.get_character(r["character_id"])
	var doc := {
		"classification": "SECRET",
		"file": "IR-%s" % _pad(int(r["id"])),
		"date": session.date_at(r["tick"]).format_long(),
		"title": "Intelligence report",
		"to": "The Director",
		"from": "Operations Directorate",
		"subject": subject.display_name() if subject != null else str(r["title"]),
		"body": str(r["body"]).replace("\n", "\n\n") + ("\n\n[color=#d9573f][b]STRUCK FROM THE FILES.[/b] This report is no longer considered reliable.[/color]" if r.get("discredited", false) else ""),
		"signature": "Duty officer, Operations Directorate",
	}
	match r.get("kind", "intel"):
		"mishap":
			doc["title"] = "Incident report"
			doc["stamp"] = "COMPROMISED"
		"news":
			doc["classification"] = "UNCLASSIFIED"
			doc["title"] = str(r["title"])
			doc["file"] = "PRESS DIGEST"
			doc["from"] = "Press section"
			doc["signature"] = "Press section"
		"order":
			doc["title"] = str(r["title"])
			doc["from"] = "Counter-Intelligence Directorate"
			doc["signature"] = "Head of Counter-Intelligence"
			doc["stamp"] = str(r.get("stamp", ""))
		"briefing":
			doc["title"] = str(r["title"])
			doc["file"] = str(r.get("stamp", "BRIEFING"))
			doc["subject"] = str(r["title"])
			doc["from"] = "The Director's deputy"
			doc["signature"] = "Deputy Director"
			doc["body"] = str(r["body"])
		"review":
			doc["classification"] = "TOP SECRET"
			doc["title"] = "Government review"
			doc["from"] = _government_office()
			doc["subject"] = "The work of the intelligence service"
			doc["signature"] = _government_office()
			doc["stamp"] = "REVIEWED"
		_:
			if r.get("confirmed", false):
				doc["stamp"] = "CONFIRMED"
	if GameState.debug_reveal and r.get("planted", false):
		doc["body"] += "\n\n[color=%s][b]DEBUG:[/b] this report was planted. It is disinformation.[/color]" % DEBUG_COLOR
	return doc


static func opportunity(o: Dictionary) -> Dictionary:
	var session: GameSession = GameState.session
	if o.is_empty():
		return {"classification": "SECRET", "title": "Withdrawn", "body": "[i]This proposal is no longer available.[/i]"}
	var template := Data.get_entry("opportunities", o["template"])
	var target := session.world.get_character(o["target_id"])
	var lines: Array[String] = [str(o["text"]), ""]
	var sign: String = GameState.opportunities._sign_kind(template)
	var assessment := "Risk: %s." % GameState.opportunities.risk_words(o)
	if sign != "":
		assessment = "This may be a sign of someone %s. %s" % [str(Data.get_entry("suspicions", sign).get("name", sign)).to_lower(), assessment]
	lines.append("[b]Assessment:[/b] %s" % assessment)
	lines.append("[b]Requirements:[/b] %s." % ServiceText.cost_line(o.get("cost", {})).trim_prefix("Costs "))
	var stamp := "AWAITING DECISION"
	if o["status"] == OpportunityBoard.OPEN:
		lines.append("[b]Duration:[/b] %d days." % int(template.get("duration_days", 0)))
		lines.append("[b]Decision needed by:[/b] %s." % session.date_at(int(o["expires"])).format_long())
		var missing: String = GameState.opportunities.shortfall(o)
		if missing != "":
			lines.append("")
			lines.append("[color=#d9573f]%s[/color]" % missing)
	else:
		lines.append("[b]Under way.[/b] Report expected %s." % session.date_at(int(o["completes"])).format_long())
		stamp = "IN HAND"
	if GameState.debug_reveal and o.get("planted", false):
		lines.append("")
		lines.append("[color=%s][b]DEBUG:[/b] planted by %s.[/color]" % [DEBUG_COLOR, session.world.get_country(o["planted_by"]).name])
	return {
		"classification": "SECRET",
		"file": "PROPOSAL No. %s" % _pad(int(o["id"])),
		"date": session.date_at(int(o["created"])).format_long(),
		"title": "Proposal for action",
		"to": "The Director",
		"from": "Operations Directorate",
		"subject": "%s: %s" % [template.get("name", ""), target.display_name() if target != null else ""],
		"body": "\n".join(lines),
		"signature": "Head of Operations",
		"stamp": stamp,
	}


static func order(o: Dictionary) -> Dictionary:
	var session: GameSession = GameState.session
	var action := Data.get_entry("actions", o["action"])
	var subject := ""
	if str(o["target_id"]).begins_with("report_"):
		subject = "Report IR-%s" % _pad(int(str(o["target_id"]).trim_prefix("report_")))
	else:
		var c := session.world.get_character(o["target_id"])
		subject = c.display_name() if c != null else ""
	var lines: Array[String] = [
		str(action.get("description", "")),
		"",
		"[b]Resources committed:[/b] %s." % ServiceText.cost_line(o.get("cost", {})).trim_prefix("Costs "),
		"[b]Expected outcome by:[/b] %s." % session.date_at(int(o["completes"])).format_long(),
	]
	return {
		"classification": "TOP SECRET",
		"file": "ORDER No. %s" % _pad(int(o["id"])),
		"date": session.date_at(int(o["started"])).format_long(),
		"title": "Order: %s" % action.get("name", o["action"]),
		"to": "Counter-Intelligence Directorate",
		"from": "The Director",
		"subject": subject,
		"body": "\n".join(lines),
		"signature": "The Director",
		"stamp": "IN HAND",
	}


# --- The government's directive ----------------------------------------------

static func agenda() -> Dictionary:
	var session: GameSession = GameState.session
	if session.service.end_reason != "":
		return {
			"classification": "TOP SECRET", "title": "Notice of dismissal", "to": "The Director",
			"from": _government_office(), "date": session.date.format_long(),
			"body": session.service.end_reason, "signature": _government_office(), "stamp": "DISMISSED",
		}
	var a := session.service.agenda
	var lines: Array[String] = [
		"The government requires the intelligence service to give priority to the following until the next review.",
	]
	for priority_id in a.get("priorities", []):
		var priority := Data.get_entry("agenda_priorities", priority_id)
		lines.append("")
		lines.append("[b]%s[/b]" % str(priority.get("name", priority_id)).to_upper())
		lines.append("[i]%s[/i]" % priority.get("description", ""))
		for o in a["objectives"]:
			if o["priority"] != priority_id:
				continue
			var p: Array[int] = GameState.agenda.progress(o)
			var mark := "[x]" if p[0] >= p[1] else "[ ]"
			lines.append("%s %s  (%d of %d)" % [mark, o["text"], p[0], p[1]])
	lines.append("")
	lines.append("The government's confidence in the service is %s (%d/100)." % [ServiceText.trust_words(session.service.trust), session.service.trust])
	return {
		"classification": "TOP SECRET",
		"file": "DIRECTIVE",
		"date": session.date_at(int(a.get("started", 0))).format_long(),
		"title": "Directive to the intelligence service",
		"to": "The Director",
		"from": _government_office(),
		"subject": "Priorities until %s" % session.date_at(int(a.get("review", 0))).format_long(),
		"body": "\n".join(lines),
		"signature": _government_office(),
	}


# --- Helpers -----------------------------------------------------------------

static func _government_office() -> String:
	var world: World = GameState.session.world
	var leader := world.get_character(world.home_country().leader_id)
	return "Office of %s" % leader.display_name() if leader != null else "The government"


static func _max_suspicion(c: Character) -> float:
	var best := 0.0
	for kind in Data.get_all("suspicions"):
		best = maxf(best, GameState.session.knowledge.suspicion(c.id, str(kind["id"])))
	return best


static func _pronoun(c: Character) -> String:
	return "She" if c.gender == "female" else "He"


static func _possessive(c: Character) -> String:
	return "her" if c.gender == "female" else "his"


## "a, b and c"
static func _join(items: Array) -> String:
	if items.is_empty():
		return ""
	if items.size() == 1:
		return str(items[0])
	var head: Array[String] = []
	for i in items.size() - 1:
		head.append(str(items[i]))
	return "%s and %s" % [", ".join(head), items[-1]]


static func _number(id: String) -> String:
	return _pad(int(id.get_slice("_", 1)))


static func _pad(n: int) -> String:
	return "%04d" % n
