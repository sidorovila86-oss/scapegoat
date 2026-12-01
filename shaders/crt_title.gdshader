shader_type canvas_item;
// Title screen CRT (the game itself uses crt.gdshader), old-school: a slightly curved glass with rounded corners,
// thick scanlines on a coarse virtual raster (scan_lines rows for the whole
// screen, so they look the same at any window size), an RGB aperture grille,
// a warm glow, vignette. Colour grading as the author chose (He Is Coming palette).
// Brighter pixels get fatter beams, so light "bleeds" over the dark gaps.
// Note: the curve is only visual; mouse clicks use the flat picture (keep curve small).

uniform sampler2D screen_near : hint_screen_texture, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 art_size = vec2(960.0, 540.0);   // game resolution in art pixels
uniform vec3 warm = vec3(1.02, 1.0, 0.95);   // grading of dull pixels
uniform float vivid_boost = 1.03;             // hero colours
uniform float glow = 0.1;
uniform float glow_radius = 3.0;              // in art pixels
uniform vec3 glow_tint = vec3(1.0, 0.85, 0.8);
uniform vec3 pool = vec3(0.0);  // warm light in the centre
uniform float vignette = 0.2;
uniform float split_px = 1.0;                 // red/blue offset in whole screen pixels
uniform float scan_lines = 180.0;             // rows of the virtual raster (title art is 180 tall)
uniform float scan_depth = 0.75;              // how dark the gap between rows gets
uniform float beam_thin = 0.2;               // beam half-width for dark pixels (of a row)
uniform float beam_fat = 0.34;                // ... and for bright ones
uniform float mask = 0.16;                    // RGB aperture grille strength
uniform float curve = 0.035;                  // glass curvature
uniform float corner = 0.035;                 // rounded corner radius (of the height)
uniform float brightness = 1.42;              // makes up for the dark gaps and the mask

vec2 bend(vec2 uv) {
	vec2 c = uv - 0.5;
	c *= 1.0 + curve * dot(c, c) * 4.0;
	return c / (1.0 + curve) + 0.5;
}

void fragment() {
	vec2 sp = SCREEN_PIXEL_SIZE;
	vec2 uv = bend(SCREEN_UV);
	vec2 px = 1.0 / art_size;

	vec3 a = texture(screen_near, uv).rgb;
	vec3 col;
	col.r = texture(screen_near, uv + vec2(sp.x * split_px, 0.0)).r;
	col.g = a.g;
	col.b = texture(screen_near, uv - vec2(sp.x * split_px, 0.0)).b;

	// 1 = vivid hero colour (keep it), 0 = dull/dark (warm it up)
	float mx = max(a.r, max(a.g, a.b));
	float mn = min(a.r, min(a.g, a.b));
	float sat = mx > 0.0 ? (mx - mn) / max(mx, 1e-4) : 0.0;
	float keep = clamp((sat - 0.25) / 0.35, 0.0, 1.0) * clamp((mx - 0.3) / 0.3, 0.0, 1.0);
	col = mix(col * warm, col * vivid_boost, keep);

	// warm glow: blurred screen, partly tinted by its brightness
	vec3 g = vec3(0.0);
	for (int i = 0; i < 12; i++) {
		float ang = float(i) * 0.5236;
		float r = (i % 2 == 0) ? glow_radius : glow_radius * 0.5;
		g += textureLod(screen_tex, uv + vec2(cos(ang), sin(ang)) * px * r, 2.0).rgb;
	}
	g /= 12.0;
	float lum = (g.r + g.g + g.b) / 3.0;
	col += (g * 0.55 + lum * glow_tint * 0.8) * glow;

	// scanlines: a gaussian beam in the middle of every virtual row
	float y = uv.y * scan_lines;
	float f = fract(y) - 0.5;
	float bright = clamp(max(col.r, max(col.g, col.b)), 0.0, 1.0);
	float w = mix(beam_thin, beam_fat, bright);
	float beam = exp(-(f * f) / (2.0 * w * w));
	col *= mix(1.0 - scan_depth, 1.0, beam);

	// aperture grille: every screen column is a red, green or blue phosphor
	int k = int(mod(FRAGCOORD.x, 3.0));
	vec3 m = vec3(1.0 - mask);
	if (k == 0) { m.r = 1.0; } else if (k == 1) { m.g = 1.0; } else { m.b = 1.0; }
	col *= m;
	col *= brightness;

	vec2 d = uv - 0.5;
	float r2 = dot(d, d);
	col += clamp(1.0 - r2 * 3.0, 0.0, 1.0) * pool;
	col *= 1.0 - vignette * clamp(r2 * 2.2, 0.0, 1.0);

	// the glass edge: black outside, rounded corners
	vec2 q = abs(uv - 0.5) * vec2(art_size.x / art_size.y, 1.0);
	vec2 lim = vec2(0.5 * art_size.x / art_size.y, 0.5) - corner;
	float dist = length(max(q - lim, 0.0)) - corner;
	float edge = 1.0 - smoothstep(-0.002, 0.002, dist);
	col *= edge;

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
