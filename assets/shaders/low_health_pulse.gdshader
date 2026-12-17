shader_type canvas_item;
render_mode blend_mul;
// The low-health heartbeat (LowHealthPulse): the red texture (a flat salmon red with darker
// blood spots) multiplied over the screen, so the picture reddens and darkens and the spots
// read as darker blood. `intensity` 0 leaves the screen as it is (white); the middle of the
// screen gets only `center` of it, so the fight stays readable.

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float center : hint_range(0.0, 1.0) = 0.45;
// Recolouring (Nav's pulse): the texture greyed by `grey`, then multiplied by `tint`.
uniform float grey : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	c.rgb = mix(c.rgb, vec3(dot(c.rgb, vec3(0.3, 0.59, 0.11))), grey) * tint.rgb;
	vec2 d = (UV - 0.5) * vec2(1.6, 1.0);
	float edge = mix(center, 1.0, smoothstep(0.1, 0.75, length(d)));
	COLOR = vec4(mix(vec3(1.0), c.rgb, clamp(intensity * edge, 0.0, 1.0)), 1.0);
}
