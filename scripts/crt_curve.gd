class_name CrtCurve
## The bulging glass (shaders/crt_bulge.gdshader) bends the picture, so the
## mouse must be bent the same way: what you see under the cursor at screen
## point p is the game's point bend(p). Table bends mouse events; code that
## polls the mouse uses mouse() / local_mouse().

const ART := Vector2(960, 540)
## = the curve of the shader on screen (crt_bulge or crt_title); set by the table.
## Author (2026-11-27): the title CRT in the game bent the picture but not the
## clicks - in the corners (the settings gear) you missed what you saw.
static var curve := 0.035

static var on := false


static func bend(p: Vector2) -> Vector2:
	if not on:
		return p
	var c := p / ART - Vector2(0.5, 0.5)
	c *= 1.0 + curve * c.dot(c) * 4.0
	return (c / (1.0 + curve) + Vector2(0.5, 0.5)) * ART


## Global mouse position, as seen through the glass.
static func mouse(ci: CanvasItem) -> Vector2:
	return bend(ci.get_global_mouse_position())


## Mouse position in ci's local space, as seen through the glass.
static func local_mouse(ci: CanvasItem) -> Vector2:
	return ci.get_global_transform().affine_inverse() * mouse(ci)
