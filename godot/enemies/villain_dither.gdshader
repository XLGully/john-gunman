shader_type spatial;
// Villain skin: the commando's dithered look (vertex-coloured flat facets, 15-bit colour,
// 4x4 ordered dither) plus per-instance effects so one material serves every enemy:
//   flash   : white hit flash (0..1)
//   glow    : collider-beam glow, tints and lights the whole body (0..1+)
//   vertex alpha 0 marks facets that always glow (the mutant's eyes)
render_mode diffuse_lambert, specular_schlick_ggx;

uniform float levels = 31.0;
uniform float dither_px = 2.0;
uniform float strength = 1.0;
uniform vec3 glow_color : source_color = vec3(0.35, 1.0, 0.6);
uniform float eye_glow = 3.0;
instance uniform float flash = 0.0;
instance uniform float glow = 0.0;

const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
                                3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	ivec2 cell = ivec2(FRAGCOORD.xy / dither_px) % 4;
	float b = (BAYER[cell.y * 4 + cell.x] / 16.0 - 0.5) * strength;
	vec3 s = pow(max(COLOR.rgb, vec3(0.0)), vec3(1.0 / 2.2));
	s = clamp(floor(s * levels + 0.5 + b) / levels, 0.0, 1.0);
	vec3 alb = pow(s, vec3(2.2));
	alb = mix(alb, vec3(1.0, 0.95, 0.9), clamp(flash, 0.0, 1.0));
	alb = mix(alb, glow_color, clamp(glow, 0.0, 1.0) * 0.6);
	ALBEDO = alb;
	EMISSION = alb * eye_glow * (1.0 - step(0.5, COLOR.a)) + glow_color * glow * 2.0 + vec3(flash * 0.6);
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
}
