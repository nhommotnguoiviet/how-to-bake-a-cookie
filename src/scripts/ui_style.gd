extends RefCounted
## Shared look for menus: tileset palette, tile helpers, button styling, brick backdrop.
## Use via: const UIStyle := preload("res://src/scripts/ui_style.gd")

const TEX := preload("res://assets/sprites/tileset.png")
const INK := Color("090a14")
const BRICK := Color("3c5e8b")
const BRICK_LIGHT := Color("73bed3")
const CREAM := Color("ebede9")
const GOLD := Color("e8c170")
const EMBER := Color("de9e41")
const RED := Color("a53030")


static func tile(x: int, y: int) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = TEX
	t.region = Rect2(x * 16, y * 16, 16, 16)
	return t


static func box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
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


static func style_button(b: Button, font_size := 16) -> void:
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", CREAM)
	b.add_theme_color_override("font_focus_color", GOLD)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_pressed_color", EMBER)
	b.add_theme_stylebox_override("normal", box(INK, BRICK, 2))
	b.add_theme_stylebox_override("hover", box(Color("141a2e"), BRICK_LIGHT, 2))
	b.add_theme_stylebox_override("focus", box(Color("141a2e"), GOLD, 2))
	b.add_theme_stylebox_override("pressed", box(RED, EMBER, 2))


## Call from a CanvasItem's _draw(): dark fill with a brick wall border.
static func draw_backdrop(c: CanvasItem, size: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, size), INK)
	var src := Rect2(0, 0, 16, 16)
	for x in range(0, int(size.x), 16):
		c.draw_texture_rect_region(TEX, Rect2(x, 0, 16, 16), src)
		c.draw_texture_rect_region(TEX, Rect2(x, size.y - 16, 16, 16), src)
	for y in range(16, int(size.y) - 16, 16):
		c.draw_texture_rect_region(TEX, Rect2(0, y, 16, 16), src)
		c.draw_texture_rect_region(TEX, Rect2(size.x - 16, y, 16, 16), src)
