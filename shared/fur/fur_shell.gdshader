shader_type spatial;
// Eine Fellschicht ("Shell"). FurShells haengt mehrere davon per next_pass uebereinander.
// Erwartet vom Modell (siehe docs/ARCHITEKTUR.md):
//   UV      Texturkoordinaten            UV2     Fellrichtung im Tangentenraum
//   CUSTOM0 xyz = Ruheposition, w = Felllaenge   (aus TEXCOORD_2/3 des GLB)
render_mode cull_back, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;

uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D orm_texture : hint_default_white, filter_linear_mipmap;
uniform sampler3D strands : filter_linear_mipmap, repeat_enable;

uniform float layer = 0.5;            // 0 = Haut, 1 = Fellspitze
uniform float length_scale = 1.0;
uniform float comb_strength = 0.9;
uniform float gravity = 0.25;
uniform float strand_scale = 27.0;    // Kacheln pro Meter, feine Haare
uniform float clump_scale = 3.1;      // Kacheln pro Meter, Fellbueschel
uniform float root_shade = 0.50;
uniform vec3 tip_tint : source_color = vec3(1.0);

varying vec3 rest_pos;
varying float fur_len;

// Raum verdrehen, damit die Kachelung des Volumens nicht sichtbar wird
const mat3 TWIST = mat3(vec3(0.36, 0.48, -0.80), vec3(-0.80, 0.60, 0.0), vec3(0.48, 0.64, 0.60));

void vertex() {
	rest_pos = CUSTOM0.xyz;
	fur_len = CUSTOM0.w * length_scale;
	vec3 comb = TANGENT * UV2.x + BINORMAL * UV2.y;
	vec3 down = (inverse(MODEL_MATRIX) * vec4(0.0, -1.0, 0.0, 0.0)).xyz;
	vec3 dir = normalize(NORMAL + comb * comb_strength * layer + down * gravity * layer * layer);
	if (IN_SHADOW_PASS) {
		// Den Schatten wirft allein das Grundmesh; das spart die teuren Schichten im Schattenpass
		fur_len = 0.0;
	}
	VERTEX += dir * fur_len * layer;
}

void fragment() {
	if (fur_len < 0.0015) {
		discard;
	}
	vec3 base = texture(albedo_texture, UV).rgb * albedo_color.rgb;
	if (max(base.r, base.g) < 0.22) {
		// Aufgemalte dunkle Linien (Mund, Nasenrand) nicht mit Fell verdecken
		discard;
	}
	vec3 p = TWIST * rest_pos;
	vec2 clump = texture(strands, p * clump_scale).rg;
	vec2 hair = texture(strands, p.zxy * strand_scale).rg;
	// Buschige Silhouette: Bueschelmitten sind lang, Raender kurz; jeder Halm variiert
	vec2 lock = texture(strands, p.yzx * strand_scale * 0.37).rg;
	float reach = mix(0.55, 1.0, smoothstep(0.15, 0.75, clump.r)) * mix(0.55, 1.0, smoothstep(0.2, 0.7, lock.r)) * mix(0.75, 1.0, hair.g);
	float h = layer / max(reach, 0.05);
	float taper = mix(0.22, 0.86, pow(clamp(h, 0.0, 1.0), 1.3));
	// Deckung pro Pixel statt pro Halm: aus der Ferne ruhig, aus der Naehe scharf
	float edge = hair.r - taper;
	ALPHA = clamp(edge / max(fwidth(hair.r), 0.02) + 0.5, 0.0, 1.0) * step(h, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(albedo_texture, 0));

	float ao = texture(orm_texture, UV).r;
	float shade = mix(root_shade, 1.0, smoothstep(0.0, 0.9, mix(layer, h, 0.6)))
			* mix(0.96, 1.04, hair.g) * mix(0.90, 1.05, lock.r);
	ALBEDO = mix(base, base * tip_tint, layer) * shade;
	AO = mix(ao, 1.0, layer * 0.5);
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	BACKLIGHT = vec3(0.22, 0.20, 0.18) * layer;
}
