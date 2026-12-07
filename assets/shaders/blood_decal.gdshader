shader_type canvas_item;
// Blood soaked into a surface (BloodEffects' stains): multiplies what is already drawn
// there by the sprite's modulate colour, by the texture's shape (only its alpha is used), so
// the ground's own texture, light and shade show through and it reads as soaked in, not laid
// on top. Edges are feathered over about `feather` screen pixels.
// Unshaded: the ground under it is already lit and tinted (day/night), so the world tint
// isn't applied twice (it would darken the sprite's whole rectangle at night).
render_mode blend_mul, unshaded;

uniform float feather = 1.6;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// A small blur of the shape: soft, slightly spread edges.
	vec2 step_uv = fwidth(UV) * feather;
	float a = texture(TEXTURE, UV).a * 0.36;
	a += texture(TEXTURE, UV + vec2(step_uv.x, 0.0)).a * 0.16;
	a += texture(TEXTURE, UV - vec2(step_uv.x, 0.0)).a * 0.16;
	a += texture(TEXTURE, UV + vec2(0.0, step_uv.y)).a * 0.16;
	a += texture(TEXTURE, UV - vec2(0.0, step_uv.y)).a * 0.16;
	a *= tint.a;
	// White leaves the surface as it is.
	COLOR = vec4(mix(vec3(1.0), tint.rgb, a), 1.0);
}
