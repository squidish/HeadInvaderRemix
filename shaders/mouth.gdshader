// The inside of the mouth: a dark silhouette of the jaw piece, revealed when
// the jaw opens. Glows when the head is about to attack.
shader_type canvas_item;

uniform vec4 inner : source_color = vec4(0.1, 0.0, 0.03, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.2, 0.5, 1.0);
uniform float glow = 0.3;
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0); // jaw rect in UV

void fragment() {
	float a = texture(TEXTURE, UV).a;
	vec2 local = (UV - region.xy) / region.zw;
	float centre = 1.0 - clamp(length((local - vec2(0.5, 0.35)) * vec2(1.0, 1.6)) * 1.6, 0.0, 1.0);
	vec3 col = mix(inner.rgb, glow_color.rgb, glow * centre);
	COLOR = vec4(col, step(0.5, a));
}
