shader_type canvas_item;
// The screen blood flash (ScreenBlood): the splats of the texture (alpha 0.5..1 over its
// faint 0.5 wash) at full strength, the wash at `wash`, thinner in the middle of the screen
// (`center_clear`) so the fight stays readable, all scaled by `intensity`.

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float wash : hint_range(0.0, 1.0) = 0.12;
uniform float center_clear : hint_range(0.0, 1.0) = 0.25;
// The texture is a light salmon red: drawn in this darker blood colour instead.
uniform vec4 blood_color : source_color = vec4(0.5, 0.03, 0.03, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float splat = clamp((c.a - 0.5) / 0.5, 0.0, 1.0);
	float a = max(splat, c.a * wash);
	vec2 d = (UV - 0.5) * vec2(1.6, 1.0);
	float edge = mix(center_clear, 1.0, smoothstep(0.15, 0.75, length(d)));
	COLOR = vec4(blood_color.rgb, a * edge * intensity);
}
