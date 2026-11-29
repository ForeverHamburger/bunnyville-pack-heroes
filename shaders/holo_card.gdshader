shader_type canvas_item;

// holo.yashb.xyz / Pokémon TCG Pocket inspired 2D-to-3D Holographic Card Shader for Godot 4
// Stage 3 Upgrade: Diamond Starlight Grating Mask + Dual Counter-Traveling Rainbow Bands +
// Pixel-Snapped Micro Glitter + Soft Specular Glare (never blows out pastel cream cards!)

uniform vec2 tilt = vec2(0.0, 0.0);
uniform float foil_strength : hint_range(0.0, 1.5) = 0.85;
uniform float sparkle_strength : hint_range(0.0, 1.5) = 0.75;
uniform vec4 rarity_tint : source_color = vec4(1.0, 0.82, 0.35, 1.0);
uniform float time_offset = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 rainbow_spectrum(float t) {
	vec3 a = vec3(0.75, 0.75, 0.80);
	vec3 b = vec3(0.25, 0.25, 0.22);
	vec3 c = vec3(1.0, 1.0, 1.0);
	vec3 d = vec3(0.02, 0.33, 0.67);
	return a + b * cos(6.28318 * (c * t + d));
}

void fragment() {
	vec2 centered = UV - 0.5;
	float persp = 1.0 + (centered.x * tilt.x * 0.22 + centered.y * tilt.y * 0.22);
	vec2 uv = centered / persp + 0.5;

	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		discard;
	}

	vec4 base = texture(TEXTURE, uv) * COLOR;
	float t = TIME * 0.35 + time_offset;

	// Dual counter-traveling diagonal rainbow diffraction bands
	float diag_a = (uv.x * 1.65 + uv.y * 1.15) + dot(tilt, vec2(0.88, 0.58)) + t * 0.42;
	float diag_b = (uv.x * 1.25 - uv.y * 1.55) - dot(tilt, vec2(0.68, -0.78)) - t * 0.28;
	vec3 holo_a = rainbow_spectrum(diag_a);
	vec3 holo_b = rainbow_spectrum(diag_b + 0.35);

	float band_a = pow(max(0.0, 1.0 - abs(fract(diag_a * 0.9) - 0.5) * 3.4), 2.0);
	float band_b = pow(max(0.0, 1.0 - abs(fract(diag_b * 1.1) - 0.5) * 3.8), 2.2);

	// Stage 3: Diamond holographic foil grating texture (like real collector cards!)
	vec2 dgrid = fract(vec2(uv.x * 18.0 + uv.y * 26.0, uv.x * 18.0 - uv.y * 26.0));
	float diamond = smoothstep(0.08, 0.0, min(abs(dgrid.x - 0.5), abs(dgrid.y - 0.5)));
	float grating_shine = diamond * (0.22 + 0.55 * (band_a + band_b));

	vec3 foil_col = mix(holo_a, holo_b, 0.45) * (0.30 + band_a * 0.58 + band_b * 0.45 + grating_shine * 0.45);
	foil_col = mix(foil_col, rarity_tint.rgb, 0.20);

	// Crisp pixel-snapped micro glitter grid
	vec2 glitter_cell = floor(uv * vec2(44.0, 68.0));
	float rnd = hash21(glitter_cell);
	float sparkle_angle = sin((rnd * 12.0) + tilt.x * 7.8 + tilt.y * 6.2 + TIME * 2.4);
	float sparkle = step(0.87, rnd) * smoothstep(0.75, 0.99, sparkle_angle) * sparkle_strength;

	// Radial specular glare spotlight following tilt
	vec2 glare_pos = vec2(0.5 + tilt.x * 0.38, 0.5 + tilt.y * 0.38);
	float glare_dist = length((uv - glare_pos) * vec2(1.0, 1.35));
	float glare = smoothstep(0.62, 0.0, glare_dist) * (0.16 + length(tilt) * 0.28);

	// Edge rim catchlight
	float edge = smoothstep(0.42, 0.50, max(abs(uv.x - 0.5), abs(uv.y - 0.5)));

	vec3 final_rgb = mix(base.rgb, foil_col, clamp(foil_strength * (0.24 + length(tilt) * 0.24 + grating_shine * 0.14), 0.0, 0.56));
	final_rgb = mix(final_rgb, vec3(1.0, 0.99, 0.94), glare * 0.42);
	final_rgb += (rarity_tint.rgb * 0.5 + vec3(0.5)) * sparkle * 0.88;
	final_rgb = mix(final_rgb, rarity_tint.rgb, edge * clamp(foil_strength, 0.0, 1.0) * 0.46);

	COLOR = vec4(final_rgb, base.a);
}
