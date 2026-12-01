shader_type canvas_item;
// The bulging glass of the title CRT (crt_title.gdshader), alone, laid over
// the in-game CRT (crt.gdshader) as a second pass, so the game keeps its own
// look (author: the title's "pot-bellied telly" everywhere, shaders unchanged).
// Same numbers as the title: curve 0.035, rounded corners 0.035.
// Note: the curve is only visual; mouse clicks use the flat picture.

uniform sampler2D screen_near : hint_screen_texture, filter_nearest;
uniform vec2 art_size = vec2(960.0, 540.0);
uniform float curve = 0.035;
uniform float corner = 0.035;

vec2 bend(vec2 uv) {
	vec2 c = uv - 0.5;
	c *= 1.0 + curve * dot(c, c) * 4.0;
	return c / (1.0 + curve) + 0.5;
}

void fragment() {
	vec2 uv = bend(SCREEN_UV);
	vec3 col = texture(screen_near, uv).rgb;
	vec2 q = abs(uv - 0.5) * vec2(art_size.x / art_size.y, 1.0);
	vec2 lim = vec2(0.5 * art_size.x / art_size.y, 0.5) - corner;
	float dist = length(max(q - lim, 0.0)) - corner;
	col *= 1.0 - smoothstep(-0.002, 0.002, dist);
	COLOR = vec4(col, 1.0);
}
