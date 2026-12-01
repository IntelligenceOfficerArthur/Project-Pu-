class_name GamePhase
extends RefCounted
## The game modes (see docs/game-design-document.md, sections 2 and 15).

enum Id {
	NONE,
	CAMPAIGN,    ## the weekly turn-based game
	CRISIS,      ## a real-time crisis (with pause) interrupts the campaign
	GAME_OVER,   ## end date reached, or the chief was dismissed, arrested or killed
}

const DISPLAY_NAMES := {
	Id.NONE: "None",
	Id.CAMPAIGN: "Campaign",
	Id.CRISIS: "Crisis",
	Id.GAME_OVER: "Game Over",
}


static func display_name(id: int) -> String:
	return DISPLAY_NAMES.get(id, "Unknown")


## Stable string key used in save files (survives reordering of the enum).
static func to_key(id: int) -> String:
	return Id.find_key(id) if Id.values().has(id) else "NONE"


static func from_key(key: String) -> int:
	return Id.get(key, Id.NONE)
