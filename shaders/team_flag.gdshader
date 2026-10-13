shader_type canvas_item;

// Nexus (Stone Castle) : recolore le drapeau rouge d'origine à la couleur de l'équipe.
// Le drapeau n'utilise que deux rouges (clair 255,0,68 et ombre 162,38,51) : on garde
// leur intensité pour conserver l'ombrage.
uniform vec4 team_color : source_color = vec4(1.0, 0.4, 0.35, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a > 0.0 && tex.r > 0.5 && tex.g < 0.25 && tex.b < 0.35) {
		COLOR.rgb = team_color.rgb * tex.r;
	}
}
