shader_type spatial;
// Lichtkegel der Waermelampe: oben hell, nach unten und zum Rand hin weich auslaufend.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 glow : source_color = vec4(0.4, 0.25, 0.1, 1.0);

void fragment() {
	float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float down = clamp(UV.y * 2.0, 0.0, 1.0);
	ALBEDO = glow.rgb * smoothstep(0.0, 0.9, rim) * mix(1.0, 0.45, down);
}
