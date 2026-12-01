// World map in the style of a relief atlas: hillshaded terrain, muted country
// colours laid over it, dark borders, optional diagonal hatching.
//
// country_ids: each pixel's red channel = country region index / 255 (0 = sea).
// palette:     256 x 1 texture; pixel i = colour of region i, alpha > 0.5 = hatched.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D heightmap : filter_linear, repeat_disable;
uniform sampler2D country_ids : filter_nearest, repeat_disable;
uniform sampler2D palette : filter_nearest, repeat_disable;
uniform vec2 map_size = vec2(2048.0, 1024.0);

uniform float relief_strength = 16.0;
uniform float color_strength = 0.7;
// Border width in screen pixels (stays crisp at every zoom level).
uniform float border_width = 1.1;
uniform vec3 sea_color : source_color = vec3(0.235, 0.267, 0.298);
uniform vec3 land_base : source_color = vec3(0.70, 0.69, 0.66);
uniform vec3 border_color : source_color = vec3(0.07, 0.07, 0.08);
uniform vec3 hatch_color : source_color = vec3(0.86, 0.20, 0.20);
uniform float hatch_frequency = 260.0;
uniform int hovered_id = 0;
uniform int selected_id = 0;

int id_at(vec2 uv) {
	return int(round(texture(country_ids, uv).r * 255.0));
}

void fragment() {
	vec2 uv = UV;
	vec2 texel = 1.0 / map_size;
	int id = id_at(uv);

	// Relief: surface normal from height differences, lit from the north-west.
	float hl = texture(heightmap, uv - vec2(texel.x, 0.0)).r;
	float hr = texture(heightmap, uv + vec2(texel.x, 0.0)).r;
	float hu = texture(heightmap, uv - vec2(0.0, texel.y)).r;
	float hd = texture(heightmap, uv + vec2(0.0, texel.y)).r;
	vec3 normal = normalize(vec3((hl - hr) * relief_strength, (hu - hd) * relief_strength, 1.0));
	float light = clamp(dot(normal, normalize(vec3(-0.55, -0.55, 0.62))), 0.0, 1.0);
	float h = texture(heightmap, uv).r;

	vec3 col;
	if (id == 0) {
		// Sea: flat and dark, slightly lighter in the shallows.
		col = sea_color * (0.85 + 0.35 * smoothstep(0.25, 0.45, h));
	} else {
		vec4 p = texelFetch(palette, ivec2(id, 0), 0);
		col = mix(land_base, p.rgb, color_strength);
		col *= 0.32 + 0.95 * light;
		if (p.a > 0.5) {
			// Anti-aliased stripes; when zoomed far out they blend into an even tint
			// instead of flickering.
			float aspect = map_size.x / map_size.y;
			float c = (uv.x * aspect + uv.y) * hatch_frequency;
			float w = fwidth(c);
			float stripe = smoothstep(0.1 - w, 0.1 + w, abs(fract(c) - 0.5) * 2.0 - 0.45);
			stripe = mix(stripe, 0.75, clamp(w * 1.5 - 0.3, 0.0, 1.0));
			col = mix(col, hatch_color, stripe * 0.6);
		}
		if (id == selected_id) {
			col = mix(col, vec3(1.0), 0.28);
		} else if (id == hovered_id) {
			col = mix(col, vec3(1.0), 0.14);
		}
	}

	// Borders and coastlines: a neighbouring pixel belongs to another region.
	vec2 o = max(texel, fwidth(uv) * border_width);
	int n0 = id_at(uv + vec2(o.x, 0.0));
	int n1 = id_at(uv - vec2(o.x, 0.0));
	int n2 = id_at(uv + vec2(0.0, o.y));
	int n3 = id_at(uv - vec2(0.0, o.y));
	bool differs = n0 != id || n1 != id || n2 != id || n3 != id;
	if (differs) {
		bool coast = id == 0 || n0 == 0 || n1 == 0 || n2 == 0 || n3 == 0;
		col = mix(col, border_color, coast ? 0.55 : 0.85);
	}

	ALBEDO = col;
}
