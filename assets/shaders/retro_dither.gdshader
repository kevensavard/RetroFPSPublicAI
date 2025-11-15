shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color;
uniform vec4 albedo_color : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform float color_steps : hint_range(2.0, 32.0, 1.0) = 8.0;
uniform float jitter_strength : hint_range(0.0, 0.1, 0.001) = 0.008;
uniform float crt_warp : hint_range(0.0, 0.02, 0.001) = 0.003;

float bayer4(vec2 coord) {
	vec2 tiles = mod(coord, 4.0);
	float value = tiles.x + tiles.y * 4.0;
	return (value / 16.0) - 0.5;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	float n = hash(VERTEX.xz + vec2(TIME, -TIME));
	float offset = (n - 0.5) * jitter_strength;
	VERTEX += NORMAL * offset;
}

void fragment() {
	vec2 screen_uv = SCREEN_UV;
	vec2 pixel_pos = screen_uv * VIEWPORT_SIZE;
	vec3 sampled = texture(albedo_tex, UV).rgb * albedo_color.rgb;
	float dither = bayer4(pixel_pos);
	vec3 quant = floor(sampled * color_steps + dither) / color_steps;
	vec2 warp = (screen_uv - 0.5);
	warp *= warp * crt_warp * VIEWPORT_SIZE.x;
	ALBEDO = quant * (1.0 - dot(warp, warp));
	ALPHA = albedo_color.a;
}

