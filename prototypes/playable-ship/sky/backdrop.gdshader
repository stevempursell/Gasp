shader_type canvas_item;
// The far sky, then the edge of the gas giant in front of it. Both are made from the painted streaks.
#include "noise.gdshaderinc"

uniform sampler2D streaks : filter_linear_mipmap, repeat_enable;
uniform vec2 scroll = vec2(0.0);
uniform vec3 sky_top;
uniform vec3 sky_low;
uniform vec3 sky_dark;
uniform vec3 sky_light;
uniform vec3 violet;
uniform float violet_amount = 0.8;
uniform float flash = 0.0;
// The planet: the middle of its disc, how big that is, how clear it is, and how far it's turned.
uniform vec2 planet = vec2(40.0, 1180.0);
uniform float radius = 1080.0;
uniform float clear = 1.0;
uniform float turned = 0.0;
uniform vec3 glow = vec3(0.70, 0.90, 0.96);
uniform vec3 murk = vec3(0.1);

varying vec2 pos;

void vertex() {
	// From the middle of the screen. The whole thing is 5200 across.
	pos = VERTEX - vec2(2600.0);
}

#include "planet.gdshaderinc"

void fragment() {
	// The sky: long, dark, painted swirls, and a break in them with a violet glow.
	vec2 p = pos;
	vec2 uv = (p + scroll) * vec2(0.00042, 0.00062);
	vec4 a = texture(streaks, uv);
	vec4 b = texture(streaks, uv * vec2(1.9, 2.3) + a.rg * 0.09 + vec2(0.31, 0.17));
	float v = strokes(clamp(a.r * 0.6 + b.r * 0.42, 0.0, 1.0), 7.0, 2.6);
	vec3 col = mix(sky_top, sky_low, smoothstep(-460.0, 260.0, p.y + (a.g - 0.5) * 240.0));
	col = mix(col, sky_dark, smoothstep(0.52, 0.20, v) * 0.75);
	col = mix(col, sky_light, smoothstep(0.58, 0.88, v) * 0.6);
	float hole = length((p - vec2(-190.0, -150.0)) * vec2(0.8, 1.0) + (vec2(a.g, b.g) - 0.5) * 420.0);
	float open = smoothstep(430.0, 60.0, hole) * violet_amount;
	col = mix(col, violet * (0.82 + 0.45 * v), open * (0.55 + 0.4 * b.r));
	col += violet * flash * (0.25 + open);

	// The planet, with its thin, bright air.
	vec2 off = p - planet;
	float far = length(off);
	float inside = radius - far;
	float lit = clamp(0.62 - off.x / radius * 0.55, 0.0, 1.0);
	vec3 air = mix(glow * vec3(0.55, 0.72, 0.92), glow, lit);
	float halo = exp(-max(0.0, -inside) / 26.0) * 0.75 + exp(-max(0.0, -inside) / 140.0) * 0.34;
	vec3 space = mix(col, air, halo * clear * (0.35 + 0.65 * lit));
	vec3 world = planet_colour(off / radius);
	world = mix(world, air * 0.86, clamp(exp(-max(0.0, inside) / 48.0) * 0.8, 0.0, 1.0) * (0.45 + 0.55 * lit));
	world += air * (exp(-abs(inside - 7.0) / 4.5) * 0.6 + exp(-abs(inside - 24.0) / 5.0) * 0.16) * (0.25 + 0.75 * lit);
	world = mix(world, col * 0.75, smoothstep(0.55, 1.1, off.x / radius + 0.35) * 0.35);
	col = mix(space, mix(col, world, clear), smoothstep(-1.2, 1.2, inside));
	col = mix(col, murk, (1.0 - clear) * smoothstep(-200.0, 420.0, p.y));
	COLOR = vec4(col, 1.0);
}
