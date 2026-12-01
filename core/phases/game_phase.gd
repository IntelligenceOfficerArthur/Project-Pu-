class_name GamePhase
extends RefCounted
## The phases of the game loop (see docs/game-design-document.md, section 2).

enum Id {
	NONE,
	PREPARATION,   ## turn-based: building the conspiracy
	COUP_NIGHT,    ## real-time with pause
	RULE,          ## turn-based: the group holds power
	STANDOFF,      ## turn-based: contested outcome
	CIVIL_WAR,     ## post-MVP
	AFTERMATH,     ## turn-based: after a failed coup
}

const DISPLAY_NAMES := {
	Id.NONE: "None",
	Id.PREPARATION: "Preparation",
	Id.COUP_NIGHT: "Coup Night",
	Id.RULE: "Rule",
	Id.STANDOFF: "Standoff",
	Id.CIVIL_WAR: "Civil War",
	Id.AFTERMATH: "Aftermath",
}


static func display_name(id: int) -> String:
	return DISPLAY_NAMES.get(id, "Unknown")


## Stable string key used in save files (survives reordering of the enum).
static func to_key(id: int) -> String:
	return Id.find_key(id) if Id.values().has(id) else "NONE"


static func from_key(key: String) -> int:
	return Id.get(key, Id.NONE)
