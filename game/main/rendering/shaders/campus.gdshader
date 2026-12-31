shader_type spatial;
render_mode cull_disabled;

// Leave static vertices untouched so the shadow and depth passes can share work.
#define SCHOOL_BAYS
uniform float first_sill = 0.;
#include "res://game/main/rendering/shaders/includes/opaque.gdshaderinc"
