shader_type spatial;
// Wiese: Farbe aus dem Ort in der Welt, dazu der kleine Huegel. Dieselbe Formel wie Garden.height_at().
render_mode diffuse_burley;

uniform vec3 light_green : source_color = vec3(0.60, 0.79, 0.39);
uniform vec3 deep_green : source_color = vec3(0.43, 0.67, 0.33);
uniform vec3 sunny : source_color = vec3(0.76, 0.84, 0.45);
uniform sampler2D structure : source_color, repeat_enable, filter_linear_mipmap;
/// Mitte in der Welt (x, z), Radius, Hoehe.
uniform vec4 hill = vec4(0.0, 0.0, 1.0, 0.0);
uniform float calm = 0.80;

varying vec2 ground;

float rise(vec2 at) {
	float d = min(distance(at, hill.xy) / hill.z, 1.0);
	float k = 1.0 - d * d;
	return hill.w * k * k;
}

float lump(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.9, 78.2)), dot(i + vec2(1.0, 0.0), vec2(12.9, 78.2)), dot(i + vec2(0.0, 1.0), vec2(12.9, 78.2)), dot(i + vec2(1.0), vec2(12.9, 78.2)))) * 437.58);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ground = at.xz;
	float up = rise(ground);
	VERTEX.y += up;
	NORMAL = normalize(vec3(rise(ground - vec2(0.05, 0.0)) - rise(ground + vec2(0.05, 0.0)), 0.1, rise(ground - vec2(0.0, 0.05)) - rise(ground + vec2(0.0, 0.05))));
}

void fragment() {
	float wide = lump(ground * 0.32);
	float close = lump(ground * 1.9);
	vec3 color = mix(deep_green, light_green, smoothstep(0.15, 0.85, wide * 0.65 + close * 0.35));
	color = mix(color, sunny, smoothstep(0.55, 1.0, lump(ground * 0.21 + 7.3)) * 0.5);
	ALBEDO = color * mix(0.88, 1.08, texture(structure, ground * 0.9).g) * calm;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
