// Nav (NavRealm): the living, as still shapes. Set on the CanvasGroup holding copies of
// their body sprites: each becomes one flat, semi-transparent fill ([fill], [alpha]),
// its edges soft and wavering and its body mottled a little, like mist in their shape.
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec4 fill : source_color = vec4(0.52, 0.56, 0.62, 1.0);
uniform float alpha : hint_range(0.0, 1.0) = 0.5;
// How far (world px) the edges waver, and how much the inside is mottled (0..1).
uniform float waver = 3.0;
uniform float mottle : hint_range(0.0, 1.0) = 0.35;
// The camera: screen px per world px, and where the world's origin is on screen (set
// every frame), so the noise stays put on the world as the view moves.
uniform float scale = 1.0;
uniform vec2 origin = vec2(0.0);

float shape_at(vec2 uv) {
	return textureLod(screen_texture, uv, 0.0).a;
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 world = (FRAGCOORD.xy - origin) / max(scale, 0.01);
	float t = TIME;
	vec2 flow = world * 0.006 + vec2(0.0, t * 0.12);
	vec2 n = vec2(texture(noise, flow).r, texture(noise, flow + vec2(0.37, 0.61)).r) - 0.5;
	vec2 uv = SCREEN_UV + n * 2.0 * waver * scale * px;
	// Soft edges: the shape blurred a little.
	float r = 2.5 * scale;
	float a = shape_at(uv) * 0.4;
	a += shape_at(uv + vec2(r, 0.0) * px) * 0.15;
	a += shape_at(uv - vec2(r, 0.0) * px) * 0.15;
	a += shape_at(uv + vec2(0.0, r) * px) * 0.15;
	a += shape_at(uv - vec2(0.0, r) * px) * 0.15;
	float wisp = texture(noise, world * 0.012 + vec2(t * 0.05, -t * 0.09)).r;
	a *= 1.0 - mottle + mottle * 2.0 * wisp;
	COLOR = vec4(fill.rgb, clamp(a, 0.0, 1.0) * alpha);
}
