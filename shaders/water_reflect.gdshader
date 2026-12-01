shader_type canvas_item;

uniform float wave_amp : hint_range(0.0, 0.05) = 0.012;
uniform float wave_freq : hint_range(1.0, 60.0) = 22.0;
uniform float wave_speed : hint_range(0.0, 6.0) = 2.0;
uniform float tint_alpha : hint_range(0.0, 1.0) = 0.42;
uniform vec4 water_tint : source_color = vec4(0.58, 0.74, 0.90, 1.0);

void fragment() {
	vec2 uv = UV;
	// Stepped pixel ripple displacement for authentic low-res water reflection
	float t = floor(TIME * 6.0) / 6.0;
	float row_wave = sin(floor(uv.y * 32.0) * 0.9 + t * wave_speed) * wave_amp;
	uv.x += row_wave;
	vec4 tex = texture(TEXTURE, uv);
	float fade = smoothstep(1.0, 0.12, UV.y);
	vec3 col = mix(tex.rgb, tex.rgb * water_tint.rgb, 0.35);
	COLOR = vec4(col, tex.a * tint_alpha * fade);
}
