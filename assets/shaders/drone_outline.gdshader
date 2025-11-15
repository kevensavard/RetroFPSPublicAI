shader_type spatial;

uniform vec3 outline_color : source_color = vec3(1.0, 0.2, 0.2);
uniform float outline_strength : hint_range(0.0, 1.0, 0.01) = 0.4;

void fragment() {
	vec3 color = ALBEDO;
	vec3 outline = mix(color, outline_color, outline_strength);
	float facing = max(0.0, dot(NORMAL, VIEW));
	ALBEDO = mix(outline, color, facing);
}

