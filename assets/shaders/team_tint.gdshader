shader_type canvas_item;

// Unified pixel-art team tint & hue-shifted directional shading shader.
// Keeps strict nearest-neighbor pixel crispness while adding warm top-left
// highlights and cool bottom-right shadows so procedural & AI sprites cohere.

uniform sampler2D mask_tex : filter_nearest;
uniform bool has_mask = false;
uniform vec4 team_color : source_color = vec4(0.145, 0.494, 0.769, 1.0);
uniform float shading_strength : hint_range(0.0, 1.0) = 0.28;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	if (base.a < 0.5) {
		discard;
	}

	// 1. Hue-shifted team tinting on masked pixels (warmer highlights, cooler shadows)
	if (has_mask) {
		float mask_val = texture(mask_tex, UV).r;
		if (mask_val > 0.5) {
			float lum = dot(base.rgb, vec3(0.299, 0.587, 0.114));
			vec3 shadow_col = team_color.rgb * vec3(0.52, 0.54, 0.72);
			vec3 high_col = mix(team_color.rgb * 1.28, vec3(1.0, 0.96, 0.84), 0.22);
			vec3 tinted = mix(shadow_col, high_col, clamp((lum - 0.35) * 1.55, 0.0, 1.0));
			base.rgb = clamp(tinted, vec3(0.0), vec3(1.0));
		}
	}

	// 2. Subtle pixel-bevel directional shading (ignore dark 1px outline pixels)
	float lum_all = dot(base.rgb, vec3(0.299, 0.587, 0.114));
	if (lum_all > 0.14 && shading_strength > 0.001) {
		float a_up = texture(TEXTURE, UV + vec2(0.0, -TEXTURE_PIXEL_SIZE.y)).a;
		float a_left = texture(TEXTURE, UV + vec2(-TEXTURE_PIXEL_SIZE.x, 0.0)).a;
		float a_down = texture(TEXTURE, UV + vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a;
		float a_right = texture(TEXTURE, UV + vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a;

		// Subtle vertical light gradient across sprite
		float grad = mix(0.08, -0.10, UV.y) * shading_strength;
		vec3 warm_rim = vec3(1.0, 0.95, 0.82);
		vec3 cool_shd = vec3(0.14, 0.16, 0.28);

		if (a_up < 0.5 || a_left < 0.5) {
			base.rgb = mix(base.rgb, warm_rim, 0.16 * shading_strength);
		} else if (a_down < 0.5 || a_right < 0.5) {
			base.rgb = mix(base.rgb, cool_shd, 0.24 * shading_strength);
		}
		base.rgb = clamp(base.rgb + vec3(grad, grad * 0.95, grad * 0.75), vec3(0.0), vec3(1.0));
	}

	COLOR = base * v_modulate;
}
