shader_type canvas_item;

uniform float time_scale = 0.3;
uniform vec3 color_a = vec3(0.05, 0.02, 0.12);
uniform vec3 color_b = vec3(0.08, 0.05, 0.2);
uniform vec3 color_c = vec3(0.0, 0.2, 0.4);
uniform float grain_intensity = 0.02;
uniform float dithering = 0.005;

float hash(vec2 p){
	return fract(sin(dot(p, vec2(12.9898,78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * time_scale;
	vec3 grad = mix(color_a, color_b, uv.y + sin(t + uv.x * 2.0) * 0.1);
	vec3 wave = mix(grad, color_c, sin(uv.x * 3.0 + t) * 0.5 + 0.5);
	float noise = hash(FRAGCOORD.xy + t);
	vec3 color = wave + noise * grain_intensity;
	float dither = fract(sin(dot(FRAGCOORD.xy ,vec2(12.9898,78.233))) * 43758.5453);
	color = mix(color, color - dither * dithering, 0.5);
	COLOR = vec4(color, 1.0);
}

