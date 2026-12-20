extends Node2D
## Grid-based Baba-style cooking puzzle. Reads the tiles painted on the child
## "Tiles" TileMapLayer (see cookie_tileset.tres) and turns them into game objects.
## Emits `completed` when the cookie is served; Main decides what comes next.
## Recipe: push butter, sugar, egg and flour into the blender -> dough pops out.
## Push dough into the fire -> cookie pops out. Push the cookie into the customer.

const TILE := 16
const TEX := preload("res://assets/sprites/tileset.png")

enum Kind { WALL, PLAYER, BUTTER, SUGAR, EGG, FLOUR, FIRE, BLENDER, CUSTOMER, DOUGH, COOKIE, BELT_RIGHT, BELT_LEFT }

const ATLAS := {
	Kind.WALL: Vector2i(0, 0),
	Kind.PLAYER: Vector2i(2, 0),
	Kind.BUTTER: Vector2i(3, 0),
	Kind.SUGAR: Vector2i(0, 1),
	Kind.EGG: Vector2i(1, 1),
	Kind.FLOUR: Vector2i(2, 1),
	Kind.FIRE: Vector2i(3, 1),
	Kind.BLENDER: Vector2i(0, 2),
	Kind.CUSTOMER: Vector2i(1, 2),
	Kind.DOUGH: Vector2i(2, 2),
	Kind.COOKIE: Vector2i(3, 2),
	Kind.BELT_RIGHT: Vector2i(0, 3),
	Kind.BELT_LEFT: Vector2i(1, 3),
}
## Never move or get pushed; kept as-is when undoing.
const FIXED := [Kind.WALL, Kind.FIRE, Kind.BLENDER, Kind.CUSTOMER, Kind.BELT_RIGHT, Kind.BELT_LEFT]
## Belts are solid floor that slides whatever rests on them one cell per move.
const BELT_DIRS := {Kind.BELT_RIGHT: Vector2i.RIGHT, Kind.BELT_LEFT: Vector2i.LEFT}
const STATIONS := [Kind.FIRE, Kind.BLENDER, Kind.CUSTOMER]
const INGREDIENTS := [Kind.BUTTER, Kind.SUGAR, Kind.EGG, Kind.FLOUR]
const PUSHABLE := [Kind.BUTTER, Kind.SUGAR, Kind.EGG, Kind.FLOUR, Kind.DOUGH, Kind.COOKIE]
const KIND_NAMES := {Kind.BUTTER: "butter", Kind.SUGAR: "sugar", Kind.EGG: "egg", Kind.FLOUR: "flour"}
const DIRS := {
	"up": Vector2i.UP, "down": Vector2i.DOWN, "left": Vector2i.LEFT, "right": Vector2i.RIGHT,
}
## Where the blender drops its dough, first free cell wins.
const SPAWN_ORDER: Array[Vector2i] = [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]

## Items that break when they fall this many cells (or more) in one drop.
const FRAGILE := [Kind.EGG, Kind.COOKIE]
const FRAGILE_FALL := 3

signal completed
signal restart_requested
signal failed

## Gravity levels: pushable items fall straight down after every move, and the player
## can only push them sideways. Entering a station cell counts as one cell of a fall.
@export var gravity := false

class Entity extends Sprite2D:
	var kind: int
	var cell: Vector2i
	var tween: Tween

var grid: Dictionary = {}  # Vector2i -> Entity
var player: Entity
var blended: Array = []    # ingredient kinds currently inside the blender
var won := false
var is_failed := false
var history: Array = []     # snapshots taken before each successful move
var reserved := Vector2i(-9999, -9999)  # cell the player is stepping into

@onready var tiles: TileMapLayer = $Tiles


func _ready() -> void:
	var kind_by_atlas := {}
	for k in ATLAS:
		kind_by_atlas[ATLAS[k]] = k
	for cell in tiles.get_used_cells():
		var atlas := tiles.get_cell_atlas_coords(cell)
		if kind_by_atlas.has(atlas):
			var e := _spawn(kind_by_atlas[atlas], cell)
			if e.kind == Kind.PLAYER:
				player = e
	tiles.clear()  # objects are sprites now


func _unhandled_input(event: InputEvent) -> void:
	if is_failed:
		return  # frozen while Main plays the fail transition
	if event.is_action_pressed("restart"):
		restart_requested.emit()
		return
	if event.is_action_pressed("undo"):
		undo()
		return
	if won:
		return
	for action in DIRS:
		if event.is_action_pressed(action):
			_try_move(DIRS[action])
			get_viewport().set_input_as_handled()
			return


func _try_move(dir: Vector2i) -> void:
	var target := player.cell + dir
	if gravity and dir.y != 0:
		var blocker: Entity = grid.get(target)
		if blocker != null and PUSHABLE.has(blocker.kind):
			return  # items only move sideways; up/down they just fall
	reserved = target
	var snap := _snapshot()
	if _clear(target, dir):
		history.append(snap)
		_move(player, target)
		Audio.sfx("move", randf_range(0.95, 1.1))
		reserved = Vector2i(-9999, -9999)
		if gravity:
			_settle()
			if _run_belts():
				_settle()
		if is_failed:
			failed.emit()
	reserved = Vector2i(-9999, -9999)


