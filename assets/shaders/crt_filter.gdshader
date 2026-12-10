shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform float scanline_opacity : hint_range(0.0, 1.0) = 0.35;
uniform float scanline_count : hint_range(50.0, 1000.0) = 240.0;
uniform float aberration : hint_range(0.0, 0.02) = 0.003;
uniform float brightness : hint_range(0.5, 2.0) = 1.15;

void fragment() {
	vec2 uv = SCREEN_UV;
	float r = texture(screen_texture, uv + vec2(aberration, 0.0)).r;
	float g = texture(screen_texture, uv).g;
	float b = texture(screen_texture, uv - vec2(aberration, 0.0)).b;
	vec3 col = vec3(r, g, b);

	float scanline = sin(uv.y * scanline_count * PI * 2.0) * 0.5 + 0.5;
	col *= 1.0 - (scanline * scanline_opacity);

	COLOR = vec4(col * brightness, 1.0);
}
