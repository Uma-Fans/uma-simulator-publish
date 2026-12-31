vec2 panorama_uv(vec3 direction, float height) {
	// The panorama center faces Blender +Y (Godot -Z). Only longitude wraps.
	float u = 0.5;
	if (dot(direction.xz, direction.xz) > 0.0) {
		u += atan(direction.x, -direction.z) / TAU;
	}
	float v = acos(clamp(direction.y, -1.0, 1.0)) / PI;
	float pole = 0.5 / height;
	return vec2(u, clamp(v, pole, 1.0 - pole));
}
