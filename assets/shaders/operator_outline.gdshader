shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(0.68, 0.78, 0.90, 0.66);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.1) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		float na = max(
			max(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
			max(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a)
		);
		if (na > 0.2) {
			COLOR = outline_color;
		} else {
			COLOR = vec4(0.0);
		}
	} else {
		COLOR = vec4(clamp(COLOR.rgb * vec3(1.10, 1.16, 1.26) + vec3(0.04, 0.06, 0.10) * COLOR.a, 0.0, 1.0), COLOR.a);
	}
}
