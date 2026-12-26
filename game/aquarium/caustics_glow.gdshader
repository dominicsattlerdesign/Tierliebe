shader_type spatial;
// Lichtnetz auf dem Ruecken des Fischs, als zweiter Durchgang ueber sein Material gelegt.
render_mode blend_add, unshaded, depth_draw_never, shadows_disabled;
uniform sampler2D caustics : filter_linear_mipmap, repeat_enable;
uniform vec3 light : source_color = vec3(1.0, 0.9, 0.7);
uniform float shimmer = 0.4;
uniform float zoom = 0.9;
varying vec3 at;
varying float top;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	top = clamp((MODEL_NORMAL_MATRIX * NORMAL).y, 0.0, 1.0);
}

void fragment() {
	float net = min(texture(caustics, at.xz * zoom + vec2(TIME * 0.018, TIME * 0.011)).r, texture(caustics, at.xz * zoom * 0.8 - vec2(TIME * 0.014, -TIME * 0.016)).g);
	ALBEDO = light * net * shimmer * top;
}
