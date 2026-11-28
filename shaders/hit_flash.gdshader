shader_type canvas_item;

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.99, 0.94, 1.0);
uniform float freeze_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	vec3 col = mix(tex.rgb, vec3(0.55, 0.92, 1.0), freeze_amount * 0.45);
	col = mix(col, flash_color.rgb, flash_amount);
	COLOR = vec4(col, tex.a);
}
