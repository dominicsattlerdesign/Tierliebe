shader_type spatial;
// Wasserpflanzen: wiegen sich, je hoeher, desto weiter, und weichen dem Fisch aus.
render_mode cull_disabled, diffuse_burley;

uniform vec3 calm = vec3(0.8, 0.8, 0.78);
/// Ort des Fischs in der Welt und wie weit seine Welle reicht (0 = kein Fisch).
uniform vec4 fish = vec4(0.0);
uniform float speed = 1.1;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	float high = clamp(VERTEX.y, 0.0, 3.0);
	float bend = high * high * 0.028;
	float phase = root.x * 9.0 + root.z * 7.0 + VERTEX.x * 1.5;
	vec2 sway = vec2(sin(TIME * speed + phase - high * 0.8), cos(TIME * speed * 0.8 + phase * 1.3 - high * 0.6)) * bend;
	sway += vec2(sin(TIME * 2.3 + phase * 3.0 + high * 2.0)) * bend * 0.12;
	if (fish.w > 0.0) {
		vec3 away = at - fish.xyz;
		float near = 1.0 - smoothstep(0.0, fish.w, length(away));
		vec2 side = (inverse(mat3(MODEL_MATRIX)) * vec3(away.x, 0.0, away.z)).xz;
		sway += normalize(side + vec2(0.001)) * near * 0.45 * min(high, 1.0);
	}
	VERTEX.xz += sway;
}

void fragment() {
	ALBEDO = COLOR.rgb * calm;
	ROUGHNESS = 0.55;
	SPECULAR = 0.3;
	BACKLIGHT = COLOR.rgb * 0.35;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
