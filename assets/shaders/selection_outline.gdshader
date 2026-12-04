shader_type canvas_item;
render_mode unshaded;
// A flat silhouette of a sprite in outline_color. InteractionHover draws a few of these,
// nudged a couple of pixels in each direction behind the selected thing, as its outline.
// For plants (sway = true) it rocks exactly like foliage_sway.gdshader (same uniforms,
// copied from the plant's material every frame; the phase comes in COLOR.r the same way).

uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 0.95);
uniform bool sway = false;
uniform float wind_force = 0.0;
uniform float wind_phase = 0.0;
uniform float lean_degrees = 4.0;
uniform float rock_degrees = 3.0;
uniform float sway_rate = 1.0;

void vertex() {
	if (sway) {
		float plant_phase = COLOR.r * TAU;
		float wave = sin(plant_phase - wind_phase * sway_rate);
		float angle = radians(wind_force * lean_degrees + abs(wind_force) * rock_degrees * wave);
		float c = cos(angle);
		float s = sin(angle);
		VERTEX = vec2(c * VERTEX.x - s * VERTEX.y, s * VERTEX.x + c * VERTEX.y);
	}
}

void fragment() {
	COLOR = vec4(outline_color.rgb, outline_color.a * texture(TEXTURE, UV).a);
}
