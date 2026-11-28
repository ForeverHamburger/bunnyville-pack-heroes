shader_type canvas_item;

// Metallic Foil Booster Pack Shader with real-time 3D glare and jagged tear seam glow.

uniform vec2 tilt = vec2(0.0, 0.0);
uniform float tear_progress : hint_range(0.0, 1.0) = 0.0;
uniform float seam_y : hint_range(0.05, 0.35) = 0.16;
uniform vec4 seam_glow : source_color = vec4(1.0, 0.94, 0.65, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	if (tex.a < 0.05) {
		discard;
	}

	// Metallic diagonal wrapper sheen responding to pointer tilt
	float sheen_pos = (UV.x * 0.9 + UV.y * 0.5) - (tilt.x * 0.35 + tilt.y * 0.2) - sin(TIME * 1.4) * 0.08;
	float sheen = pow(max(0.0, 1.0 - abs(fract(sheen_pos + 0.5) - 0.5) * 4.2), 2.4);

	// Subtle crimped-foil vertical highlight near top & bottom edges
	float crimp = smoothstep(0.14, 0.02, UV.y) + smoothstep(0.86, 0.98, UV.y);
	float crimp_shine = crimp * (0.14 + 0.12 * sin(UV.x * 70.0 + tilt.x * 6.0));

	// Glowing energy leaking out of the torn seam as tear_progress advances!
	float jagged = sin(UV.x * 68.0) * 0.008;
	float dist_to_seam = abs(UV.y - (seam_y + jagged));
	float torn_mask = step(UV.x, tear_progress);
	float leak = torn_mask * smoothstep(0.045, 0.0, dist_to_seam) * (0.65 + tear_progress * 0.6);

	vec3 rgb = tex.rgb;
	rgb += vec3(1.0, 0.99, 0.92) * (sheen * 0.28 + crimp_shine);
	rgb += seam_glow.rgb * leak;

	COLOR = vec4(rgb, tex.a);
}
