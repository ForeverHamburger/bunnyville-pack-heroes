shader_type canvas_item;

uniform vec4 deep_color : source_color = vec4(0.145, 0.212, 0.302, 1.0);
uniform vec4 mid_color : source_color = vec4(0.204, 0.298, 0.392, 1.0);
uniform vec4 shimmer_color : source_color = vec4(0.451, 0.620, 0.710, 1.0);
uniform vec4 foam_color : source_color = vec4(0.761, 0.835, 0.863, 0.65);
uniform vec2 pixel_size = vec2(960.0, 56.0);
uniform float bot_foam_enable = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	// Snap UV to logical 1px grid for zero Mixels
	vec2 px = floor(UV * pixel_size);
	vec2 uv = px / pixel_size;

	// Depth gradient: darker under top stone embankment shadow, lighter mid-stream
	float top_shadow = smoothstep(0.0, 0.22, uv.y);
	float bot_edge = smoothstep(1.0, 0.84, uv.y);
	vec3 col = mix(deep_color.rgb * 0.72, deep_color.rgb, top_shadow);

	// Gentle horizontal drifting current bands (low frequency, calm)
	float t = floor(TIME * 5.0) / 5.0;
	float band = sin(px.y * 0.45 + sin(px.x * 0.045 + t * 1.1) * 1.4);
	float mid_mask = step(0.25, band) * step(0.16, uv.y) * step(uv.y, 0.88);
	col = mix(col, mid_color.rgb, mid_mask * 0.55);

	// Occasional crisp 1px horizontal moonlight ripple streaks
	float streak_cell = floor((px.x + floor(TIME * 6.0) * 1.0) / 14.0);
	float row_id = floor(px.y / 3.0);
	float rnd = hash(vec2(streak_cell, row_id));
	float local_x = fract((px.x + floor(TIME * 6.0)) / 14.0);
	float is_streak = step(0.84, rnd) * step(0.25, local_x) * step(local_x, 0.75) * step(mod(px.y, 3.0), 0.5);
	col = mix(col, shimmer_color.rgb, is_streak * 0.35 * top_shadow * bot_edge);

	// 1px animated shoreline foam along top stone embankment and bottom bank
	float wave_top = 1.5 + sin(px.x * 0.14 + t * 1.8) * 1.1;
	float foam_top = step(px.y, wave_top) * step(0.5, px.y) * bot_foam_enable;
	float wave_bot = pixel_size.y - 2.0 + cos(px.x * 0.12 - t * 1.4) * 1.0;
	float foam_bot = step(wave_bot, px.y) * step(px.y, pixel_size.y - 0.5) * bot_foam_enable;
	float foam = clamp(foam_top + foam_bot * 0.65, 0.0, 1.0);
	col = mix(col, foam_color.rgb, foam * foam_color.a);

	COLOR = vec4(col, 1.0);
}
