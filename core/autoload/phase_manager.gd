extends Node
## Moves the game between phases and swaps the matching scenes.

const MAIN_MENU_SCENE := "res://scenes/main_menu.tscn"
const DESK_SCENE := "res://scenes/debug_desk.tscn"
const MAP_SCENE := "res://scenes/world_map.tscn"
const COUNTRY_CHOICE_SCENE := "res://scenes/country_choice.tscn"
const AGENCY_SCENE := "res://scenes/agency_setup.tscn"
## "found" (a new agency) or "succession" (a new chief after a dismissal).
var agency_mode: String = "found"
## Why a new chief is needed (succession).
var succession_reason: String = ""
## What the desk should open when it next appears ({"kind", "id"}), e.g. after
## clicking a marker or a person on the map.
var desk_focus: Dictionary = {}


func open_desk(focus: Dictionary) -> void:
	desk_focus = focus
	get_tree().change_scene_to_file(DESK_SCENE)
## Seed for the country choice screen (-1 = random).
var pending_seed: int = -1
## Modes without their own screen use the debug desk.
const PLACEHOLDER_SCENE := DESK_SCENE
const PHASE_SCENES := {GamePhase.Id.CAMPAIGN: MAP_SCENE}


func scene_for(phase: int) -> String:
	return PHASE_SCENES.get(phase, PLACEHOLDER_SCENE)


func start_new_game(seed_value: int = -1) -> void:
	GameState.new_game(seed_value)
	enter_phase(GamePhase.Id.CAMPAIGN)


## Shows the countries the player may serve; the choice screen then calls
## start_with_country.
func choose_country(seed_value: int = -1) -> void:
	pending_seed = seed_value
	get_tree().change_scene_to_file(COUNTRY_CHOICE_SCENE)


func _ready() -> void:
	EventBus.chief_needed.connect(func(reason: String) -> void:
		succession_reason = reason
		agency_mode = "succession"
		get_tree().change_scene_to_file(AGENCY_SCENE))


## The player chose a country: next, the agency.
func start_with_country(home_history_id: String) -> void:
	GameState.choose_country(home_history_id)
	agency_mode = "found"
	get_tree().change_scene_to_file(AGENCY_SCENE)


func found_agency(agency_name: String, points: Dictionary, chief_id: String) -> void:
	GameState.found_agency(agency_name, points, chief_id)
	enter_phase(GamePhase.Id.CAMPAIGN)


func appoint_chief(chief_id: String) -> void:
	if GameState.appoint_chief(chief_id):
		get_tree().change_scene_to_file(MAP_SCENE)


func continue_game() -> Error:
	var err: Error = GameState.load_game()
	if err == OK:
		if GameState.agency.needs_chief():
			agency_mode = "succession"
			succession_reason = "The post of Director is vacant."
			get_tree().change_scene_to_file(AGENCY_SCENE)
		else:
			get_tree().change_scene_to_file(scene_for(GameState.session.phase))
	return err


func enter_phase(new_phase: int) -> void:
	var old_phase: int = GameState.session.phase
	GameState.session.phase = new_phase
	EventBus.phase_changed.emit(old_phase, new_phase)
	get_tree().change_scene_to_file(scene_for(new_phase))


func return_to_main_menu() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
