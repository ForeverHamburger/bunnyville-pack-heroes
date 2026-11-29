shader_type spatial;
render_mode cull_back, unshaded;

// 100% PIXEL-ART 5-LAYER PARALLAX HOLOGRAPHIC COLLECTOR CARD (Godot 4.3 GL Compatibility)
// Every single plane matches our unified 32x32 Soul Knight Prequel pixel grid — ZERO Mixels!
//   Layer 1 (depth -0.180): Quantized Pixel-Art Multi-Plane Scenic Diorama (Bayer-dithered sky,
//                           pixel sun/moon, stepped pixel clouds, pixel pine ridge & 3-plane hills!)
//   Layer 2 (depth -0.085): Dual counter-traveling prismatic holo beams + pixel-etched diamond foil + pixel stars
//   Layer 3 (depth +0.055): Floating crisp Nearest 32x32 pixel hero + cast pixel parallax drop shadow
//   Layer 4 (depth  0.000): Nearest-filtered cutout stepped pixel metallic card frame + Fusion Pixel CJK text
//   Layer 5 (depth +0.130): Foreground floating parallax pixel sparkles + glass sheen + prismatic Fresnel rim!

uniform sampler2D frame_tex : source_color, filter_nearest;   // Layer 4: Crisp Nearest 304x448 stepped pixel frame
uniform sampler2D hero_tex : source_color, filter_nearest;    // Layer 3: Crisp 128x128 (32x32 @ 4x) pixel hero
uniform int holo_tier = 2;                                    // 0=Common, 1=Rare, 2=Epic, 3=Legendary
uniform int theme_id = 0;                                     // 0..5 unique hero diorama theme
uniform vec4 rarity_tint : source_color = vec4(1.0, 0.80, 0.28, 1.0);
uniform vec4 bg_top : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform vec4 bg_bot : source_color = vec4(0.95, 0.94, 0.78, 1.0);
uniform float time_offset = 0.0;

// Exact transparent art window bounds inside card UV [0..1] (matches 304x448 layout: x=[28..276], y=[54..240])
const vec2 WIN_MIN = vec2(0.0921, 0.1205);
const vec2 WIN_MAX = vec2(0.9079, 0.5357);
const vec2 PIX_GRID = vec2(82.0, 62.0); // Exact 1:1 pixel ratio matching 32x32 hero!

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

// 2x2 Bayer ordered dither threshold for authentic pixel-art sky band transitions
float bayer2(vec2 px) {
	vec2 m = mod(floor(px), 2.0);
	return (m.x + m.y * 2.0) * 0.25;
}

// Vibrant collector-grade prismatic rainbow spectrum
vec3 holo_rainbow(float x) {
	vec3 a = vec3(0.52, 0.54, 0.64);
	vec3 b = vec3(0.48, 0.44, 0.36);
	vec3 c = vec3(1.0, 1.0, 1.0);
	vec3 d = vec3(0.00, 0.33, 0.67);
	return clamp(a + b * cos(6.28318 * (c * x + d)), 0.0, 1.0);
}

// Soft filmic shoulder prevents blown-out white while preserving jewel-like saturation
vec3 soft_shoulder(vec3 c) {
	return c / (vec3(1.0) + max(c - vec3(0.80), vec3(0.0)) * 0.60);
}

// Crisp pixel-art 4-point cross-star sparkle (snapped to pixel subgrid!)
float pixel_sparkle(vec2 uv, vec2 v_dir, float grid_x) {
	vec2 grid = vec2(grid_x, grid_x * 1.35);
	vec2 px = floor(uv * grid);
	vec2 cell = floor(px / 5.0);
	vec2 loc = mod(px, 5.0) - 2.0; // -2..+2 integer pixel offsets
	float h = hash21(cell);
	if (h < 0.78) {
		return 0.0;
	}
	float ax = abs(loc.x);
	float ay = abs(loc.y);
	// Classic 5x5 RPG pixel star: center bright + 1px arms (+2px arms on rare big stars)
	float is_core = step(ax + ay, 0.5);
	float is_arm1 = step(ax + ay, 1.5) * 0.72;
	float is_arm2 = step(0.90, h) * step(ax + ay, 2.5) * step(min(ax, ay), 0.5) * 0.45;
	float shape = max(is_core, max(is_arm1, is_arm2));
	float twinkle = pow(max(0.0, sin(h * 43.0 + dot(v_dir, vec2(18.0, 14.0)) + TIME * 2.8)), 3.0);
	return shape * twinkle;
}

