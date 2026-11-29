class_name BakedFx2D
extends Sprite2D

## Ultra-lightweight pure-GPU pre-baked 2D-grid sprite-sheet player for pixelfx-godot effects!
## Zero CPU pixel loops, zero WASM frame hitches, crisp nearest-neighbor pixel art at 60fps!

var _fps: float = 15.0
var _n: int = 1
var _t: float = 0.0
var _speed: float = 1.0

func play_baked(tex: Texture2D, n: int, cols: int, rows: int, fps: float, origin: Vector2, speed: float = 1.0, tint: Color = Color.WHITE) -> void:
	texture = tex
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hframes = maxi(1, cols)
	vframes = maxi(1, rows)
	frame = 0
	centered = false
	offset = -origin
	modulate = tint
	_n = maxi(1, n)
	_fps = maxf(1.0, fps)
	_speed = maxf(0.1, speed)
	_t = 0.0

func _process(delta: float) -> void:
	_t += delta * _speed
	var idx := int(floor(_t * _fps))
	if idx >= _n:
		queue_free()
		return
	frame = idx
