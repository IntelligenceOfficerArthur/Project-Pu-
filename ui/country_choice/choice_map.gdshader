// The world on the country choice screen: painted terrain with the countries
// washed over it, borders, and the hovered and chosen countries lit up.
// country_ids: province number = red + 256 x green (0 = sea).
// palette / owners: 1024 x 1, as in the world map shader.
shader_type canvas_item;

uniform sampler2D country_ids : filter_nearest, repeat_disable;
uniform sampler2D terrain_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D palette : filter_nearest, repeat_disable;
uniform sampler2D owners : filter_nearest, repeat_disable;
uniform vec2 map_size = vec2(4096.0, 2048.0);
uniform int hovered_owner = 0;
uniform int selected_owner = 0;
uniform vec3 border_color : source_color = vec3(0.07, 0.07, 0.08);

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
	int id = id_at(uv);
	vec3 terrain = texture(terrain_tex, uv).rgb;
	vec3 col = terrain;
	int own = owner_of(id);
	if (id != 0) {
		vec3 p = texelFetch(palette, ivec2(id, 0), 0).rgb;
		float lum = dot(terrain, vec3(0.299, 0.587, 0.114));
		col = mix(terrain, p * (0.6 + 0.8 * lum), 0.6);
		if (own == selected_owner) {
			col = mix(col, vec3(1.0, 0.93, 0.62), 0.45);
		} else if (own == hovered_owner) {
			col = mix(col, vec3(1.0), 0.25);
		}
	}
	// Borders: one screen pixel wide whatever the size.
	vec2 o = max(1.0 / map_size, fwidth(uv) * 1.0);
	int n0 = id_at(uv + vec2(o.x, 0.0));
	int n1 = id_at(uv - vec2(o.x, 0.0));
	int n2 = id_at(uv + vec2(0.0, o.y));
	int n3 = id_at(uv - vec2(0.0, o.y));
	if (n0 != id || n1 != id || n2 != id || n3 != id) {
		bool coast = id == 0 || n0 == 0 || n1 == 0 || n2 == 0 || n3 == 0;
		bool country_border = owner_of(n0) != own || owner_of(n1) != own || owner_of(n2) != own || owner_of(n3) != own;
		bool chosen_edge = own == selected_owner || owner_of(n0) == selected_owner || owner_of(n1) == selected_owner
				|| owner_of(n2) == selected_owner || owner_of(n3) == selected_owner;
		if (country_border && chosen_edge && selected_owner != 0) {
			col = vec3(0.55, 0.10, 0.10);
		} else {
			col = mix(col, border_color, coast ? 0.6 : (country_border ? 0.85 : 0.0));
		}
	}
	COLOR = vec4(col, 1.0);
}
