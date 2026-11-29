shader_type spatial;
render_mode cull_back, unshaded;

// TRUE 5-LAYER PARALLAX HOLOGRAPHIC COLLECTOR CARD (Godot 4.3 GL Compatibility Spatial Shader)
// Pokemon TCG Pocket / poke-holo.simey.me quality with custom-controlled lighting (zero whiteout!)
// and 5 distinct tangent-space depth planes:
//   Layer 1 (depth -0.180): Multi-plane themed scenic diorama + dynamic shadowbox recess shadow
//   Layer 2 (depth -0.085): Dual counter-traveling rainbow beams + etched sunburst/diamond foil + cosmos glitter
//   Layer 3 (depth +0.055): Floating crisp Nearest pixel hero + soft cast parallax drop shadow onto Layers 1 & 2
//   Layer 4 (depth  0.000): Cutout embossed metallic card frame with transparent art window & ink-protected CJK text
//   Layer 5 (depth +0.130): Foreground floating parallax stardust + flashlight radial glare + glass sweep + Fresnel rim!

uniform sampler2D frame_tex : source_color, filter_linear;    // Layer 4: 304x448 frame with TRANSPARENT art window
uniform sampler2D hero_tex : source_color, filter_nearest;    // Layer 3: Crisp 128x128 pixel hero sprite
uniform int holo_tier = 2;                                    // 0=Common, 1=Rare, 2=Epic, 3=Legendary
uniform int theme_id = 0;                                     // 0..5 unique hero diorama theme
uniform vec4 rarity_tint : source_color = vec4(1.0, 0.80, 0.28, 1.0);
uniform vec4 bg_top : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform vec4 bg_bot : source_color = vec4(0.95, 0.94, 0.78, 1.0);
uniform float time_offset = 0.0;

// Exact transparent art window bounds inside card UV [0..1] (matches 304x448 layout: x=[27..277], y=[53..240])
const vec2 WIN_MIN = vec2(0.0888, 0.1183);
const vec2 WIN_MAX = vec2(0.9112, 0.5357);

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

// Vibrant Pokemon TCG Pocket prismatic rainbow spectrum
vec3 holo_rainbow(float x) {
	vec3 a = vec3(0.52, 0.54, 0.64);
	vec3 b = vec3(0.48, 0.44, 0.36);
	vec3 c = vec3(1.0, 1.0, 1.0);
	vec3 d = vec3(0.00, 0.33, 0.67);
	return clamp(a + b * cos(6.28318 * (c * x + d)), 0.0, 1.0);
}

// Soft filmic shoulder prevents blown-out white while preserving jewel-like saturation
vec3 soft_shoulder(vec3 c) {
	return c / (vec3(1.0) + max(c - vec3(0.78), vec3(0.0)) * 0.65);
}

// Fine circular bokeh & crisp 4-point star cosmos glitter (NEVER blocky squares!)
float cosmos_glitter(vec2 uv, vec2 v_dir, float density) {
	vec2 g = uv * vec2(density, density * 1.18);
	vec2 id = floor(g);
	vec2 gv = fract(g) - 0.5;
	float h = hash21(id);
	if (h < 0.83) {
		return 0.0;
	}
	vec2 off = vec2(hash21(id + 19.7) - 0.5, hash21(id + 57.3) - 0.5) * 0.46;
	vec2 p = gv - off;
	float d = length(p);
	float orb = smoothstep(0.18, 0.015, d);
	float cross_h = smoothstep(0.052, 0.0, abs(p.y)) * smoothstep(0.38, 0.0, abs(p.x));
	float cross_v = smoothstep(0.052, 0.0, abs(p.x)) * smoothstep(0.38, 0.0, abs(p.y));
	float shape = max(orb, (cross_h + cross_v) * step(0.91, h) * 0.96);
	float twinkle = pow(max(0.0, sin(h * 41.0 + dot(v_dir, vec2(17.0, 13.5)) + TIME * 2.4)), 3.0);
	return shape * twinkle;
}

