shader_type spatial;
// Luftblase: heller Rand, klare Mitte, ein Glanzpunkt. Farbe je Blase; ihr Alpha ist, wie gefuellt sie wirkt.
render_mode unshaded, depth_draw_never, shadows_disabled;

void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float spark = smoothstep(0.93, 0.98, dot(NORMAL, normalize(vec3(-0.45, 0.6, 0.66))));
	ALBEDO = mix(COLOR.rgb, vec3(1.0), spark);
	ALPHA = clamp(0.06 + COLOR.a * 0.35 + (0.62 + COLOR.a * 0.5) * rim * rim + spark * 0.9, 0.0, 0.95);
}
