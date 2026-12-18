shader_type canvas_item;

void fragment() {
	vec2 p = UV - vec2(0.43, 0.41);
	float light = smoothstep(0.0, 0.79, length(p));
	vec3 base = mix(vec3(0.108, 0.295, 0.277), vec3(0.045, 0.168, 0.171), light);
	float grain = fract(52.982 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711, 0.00584))));
	COLOR = vec4(base + (grain - 0.5) * 0.036, 1.0);
}
