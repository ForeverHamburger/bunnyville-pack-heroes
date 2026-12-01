shader_type canvas_item;
render_mode blend_add;

uniform vec4 glow_color : source_color = vec4(0.969, 0.663, 0.294, 0.42);
uniform float pulse_speed : hint_range(0.0, 10.0) = 3.2;
uniform float pulse_amp : hint_range(0.0, 0.35) = 0.09;
uniform float steps : hint_range(3.0, 12.0) = 5.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float dist = length(p);
	float pulse = 1.0 + sin(TIME * pulse_speed) * pulse_amp + cos(TIME * pulse_speed * 2.3) * (pulse_amp * 0.4);
	float falloff = clamp(1.0 - dist / pulse, 0.0, 1.0);
	// Softly stepped radial falloff that blends Eastward glow with crisp pixel feel
	float stepped = mix(falloff * falloff, floor(falloff * steps) / steps, 0.38);
	COLOR = vec4(glow_color.rgb, stepped * glow_color.a);
}
