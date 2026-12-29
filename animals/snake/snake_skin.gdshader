shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Schlangenhaut: Grundfarbe, darauf eins von fuenf Mustern, dazu das Relief der Schuppen (siehe SnakeLook).

uniform sampler2D skin : hint_default_white, filter_linear_mipmap;        // Schatten, Helligkeit der Schuppe, dunkle Linien
uniform sampler2D relief : hint_normal, filter_linear_mipmap;
uniform sampler2D pattern_a : hint_default_black, filter_linear_mipmap;   // Streifen, Flecken, natuerlich
uniform sampler2D pattern_b : hint_default_black, filter_linear_mipmap;   // Ruecken, heller Saum, Baeckchen
uniform vec3 ground : source_color = vec3(0.55, 0.75, 0.35);
uniform vec3 marks : source_color = vec3(0.25, 0.42, 0.20);
uniform vec3 belly : source_color = vec3(0.95, 0.92, 0.75);
uniform vec3 seam : source_color = vec3(0.90, 0.92, 0.65);
uniform vec3 blush : source_color = vec3(0.98, 0.52, 0.44);
uniform vec3 which = vec3(0.0);                                           // welches aus pattern_a
uniform float back = 0.0;                                                 // Ruecken gegen Bauch
uniform float gloss : hint_range(0.0, 1.0) = 0.5;
// Truebe Haut, wenn das Terrarium lange nicht sauber war.
uniform float dull : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 s = texture(skin, UV).rgb;
	vec3 b = texture(pattern_b, UV).rgb;
	vec3 tint = mix(ground, belly, UV2.x);
	tint = mix(tint, seam, b.g * which.z * 0.75);
	tint = mix(tint, marks, clamp(dot(texture(pattern_a, UV).rgb, which) + b.r * back, 0.0, 1.0));
	tint *= s.g * 2.0;
	tint = mix(tint, blush, b.b * 0.42);
	tint = mix(tint, vec3(0.030, 0.014, 0.012), s.b);
	tint = mix(tint, vec3(dot(tint, vec3(0.34))) * vec3(0.95, 0.86, 0.72), dull * 0.45);
	ALBEDO = tint;
	AO = s.r;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(0.62, 0.34, gloss) + 0.25 * dull;
	SPECULAR = 0.5;
	RIM = 0.22;
	RIM_TINT = 0.7;
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9;
}
