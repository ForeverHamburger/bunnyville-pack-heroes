shader_type spatial;
render_mode cull_disabled, unshaded;

// True 3D Inflated Pillow Aluminum Foil Booster Pack Spatial Shader (Godot 4.3 GL Compatibility)
// Uses custom physically-inspired metallic aluminum foil shading (unshaded PBR-bypass) so vibrant
// Sephiria pixel artwork NEVER blows out to white or turns muddy gray under GL Compatibility!
// Features:
// - Pixel-accurate sawtooth silhouette & front/back matching via pack_tex alpha
// - Sculptural curved cylindrical aluminum specular highlight bands gliding across the 3D pillow bulge
// - Crisp top/bottom crimped metallic ridge normals + subtle organic foil belly crinkles
// - Authentic brushed metallic aluminum back with dramatic folded center fin & embossed emblem
// - Realistic tight 3D curling peel of top foil cap + sizzling rarity tear-seam glow!

uniform sampler2D pack_tex : source_color, filter_nearest;
uniform bool is_cap = false;
uniform bool is_back = false;
uniform bool is_side = false;
uniform float tear_progress : hint_range(0.0, 1.0) = 0.0;
uniform float seam_v : hint_range(0.05, 0.30) = 0.125;
uniform vec4 seam_glow : source_color = vec4(1.0, 0.86, 0.32, 1.0);
uniform vec4 foil_tint : source_color = vec4(0.95, 0.92, 0.86, 1.0);

varying vec2 v_uv;
varying float v_peel_amt;

// Soft filmic highlight rolloff so specular gleams feel metallic without clipping to flat white
vec3 soft_shoulder(vec3 c) {
	return c / (vec3(1.0) + max(c - vec3(0.75), vec3(0.0)) * 0.72);
}

void vertex() {
	v_uv = UV;
	v_peel_amt = 0.0;

	// Real 3D rolling peel of the crimped top aluminum cap as user swipes left-to-right!
	if (is_cap && tear_progress > 0.005) {
		float u_norm = clamp((UV.x - 0.04) / 0.92, 0.0, 1.0);
		float torn_raw = clamp((tear_progress - u_norm) * 1.90, 0.0, 1.0);
		float torn = torn_raw * torn_raw * (3.0 - 2.0 * torn_raw);
		v_peel_amt = torn;
		if (torn > 0.0) {
			float v_rel = clamp((seam_v - UV.y) / max(seam_v, 0.001), 0.0, 1.0);
			float curl_ang = torn * 2.05;
			// Smooth forward-upward foil strip curl (stays safely below top header!)
			VERTEX.y += torn * 0.10 + sin(curl_ang) * (0.05 + v_rel * 0.035);
			VERTEX.x += torn * 0.12 + (1.0 - cos(curl_ang)) * 0.04;
			VERTEX.z += sin(curl_ang) * (0.36 + v_rel * 0.18) + (1.0 - cos(curl_ang)) * 0.14;
			VERTEX.z += sin(UV.x * 48.0 + TIME * 12.0) * 0.010 * torn * (1.0 - v_rel);
		}
	}
}

