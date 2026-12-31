shader_type spatial;
render_mode cull_disabled;

// Cutouts for buildings with front gardens, the nursery and flower beds.
#define CAMPUS_MOTION
#define GARDEN
#include "res://game/main/rendering/shaders/includes/opaque.gdshaderinc"
