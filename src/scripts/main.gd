extends Node2D

const GameState := preload("res://src/scripts/game_state.gd")

@export var levels: Array[PackedScene] = []

var index := 0
var level: Node
var level_done := false
var iris_busy := false
var iris_rect: ColorRect

const IRIS_SHADER := """
shader_type canvas_item;
uniform float radius = 1.5;
uniform vec2 center = vec2(0.5);
void fragment() {
	float d = length(UV - center);
	COLOR = vec4(0.0, 0.0, 0.0, smoothstep(radius, radius + 0.004, d));
}
"""

@onready var holder: Node2D = $LevelHolder

func _ready() -> void:
	_build_iris()
	Audio.music("game")
	var pause_menu: Control = preload("res://src/scenes/ui/pause_menu.tscn").instantiate()
	$UI.add_child(pause_menu)
	pause_menu.restart_pressed.connect(func() -> void:
		if not iris_busy:
			load_level(index))
	pause_menu.levels_pressed.connect(func() -> void: get_tree().change_scene_to_file(GameState.LEVEL_SELECT))
	pause_menu.menu_pressed.connect(func() -> void: get_tree().change_scene_to_file("res://src/scenes/ui/main_menu.tscn"))
	load_level(clampi(GameState.start_level, 0, levels.size() - 1))

func load_level(i: int) -> void:
	if level:
		holder.remove_child(level)
		level.queue_free()
	index = i
	level_done = false
	level = levels[i].instantiate()
	level.completed.connect(_on_level_completed)
	level.restart_requested.connect(func() -> void:
		if not iris_busy:
			load_level(index))
	level.failed.connect(_on_level_failed)
	holder.add_child(level)

func _on_level_completed() -> void:
	level_done = true
	GameState.mark_completed(index)
	_advance(1.3)


## Win: let the celebration play, close the iris on the player, then open the next
## level (or go back to level select after the last one).
func _advance(delay: float) -> void:
	if iris_busy:
		return
	iris_busy = true
	_aim_iris()
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_method(_set_radius, 1.5, 0.0, 0.8)
	if index + 1 >= levels.size():
		tw.tween_callback(func() -> void: get_tree().change_scene_to_file(GameState.LEVEL_SELECT))
		return
	tw.tween_callback(func() -> void:
		load_level(index + 1)
		_aim_iris())
	tw.tween_method(_set_radius, 0.0, 1.5, 0.8)
	tw.tween_callback(func() -> void: iris_busy = false)


func _build_iris() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	iris_rect = ColorRect.new()
	iris_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	iris_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = IRIS_SHADER
	iris_rect.material = ShaderMaterial.new()
	iris_rect.material.shader = shader
	layer.add_child(iris_rect)


func _set_radius(r: float) -> void:
	iris_rect.material.set_shader_parameter("radius", r)


func _aim_iris() -> void:
	# The camera sits at the origin, so the player's screen spot is its position + half the view.
	var p: Vector2 = level.player.global_position + Vector2(8, 8) + Vector2(160, 160)
	iris_rect.material.set_shader_parameter("center", p / 320.0)


## Fail: freeze (the level ignores input), iris closes on the player, restart, iris opens.
func _on_level_failed() -> void:
	Audio.sfx("fail")
	iris_busy = true
	_aim_iris()
	var tw := create_tween()
	tw.tween_interval(0.4)
	tw.tween_method(_set_radius, 1.5, 0.0, 1.2)
	tw.tween_interval(1.0)
	tw.tween_callback(func() -> void:
		load_level(index)
		_aim_iris())
	tw.tween_method(_set_radius, 0.0, 1.5, 1.2)
	tw.tween_callback(func() -> void: iris_busy = false)
