shader_type canvas_item;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	local = local * local * (3.0 - 2.0 * local);

	float bottom = mix(hash(cell), hash(cell + vec2(1.0, 0.0)), local.x);
	float top = mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), local.x);
	return mix(bottom, top, local.y);
}

float fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.5;
	for (int octave = 0; octave < 4; octave++) {
		value += noise(p) * amplitude;
		p = p * 2.03 + vec2(17.1, 9.2);
		amplitude *= 0.5;
	}
	return value;
}

void fragment() {
	vec2 smoke_uv = UV * vec2(3.5, 5.0);
	smoke_uv.x += sin(UV.y * 6.0 + TIME * 0.12) * 0.22;
	smoke_uv.y -= TIME * 0.045;

	float smoke_noise = fbm(smoke_uv);
	float smoke_region = smoothstep(0.05, 0.4, UV.y) * (1.0 - smoothstep(0.78, 1.0, UV.y));
	float smoke_density = smoothstep(0.32, 0.76, smoke_noise) * smoke_region;
	float fire_glow = smoothstep(0.2, 1.0, UV.y);

	vec3 orange = vec3(0.96, 0.28, 0.025);
	vec3 smoke = vec3(0.22, 0.11, 0.085);
	vec3 color = mix(orange, smoke, clamp(UV.y * 0.48 + smoke_density * 0.28, 0.0, 0.78));
	float alpha = 0.055 + fire_glow * 0.24 + smoke_density * 0.2;

	COLOR = vec4(color, alpha);
}
