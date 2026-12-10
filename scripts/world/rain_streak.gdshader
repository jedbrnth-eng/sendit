shader_type spatial;
// Rain streak for WeatherFx's GPUParticles3D draw pass: a thin camera-facing quad stretched along
// the fall direction minus the camera's own motion (fast driving tilts the rain toward the lens).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 streak_dir = vec3(0.0, -1.0, 0.0);   // world, already includes -camera velocity
uniform float streak_len = 0.9;
uniform float width = 0.018;
uniform vec3 tint : source_color = vec3(0.72, 0.8, 0.88);
uniform float alpha = 0.32;
// Roofed stretch (the next tunnel): world z range [cover_far, cover_near], up to cover_y. No rain
// is drawn under it.
uniform float cover_near = -1e9;
uniform float cover_far = 1e9;
uniform float cover_y = 7.6;
uniform float cover_x = 21.0;

varying float v_fade;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 axis = normalize(streak_dir);
	vec3 to_cam = CAMERA_POSITION_WORLD - center;
	float dist = length(to_cam);
	vec3 side = normalize(cross(axis, to_cam / max(dist, 0.001)));
	// Thicker far away so distant rain still covers a pixel; fade the closest drops (lens-sized).
	float w = width * (1.0 + dist * 0.06);
	vec3 wp = center + side * VERTEX.x * w + axis * VERTEX.y * streak_len;
	v_fade = smoothstep(1.5, 4.0, dist) * (1.0 - smoothstep(35.0, 60.0, dist));
	if (center.z < cover_near && center.z > cover_far && center.y < cover_y + 0.5 && abs(center.x) < cover_x) {
		v_fade = 0.0;
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.6, UV.y);
	ALBEDO = tint;
	ALPHA = across * along * alpha * v_fade;
}
