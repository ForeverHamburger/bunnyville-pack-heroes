shader_type canvas_item;

// True 3D Ray-Plane Perspective + Physical Collector-Card Holographic Foil Shader
// Inspired by holo.yashb.xyz / Pokemon TCG Pocket.
// Uses vertex varying v_modulate (NEVER multiplies by pre-sampled fragment COLOR!)
// so there is ZERO double-vision ghosting and razor-sharp whole-card 3D perspective!

uniform vec2 rot = vec2(0.0, 0.0); // (rot_x pitch, rot_y yaw) in radians
uniform int holo_tier = 1;         // 0=Common, 1=Rare, 2=Epic, 3=Legendary
uniform vec4 rarity_tint : source_color = vec4(1.0, 0.82, 0.32, 1.0);
uniform float time_offset = 0.0;
uniform float card_scale = 1.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

// Vivid silky pastel-rainbow diffraction spectrum (holo.yashb.xyz style)
vec3 holo_spectrum(float x) {
	vec3 a = vec3(0.58, 0.60, 0.70);
	vec3 b = vec3(0.42, 0.38, 0.30);
	vec3 c = vec3(1.0, 1.0, 1.0);
	vec3 d = vec3(0.04, 0.33, 0.67);
	return a + b * cos(6.28318 * (c * x + d));
}

// Fine organic circular stardust sparkles (NEVER blocky squares!)
float fine_stardust(vec2 uv, vec2 tilt_dir, float density) {
	vec2 grid = uv * vec2(density, density * 1.48);
	vec2 id = floor(grid);
	vec2 gv = fract(grid) - 0.5;
	float h = hash21(id);
	if (h < 0.88) {
		return 0.0;
	}
	vec2 offset = vec2(hash21(id + 13.7) - 0.5, hash21(id + 71.3) - 0.5) * 0.44;
	float dist = length(gv - offset);
	float dot_mask = smoothstep(0.24, 0.04, dist);
	float phase = h * 31.4 + dot(tilt_dir, vec2(12.0, 9.5)) + TIME * 1.8;
	float twinkle = pow(max(0.0, sin(phase)), 5.0);
	return dot_mask * twinkle;
}

