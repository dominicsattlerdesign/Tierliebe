shader_type spatial;
// Bodengrund: Steinchen oder Sand aus einer Kachel, darueber das tanzende Lichtnetz.
uniform sampler2D stones : filter_linear_mipmap_anisotropic, repeat_enable;
// Dieselbe Kachel ungefiltert: Welche Farbe ein Steinchen hat, darf sich am Rand nicht mischen
uniform sampler2D picks : filter_nearest_mipmap, repeat_enable;
uniform sampler2D caustics : filter_linear_mipmap, repeat_enable;
uniform vec3 tone_a : source_color = vec3(1.0);
uniform vec3 tone_b : source_color = vec3(1.0);
uniform vec3 tone_c : source_color = vec3(1.0);
uniform vec3 tone_d : source_color = vec3(1.0);
uniform float sand = 0.0;
uniform vec3 light : source_color = vec3(1.0, 0.95, 0.8);
uniform float shimmer = 0.5;
/// 0 = sauber, 1 = voller Mulm
uniform float dirt = 0.0;

varying vec3 at;
varying vec3 up;

void vertex() {
	at = VERTEX;
	up = NORMAL;
}

void fragment() {
	vec2 uv = abs(up.y) > 0.5 ? at.xz : abs(up.x) > 0.5 ? at.zy : at.xy;
	vec3 s = texture(stones, uv * 0.42).rgb;
	s.r = texture(picks, uv * 0.42, -1.0).r;
	vec3 stone = s.r < 0.25 ? tone_a : s.r < 0.5 ? tone_b : s.r < 0.75 ? tone_c : tone_d;
	stone *= mix(0.42, 1.0, s.b) * mix(0.32, 1.12, s.g);
	float grain = texture(stones, uv * 3.1).r;
	float ripple = 0.5 + 0.5 * sin(at.z * 7.0 + sin(at.x * 1.7) * 1.6 + at.x * 0.6);
	vec3 fine = mix(tone_a, tone_b, grain * 0.6) * mix(0.93, 1.03, ripple * step(0.5, abs(up.y)));
	vec3 color = mix(stone, fine, sand);
	float mulm = dirt * smoothstep(0.35, 0.8, texture(stones, uv * 0.09 + 0.3).g + 0.3 * dirt);
	color = mix(color, color * vec3(0.55, 0.58, 0.36), mulm);
	ALBEDO = color * 0.66;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	if (up.y > 0.5) {
		float net = min(texture(caustics, at.xz * 0.16 + vec2(TIME * 0.018, TIME * 0.011)).r, texture(caustics, at.xz * 0.13 - vec2(TIME * 0.014, -TIME * 0.016)).g);
		EMISSION = light * color * net * shimmer;
	}
}
