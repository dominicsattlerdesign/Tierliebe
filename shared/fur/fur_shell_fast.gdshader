shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx, alpha_to_coverage, vertex_lighting;
// Wie fur_shell, aber das Licht wird je Eckpunkt statt je Pixel und Schicht gerechnet.
#include "res://shared/fur/fur_shell.gdshaderinc"
