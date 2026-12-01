shader_type canvas_item;
render_mode blend_add;

uniform vec4 ray_color : source_color = vec4(0.659, 0.961, 1.0, 0.16);
uniform float tilt : hint_range(-1.5, 1.5) = 0.55;
uniform float speed : hint_range(0.0, 3.0) = 0.65;

void fragment() {
	// Diagonal volumetric beam with gentle breathing pulse
	float d = UV.x - (1.0 - UV.y) * tilt;
	float beam1 = exp(-pow((d - 0.32) * 5.2, 2.0));
	float beam2 = exp(-pow((d - 0.64) * 7.0, 2.0)) * 0.65;
	float vertical_fade = smoothstep(0.0, 0.15, UV.y) * smoothstep(1.0, 0.12, UV.y);
	float pulse = 0.84 + 0.16 * sin(TIME * speed + d * 4.0);
	float alpha = (beam1 + beam2) * vertical_fade * pulse * ray_color.a;
	COLOR = vec4(ray_color.rgb, alpha);
}
