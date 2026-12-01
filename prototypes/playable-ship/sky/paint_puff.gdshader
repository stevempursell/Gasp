shader_type canvas_item;
// Paints one lump of a cloud: a crisp, wobbly top with a band of light along its upper left, melting away
// underneath into whatever's behind it. Clouds are built from hundreds of these, back to front. Done once.
#include "noise.gdshaderinc"

varying flat vec4 lump;   // Red: how light it is. Green: its own random number. Blue: which cloud it's in.

void vertex() {
	lump = COLOR;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float own = floor(lump.g * 255.0) * 3.7;
	vec2 round = normalize(q + vec2(0.0001));
	// Round bumps along its edge, a bit different on each one.
	float turn = atan(q.y, q.x);
	float big = value_noise(round * 1.2 + vec2(own, own * 0.7) + 50.0, vec2(512.0));
	float bumps = abs(sin(turn * 2.5 + own)) * 0.6 + abs(sin(turn * 5.5 + own * 2.1 + big * 3.0)) * 0.4;
	float edge = 0.83 + (big - 0.5) * 0.14 + (bumps - 0.6) * 0.15;
	float r = length(q) / edge;
	vec2 at = q / edge;
	float brush = cloudy(q * vec2(2.2, 2.6) + own, vec2(512.0)) - 0.5;
	float soft = fwidth(r) * 1.3;
	float cover = 1.0 - smoothstep(1.0 - soft, 1.0, r);
	cover *= 1.0 - smoothstep(-0.25, 0.70, at.y + brush * 0.6 + at.x * 0.25);
	float lit = dot(at, normalize(vec2(-0.62, -0.78)));
	float body = strokes(clamp(0.5 + 0.5 * lit + brush * 0.6, 0.0, 1.0), 3.0, 1.6);
	// Only some lumps catch the light along their edge.
	float catches = smoothstep(0.35, 0.8, fract(own * 0.37));
	float rim = smoothstep(0.86, 0.90, r + brush * 0.12) * smoothstep(0.25, 0.7, lit + brush * 0.5);
	float tone = lump.r + (body - 0.55) * 0.26 + rim * (0.08 + 0.24 * catches);
	COLOR = vec4(clamp(tone, 0.02, 1.0), 0.0, lump.b, cover);
}
