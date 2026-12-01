shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 point = (SCREEN_UV - vec2(0.5)) * vec2(aspect, 1.0);
	float radius = length(point);
	float eased = progress * progress * (3.0 - 2.0 * progress);
	float influence = 1.0 - smoothstep(0.0, 0.95, radius);
	float angle = atan(point.y, point.x);
	float twist = eased * (1.2 + 7.2 * influence) * influence;
	float rotation_sin = sin(twist);
	float rotation_cos = cos(twist);
	vec2 warped = vec2(
		point.x * rotation_cos - point.y * rotation_sin,
		point.x * rotation_sin + point.y * rotation_cos
	);
	float compression = 1.0 - eased * 0.88 * influence;
	vec2 radial = point / max(radius, 0.0001);
	float ripple = sin(radius * 34.0 - eased * 20.0 + angle * 2.0) * 0.018 * eased * influence;
	warped = warped * compression + radial * ripple;
	vec2 source_uv = warped / vec2(aspect, 1.0) + vec2(0.5);
	vec3 scene_color = texture(screen_texture, clamp(source_uv, vec2(0.001), vec2(0.999))).rgb;

	float liquid_pattern = 0.5 + 0.5 * sin(angle * 3.0 + radius * 24.0 - eased * 17.0);
	vec3 potion_color = mix(vec3(0.12, 0.025, 0.22), vec3(0.34, 0.055, 0.20), liquid_pattern);
	vec3 color = mix(scene_color, potion_color, eased * 0.48);

	float rim_radius = mix(0.72, 0.20, eased) + sin(angle * 4.0 - eased * 13.0) * 0.025;
	float cauldron_rim = exp(-pow((radius - rim_radius) * 23.0, 2.0));
	color += vec3(1.0, 0.42, 0.12) * cauldron_rim * eased * 0.42;

	float bubbles = 0.0;
	for (int i = 0; i < 5; i++) {
		float index = float(i);
		float bubble_angle = index * 1.256637 + eased * 4.5;
		float bubble_radius = 0.12 + 0.06 * sin(index * 5.7 + eased * 10.0);
		vec2 bubble_center = vec2(cos(bubble_angle), sin(bubble_angle)) * bubble_radius;
		float bubble_distance = length(point - bubble_center);
		bubbles += 1.0 - smoothstep(0.016, 0.032, bubble_distance);
	}
	color += vec3(0.45, 0.82, 1.0) * bubbles * eased * 0.20;

	float darken = smoothstep(0.72, 1.0, progress);
	color = mix(color, vec3(0.012, 0.004, 0.025), darken * 0.96);
	COLOR = vec4(color, 1.0);
}
