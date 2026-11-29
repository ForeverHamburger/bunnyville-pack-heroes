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
			var sz := 6.0 if frac > 0.5 else 3.0
			draw_rect(Rect2(floorf(rel.x / 3.0) * 3.0, floorf(rel.y / 3.0) * 3.0, sz, sz), Color(tcol.r, tcol.g, tcol.b, frac * 0.62))

	# Stepped pixel ground shadow shrinking with bounce height
	var sh_w := 12.0 if z_height < 14.0 else 6.0
	draw_rect(Rect2(-sh_w * 0.5, 6.0, sh_w, 3.0), Color(0.14, 0.24, 0.12, 0.36))

	var y := floorf((-z_height) / 3.0) * 3.0
	if kind == "coin":
		var w := 12.0 if absf(cos(spin)) > 0.55 else 6.0
		draw_rect(Rect2(-w * 0.5 - 3.0, y - 9.0, w + 6.0, 18.0), Color("#2b1812"))
		draw_rect(Rect2(-w * 0.5, y - 6.0, w, 12.0), Color("#f5b62e"))
		draw_rect(Rect2(-w * 0.5, y - 6.0, w, 3.0), Color("#fff28c"))
		if w >= 12.0:
			draw_rect(Rect2(-3.0, y - 3.0, 3.0, 6.0), Color("#fffef0"))
	else:
		# Stepped pixel Dewdrop Crystal diamond!
		draw_rect(Rect2(-3.0, y - 12.0, 6.0, 24.0), Color("#2b1812"))
		draw_rect(Rect2(-6.0, y - 9.0, 12.0, 18.0), Color("#2b1812"))
		draw_rect(Rect2(-9.0, y - 6.0, 18.0, 12.0), Color("#2b1812"))
		draw_rect(Rect2(-3.0, y - 9.0, 6.0, 18.0), Color("#32b2f5"))
		draw_rect(Rect2(-6.0, y - 6.0, 12.0, 12.0), Color("#32b2f5"))
		draw_rect(Rect2(-3.0, y - 6.0, 3.0, 6.0), Color("#d9f9ff"))
		draw_rect(Rect2(0.0, y, 3.0, 6.0), Color("#1d7cc4"))
