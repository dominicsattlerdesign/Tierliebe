shader_type spatial;
// Schleierflossen: durchscheinend, von beiden Seiten sichtbar, die Raender wehen nach.
// UV2 = (Schwung zur Spitze hin, Takt entlang der Wurzel); die grossen Bewegungen machen die Knochen.
render_mode cull_disabled, depth_prepass_alpha, diffuse_burley;

uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float amount = 0.020;
uniform float speed = 3.4;
uniform vec3 glow : source_color = vec3(1.0, 0.52, 0.2);

void vertex() {
	float beat = TIME * speed - UV2.x * 3.6 + UV2.y * 5.5;
	float sway = sin(beat) + 0.45 * sin(beat * 1.7 + 1.3);
	VERTEX += NORMAL * sway * amount * UV2.x;
}

void fragment() {
	vec4 color = texture(albedo, UV);
	ALBEDO = color.rgb;
	ALPHA = color.a;
	ROUGHNESS = 0.38;
	SPECULAR = 0.45;
	// Licht scheint durch die duenne Haut
	BACKLIGHT = glow * 0.55;
	EMISSION = color.rgb * 0.05;
}
