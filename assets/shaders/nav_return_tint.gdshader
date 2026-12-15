// Coming back from Nav (the test level): over the world, under the HUD, the view starts
// in Nav's blue and fades to its own colours ([strength] 1 .. 0).
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec4 tint : source_color = vec4(0.62, 0.72, 0.92, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 c = texture(screen_texture, SCREEN_UV).rgb;
	float light = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 nav = tint.rgb * (0.4 + light * 1.2);
	COLOR = vec4(mix(c, nav, strength), 1.0);
}
