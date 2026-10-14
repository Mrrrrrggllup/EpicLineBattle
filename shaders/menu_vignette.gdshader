shader_type canvas_item;

// Vignettage du fond animé du menu principal : bords et haut de l'écran assombris
// (lisibilité du titre et du panneau).

uniform float strength : hint_range(0.0, 1.0) = 0.8;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float edge = smoothstep(0.32, 0.78, length(uv * vec2(1.0, 0.8)));
	float top = smoothstep(0.32, 0.0, UV.y) * 0.55;  // bandeau sombre sous le titre
	COLOR = vec4(0.0, 0.0, 0.0, clamp(max(edge, top) * strength, 0.0, 1.0));
}