// Quantized stepped pixel cloud silhouette helper
float px_cloud(vec2 p, vec2 c, vec2 r) {
	vec2 d = (p - c) / r;
	float m1 = step(dot(d, d), 1.0);
	vec2 d2 = (p - (c + vec2(r.x * 0.55, r.y * 0.22))) / (r * vec2(0.68, 0.78));
	vec2 d3 = (p - (c - vec2(r.x * 0.52, -r.y * 0.25))) / (r * vec2(0.62, 0.74));
	return max(m1, max(step(dot(d2, d2), 1.0), step(dot(d3, d3), 1.0)));
}

// Layer 1: 100% Quantized Pixel-Art Multi-Plane Scenic Diorama (Unique per Hero!)
vec3 render_layer1_diorama(vec2 wuv_base, vec2 v_ts) {
	// Snap each parallax depth plane cleanly to our 82x62 pixel grid!
	vec2 p_sky  = floor((wuv_base - v_ts * 0.210) * PIX_GRID) / PIX_GRID;
	vec2 p_far  = floor((wuv_base - v_ts * 0.170) * PIX_GRID) / PIX_GRID;
	vec2 p_mid  = floor((wuv_base - v_ts * 0.132) * PIX_GRID) / PIX_GRID;
	vec2 p_near = floor((wuv_base - v_ts * 0.095) * PIX_GRID) / PIX_GRID;
	vec2 px_coord = floor(wuv_base * PIX_GRID);

	// 1) Stepped 5-band Bayer-dithered pixel sky!
	float sky_t = clamp(p_sky.y * 1.15, 0.0, 1.0);
	float dither = (bayer2(px_coord) - 0.375) * 0.10;
	float band_t = floor(clamp(sky_t + dither, 0.0, 0.999) * 5.0) / 4.0;
	vec3 sky = mix(bg_top.rgb, bg_bot.rgb, band_t);

	// 2) Crisp Stepped Pixel Sun / Moon Disc + Pixel Corona + Subtle Stepped Sunbeams!
	vec2 sun_p = (theme_id == 4) ? vec2(0.24, 0.22) : vec2(0.77, 0.21);
	float sun_d = length((p_sky - sun_p) * vec2(1.0, 0.76));
	vec3 sun_col = (theme_id == 4) ? vec3(0.96, 0.91, 1.0) : vec3(1.0, 0.97, 0.78);
	// Stepped outer corona + crisp inner sun disc
	if (sun_d < 0.22) {
		sky = mix(sky, sun_col, 0.30);
	}
	if (sun_d < 0.14) {
		sky = mix(sky, sun_col, 0.58);
	}
	if (sun_d < 0.085) {
		sky = vec3(1.0, 0.995, 0.93);
	}
	// Rotating stepped pixel sunbeam rays behind hero
	vec2 rc = p_far - vec2(0.50, 0.56);
	float ray_freq = (theme_id == 5) ? 10.0 : 8.0;
	float ray = step(0.58, sin(atan(rc.y, rc.x) * ray_freq + TIME * 0.42 + time_offset));
	sky += sun_col * ray * ((theme_id == 5) ? 0.15 : 0.09);

	// 3) Stepped Pixel Clouds drifting on Far Plane (with crisp bottom cloud shadow!)
	float drift = floor(sin(TIME * 0.28 + time_offset) * 3.0) / PIX_GRID.x;
	float cl_main = max(
		px_cloud(p_far, vec2(0.23 + drift, 0.24), vec2(0.11, 0.06)),
		px_cloud(p_far, vec2(0.80 - drift, 0.35), vec2(0.10, 0.055))
	);
	float cl_top = max(
		px_cloud(p_far + vec2(0.0, 0.025), vec2(0.23 + drift, 0.24), vec2(0.10, 0.05)),
		px_cloud(p_far + vec2(0.0, 0.025), vec2(0.80 - drift, 0.35), vec2(0.09, 0.045))
	);
	vec3 cl_hi = (theme_id == 4) ? vec3(0.94, 0.87, 1.0) : ((theme_id == 3) ? vec3(1.0, 0.93, 0.80) : vec3(1.0, 0.995, 0.95));
	vec3 cl_lo = cl_hi * vec3(0.86, 0.89, 0.95);
	if (cl_main > 0.5) {
		sky = mix(cl_lo, cl_hi, cl_top);
	}

	// 4) Twinkling pixel sky stars for twilight / oracle / legend themes
	if (theme_id == 4 || theme_id == 5 || holo_tier >= 3) {
		float st_h = hash21(floor(p_sky * PIX_GRID));
		if (st_h > 0.975 && p_sky.y < 0.56) {
			float tw = step(0.35, sin(st_h * 80.0 + TIME * 3.2));
			sky = mix(sky, vec3(1.0, 0.98, 0.82), tw * 0.85);
		}
	}

	// 5) Hero-Specific 3-Plane Stepped Pixel Hills + Pixel Pine Silhouettes!
	vec3 far_col  = vec3(0.46, 0.78, 0.52);
	vec3 mid_col  = vec3(0.32, 0.65, 0.38);
	vec3 mid_hi   = vec3(0.45, 0.78, 0.45);
	vec3 near_col = vec3(0.22, 0.50, 0.29);
	vec3 near_hi  = vec3(0.34, 0.66, 0.36);
	if (theme_id == 1) { // Owl Mage: azure-mint wind peaks
		far_col = vec3(0.38, 0.76, 0.75); mid_col = vec3(0.22, 0.62, 0.64); mid_hi = vec3(0.38, 0.78, 0.78); near_col = vec3(0.14, 0.46, 0.50); near_hi = vec3(0.24, 0.60, 0.62);
	} else if (theme_id == 2) { // Fox Ranger: alpine frost pines
		far_col = vec3(0.48, 0.80, 0.86); mid_col = vec3(0.28, 0.64, 0.58); mid_hi = vec3(0.44, 0.80, 0.74); near_col = vec3(0.18, 0.48, 0.42); near_hi = vec3(0.30, 0.64, 0.56);
	} else if (theme_id == 3) { // Red Panda: autumn sunset valley
		far_col = vec3(0.92, 0.58, 0.40); mid_col = vec3(0.76, 0.40, 0.28); mid_hi = vec3(0.92, 0.56, 0.36); near_col = vec3(0.56, 0.27, 0.20); near_hi = vec3(0.72, 0.38, 0.26);
	} else if (theme_id == 4) { // Cat Rogue: twilight lavender ridges
		far_col = vec3(0.60, 0.48, 0.84); mid_col = vec3(0.42, 0.32, 0.70); mid_hi = vec3(0.56, 0.44, 0.82); near_col = vec3(0.28, 0.20, 0.52); near_hi = vec3(0.40, 0.30, 0.66);
	} else if (theme_id == 5) { // Lamb Oracle: gilded celestial meadow
		far_col = vec3(0.94, 0.79, 0.42); mid_col = vec3(0.68, 0.72, 0.34); mid_hi = vec3(0.86, 0.86, 0.46); near_col = vec3(0.46, 0.60, 0.26); near_hi = vec3(0.64, 0.76, 0.36);
	}

	float h_far  = 0.62 + sin(p_far.x * 5.2 + 0.8 + float(theme_id)) * 0.075;
	float h_mid  = 0.73 + sin(p_mid.x * 7.4 + 2.1 + float(theme_id) * 0.7) * 0.055;
	float h_near = 0.84 + sin(p_near.x * 9.8 + 4.2) * 0.038;

	// Stepped pixel pine trees standing proudly along the mid ridge!
	float pine_cell = fract(p_mid.x * 9.0 + float(theme_id) * 0.37);
	float pine_id = floor(p_mid.x * 9.0 + float(theme_id) * 0.37);
	float has_pine = step(0.38, hash21(vec2(pine_id, float(theme_id) + 3.1)));
	float pine_h = 0.095 * (1.0 - abs(pine_cell - 0.5) * 2.1) * has_pine;
	float h_mid_trees = h_mid - max(0.0, pine_h);

	if (p_far.y >= h_far) {
		sky = far_col;
	}
	if (p_mid.y >= h_mid_trees) {
		sky = (p_mid.y < h_mid_trees + 0.025) ? mid_hi : mid_col;
	}
	if (p_near.y >= h_near) {
		sky = (p_near.y < h_near + 0.028) ? near_hi : near_col;
		// Tiny pixel wildflowers along the foreground meadow grass!
		float fl_h = hash21(floor(p_near * PIX_GRID));
		if (fl_h > 0.962 && p_near.y > h_near + 0.02) {
			sky = (fl_h > 0.98) ? vec3(1.0, 0.95, 0.62) : vec3(1.0, 0.72, 0.84);
		}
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
	float t = TIME * 0.38 + time_offset;

	if (in_window) {
		// =========================================================================
		// LAYER 1 (depth -0.18): 100% Pixel-Art Multi-Plane Scenic Diorama
		// =========================================================================
		comp_rgb = render_layer1_diorama(wuv_base, v_ts);

		// =========================================================================
		// LAYER 2 (depth -0.085): Dual Rainbow Holo + Pixel-Etched Foil + Pixel Stars
		// =========================================================================
		if (holo_tier >= 1) {
			vec2 wuv_l2 = wuv_base - v_ts * 0.085;
			vec2 px_l2 = floor(wuv_l2 * PIX_GRID) / PIX_GRID;

			// Dual counter-traveling diagonal rainbow beams (pixel-quantized shimmer!)
			float d1 = (px_l2.x * 1.75 + px_l2.y * 1.20) + dot(v_ts, vec2(3.2, 2.1)) + t * 0.44;
			float d2 = (px_l2.x * 1.35 - px_l2.y * 1.65) - dot(v_ts, vec2(2.7, -2.8)) - t * 0.32;
			vec3 rb1 = holo_rainbow(d1);
			vec3 rb2 = holo_rainbow(d2 + 0.38);
			float beam1 = pow(max(0.0, 1.0 - abs(fract(d1 * 0.90) - 0.5) * 2.7), 1.80);
			float beam2 = pow(max(0.0, 1.0 - abs(fract(d2 * 1.05) - 0.5) * 2.9), 2.00);

			// Crisp pixel-art etched diamond & starburst foil pattern!
			float etch = 0.0;
			if (holo_tier >= 2) {
				vec2 ec = (px_l2 - vec2(0.50, 0.52)) * vec2(1.0, 0.80);
				float radial = length(ec);
				float ang = atan(ec.y, ec.x);
				float rings = step(0.45, sin(radial * 92.0 - dot(v_ts, vec2(10.0, 8.0))));
				vec2 dg = mod(floor(wuv_l2 * PIX_GRID), 6.0);
				float criss = step(abs(dg.x - dg.y), 0.5) + step(abs(dg.x + dg.y - 5.0), 0.5);
				criss = clamp(criss, 0.0, 1.0);
				float burst = (holo_tier >= 3) ? step(0.55, sin(ang * 16.0 + dot(v_ts, vec2(5.0, -4.0)))) * 0.55 : 0.0;
				etch = (rings * 0.38 + criss * 0.55 + burst) * (0.36 + beam1 * 0.64);
			}

			vec3 foil_col = mix(rb1, rb2, 0.48);
			if (holo_tier == 3) {
				foil_col = mix(foil_col, vec3(1.0, 0.88, 0.36), 0.25);
			}
			float tier_w = (holo_tier == 1) ? 0.50 : ((holo_tier == 2) ? 0.72 : 0.86);
			float foil_mask = clamp(tier_w * (0.44 + tilt_amt * 0.56) * (0.34 + beam1 * 0.74 + beam2 * 0.58 + etch * 0.52), 0.0, 0.84);

			vec3 prismatic = comp_rgb * 0.42 + foil_col * (0.76 + comp_rgb * 0.22);
			comp_rgb = mix(comp_rgb, prismatic, foil_mask);

			// Crisp Pixel-Art 5x5 Cross-Star Sparkles twinkling behind hero!
			float g_str = (holo_tier == 1) ? 0.78 : ((holo_tier == 2) ? 1.15 : 1.52);
			float glit = pixel_sparkle(wuv_l2, v_ts, 78.0) + pixel_sparkle(wuv_l2 + 0.29, -v_ts, 110.0) * 0.72;
			comp_rgb += mix(vec3(1.0, 0.99, 0.92), foil_col, 0.30) * glit * g_str * (0.56 + tilt_amt * 0.64);
		}

		// Recessed 3D Shadowbox Inner-Wall Stepped Shadow!
		vec2 wall_uv = wuv_base - v_ts * 0.032;
		float edge_l = step(0.045, wall_uv.x) * 0.5 + step(0.090, wall_uv.x) * 0.5;
		float edge_r = step(0.045, 1.0 - wall_uv.x) * 0.5 + step(0.090, 1.0 - wall_uv.x) * 0.5;
		float edge_t = step(0.055, wall_uv.y) * 0.5 + step(0.110, wall_uv.y) * 0.5;
		float edge_b = step(0.045, 1.0 - wall_uv.y) * 0.5 + step(0.090, 1.0 - wall_uv.y) * 0.5;
		float box_ao = 0.68 + 0.32 * (edge_l * edge_r * edge_t * edge_b);
		comp_rgb *= box_ao;

		// =========================================================================
		// LAYER 3 (depth +0.055): Floating Crisp Nearest 32x32 Hero + Pixel Drop Shadow!
		// =========================================================================
		vec2 sh_uv = ((wuv_base - v_ts * 0.044) - vec2(0.542, 0.578)) / vec2(0.66, 0.88) + 0.5;
		if (sh_uv.x >= 0.0 && sh_uv.x <= 1.0 && sh_uv.y >= 0.0 && sh_uv.y <= 1.0) {
			float sh_a = texture(hero_tex, sh_uv).a;
			comp_rgb = mix(comp_rgb, comp_rgb * 0.42, sh_a * 0.55);
		}

		vec2 huv = ((wuv_base + v_ts * 0.058) - vec2(0.50, 0.515)) / vec2(0.66, 0.88) + 0.5;
		if (huv.x >= 0.0 && huv.x <= 1.0 && huv.y >= 0.0 && huv.y <= 1.0) {
			vec4 hero = texture(hero_tex, huv);
			float h_lum = dot(hero.rgb, vec3(0.299, 0.587, 0.114));
			float h_ink = smoothstep(0.18, 0.46, h_lum);
			float hero_spec = pow(max(0.0, 1.0 - abs(fract((huv.x + huv.y) * 0.78 - dot(v_ts, vec2(0.95, 0.75))) - 0.5) * 4.8), 3.2);
			vec3 hero_col = hero.rgb + mix(vec3(1.0, 0.98, 0.88), rarity_tint.rgb, 0.30) * hero_spec * 0.14 * h_ink * float(holo_tier >= 2);
			comp_rgb = mix(comp_rgb, hero_col, hero.a);
		}
	}

	// =========================================================================
	// LAYER 4 (depth 0.00): Cutout Stepped Pixel Metallic Frame & Fusion Pixel Text
	// =========================================================================
	vec4 frame = texture(frame_tex, uv);
	vec3 frame_rgb = frame.rgb;
	if (frame.a > 0.05 && holo_tier >= 1) {
		float lum = dot(frame_rgb, vec3(0.299, 0.587, 0.114));
		// Strong ink protection keeps dark #2b1812 Fusion Pixel typography razor-sharp!
		float ink_protect = smoothstep(0.26, 0.60, lum);
		float border_dist = max(abs(uv.x - 0.5), abs(uv.y - 0.5));
		float rim_zone = smoothstep(0.36, 0.495, border_dist);

		float fd = (uv.x * 1.50 + uv.y * 1.18) + dot(v_ts, vec2(2.6, 1.85)) + t * 0.34;
		vec3 f_holo = holo_rainbow(fd);
		float f_wave = pow(max(0.0, 1.0 - abs(fract(fd * 0.85) - 0.5) * 3.0), 2.0);
		float frame_str = (holo_tier == 1) ? 0.25 : ((holo_tier == 2) ? 0.40 : 0.56);
		frame_rgb = mix(
			frame_rgb,
			mix(frame_rgb, f_holo, 0.72),
			frame_str * (0.34 + rim_zone * 0.66) * (0.40 + f_wave * 0.60) * (0.46 + tilt_amt * 0.56) * ink_protect
		);
	}
	comp_rgb = mix(comp_rgb, frame_rgb, frame.a);

	// Physical 3D tilt directional shading
	vec3 n_norm = normalize(NORMAL);
	float ndl = clamp(dot(n_norm, normalize(vec3(0.35, 0.45, 0.82))), 0.0, 1.0);
	comp_rgb *= (0.86 + 0.18 * ndl);

	// =========================================================================
	// LAYER 5 (depth +0.13): Foreground Parallax Pixel Sparkles + Glass Sweep + Fresnel
	// =========================================================================
	vec2 uv_l5 = uv + v_ts * 0.135;
	if (holo_tier >= 1) {
		float fg_dust = pixel_sparkle(uv_l5, v_ts * 1.50, 92.0) + pixel_sparkle(uv_l5 + 0.19, -v_ts * 1.2, 128.0) * 0.55;
		vec3 fg_col = mix(vec3(1.0, 0.99, 0.92), rarity_tint.rgb, 0.34);
		float fg_str = (holo_tier == 1) ? 0.42 : ((holo_tier == 2) ? 0.78 : 1.18);
		comp_rgb += fg_col * fg_dust * fg_str * (0.48 + tilt_amt * 0.68);
	}

	// Crisp diagonal glass sweep highlight (ink-aware) + Prismatic Fresnel rim
	float comp_lum = dot(comp_rgb, vec3(0.299, 0.587, 0.114));
	float glass_ink_guard = mix(0.26, 1.0, smoothstep(0.22, 0.56, comp_lum));
	vec2 glare_p = vec2(0.5 - v_ts.x * 0.72, 0.5 - v_ts.y * 0.72);
	float g_spot = smoothstep(0.54, 0.0, length((uv - glare_p) * vec2(1.0, 1.45))) * (0.05 + tilt_amt * 0.13) * glass_ink_guard;
	float sweep = pow(max(0.0, 1.0 - abs(fract((uv.x * 0.85 + uv.y * 0.55) - dot(v_ts, vec2(1.08, 0.72)) + 0.5) - 0.5) * 4.8), 3.2) * (0.09 + tilt_amt * 0.18) * glass_ink_guard;

	float fresnel = pow(1.0 - clamp(dot(n_norm, v_world), 0.0, 1.0), 2.45);
	vec3 fres_col = mix(rarity_tint.rgb, holo_rainbow(dot(v_ts, vec2(1.8, 1.2)) + uv.x * 0.6), (holo_tier >= 2) ? 0.48 : 0.20);

	comp_rgb = mix(comp_rgb, vec3(1.0, 0.995, 0.95), clamp(g_spot + sweep, 0.0, 0.38));
	comp_rgb += fres_col * fresnel * (0.28 + float(holo_tier) * 0.16);

	ALBEDO = soft_shoulder(comp_rgb);
}
