shader_type canvas_item;

// Sphère de la barre de sorts (Foozle UI) : la texture du disque n'est visible que
// jusqu'au niveau de remplissage (depuis le bas), avec un petit reflet.
uniform float fill_ratio : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	if (UV.y < 1.0 - fill_ratio) {
		discard;
	}
	float highlight = smoothstep(0.2, 0.0, length(UV - vec2(0.33, 0.3)));
	COLOR.rgb += highlight * 0.25;
}
