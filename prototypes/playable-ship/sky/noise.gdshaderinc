// Noise that repeats, so the painted layers can wrap around without a seam.

float hash1(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float value_noise(vec2 p, vec2 period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec2 a = mod(i, period);
	vec2 b = mod(i + vec2(1.0), period);
	return mix(
		mix(hash1(a), hash1(vec2(b.x, a.y)), f.x),
		mix(hash1(vec2(a.x, b.y)), hash1(b), f.x), f.y);
}

float cloudy(vec2 p, vec2 period) {
	float sum = 0.0;
	float size = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += size * value_noise(p, period);
		p = p * 2.0 + vec2(17.0, 9.0);
		period *= 2.0;
		size *= 0.5;
	}
	return sum / 0.97;
}

// Flattens smooth shading into a few brush strokes of one colour each, with edges that are soft but easy to see.
float strokes(float v, float steps, float crisp) {
	float s = v * steps;
	float whole = floor(s);
	return (whole + smoothstep(0.5 - 0.5 / crisp, 0.5 + 0.5 / crisp, s - whole)) / steps;
}