// Layer 1: Multi-Plane Parallax Storybook Scenic Diorama tailored to each hero's theme_id!
vec3 render_layer1_diorama(vec2 wuv_base, vec2 v_ts) {
	vec2 wuv_sky = wuv_base - v_ts * 0.21;
	vec2 wuv_far = wuv_base - v_ts * 0.175;
	vec2 wuv_mid = wuv_base - v_ts * 0.140;
	vec2 wuv_near = wuv_base - v_ts * 0.105;

	vec3 sky = mix(bg_top.rgb, bg_bot.rgb, clamp(wuv_sky.y * 1.10, 0.0, 1.0));

	// Radiant sun / celestial moon halo in upper sky
	vec2 sun_p = (theme_id == 4) ? vec2(0.26, 0.23) : vec2(0.76, 0.21);
	float sun_d = length((wuv_sky - sun_p) * vec2(1.0, 0.82));
	vec3 sun_col = (theme_id == 4) ? vec3(0.95, 0.90, 1.0) : vec3(1.0, 0.985, 0.84);
	sky = mix(sky, sun_col, smoothstep(0.36, 0.03, sun_d) * 0.72);
	sky += sun_col * smoothstep(0.11, 0.01, sun_d) * 0.26;

	// Rotating soft volumetric sunbeams radiating from behind the hero
	vec2 rc = wuv_far - vec2(0.50, 0.54);
	float ray_freq = (theme_id == 5) ? 10.0 : 8.0;
	float ray = pow(max(0.0, sin(atan(rc.y, rc.x) * ray_freq + TIME * 0.45 + time_offset)), 2.6);
	sky += sun_col * ray * ((theme_id == 5) ? 0.22 : 0.14);

	// Soft drifting storybook clouds on far plane
	float drift = sin(TIME * 0.25 + time_offset) * 0.03;
	float c1 = smoothstep(0.16, 0.035, length((wuv_far - vec2(0.22 + drift, 0.24)) * vec2(0.58, 1.40)));
	float c2 = smoothstep(0.12, 0.030, length((wuv_far - vec2(0.34 + drift, 0.29)) * vec2(0.68, 1.55)));
	float c3 = smoothstep(0.14, 0.035, length((wuv_far - vec2(0.82 - drift * 0.7, 0.36)) * vec2(0.60, 1.45)));
	vec3 cloud_col = (theme_id == 4) ? vec3(0.92, 0.84, 1.0) : ((theme_id == 3) ? vec3(1.0, 0.92, 0.82) : vec3(1.0, 0.995, 0.96));
	sky = mix(sky, cloud_col, max(max(c1, c2), c3 * 0.85) * 0.60);

	// Hero-specific scenic hill palette (3 layered parallax hills!)
	vec3 far_col = vec3(0.46, 0.78, 0.56);
	vec3 mid_col = vec3(0.36, 0.68, 0.42);
	vec3 near_col = vec3(0.27, 0.56, 0.32);
	if (theme_id == 1) { // Owl Mage: mint emerald wind ridges
		far_col = vec3(0.42, 0.80, 0.76); mid_col = vec3(0.28, 0.68, 0.64); near_col = vec3(0.18, 0.54, 0.52);
	} else if (theme_id == 2) { // Fox Ranger: alpine frost pines
		far_col = vec3(0.52, 0.82, 0.88); mid_col = vec3(0.36, 0.70, 0.66); near_col = vec3(0.24, 0.56, 0.50);
	} else if (theme_id == 3) { // Red Panda: autumn sunset valley
		far_col = vec3(0.92, 0.62, 0.46); mid_col = vec3(0.80, 0.46, 0.34); near_col = vec3(0.64, 0.34, 0.24);
	} else if (theme_id == 4) { // Cat Rogue: twilight lavender hills
		far_col = vec3(0.64, 0.52, 0.86); mid_col = vec3(0.48, 0.38, 0.74); near_col = vec3(0.34, 0.26, 0.58);
	} else if (theme_id == 5) { // Lamb Oracle: gilded celestial meadow
		far_col = vec3(0.94, 0.82, 0.48); mid_col = vec3(0.74, 0.76, 0.38); near_col = vec3(0.54, 0.66, 0.30);
	}

	float h_far = 0.61 + sin(wuv_far.x * 5.2 + 0.8 + float(theme_id)) * 0.075;
	float h_mid = 0.72 + sin(wuv_mid.x * 7.6 + 2.1 + float(theme_id) * 0.7) * 0.060;
	float h_near = 0.83 + sin(wuv_near.x * 10.2 + 4.3) * 0.042;

	sky = mix(sky, far_col, smoothstep(h_far - 0.012, h_far + 0.012, wuv_far.y) * 0.90);
	sky = mix(sky, mid_col, smoothstep(h_mid - 0.012, h_mid + 0.012, wuv_mid.y) * 0.94);
	sky = mix(sky, near_col, smoothstep(h_near - 0.012, h_near + 0.012, wuv_near.y) * 0.98);

	// Subtle distant twinkling stars in upper sky for twilight / oracle themes
	if (theme_id == 4 || theme_id == 5) {
		float sky_stars = cosmos_glitter(wuv_sky, v_ts * 0.5, 18.0) * smoothstep(0.65, 0.15, wuv_sky.y);
		sky += sun_col * sky_stars * 0.55;
	}
	return sky;
}

