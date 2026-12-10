shader_type canvas_item;
// The air on its coarse grid, drawn as soft fog with uneven edges. The texture holds one pixel a cell: red is sweet
// air, green is foul air, blue is ember gas. Each gas has its own colour and its own pattern, so none of them
// depends on colour alone: sweet air has thin bright wisps rising, foul air lies in heavy streaks along the wind,
// and ember gas glows rose and glints with gold sparks.
#include "noise.gdshaderinc"

uniform float t = 0.0;
// How many cells across and up the texture is, so the noise is the same size in every cell.
uniform vec2 cells = vec2(42.0, 22.0);

void fragment() {
	vec2 c = UV * cells;
	// Warp where we read the grid, so cell edges never show.
	vec2 warp = vec2(cloudy(c * 0.8 + vec2(t * 0.02, 3.1), vec2(4096.0)) - 0.5,
		cloudy(c * 0.8 + vec2(7.7, -t * 0.015), vec2(4096.0)) - 0.5) * 1.1 / cells;
	vec4 f = texture(TEXTURE, UV + warp);
	float grain = cloudy(c * 2.6 + vec2(t * 0.04, 0.0), vec2(4096.0));
	// Sweet air: pale blue-white, with wisps drifting up through it.
	// No gas draws nothing at all; the noise only roughens the edges of what's there.
	float o = smoothstep(0.02, 0.35, f.r) * (0.75 + 0.5 * grain);
	float wisp = smoothstep(0.82, 1.0, 1.0 - abs(cloudy(vec2(c.x * 2.2, c.y * 0.9 - t * 0.12), vec2(4096.0)) - 0.5) * 7.0);
	// Foul air: murky green, in streaks lying along the wind.
	float fo = smoothstep(0.02, 0.35, f.g) * (0.7 + 0.6 * grain);
	float streak = 0.75 + 0.25 * sin(c.y * 9.0 + cloudy(vec2(c.x * 0.6 - t * 0.05, c.y * 3.0), vec2(4096.0)) * 6.0);
	// Ember gas: a deep rose glow, unlike the amber of the currents and the cloud sea, glinting with gold sparks.
	float e = smoothstep(0.02, 0.35, f.b) * (0.75 + 0.5 * grain);
	vec2 dot = c * 30.0;
	float spark = step(0.993, hash1(floor(dot) + floor(t * 2.0))) * smoothstep(0.4, 0.0, length(fract(dot) - 0.5)) * e;
	vec3 col = vec3(0.0);
	float a = 0.0;
	col += vec3(0.78, 0.94, 1.0) * o * (0.8 + wisp * 0.4);
	a += o * (0.62 + wisp * 0.2);
	col += vec3(0.42, 0.62, 0.22) * fo * streak;
	a += fo * 0.66 * streak;
	col += mix(vec3(0.70, 0.12, 0.40), vec3(1.0, 0.42, 0.62), grain) * e + vec3(1.0, 0.86, 0.45) * spark;
	a += e * 0.66 + spark * 0.7;
	float total = max(o + fo + e, 0.001);
	COLOR = vec4(col / total, clamp(a, 0.0, 0.9));
}
