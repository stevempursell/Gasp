shader_type canvas_item;
render_mode blend_add;
// The bottom of the storm: a bed of glowing haze that there's always some heat in.
#include "noise.gdshaderinc"

uniform float t = 0.0;

void fragment() {
	// UV is in the storm's own units: across, and how far below the top of the bed.
	vec2 w = UV;
	float lumps = cloudy(vec2(w.x * 0.05 + t * 0.02, w.y * 0.12 - t * 0.03), vec2(4096.0));
	float fine = cloudy(vec2(w.x * 0.2 - t * 0.05, w.y * 0.4 - t * 0.1), vec2(4096.0));
	float bed = smoothstep(-3.0, 7.0, w.y + (lumps - 0.5) * 8.0);
	float glow = bed * (0.16 + 0.42 * smoothstep(0.35, 0.8, fine)) * (0.6 + 0.4 * smoothstep(0.0, 25.0, w.y));
	// It ends raggedly underneath, so from below it's a glowing roof.
	glow *= 1.0 - smoothstep(40.0, 51.0, w.y + (lumps - 0.5) * 14.0);
	vec3 col = mix(vec3(0.62, 0.13, 0.06), vec3(0.98, 0.52, 0.16), smoothstep(0.12, 0.5, glow));
	COLOR = vec4(col, clamp(glow, 0.0, 1.0));
}
