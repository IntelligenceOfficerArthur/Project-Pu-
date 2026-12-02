class_name OnboardingSystem
extends RefCounted
## PACING AS ONBOARDING (GDD section 22): the deputy's memos introduce the
## service's tools one at a time over the first months (data/memos.json), while
## the world itself starts quiet (StorySystem.pacing). Saved: ServiceState.memos_sent.

signal report_received(report: Dictionary)

var sim: Simulation
var data: DataRegistry


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data


func on_day(_sim: Simulation) -> void:
	var day := sim.session.tick / GameSession.HOURS_PER_DAY
	var service := sim.session.service
	for memo in data.get_all("memos"):
		var id := str(memo["id"])
		if int(memo["day"]) <= day and not service.memos_sent.has(id):
			service.memos_sent.append(id)
			var report := sim.session.knowledge.add_report(sim.session.tick, "", str(memo["name"]), str(memo["text"]),
					{"kind": "order", "stamp": "MEMO"})
			report_received.emit(report)
