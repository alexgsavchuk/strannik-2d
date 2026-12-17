shader_type canvas_item;
// blood_decal.gdshader for a stain on a swaying plant (BloodEffects' prop stains): the
// same multiply and feathered edge, and the same rocking as foliage_sway.gdshader, so the
// stain moves with the plant it is clipped to instead of the plant sliding under it.
// The stain is a child of the plant: to_plant (x, y, origin) maps its local vertices into
// the plant's, where the rocking turns them around the plant's base; plant_phase is the
// plant's own phase (its self_modulate red × TAU). The wind and its numbers are copied
// from the plant's material.
// It isn't clipped by the plant (clip_children): Godot draws that clip mask without the
// plant's sway shader, so the plant showed twice, a still copy under the rocking one.
// Instead it masks itself with the plant's own texture (plant_texture over plant_rect,
// the plant's local rect), looked up where it lies on the plant before the rocking, which
// turns stain and plant alike.
render_mode blend_mul, unshaded;

uniform float feather = 1.6;
uniform float wind_force = 0.0;
uniform float wind_phase = 0.0;
uniform float lean_degrees = 4.0;
uniform float rock_degrees = 3.0;
uniform float sway_rate = 1.0;
uniform float plant_phase = 0.0;
uniform vec2 to_plant_x = vec2(1.0, 0.0);
uniform vec2 to_plant_y = vec2(0.0, 1.0);
uniform vec2 to_plant_origin = vec2(0.0);
uniform sampler2D plant_texture : filter_linear;
uniform vec4 plant_rect = vec4(0.0, 0.0, 1.0, 1.0);

varying vec4 tint;
varying vec2 plant_local;

void vertex() {
	tint = COLOR;
	mat2 basis = mat2(to_plant_x, to_plant_y);
	vec2 p = basis * VERTEX + to_plant_origin;
	plant_local = p;
	float wave = sin(plant_phase - wind_phase * sway_rate);
	float angle = radians(wind_force * lean_degrees + abs(wind_force) * rock_degrees * wave);
	float c = cos(angle);
	float s = sin(angle);
	p = vec2(c * p.x - s * p.y, s * p.x + c * p.y);
	VERTEX = inverse(basis) * (p - to_plant_origin);
}

void fragment() {
	vec2 step_uv = fwidth(UV) * feather;
	float a = texture(TEXTURE, UV).a * 0.36;
	a += texture(TEXTURE, UV + vec2(step_uv.x, 0.0)).a * 0.16;
	a += texture(TEXTURE, UV - vec2(step_uv.x, 0.0)).a * 0.16;
	a += texture(TEXTURE, UV + vec2(0.0, step_uv.y)).a * 0.16;
	a += texture(TEXTURE, UV - vec2(0.0, step_uv.y)).a * 0.16;
	a *= tint.a;
	vec2 plant_uv = (plant_local - plant_rect.xy) / plant_rect.zw;
	float inside = step(0.0, plant_uv.x) * step(plant_uv.x, 1.0) * step(0.0, plant_uv.y) * step(plant_uv.y, 1.0);
	a *= texture(plant_texture, clamp(plant_uv, 0.0, 1.0)).a * inside;
	COLOR = vec4(mix(vec3(1.0), tint.rgb, a), 1.0);
}
