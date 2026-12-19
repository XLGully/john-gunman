shader_type canvas_item;
// Face of an augment card. Always fully opaque. `kind`: 0 gold (aura), 1 camo (weapon),
// 2 red (movement / body), 3 blue (multiplier), 4 card back.
uniform int kind = 0;
uniform vec3 deep = vec3(0.2);
uniform vec3 base = vec3(0.5);
uniform vec3 bright = vec3(0.9);
uniform float hover = 0.0;
uniform float clock = 0.0;
uniform float flash = 0.0;
uniform float seed = 0.0;
const vec2 SIZE = vec2(300.0, 420.0);

float hash(vec2 p) {  // whole numbers only, so neighbouring cells always agree
	uvec2 q = uvec2(ivec2(p) + 4096) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	n ^= n >> 15u;
	return float(n & 65535u) / 65535.0;
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float blobs(vec2 p) { return noise(p) * 0.65 + noise(p * 2.3 + 7.0) * 0.35; }
float edge(float at, float v) { float w = fwidth(v) + 0.0001; return smoothstep(at - w, at + w, v); }

void fragment() {
	vec2 px = UV * SIZE;
	vec2 c = px - vec2(150.0, 134.0);  // the icon is the centre of every pattern
	float r = length(c);
	float run = clock * (0.25 + hover);
	vec3 col = base;
	if (kind == 0) {  // gold: brushed metal with sun rays turning behind the icon
		float ray = edge(0.0, sin(atan(c.y, c.x) * 14.0 + run * 0.9));
		col = mix(base, bright, ray * 0.55 * smoothstep(330.0, 40.0, r));
		col *= 0.93 + 0.14 * noise(vec2(px.x * 0.03, px.y * 1.6));
		col = mix(col, bright, 0.5 * smoothstep(130.0, 30.0, r));
	} else if (kind == 1) {  // commando camo: three greens and black, hard edges
		vec2 p = px / 62.0 + seed + vec2(run * 0.12, 0.0);
		col = base;
		col = mix(col, bright, edge(0.57, blobs(p + 3.1)));
		col = mix(col, deep, edge(0.56, blobs(p * 1.1 + 19.7)));
		col = mix(col, deep * 0.35, edge(0.64, blobs(p * 1.3 + 41.3)));
	} else if (kind == 2) {  // red: speed slashes tearing past
		float d = px.x + px.y * 0.45;
		float band = floor(px.y / 13.0 + px.x * 0.034);
		float streak = fract(d / 300.0 - run * (0.5 + hash(vec2(band, seed)) * 0.9) + hash(vec2(band, 3.0)));
		col = mix(deep, base, smoothstep(0.0, 0.75, streak));
		col = mix(col, bright, smoothstep(0.86, 1.0, streak) * 0.8);
		col = mix(col, bright, 0.28 * smoothstep(170.0, 20.0, r));
	} else if (kind == 3) {  // blue: halftone rings pulsing out of the icon
		float wave = 0.5 + 0.5 * sin(r * 0.075 - run * 3.2);
		vec2 cell = mat2(vec2(0.707, 0.707), vec2(-0.707, 0.707)) * px / 11.0;
		float dotd = length(fract(cell) - 0.5);
		float size = mix(0.12, 0.50, wave) * smoothstep(330.0, 60.0, r);
		col = mix(mix(base, deep, smoothstep(60.0, 300.0, r)), bright, (1.0 - edge(size, dotd)) * 0.75);
	} else {  // card back: black steel with hazard chevrons
		float v = abs(px.x - 150.0) * 0.8 + px.y;
		col = mix(deep, base, edge(0.5, fract(v / 46.0)));
	}
	// polished sweep: passes now and then, and straight away on hover
	float diag = (px.x + px.y * 0.6) / 552.0;
	float at = fract(clock * 0.16 + seed * 0.37) * 3.2 - 0.4;
	col += bright * 0.40 * smoothstep(0.10, 0.0, abs(diag - at));
	float quick = hover * 1.5 - 0.25;
	col += vec3(1.0) * 0.45 * smoothstep(0.14, 0.0, abs(diag - quick)) * step(0.001, hover) * step(hover, 0.999);
	col *= mix(1.0, 0.74, smoothstep(0.55, 0.0, 1.0 - UV.y) * 0.5 + smoothstep(120.0, 160.0, abs(px.x - 150.0)) * 0.5);
	col *= 1.0 + hover * 0.16;
	COLOR = vec4(mix(col, vec3(1.0), flash), 1.0);
}
