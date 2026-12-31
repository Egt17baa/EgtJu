// SPDX-License-Identifier: AGPL-3.0-or-later
shader_type spatial;
render_mode world_vertex_coords;
#include "clima.gdshaderinc"
uniform sampler2D foto : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relieve : hint_normal, filter_linear_mipmap;
void vertex(){ VERTEX += balanceo(VERTEX, TIME); }
void fragment(){
	ALBEDO = texture(foto, UV).rgb * mix(1.0, 0.45, mojado);
	NORMAL_MAP = texture(relieve, UV).rgb;
	ROUGHNESS = mix(0.9, 0.4, mojado);
}
