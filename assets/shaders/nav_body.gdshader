// Nav: the player's body, where his soul must return (NavRealm). On a CanvasGroup of
// copies of the body's sprites, drawn over Nav's look: the body shows bright and pale,
// most of its colour washed toward a glowing white, gently pulsing, with a soft glow
// around its shape.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec4 glow_color : source_color = vec4(0.9, 0.95, 1.0, 1.0);
// How far its colours are washed toward glow_color (0 its own .. 1 all glow), and how
// bright it is.
uniform float whiten : hint_range(0.0, 1.0) = 0.55;
uniform float brightness = 1.3;
// 0..1 times its strength, set each frame (a slow pulse).
uniform float pulse = 1.0;
// The glow around its shape: strength and reach (px).
uniform float aura : hint_range(0.0, 1.0) = 0.6;
uniform float aura_radius = 16.0;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec4 c = textureLod(screen_texture, SCREEN_UV, 0.0);
	if (c.a > 0.0001) {
		c.rgb /= c.a;  // the group's buffer is premultiplied
	}
	float light = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	vec3 color = mix(c.rgb, glow_color.rgb * (0.55 + light * 0.9), whiten) * brightness * mix(0.85, 1.1, pulse);
	float a = c.a;
	// A soft (roughly gaussian) blur of its shape: two rings of 12 taps.
	float glow = 0.0;
	for (int i = 0; i < 12; i++) {
		float angle = float(i) * 0.5236;
		vec2 dir = vec2(cos(angle), sin(angle)) * aura_radius * px;
		glow += textureLod(screen_texture, SCREEN_UV + dir * 0.45, 0.0).a * 0.6;
		glow += textureLod(screen_texture, SCREEN_UV + dir, 0.0).a * 0.25;
	}
	glow = clamp(glow / 10.2, 0.0, 1.0) * aura * mix(0.7, 1.0, pulse);
	float out_a = a + glow * (1.0 - a);
	vec3 out_rgb = (color * a + glow_color.rgb * glow * (1.0 - a)) / max(out_a, 0.0001);
	COLOR = vec4(out_rgb, out_a);
}
