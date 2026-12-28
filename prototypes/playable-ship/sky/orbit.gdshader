shader_type canvas_item;
// High up in orbit, for the opening: the stars, and the whole of Hesper with the sun on one side of her.
#include "noise.gdshaderinc"

uniform sampler2D streaks : filter_linear_mipmap, repeat_enable;
uniform float show = 1.0;
uniform vec2 scroll = vec2(0.0);
uniform vec2 planet = vec2(0.0);
uniform float radius = 260.0;
uniform float turned = 0.0;
uniform float t = 0.0;
uniform vec3 sun = vec3(-0.72, -0.42, 0.55);
uniform vec3 glow = vec3(0.70, 0.90, 0.96);

varying vec2 pos;

#include "planet.gdshaderinc"

void vertex() {
	pos = VERTEX - vec2(2600.0);
}

// One sheet of stars: "size" is how far apart they are, and "some" is how many of the places have one.
vec3 stars(vec2 p, float size, float some, float big) {
	vec2 cell = floor(p / size);
	float which = hash1(cell);
	if (which > some) {
		return vec3(0.0);
	}
	vec2 at = vec2(hash1(cell + 17.3), hash1(cell + 41.9)) * 0.7 + 0.15;
	float off = length((fract(p / size) - at) * size);
	float bright = 0.35 + 0.65 * hash1(cell + 7.7);
	float twinkle = 0.82 + 0.18 * sin(t * (1.0 + 2.0 * bright) + which * 300.0);
	vec3 col = mix(vec3(1.0, 0.86, 0.72), vec3(0.76, 0.88, 1.0), hash1(cell + 3.1));
	return col * bright * twinkle * (smoothstep(big, big * 0.35, off) + 0.22 * exp(-off / (big * 2.2)));
}

void fragment() {
	vec2 p = pos + scroll;
	vec4 a = texture(streaks, p * vec2(0.00022, 0.00030));
	vec4 b = texture(streaks, p * vec2(0.00050, 0.00062) + a.rg * 0.12);
	float v = strokes(clamp(a.r * 0.6 + b.r * 0.42, 0.0, 1.0), 7.0, 2.6);
	vec3 col = mix(vec3(0.020, 0.024, 0.062), vec3(0.060, 0.066, 0.150), smoothstep(0.35, 0.75, v));
	// A long, pale drift of far stars across the middle.
	float band = exp(-pow((p.y + p.x * 0.34 + (a.g - 0.5) * 300.0 + 60.0) / 210.0, 2.0));
	col += vec3(0.20, 0.15, 0.32) * band * (0.25 + 0.85 * v);
	col += stars(p, 26.0, 0.22 + 0.35 * band, 0.9) * 0.55;
	col += stars(p * 1.02 + 90.0, 74.0, 0.42, 1.5) * 0.9;
	col += stars(p * 1.05 + 400.0, 230.0, 0.40, 2.5);

	vec2 off = pos - planet;
	float inside = radius - length(off);
	vec2 at = off / radius;
	vec3 n = vec3(at, sqrt(max(0.0, 1.0 - dot(at, at))));
	float lit = smoothstep(-0.22, 0.75, dot(n, normalize(sun)));
	float side = clamp(0.5 + 0.8 * dot(normalize(off + vec2(0.001)), normalize(sun.xy)), 0.0, 1.0);
	float soft = clamp(radius / 1000.0, 0.22, 1.0);
	// Her air, thin and bright on the side the sun's on.
	col += glow * vec3(0.55, 0.75, 1.0) * (exp(-max(0.0, -inside) / (22.0 * soft)) * 0.75 + exp(-max(0.0, -inside) / (120.0 * soft)) * 0.30) * (0.06 + side);
	vec3 world = planet_colour(at) * mix(vec3(0.07, 0.07, 0.17), vec3(1.16, 1.10, 1.04), lit);
	world += glow * (exp(-max(0.0, inside) / (40.0 * soft)) * 0.55 + exp(-abs(inside - 5.0 * soft) / (5.0 * soft)) * 0.4) * (0.05 + 0.95 * side * lit);
	col = mix(col, world, smoothstep(-1.0, 1.0, inside));
	COLOR = vec4(col, show);
}
