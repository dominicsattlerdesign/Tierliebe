shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Malt ein Fell: Grundfarbe, Flecken, Abzeichen, dann die Bereiche darueber (siehe CoatPainter).

uniform sampler2D fur : hint_default_white, filter_linear;
uniform sampler2D merle : hint_default_black, filter_linear;       // drei Zeichnungen
uniform sampler2D marks : hint_default_black, filter_linear;       // Weiss, Kupfer, Rosa
uniform sampler2D areas_a : hint_default_black, filter_linear;     // Bereiche 0 bis 2
uniform sampler2D areas_b : hint_default_black, filter_linear;     // Bereiche 3 bis 5
uniform vec4 ground = vec4(1.0);
uniform vec4 spots = vec4(0.0);
uniform vec4 copper = vec4(0.0);
uniform vec4 white = vec4(0.0);
uniform vec4 pink = vec4(0.93, 0.70, 0.67, 1.0);
uniform vec3 layout = vec3(1.0, 0.0, 0.0);
uniform vec4 area_ground[6];
uniform vec4 area_spots[6];

void fragment() {
	float spot = dot(texture(merle, UV).rgb, layout);
	vec3 mark = texture(marks, UV).rgb;
	vec3 a = texture(areas_a, UV).rgb;
	vec3 b = texture(areas_b, UV).rgb;
	vec3 tint = mix(ground.rgb, spots.rgb, spot * spots.a);
	tint = mix(tint, copper.rgb, mark.g * copper.a);
	tint = mix(tint, white.rgb, mark.r * white.a);
	// Ruecken, Kopf, Brust, Beine, Gesicht, Pfoten: das Kleinere liegt ueber dem Groesseren
	float share[6] = {a.r, a.g, b.r, b.g, a.b, b.b};
	int which[6] = {0, 1, 3, 4, 2, 5};
	for (int i = 0; i < 6; i++) {
		vec4 own = area_ground[which[i]];
		vec4 dots = area_spots[which[i]];
		tint = mix(tint, mix(own.rgb, dots.rgb, spot * dots.a), share[i] * own.a);
	}
	// Ohrmuschel und Ballen: rosa, auf dunklem Fell gedaempft
	tint = mix(tint, mix(tint, pink.rgb, 0.45 + 0.55 * max(tint.r, tint.g)), mark.b);
	COLOR = vec4(texture(fur, UV).rgb * tint, 1.0);
}
