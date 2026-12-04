shader_type canvas_item;
// A white band sweeping diagonally across a sprite's shape (its alpha), like the coins'
// shimmer. ItemShimmer draws the held sword's texture with this and moves `band` from -1.2
// to 1.2 over the sweep.

uniform float band = -2.0;
uniform float width = 0.22;
uniform float strength = 0.8;
// The texture region drawn, as UV rect (position, size), so the band spans the sprite.
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);

void fragment() {
	vec2 uv = (UV - region.xy) / max(region.zw, vec2(0.0001));
	float d = (uv.x + uv.y) - 1.0;  // -1 at one corner, 1 at the opposite one
	float b = 1.0 - smoothstep(0.0, width, abs(d - band));
	COLOR = vec4(1.0, 1.0, 1.0, texture(TEXTURE, UV).a * b * strength);
}
