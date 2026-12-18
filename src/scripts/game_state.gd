extends RefCounted
## Progress that survives between scenes and sessions: which levels are beaten and
## which one Main should start on. Use via: const GameState := preload("res://src/scripts/game_state.gd")

const MAIN_SCENE := "res://src/scenes/game/main.tscn"
const LEVEL_SELECT := "res://src/scenes/ui/level_select.tscn"
const SAVE_PATH := "user://progress.cfg"

static var start_level := 0
static var completed: Array = []
static var _loaded := false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		completed = cfg.get_value("progress", "completed", [])


static func is_completed(i: int) -> bool:
	_ensure_loaded()
	return completed.has(i)


## A level is open if it's the first or the one before it has been beaten.
static func is_unlocked(i: int) -> bool:
	_ensure_loaded()
	return i == 0 or completed.has(i - 1)


static func mark_completed(i: int) -> void:
	_ensure_loaded()
	if completed.has(i):
		return
	completed.append(i)
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "completed", completed)
	cfg.save(SAVE_PATH)


## Reads the `levels` list straight from main.tscn so there is one source of truth.
static func level_count() -> int:
	var state := (load(MAIN_SCENE) as PackedScene).get_state()
	for i in state.get_node_property_count(0):
		if state.get_node_property_name(0, i) == "levels":
			return state.get_node_property_value(0, i).size()
	return 0
