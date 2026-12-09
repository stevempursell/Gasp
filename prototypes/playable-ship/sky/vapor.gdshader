shader_type canvas_item;
render_mode blend_add;
// A hot current: a river of glowing gas inside the storm, brightest down its middle and fraying into the cloud
// around it. The strands drift the way the current flows.
#include "noise.gdshaderinc"

uniform float t = 0.0;

// Red: how rich it is. Green: which way it flows. Blue: how thick it is here.
varying vec4 info;

void vertex() {
	info = COLOR;
}

void fragment() {
	float rich = info.r;
	float way = info.g * 2.0 - 1.0;
	float thick = max(info.b * 16.0, 0.05);
	// UV is in the storm's own units: along the current, and above or below its middle.
	vec2 w = UV;
	float d = abs(w.y) / thick;
	float flow = t * way;
	float billow = cloudy(vec2(w.x * 0.16 - flow * 0.22, w.y * 0.30 + t * 0.03), vec2(4096.0));
	float strand = cloudy(vec2(w.x * 0.10 - flow * 0.55, w.y * 1.3), vec2(4096.0));
	float fine = cloudy(vec2(w.x * 0.5 - flow * 1.1, w.y * 2.6 + 31.0), vec2(4096.0));
	float body = smoothstep(1.25, 0.15, d + (billow - 0.5) * 1.1);
	float core = smoothstep(0.75, 0.0, d + (strand - 0.5) * 0.7);
	float strands = smoothstep(0.50, 0.78, strand) * 0.6 + smoothstep(0.55, 0.8, fine) * 0.4;
	// Light spills into the cloud around it.
	float halo = exp(-d * d * 0.55);
	float glow = halo * 0.14 + body * (0.26 + 0.34 * strands) + core * (0.30 + 0.5 * strands);
	glow *= mix(0.6, 1.0, rich) * 1.5;
	vec3 col = mix(vec3(0.62, 0.13, 0.06), vec3(0.95, 0.45, 0.13), smoothstep(0.10, 0.55, glow));
	col = mix(col, vec3(1.0, 0.83, 0.50), smoothstep(0.55, 1.05, glow));
	COLOR = vec4(col, clamp(glow, 0.0, 1.0));
}