void fragment() {
	vec2 p = (UV - 0.5) / max(0.001, card_scale);
	float fov_z = 2.6;

	float cx = cos(rot.x);
	float sx = sin(rot.x);
	float cy = cos(rot.y);
	float sy = sin(rot.y);

	vec3 ro = vec3(0.0, 0.0, -fov_z);
	vec3 rd = normalize(vec3(p.x, p.y, fov_z));

	// Inverse Y rotation (-rot.y)
	vec3 ro1 = vec3(ro.x * cy - ro.z * sy, ro.y, ro.x * sy + ro.z * cy);
	vec3 rd1 = vec3(rd.x * cy - rd.z * sy, rd.y, rd.x * sy + rd.z * cy);

	// Inverse X rotation (-rot.x)
	vec3 ro2 = vec3(ro1.x, ro1.y * cx + ro1.z * sx, -ro1.y * sx + ro1.z * cx);
	vec3 rd2 = vec3(rd1.x, rd1.y * cx + rd1.z * sx, -rd1.y * sx + rd1.z * cx);

	if (abs(rd2.z) < 0.0001) {
		discard;
	}
	float t_hit = -ro2.z / rd2.z;
	if (t_hit <= 0.0) {
		discard;
	}
	vec3 hit = ro2 + rd2 * t_hit;
	vec2 uv = hit.xy + 0.5;

	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		discard;
	}

	vec4 tex = texture(TEXTURE, uv);
	if (tex.a < 0.02) {
		discard;
	}

	// Normalized interior card coordinates (card occupies [0.12..0.88] x [0.10..0.90])
	vec2 cuv = clamp((uv - vec2(0.12, 0.10)) / vec2(0.76, 0.80), 0.0, 1.0);
	vec2 tilt_n = vec2(rot.y, -rot.x) * 2.5;
	float tilt_amt = clamp(length(tilt_n), 0.0, 1.4);

	// Protect crisp dark outlines & ink text while shining vividly on paper/foil
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	float ink_protect = smoothstep(0.24, 0.56, lum);

	vec3 rgb = tex.rgb;
	float t = TIME * 0.28 + time_offset;

	// 1. Physical Specular Glass Glare Sweep
	vec2 glare_center = vec2(0.5 - tilt_n.x * 0.42, 0.5 - tilt_n.y * 0.42);
	float g_dist = length((cuv - glare_center) * vec2(1.0, 1.42));
	float spec_spot = smoothstep(0.66, 0.0, g_dist) * (0.10 + tilt_amt * 0.18);
	float diag_sweep = (cuv.x * 0.85 + cuv.y * 0.55) - (tilt_n.x * 0.50 + tilt_n.y * 0.36);
	float gloss_bar = pow(max(0.0, 1.0 - abs(fract(diag_sweep * 0.65 + 0.5) - 0.5) * 4.4), 3.0) * (0.10 + tilt_amt * 0.16);

	// 2. Silky Rainbow Holographic Foil Diffraction (tier-scaled: Rare / Epic / Legendary)
	if (holo_tier >= 1) {
		float d1 = (cuv.x * 1.50 + cuv.y * 1.05) + dot(tilt_n, vec2(0.82, 0.55)) + t * 0.38;
		float d2 = (cuv.x * 1.20 - cuv.y * 1.50) - dot(tilt_n, vec2(0.60, -0.72)) - t * 0.24;

		vec3 spec1 = holo_spectrum(d1);
		vec3 spec2 = holo_spectrum(d2 + 0.33);
		float wave1 = pow(max(0.0, 1.0 - abs(fract(d1 * 0.85) - 0.5) * 3.0), 2.0);
		float wave2 = pow(max(0.0, 1.0 - abs(fract(d2 * 0.95) - 0.5) * 3.3), 2.2);

		float grating = 0.0;
		if (holo_tier >= 2) {
			vec2 dg = fract(vec2(cuv.x * 24.0 + cuv.y * 34.0, cuv.x * 24.0 - cuv.y * 34.0));
			float dline = smoothstep(0.11, 0.0, min(abs(dg.x - 0.5), abs(dg.y - 0.5)));
			grating = dline * (0.24 + 0.58 * (wave1 + wave2));
		}

		float tier_str = (holo_tier == 1) ? 0.28 : ((holo_tier == 2) ? 0.42 : 0.56);
		float holo_blend = clamp(tier_str * (0.48 + tilt_amt * 0.52) * (0.38 + wave1 * 0.65 + wave2 * 0.48 + grating * 0.38), 0.0, 0.62);
		vec3 holo_col = mix(spec1, spec2, 0.46);
		holo_col = mix(holo_col, rarity_tint.rgb, 0.18);
		rgb = mix(rgb, rgb * (0.46 + holo_col * 1.08), holo_blend * ink_protect);

		// Fine twinkling stardust particles (clean tiny stars, ZERO square blocks!)
		float dust_str = (holo_tier == 1) ? 0.48 : ((holo_tier == 2) ? 0.78 : 1.12);
		float dust = fine_stardust(cuv, tilt_n, 48.0) + fine_stardust(cuv + 0.19, -tilt_n * 0.8, 70.0) * 0.72;
		vec3 spark_col = mix(vec3(1.0, 0.99, 0.93), rarity_tint.rgb * 0.6 + vec3(0.4), 0.42);
		rgb += spark_col * dust * dust_str * (0.50 + tilt_amt * 0.65) * ink_protect;
	}

	// 3. Metallic Foil Border Catchlight
	float border_d = max(abs(cuv.x - 0.5), abs(cuv.y - 0.5));
	float rim = smoothstep(0.43, 0.495, border_d) * (0.22 + tilt_amt * 0.48);
	float rim_shine = pow(max(0.0, sin((cuv.x + cuv.y) * 9.5 + tilt_n.x * 5.2 + tilt_n.y * 4.2)), 3.5);
	rgb = mix(rgb, mix(vec3(1.0, 0.98, 0.90), rarity_tint.rgb, 0.50), rim * rim_shine * 0.60);

	// 4. Subtle 3D directional lighting & satin glare sweep
	float shade = 1.0 + dot(cuv - 0.5, -tilt_n) * 0.15;
	rgb *= clamp(shade, 0.87, 1.13);
	rgb = mix(rgb, vec3(1.0, 0.995, 0.96), (spec_spot + gloss_bar) * (0.50 + ink_protect * 0.50));

	COLOR = vec4(rgb, tex.a) * v_modulate;
}
