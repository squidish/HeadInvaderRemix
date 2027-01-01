// Full-screen synthwave backdrop: gradient sky, stars, striped sun and a
// scrolling perspective grid. "danger" tints it red as the head gets close.
shader_type canvas_item;

uniform float speed = 1.0;
uniform float danger : hint_range(0.0, 1.0) = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec4 grid_color : source_color = vec4(1.0, 0.17, 0.84, 1.0);
uniform vec4 grid_color_2 : source_color = vec4(0.0, 0.94, 1.0, 1.0);
uniform float aspect = 1.7778;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float horizon = 0.56;
	vec3 col;
	vec4 gc = mix(grid_color, vec4(1.0, 0.1, 0.1, 1.0), danger);
	if (uv.y < horizon) {
		float t = uv.y / horizon;
		col = mix(vec3(0.02, 0.0, 0.07), vec3(0.32, 0.02, 0.36), pow(t, 2.2));
		col = mix(col, vec3(0.45, 0.02, 0.05) * (0.2 + t), danger * 0.6);
		// Twinkling stars.
		vec2 cell = floor(uv * vec2(220.0, 120.0));
		float r = hash(cell);
		if (r > 0.993) {
			float tw = 0.5 + 0.5 * sin(TIME * 2.5 + r * 80.0);
			col += vec3(0.8, 0.85, 1.0) * tw * (1.0 - t);
		}
		// Sun, with stripes cut out of its lower half.
		vec2 sp = (uv - vec2(0.5, horizon - 0.03)) * vec2(aspect, 1.0);
		float d = length(sp);
		float sun_r = 0.2 + pulse * 0.01;
		vec3 sun_col = mix(vec3(1.0, 0.92, 0.35), vec3(1.0, 0.15, 0.55), clamp((uv.y - (horizon - 0.23)) / 0.2, 0.0, 1.0));
		float cut = smoothstep(horizon - 0.16, horizon, uv.y);
		float stripe = fract(uv.y * 34.0 - TIME * 0.35);
		if (d < sun_r && stripe > cut * 0.75) {
			col = sun_col;
		}
		col += sun_col * 0.35 * exp(-max(d - sun_r, 0.0) * 9.0) * (1.0 - step(d, sun_r));
	} else {
		float y = uv.y - horizon;
		float z = 0.09 / max(y, 0.0005);
		float x = (uv.x - 0.5) * z * 9.0;
		float zz = z + TIME * speed * 0.9;
		float gx = abs(fract(x) - 0.5);
		float gz = abs(fract(zz) - 0.5);
		float lx = 1.0 - smoothstep(0.0, fwidth(x) * 1.5, 0.5 - gx);
		float lz = 1.0 - smoothstep(0.0, fwidth(zz) * 1.5, 0.5 - gz);
		float line = max(lx, lz);
		float fade = smoothstep(0.0, 0.2, y);
		col = mix(vec3(0.03, 0.0, 0.07), vec3(0.1, 0.0, 0.15), y * 2.0);
		vec3 lc = mix(gc.rgb, grid_color_2.rgb, smoothstep(0.0, 0.45, y) * 0.5);
		col += lc * line * (0.35 + 0.9 * fade) * (1.0 + pulse);
		// Haze along the horizon.
		col += gc.rgb * 0.5 * exp(-y * 40.0);
	}
	COLOR = vec4(col, 1.0);
}
