shader_type canvas_item;
render_mode unshaded;

uniform int pixel_scale : hint_range(1, 8, 1) = 1;
uniform float blur_strength : hint_range(0.0, 1.0, 0.01) = 0.02;
uniform vec2 viewport_size = vec2(640.0, 480.0);
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;

void fragment() {
	vec2 resolution = viewport_size / float(max(pixel_scale, 1));
	vec2 base_uv = floor(SCREEN_UV * resolution) / resolution;

	vec4 color = texture(SCREEN_TEXTURE, base_uv);
	vec2 offset = SCREEN_PIXEL_SIZE * blur_strength;
	color += texture(SCREEN_TEXTURE, base_uv + vec2(offset.x, 0.0));
	color += texture(SCREEN_TEXTURE, base_uv - vec2(offset.x, 0.0));
	color += texture(SCREEN_TEXTURE, base_uv + vec2(0.0, offset.y));
	color += texture(SCREEN_TEXTURE, base_uv - vec2(0.0, offset.y));
	color /= 5.0;

	float scanline = 0.95 + 0.05 * sin(base_uv.y * viewport_size.y);
	COLOR = vec4(color.rgb * scanline, color.a);
}

