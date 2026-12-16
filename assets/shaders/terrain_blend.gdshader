shader_type canvas_item;

// Pixel-locked WorldBox-style terrain renderer for Pax Cultura.
// Reads a 128x128 data texture:
//   R = terrain_id / 7.0 (0..7)
//   G = continuous elevation (0..1)
//   B = continuous moisture (0..1)
// Renders organic biome transitions, connected plateau cliffs, and unified
// multi-layered stone hills at exact 1:1 native pixel density (16px per tile).

uniform sampler2D terrain_data_tex : filter_nearest, repeat_disable;
uniform vec2 map_size = vec2(128.0, 128.0);
uniform float tile_size = 16.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec3 sample_cell(vec2 cell) {
	vec2 c = clamp(cell, vec2(0.0), map_size - vec2(1.0));
	return texture(terrain_data_tex, (c + vec2(0.5)) / map_size).rgb;
}

int decode_terrain(float r) {
	return int(floor(r * 7.0 + 0.5));
}

float sample_smooth_elev(vec2 tile_pos) {
	vec2 i = floor(tile_pos - vec2(0.5));
	vec2 f = fract(tile_pos - vec2(0.5));
	float e00 = sample_cell(i).g;
	float e10 = sample_cell(i + vec2(1.0, 0.0)).g;
	float e01 = sample_cell(i + vec2(0.0, 1.0)).g;
	float e11 = sample_cell(i + vec2(1.0, 1.0)).g;
	return mix(mix(e00, e10, f.x), mix(e01, e11, f.x), f.y);
}

