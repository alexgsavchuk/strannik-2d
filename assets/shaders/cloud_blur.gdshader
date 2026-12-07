shader_type canvas_item;
// Sky clouds (SkyClouds): the painting softened by a small blur of `blur` screen pixels
// (13 taps: centre, an inner ring of 4 and an outer ring of 8), then multiplied by the
// sprite's modulate (tint and opacity).

uniform float blur : hint_range(0.0, 12.0) = 3.0;

void fragment() {
	vec2 r = fwidth(UV) * blur;
	vec4 sum = texture(TEXTURE, UV) * 0.16;
	vec4 inner = texture(TEXTURE, UV + vec2(r.x, 0.0) * 0.5)
		+ texture(TEXTURE, UV - vec2(r.x, 0.0) * 0.5)
		+ texture(TEXTURE, UV + vec2(0.0, r.y) * 0.5)
		+ texture(TEXTURE, UV - vec2(0.0, r.y) * 0.5);
	vec4 outer = vec4(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398 + 0.3927;
		outer += texture(TEXTURE, UV + vec2(cos(a), sin(a)) * r);
	}
	sum += inner * 0.11 + outer * 0.0505;
	COLOR = sum * COLOR;
}
