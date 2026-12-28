// The gas giant's painted bands, wrapped round a ball. It needs "streaks" and "turned", and noise.gdshaderinc.

vec3 planet_colour(vec2 at) {
	// Wrap the streaks around a ball that's tilted, so they curve and bunch up towards its edge.
	vec3 n = vec3(at, sqrt(max(0.0, 1.0 - dot(at, at))));
	float tip = 0.62;
	n = vec3(n.x * cos(tip) - n.y * sin(tip), n.x * sin(tip) + n.y * cos(tip), n.z);
	float look = 0.55;
	n = vec3(n.x, n.y * cos(look) + n.z * sin(look), -n.y * sin(look) + n.z * cos(look));
	float up = asin(clamp(n.y, -1.0, 1.0));
	float around = atan(n.x, n.z) + turned;
	vec4 big = texture(streaks, vec2(around * 0.16, up * 0.34));
	float wander = (big.g - 0.5) * 0.22;
	vec4 s = texture(streaks, vec2(around * 0.30 + 0.3, (up + wander) * 0.62));
	vec4 fine = texture(streaks, vec2(around * 0.62, (up + wander * 0.6) * 1.35 + 0.4));
	float band = 0.5 + 0.5 * sin((up + wander) * 15.0 + big.r * 2.6);
	float v = strokes(clamp(s.r * 0.62 + fine.r * 0.34 + fine.b * 0.12 - 0.04, 0.0, 1.0), 6.0, 3.0);
	vec3 blue = mix(vec3(0.15, 0.22, 0.40), vec3(0.33, 0.47, 0.67), v);
	vec3 violet_band = mix(vec3(0.27, 0.25, 0.42), vec3(0.60, 0.56, 0.76), v);
	vec3 orange = mix(vec3(0.46, 0.29, 0.34), vec3(0.92, 0.58, 0.40), v);
	vec3 col = mix(blue, violet_band, smoothstep(0.38, 0.62, big.g + (band - 0.5) * 0.35));
	float warm = smoothstep(0.48, 0.60, s.r * 0.55 + band * 0.40 + fine.r * 0.18);
	col = mix(col, orange, warm * 0.9);
	float teal = smoothstep(0.64, 0.72, big.r * 0.55 + s.g * 0.5) * smoothstep(0.45, 0.6, fine.r);
	col = mix(col, vec3(0.27, 0.58, 0.64), teal * 0.8);
	float pale = smoothstep(0.66, 0.74, fine.r * 0.6 + s.g * 0.45);
	col = mix(col, vec3(0.74, 0.74, 0.87), pale * 0.42);
	return col * 0.86;
}