void fragment() {
	// Lock every fragment to exact 1:1 world pixel grid (2048x2048 for 128x128 map)
	vec2 world_px = floor(UV * map_size * tile_size);
	vec2 tile_pos = (world_px + vec2(0.5)) / tile_size;

	// Gentle pixel-art edge warp so biomes blend softly while keeping the square tile feel
	float n1 = value_noise(world_px * 0.14);
	float n2 = value_noise(world_px * 0.31 + vec2(17.3, 9.1));
	vec2 warp = (vec2(n1, n2) - vec2(0.5)) * 0.24;
	vec2 warped_cell = floor(tile_pos + warp);

	vec3 c_data = sample_cell(warped_cell);
	int t = decode_terrain(c_data.r);
	float elev = sample_smooth_elev(tile_pos);
	float px_hash = hash21(world_px);
	float tuft_hash = hash21(floor(world_px * 0.5));

	// Neighbor elevation & terrain checks for shoreline foam and connected cliffs
	float elev_s = sample_smooth_elev(tile_pos + vec2(0.0, 0.38));
	float elev_n = sample_smooth_elev(tile_pos - vec2(0.0, 0.38));
	int t_south = decode_terrain(sample_cell(warped_cell + vec2(0.0, 1.0)).r);
	int t_north = decode_terrain(sample_cell(warped_cell - vec2(0.0, 1.0)).r);

	vec3 col = vec3(0.40, 0.58, 0.28);

	if (t == 0) {
		// DEEP WATER: rich ocean blue with subtle pixel wave glints
		col = vec3(0.114, 0.216, 0.310);
		float wave = value_noise(vec2(world_px.x * 0.08, world_px.y * 0.24));
		if (wave > 0.72) {
			col = vec3(0.145, 0.270, 0.380);
		}
	} else if (t == 1) {
		// SHALLOW WATER: turquoise shallows with crisp coastal foam where land is nearby
		col = vec3(0.200, 0.420, 0.530);
		if (elev > 0.385 || (t_north >= 2 && fract(tile_pos.y) < 0.22)) {
			col = vec3(0.390, 0.690, 0.770); // Crisp shoreline foam
		} else if (px_hash > 0.94) {
			col = vec3(0.260, 0.500, 0.610);
		}
	} else if (t == 2) {
		// WARM BEACH SAND: soft golden-tan shore with subtle warm pebbles
		col = vec3(0.865, 0.775, 0.565);
		if (elev < 0.435) {
			col = vec3(0.775, 0.660, 0.460); // Wet sand near shoreline
		} else if (px_hash > 0.91) {
			col = vec3(0.920, 0.840, 0.640);
		} else if (px_hash < 0.08) {
			col = vec3(0.760, 0.645, 0.450);
		}
	} else if (t == 3) {
		// MEADOW GRASS: warm natural sage-green (not neon lime) with subtle organic grass blades
		col = vec3(0.395, 0.585, 0.285);
		if (n1 > 0.58) {
			col = vec3(0.435, 0.620, 0.310);
		} else if (n1 < 0.30) {
			col = vec3(0.355, 0.540, 0.260);
		}
		if (px_hash > 0.945) {
			col = vec3(0.510, 0.680, 0.340); // Tiny sunlit grass tip
		} else if (px_hash < 0.045) {
			col = vec3(0.300, 0.475, 0.230); // Subtle blade shadow
		}
	} else if (t == 4) {
		// FERTILE VALLEY: lush deeper clover green with occasional tiny wildflower/clover accents
		col = vec3(0.315, 0.515, 0.255);
		if (n1 > 0.55) {
			col = vec3(0.355, 0.555, 0.275);
		} else if (n1 < 0.28) {
			col = vec3(0.275, 0.465, 0.230);
		}
		if (px_hash > 0.988) {
			col = vec3(0.940, 0.840, 0.420); // Rare tiny buttercup wildflower
		} else if (px_hash < 0.05) {
			col = vec3(0.235, 0.405, 0.205);
		}
	} else if (t == 7) {
		// MARSH / MUD: earthy damp soil with organic irregular shallow puddles (no stripes!)
		col = vec3(0.420, 0.345, 0.250);
		float puddle = value_noise(world_px * 0.17 + vec2(4.2, 8.7));
		if (puddle > 0.68) {
			col = vec3(0.265, 0.425, 0.475); // Organic shallow marsh puddle
		} else if (puddle > 0.58) {
			col = vec3(0.345, 0.280, 0.205); // Wet mud rim
		} else if (px_hash > 0.90) {
			col = vec3(0.380, 0.480, 0.255); // Mossy reed tuft
		}
	} else if (t == 6) {
		// HIGH GROUND PLATEAU: sunlit highland grass with connected stone cliff ONLY on south drop-off
		col = vec3(0.485, 0.645, 0.345);
		if (n1 > 0.56) {
			col = vec3(0.525, 0.680, 0.375);
		} else if (px_hash < 0.05) {
			col = vec3(0.425, 0.575, 0.300);
		}
		// Connected rocky cliff face strictly where High Ground meets lower terrain to the south
		if (t_south != 6 && t_south != 5) {
			float frac_y = fract(tile_pos.y + warp.y);
			if (frac_y > 0.72) {
				col = (px_hash < 0.28) ? vec3(0.340, 0.375, 0.415) : vec3(0.455, 0.490, 0.530);
			} else if (frac_y > 0.62) {
				col = vec3(0.590, 0.620, 0.655); // Cliff top rim highlight
			}
		}
	} else {
		// UNIFIED LARGE STONE HILLS (t == 5): continuous multi-layered rocky hill mass
		// Uses continuous elevation + N/S slope shading instead of repeated mini-mountains!
		float slope_s = clamp((elev - elev_s) * 18.0, -1.0, 1.0);
		float ridge = clamp((elev - 0.78) * 4.8, 0.0, 1.0);
		float rock_tex = value_noise(world_px * 0.22);

		// Base weathered hill stone (earthy slate/granite, no white snowcaps)
		vec3 stone_shadow = vec3(0.245, 0.270, 0.310);
		vec3 stone_mid = vec3(0.375, 0.405, 0.445);
		vec3 stone_lit = vec3(0.470, 0.500, 0.540);
		vec3 stone_crest = vec3(0.535, 0.565, 0.595);

		if (ridge > 0.72) {
			col = (rock_tex > 0.48) ? stone_crest : stone_lit;
		} else if (ridge > 0.35) {
			col = (slope_s > 0.22) ? stone_shadow : ((rock_tex > 0.52) ? stone_lit : stone_mid);
		} else {
			col = (slope_s > 0.16) ? stone_shadow : stone_mid;
		}

		// Crisp dark rocky cliff base along the outer southern foot of the hill
		if (t_south != 5) {
			float frac_y = fract(tile_pos.y + warp.y);
			if (frac_y > 0.76) {
				col = vec3(0.185, 0.205, 0.245);
			} else if (frac_y > 0.64) {
				col = stone_shadow;
			}
		}
		// Subtle crag highlight / fracture pixel
		if (tuft_hash > 0.92 && px_hash > 0.75) {
			col = min(col + vec3(0.05), vec3(0.62));
		} else if (tuft_hash < 0.08 && px_hash < 0.25) {
			col = max(col - vec3(0.06), vec3(0.14));
		}
	}

	COLOR = vec4(col, 1.0);
}