void fragment() {
	vec2 uv = v_uv;

	// Sample silhouette alpha from pack_tex so front & back sawtooth teeth match pixel-for-pixel!
	vec2 alpha_uv = vec2(is_back ? (1.0 - uv.x) : uv.x, uv.y);
	vec4 front_sample = texture(pack_tex, alpha_uv);
	if (!is_side && front_sample.a < 0.25) {
		discard;
	}

	float crimp_top = smoothstep(0.118, 0.018, uv.y);
	float crimp_bot = smoothstep(0.882, 0.982, uv.y);
	float crimp = clamp(crimp_top + crimp_bot, 0.0, 1.0);
	float u_body = clamp((uv.x - 0.06) / 0.88, 0.0, 1.0);

	vec3 base_col;
	if (is_side) {
		// Thin pinched metallic aluminum side-seal edge
		float fine_groove = sin(uv.y * 160.0) * 0.04;
		base_col = foil_tint.rgb * 0.68 + vec3(fine_groove);
	} else if (!is_back) {
		base_col = front_sample.rgb;
	} else {
		// Authentic brushed metallic aluminum foil back with vertical folded center fin & embossed seal!
		float fin_dist = abs(uv.x - 0.5);
		float fin_ridge = smoothstep(0.068, 0.008, fin_dist);
		float fin_crease = smoothstep(0.018, 0.0, abs(uv.x - 0.538));
		float brushed_h = sin(uv.x * 260.0) * 0.018;
		float brushed_v = sin(uv.y * 170.0) * 0.012;

		// Rich satin-silver brushed aluminum tinted gently with pack's theme color (never washed white!)
		vec3 silver_base = mix(vec3(0.68, 0.72, 0.78), foil_tint.rgb * 0.82, 0.48);
		base_col = silver_base + vec3(brushed_h + brushed_v);
		// Folded center fin: bright crest on left, deep shadow tuck on right!
		base_col = mix(base_col, silver_base * 1.22, fin_ridge * 0.52);
		base_col = mix(base_col, silver_base * 0.42, fin_crease * 0.82);

		// Decorative metallic horizontal heat-seal stripes on back
		float band = smoothstep(0.022, 0.0, abs(uv.y - 0.21)) + smoothstep(0.022, 0.0, abs(uv.y - 0.79));
		base_col = mix(base_col, mix(foil_tint.rgb, vec3(0.95, 0.88, 0.68), 0.5), clamp(band, 0.0, 1.0) * 0.48);

		// Embossed center-back Bunnyville diamond seal motif
		vec2 d_p = vec2((uv.x - 0.5) * 1.0, (uv.y - 0.5) * 1.48);
		float d_man = abs(d_p.x) + abs(d_p.y);
		float d_ring = smoothstep(0.015, 0.0, abs(d_man - 0.17)) + smoothstep(0.010, 0.0, abs(d_man - 0.115));
		base_col = mix(base_col, silver_base * 0.55, smoothstep(0.115, 0.105, d_man) * 0.18);
		base_col = mix(base_col, vec3(0.96, 0.88, 0.66), clamp(d_ring, 0.0, 1.0) * 0.65);

		// Horizontal crimp grooves at top & bottom back
		base_col += vec3(0.08) * sin(u_body * 108.0) * crimp;
	}

	// Protect dark Sephiria pixel ink outlines from being washed out by metallic sheen
	float lum = dot(base_col, vec3(0.299, 0.587, 0.114));
	float ink_protect = is_back ? 1.0 : smoothstep(0.18, 0.46, lum);

	// Surface micro-normal: crisp vertical aluminum crimp grooves + gentle organic pillow foil crinkles
	float crimp_ridge = sin(u_body * 112.0) * crimp;
	float crinkle_x = sin(uv.x * 22.0 + cos(uv.y * 15.0) * 1.6) * 0.055 * (1.0 - crimp);
	float crinkle_y = sin(uv.y * 36.0 + sin(uv.x * 17.0) * 1.5) * 0.048 * (1.0 - crimp);
	vec3 n_detail = normalize(vec3(crimp_ridge * 0.48 + crinkle_x, crinkle_y * 1.45, 1.0));
	vec3 n_norm = normalize(NORMAL + (TANGENT * n_detail.x + BINORMAL * n_detail.y) * 0.40);
	vec3 v_norm = normalize(VIEW);
	float ndv = clamp(dot(n_norm, v_norm), 0.0, 1.0);

	// Physically-inspired 3D studio lighting across the plump curved pillow!
	vec3 key_l = normalize(vec3(0.46, 0.48, 0.75));
	vec3 rim_l = normalize(vec3(-0.68, 0.22, 0.58));
	float ndl_key = clamp(dot(n_norm, key_l), 0.0, 1.0);
	float ndl_rim = clamp(dot(n_norm, rim_l), 0.0, 1.0);

	// Sculptural pillow diffuse wrap (shows unmistakable 3D curvature & depth from center to sides!)
	float diffuse_wrap = 0.64 + 0.38 * ndl_key + 0.10 * ndl_rim;
	// Subtle deeper shadow on steeply curved pillow edges so volume pops!
	float curve_ao = mix(0.76, 1.03, pow(ndv, 0.55));
	vec3 col = base_col * diffuse_wrap * curve_ao;

	// Crisp curved cylindrical aluminum foil specular bands gliding across the inflated belly!
	float spec_key = pow(max(dot(n_norm, normalize(key_l + v_norm)), 0.0), 26.0);
	float spec_rim = pow(max(dot(n_norm, normalize(rim_l + v_norm)), 0.0), 16.0);
	float cyl_coord = dot(n_norm.xy, vec2(0.88, 0.30)) + uv.x * 0.30 - dot(v_norm.xy, vec2(0.42, 0.18));
	float sheen_band = pow(max(0.0, 1.0 - abs(fract(cyl_coord + 0.5) - 0.5) * 4.2), 3.0);
	float sheen_thin = pow(max(0.0, 1.0 - abs(fract(cyl_coord * 1.8 + 0.24) - 0.5) * 5.2), 3.6);

	// Metallic highlight color tinted gently with foil_tint so bright packs keep warm golden richness!
	vec3 spec_col = mix(vec3(1.0, 0.985, 0.90), foil_tint.rgb * 1.15, 0.35);
	float spec_w = is_back ? 0.55 : (0.18 + ink_protect * 0.24);
	col += spec_col * (sheen_band * 0.32 + sheen_thin * 0.18 + spec_key * 0.44) * spec_w;
	col += vec3(0.72, 0.90, 1.0) * spec_rim * (is_back ? 0.28 : 0.14 * ink_protect);

	// Warm-gold vs cool-sky Fresnel metallic rim light along grazing 3D contours
	float fresnel = pow(1.0 - ndv, 2.4);
	vec3 warm_rim = mix(vec3(1.0, 0.90, 0.66), foil_tint.rgb, 0.35);
	vec3 cool_rim = vec3(0.68, 0.88, 1.0);
	vec3 foil_irid = 0.56 + 0.44 * cos(6.28318 * (vec3(0.02, 0.34, 0.68) + ndv * 1.2 + uv.x * 0.35));
	vec3 rim_col = mix(mix(warm_rim, cool_rim, clamp(0.5 - n_norm.x * 0.75, 0.0, 1.0)), foil_irid, 0.28);
	col += rim_col * fresnel * (is_back ? 0.46 : 0.30);

	// Extra metallic glint on top & bottom sawtooth crimp ridges
	col += spec_col * crimp * max(0.0, crimp_ridge) * 0.16;

	// Sizzling rarity energy glowing along the freshly torn 3D foil seam!
	float dist_seam = abs(uv.y - seam_v);
	float u_tear = clamp((uv.x - 0.05) / 0.90, 0.0, 1.0);
	float torn_zone = step(u_tear, tear_progress + 0.025);
	float rip_front = exp(-pow((u_tear - tear_progress) * 14.0, 2.0)) * step(0.01, tear_progress);
	float seam_emit = torn_zone * smoothstep(0.055, 0.0, dist_seam) * (0.95 + tear_progress * 1.15)
		+ rip_front * smoothstep(0.085, 0.0, dist_seam) * 1.30;
	col += seam_glow.rgb * seam_emit * 1.25;

	ALBEDO = soft_shoulder(col);
}
