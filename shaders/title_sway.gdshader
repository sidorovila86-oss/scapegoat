shader_type canvas_item;
// Title picture (320x180): small parts move by whole art pixels, and the
// picture sinks into darkness at the top and the edges (for the logo and menu).
// Each zone is a rectangle and one colour: inside the rectangle every pixel that
// is (or will be) that colour is taken from the shifted picture, so the figure
// moves with its inner lines and the gap shows what was next to it.

const int N = 8;
uniform vec2 art_size = vec2(320.0, 180.0);
uniform int count = 0;
uniform vec4 rects[N];    // x0, y0, x1, y1 in art pixels
uniform vec4 cols[N];     // the zone's colour, 0..1
uniform vec4 motion[N];   // amp x, amp y, speed, phase
uniform vec4 anchor[N];   // x, y, length (0 = whole zone moves), mode (0 sway, 1 breath, 2 gust)
uniform vec4 gust[N];     // mode 2: period (s), duration (s)

// spilled wine (the red of the picture): it doesn't grow, it flows: bands of
// a darker shade run slowly away from where it comes from (2 tones)
uniform vec3 wine = vec3(0.847, 0.227, 0.204);    // d83a34
uniform vec3 wine_lo = vec3(0.62, 0.15, 0.19);   // a darker, wine-ish shade
uniform vec2 cup = vec2(172.0, 117.0);           // the tipped goblet's mouth
uniform vec2 hand = vec2(147.0, 96.0);           // the trickle down the king's hand
uniform float flow_speed = 0.7;
uniform float flow_band = 0.22;                  // bands per art pixel (x 2pi)

uniform vec3 dark = vec3(0.114, 0.039, 0.063);   // the background colour
uniform float top_dark = 0.75;     // how dark the very top gets
uniform float top_reach = 0.42;    // down to this part of the height
uniform float edge_dark = 0.6;     // corners and sides
uniform float steps = 5.0;         // darkness bands, dithered between

vec4 at(sampler2D tex, vec2 p) {
	return texture(tex, (p + 0.5) / art_size);
}

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i]) + 0.5) / 16.0;
}

void fragment() {
	vec2 p = floor(UV * art_size);
	vec4 c = at(TEXTURE, p);
	for (int i = 0; i < N; i++) {
		if (i >= count) {
			break;
		}
		vec4 r = rects[i];
		if (p.x < r.x || p.y < r.y || p.x >= r.z || p.y >= r.w) {
			continue;
		}
		float w = 1.0;
		if (anchor[i].z > 0.0) {
			w = clamp(distance(p, anchor[i].xy) / anchor[i].z, 0.0, 1.0);
		}
		float s = sin(TIME * motion[i].z + motion[i].w);
		if (anchor[i].w > 1.5) {
			float local = mod(TIME + motion[i].w, gust[i].x);
			if (local > gust[i].y) {
				continue;
			}
			s = sin(local * motion[i].z) * sin(3.14159 * local / gust[i].y);
		} else if (anchor[i].w > 0.5) {
			s = 0.5 + 0.5 * s;
		}
		vec2 off = floor(motion[i].xy * s * w + 0.5);
		if (off == vec2(0.0)) {
			continue;
		}
		vec4 src = at(TEXTURE, p - off);
		vec3 k = cols[i].rgb;
		if (distance(src.rgb, k) < 0.03 || distance(c.rgb, k) < 0.03) {
			c = src;
		}
	}

	if (distance(c.rgb, wine) < 0.03) {
		vec2 src = p.x < 152.0 ? hand : cup;
		float d = distance(p, src);
		float jitter = sin(p.x * 0.45 + p.y * 0.3) * 0.7 + sin(p.y * 0.5 - p.x * 0.25) * 0.5;
		float wave = sin(d * flow_band - TIME * flow_speed + jitter);
		if (wave > 0.75) {
			c.rgb = wine_lo;   // one slow darker ripple, no highlights (author: it's wine, not blood)
		}
	}

	// darkness: top band + soft edges, in dithered steps of whole art pixels
	vec2 uv = (p + 0.5) / art_size;
	float top = top_dark * pow(clamp(1.0 - uv.y / top_reach, 0.0, 1.0), 1.4);
	vec2 d = (uv - 0.5) * vec2(1.0, 1.3);
	float edge = edge_dark * smoothstep(0.3, 0.72, length(d));
	float shade = (1.0 - top) * (1.0 - edge);
	shade = clamp(floor(shade * steps + bayer4(p)) / steps, 0.0, 1.0);
	c.rgb = mix(dark, c.rgb, shade);
	COLOR = c;
}
