// Post-process over the whole screen: chromatic aberration, scanlines,
// a cheap bloom and a vignette. "shake" adds extra colour fringing on impacts.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float scanlines : hint_range(0.0, 1.0) = 0.22;
uniform float aberration = 1.2;
uniform float shake = 0.0;
uniform float vignette = 0.45;
uniform float bloom = 0.55;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	// Very slight barrel curve.
	uv = 0.5 + c * (1.0 + 0.025 * dot(c, c));
	float a = (aberration + shake * 8.0) * SCREEN_PIXEL_SIZE.x;
	vec3 col;
	col.r = texture(screen_tex, uv + vec2(a, 0.0)).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - vec2(a, 0.0)).b;
	vec3 glow = textureLod(screen_tex, uv, 3.0).rgb + textureLod(screen_tex, uv, 5.0).rgb;
	col += max(glow * 0.5 - 0.35, vec3(0.0)) * bloom;
	float line = 0.5 + 0.5 * sin(FRAGCOORD.y * 3.14159 * 0.66);
	col *= 1.0 - scanlines * line;
	col *= 1.0 - vignette * dot(c, c) * 2.0;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		col = vec3(0.0);
	}
	COLOR = vec4(col, 1.0);
}