## Drops every loose item until it rests on something. Bottom items go first, and the
## whole pass repeats until nothing moves, so stacks and chain reactions resolve.
func _settle() -> void:
	var changed := true
	while changed:
		changed = false
		var items: Array = []
		for e: Entity in grid.values():
			if PUSHABLE.has(e.kind):
				items.append(e)
		items.sort_custom(func(a: Entity, b: Entity) -> bool: return a.cell.y > b.cell.y)
		for e: Entity in items:
			if e.is_queued_for_deletion() or grid.get(e.cell) != e:
				continue
			if _fall(e):
				changed = true


## Belts slide every item resting on them one cell. Front items go first so a line of
## items moves together. True if anything moved.
func _run_belts() -> bool:
	var riders: Array = []
	for e: Entity in grid.values():
		if not PUSHABLE.has(e.kind):
			continue
		var under: Entity = grid.get(e.cell + Vector2i.DOWN)
		if under != null and BELT_DIRS.has(under.kind):
			riders.append([e, BELT_DIRS[under.kind]])
	riders.sort_custom(func(a: Array, b: Array) -> bool: return a[0].cell.x * a[1].x > b[0].cell.x * b[1].x)
	var moved := false
	for r in riders:
		var e: Entity = r[0]
		var dir: Vector2i = r[1]
		if e.is_queued_for_deletion() or grid.get(e.cell) != e:
			continue
		var target := e.cell + dir
		var occupant: Entity = grid.get(target)
		if occupant == null:
			_move(e, target, 0.12)
			moved = true
		elif STATIONS.has(occupant.kind) and _interact(e, occupant, dir):
			moved = true
	return moved


## Makes one item fall as far as it can. True if anything changed.
func _fall(e: Entity) -> bool:
	var dist := 0
	var cell := e.cell
	while not grid.has(cell + Vector2i.DOWN):
		cell += Vector2i.DOWN
		dist += 1
	var below: Entity = grid.get(cell + Vector2i.DOWN)
	var into_station: bool = below != null and STATIONS.has(below.kind)
	var total := dist + (1 if into_station else 0)
	if FRAGILE.has(e.kind) and total >= FRAGILE_FALL:
		if dist > 0:
			_fall_to(e, cell)
		_break(e)
		return true
	if dist > 0:
		_fall_to(e, cell)
	if into_station and _interact(e, below, Vector2i.DOWN):
		return true
	return dist > 0


## Animates a fall from e.cell down to `cell`, one grid cell per tween step.
func _fall_to(e: Entity, cell: Vector2i) -> void:
	Audio.sfx("fall")
	var path: Array[Vector2i] = []
	for y in range(e.cell.y + 1, cell.y + 1):
		path.append(Vector2i(cell.x, y))
	_move_through(e, path, 0.05)


func _break(e: Entity) -> void:
	is_failed = true
	Audio.sfx("break")
	if e.kind == Kind.EGG:
		_burst(e.cell, [Color("fff4d6"), Color("f2c230")], 14, 70.0)  # shell and yolk
	else:
		_burst(e.cell, [Color("c98a3d"), Color("8a5a24")], 14, 70.0)  # crumbs
	_shake(2.5)
	e.create_tween().tween_property(e, "modulate:a", 0.0, 0.2)
	if grid.get(e.cell) == e:
		grid.erase(e.cell)
	e.queue_free()


## Makes `cell` enterable by pushing/consuming whatever is in it. False if blocked.
func _clear(cell: Vector2i, dir: Vector2i) -> bool:
	var e: Entity = grid.get(cell)
	if e == null:
		return true
	if not PUSHABLE.has(e.kind):
		return false
	var next := cell + dir
	var dest: Entity = grid.get(next)
	if dest != null and _interact(e, dest, dir):
		return true
	if not _clear(next, dir):
		return false
	Audio.sfx("push")
	_move(e, next)
	return true


