// Used on every piece of a head: tint, hit flash, glitch (for teleports),
// a neon cut-out outline, and a hole where the jaw sits on the upper piece.
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float glitch : hint_range(0.0, 1.0) = 0.0;
uniform vec4 outline_color : source_color = vec4(0.0, 0.94, 1.0, 1.0);
uniform float outline_px = 3.0;
uniform bool use_hole = false;
uniform vec4 hole = vec4(0.0); // x, y, w, h in UV
uniform float alpha_mult = 1.0;

#define ALPHA_AT(p) ((p).x < 0.0 || (p).y < 0.0 || (p).x > 1.0 || (p).y > 1.0 ? 0.0 : texture(TEXTURE, (p)).a)

bool in_hole(vec2 uv) {
	return use_hole && uv.x > hole.x && uv.x < hole.x + hole.z && uv.y > hole.y && uv.y < hole.y + hole.w;
}

void fragment() {
	vec2 uv = UV;
	if (glitch > 0.0) {
		float row = floor(uv.y * 48.0);
		float n = fract(sin(row * 91.7 + floor(TIME * 24.0) * 13.1) * 4375.5);
		if (n < glitch) {
			uv.x += (n - glitch * 0.5) * 0.25 * glitch;
		}
	}
	vec4 c = texture(TEXTURE, uv);
	if (in_hole(uv)) c.a = 0.0;
	c.rgb *= tint.rgb;
	if (glitch > 0.0) {
		c.r = mix(c.r, texture(TEXTURE, uv + vec2(0.02 * glitch, 0.0)).r, glitch);
		c.b = mix(c.b, texture(TEXTURE, uv - vec2(0.02 * glitch, 0.0)).b, glitch);
	}
	// Outline: transparent pixels next to opaque ones glow.
	if (c.a < 0.5 && outline_px > 0.0 && !in_hole(uv)) {
		vec2 px = TEXTURE_PIXEL_SIZE * outline_px;
		float a = 0.0;
		a = max(a, ALPHA_AT(uv + vec2(px.x, 0.0)));
		a = max(a, ALPHA_AT(uv - vec2(px.x, 0.0)));
		a = max(a, ALPHA_AT(uv + vec2(0.0, px.y)));
		a = max(a, ALPHA_AT(uv - vec2(0.0, px.y)));
		a = max(a, ALPHA_AT(uv + px * 0.7));
		a = max(a, ALPHA_AT(uv - px * 0.7));
		a = max(a, ALPHA_AT(uv + vec2(px.x, -px.y) * 0.7));
		a = max(a, ALPHA_AT(uv + vec2(-px.x, px.y) * 0.7));
		if (a > 0.5) {
			c = vec4(outline_color.rgb, outline_color.a);
		}
	}
	c.rgb = mix(c.rgb, flash_color.rgb, flash * step(0.01, c.a));
	c.a *= alpha_mult;
	COLOR = c;
}
