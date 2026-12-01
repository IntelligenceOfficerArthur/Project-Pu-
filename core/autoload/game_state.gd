extends Node
## Holds the current GameSession and handles saving/loading it.

const DEFAULT_SAVE_PATH := "user://savegame.json"

var session: GameSession = null


func has_session() -> bool:
	return session != null


## Starts a new run. A negative seed picks a random one.
func new_game(seed_value: int = -1) -> void:
	if seed_value < 0:
		seed_value = randi()  # the only use of the global RNG: choosing a seed
	session = GameSession.new(seed_value)
	EventBus.game_started.emit(seed_value)


func advance_turn() -> void:
	session.advance_turn()
	EventBus.turn_advanced.emit(session.turn, session.date)


func has_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


func save_game(path: String = DEFAULT_SAVE_PATH) -> Error:
	if session == null:
		return ERR_UNCONFIGURED
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(session.to_dict(), "\t"))
	return OK


func load_game(path: String = DEFAULT_SAVE_PATH) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		return ERR_PARSE_ERROR
	var loaded := GameSession.from_dict(data)
	if loaded == null:
		return ERR_FILE_UNRECOGNIZED
	session = loaded
	EventBus.game_loaded.emit()
	return OK