## An item pushed into a station. True if the item was consumed.
func _interact(item: Entity, station: Entity, dir: Vector2i) -> bool:
	match station.kind:
		Kind.FIRE:
			# Customer right behind the fire: the dough is cooked and served in one push.
			var beyond: Entity = grid.get(station.cell + dir)
			if beyond != null and beyond.kind == Kind.CUSTOMER and item.kind in [Kind.DOUGH, Kind.COOKIE]:
				_serve(item)
				return true
			if item.kind == Kind.DOUGH:
				var order: Array[Vector2i] = [dir]
				order.append_array(SPAWN_ORDER)
				var spot = _free_spot(station.cell, order)
				if spot == null:
					return false
				_remove(item)
				Audio.sfx("cook")
				_spawn(Kind.COOKIE, spot)
				return true
			if INGREDIENTS.has(item.kind):
				_remove(item)  # raw ingredients burn
				is_failed = true
				Audio.sfx("burn")
				_burst(station.cell, [Color("ff9a1f"), Color("e8341c"), Color("2a2a2a")], 18, 60.0)
				_shake(2.0)
				return true
			return false
		Kind.BLENDER:
			if not INGREDIENTS.has(item.kind) or blended.has(item.kind):
				return false
			var spot = null
			if blended.size() == INGREDIENTS.size() - 1:
				spot = _free_spot(station.cell, SPAWN_ORDER)
				if spot == null:
					return false
			_remove(item)
			Audio.sfx("blend")
			blended.append(item.kind)
			if spot != null:
				blended.clear()
				Audio.sfx("cook")
				_spawn(Kind.DOUGH, spot)
			return true
		Kind.CUSTOMER:
			if item.kind == Kind.COOKIE:
				_serve(item)
				return true
			return false
	return false


func _serve(item: Entity) -> void:
	Audio.sfx("win")
	_remove(item)
	won = true
	var gold := [Color("ffd23f"), Color("fff4d6"), Color("c98a3d")]
	_burst(item.cell, gold, 30, 110.0)
	_burst(item.cell, gold, 30, 60.0)
	for e: Entity in grid.values():
		if e.kind == Kind.CUSTOMER:  # customer flashes bright and hops
			var tw := e.create_tween().set_parallel()
			e.modulate = Color(2.2, 2.2, 1.6)
			tw.tween_property(e, "modulate", Color.WHITE, 0.5)
			var hop := e.create_tween()
			hop.tween_property(e, "position:y", e.position.y - 5, 0.12)
			hop.tween_property(e, "position:y", e.position.y, 0.12)
	completed.emit()


## One-shot puff of coloured squares at `cell`.
func _burst(cell: Vector2i, colors: Array, amount: int, speed: float) -> void:
	var p := CPUParticles2D.new()
	p.position = Vector2(cell * TILE) + Vector2(TILE, TILE) / 2.0
	p.z_index = 10
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.6
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2(0, 220)
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5
	var grad := Gradient.new()
	grad.set_color(0, colors[0])
	grad.set_color(1, colors[-1])
	if colors.size() > 2:
		grad.add_point(0.5, colors[1])
	p.color_ramp = grad
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


## Rattles the whole level for a moment.
func _shake(strength: float) -> void:
	var tw := create_tween()
	for i in 6:
		tw.tween_property(self, "position", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * (1.0 - i / 6.0), 0.04)
	tw.tween_property(self, "position", Vector2.ZERO, 0.04)


func _free_spot(origin: Vector2i, dirs: Array[Vector2i]) -> Variant:
	for d in dirs:
		if not grid.has(origin + d) and origin + d != reserved:
			return origin + d
	return null


func _spawn(kind: int, cell: Vector2i) -> Entity:
	var e := Entity.new()
	e.kind = kind
	e.cell = cell
	e.centered = false
	var at := AtlasTexture.new()
	at.atlas = TEX
	at.region = Rect2(Vector2(ATLAS[kind]) * TILE, Vector2(TILE, TILE))
	e.texture = at
	e.position = Vector2(cell * TILE)
	add_child(e)
	grid[cell] = e
	return e


func _move(e: Entity, cell: Vector2i, duration := 0.08) -> void:
	_move_through(e, [cell], duration)


## Moves `e` to the last cell of `path` (logic is instant), animating it one cell at a
## time so the sprite always heads for its next actual position.
func _move_through(e: Entity, path: Array[Vector2i], step: float) -> void:
	if grid.get(e.cell) == e:
		grid.erase(e.cell)
	e.cell = path[-1]
	grid[e.cell] = e
	if e.tween:
		e.tween.kill()  # a push followed by a fall must not fight over the sprite
	e.tween = e.create_tween()
	for c in path:
		e.tween.tween_property(e, "position", Vector2(c * TILE), step)


func _remove(e: Entity) -> void:
	if grid.get(e.cell) == e:
		grid.erase(e.cell)
	e.queue_free()


func _snapshot() -> Dictionary:
	var objects: Array = []
	for e: Entity in grid.values():
		if not FIXED.has(e.kind):
			objects.append([e.kind, e.cell])
	return {"objects": objects, "blended": blended.duplicate()}


## Takes back the last move (not available once the level is won).
func undo() -> void:
	if won or history.is_empty():
		return
	var snap: Dictionary = history.pop_back()
	Audio.sfx("undo")
	for e: Entity in grid.values():
		if not FIXED.has(e.kind):
			remove_child(e)
			e.queue_free()
	var fixed := {}
	for cell: Vector2i in grid:
		var e: Entity = grid[cell]
		if FIXED.has(e.kind):
			fixed[cell] = e
	grid = fixed
	for o in snap["objects"]:
		var e := _spawn(o[0], o[1])
		if e.kind == Kind.PLAYER:
			player = e
	blended = snap["blended"]
