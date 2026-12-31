shader_type spatial;
render_mode cull_disabled, specular_disabled, depth_prepass_alpha;

#define CHARACTER_ALPHA
#include "res://game/main/rendering/shaders/includes/character.gdshaderinc"
