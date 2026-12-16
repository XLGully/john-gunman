shader_type spatial;
// Pure Aura glory: a soft halo and slow shafts of golden light fanning out from behind the
// hero. A card that always faces the camera, pushed back so his body stands in front of it.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float strength = 0.0;
uniform float time_s = 0.0;
uniform float push_back = 0.7;
uniform vec4 gold : source_color = vec4(1.0, 0.74, 0.25, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.95, 0.78, 1.0);

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 away = normalize(at - CAMERA_POSITION_WORLD);
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 p = at + away * push_back + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

float shafts(float a, float n, float seed) {
	float x = a * n + seed;
	float i = floor(x);
	float r = fract(sin(i * 91.7 + seed) * 4375.5);
	float f = fract(x) - 0.5;
	return smoothstep(0.5, 0.1, abs(f)) * r;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x) / TAU + 0.5;
	// whole numbers of shafts, turning opposite ways, so there is no seam
	float s = shafts(fract(a + time_s * 0.012), 34.0, 3.0) * 0.6 + shafts(fract(a - time_s * 0.02), 19.0, 11.0) * 0.8;
	float reach = smoothstep(1.0, 0.12, r);
	float halo = exp(-r * 5.5);
	float ring = smoothstep(0.035, 0.0, abs(r - 0.3 - 0.01 * sin(time_s * 3.0))) * 0.35;
	vec3 c = gold.rgb * (s * reach * reach * 0.85 + ring) + core.rgb * halo * 0.7;
	c *= 1.0 - smoothstep(0.12, 0.46, q.y);  // gone before it would cut into the floor
	ALBEDO = c * strength;
}
