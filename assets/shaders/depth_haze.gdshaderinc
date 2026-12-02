// Fades things into the sky behind them by distance. Provides fragment() and light().

#include "sky_common.gdshaderinc"

// 0 is on the play plane, 1 is lost in the sky.
uniform float haze_amount : hint_range(0.0, 1.0) = 0.0;
// The CanvasModulate color. It multiplies the result later, so the sky part is divided by it here.
uniform vec4 world_tint : source_color = vec4(1.0);

varying vec3 lit_color;

vec3 haze_color(vec2 screen_uv) {
	if (haze_amount <= 0.0) {
		return vec3(0.0);
	}
	vec3 sky = add_sun_glow(painted_sky(screen_uv), screen_uv);
	return sky / max(world_tint.rgb, vec3(0.05)) * haze_amount;
}

void fragment() {
	// Only the object's own share of the color reacts to lights.
	lit_color = COLOR.rgb * (1.0 - haze_amount);
	COLOR.rgb = lit_color + haze_color(SCREEN_UV);
}

void light() {
	LIGHT = vec4(lit_color * LIGHT_COLOR.rgb * LIGHT_ENERGY, LIGHT_COLOR.a);
}
