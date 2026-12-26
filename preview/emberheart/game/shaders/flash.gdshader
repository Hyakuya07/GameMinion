shader_type canvas_item;
// Turns a sprite solid white for an impact frame.
uniform float amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), amount);
}
