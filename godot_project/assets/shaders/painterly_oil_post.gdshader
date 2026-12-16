shader_type canvas_item;

// Full-screen "No Rest for the Wicked" Painterly Oil Post-Process Shader
// Combines velvety caramel-warm / deep-slate chiaroscuro grading, subtle Kuwahara-lite
// oil brush smoothing, tactile canvas impasto grain, and dramatic diorama vignette.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D canvas_grain_tex : repeat_enable, filter_linear;

uniform float oil_softness : hint_range(0.0, 1.0) = 0.38;
uniform float grain_strength : hint_range(0.0, 0.25) = 0.065;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.46;
uniform float warmth_highlights : hint_range(0.0, 0.5) = 0.16;
uniform float flash_intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.9, 0.7, 1.0);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;

	vec3 center = texture(screen_texture, uv).rgb;

	// Lightweight 4-quadrant painterly brush soften (eliminates harsh digital edges while keeping crisp silhouettes)
	vec3 s1 = texture(screen_texture, uv + vec2(-px.x, -px.y) * 1.35).rgb;
	vec3 s2 = texture(screen_texture, uv + vec2( px.x, -px.y) * 1.35).rgb;
	vec3 s3 = texture(screen_texture, uv + vec2(-px.x,  px.y) * 1.35).rgb;
	vec3 s4 = texture(screen_texture, uv + vec2( px.x,  px.y) * 1.35).rgb;
	vec3 oil_avg = (center * 2.0 + s1 + s2 + s3 + s4) / 6.0;
	vec3 col = mix(center, oil_avg, oil_softness);

	// Caravaggio / No Rest for the Wicked Filmic S-Curve & Warm-Highlight / Velvety-Shadow Split Toning
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 shadow_tint = vec3(0.86, 0.92, 0.98); // Cool deep pine-slate shadow
	vec3 mid_tint = vec3(1.03, 0.99, 0.93);    // Rich warm umber midtones
	vec3 hi_tint = vec3(1.12, 1.01, 0.84);     // Buttery caramel-gold sun highlights

	vec3 graded = col * mix(shadow_tint, mid_tint, smoothstep(0.08, 0.48, luma));
	graded = mix(graded, graded * hi_tint, smoothstep(0.45, 0.92, luma) * (0.65 + warmth_highlights));

	// Gentle rich oil-paint contrast curve (velvety blacks, never washed-out grey)
	graded = pow(max(graded, vec3(0.0)), vec3(1.05));
	graded = clamp(graded * 1.06, 0.0, 1.0);

	// Tactile impasto oil-canvas weave grain (stronger in midtones/shadows like real linen canvas)
	float grain = texture(canvas_grain_tex, uv * vec2(7.5, 4.2)).r - 0.5;
	graded += vec3(grain * grain_strength * (1.1 - luma * 0.45));

	// Diorama Chiaroscuro Vignette (draws eyes straight into the sunlit clearing)
	vec2 d = (uv - vec2(0.5)) * vec2(1.12, 1.0);
	float dist_sq = dot(d, d);
	float vig = 1.0 - smoothstep(0.24, 0.78, dist_sq) * vignette_strength;
	graded *= vig;

	// Combat impact / GP / J-Evade flash overlay
	graded = mix(graded, flash_color.rgb, flash_intensity * 0.42);

	COLOR = vec4(clamp(graded, 0.0, 1.0), 1.0);
}
