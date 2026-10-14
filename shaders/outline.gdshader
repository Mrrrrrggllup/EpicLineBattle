shader_type canvas_item;

// Silhouette unie (garde seulement l'alpha du sprite). HeroVisual en place 4 copies
// décalées d'1 texel derrière le héros : contour à la couleur de l'équipe, pour le
// repérer au milieu des monstres. (Un contour calculé en lisant les texels voisins ne
// fonctionne pas sur les images découpées des planches avec le rendu Compatibilité.)

uniform vec4 outline_color : source_color = vec4(0.35, 0.65, 1.0, 1.0);

void fragment() {
	float a = texture(TEXTURE, UV).a;
	COLOR = vec4(outline_color.rgb, outline_color.a * a * COLOR.a);
}
