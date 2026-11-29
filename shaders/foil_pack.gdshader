shader_type canvas_item;

// holo.yashb.xyz inspired True 3D Foil Booster Pack Shader!
// Uses vertex varying v_modulate (ZERO double-image ghosting!) and expects standalone padded pack texture (UV in [0, 1]).

uniform vec2 rot = vec2(0.0, 0.0); // (rot_x pitch, rot_y yaw) in radians
uniform float tear_progress : hint_range(0.0, 1.0) = 0.0;
uniform float seam_y : hint_range(0.05, 0.35) = 0.225;
uniform vec4 seam_glow : source_color = vec4(1.0, 0.92, 0.52, 1.0);
uniform float pack_scale = 1.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec2 p = (UV - 0.5) / max(0.001, pack_scale);
	float fov_z = 2.5;

	float cx = cos(rot.x);
	float sx = sin(rot.x);
	float cy = cos(rot.y);
	float sy = sin(rot.y);

	vec3 ro = vec3(0.0, 0.0, -fov_z);
	vec3 rd = normalize(vec3(p.x, p.y, fov_z));

	vec3 ro1 = vec3(ro.x * cy - ro.z * sy, ro.y, ro.x * sy + ro.z * cy);
	vec3 rd1 = vec3(rd.x * cy - rd.z * sy, rd.y, rd.x * sy + rd.z * cy);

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

	// Pack sits inside padded standalone texture at x=[0.11..0.89], y=[0.10..0.90]
	vec2 puv = clamp((uv - vec2(0.11, 0.10)) / vec2(0.78, 0.80), 0.0, 1.0);

	// Real-time jagged tear & peel cut across top seal as tear_progress advances!
	float jagged = sin(puv.x * 74.0) * 0.008;
	float cut_y = seam_y + jagged;
	float peel_mask = step(puv.x, tear_progress);
	if (puv.y < cut_y && peel_mask > 0.5 && tear_progress > 0.01) {
		discard;
	}

	vec4 tex = texture(TEXTURE, uv);
	if (tex.a < 0.05) {
		discard;
	}

	// Pillowed aluminum-foil metallic sheen following 3D tilt!
	vec2 tilt_n = vec2(rot.y, -rot.x) * 2.5;
	float pillow = cos((puv.x - 0.5) * 3.14159);
	float sheen_coord = (puv.x * 0.92 + puv.y * 0.42) - (tilt_n.x * 0.42 + tilt_n.y * 0.24) - sin(TIME * 1.1) * 0.06;
	float sheen_a = pow(max(0.0, 1.0 - abs(fract(sheen_coord + 0.5) - 0.5) * 3.8), 2.5) * (0.45 + pillow * 0.55);
	float sheen_b = pow(max(0.0, 1.0 - abs(fract(sheen_coord * 1.7 + 0.2) - 0.5) * 5.0), 3.0) * 0.32;

	// Crimped vertical foil teeth reflections at top & bottom heat-seals
	float crimp = smoothstep(0.14, 0.02, puv.y) + smoothstep(0.86, 0.98, puv.y);
	float crimp_shine = crimp * (0.14 + 0.16 * abs(sin(puv.x * 68.0 + tilt_n.x * 5.0)));

	// Glowing rarity energy leaking out of the torn seam!
	float dist_seam = abs(puv.y - cut_y);
	float leak = peel_mask * smoothstep(0.06, 0.0, dist_seam) * (0.60 + tear_progress * 0.75);

	vec3 rgb = tex.rgb;
	rgb *= clamp(1.0 + (puv.x - 0.5) * (-tilt_n.x * 0.24) + (puv.y - 0.5) * (tilt_n.y * 0.16), 0.86, 1.14);
	rgb += vec3(1.0, 0.99, 0.94) * (sheen_a * 0.30 + sheen_b * 0.16 + crimp_shine);
	rgb += seam_glow.rgb * leak;

	COLOR = vec4(rgb, tex.a) * v_modulate;
}
