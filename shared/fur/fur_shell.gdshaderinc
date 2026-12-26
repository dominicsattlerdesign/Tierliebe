// Eine Fellschicht ("Shell"). FurShells haengt mehrere davon per next_pass uebereinander.
// Erwartet vom Modell (siehe docs/ARCHITEKTUR.md):
//   UV      Texturkoordinaten            UV2     Fellrichtung im Tangentenraum
//   CUSTOM0 xyz = Ruheposition, w = Felllaenge   (aus TEXCOORD_2/3 des GLB)
// Eingebunden von fur_shell.gdshader (Licht je Pixel) und fur_shell_fast.gdshader (Licht je Eckpunkt, fuer Handys).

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
uniform float coarse = 0.0;           // 1 = dickere Haare fuer wenige Schichten
uniform float root_shade = 0.50;
uniform vec3 tip_tint : source_color = vec3(1.0);

// Bewegung, geschrieben von FurMotion; ohne sie bleibt alles 0 und das Fell steht still.
// Messpunkte: Ort in der Ruhepose (Godot-Achsen) und Reichweite; dazu die Neigung in Weltachsen.
instance uniform vec4 sway_point_0 = vec4(0.0);
instance uniform vec4 sway_point_1 = vec4(0.0);
instance uniform vec4 sway_point_2 = vec4(0.0);
instance uniform vec4 sway_point_3 = vec4(0.0);
instance uniform vec4 sway_point_4 = vec4(0.0);
instance uniform vec4 sway_point_5 = vec4(0.0);
instance uniform vec3 sway_0 = vec3(0.0);
instance uniform vec3 sway_1 = vec3(0.0);
instance uniform vec3 sway_2 = vec3(0.0);
instance uniform vec3 sway_3 = vec3(0.0);
instance uniform vec3 sway_4 = vec3(0.0);
instance uniform vec3 sway_5 = vec3(0.0);
// Gestraeubtes Fell, 0 bis 1, geschrieben von MoodLayer: laenger und aufgestellt
instance uniform float bristle = 0.0;
instance uniform vec4 sway_wind = vec4(0.0);   // xyz = Wind, w = Zeit

varying vec3 rest_pos;
varying float fur_len;

// Raum verdrehen, damit die Kachelung des Volumens nicht sichtbar wird
const mat3 TWIST = mat3(vec3(0.36, 0.48, -0.80), vec3(-0.80, 0.60, 0.0), vec3(0.48, 0.64, 0.60));

vec4 sway_part(vec3 p, vec4 point, vec3 bend) {
	vec3 d = (p - point.xyz) / max(point.w, 0.001);
	float weight = point.w > 0.0 ? exp(-dot(d, d)) + 0.0001 : 0.0;
	return vec4(bend, 1.0) * weight;
}

// Neigung des Fells an dieser Stelle, Weltachsen
vec3 sway_at(vec3 p) {
	vec4 sum = sway_part(p, sway_point_0, sway_0) + sway_part(p, sway_point_1, sway_1)
			+ sway_part(p, sway_point_2, sway_2) + sway_part(p, sway_point_3, sway_3)
			+ sway_part(p, sway_point_4, sway_4) + sway_part(p, sway_point_5, sway_5);
	vec3 bend = sum.xyz / max(sum.w, 0.00001);
	// Wellen, die mit dem Wind durchs Fell laufen, damit nicht alle Haare gleich schwingen
	float t = sway_wind.w;
	float wave = sin(dot(p, vec3(17.0, 9.0, 13.0)) - t * 4.1) + 0.6 * sin(dot(p, vec3(-11.0, 23.0, 19.0)) - t * 6.7);
	return bend * (1.0 + 0.10 * wave) + sway_wind.xyz * 0.45 * wave;
}

void vertex() {
	rest_pos = CUSTOM0.xyz;
	// Je weniger Schichten, desto kuerzer langes Fell, sonst sieht man am Umriss die Stufen
	fur_len = CUSTOM0.w * length_scale;
	fur_len *= 1.0 - 0.28 * coarse * smoothstep(0.015, 0.05, fur_len);
	fur_len *= 1.0 + 0.45 * bristle * smoothstep(0.010, 0.045, fur_len);
	vec3 comb = (TANGENT * UV2.x + BINORMAL * UV2.y) * (1.0 - 0.65 * bristle);
	vec3 down = normalize((vec4(0.0, -1.0, 0.0, 0.0) * MODEL_MATRIX).xyz);
	vec3 dir = normalize(NORMAL + comb * comb_strength * (1.0 - 0.25 * coarse) * layer + down * gravity * layer * layer);
	// Nur langes Fell ist weich genug zum Schwingen, und die Spitzen mehr als die Wurzeln
	float soft = smoothstep(0.006, 0.035, fur_len) * layer * layer;
	if (soft > 0.0) {
		vec3 bend = (vec4(sway_at(vec3(CUSTOM0.x, CUSTOM0.z, -CUSTOM0.y)), 0.0) * MODEL_MATRIX).xyz;
		bend /= 1.0 + 0.45 * length(bend);
		// Was in die Haut zeigt, gleitet stattdessen an ihr entlang
		bend -= NORMAL * min(dot(bend, NORMAL), 0.0);
		dir += bend * soft;
	}
	dir = normalize(dir + NORMAL * max(0.35 - dot(dir, NORMAL), 0.0));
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
	float scale = strand_scale * mix(1.0, 0.66, coarse);
	vec2 hair = texture(strands, p.zxy * scale).rg;
	// Buschige Silhouette: Bueschelmitten sind lang, Raender kurz; jeder Halm variiert
	vec2 lock = texture(strands, p.yzx * scale * 0.37).rg;
	float reach = mix(0.55, 1.0, smoothstep(0.15, 0.75, clump.r)) * mix(0.55, 1.0, smoothstep(0.2, 0.7, lock.r)) * mix(0.75, 1.0, hair.g);
	float h = layer / max(reach, 0.05);
	float taper = mix(mix(0.22, 0.12, coarse), mix(0.86, 0.74, coarse), pow(clamp(h, 0.0, 1.0), 1.3));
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
