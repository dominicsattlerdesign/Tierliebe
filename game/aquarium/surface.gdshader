shader_type spatial;
// Wasseroberflaeche: kleine Wellen, Lichtreflexe und Ringe, wo etwas hineinfaellt.
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_schlick_ggx;
uniform sampler2D caustics : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.45, 0.78, 0.85);
uniform vec3 light : source_color = vec3(1.0, 0.97, 0.88);
/// Ringe: Ort (x, z) und seit wann (Sekunden)
uniform vec3 ring_a = vec3(0.0, 0.0, 99.0);
uniform vec3 ring_b = vec3(0.0, 0.0, 99.0);
varying vec3 at;

float ring(vec3 r, vec2 p) {
	float d = distance(p, r.xy);
	float front = r.z * 1.3;
	return sin((d - front) * 9.0) * exp(-abs(d - front) * 2.2) * exp(-r.z * 1.4) * step(d, front + 0.6);
}

float height(vec2 p) {
	float h = sin(p.x * 2.1 + TIME * 1.3) * 0.5 + sin(p.y * 2.9 - TIME * 1.1) * 0.35 + sin((p.x + p.y) * 4.3 + TIME * 1.9) * 0.18;
	return h * 0.022 + (ring(ring_a, p) + ring(ring_b, p)) * 0.07;
}

void vertex() {
	at = VERTEX;
	VERTEX.y += height(at.xz);
}

void fragment() {
	vec2 e = vec2(0.03, 0.0);
	float h = height(at.xz);
	vec3 n = normalize(vec3(h - height(at.xz + e.xy), 0.03, h - height(at.xz + e.yx)));
	n = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	NORMAL = FRONT_FACING ? n : -n;
	float net = min(texture(caustics, at.xz * 0.21 + vec2(TIME * 0.02, 0.0)).g, texture(caustics, at.xz * 0.17 - vec2(0.0, TIME * 0.017)).r);
	float grazing = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = mix(tint, vec3(1.0), 0.35 * grazing);
	EMISSION = light * net * 0.28;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	ALPHA = clamp(0.13 + 0.45 * grazing + 0.35 * net, 0.0, 0.85);
}
