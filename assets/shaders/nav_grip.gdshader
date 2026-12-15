// Nav, while the souls of the slain hold the player's soul (NavRealm): over everything
// but the HUD and the pointer (souls and sprites included), the view darkens, overall and
// more toward the edges, as the soul's life drains ([grip] 0..1: 1 - life left).
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float grip : hint_range(0.0, 1.0) = 0.0;
// How dark it gets overall, and how much darker toward the edges, at full grip.
uniform float dim = 0.6;
uniform float edge = 0.85;

void fragment() {
	vec3 c = texture(screen_texture, SCREEN_UV).rgb;
	// The dark closes in from the edges as the grip grows.
	vec2 from_middle = (SCREEN_UV - 0.5) * vec2(1.6, 1.0);
	float outer = smoothstep(0.75 - grip * 0.45, 0.95 - grip * 0.2, length(from_middle) * 1.4);
	c *= (1.0 - grip * dim) * (1.0 - outer * edge * grip);
	COLOR = vec4(c, 1.0);
}
