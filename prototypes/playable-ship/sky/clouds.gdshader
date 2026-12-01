shader_type canvas_item;
// Draws one layer of cloud. The texture says how light each part is (red) and which cloud it belongs to (blue),
// and this chooses the colours: warm on the left, where the light is, and cool on the right. That way, the colours
// can change with the weather. A painted layer has its own colours, so it only gets tinted.

uniform sampler2D art : filter_linear_mipmap, repeat_enable;
uniform vec2 size = vec2(4096.0, 1400.0);
uniform float scroll = 0.0;
uniform float painted = 0.0;
// Painted layers get darker and take on the colour of the haze in the storm.
uniform float daylight = 1.0;
uniform float show = 1.0;
// Shadow, middle, light and edge.
uniform vec3 cool[4];
uniform vec3 warm[4];
// Where the warm side ends, and how much each cloud can differ from that.
uniform float warm_to = 0.0;
uniform float mixed = 900.0;
uniform vec3 haze = vec3(0.4, 0.5, 0.65);
uniform float hazy = 0.0;
// How far down it starts to fade, and whether it's upside down, so it hangs from above and is lit from below.
uniform float fades_at = 0.6;
uniform float hangs = 0.0;
uniform float flash = 0.0;
// The clouds thin out below the middle of the screen, so you can always look down at the planet.
uniform float opening = 0.0;
uniform float top = 0.0;

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

vec3 colour_of(vec3 shades[4], float tone) {
	vec3 c = mix(shades[0], shades[1], smoothstep(0.12, 0.42, tone));
	c = mix(c, shades[2], smoothstep(0.40, 0.72, tone));
	return mix(c, shades[3], smoothstep(0.74, 0.98, tone));
}

void fragment() {
	vec2 uv = vec2((pos.x + scroll) / size.x, UV.y);
	float down = UV.y;
	if (hangs > 0.5) {
		uv.y = 1.0 - uv.y;
		down = uv.y;
	}
	// Stay off the very top and bottom, where it would wrap around.
	uv.y = clamp(uv.y, 0.006, 0.994);
	vec4 t = texture(art, uv) * smoothstep(0.0, 0.015, UV.y) * smoothstep(1.0, 0.985, UV.y);
	float gap = length(vec2((pos.x - 2600.0) / 640.0, (pos.y + top - 440.0) / 350.0));
	if (painted > 0.5) {
		COLOR = vec4(mix(t.rgb, haze, hazy), t.a * show * (1.0 - opening * smoothstep(1.12, 0.78, gap)));
		COLOR.rgb *= mix(vec3(1.0), haze * 1.6, 1.0 - daylight);
	} else {
		vec3 raw = t.rgb / max(t.a, 0.004);
		float side = (warm_to - (pos.x)) / 620.0 + (raw.b - 0.5) * mixed / 620.0 + (raw.r - 0.5) * 0.5;
		vec3 col = mix(colour_of(cool, raw.r), colour_of(warm, raw.r), smoothstep(-0.45, 0.45, side));
		col += vec3(0.30, 0.26, 0.46) * flash * raw.r;
		// The lower parts sink into the haze.
		float sunk = smoothstep(fades_at * 0.3, 1.0, down);
		col = mix(col, haze, clamp(hazy + sunk * 0.45, 0.0, 1.0));
		float a = t.a * (1.0 - smoothstep(fades_at, 1.0, down + (raw.r - 0.5) * 0.12));
		a *= 1.0 - opening * smoothstep(1.12, 0.78, gap + (raw.b - 0.5) * 0.35);
		COLOR = vec4(col, a * show);
	}
}
