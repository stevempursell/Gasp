## Where each room's painting shows a light, in that picture's pixels (220 by 200): a lantern or a fire.
## The ship glows there, so the light always sits on the painted lamp. Placed by eye; move a spot if a
## picture is repainted.

const SIZE := Vector2(220, 200)

const SPOTS: Dictionary = {
	"boiler_a": [[Vector2(28, 57), "lamp"], [Vector2(103, 140), "fire"]],
	"boiler_b": [[Vector2(28, 57), "lamp"], [Vector2(198, 57), "lamp"], [Vector2(103, 140), "fire"]],
	"boiler_c": [[Vector2(28, 57), "lamp"], [Vector2(103, 140), "fire"]],
	"boiler_d": [[Vector2(28, 57), "lamp"], [Vector2(102, 140), "fire"]],
	"cargo_a": [[Vector2(178, 57), "lamp"]],
	"cargo_b": [],
	"cargo_c": [[Vector2(180, 57), "lamp"]],
	"cargo_d": [[Vector2(178, 57), "lamp"]],
	"filter_a": [],
	"filter_b": [[Vector2(80, 88), "lamp"], [Vector2(188, 66), "lamp"]],
	"filter_c": [[Vector2(188, 66), "lamp"]],
	"filter_d": [[Vector2(188, 62), "lamp"]],
	"forge_a": [[Vector2(57, 100), "fire"], [Vector2(105, 170), "lamp"]],
	"forge_b": [[Vector2(67, 92), "fire"], [Vector2(115, 170), "lamp"]],
	"forge_c": [[Vector2(55, 100), "fire"], [Vector2(107, 170), "lamp"]],
	"forge_d": [[Vector2(55, 100), "fire"], [Vector2(106, 170), "lamp"]],
	"map_a": [[Vector2(27, 64), "lamp"]],
	"map_b": [[Vector2(26, 64), "lamp"]],
	"map_c": [[Vector2(26, 64), "lamp"]],
	"map_d": [[Vector2(26, 64), "lamp"]],
	"sonar_a": [[Vector2(207, 177), "lamp"]],
	"sonar_b": [[Vector2(170, 88), "lamp"], [Vector2(206, 177), "lamp"]],
	"sonar_c": [[Vector2(205, 177), "lamp"]],
	"sonar_d": [[Vector2(205, 177), "lamp"]],
	"storm_a": [[Vector2(26, 64), "lamp"]],
	"storm_b": [[Vector2(26, 64), "lamp"]],
	"storm_c": [[Vector2(26, 64), "lamp"]],
	"storm_d": [[Vector2(26, 64), "lamp"]],
	"tank_a": [],
	"tank_b": [[Vector2(152, 48), "lamp"]],
	"tank_c": [[Vector2(190, 62), "lamp"]],
	"tank_d": [],
}
