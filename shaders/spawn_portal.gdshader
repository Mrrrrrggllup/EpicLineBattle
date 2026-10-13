shader_type canvas_item;

// Portail d'apparition des monstres (point de spawn de chaque ligne). Dessiné en
// "pixel art" : l'image est calculée sur une grille de RES pixels puis agrandie, pour
// coller au grain des sprites (16 px ×3). Cadre de pierre ovale + vortex qui tourne ;
// `pulse` (0..1) l'illumine à chaque monstre qui sort.
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color_a : source_color = vec4(0.38, 0.12, 0.62, 1.0);
uniform vec4 color_b : source_color = vec4(0.85, 0.3, 0.75, 1.0);
const vec2 RES = vec2(20.0, 32.0);

void fragment() {
	vec2 uv = (floor(UV * RES) + 0.5) / RES;  // pixellisation
	vec2 p = (uv - 0.5) * 2.0;                 // -1..1 (ovale : le rectangle est plus haut que large)
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float angle = atan(p.y, p.x);
	if (r > 0.8) {
		// Cadre de pierre : blocs alternés clairs / sombres
		float block = step(0.5, fract(angle / 6.2831 * 10.0));
		COLOR = vec4(mix(vec3(0.28, 0.27, 0.32), vec3(0.42, 0.41, 0.47), block), 1.0);
	} else {
		float swirl = sin(angle * 3.0 + r * 9.0 - TIME * 3.5);
		vec3 col = mix(color_a.rgb, color_b.rgb, 0.5 + 0.5 * swirl);
		col *= 0.45 + 0.9 * (1.0 - r);            // cœur lumineux
		col += pulse * vec3(0.9, 0.7, 1.0) * (1.0 - r * 0.6);
		COLOR = vec4(col, 1.0);
	}
}
