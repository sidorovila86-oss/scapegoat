shader_type canvas_item;
// Full-screen CRT with the "juicy candle" grading the author chose
// (refs/town540.png, tools/candle_preview.py): warm yellow light on dull and
// dark pixels, while vivid hero colours stay juicy; warm glow, a light pool in
// the centre, vignette, scanlines.
// Sharpness: the image itself is read without filtering, the red/blue split and
// the scanlines are counted in whole SCREEN pixels (as in the concept, which
// was exactly x2; 960x540 on 1080p is x2 too). At a fractional scale scanlines
// are softer, otherwise they beat against the art pixels and smear faces.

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
uniform float scan_dark = 0.72;               // gap row
uniform float scan_lit = 1.12;                // lit row
uniform float fractional_scan = 0.35;         // scanline strength at a non-integer scale
uniform float split_px = 1.0;                 // red/blue offset in whole screen pixels
uniform float scan_amount = 1.0;              // 0 = no scanlines (soft mode on small screens)

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 sp = SCREEN_PIXEL_SIZE;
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

	vec2 d = uv - 0.5;
	float r2 = dot(d, d);
	col += clamp(1.0 - r2 * 3.0, 0.0, 1.0) * pool;
	col *= 1.0 - vignette * clamp(r2 * 2.2, 0.0, 1.0);

	// scanlines in screen pixels: the last screen row of each period is the gap
	float scale = (1.0 / sp.y) / art_size.y;
	float whole = floor(scale + 0.01);
	float period = max(2.0, whole);
	float strength = abs(scale - whole) < 0.02 ? 1.0 : fractional_scan;
	float avg = (scan_dark + scan_lit) * 0.5;
	float lit = (avg * period - scan_dark) / (period - 1.0);   // keep average brightness
	float row = mod(floor(FRAGCOORD.y), period);
	float s = row >= period - 1.0 ? scan_dark : lit;
	col *= mix(avg, s, strength * scan_amount);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
