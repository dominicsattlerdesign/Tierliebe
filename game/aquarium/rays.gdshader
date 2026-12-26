shader_type spatial;
// Weiche Lichtstrahlen, die von der Oberflaeche herabfallen.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 light : source_color = vec3(1.0, 0.95, 0.8);
uniform float strength = 0.10;

void fragment() {
	float x = UV.x * 9.0;
	float beams = 0.5 + 0.5 * sin(x + TIME * 0.23) * sin(x * 0.47 - TIME * 0.17 + 1.0);
	beams *= 0.6 + 0.4 * sin(x * 2.3 + TIME * 0.4);
	float soft = smoothstep(0.0, 0.18, UV.x) * (1.0 - smoothstep(0.82, 1.0, UV.x));
	ALBEDO = light * beams * soft * pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.5) * strength;
}
