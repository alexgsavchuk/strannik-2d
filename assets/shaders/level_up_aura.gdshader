shader_type canvas_item;
render_mode unshaded;
// The level-up's shimmering aura: a soft gold oval filling the rect (normal blend: additive
// vanishes into a pale sky), its edge rippling and its body flickering, with soft bands of
// shimmer drifting up through it. LevelUpEffect draws it on a ColorRect just behind the
// character and fades it with `strength`.

uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.32, 1.0);
uniform float strength = 0.0;
uniform float wobble = 0.1;
uniform float rise_speed = 2.2;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = TIME;
	float angle = atan(p.y, p.x);
	// The edge: smooth moving ripples around the oval (whole waves only, so no seam).
	float edge = 0.78 + wobble * (0.5 * sin(angle * 5.0 + t * 5.0)
		+ 0.35 * sin(angle * 9.0 - t * 7.5) + 0.25 * sin(angle * 3.0 + t * 2.3));
	float r = length(p);
	// Full through the middle (mostly behind the body), softening out to the rippling edge.
	float body = 1.0 - smoothstep(edge * 0.3, edge, r);
	// Soft bands of shimmer drifting up, swaying a little, and an overall flicker.
	float shimmer = 0.5 + 0.5 * sin(p.y * 7.0 + t * rise_speed * 2.5
		+ 1.5 * sin(p.x * 3.0 + t * 1.7));
	float flicker = 0.85 + 0.15 * sin(t * 13.0) * sin(t * 7.3);
	COLOR = vec4(tint.rgb, body * (0.65 + 0.35 * shimmer) * flicker * strength);
}
