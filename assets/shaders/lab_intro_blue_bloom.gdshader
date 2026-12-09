shader_type canvas_item;
render_mode blend_add;

uniform vec2 center = vec2(0.5, 0.72);
uniform vec2 radius = vec2(0.42, 0.32);
uniform vec3 bloom_color = vec3(0.08, 0.35, 1.0);
uniform float intensity = 0.36;
uniform float falloff = 2.5;

void fragment() {
	vec2 ellipse_uv = (UV - center) / radius;
	float glow = exp(-dot(ellipse_uv, ellipse_uv) * falloff);
	float strength = glow * intensity;

	COLOR = vec4(bloom_color * strength, strength);
}
