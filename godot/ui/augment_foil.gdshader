shader_type canvas_item;
render_mode blend_add;
// Finish laid over the whole card. `finish`: 0 plain, 1 shiny (rank 2), 2 holographic (rank 3).
uniform int finish = 0;
uniform vec3 tint = vec3(1.0);
uniform float clock = 0.0;
uniform float hover = 0.0;
uniform float lean = 0.0;       // mouse side, so the foil shifts as you move across the card
uniform float panel_top = 226.0; // the text starts here: the foil backs off so it stays readable
const vec2 SIZE = vec2(300.0, 420.0);

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p) + 4096) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	n ^= n >> 15u;
	return float(n & 65535u) / 65535.0;
}
vec3 rainbow(float t) { return 0.5 + 0.5 * cos(TAU * (t + vec3(0.0, 0.33, 0.67))); }
// four-point glints that twinkle one by one
float glints(vec2 px, float cell, float rate) {
	vec2 id = floor(px / cell);
	vec2 p = (fract(px / cell) - 0.5 - (vec2(hash(id), hash(id + 31.0)) - 0.5) * 0.5) * cell;
	float on = pow(max(sin(clock * rate + hash(id + 7.0) * TAU), 0.0), 8.0);
	float star = max(1.0 - (abs(p.x) * abs(p.y) * 0.7 + length(p) * 0.09), 0.0);
	return star * on;
}

void fragment() {
	vec2 px = UV * SIZE;
	float art = mix(0.22, 1.0, smoothstep(panel_top + 4.0, panel_top - 4.0, px.y));
	float diag = (px.x + px.y * 0.6) / 552.0 + lean * 0.5;
	vec3 col = vec3(0.0);
	if (finish == 1) {
		float at = fract(clock * 0.28) * 1.9 - 0.4;
		float bar = smoothstep(0.11, 0.0, abs(diag - at)) + 0.6 * smoothstep(0.03, 0.0, abs(diag - at + 0.17));
		col = mix(tint, vec3(1.0), 0.6) * bar * 0.65;
		col += tint * 0.14 * (0.5 + 0.5 * sin(diag * 22.0 - clock * 0.8));
		col += vec3(1.0) * glints(px, 62.0, 1.7) * 0.9;
	} else if (finish == 2) {
		// small foil squares, each catching the light at its own angle
		vec2 tile = floor(px / 12.0);
		float t = diag * 2.2 + hash(tile) * 0.22 + clock * 0.12 + lean * 0.6;
		float band = 0.45 + 0.55 * sin(diag * 15.0 - clock * 1.3 + hash(tile + 5.0) * 1.4);
		vec2 f = abs(fract(px / 12.0) - 0.5);
		float seam = 1.0 - 0.5 * smoothstep(0.40, 0.5, max(f.x, f.y));
		col = rainbow(t) * (0.22 + 0.42 * band) * seam;
		float at = fract(clock * 0.22) * 1.9 - 0.4;
		col += rainbow(diag * 3.0 - clock * 0.2) * smoothstep(0.16, 0.0, abs(diag - at)) * 0.6;
		col += vec3(1.0) * (glints(px, 44.0, 2.3) + glints(px + 19.0, 71.0, 1.6));
	}
	COLOR = vec4(col * art * (1.0 + hover * 0.35), 1.0);
}
