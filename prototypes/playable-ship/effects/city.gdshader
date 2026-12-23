shader_type canvas_item;
// Brings the city's painting to life: windows go on and off, light runs along the pipes, the engines' flames sway, the
// Deep Flue breathes, and the two flue tanks hold real heat that moves. map_a and map_b (tools/map_city.py) say what's where.
uniform sampler2D map_a : filter_nearest, repeat_disable;
uniform sampler2D map_a_soft : filter_linear, repeat_disable;
uniform sampler2D map_b : filter_linear, repeat_disable;
uniform float now = 0.0;
// How full the flue tanks are, and how hard they're being drawn on.
uniform float level = 0.8;
uniform float drawing = 0.0;
// The colour washed over it when another city borrows it.
uniform vec3 wash = vec3(1.0);
// The size of the painting in its own pixels. Everything below is measured in those.
const vec2 PAGE = vec2(4096.0, 2286.0);
const vec4 TANK_A = vec4(1743.0, 1261.0, 1851.0, 1431.0);
const vec4 TANK_B = vec4(1895.0, 1261.0, 2000.0, 1431.0);

float hash(float n) { return fract(sin(n * 91.3458) * 47453.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n = i.x + i.y * 57.0;
	return mix(mix(hash(n), hash(n + 1.0), f.x), mix(hash(n + 57.0), hash(n + 58.0), f.x), f.y);
}

// Whether somebody's in. Each window keeps its own hours, and a lamp takes a blink or two to catch.
float lamp(float id) {
	float stays = 11.0 + 26.0 * hash(id);
	float t = now / stays + hash(id + 7.0) * 9.0;
	float turn = floor(t);
	float is_on = step(0.34, hash(id * 3.1 + turn));
	float was_on = step(0.34, hash(id * 3.1 + turn - 1.0));
	float since = fract(t) * stays;
	float catching = since < 0.10 || (since > 0.2 && since < 0.28) ? 0.0 : 1.0;
	return mix(was_on, is_on, since < 0.45 && is_on > was_on ? catching : smoothstep(0.0, 0.25, since));
}

vec4 tank(vec4 box, vec2 px, vec4 paint, float seed) {
	vec2 size = box.zw - box.xy;
	vec2 p = (px - box.xy) / size;
	if (p.x < 0.0 || p.x > 1.0 || p.y < 0.0 || p.y > 1.0) return paint;
	// The glass's corners are round at the foot.
	vec2 corner = abs(px - (box.xy + box.zw) * 0.5) - size * 0.5 + 13.0;
	if (p.y > 0.5 && length(max(corner, 0.0)) > 13.0) return paint;
	float up = 1.0 - p.y;
	float top = level * 0.94 + 0.010 * sin(px.x * 0.085 + now * 2.1 + seed) + 0.008 * sin(px.x * 0.16 - now * 3.1 + seed) * (1.0 + 2.0 * drawing);
	// Behind the glass, dark, and warm near the heat.
	vec3 c = mix(vec3(0.17, 0.08, 0.10), vec3(0.50, 0.17, 0.12), exp(-max(up - top, 0.0) * 7.0));
	if (up < top) {
		// Slow hot currents, painted in four flat colours like the rest of the town.
		vec2 q = px * vec2(0.030, 0.020) + vec2(seed * 5.0, now * (0.50 + drawing));
		float heat = noise(q + 1.6 * vec2(noise(q * 1.3 + now * 0.22), noise(q * 1.1 - now * 0.17)));
		heat = heat * 0.85 + 0.22 * (1.0 - up / max(top, 0.01)) + 0.10 * sin(now * 1.3 + seed);
		heat = floor(heat * 7.0) / 7.0;
		c = mix(vec3(0.82, 0.20, 0.11), vec3(1.0, 0.42, 0.12), smoothstep(0.15, 0.5, heat));
		c = mix(c, vec3(1.0, 0.72, 0.27), smoothstep(0.55, 0.85, heat));
		// Bubbles, each in its own lane.
		for (int i = 0; i < 9; i++) {
			float n = float(i) + seed * 11.0;
			float rise = fract(now * (0.10 + 0.12 * hash(n)) * (1.0 + drawing) + hash(n + 3.0));
			vec2 at = vec2(0.12 + 0.76 * hash(n + 5.0) + 0.03 * sin(now * 2.0 + n), rise * top);
			float far = length((vec2(p.x, up) - at) * size);
			float wide = 1.8 + 3.0 * hash(n + 9.0);
			c = mix(c, vec3(1.0, 0.86, 0.48), smoothstep(wide, wide - 1.5, far) * 0.9);
		}
		// The bright skin on top.
		c = mix(c, vec3(1.0, 0.85, 0.42), smoothstep(0.050, 0.012, top - up));
	}
	// The glass: darker round its sides, with the painted streaks of shine put back.
	c *= 1.0 - 0.38 * pow(abs(p.x * 2.0 - 1.0), 5.0);
	float ends = smoothstep(0.02, 0.05, p.y) * smoothstep(0.98, 0.94, p.y);
	c = mix(c, vec3(1.0, 0.95, 0.86), 0.72 * step(0.115, p.x) * step(p.x, 0.175) * ends);
	c = mix(c, vec3(1.0, 0.88, 0.70), 0.30 * step(0.83, p.x) * step(p.x, 0.92) * ends);
	return vec4(c, paint.a);
}

void fragment() {
	vec2 uv = UV;
	vec2 px = uv * PAGE;
	vec4 b = texture(map_b, uv);
	// Flames sway, lengthen and shorten below their nozzles.
	float below = b.g * 255.0;
	if (below > 1.5) {
		float which = floor(px.x / 300.0);
		float far = clamp((below - 4.0) / 60.0, 0.0, 1.0);
		float tall = 1.0 + 0.11 * sin(now * 13.0 + which * 2.3) * sin(now * 5.1 + which) + 0.07 * (noise(vec2(now * 11.0, which)) - 0.5);
		float sway = far * (7.0 * (noise(vec2(px.x * 0.02 + which, px.y * 0.028 - now * 8.0)) - 0.5) + 3.0 * sin(px.y * 0.07 - now * 16.0 + which));
		vec2 from = uv + vec2(sway, (below / tall - below) * 2.0) / PAGE;
		if (texture(map_b, from).g * 255.0 > 1.5) uv = from;
	}
	vec4 c = texture(TEXTURE, uv);
	if (below > 1.5) c.rgb *= 0.94 + 0.12 * noise(vec2(px.y * 0.05 - now * 14.0, floor(px.x / 300.0)));

	vec4 a = texture(map_a, UV);
	float id = floor(a.r * 255.0 + 0.5);
	if (id > 0.5) {
		float on = lamp(id);
		float pane = smoothstep(0.62, 0.78, texture(map_a_soft, UV).g);
		// A few burn low and waver, like a candle.
		float waver = hash(id + 2.0) > 0.8 ? 0.82 + 0.18 * noise(vec2(now * 5.0, id)) : 1.0;
		vec3 dark = vec3(0.13, 0.16, 0.24) + 0.16 * vec3(dot(c.rgb, vec3(0.3, 0.6, 0.1)));
		float yellow = smoothstep(0.10, 0.30, c.r - c.b);
		c.rgb = mix(c.rgb, mix(dark, c.rgb * 1.10 * waver, on), pane * yellow);
		// What a lit window throws on the wall round it.
		c.rgb += vec3(1.0, 0.66, 0.28) * a.g * (1.0 - pane) * 0.42 * on * waver * c.a;
	}

	// Light running along the pipes, teal through the town and red-hot up to the tanks.
	if (b.r > 0.04) {
		float run = a.b - now * 0.30;
		float pulse = pow(0.5 + 0.5 * cos(6.28318 * run * 2.0), 5.0);
		bool hot = px.x > 1620.0 && px.x < 2070.0 && px.y > 1280.0;
		if (hot) {
			c.rgb = mix(c.rgb, c.rgb * 1.25 + vec3(0.85, 0.34, 0.06) * pulse, b.r);
		} else {
			float stutter = 0.90 + 0.10 * noise(vec2(now * 9.0, 3.0));
			c.rgb = mix(c.rgb, c.rgb * (0.66 + 0.2 * stutter) + vec3(0.42, 0.62, 0.56) * pulse, b.r);
		}
	}

	// The crystal breathes, and a glint climbs it now and then.
	if (b.b > 0.04) {
		float breath = 0.5 + 0.5 * sin(now * 1.15);
		float glint = smoothstep(26.0, 0.0, abs(px.y + (px.x - 2060.0) * 0.5 - 700.0 + fract(now * 0.16) * 1000.0));
		c.rgb += b.b * c.a * (vec3(0.02, 0.10, 0.14) * breath + vec3(0.45, 0.55, 0.55) * glint);
	} else if (px.x > 1840.0 && px.x < 2280.0 && px.y < 760.0 && c.a < 0.98) {
		c.a *= 0.72 + 0.28 * sin(now * 1.15);
	}

	// The Deep Flue: waves of heat climbing the shaft.
	if (px.x > 1650.0 && px.x < 2560.0 && px.y > 1740.0) {
		float red = smoothstep(0.20, 0.50, c.r - max(c.g * 0.8, c.b));
		float wave = noise(vec2(px.x * 0.012, px.y * 0.012 + now * 1.5));
		c.rgb *= 1.0 + red * (0.65 * wave - 0.18 + 0.14 * sin(now * 0.7));
	}

	c = tank(TANK_A, px, c, 0.0);
	c = tank(TANK_B, px, c, 1.7);
	// COLOR already has the painting in it, so this takes its place.
	COLOR = vec4(c.rgb * wash, c.a);
}
