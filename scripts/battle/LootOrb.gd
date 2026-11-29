class_name LootOrb
extends Node2D

## Soul Knight Prequel style bouncing pixel loot orb!
## Arcs upward with real fake-Z gravity, bounces twice with ground shadow,
## then rockets toward the hero with a glowing pixel trail on magnet pull!

var kind: String = "coin"
var value: int = 1
var vel: Vector2 = Vector2.ZERO
var z_height: float = 6.0
var vz: float = 210.0
var bounces: int = 0
var age: float = 0.0
var magnetized: bool = false
var spin: float = 0.0
var _trail: Array[Vector2] = []

func setup(orb_kind: String, orb_value: int, initial_vel: Vector2, start_magnetized: bool = false) -> void:
	kind = orb_kind
	value = maxi(1, orb_value)
	vel = initial_vel * 0.65
	z_height = randf_range(6.0, 14.0)
	vz = randf_range(190.0, 285.0)
	bounces = 0
	magnetized = start_magnetized
	spin = randf() * TAU
	_trail.clear()

func step_orb(dt: float, cursor_pos: Vector2, mag_radius: float, pull_speed: float, vacuum: bool, arena_rect: Rect2) -> bool:
	age += dt
	spin += dt * (14.0 if magnetized else 9.5)

	var to_cursor := cursor_pos - position
	var dist := to_cursor.length()

	if age > 0.22 and (dist <= mag_radius or vacuum):
		magnetized = true

	if magnetized:
		_trail.append(position - Vector2(0.0, z_height))
		if _trail.size() > 6:
			_trail.pop_front()
		z_height = lerpf(z_height, 8.0, minf(1.0, dt * 10.0))
		var sp := pull_speed * 2.05 if vacuum else pull_speed + maxf(0.0, 250.0 - dist)
		if dist > 1.0:
			position += (to_cursor / dist) * sp * dt
	else:
		# Bouncy 2.5D pixel loot physics (arcs & bounces twice on grass!)
		position += vel * dt
		vel *= exp(-3.4 * dt)
		vz -= 780.0 * dt
		z_height += vz * dt
		if z_height <= 0.0:
			z_height = 0.0
			if absf(vz) > 55.0 and bounces < 2:
				vz = absf(vz) * 0.48
				vel *= 0.65
				bounces += 1
			else:
				vz = 0.0
				vel *= 0.5
		position.x = clampf(position.x, arena_rect.position.x + 14.0, arena_rect.end.x - 14.0)
		position.y = clampf(position.y, arena_rect.position.y + 14.0, arena_rect.end.y - 14.0)

	queue_redraw()
	return dist <= 34.0

func _draw() -> void:
	# Glowing pixel magnet trail
	if magnetized and _trail.size() >= 2:
		var tcol := Color("#ffe066") if kind == "coin" else Color("#7ce8ff")
		for i in range(_trail.size()):
			var rel := _trail[i] - position
			var frac := float(i + 1) / float(_trail.size())
			var sz := 3.0 + frac * 5.0
			draw_rect(Rect2(rel.x - sz * 0.5, rel.y - sz * 0.5, sz, sz), Color(tcol.r, tcol.g, tcol.b, frac * 0.55))

	# Ground shadow shrinks with bounce height
	var sh_r := maxf(3.0, 7.5 - z_height * 0.08)
	draw_set_transform(Vector2(0.0, 6.0), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, sh_r, Color(0.18, 0.32, 0.14, 0.32))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var y := -z_height
	if kind == "coin":
		var w := maxf(4.0, absf(cos(spin)) * 14.0)
		draw_rect(Rect2(-w * 0.5 - 2.0, y - 9.0, w + 4.0, 18.0), Color("#3d261c"))
		draw_rect(Rect2(-w * 0.5, y - 7.0, w, 14.0), Color("#ffca4b"))
		if w > 7.0:
			draw_rect(Rect2(-1.5, y - 4.0, 3.0, 8.0), Color("#fff9d6"))
	else:
		var pts := PackedVector2Array([
			Vector2(0.0, y - 10.0),
			Vector2(7.5, y),
			Vector2(0.0, y + 10.0),
			Vector2(-7.5, y),
		])
		draw_colored_polygon(pts, Color("#4ec5ff"))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("#3d261c"), 2.0)
		draw_rect(Rect2(-2.0, y - 4.0, 4.0, 4.0), Color("#e6fbff"))
