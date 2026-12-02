shader_type canvas_item;
// Rocks a plant around its base without distorting it, and fades background plants into the sky.
// The sprite's base must be at the node's origin. wind_force and wind_phase are set by the Wind node.
// Each plant's own sway phase (radians / TAU) comes in the red channel of its self_modulate,
// set when the plant is placed (GeneratedWorld.sway_phase_color). Not MODEL_MATRIX: with 2D
// batching it doesn't reliably give the plant's position, so phases jumped as the camera moved.

#include "depth_haze.gdshaderinc"

uniform float wind_force = 0.0;
uniform float wind_phase = 0.0;
// Steady lean and sine rocking in a gale, in degrees.
uniform float lean_degrees = 4.0;
uniform float rock_degrees = 3.0;
uniform float sway_rate = 1.0;
// How much the rocking lags between plants, in radians per world pixel. Read on the CPU by
// whoever places the plants, to compute each plant's phase.
uniform float gust_frequency = 0.004;

void vertex() {
	float plant_phase = COLOR.r * TAU;
	COLOR.r = COLOR.g;  // Restore the color (plants are otherwise untinted).
	float wave = sin(plant_phase - wind_phase * sway_rate);
	float angle = radians(wind_force * lean_degrees + abs(wind_force) * rock_degrees * wave);
	float c = cos(angle);
	float s = sin(angle);
	VERTEX = vec2(c * VERTEX.x - s * VERTEX.y, s * VERTEX.x + c * VERTEX.y);
}
