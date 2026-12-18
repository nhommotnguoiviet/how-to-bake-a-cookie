extends Control
## Pause overlay in the game's own look: tileset colours, brick-blue frame,
## the player and a cookie on the title, and a flickering flame as the cursor.
## Toggled with the `pause` action (Esc / P); freezes the game tree.

signal restart_pressed
signal levels_pressed
signal menu_pressed

const UIStyle := preload("res://src/scripts/ui_style.gd")
const TEX := preload("res://assets/sprites/tileset.png")
# Palette sampled from tileset.png
const INK := Color("090a14")
const BRICK := Color("3c5e8b")
const BRICK_LIGHT := Color("73bed3")
const CREAM := Color("ebede9")
const GOLD := Color("e8c170")
const EMBER := Color("de9e41")
const RED := Color("a53030")

@onready var frame: PanelContainer = %Frame
@onready var cursor: TextureRect = %Cursor
@onready var buttons: Array[Button] = [%Resume, %Restart, %Levels, %Menu]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	%IconL.texture = _tile(2, 0)   # the player
	%IconR.texture = _tile(3, 2)   # a finished cookie
	cursor.texture = _tile(3, 1)   # flame
	cursor.size = Vector2(16, 16)
	cursor.pivot_offset = Vector2(8, 14)
	_style()
	for b in buttons:
		b.focus_entered.connect(_place_cursor.bind(b))
		b.mouse_entered.connect(b.grab_focus)
	# Flame flicker
	var flicker := create_tween().set_loops()
	flicker.tween_property(cursor, "scale", Vector2(0.9, 1.15), 0.18)
	flicker.tween_property(cursor, "scale", Vector2(1.05, 0.95), 0.14)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()


func set_paused(value: bool) -> void:
	get_tree().paused = value
	visible = value
	if not value:
		return
	buttons[0].grab_focus()
	cursor.visible = false
	await get_tree().process_frame   # let the containers lay out
	if not visible:
		return
	frame.pivot_offset = frame.size / 2.0
	frame.scale = Vector2(0.85, 0.85)
	var pop := create_tween()
	pop.tween_property(frame, "scale", Vector2.ONE, 0.14) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await pop.finished   # the frame is scaled during the pop, so place the cursor after it
	_place_cursor(get_viewport().gui_get_focus_owner() as Button)


func _place_cursor(b: Button) -> void:
	if b == null or not visible:
		return
	cursor.visible = true
	cursor.global_position = b.global_position + Vector2(-20, (b.size.y - 16.0) / 2.0)


func _tile(x: int, y: int) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = TEX
	t.region = Rect2(x * 16, y * 16, 16, 16)
	return t


func _box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(0)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	return s


func _style() -> void:
	# Brick-blue frame with a light inner edge, like the walls.
	var outer := _box(INK, BRICK, 4)
	outer.border_color = BRICK
	outer.set_expand_margin_all(0)
	frame.add_theme_stylebox_override("panel", outer)

	%Title.add_theme_font_size_override("font_size", 24)
	%Title.add_theme_color_override("font_color", GOLD)
	%Title.add_theme_color_override("font_outline_color", RED)
	%Title.add_theme_constant_override("outline_size", 3)
	%Subtitle.add_theme_font_size_override("font_size", 16)
	%Subtitle.add_theme_color_override("font_color", BRICK_LIGHT)

	for b in buttons:
		UIStyle.style_button(b)


func _on_resume_pressed() -> void:
	set_paused(false)


func _on_restart_pressed() -> void:
	set_paused(false)
	restart_pressed.emit()


func _on_levels_pressed() -> void:
	set_paused(false)
	levels_pressed.emit()


func _on_menu_pressed() -> void:
	set_paused(false)
	menu_pressed.emit()
