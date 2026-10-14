shader_type canvas_item;

// Recolore un effet selon la clarté de chaque pixel, sur un dégradé de 4 couleurs
// (sombre → clair). Les effets du pack Shader Cylinder font tourner leur palette au fil
// de l'animation (cyan, violet, vert, orange…) : la clarté (canal le plus fort) ne
// dépend pas de la teinte, d'où des couleurs stables. Palettes : SpriteFx.RAMPS
// (feu = Rayon Ardent, glace = givre, lumière = protection / réapparition).

uniform vec4 dark : source_color = vec4(0.5, 0.06, 0.02, 1.0);
uniform vec4 mid : source_color = vec4(0.98, 0.38, 0.06, 1.0);
uniform vec4 light : source_color = vec4(1.0, 0.8, 0.22, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.98, 0.85, 1.0);
uniform float boost = 1.1;

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float v = clamp(max(t.r, max(t.g, t.b)) * boost, 0.0, 1.0);
	vec3 c;
	if (v < 0.4) {
		c = mix(dark.rgb, mid.rgb, v / 0.4);
	} else if (v < 0.75) {
		c = mix(mid.rgb, light.rgb, (v - 0.4) / 0.35);
	} else {
		c = mix(light.rgb, core.rgb, (v - 0.75) / 0.25);
	}
	COLOR = vec4(c, t.a * COLOR.a);
}
