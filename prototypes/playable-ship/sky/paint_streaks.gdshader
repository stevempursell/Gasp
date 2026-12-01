shader_type canvas_item;
// Paints the long brush strokes that the far sky and the planet are made from. Done once, when the game starts.
#include "noise.gdshaderinc"

void fragment() {
	// Red: long, wavy streaks. Green: big soft shapes. Blue: fine brush marks.
	vec2 p = UV * vec2(4.0, 10.0);
	vec2 bend = vec2(cloudy(UV * vec2(3.0, 5.0) + vec2(3.1, 1.7), vec2(3.0, 5.0)), cloudy(UV * vec2(3.0, 5.0) + vec2(8.3, 2.9), vec2(3.0, 5.0)));
	float streak = cloudy(p + bend * vec2(1.6, 3.4), vec2(4.0, 10.0));
	float soft = cloudy(UV * vec2(3.0) + bend * 0.8, vec2(3.0));
	float brush = cloudy(UV * vec2(12.0, 40.0) + bend * vec2(1.0, 5.0), vec2(12.0, 40.0));
	COLOR = vec4(clamp((streak - 0.5) * 1.9 + 0.5, 0.0, 1.0), clamp((soft - 0.5) * 1.8 + 0.5, 0.0, 1.0), clamp((brush - 0.5) * 1.6 + 0.5, 0.0, 1.0), 1.0);
}
