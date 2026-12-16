shader_type canvas_item;
render_mode blend_add;

// Animated Caramel-Gold Volumetric Sunbeams (God-Rays) slicing through dark pine canopy
uniform vec4 ray_color : source_color = vec4(1.0, 0.78, 0.42, 0.28);
uniform float ray_angle : hint_range(-1.5, 1.5) = -0.58;
uniform float ray_speed : hint_range(0.0, 2.0) = 0.22;
uniform float ray_density : hint_range(1.0, 14.0) = 5.5;

void fragment() {
	vec2 uv = UV;
	// Rotate coordinates to match diagonal golden-hour sunbeams from top-left
	float c = cos(ray_angle);
	float s = sin(ray_angle);
	vec2 ruv = vec2(uv.x * c - uv.y * s, uv.x * s + uv.y * c);

	float t = TIME * ray_speed;
	float wave1 = sin(ruv.x * ray_density * 6.2831 + t) * 0.5 + 0.5;
	float wave2 = sin(ruv.x * ray_density * 11.4 - t * 0.7 + 1.3) * 0.5 + 0.5;
	float shafts = pow(wave1 * 0.65 + wave2 * 0.35, 2.2);

	// Soft vertical & horizontal fade so beams dissolve naturally into the glade
	float v_fade = smoothstep(0.0, 0.18, uv.y) * (1.0 - smoothstep(0.45, 0.98, uv.y));
	float h_fade = smoothstep(0.02, 0.25, uv.x) * (1.0 - smoothstep(0.62, 0.96, uv.x));
	float alpha = shafts * v_fade * h_fade * ray_color.a;

	COLOR = vec4(ray_color.rgb, alpha);
}
