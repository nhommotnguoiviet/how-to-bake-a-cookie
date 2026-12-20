extends Control
## Level select: one square per level. Beaten levels show a cookie, unbeaten later
## levels are locked until the one before them is done.

const UIStyle := preload("res://src/scripts/ui_style.gd")
const GameState := preload("res://src/scripts/game_state.gd")
const MENU := "res://src/scenes/ui/main_menu.tscn"

var going := false
var level_buttons: Array[Button] = []

@onready var grid: GridContainer = %Grid
@onready var back: Button = %Back
@onready var hint: Label = %Hint
@onready var fade: ColorRect = %Fade


func _ready() -> void:
	Audio.music("menu")
	%Title.add_theme_font_size_override("font_size", 24)
	%Title.add_theme_color_override("font_color", UIStyle.GOLD)
	%Title.add_theme_color_override("font_outline_color", UIStyle.RED)
	%Title.add_theme_constant_override("outline_size", 4)
	hint.add_theme_color_override("font_color", UIStyle.BRICK_LIGHT)
	UIStyle.style_button(back)
	back.alignment = HORIZONTAL_ALIGNMENT_CENTER

	var focus_target: Button = null
	for i in GameState.level_count():
		var b := _make_button(i)
		grid.add_child(b)
		level_buttons.append(b)
		# Start on the furthest level you can play.
		if GameState.is_unlocked(i) and not GameState.is_completed(i) and focus_target == null:
			focus_target = b
	if focus_target == null and not level_buttons.is_empty():
		focus_target = level_buttons[0]  # everything beaten
	if focus_target:
		focus_target.grab_focus()
		_update_hint(level_buttons.find(focus_target))


func _make_button(i: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(48, 48)
	UIStyle.style_button(b, 24)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if GameState.is_unlocked(i):
		b.text = str(i + 1)
		b.pressed.connect(_play.bind(i))
		b.focus_entered.connect(_update_hint.bind(i))
		b.mouse_entered.connect(b.grab_focus)
		if GameState.is_completed(i):
			var star := TextureRect.new()
			star.texture = UIStyle.tile(3, 2)  # cookie badge on beaten levels
			star.mouse_filter = Control.MOUSE_FILTER_IGNORE
			star.position = Vector2(29, 29)
			star.size = Vector2(16, 16)
			b.add_child(star)
	else:
		b.text = "?"
		b.disabled = true
		b.add_theme_color_override("font_disabled_color", UIStyle.BRICK)
		b.add_theme_stylebox_override("disabled", UIStyle.box(UIStyle.INK, Color("1a2236"), 2))
	return b


func _update_hint(i: int) -> void:
	hint.text = "Level %d%s" % [i + 1, "  -  done!" if GameState.is_completed(i) else ""]


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.is_action_pressed("pause"):
		_on_back_pressed()
		return
	# WASD also moves the selection (arrow keys already do through the UI actions).
	var focus := get_viewport().gui_get_focus_owner()
	if focus == null:
		return
	var side := -1
	match key.physical_keycode:
		KEY_W: side = SIDE_TOP
		KEY_S: side = SIDE_BOTTOM
		KEY_A: side = SIDE_LEFT
		KEY_D: side = SIDE_RIGHT
	if side != -1:
		var n := focus.find_valid_focus_neighbor(side as Side)
		if n:
			n.grab_focus()


func _play(i: int) -> void:
	if going:
		return
	going = true
	GameState.start_level = i
	_go(GameState.MAIN_SCENE)


func _on_back_pressed() -> void:
	if going:
		return
	going = true
	_go(MENU)


func _go(path: String) -> void:
	var tw := create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.35)
	tw.tween_callback(func() -> void: get_tree().change_scene_to_file(path))


func _draw() -> void:
	UIStyle.draw_backdrop(self, size)
