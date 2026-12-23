shader_type canvas_item;
// The dark places, drawn over the whole sky and the ship but under the instruments. Each is a bank of cloud so black that you can't see through it.
// The great lamp cuts a beam into it ahead of the bow, and without one you can hardly see your own ship.
#include "res://sky/noise.gdshaderinc"
uniform vec2 view = vec2(1280.0, 800.0);
// Each bank: its middle on the screen, and how far it reaches across and up.
uniform vec4 banks[4];
uniform int count = 0;
uniform float now = 0.0;
uniform float zoom = 1.0;
uniform float lean = 0.0;
// Where the light comes from on the screen: the middle of the ship, and the lamp's glass.
uniform vec2 ship = vec2(640.0, 400.0);
uniform vec2 lamp = vec2(900.0, 400.0);
uniform float lit = 0.0;
// You, when you are on your feet, and the little robot, who shines his lamp on you so that a few steps of the deck show.
uniform vec2 you = vec2(640.0, 400.0);
uniform vec2 bot = vec2(640.0, 340.0);
uniform float by_hand = 0.0;

void fragment() {
	// In chunky steps, like the rest of the weather.
	vec2 at = (floor(UV * view / 3.0) + 0.5) * 3.0;
	float dark = 0.0;
	float swirl = 0.0;
	for (int i = 0; i < count; i++) {
		vec2 off = at - banks[i].xy;
		float c = cos(lean), s = sin(lean);
		off = vec2(off.x * c - off.y * s, off.x * s + off.y * c);
		vec2 p = off / banks[i].zw;
		vec2 world = off / zoom * 0.0032;
		float n = cloudy(world + vec2(now * 0.020 + float(i) * 13.0, now * 0.008), vec2(512.0));
		float n2 = cloudy(world * 2.3 - vec2(now * 0.030, float(i) * 7.0), vec2(512.0));
		float here = smoothstep(1.05, 0.70, length(p) + (n - 0.5) * 0.62);
		if (here > dark) {
			dark = here;
			swirl = n2;
		}
	}
	if (dark <= 0.002) {
		discard;
	}
	// Her own windows. Without a lamp they're a smudge that comes and goes as the cloud drifts over her, so even the ship is nearly lost.
	float drift = smoothstep(0.30, 0.70, swirl);
	float own = smoothstep(mix(330.0, 620.0, lit), 40.0, length((at - ship) * vec2(0.75, 1.25)) / zoom);
	// The lamp: a wide beam ahead of her, and a glow all round it.
	vec2 off = at - lamp;
	float c2 = cos(lean), s2 = sin(lean);
	off = vec2(off.x * c2 - off.y * s2, off.x * s2 + off.y * c2) / zoom;
	float away = length(off);
	float across = abs(off.y) / max(off.x + 60.0, 1.0);
	float beam = off.x > -60.0 ? smoothstep(0.50, 0.16, across) * smoothstep(1900.0, 350.0, away) : 0.0;
	float glow = smoothstep(620.0, 60.0, away) * 0.9;
	float steps = by_hand * max(smoothstep(150.0, 25.0, length(at - you) / zoom) * smoothstep(420.0, 240.0, length(bot - you) / zoom), smoothstep(110.0, 15.0, length(at - bot) / zoom)) * 0.82;
	float light = max(steps, max(own * mix(mix(0.20, 0.04, drift), 0.74, lit), lit * max(beam, glow) * (0.93 + 0.07 * swirl)));
	float shade = strokes(clamp(swirl * 1.25 - 0.1, 0.0, 1.0), 4.0, 3.0);
	vec3 colour = mix(vec3(0.016, 0.014, 0.034), vec3(0.13, 0.105, 0.20), shade * (1.0 - 0.55 * dark));
	// What the lamp does to the cloud it passes through.
	float warm = lit * beam * dark;
	float hide = dark * 0.985 * (1.0 - 0.93 * light);
	float haze = warm * (0.10 + 0.20 * shade);
	float all = hide + haze * (1.0 - hide);
	vec3 seen = mix(colour, vec3(1.0, 0.76, 0.42), haze * (1.0 - hide) / max(all, 0.001));
	// His lamp is a pale green-blue, and the cloud round you takes a little of it.
	float cool = steps * dark * (0.07 + 0.08 * shade) * (1.0 - lit * 0.6);
	float whole = cool + all * (1.0 - cool);
	COLOR = vec4(mix(seen, vec3(0.56, 0.94, 0.89), cool / max(whole, 0.001)), whole);
}
