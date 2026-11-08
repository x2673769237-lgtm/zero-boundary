shader_type canvas_item;

// Resolve four detail cells inside each authored pixel without changing alpha.
uniform sampler2D material_sample : filter_nearest, repeat_disable;
uniform bool use_material_sample = false;
uniform vec4 sample_region = vec4(0.0, 0.0, 1.0, 1.0);
varying vec4 sprite_tint;

void vertex() {
	sprite_tint = COLOR;
}

float luma(vec3 color) {
	return dot(color, vec3(0.2126, 0.7152, 0.0722));
}

void fragment() {
	vec2 source_coord = UV / TEXTURE_PIXEL_SIZE;
	vec2 source_pixel = floor(source_coord);
	vec2 center = (source_pixel + 0.5) * TEXTURE_PIXEL_SIZE;
	vec2 frame_origin = floor(source_pixel / 48.0) * 48.0;
	vec2 microcell = mod(floor(source_coord * 2.0), 2.0);
	vec2 side = microcell * 2.0 - 1.0;
	vec4 base = texture(TEXTURE, center);
	vec3 color = base.rgb;
	if (base.a > 0.0) {
		vec2 across_coord = clamp(source_pixel + vec2(side.x, 0.0), frame_origin, frame_origin + 47.0);
		vec2 down_coord = clamp(source_pixel + vec2(0.0, side.y), frame_origin, frame_origin + 47.0);
		vec4 across = texture(TEXTURE, (across_coord + 0.5) * TEXTURE_PIXEL_SIZE);
		vec4 down = texture(TEXTURE, (down_coord + 0.5) * TEXTURE_PIXEL_SIZE);
		vec3 corner_color = (across.rgb + down.rgb) * 0.5;
		float match_corner = 1.0 - smoothstep(0.025, 0.10, distance(across.rgb, down.rgb));
		float similar_material = 1.0 - smoothstep(0.24, 0.62, distance(corner_color, base.rgb));
		float corner = min(across.a, down.a) * match_corner * similar_material;
		color = mix(base.rgb, corner_color, corner * 0.68);
		float brightness = luma(base.rgb);
		float metal = smoothstep(0.12, 0.42, brightness) * (1.0 - smoothstep(0.63, 0.88, brightness));
		float bevel = clamp(luma(down.rgb) - brightness, -0.22, 0.22) * down.a * 0.24;
		float relief = 0.0;
		if (use_material_sample) {
			vec2 tile = (mod(source_pixel * 2.0 + microcell, 12.0) + 0.5) / 12.0;
			vec4 sample_pixel = texture(material_sample, sample_region.xy + tile * sample_region.zw);
			relief = (luma(sample_pixel.rgb) - 0.42) * sample_pixel.a * 0.14;
		}
		color *= 1.0 + metal * (bevel + relief + (0.5 - microcell.y) * 0.042);
	}
	COLOR = vec4(clamp(color, 0.0, 1.0), base.a) * sprite_tint;
}
