shader_type spatial;
// Das Wasser selbst. Rueckwaende (back = 1) geben Tiefe hinter dem Fisch, die Vorderseite nur einen Hauch Farbe,
// dazu Truebung bei schlechter Wasserqualitaet und Algen auf der Scheibe.
render_mode unshaded, depth_draw_never, shadows_disabled, cull_back;
uniform sampler2D caustics : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.42, 0.76, 0.84);
uniform vec3 deep : source_color = vec3(0.16, 0.45, 0.58);
uniform float strength = 0.1;
uniform float back = 0.0;
uniform float tall = 2.7;
/// 0 = klar
uniform float murk = 0.0;
uniform float algae = 0.0;
varying vec3 at;
varying vec3 side;

void vertex() {
	at = VERTEX;
	side = NORMAL;
}

void fragment() {
	float h = clamp(at.y / tall, 0.0, 1.0);
	vec3 color = mix(deep, tint, h);
	float alpha = strength * mix(1.15, 0.85, h);
	color = mix(color, vec3(0.55, 0.60, 0.33), murk * 0.75);
	alpha += murk * mix(0.32, 0.22, back);
	if (back < 0.5 && abs(side.y) < 0.5) {
		vec2 uv = abs(side.x) > 0.5 ? at.zy : at.xy;
		float blot = texture(caustics, uv * 0.09).b * 0.5 + texture(caustics, uv * 0.031 + 0.4).g * 0.7;
		float film = algae * smoothstep(0.25, 0.75, blot + algae * 0.45 + 0.25 * (1.0 - h));
		color = mix(color, vec3(0.36, 0.52, 0.22), film);
		alpha = mix(alpha, 0.62, film);
	}
	if (back < 0.5) {
		// Glas: helle Kanten und ein schraeger Glanzstreifen
		float edge = 1.0 - smoothstep(0.004, 0.012, min(UV.x, 1.0 - UV.x));
		float slant = UV.x + UV.y * 0.28;
		float gleam = smoothstep(0.10, 0.13, slant) * (1.0 - smoothstep(0.21, 0.24, slant)) + 0.6 * smoothstep(0.26, 0.27, slant) * (1.0 - smoothstep(0.29, 0.30, slant));
		float shine = max(edge * 0.45, gleam * 0.10 * smoothstep(0.1, 0.9, UV.y));
		color = mix(color, vec3(1.0), shine / max(shine + alpha, 0.001));
		alpha += shine;
	}
	ALBEDO = color;
	ALPHA = clamp(alpha, 0.0, 0.9);
}
