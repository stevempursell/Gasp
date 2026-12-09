// A hex-celled energy shield. Ported to a Godot shader from the "shield" effect by Sprite Fusion
// (https://www.spritefusion.com/pixel-art-vfx/shield), MIT License, Copyright (c) 2026 Hugo Duprez.
// The original draws a dome over a character; this one wraps a whole ball round the ship.
shader_type canvas_item;

uniform float t = 0.0;            // Seconds since it went up.
uniform float gone = 100000.0;    // When it starts to drop.
uniform vec2 pixels = vec2(320.0, 200.0);   // How many chunky pixels across and down.
uniform float grid = 9.0;         // How many cells round it.
uniform vec3 hits[6];             // Each hit: where round it, how high up it, and when.
uniform vec3 c_hot : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 c1 : source_color = vec3(0.93, 0.98, 1.0);
uniform vec3 c2 : source_color = vec3(0.78, 0.92, 0.97);
uniform vec3 c3 : source_color = vec3(0.62, 0.82, 0.92);
uniform vec3 c4 : source_color = vec3(0.5, 0.68, 0.84);

const float S3 = 1.7320508;
const float HALF_PI = 1.5707963;

float bayer(vec2 p) {
	int x = int(p.x) & 3;
	int y = int(p.y) & 3;
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

float hash(vec2 id) {
	return fract(sin(dot(id, vec2(127.1, 311.7))) * 43758.5453);
}

// Which hex cell this is, and how near its edge (0 in the middle, 1 on the edge).
vec3 cell(vec2 g) {
	float q = (S3 / 3.0) * g.x - g.y / 3.0;
	float r = (2.0 / 3.0) * g.y;
	float s = -q - r;
	float rq = round(q);
	float rr = round(r);
	float rs = round(s);
	float dq = abs(rq - q);
	float dr = abs(rr - r);
	float ds = abs(rs - s);
	if (dq > dr && dq > ds) {
		rq = -rr - rs;
	} else if (dr > ds) {
		rr = -rq - rs;
	}
	vec2 h = vec2(S3 * (rq + rr / 2.0), 1.5 * rr);
	float dx = abs(g.x - h.x);
	float dy = g.y - h.y;
	float e = max(dx, max(abs(dx / 2.0 + dy * S3 / 2.0), abs(dx / 2.0 - dy * S3 / 2.0))) / (S3 / 2.0);
	return vec3(rq, rr, e);
}

float ripple(float lon, float lat) {
	float hit = 0.0;
	for (int i = 0; i < 6; i++) {
		float k = t - hits[i].z;
		if (hits[i].z <= 0.0 || k < 0.0 || k > 0.7) {
			continue;
		}
		float d = acos(clamp(cos(lat) * cos(hits[i].y) * cos(lon - hits[i].x) + sin(lat) * sin(hits[i].y), -1.0, 1.0));
		float front = k * 1.5;
		if (abs(d - front) < 0.1) {
			hit = max(hit, 1.0 - k / 0.7);
		} else if (d < front && d < 0.5) {
			hit = max(hit, 0.12 * (1.0 - k / 0.7));
		}
	}
	return hit;
}

void fragment() {
	vec2 p = floor(UV * pixels);
	vec2 uv = (p + 0.5) / pixels * 2.0 - 1.0;
	float u = uv.x;
	float v = -uv.y;
	float q = u * u + v * v;
	vec4 col = vec4(0.0);
	if (q <= 1.0) {
		float zf = sqrt(1.0 - q);
		float lat = asin(clamp(v, -1.0, 1.0));
		float b = bayer(p);
		// The near side.
		float lon = atan(u, zf);
		vec3 c = cell(vec2(lon * grid, lat * grid * 1.15));
		float h = hash(c.xy);
		float appear = 0.05 + ((lat + HALF_PI) / PI) * 0.6 + h * 0.08;
		float leave = gone + h * 0.55;
		if (t >= appear && t <= leave) {
			float age = t - appear;
			float end = leave - t;
			float rim = 1.0 - zf;
			float hit = ripple(lon, lat);
			bool flash = (age < 0.1 || end < 0.08) && b < 0.6;
			bool sweep = abs(fract(lon * 0.35 + lat * 0.45 - t * 0.55) - 0.5) < 0.04;
			if (c.z > 0.86) {
				vec3 line = (flash || hit > 0.6) ? c_hot : ((hit > 0.2 || sweep || rim > 0.75) ? c1 : (rim > 0.4 ? c2 : c3));
				if (flash || hit > 0.2 || (sweep && b < 0.35) || pow(rim, 3.0) * 1.1 > b) {
					col = vec4(line, hit > 0.2 ? 0.85 : 0.5);
				}
			} else {
				float a = (flash ? 0.3 : 0.28 * pow(rim, 4.0)) + hit * 0.6;
				if (a > b) {
					col = vec4((flash || hit > 0.5) ? c1 : (rim > 0.7 ? c3 : c4), hit > 0.2 ? 0.5 : 0.3);
				}
			}
		}
		// The far side shows faintly through.
		if (col.a == 0.0) {
			float lon2 = atan(u, -zf);
			vec3 cb = cell(vec2(lon2 * grid, lat * grid * 1.15));
			float hb = hash(cb.xy);
			float appear2 = 0.05 + ((lat + HALF_PI) / PI) * 0.6 + hb * 0.08;
			if (t >= appear2 && t <= gone + hb * 0.55 && cb.z > 0.88 && b < 0.12 && zf < 0.55) {
				col = vec4(c4, 0.25);
			}
		}
	}
	COLOR = col;
}
