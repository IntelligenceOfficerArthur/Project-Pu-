class_name Attention
extends RefCounted
## THE DIRECTOR'S ATTENTION (GDD section 22): the one resource money cannot buy.
##
## Every matter the Director follows personally takes some of it: an order
## under way, a counter-intelligence case, a source being run, a personal
## contact being cultivated, a section in the field, a case file waiting for a
## decision. Leads and stations run on their own and cost none.
##
## Attention is not a hard limit. Past the Director's capacity everything is
## done with less care: cases advance more slowly, sources are handled more
## carelessly (more exposure, slower development). Doing everything at once is
## therefore never the best play; choosing is.

const BASE_CAPACITY := 6.0
const WEIGHTS := {"order": 1.0, "case": 1.0, "source": 0.5, "contact": 1.0, "section": 0.5, "thread": 1.0}


static func capacity(session: GameSession) -> float:
	var director := session.world.player_character()
	var management := 50.0
	if director != null and director.has_attribute("management"):
		management = director.get_attribute("management")
	return BASE_CAPACITY + (management - 50.0) / 12.5 + session.mod("attention", 0.0)


static func used(session: GameSession) -> float:
	var service := session.service
	var total := float(service.orders.size() + service.active_operations().size()) * float(WEIGHTS["order"])
	for c in service.open_cases():
		total += float(WEIGHTS["case"]) * (0.5 if InvestigationSystem.is_holder(c) else 1.0)
	total += float(service.active_sources().size()) * float(WEIGHTS["source"])
	if not service.personal_contact.is_empty() and not service.personal_contact.get("established", false):
		total += float(WEIGHTS["contact"])
	total += float(session.sections.get("sections", {}).size()) * float(WEIGHTS["section"])
	if session.story != null:
		for t in session.story.open_threads():
			if str(t.get("stage", "")) != "":
				total += float(WEIGHTS["thread"])
	return total


## 1.0 within capacity; below it the more the Director is stretched (never under 0.4).
static func factor(session: GameSession) -> float:
	var u := used(session)
	var cap := maxf(capacity(session), 1.0)
	if u <= cap:
		return 1.0
	return clampf(cap / u, 0.4, 1.0)


static func words(session: GameSession) -> String:
	var u := used(session)
	var cap := capacity(session)
	if u <= cap * 0.6:
		return "has time to spare"
	if u <= cap:
		return "is fully occupied"
	if u <= cap * 1.4:
		return "is stretched thin"
	return "is overwhelmed: things are slipping"
