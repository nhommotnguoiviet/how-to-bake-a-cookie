extends Control
## Boot screen: the player feeds the blender four ingredients, the dough goes into the
## fire and a cookie pops out. Meanwhile the main menu loads in the background.
## Press any key to skip once the menu is ready.

const UIStyle := preload("res://src/scripts/ui_style.gd")
const MENU := "res://src/scenes/ui/main_menu.tscn"
const SCALE := Vector2(3, 3)
const Y := 150.0
const PLAYER_X := 40.0
const START_X := 100.0
const BLENDER_X := 176.0
const FIRE_X := 280.0
const FLOOR_Y := 174
const INGREDIENTS: Array[Vector2i] = [Vector2i(3, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]

var t := 0.0
var done := false
var player: Sprite2D
var blender: Sprite2D
var fire: Sprite2D
var slots: Array[Sprite2D] = []

@onready var title: Label = %Title
@onready var fade: ColorRect = %Fade


func _ready() -> void:
	ResourceLoader.load_threaded_request(MENU)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UIStyle.GOLD)
	title.add_theme_color_override("font_outline_color", UIStyle.RED)
	title.add_theme_constant_override("outline_size", 4)

	player = _sprite(Vector2i(2, 0), Vector2(PLAYER_X, Y))
	blender = _sprite(Vector2i(0, 2), Vector2(BLENDER_X, Y))
	fire = _sprite(Vector2i(3, 1), Vector2(FIRE_X, Y))

	# Progress slots: four ingredients and the cookie, dim until they're "done".
	var icons: Array[Vector2i] = INGREDIENTS.duplicate()
	icons.append(Vector2i(3, 2))
	for i in icons.size():
		var s := _sprite(icons[i], Vector2(80 + i * 40, 236), Vector2(1.5, 1.5))
		s.modulate = Color(1, 1, 1, 0.18)
		slots.append(s)

	_run()


func _sprite(tile: Vector2i, pos: Vector2, scl := SCALE) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = UIStyle.tile(tile.x, tile.y)
	s.position = pos
	s.scale = scl
	add_child(s)
	return s


func _draw() -> void:
	UIStyle.draw_backdrop(self, size)
	for x in range(16, int(size.x) - 16, 16):
		draw_texture_rect_region(UIStyle.TEX, Rect2(x, FLOOR_Y, 16, 16), Rect2(0, 0, 16, 16))
	for i in 5:  # slot frames
		draw_rect(Rect2(68 + i * 40, 224, 24, 24), UIStyle.BRICK, false, 2.0)


func _process(delta: float) -> void:
	t += delta
	player.position.y = Y + roundf(sin(t * 6.0) * 2.0)
	fire.scale = SCALE * (1.0 + 0.08 * sin(t * 14.0))
	title.text = "Preheating the oven" + ".".repeat(int(t * 3.0) % 4)


func _input(event: InputEvent) -> void:
	if not done and (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		_finish()


func _fill_slot(i: int) -> void:
	slots[i].modulate = Color.WHITE
	var tw := create_tween()
	tw.tween_property(slots[i], "scale", Vector2(2.1, 2.1), 0.08)
	tw.tween_property(slots[i], "scale", Vector2(1.5, 1.5), 0.1)


func _run() -> void:
	await get_tree().create_timer(0.4).timeout
	# Ingredients: pushed from the player into the blender, one by one.
	for i in INGREDIENTS.size():
		if done:
			return
		var ing := _sprite(INGREDIENTS[i], Vector2(START_X, Y))
		var tw := create_tween()
		tw.tween_property(ing, "position:x", BLENDER_X, 0.4).set_ease(Tween.EASE_IN)
		await tw.finished
		ing.queue_free()
		_fill_slot(i)
		var shake := create_tween()
		shake.tween_property(blender, "rotation", 0.12, 0.05)
		shake.tween_property(blender, "rotation", -0.12, 0.08)
		shake.tween_property(blender, "rotation", 0.0, 0.05)
		await get_tree().create_timer(0.12).timeout
	# Dough slides into the fire...
	var dough := _sprite(Vector2i(2, 2), Vector2(BLENDER_X + 8, Y))
	var slide := create_tween()
	slide.tween_property(dough, "position:x", FIRE_X, 0.5)
	await slide.finished
	dough.queue_free()
	# ...and a cookie pops out.
	var cookie := _sprite(Vector2i(3, 2), Vector2(FIRE_X, Y - 12))
	var pop := create_tween()
	pop.tween_property(cookie, "position:y", Y - 54, 0.25).set_ease(Tween.EASE_OUT)
	pop.tween_property(cookie, "position:y", Y - 44, 0.2).set_ease(Tween.EASE_IN)
	await pop.finished
	_fill_slot(4)
	title.text = "Ready!"
	set_process(false)
	await get_tree().create_timer(0.7).timeout
	_finish()


func _finish() -> void:
	if done:
		return
	done = true
	while ResourceLoader.load_threaded_get_status(MENU) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var tw := create_tween()
	tw.tween_property(fade, "modulate:a", 1.0, 0.35)
	await tw.finished
	get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(MENU))
