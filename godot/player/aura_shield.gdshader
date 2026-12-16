shader_type spatial;
// Pure Aura skin, laid over the hero's normal one (material_overlay): light runs along the
// grooves between his muscles (CUSTOM0, see muscle_lines.gd), sparks crackle over the skin
// and the outline burns gold. Additive, so he stays visible underneath.
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform float strength = 0.0;   // 0 off .. 1 full, can spike past 1 on a pulse
uniform float time_s = 0.0;
uniform vec4 core : source_color = vec4(1.0, 0.97, 0.86, 1.0);
uniform vec4 gold : source_color = vec4(1.0, 0.68, 0.18, 1.0);

varying vec3 groove;
varying vec3 body;

float hash(vec3 p) {
	p = fract(p * 0.3183 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	groove = CUSTOM0.rgb;
	body = VERTEX;
}

void fragment() {
	float d = min(groove.x, min(groove.y, groove.z));
	// the light in the grooves swells and runs up the body
	float run = noise(vec3(body.x * 5.0, body.y * 4.0 - time_s * 2.6, body.z * 5.0));
	float w = mix(0.0025, 0.0075, run);
	float line = exp(-d / w) * (0.55 + 0.9 * run);
	float halo = exp(-d / 0.022) * 0.35;
	// thin arcs crawling over the skin
	float n = noise(body * 9.0 + vec3(0.0, -time_s * 1.7, time_s * 0.9));
	float arc = smoothstep(0.035, 0.0, abs(n - 0.5)) * smoothstep(0.55, 0.8, noise(body * 3.0 - vec3(time_s * 1.3)));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 c = core.rgb * (line * 2.6 + arc * 1.4) + gold.rgb * (halo * 0.8 + rim * 0.8 + 0.02);
	ALBEDO = c * strength;
}
