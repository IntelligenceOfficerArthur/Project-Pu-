extends Node
## Moves the game between phases and swaps the matching scenes.

const MAIN_MENU_SCENE := "res://scenes/main_menu.tscn"
## Until each phase has its own scene, all of them use the placeholder.
const PLACEHOLDER_SCENE := "res://scenes/phase_placeholder.tscn"
const PHASE_SCENES := {}


func scene_for(phase: int) -> String:
	return PHASE_SCENES.get(phase, PLACEHOLDER_SCENE)


func start_new_game(seed_value: int = -1) -> void:
	GameState.new_game(seed_value)
	enter_phase(GamePhase.Id.PREPARATION)


func continue_game() -> Error:
	var err: Error = GameState.load_game()
	if err == OK:
		get_tree().change_scene_to_file(scene_for(GameState.session.phase))
	return err


func enter_phase(new_phase: int) -> void:
	var old_phase: int = GameState.session.phase
	GameState.session.phase = new_phase
	EventBus.phase_changed.emit(old_phase, new_phase)
	get_tree().change_scene_to_file(scene_for(new_phase))


func return_to_main_menu() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
