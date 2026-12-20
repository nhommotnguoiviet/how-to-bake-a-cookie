extends Control
## Title screen: a little "recipe line" of the game's own sprites bobbing under the logo.

const UIStyle := preload("res://src/scripts/ui_style.gd")
const GAME_SCENE := "res://src/scenes/ui/level_select.tscn"

## Left to right: player, butter, sugar, egg, flour, blender, fire, cookie, customer.
const STRIP: Array[Vector2i] = [
	Vector2i(2, 0), Vector2i(3, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1),
	Vector2i(0, 2), Vector2i(3, 1), Vector2i(3, 2), Vector2i(1, 2),
]
const STRIP_Y := 130.0
const FLOOR_Y := 146

var t := 0.0
var starting := false
var strip: Array[Sprite2D] = []

@onready var buttons: Array[Button] = [%Start, %Quit]
@onready var cursor: TextureRect = %Cursor
@onready var fade: ColorRect = %Fade


func _ready() -> void:
	Audio.music("menu")
	# Title
	%Top.add_theme_font_size_override("font_size", 24)
	%Top.add_theme_color_override("font_color", UIStyle.GOLD)
	%Top.add_theme_color_override("font_outline_color", UIStyle.RED)
	%Top.add_theme_constant_override("outline_size", 4)
	%Bottom.add_theme_font_size_override("font_size", 40)
	%Bottom.add_theme_color_override("font_color", UIStyle.CREAM)
	%Bottom.add_theme_color_override("font_outline_color", UIStyle.RED)
	%Bottom.add_theme_constant_override("outline_size", 6)

	# Recipe line
	for i in STRIP.size():
		var s := Sprite2D.new()
		s.texture = UIStyle.tile(STRIP[i].x, STRIP[i].y)
		s.scale = Vector2(2, 2)
		s.position = Vector2(32 + i * 32, STRIP_Y)
		add_child(s)
		strip.append(s)

	# Buttons + flame cursor
	cursor.texture = UIStyle.tile(3, 1)
	cursor.size = Vector2(16, 16)
	cursor.pivot_offset = Vector2(8, 14)
	cursor.visible = false
	for b in buttons:
		UIStyle.style_button(b)
		b.focus_entered.connect(_place_cursor.bind(b))
		b.mouse_entered.connect(b.grab_focus)
	buttons[0].grab_focus()
	var flicker := create_tween().set_loops()
	flicker.tween_property(cursor, "scale", Vector2(0.9, 1.15), 0.18)
	flicker.tween_property(cursor, "scale", Vector2(1.05, 0.95), 0.14)
	await get_tree().process_frame
	_place_cursor(buttons[0])


func _draw() -> void:
	UIStyle.draw_backdrop(self, size)
	for x in range(16, int(size.x) - 16, 16):  # floor under the recipe line
		draw_texture_rect_region(UIStyle.TEX, Rect2(x, FLOOR_Y, 16, 16), Rect2(0, 0, 16, 16))


func _process(delta: float) -> void:
	t += delta
	for i in strip.size():
		strip[i].position.y = STRIP_Y + roundf(sin(t * 3.0 + i * 0.7) * 3.0)
	strip[5].rotation = sin(t * 9.0) * 0.05                      # blender rattles
	strip[6].scale = Vector2(2, 2) * (1.0 + 0.08 * sin(t * 14.0))  # fire flickers


func _unhandled_key_input(event: InputEvent) -> void:
	# W/S also move between buttons (arrows already do via the UI actions).
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var i := buttons.find(get_viewport().gui_get_focus_owner())
	if key.physical_keycode == KEY_W:
		buttons[posmod(i - 1, buttons.size())].grab_focus()
	elif key.physical_keycode == KEY_S:
		buttons[posmod(i + 1, buttons.size())].grab_focus()


func _place_cursor(b: Button) -> void:
	cursor.visible = true
	cursor.global_position = b.global_position + Vector2(-20, (b.size.y - 16.0) / 2.0)


func _on_start_pressed() -> void:
	if starting:
		return
	starting = true
	var tw := create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.4)
	tw.tween_callback(func() -> void: get_tree().change_scene_to_file(GAME_SCENE))


func _on_quit_pressed() -> void:
	get_tree().quit()
