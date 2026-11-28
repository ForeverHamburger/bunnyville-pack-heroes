class_name LootOrb
extends Node2D

## Collectible coin or dewdrop mana crystal with spring bounce and magnet pull.

var kind: String = "coin" # "coin" or "crystal"
var value: int = 1
var vel: Vector2 = Vector2.ZERO
var age: float = 0.0
var magnetized: bool = false
var spin: float = 0.0

func setup(orb_kind: String, orb_value: int, initial_vel: Vector2, start_magnetized: bool = false) -> void:
	kind = orb_kind
	value = maxi(1, orb_value)
	vel = initial_vel
	magnetized = start_magnetized
	spin = randf() * TAU

func step_orb(dt: float, cursor_pos: Vector2, mag_radius: float, pull_speed: float, vacuum: bool, arena_rect: Rect2) -> bool:
	age += dt
	spin += dt * 9.0

	var to_cursor := cursor_pos - position
	var dist := to_cursor.length()

	if age > 0.16 and (dist <= mag_radius or vacuum):
		magnetized = true

	if magnetized:
		var sp := pull_speed * 1.9 if vacuum else pull_speed + maxf(0.0, 110.0 - dist)
		if dist > 1.0:
			position += (to_cursor / dist) * sp * dt
	else:
		position += vel * dt
		vel.x *= exp(-5.5 * dt)
		vel.y = vel.y * exp(-5.5 * dt) + 88.0 * dt
		if age > 0.28:
			vel *= 0.84
		position.x = clampf(position.x, arena_rect.position.x + 8.0, arena_rect.end.x - 8.0)
		position.y = clampf(position.y, arena_rect.position.y + 8.0, arena_rect.end.y - 8.0)

	queue_redraw()
	return dist <= 16.0

func _draw() -> void:
	if kind == "coin":
		var w := maxf(2.0, absf(cos(spin)) * 7.0)
		draw_rect(Rect2(-w * 0.5 - 1.0, -4.5, w + 2.0, 9.0), Color("#3d261c"))
		draw_rect(Rect2(-w * 0.5, -3.5, w, 7.0), Color("#ffca4b"))
		if w > 3.5:
			draw_rect(Rect2(-0.5, -2.0, 1.5, 4.0), Color("#fff7cc"))
	else:
		var pts := PackedVector2Array([
			Vector2(0.0, -5.0),
			Vector2(3.6, 0.0),
			Vector2(0.0, 5.0),
			Vector2(-3.6, 0.0),
		])
		draw_colored_polygon(pts, Color("#5cc8ff"))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("#3d261c"), 1.0)
		draw_rect(Rect2(-1.0, -2.0, 2.0, 2.0), Color("#e6fbff"))
