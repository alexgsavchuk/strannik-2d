shader_type canvas_item;
render_mode unshaded;
// Full-screen filter that makes everything drawn below it less colorful.

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest, repeat_disable;
// 1 is the original color, 0 is black and white.
uniform float saturation : hint_range(0.0, 1.0) = 0.8;

void fragment() {
	vec3 color = textureLod(screen_texture, SCREEN_UV, 0.0).rgb;
	float gray = dot(color, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(vec3(gray), color, saturation), 1.0);
}
