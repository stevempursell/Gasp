shader_type canvas_item;

// front = 0 draws the whole sky. front = 1 draws only the thin clouds that pass in front of the ship.
uniform float front = 0.0;
uniform vec2 drift = vec2(0.0);
// How far the clouds have dropped below the ship, how stormy it is (0 to 1), how high up it is (0 to 1),
// and a soft flash of lightning.
uniform float lift = 0.0;
uniform float storm = 0.0;
uniform float high_up = 0.0;
uniform float flash = 0.0;
// How much of the near cloud to show. It goes away when you need to see the weather.
uniform float cover = 1.0;

varying vec2 pos;

void vertex() {
	pos = VERTEX - vec2(1800.0);
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Rounded lumps rather than smoke.
float puffs(vec2 p) {
	float sum = 0.0;
	float size = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += size * (1.0 - abs(noise(p) * 2.0 - 1.0));
		p = p * 2.03 + vec2(17.3, 9.1);
		size *= 0.5;
	}
	return sum;
}

// A bank of cloud that fills everything below its bumpy top.
vec4 bank(vec2 p, float top, float bump, float scale, float speed, vec3 lit, vec3 shade) {
	vec2 q = (p + vec2(drift.x * speed, drift.y * speed * 0.3)) * scale * vec2(0.85, 1.75);
	float n = puffs(q);
	float depth = (p.y - top) / bump + (n - 0.5) * 2.0;
	float solid = smoothstep(0.0, 0.06, depth);
	float sun = puffs(q + vec2(-0.10, 0.14));
	float light = clamp((n - sun) * 2.2 + 0.62 - depth * 0.26, 0.0, 1.0);
	light = mix(light, floor(light * 5.0 + 0.5) / 5.0, 0.55);
	return vec4(mix(shade, lit, light), solid);
}

void fragment() {
	vec2 p = pos;
	if (front > 0.5) {
		vec4 low = bank(p - vec2(0.0, max(0.0, lift * 1.9)), 470.0, 120.0, 0.0042, 1.9, vec3(0.80, 0.70, 0.82), vec3(0.36, 0.33, 0.56));
		vec2 q = (p + vec2(drift.x * 2.6, 0.0)) * vec2(0.0016, 0.0060);
		float wisp = smoothstep(0.62, 0.95, puffs(q)) * (0.16 + 0.22 * storm);
		low.rgb = mix(low.rgb, vec3(0.10, 0.10, 0.18), storm);
		COLOR = vec4(mix(mix(vec3(1.0, 0.93, 0.90), vec3(0.30, 0.30, 0.45), storm), low.rgb, low.a), max(low.a * 0.93 * cover, wisp));
	} else {
		float h = clamp((p.y + 520.0) / 900.0, 0.0, 1.0);
		vec3 col = mix(vec3(0.17, 0.36, 0.60), vec3(0.47, 0.68, 0.80), smoothstep(0.0, 0.55, h));
		col = mix(col, vec3(1.0, 0.80, 0.58), smoothstep(0.38, 0.95, h));
		col = mix(col, mix(vec3(0.05, 0.16, 0.42), vec3(0.45, 0.72, 0.92), h), high_up * 0.8);
		float sun = length((p - vec2(430.0, -20.0)) * vec2(1.0, 1.15));
		col += vec3(1.0, 0.72, 0.38) * 0.42 * exp(-sun * 0.0042);
		col = mix(col, vec3(1.0, 0.96, 0.84), smoothstep(66.0, 62.0, sun));
		vec2 q = (p + vec2(drift.x * 0.10, drift.y * 0.1)) * vec2(0.0021, 0.0056);
		float high = smoothstep(0.66, 0.92, puffs(q)) * (1.0 - smoothstep(0.3, 0.6, h));
		col = mix(col, vec3(1.0, 0.95, 0.92), high * 0.55);
		vec4 a = bank(p - vec2(0.0, lift * 0.5), 30.0, 200.0, 0.0030, 0.16, vec3(1.0, 0.88, 0.76), vec3(0.72, 0.60, 0.70));
		col = mix(col, a.rgb, a.a);
		vec4 b = bank(p + vec2(900.0, -lift * 0.8), 150.0, 170.0, 0.0034, 0.42, vec3(0.97, 0.76, 0.69), vec3(0.50, 0.43, 0.64));
		col = mix(col, b.rgb, b.a);
		vec4 c = bank(p + vec2(300.0, -lift * 1.2), 290.0, 150.0, 0.0036, 0.85, vec3(0.80, 0.66, 0.76), vec3(0.34, 0.33, 0.55));
		col = mix(col, c.rgb, c.a);
		if (storm > 0.001) {
			float swirl = puffs((p * vec2(1.0, 1.7) + vec2(drift.x * 1.7, -lift * 1.5)) * 0.0021);
			vec3 dark = mix(vec3(0.045, 0.05, 0.10), vec3(0.25, 0.22, 0.36), smoothstep(0.35, 0.95, swirl));
			// A dull glow from the hot clouds below.
			dark += vec3(0.55, 0.20, 0.07) * smoothstep(60.0, 620.0, p.y) * storm * swirl;
			dark += vec3(0.50, 0.52, 0.75) * flash * swirl;
			col = mix(col, dark, smoothstep(0.0, 0.35, storm));
		}
		COLOR = vec4(col, 1.0);
	}
}
