// World map in the style of a relief atlas: painted, hillshaded terrain with
// country colours washed over it, dark borders, optional diagonal hatching.
//
// country_ids: each pixel's province number = red + 256 x green (0 = sea).
// palette:     1024 x 1 texture; pixel i = colour of region i, alpha > 0.5 = hatched.
// owners:      1024 x 1 texture; pixel i = number of the country owning region i
//              (red + 256 x green).
//              Borders between countries are strong; between provinces of one
//              country, faint.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D heightmap : filter_linear, repeat_disable;
// terrain: painted biomes (forest, steppe, desert, tundra, rock, snow) and sea depth.
uniform sampler2D terrain_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D country_ids : filter_nearest, repeat_disable;
uniform sampler2D palette : filter_nearest, repeat_disable;
uniform sampler2D owners : filter_nearest, repeat_disable;
uniform vec2 map_size = vec2(2048.0, 1024.0);

uniform float relief_strength = 16.0;
uniform float color_strength = 0.62;
// Terrain mode: colour the land by height and latitude instead of the palette.
uniform bool terrain_mode = false;
// Border width in screen pixels (stays crisp at every zoom level).
uniform float border_width = 1.1;
uniform vec3 sea_color : source_color = vec3(0.16, 0.27, 0.40);
uniform vec3 border_color : source_color = vec3(0.07, 0.07, 0.08);
uniform vec3 hatch_color : source_color = vec3(0.86, 0.20, 0.20);
uniform float hatch_frequency = 260.0;
uniform int hovered_owner = 0;
uniform int selected_owner = 0;

int id_at(vec2 uv) {
	vec4 t = texture(country_ids, uv);
	return int(round(t.r * 255.0)) + 256 * int(round(t.g * 255.0));
}

int owner_of(int id) {
	if (id == 0) {
		return 0;
	}
	vec4 t = texelFetch(owners, ivec2(id, 0), 0);
	return int(round(t.r * 255.0)) + 256 * int(round(t.g * 255.0));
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

	vec3 terrain = texture(terrain_tex, uv).rgb;
	vec3 col;
	if (id == 0) {
		// Sea: the painted depth gradient, gently shaded.
		col = terrain * (0.92 + 0.12 * light);
	} else {
		vec4 p = texelFetch(palette, ivec2(id, 0), 0);
		vec3 relief = terrain * (0.50 + 0.70 * light);
		if (terrain_mode) {
			col = relief;
		} else {
			// The country colour laid over the land like a wash: forests,
			// deserts and mountains still show through.
			float lum = dot(relief, vec3(0.299, 0.587, 0.114));
			vec3 tinted = p.rgb * (0.55 + 0.75 * lum) * (0.70 + 0.45 * light);
			col = mix(relief, tinted, color_strength);
		}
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
		int own = owner_of(id);
		if (own == selected_owner) {
			col = mix(col, vec3(1.0), 0.28);
		} else if (own == hovered_owner) {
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
		int own = owner_of(id);
		bool coast = id == 0 || n0 == 0 || n1 == 0 || n2 == 0 || n3 == 0;
		bool country_border = owner_of(n0) != own || owner_of(n1) != own || owner_of(n2) != own || owner_of(n3) != own;
		float strength = coast ? 0.7 : (country_border ? 0.95 : 0.18);
		col = mix(col, border_color, strength);
	}

	ALBEDO = col;
}