void fragment() {
	vec2 uv = UV;

	// Tangent-space view vector for TRUE physical 5-layer naked-eye 3D depth parallax!
	vec3 v_world = normalize(VIEW);
	vec2 v_ts = vec2(dot(v_world, TANGENT), dot(v_world, BINORMAL));
	float tilt_amt = clamp(length(v_ts) * 2.25, 0.0, 1.6);

	bool in_window = (uv.x >= WIN_MIN.x && uv.x <= WIN_MAX.x && uv.y >= WIN_MIN.y && uv.y <= WIN_MAX.y);
	vec2 wuv_base = (uv - WIN_MIN) / (WIN_MAX - WIN_MIN);

	vec3 comp_rgb = vec3(0.98, 0.95, 0.88);
	float t = TIME * 0.36 + time_offset;

	if (in_window) {
		// =========================================================================
		// LAYER 1 (depth -0.18): Deep Multi-Plane Scenic Diorama Background
		// =========================================================================
		comp_rgb = render_layer1_diorama(wuv_base, v_ts);

		// =========================================================================
		// LAYER 2 (depth -0.085): Behind-Hero Dual Rainbow Holo + Etched Foil + Glitter
		// =========================================================================
		if (holo_tier >= 1) {
			vec2 wuv_l2 = wuv_base - v_ts * 0.085;

			// Dual counter-traveling diagonal rainbow beams (Pokemon TCG Pocket / V-Holo!)
			float d1 = (wuv_l2.x * 1.70 + wuv_l2.y * 1.15) + dot(v_ts, vec2(3.1, 2.0)) + t * 0.44;
			float d2 = (wuv_l2.x * 1.30 - wuv_l2.y * 1.60) - dot(v_ts, vec2(2.6, -2.7)) - t * 0.30;
			vec3 rb1 = holo_rainbow(d1);
			vec3 rb2 = holo_rainbow(d2 + 0.38);
			float beam1 = pow(max(0.0, 1.0 - abs(fract(d1 * 0.90) - 0.5) * 2.8), 1.85);
			float beam2 = pow(max(0.0, 1.0 - abs(fract(d2 * 1.04) - 0.5) * 3.0), 2.05);

			// Etched fingerprint concentric waves + radial starburst + fine diamond criss-cross
			float etch = 0.0;
			if (holo_tier >= 2) {
				vec2 ec = (wuv_l2 - vec2(0.50, 0.52)) * vec2(1.0, 0.82);
				float radial = length(ec);
				float ang = atan(ec.y, ec.x);
				float rings = pow(max(0.0, sin(radial * 105.0 - dot(v_ts, vec2(11.5, 9.0)))), 2.8);
				vec2 diag_g = fract(vec2(wuv_l2.x * 26.0 + wuv_l2.y * 26.0, wuv_l2.x * 26.0 - wuv_l2.y * 26.0));
				float criss = smoothstep(0.105, 0.0, min(abs(diag_g.x - 0.5), abs(diag_g.y - 0.5)));
				float burst = (holo_tier >= 3) ? pow(max(0.0, sin(ang * 18.0 + dot(v_ts, vec2(5.0, -4.0)))), 3.2) * 0.55 : 0.0;
				etch = (rings * 0.48 + criss * 0.58 + burst) * (0.36 + beam1 * 0.64);
			}

			vec3 foil_col = mix(rb1, rb2, 0.48);
			if (holo_tier == 3) {
				foil_col = mix(foil_col, vec3(1.0, 0.86, 0.38), 0.24);
			}
			float tier_w = (holo_tier == 1) ? 0.48 : ((holo_tier == 2) ? 0.70 : 0.84);
			float foil_mask = clamp(tier_w * (0.42 + tilt_amt * 0.56) * (0.34 + beam1 * 0.74 + beam2 * 0.56 + etch * 0.54), 0.0, 0.84);

			// Vivid prismatic color-dodge blend without washing out to flat white!
			vec3 prismatic = comp_rgb * 0.42 + foil_col * (0.74 + comp_rgb * 0.22);
			comp_rgb = mix(comp_rgb, prismatic, foil_mask);

			// Two-scale Cosmos Glitter twinkling behind the hero
			float g_str = (holo_tier == 1) ? 0.72 : ((holo_tier == 2) ? 1.12 : 1.48);
			float glit = cosmos_glitter(wuv_l2, v_ts, 26.0) + cosmos_glitter(wuv_l2 + 0.37, -v_ts, 42.0) * 0.78;
			comp_rgb += mix(vec3(1.0, 0.99, 0.94), foil_col, 0.34) * glit * g_str * (0.54 + tilt_amt * 0.62);
		}

		// Recessed 3D Shadowbox Inner-Wall Cast Shadow (shifts with tilt so recess feels deep!)
		vec2 wall_uv = wuv_base - v_ts * 0.030;
		float edge_l = smoothstep(0.0, 0.10, wall_uv.x);
		float edge_r = smoothstep(0.0, 0.10, 1.0 - wall_uv.x);
		float edge_t = smoothstep(0.0, 0.125, wall_uv.y);
		float edge_b = smoothstep(0.0, 0.095, 1.0 - wall_uv.y);
		float box_ao = 0.60 + 0.40 * (edge_l * edge_r * edge_t * edge_b);
		comp_rgb *= box_ao;

		// =========================================================================
		// LAYER 3 (depth +0.055): Floating Crisp Nearest Pixel Hero + Cast Shadow!
		// =========================================================================
		vec2 sh_uv = ((wuv_base - v_ts * 0.042) - vec2(0.542, 0.578)) / vec2(0.66, 0.88) + 0.5;
		float sh_a = 0.0;
		if (sh_uv.x >= 0.0 && sh_uv.x <= 1.0 && sh_uv.y >= 0.0 && sh_uv.y <= 1.0) {
			sh_a += texture(hero_tex, sh_uv).a * 0.50;
			sh_a += texture(hero_tex, clamp(sh_uv + vec2(0.015, 0.010), 0.0, 1.0)).a * 0.25;
			sh_a += texture(hero_tex, clamp(sh_uv - vec2(0.015, 0.010), 0.0, 1.0)).a * 0.25;
		}
		comp_rgb = mix(comp_rgb, comp_rgb * 0.42, clamp(sh_a, 0.0, 1.0) * 0.58);

		// Crisp floating pixel hero (1:1 aspect ratio inside 250x187 window -> 0.66 x 0.88)
		vec2 huv = ((wuv_base + v_ts * 0.055) - vec2(0.50, 0.515)) / vec2(0.66, 0.88) + 0.5;
		if (huv.x >= 0.0 && huv.x <= 1.0 && huv.y >= 0.0 && huv.y <= 1.0) {
			vec4 hero = texture(hero_tex, huv);
			float h_lum = dot(hero.rgb, vec3(0.299, 0.587, 0.114));
			float h_ink = smoothstep(0.18, 0.46, h_lum);
			float hero_spec = pow(max(0.0, 1.0 - abs(fract((huv.x + huv.y) * 0.78 - dot(v_ts, vec2(0.95, 0.75))) - 0.5) * 4.8), 3.2);
			vec3 hero_col = hero.rgb + mix(vec3(1.0, 0.98, 0.88), rarity_tint.rgb, 0.30) * hero_spec * 0.13 * h_ink * float(holo_tier >= 2);
			comp_rgb = mix(comp_rgb, hero_col, hero.a);
		}
	}

	// =========================================================================
	// LAYER 4 (depth 0.00): Cutout Embossed Collector Card Frame & Ink-Protected Text
	// =========================================================================
	vec4 frame = texture(frame_tex, uv);
	vec3 frame_rgb = frame.rgb;
	if (frame.a > 0.05 && holo_tier >= 1) {
		float lum = dot(frame_rgb, vec3(0.299, 0.587, 0.114));
		// Strong ink protection keeps dark #382117 Chinese typography razor-sharp!
		float ink_protect = smoothstep(0.28, 0.64, lum);
		float border_dist = max(abs(uv.x - 0.5), abs(uv.y - 0.5));
		float rim_zone = smoothstep(0.36, 0.495, border_dist);

		float fd = (uv.x * 1.50 + uv.y * 1.18) + dot(v_ts, vec2(2.6, 1.85)) + t * 0.34;
		vec3 f_holo = holo_rainbow(fd);
		float f_wave = pow(max(0.0, 1.0 - abs(fract(fd * 0.85) - 0.5) * 3.0), 2.0);
		float frame_str = (holo_tier == 1) ? 0.24 : ((holo_tier == 2) ? 0.38 : 0.54);
		frame_rgb = mix(
			frame_rgb,
			mix(frame_rgb, f_holo, 0.70),
			frame_str * (0.34 + rim_zone * 0.66) * (0.40 + f_wave * 0.60) * (0.46 + tilt_amt * 0.56) * ink_protect
		);
	}
	comp_rgb = mix(comp_rgb, frame_rgb, frame.a);

	// Subtle 3D directional tilt shading so rotating the card feels physically lit
	vec3 n_norm = normalize(NORMAL);
	float ndl = clamp(dot(n_norm, normalize(vec3(0.35, 0.45, 0.82))), 0.0, 1.0);
	comp_rgb *= (0.86 + 0.18 * ndl);

	// =========================================================================
	// LAYER 5 (depth +0.13): Foreground Parallax Stardust + Glare + Glass Sweep + Fresnel
	// =========================================================================
	vec2 uv_l5 = uv + v_ts * 0.13;
	if (holo_tier >= 1) {
		float fg_dust = cosmos_glitter(uv_l5, v_ts * 1.50, 30.0) + cosmos_glitter(uv_l5 + 0.19, -v_ts * 1.2, 46.0) * 0.55;
		vec3 fg_col = mix(vec3(1.0, 0.99, 0.92), rarity_tint.rgb, 0.34);
		float fg_str = (holo_tier == 1) ? 0.38 : ((holo_tier == 2) ? 0.74 : 1.12);
		comp_rgb += fg_col * fg_dust * fg_str * (0.46 + tilt_amt * 0.68);
	}

	// Flashlight radial glare + crisp diagonal sweeping glass coating highlight (ink-aware)
	float comp_lum = dot(comp_rgb, vec3(0.299, 0.587, 0.114));
	float glass_ink_guard = mix(0.28, 1.0, smoothstep(0.22, 0.56, comp_lum));
	vec2 glare_p = vec2(0.5 - v_ts.x * 0.72, 0.5 - v_ts.y * 0.72);
	float g_spot = smoothstep(0.54, 0.0, length((uv - glare_p) * vec2(1.0, 1.45))) * (0.06 + tilt_amt * 0.14) * glass_ink_guard;
	float sweep = pow(max(0.0, 1.0 - abs(fract((uv.x * 0.85 + uv.y * 0.55) - dot(v_ts, vec2(1.08, 0.72)) + 0.5) - 0.5) * 4.6), 3.2) * (0.08 + tilt_amt * 0.17) * glass_ink_guard;

	float fresnel = pow(1.0 - clamp(dot(n_norm, v_world), 0.0, 1.0), 2.45);
	vec3 fres_col = mix(rarity_tint.rgb, holo_rainbow(dot(v_ts, vec2(1.8, 1.2)) + uv.x * 0.6), (holo_tier >= 2) ? 0.45 : 0.18);

	comp_rgb = mix(comp_rgb, vec3(1.0, 0.995, 0.95), clamp(g_spot + sweep, 0.0, 0.38));
	comp_rgb += fres_col * fresnel * (0.26 + float(holo_tier) * 0.16);

	ALBEDO = soft_shoulder(comp_rgb);
}
