shader_type canvas_item;

uniform float fill_ratio : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	if (length(uv) > 1.0) {
		discard;
	}
	if (UV.y < (1.0 - fill_ratio)) {
		discard;
	}
	COLOR = vec4(0.8, 0.133, 0.0, 1.0);
}
