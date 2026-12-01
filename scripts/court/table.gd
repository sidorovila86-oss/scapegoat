extends Control
## The table screen (960x540, layout refs/town540.png): the city, rivals around
## the wall, the decree in the centre, your hand at the bottom.
## Flow: character select -> decree -> you play cards -> reveal -> next decree.

const CRT_SHADER := preload("res://shaders/crt.gdshader")
const CRT_TITLE_SHADER := preload("res://shaders/crt_title.gdshader")   ## old-school, title only
## Author: the title / select screen CRT (thick lines, glass) in the game too.
## false = back to the old in-game CRT with the bulge.
const RETRO_IN_GAME := true
const CRT_BULGE_SHADER := preload("res://shaders/crt_bulge.gdshader")   ## the title's curve, in game
const D := preload("res://scripts/court/court_data.gd")
const S := preload("res://scripts/court/story_data.gd")
const HAND_X := 600.0
const HAND_Y := 440.0
const HAND_HOVER_LIFT := 30.0
## The centre (author, 2026-11-19): the decree is a wide strip on top, the
## played cards lie under it a bit smaller than the hand, the turn button is
## under them; after the reveal the story is a page in the same place.
const DECREE_RECT := Rect2(220, 138, 520, 84)   ## gothic font: wider and taller   ## author: success/failure live in the strip, no Shift
const ROW_Y := 268.0          ## middle of the row of played cards
const PILE_SCALE := 1.0       ## author: played cards as big as the hand, standing straight
const PAGE_RECT := Rect2(220, 136, 520, 156)
const PAGE_MIN := Vector2(150, 54)   ## smallest story plate: the gothic corners still fit
const DONE_RECT := Rect2(430, 320, 100, 20)   ## author: under the cards with room to breathe
const DECK_POS := Vector2(990, 400)    ## new cards fly in from off the right edge

var court: Court
var world: Control          ## everything that shakes
var city: CityView
var seats := {}             ## courtier id -> SeatView
var hand_views: Array[CardView] = []
var _played_view: CardView = null   ## the hand card just played, animated to the pile
var decree_box: Control
var pile_box: Control
var _pile_flown := 0        ## played cards already sent flying to the pile
var _pile_landed := 0       ## ... and already lying in it
var reveal_layer: Control
var top_bar: Control
var info_label: RichTextLabel
var story_label: RichTextLabel  ## the page text: prologue, then what the decree led to
var page: Control               ## the story page in the centre
var log_label: RichTextLabel
var banner: Label
var toast: Label
var done_button: Button
var tip: PanelContainer
var tip_label: RichTextLabel
var _instant_hint_on := false   ## the "at once" hint is waiting to show
var tip_key: Control            ## a little Shift keycap: there is more to read
var detail: PanelContainer      ## the "more" window on the right (author: Shift)
var detail_label: RichTextLabel
var _tip_detail := ""
var _tip_card: Control = null   ## hovered hand card: the tip goes above it
var _meters := Vector2i()       ## last seen city scales (the tutorial hint)

var phase := "select"       ## select / play / reveal / caprice / caprice_replace / after / over
var indulgence_button: Button
var purse_button: Button        ## author: money as influence
var name_panel: PanelContainer  ## "Whisper to the king": name a card
var _name_target: Courtier
signal caprice_done
var pending := ""           ## hand entry waiting for a target
var _guide_i := 0           ## tutorial: index of the next action in the step's "guide"
var guide_panel: PanelContainer   ## tutorial: the plate above the hand, "put this card"
var guide_label: Label
var guide_head: Label       ## tutorial: "Your decree" / "Someone else's decree" on the plate
var _arrows: Control        ## tutorial: bouncing arrows over the courtiers you may pick
var _log_seen := 0
var _shake := 0.0
var _toast_time := 0.0
var _select: Control
var _select_box: Control         ## the page of the courtier shown now
var _select_i := 0
const SEL_DIVIDER := preload("res://assets/ui/gothic/light_boundary_small.png")
const SEL_WALL := preload("res://assets/ui/damask.png")   ## placeholder, author may redraw
var _title: Control
var _gear: Button               ## settings, in the top-left corner on every screen (author, 2026-11-24)
var _settings: SettingsPanel
var _crt: ShaderMaterial
var _crt_rect: ColorRect
var _bulge: ColorRect
var _reveal_order: Array = []
var _over: Control
var _peeks: Array = []          ## [played entry, CardView]: pile cards you know (Rumour...)
var _deal_from = null           ## Vector2: new hand cards come from here (Exchange), else the deck


func _ready() -> void:
	SettingsPanel.load_and_apply()   # volume + language (English by default)
	theme = PixelUI.make_theme()
	size = Vector2(960, 540)
	_build_crt()
	_build_gear()
	_show_title()


## A small pixel gear in the corner: opens the settings.
func _build_gear() -> void:
	_gear = Button.new()
	_gear.flat = true
	# author (2026-11-27): "I keep missing it" - the gear is drawn where it was,
	# the click zone is much bigger (the CRT curve bends the corner most)
	_gear.position = Vector2(0, 0)
	_gear.size = Vector2(40, 34)
	_gear.focus_mode = Control.FOCUS_NONE
	_gear.tooltip_text = ""
	for st in ["normal", "hover", "pressed", "focus"]:
		_gear.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_gear.pressed.connect(_open_settings)
	_gear.draw.connect(func() -> void:
		var c := PixelUI.GOLD.lightened(0.35) if _gear.is_hovered() else PixelUI.GOLD
		var o := Vector2(12, 10)
		for r in [Rect2(-1, -6, 3, 2), Rect2(-1, 5, 3, 2), Rect2(-6, -1, 2, 3), Rect2(5, -1, 2, 3),
				Rect2(-5, -5, 2, 2), Rect2(4, -5, 2, 2), Rect2(-5, 4, 2, 2), Rect2(4, 4, 2, 2)]:
			_gear.draw_rect(Rect2(o + r.position, r.size), c)          # teeth
		_gear.draw_rect(Rect2(o + Vector2(-4, -4), Vector2(9, 9)), c)   # wheel
		_gear.draw_rect(Rect2(o + Vector2(-1, -1), Vector2(3, 3)), PixelUI.BG))   # hole
	_gear.mouse_entered.connect(_gear.queue_redraw)
	_gear.mouse_exited.connect(_gear.queue_redraw)
	add_child(_gear)


func _open_settings() -> void:
	if is_instance_valid(_settings):
		return
	_cancel_target()
	_hide_tip()
	_settings = SettingsPanel.new()
	_settings.language_changed.connect(_on_language_changed)
	_settings.crt_changed.connect(_apply_crt)
	add_child(_settings)


## The language changed: rebuild what is on screen in the new one.
func _on_language_changed() -> void:
	var was := _settings
	match phase:
		"title":
			if _title != null:
				_title.queue_free()
			_show_title()
		"select":
			if _select != null:
				_select.queue_free()
				_select = null
			_show_select()
		_:
			if phase == "play":
				done_button.text = tr("Done")
			elif phase == "after":
				done_button.text = tr("Take houses") if court.house_area > 0.0 else tr("Next decree")
			_rebuild_hand()
			_refresh()
			propagate_call("queue_redraw")
	# reopen the panel in the new language
	if is_instance_valid(was):
		was.queue_free()
	_settings = null
	_open_settings()


## The bulging glass bends the picture; bend every mouse event the same way,
## so clicks land on what is seen under the cursor.
func _input(event: InputEvent) -> void:
	var me := event as InputEventMouse
	if me == null or not CrtCurve.on or me.has_meta("bent"):
		return
	var copy := me.duplicate() as InputEventMouse
	copy.position = CrtCurve.bend(me.position)
	copy.global_position = CrtCurve.bend(me.global_position)
	copy.set_meta("bent", true)
	get_viewport().set_input_as_handled()
	get_viewport().push_input(copy, true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_F11:
			var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif phase == "select" and _select != null and event.keycode in [KEY_LEFT, KEY_A]:
			_select_step(-1)
		elif phase == "select" and _select != null and event.keycode in [KEY_RIGHT, KEY_D]:
			_select_step(1)
		elif phase == "select" and _select != null and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			_select_play()
		elif event.keycode == KEY_ESCAPE:
			# Esc first cancels what is going on (a target, the card text); else the settings
			if pending != "" or (detail != null and detail.visible):
				_cancel_target()
				_close_detail()
			elif not is_instance_valid(_settings):
				_open_settings()
		elif event.keycode == KEY_SHIFT and not event.echo:
			_toggle_detail()
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
		_cancel_target()


func _process(delta: float) -> void:
	# the gear and the settings stay above every screen (title, select, game)
	if _gear != null and _gear.get_index() < get_child_count() - (2 if is_instance_valid(_settings) else 1):
		move_child(_gear, -1)
		if is_instance_valid(_settings):
			move_child(_settings, -1)
	if world == null:
		return
	_shake = maxf(0.0, _shake - delta * 3.0)
	world.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * 6.0
	world.position = world.position.round()
	_toast_time -= delta
	toast.modulate.a = clampf(_toast_time, 0.0, 1.0)
	if _arrows != null and court != null and court.tutorial:
		_arrows.queue_redraw()
	if guide_panel != null and guide_panel.visible:
		guide_panel.modulate = Color(1, 1, 1).lerp(Color(1.35, 1.25, 1.0), 0.5 + 0.5 * sin(Time.get_ticks_msec() / 160.0))
	_layout_hand(delta)
	_update_peeks()
	if tip.visible:
		var p := CrtCurve.mouse(self) + Vector2(14, 10)
		tip.reset_size()
		# a card in the hand: the tip stands above the card (author: below it,
		# it was hidden by the other cards and the screen edge)
		if is_instance_valid(_tip_card):
			var r := _tip_card.get_global_rect()
			p = Vector2(r.get_center().x - tip.size.x / 2.0, minf(r.position.y, HAND_Y - 40) - tip.size.y - 8)
		p.x = clampf(p.x, 4, 960 - tip.size.x - 4)
		p.y = clampf(p.y, 24, 540 - tip.size.y - 4)
		tip.position = p


# ------------------------------------------------------------------ build ---

func _build_crt() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var rect := ColorRect.new()
	rect.size = Vector2(960, 540)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crt = ShaderMaterial.new()
	_crt.shader = CRT_SHADER
	rect.material = _crt
	_crt_rect = rect
	layer.add_child(rect)
	# the title's bulging glass over the in-game CRT (author); the title CRT
	# has its own curve, so this layer hides there
	var bulge_layer := CanvasLayer.new()
	bulge_layer.layer = 101
	add_child(bulge_layer)
	var copy := BackBufferCopy.new()   # re-read the screen after the first CRT pass
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	bulge_layer.add_child(copy)
	_bulge = ColorRect.new()
	_bulge.size = Vector2(960, 540)
	_bulge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = CRT_BULGE_SHADER
	_bulge.material = m
	bulge_layer.add_child(_bulge)
	get_tree().root.size_changed.connect(_apply_crt)


## How many screen pixels one game pixel takes (960x540 -> the window).
func _screen_scale() -> float:
	var s := Vector2(get_tree().root.size) / Vector2(960, 540)
	return minf(s.x, s.y)


## Author (2026-11-25): on a laptop the text could not be read through the CRT;
## then: "adapt to any screen by itself". The effect grows with the screen scale:
## at 1x (itch window) almost none, at 2x and more the full CRT, smooth in between.
## Settings: "Screen: Auto / Off".
func _apply_crt() -> void:
	if _crt == null:
		return
	var off := SettingsPanel.crt == "off"
	_crt_rect.visible = not off
	var k := clampf(_screen_scale() - 1.0, 0.0, 1.0)   # 0 at 1x .. 1 at 2x
	var full := k >= 0.9
	var game_glass := _crt.shader == CRT_SHADER
	_bulge.visible = game_glass and full and not off
	var title_curve := lerpf(0.0, 0.035, k * k)
	if game_glass:
		CrtCurve.on = _bulge.visible
		CrtCurve.curve = 0.035
	else:
		CrtCurve.on = not off and title_curve > 0.0005
		CrtCurve.curve = title_curve
	# whole-screen-pixel effects only when there is room for them
	_crt.set_shader_parameter("split_px", 1.0 if full else 0.0)
	# game CRT (crt.gdshader)
	_crt.set_shader_parameter("scan_amount", k)
	# title CRT (crt_title.gdshader), also used in the game
	_crt.set_shader_parameter("scan_depth", lerpf(0.22, 0.75, k))
	_crt.set_shader_parameter("mask", lerpf(0.0, 0.16, k * k))
	_crt.set_shader_parameter("curve", title_curve)   # bends letters: comes in late
	_crt.set_shader_parameter("brightness", lerpf(1.05, 1.42, k))


func _start(player_id: String, tut := false) -> void:
	if world != null:
		world.queue_free()
	if tip != null:
		tip.queue_free()
		detail.queue_free()
	seats.clear()
	hand_views.clear()
	_log_seen = 0
	court = Court.new()
	court.start(player_id, -1, tut)
	if tut:
		for id in ["instant", "blame"]:   # the tutorial says it itself
			TutorialHint.skip_for_now(id)
	_meters = Vector2i(court.mood, court.war)

	world = Control.new()
	world.size = Vector2(960, 540)
	world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(world)
	move_child(world, 0)

	city = CityView.new()
	world.add_child(city)
	city.setup(court)
	city.building_hovered.connect(_on_building_hovered)
	city.building_clicked.connect(_on_building_clicked)
	city.house_clicked.connect(_on_house_clicked)
	world.add_child(_corner_shade())   # author: dark corners in the game too, under the seats and cards

	decree_box = Control.new()
	decree_box.position = DECREE_RECT.position
	decree_box.size = DECREE_RECT.size
	decree_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	decree_box.draw.connect(_draw_decree)
	world.add_child(decree_box)
	# the executor line (play) / the count (reveal), at the bottom of the strip
	info_label = _rich(Rect2(8, DECREE_RECT.size.y - 17, DECREE_RECT.size.x - 16, 14))
	decree_box.add_child(info_label)

	pile_box = Control.new()
	pile_box.size = Vector2(960, 540)
	pile_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile_box.draw.connect(_draw_pile)
	world.add_child(pile_box)

	for c in court.courtiers:
		var s := SeatView.new()
		world.add_child(s)
		s.setup(c)
		s.clicked.connect(_on_seat_clicked)
		s.hover_changed.connect(_on_seat_hover)
		seats[c.id] = s

	reveal_layer = Control.new()
	reveal_layer.size = Vector2(960, 540)
	reveal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.add_child(reveal_layer)

	banner = Label.new()
	banner.size = Vector2(300, 24)
	banner.position = Vector2(330, ROW_Y - 12)   # over the revealed cards
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 28)
	banner.add_theme_color_override("font_outline_color", PixelUI.BG)
	banner.add_theme_constant_override("outline_size", 4)
	banner.pivot_offset = banner.size / 2.0
	banner.visible = false
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.add_child(banner)

	# the story page (author: readable, in the centre, not over the city)
	page = Control.new()
	page.position = PAGE_RECT.position
	page.size = PAGE_RECT.size
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.visible = false
	page.draw.connect(func() -> void:
		var w := page.size.x
		var h := page.size.y
		page.draw_rect(Rect2(3, 4, w, h), Color(0, 0, 0, 0.45))
		PixelUI.gothic_frame(page, Rect2(0, 0, w, h)))
	story_label = _rich(Rect2(14, 10, PAGE_RECT.size.x - 28, PAGE_RECT.size.y - 18))
	story_label.fit_content = true
	story_label.add_theme_font_size_override("normal_font_size", 14)
	story_label.add_theme_font_size_override("bold_font_size", 14)
	story_label.add_theme_constant_override("line_separation", 2)
	page.add_child(story_label)
	world.add_child(page)

	var log_bg := ColorRect.new()
	log_bg.color = Color(PixelUI.BG, 0.85)
	log_bg.position = Vector2(4, 452)
	log_bg.size = Vector2(250, 84)
	log_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_bg.visible = false  # history button later (author)
	world.add_child(log_bg)
	log_label = _rich(Rect2(8, 454, 244, 80))
	log_label.scroll_active = false
	log_label.scroll_following = true
	log_label.visible = false
	world.add_child(log_label)

	top_bar = Control.new()
	top_bar.size = Vector2(960, 21)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.draw.connect(_draw_top_bar)
	world.add_child(top_bar)

	toast = Label.new()
	toast.position = Vector2(440, 398)
	toast.size = Vector2(480, 14)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_color_override("font_color", PixelUI.GOLD)
	toast.add_theme_color_override("font_outline_color", PixelUI.BG)
	toast.add_theme_constant_override("outline_size", 4)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.add_child(toast)

	guide_panel = PanelContainer.new()
	guide_panel.add_theme_stylebox_override("panel", PixelUI.panel_box(11.0))
	guide_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guide_panel.visible = false
	var gbox := VBoxContainer.new()
	gbox.add_theme_constant_override("separation", 2)
	guide_panel.add_child(gbox)
	guide_head = Label.new()
	guide_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guide_head.add_theme_font_size_override("font_size", 14)
	gbox.add_child(guide_head)
	guide_label = Label.new()
	guide_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guide_label.add_theme_color_override("font_color", PixelUI.GOLD)
	guide_label.add_theme_font_size_override("font_size", 14)
	gbox.add_child(guide_label)
	world.add_child(guide_panel)

	_arrows = Control.new()
	_arrows.size = Vector2(960, 540)
	_arrows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrows.draw.connect(_draw_arrows)
	world.add_child(_arrows)

	done_button = Button.new()
	done_button.position = DONE_RECT.position   # author: the turn button in the centre
	done_button.size = DONE_RECT.size
	done_button.add_theme_font_size_override("font_size", 14)
	done_button.pressed.connect(_on_done)
	world.add_child(done_button)

	indulgence_button = Button.new()
	indulgence_button.position = Vector2(DONE_RECT.position.x - 108, DONE_RECT.position.y)
	indulgence_button.size = Vector2(100, 20)
	indulgence_button.add_theme_font_size_override("font_size", 14)
	indulgence_button.pressed.connect(_on_indulgence)
	indulgence_button.visible = false
	world.add_child(indulgence_button)
	purse_button = Button.new()
	purse_button.position = Vector2(DONE_RECT.end.x + 8, DONE_RECT.position.y)
	purse_button.size = Vector2(100, 20)
	purse_button.add_theme_font_size_override("font_size", 14)
	purse_button.pressed.connect(_on_purse)
	purse_button.visible = false
	purse_button.mouse_entered.connect(func() -> void: _show_tip(tr("Money on the decree: +1 / -1 per point."), tr(D.CARDS["purse"]["text"])))
	purse_button.mouse_exited.connect(_hide_tip)
	world.add_child(purse_button)

	name_panel = PanelContainer.new()
	name_panel.add_theme_stylebox_override("panel", PixelUI.panel_box(10.0))
	name_panel.position = Vector2(330, 150)
	name_panel.visible = false
	var nv := VBoxContainer.new()
	name_panel.add_child(nv)
	var nt := Label.new()
	nt.text = tr("Name a card:")
	nt.add_theme_font_size_override("font_size", 14)
	nv.add_child(nt)
	var grid := GridContainer.new()
	grid.columns = 3
	nv.add_child(grid)
	var seen := {}
	for id in D.NAMEABLE:
		var nm: String = tr(D.CARDS[id]["name"])
		if id.begins_with("inf"):
			nm += " ±%d" % D.CARDS[id]["power"]
		if seen.has(nm):
			continue
		seen[nm] = true
		var b := Button.new()
		b.text = nm
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(_on_named.bind(id))
		grid.add_child(b)
	world.add_child(name_panel)

	tip = PanelContainer.new()
	tip.add_theme_stylebox_override("panel", PixelUI.panel_box(7.0))
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.visible = false
	var tip_box := VBoxContainer.new()
	tip_box.add_theme_constant_override("separation", 2)
	tip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.add_child(tip_box)
	tip_label = RichTextLabel.new()
	tip_label.bbcode_enabled = true
	tip_label.fit_content = true
	tip_label.custom_minimum_size = Vector2(150, 0)
	tip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_box.add_child(tip_label)
	tip_key = Control.new()
	tip_key.custom_minimum_size = Vector2(36, 15)   # room for the gothic "Shift"
	tip_key.size_flags_horizontal = Control.SIZE_SHRINK_END
	tip_key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_key.draw.connect(_draw_shift_key)
	tip_box.add_child(tip_key)
	add_child(tip)
	move_child(tip, get_child_count() - 1)

	# the "more" window (author): Shift on anything with a tooltip opens it on the right
	detail = PanelContainer.new()
	detail.add_theme_stylebox_override("panel", PixelUI.panel_box(11.0))
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.position = Vector2(736, 28)
	detail.visible = false
	detail_label = RichTextLabel.new()
	detail_label.bbcode_enabled = true
	detail_label.fit_content = true
	detail_label.custom_minimum_size = Vector2(200, 0)
	detail_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(detail_label)
	add_child(detail)

	_show_page("[center]%s[/center]" % tr(TutorialData.PROLOGUE if court.tutorial else S.PROLOGUE))
	phase = "prologue"
	done_button.text = tr("Begin")
	done_button.disabled = false


func _rich(r: Rect2) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.position = r.position
	l.size = r.size
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("normal_font_size", 14)
	l.add_theme_font_size_override("bold_font_size", 14)
	return l


# ------------------------------------------------------------------- flow ---

func _begin_play() -> void:
	# author (2026-11-27): the game plays the Bard's Tale, the finale the Throne Room
	Music.play("throne" if not court.tutorial and court.story_part >= 3 else "bard")
	phase = "play"
	pending = ""
	_pile_flown = 0
	_pile_landed = 0
	for ch in reveal_layer.get_children():
		ch.queue_free()
	banner.visible = false
	done_button.text = tr("Done")
	done_button.disabled = false
	_guide_i = 0
	_rebuild_hand()
	_refresh()
	_sync_pile()
	if court.tutorial:
		_tut_start_hints()
		return
	# Claude draft (canvas hole): the Bishop comes with an offer when your blame is 2+
	var seller := court.indulgence_seller(court.player)
	if seller != null and seller != court.player and Court.blame_scaled(court.player) >= 2.0:
		_toast(tr("The %s offers you an indulgence: 2K for half a blame.") % tr(seller.display_name), 4.0)
	# author (2026-11-29): the first real run - one word about what the run is about
	_hint_goal.call_deferred()


## The story page in the centre; the decree and the cards step aside for it.
func _tut_start_hints() -> void:
	await _tut_flash_decree()
	await _tut_hint("hint")
	await _tut_hint("hint2")


## Author (2026-11-29): in the first real run the friend did not understand what the run
## is about. Once, briefly: blame and the secret goal. In the tutorial the plates say it.
func _hint_goal() -> void:
	await get_tree().create_timer(0.8).timeout
	if court.tutorial or court.game_over != "" or not court.player.alive:
		return
	await TutorialHint.show_once(self, "goal",
		tr("A failed decree brings blame to its executor: three blames mean execution.\nEveryone has a secret goal - survive to the end and fulfil it."),
		seats[court.player.id].get_global_rect())
	TutorialHint.mark_seen("blame")   # the same thing, no need to say it twice


## First time the Indulgence button shows (author: it appeared with no word on it).
func _hint_indulgence() -> void:
	await get_tree().create_timer(0.6).timeout
	if indulgence_button.visible:
		await TutorialHint.show_once(self, "indulgence", tr("Indulgence: pay to remove half a blame."), indulgence_button.get_global_rect())


## The tutorial step's hint ("hint" at the start, "after" after the reveal), with
## what it talks about lit up. Waits a moment so the cards land first.
func _tut_hint(key: String) -> void:
	var s: Dictionary = TutorialData.step(court.tut_step)
	var msg: String = s.get(key, "")
	if msg == "":
		return
	await get_tree().create_timer(0.9 if key == "hint" else 0.4).timeout
	var r := Rect2(DECREE_RECT)
	if key == "hint" or key == "hint2":
		match String(s.get("focus" if key == "hint" else "focus2", "decree")):
			"building":
				# a building you can buy now (or any free one)
				var pick: Dictionary = {}
				for b in court.buildings:
					if b["owner"] == "" and (pick.is_empty() or court.can_buy(court.player, b) == ""):
						pick = b
				if not pick.is_empty():
					r = Rect2((pick["pos"] as Vector2) - Vector2(18, 34), Vector2(36, 36))
			"hand":
				r = Rect2()
				var only: Array = s.get("new", [])   # light just the new cards, if any
				for v in hand_views:
					if is_instance_valid(v) and (only.is_empty() or only.has(v.entry)):
						r = v.get_global_rect() if r.size == Vector2.ZERO else r.merge(v.get_global_rect())
				if r.size == Vector2.ZERO:
					r = Rect2(300, HAND_Y - 20, 360, 100)
			"purse":
				r = purse_button.get_global_rect()
	await TutorialHint.show_hint(self, tr(msg), r)


## Tutorial (author, 2026-11-27): the next thing to do in this step, {} = nothing.
func _guide() -> Dictionary:
	if court == null or not court.tutorial or phase != "play":
		return {}
	var g: Array = TutorialData.step(court.tut_step).get("guide", [])
	return g[_guide_i] if _guide_i < g.size() else {}


func _guide_do() -> String:
	return String(_guide().get("do", ""))


## Something was done: if it is what the plate asked for, the plate moves on.
func _guide_advance(what: String) -> void:
	if court.tutorial and _guide_do() == what:
		_guide_i += 1
		_update_guide()


## The plate above the hand; in the tutorial Done works only when the plate says so.
func _update_guide() -> void:
	if guide_panel == null:
		return
	var text := ""
	if court.tutorial:
		match phase:
			"play":
				text = String(_guide().get("text", ""))
				if pending != "":
					text = TutorialData.PICK_TARGET
				done_button.disabled = _guide_do() != "done"
			"after":
				if court.house_area > 0.0:
					text = TutorialData.TAKE_HOUSES
			"houses":
				text = TutorialData.PICK_HOUSE
	guide_panel.visible = text != ""
	if text == "":
		return
	guide_label.text = tr(text)
	# author (2026-11-27): the friend tried to complete every decree - the plate says whose it is
	var mine := court.executor == court.player
	guide_head.visible = phase == "play"
	guide_head.text = tr("Your decree: make it succeed.") if mine 		else tr("Someone else's decree (%s): your Influence is a minus here.") % tr(court.executor.display_name)
	guide_head.add_theme_color_override("font_color", PixelUI.GOLD if mine else PixelUI.KING_RED.lightened(0.35))
	guide_panel.size = Vector2.ZERO
	guide_panel.reset_size()
	guide_panel.position = Vector2(roundf(HAND_X - guide_panel.size.x / 2.0), 360.0)
	world.move_child(guide_panel, world.get_child_count() - 1)


## Tutorial (author, 2026-11-27): "she did not get that you click a courtier" -
## a bouncing arrow over every courtier the chosen card may go to.
func _draw_arrows() -> void:
	if pending == "" or not court.tutorial:
		return
	var bob := roundf(5.0 * sin(Time.get_ticks_msec() / 120.0))
	for s in seats.values():
		if not s.targetable:
			continue
		var r: Rect2 = s.get_global_rect()
		var cx := roundf(r.get_center().x)
		var down := r.position.y > 56.0   # room above: point down at it, else up from below
		var tip := Vector2(cx, r.position.y - 6 + bob) if down else Vector2(cx, r.end.y + 6 - bob)
		var d := -1.0 if down else 1.0
		var pts := PackedVector2Array([tip, tip + Vector2(-16, 18 * d), tip + Vector2(-7, 18 * d),
			tip + Vector2(-7, 38 * d), tip + Vector2(7, 38 * d), tip + Vector2(7, 18 * d), tip + Vector2(16, 18 * d)])
		var out := PackedVector2Array(pts)
		out.append(tip)
		_arrows.draw_colored_polygon(pts, PixelUI.GOLD)
		_arrows.draw_polyline(out, PixelUI.BG, 3.0)


## Tutorial: at the start of a decree, whose it is - big, for a moment.
func _tut_flash_decree() -> void:
	var mine := court.executor == court.player
	banner.text = tr("YOUR DECREE") if mine else tr("SOMEONE ELSE'S DECREE")
	banner.add_theme_color_override("font_color", PixelUI.GOLD if mine else PixelUI.KING_RED)
	banner.visible = true
	banner.scale = Vector2(1.6, 1.6)
	create_tween().tween_property(banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("card_reveal")
	await get_tree().create_timer(1.3).timeout
	if phase == "play":
		banner.visible = false


## Tutorial: the houses you may take are tiny - a hint lights them all up.
func _tut_houses_hint(front: Array) -> void:
	var r := Rect2()
	var xf := city.get_global_transform()
	for i in front:
		var h := Rect2(xf * (city._houses[i] as Vector2), Vector2(16, 16))
		r = h if r.size == Vector2.ZERO else r.merge(h)
	await TutorialHint.show_hint(self, tr(TutorialData.HOUSES_HINT), r.grow(4))


## The last tutorial step is over: the feast, then back to the menu.
func _end_tutorial() -> void:
	Music.play("throne")
	_show_page("[center]%s[/center]" % tr(TutorialData.END))
	phase = "tut_end"
	done_button.text = tr("To the menu")
	done_button.disabled = false


func _show_page(text: String) -> void:
	story_label.text = ""
	story_label.append_text(text)
	# author (2026-11-20): the frame hugs the text - short text, small plate in the centre;
	# long text grows up to the old page size
	var widest := 0.0
	for f in [story_label.get_theme_font("normal_font"), story_label.get_theme_font("bold_font")]:
		for line in story_label.get_parsed_text().split("
"):
			widest = maxf(widest, f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
	var w := clampf(ceilf(widest) + 2.0 + 28.0, PAGE_MIN.x, PAGE_RECT.size.x)
	story_label.size = Vector2(w - 28.0, 0)
	var h := clampf(story_label.get_content_height() + 22.0, PAGE_MIN.y, PAGE_RECT.size.y)
	page.size = Vector2(w, h)
	story_label.size.y = h - 18.0
	# centred where the decree strip stands; a tall page still starts at the page top
	var mid := DECREE_RECT.get_center()
	page.position = Vector2(roundf(mid.x - w / 2.0), maxf(PAGE_RECT.position.y, roundf(mid.y - h / 2.0)))
	page.queue_redraw()
	page.visible = true
	decree_box.visible = false
	page.modulate.a = 0.0
	page.create_tween().tween_property(page, "modulate:a", 1.0, 0.2)


func _hide_page() -> void:
	page.visible = false
	decree_box.visible = true


func _on_done() -> void:
	if phase == "prologue":
		_hide_page()
		_begin_play()
		return
	if phase == "caprice":
		caprice_done.emit()   # skip
		return
	if phase == "play":
		if court.tutorial and _guide_do() != "done":
			return
		_cancel_target()
		_reveal()
	elif phase == "tut_end":
		_hide_page()
		_show_select()
	elif phase == "after":
		_hide_page()
		if court.house_area > 0.0:
			_update_house_pick()
			return
		if court.tut_last():
			_end_tutorial()
			return
		court.next_decree()
		_begin_play()


func _reveal() -> void:
	var my_court := court
	phase = "reveal"
	done_button.disabled = true
	indulgence_button.visible = false
	purse_button.visible = false
	_hide_tip()
	var ex := court.executor
	pile_box.visible = false
	info_label.text = ""
	# 1) all cards are turned face up
	await _lay_reveal(true)
	# 2) the Mistress's Caprice: after the reveal, before the count (author)
	var hit: Courtier = null if court.tutorial else CourtBot.caprice(court)
	var changed := court.log_lines.size() > _log_seen
	if hit == court.player:
		var ch := court.caprice_choices(court.player)
		if ch.is_empty():
			court.caprice_replace(court.player, "")
		else:
			phase = "caprice_replace"
			_rebuild_hand()   # the sent-back card returns to the hand: without it nothing could be put
			_refresh()
			_toast(tr("Caprice! The Mistress sent your card back: put another one."), 6.0)
			await caprice_done
		changed = true
	elif court.caprice_ready(court.player):
		phase = "caprice"
		done_button.text = tr("No caprice")
		done_button.disabled = false
		for v in reveal_layer.get_children():
			var cv := v as CardView
			if cv != null and court.caprice_options(court.player).has(cv.get_meta("p")):
				cv.mouse_filter = Control.MOUSE_FILTER_STOP
				cv.clicked.connect(_on_caprice_card)
		_toast(tr("Caprice: click someone else's card to send it back, or skip."), 6.0)
		await caprice_done
		done_button.disabled = true
		changed = true
	phase = "reveal"
	_refresh()
	if changed:
		_rebuild_hand()
		await _lay_reveal(false)
	# 3) the count
	var blame_before := court.player.blame
	var r := court.resolve()
	_show_confiscation()
	for v in reveal_layer.get_children():
		var cv := v as CardView
		if cv == null or cv.is_queued_for_deletion():
			continue
		var p: Dictionary = cv.get_meta("p")
		cv.value = p["value"]
		cv.show_value = true
		cv.cancelled = p["cancelled"]
		cv.queue_redraw()
	await get_tree().create_timer(0.3).timeout

	var sk: Dictionary = r["skill"]
	var who := tr(ex.display_name)
	if sk["mirror"] != null:
		who += " (" + tr("as the %s") % tr(sk["mirror"].display_name) + ")"
	info_label.text = "[center]%s: %s %d + %s %s + %s %s = [b]%d[/b] %s %d[/center]" % [
		who, tr("skill"), sk["value"], tr("cards"), _signed(r["cards"]), tr("luck"), _signed(r["roll"]),
		r["total"], tr("vs"), r["diff"]]
	await get_tree().create_timer(0.35).timeout

	banner.visible = true
	banner.text = tr("SUCCESS") if r["success"] else tr("FAILURE")
	banner.add_theme_color_override("font_color", PixelUI.GOLD if r["success"] else PixelUI.KING_RED)
	banner.scale = Vector2(1.6, 1.6)
	create_tween().tween_property(banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if r["success"]:
		seats[ex.id].flash(PixelUI.GOLD)
	else:
		_shake = 1.0
		seats[ex.id].flash(PixelUI.KING_RED)
	var story: Array = r.get("story", [])
	for c in r["executed"]:
		seats[c.id].flash(PixelUI.KING_RED)
	if not r["executed"].is_empty():
		_shake = 1.4
	for c in r.get("saved", []):
		# author: Old soldier - we see him die and get up again; the fortress falls
		_shake = 1.4
		seats[c.id].revive()
		Sfx.play("card_burn")
		city.collapse_fortress()
	if not r.get("saved", []).is_empty():
		await get_tree().create_timer(SeatView.REVIVE_TIME).timeout
	_refresh()
	if court.player.blame > blame_before and court.player.alive:
		await get_tree().create_timer(0.6).timeout
		await TutorialHint.show_once(self, "blame",
			tr("For a failure the executor takes the blame. Three blames - execution."),
			seats[court.player.id].get_global_rect())

	if court.game_over != "":
		await get_tree().create_timer(1.6).timeout
		_show_over()
		return
	if not story.is_empty():
		await get_tree().create_timer(0.9).timeout
		var head := "[center][b][color=#%s]%s[/color][/b][/center]\n" % [
			(PixelUI.GOLD if r["success"] else PixelUI.KING_RED).to_html(false), banner.text]
		var lines: Array[String] = []
		for l in story:
			lines.append(l)
		for ch in reveal_layer.get_children():
			ch.create_tween().tween_property(ch, "modulate:a", 0.0, 0.15)
		banner.visible = false
		_show_page(head + "[center]%s[/center]" % "\n".join(lines))
	if court.tutorial:
		await _tut_hint("after")
	if court != my_court:
		return   # a new game started meanwhile
	phase = "after"
	done_button.text = tr("Take houses") if court.house_area > 0.0 else tr("Next decree")
	done_button.disabled = false
	_update_guide()


## Lays the played cards out face up; animated flips the first time.
## Author (2026-11-20): "Confiscation doesn't work" - it did, but silently: the card
## showed up only at the next decree. Now it flies into the hand at once, with a word.
func _show_confiscation() -> void:
	var mine := false
	for p in court.played:
		if p["by"] == court.player and p["card"] == "confiscate" and not p["cancelled"]:
			mine = true
	if not mine:
		return
	for p in court.played:
		if p.get("confiscated", false):
			_deal_from = (p["by"] as Courtier).seat
			_rebuild_hand()
			_toast(tr("Confiscation: you take the %s's \"%s\".") % [tr(p["by"].display_name), tr(D.CARDS[p["card"]]["name"])], 4.0)
			return
	_toast(tr("Confiscation: nobody put a minus card, nothing to take."), 4.0)


func _lay_reveal(animate: bool) -> void:
	for ch in reveal_layer.get_children():
		ch.queue_free()
	var cards := court.played.duplicate()
	if animate:
		court._shuffle(cards)
		_reveal_order = cards
	else:
		var kept: Array = []
		for p in _reveal_order:
			if cards.has(p):
				kept.append(p)
		for p in cards:
			if not kept.has(p):
				kept.append(p)
		cards = kept
		_reveal_order = cards
	var n := cards.size()
	var step := minf(CardView.W + 10.0, 560.0 / maxf(1.0, n - 1))
	var x0 := 480.0 - step * (n - 1) / 2.0
	for i in n:
		var p: Dictionary = cards[i]
		var v := CardView.new()
		v.setup(p["entry"], not animate)
		v.set_meta("p", p)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.played_by = p["by"]
		_color_personal(v)
		reveal_layer.add_child(v)
		var dest := Vector2(x0 + i * step - CardView.W / 2.0, ROW_Y - CardView.H / 2.0)
		if not animate:
			v.position = dest
			continue
		v.position = _pile_slot(court.played.find(p), court.played.size()) - Vector2(CardView.W, CardView.H) / 2.0
		v.scale = Vector2(PILE_SCALE, PILE_SCALE)
		var tw := create_tween()
		tw.tween_property(v, "position", dest, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(v, "scale:x", 0.0, 0.07)
		tw.tween_callback(func() -> void:
			if not is_instance_valid(v):
				return
			v.face_up = true
			Sfx.play("card_reveal", -2.0, 0.1)
			v.queue_redraw())
		tw.tween_property(v, "scale:x", 1.0, 0.07)
		tw.tween_property(v, "scale", Vector2(1.18, 1.18), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(v, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		v.pivot_offset = Vector2(CardView.W, CardView.H) / 2.0
		await get_tree().create_timer(0.22).timeout
	if animate:
		await get_tree().create_timer(0.3).timeout


func _on_caprice_card(v: CardView) -> void:
	if phase != "caprice":
		return
	var o := court.caprice(court.player, v.get_meta("p"))
	CourtBot.caprice_answer(court, o)
	caprice_done.emit()


func _on_purse() -> void:
	if phase != "play" or court.can_purse(court.player) != "":
		return
	if court.tutorial and _guide_do() != "purse":
		_toast(tr(String(_guide().get("text", "Not yet."))))
		return
	court.pay_purse(court.player)
	_guide_advance("purse")
	seats[court.player.id].flash(PixelUI.GOLD)
	Sfx.play("card_place")
	var n := int(court.purse_of(court.player)["power"])
	_toast(tr("Purse on the decree: %s") % ("+%d" % n if court.executor == court.player else "-%d" % n))
	_sync_pile()
	_refresh()


func _on_indulgence() -> void:
	if phase != "play" or court.indulgence_seller(court.player) == null:
		return
	court.buy_indulgence(court.player)
	seats[court.player.id].flash(PixelUI.GOLD)
	_toast(tr("Indulgence bought: blame -0.5."))
	_refresh()


func _on_named(id: String) -> void:
	name_panel.visible = false
	if pending != "" and _name_target != null:
		_do_play(pending, _name_target, id)
	_name_target = null


func _signed(v: int) -> String:
	return "+%d" % v if v >= 0 else "%d" % v


# ------------------------------------------------------------------- hand ---

func _rebuild_hand() -> void:
	var old := hand_views.duplicate()
	var views: Array[CardView] = []
	var dealt := 0
	for e in court.player.hand:
		var found: CardView = null
		for v in old:
			# the played card's view flies to the pile: a twin card in hand keeps its own view
			if v.entry == e and v != _played_view and is_instance_valid(v):
				found = v
				break
		if found != null:
			old.erase(found)
			views.append(found)
			continue
		var v := CardView.new()
		v.setup(e)
		v.spring = true
		_color_personal(v)
		v.clicked.connect(_on_card_clicked)
		v.hover_changed.connect(_on_card_hover)
		v.drag_ended.connect(_on_card_dropped)
		world.add_child(v)
		v.deal(_deal_from if _deal_from != null else DECK_POS, 0.08 * dealt)
		dealt += 1
		views.append(v)
	for v in old:
		if v == _played_view:
			continue
		if _deal_from != null:
			# Exchange: your cards fly over to the other courtier
			v.spring = false
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var tw: Tween = v.create_tween().set_parallel()
			tw.tween_property(v, "position", (_deal_from as Vector2) - Vector2(CardView.W, CardView.H) / 2.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			tw.tween_property(v, "scale", Vector2(0.3, 0.3), 0.35)
			tw.chain().tween_callback(v.queue_free)
		else:
			v.queue_free()
	_deal_from = null
	hand_views = views
	# keep tooltip-ish things above the hand
	world.move_child(toast, world.get_child_count() - 1)


func _color_personal(v: CardView) -> void:
	var id := v.card_id()
	for k in D.CHARACTERS:
		if D.CHARACTERS[k]["card"] == id:
			v.personal_color = Color(D.CHARACTERS[k]["color"])


func _layout_hand(_delta: float) -> void:
	# safety: a freed card must never stay in the hand (it froze the whole hand)
	for i in range(hand_views.size() - 1, -1, -1):
		if not is_instance_valid(hand_views[i]):
			hand_views.remove_at(i)
	var n := hand_views.size()
	if n == 0:
		return
	var step := minf(50.0, 330.0 / maxf(1.0, n - 1))
	var x0 := HAND_X - step * (n - 1) / 2.0
	# a dragged card takes the slot under the mouse; the others make room
	for i in n:
		var v := hand_views[i]
		if v.dragging:
			var mx := CrtCurve.local_mouse(world).x
			var to := clampi(roundi((mx - x0) / step), 0, n - 1)
			if to != i:
				hand_views.remove_at(i)
				hand_views.insert(to, v)
				court.player.hand.clear()
				for h in hand_views:
					court.player.hand.append(h.entry)
			break
	var hov := -1
	for i in n:
		if hand_views[i].hovered and not hand_views[i].dragging:
			hov = i
	for i in n:
		var v := hand_views[i]
		var k := i - (n - 1) / 2.0
		var lift := HAND_HOVER_LIFT if v.hovered else 0.0
		if v.entry == pending:
			lift = HAND_HOVER_LIFT + 6
		elif court.tutorial and phase == "play" and v.entry == _guide_do():
			lift = HAND_HOVER_LIFT * 0.6 + 4.0 * sin(Time.get_ticks_msec() / 150.0)   # "this one"
		var spread := 0.0
		if hov >= 0 and i != hov:
			spread = signf(i - hov) * 14.0 / maxf(1.0, absf(i - hov))
		v.home_pos = Vector2(x0 + i * step + spread - CardView.W / 2.0, HAND_Y + absf(k) * absf(k) * 1.5 - lift)
		if v.dimmed:
			v.home_pos.y += 6
		v.home_rot = 0.0 if v.hovered else k * 0.045
		v.home_scale = 1.1 if v.dragging else (1.15 if v.hovered or v.entry == pending else 1.0)
		v.z_index = 100 if v.dragging else (50 if v.hovered else i)
		var was := v.dimmed
		if phase == "caprice_replace":
			v.dimmed = not court.caprice_choices(court.player).has(v.entry)
		else:
			v.dimmed = phase != "play" or court.can_play(court.player, v.entry) != "" 				or (court.tutorial and v.entry != _guide_do())
		if was != v.dimmed:
			v.queue_redraw()


## Dropped above the hand = played (like a click); dropped in the hand = new order.
func _on_card_dropped(v: CardView) -> void:
	if CrtCurve.local_mouse(world).y < HAND_Y - 50:
		_on_card_clicked(v)


func _on_card_clicked(v: CardView) -> void:
	if phase == "caprice_replace":
		if court.caprice_choices(court.player).has(v.entry):
			court.caprice_replace(court.player, v.entry)
			caprice_done.emit()
		else:
			_toast(tr("Put a card that goes on the decree."))
		return
	if phase != "play":
		return
	if court.tutorial and _guide_do() != v.entry:
		_toast(tr(String(_guide().get("text", "Not yet."))))
		return
	var reason := court.can_play(court.player, v.entry)
	if reason != "":
		_toast(reason)
		return
	if D.CARDS[v.card_id()].has("target"):
		pending = v.entry
		var only := String(_guide().get("target", "")) if court.tutorial else ""
		for t in court.targets_for(court.player, v.entry):
			if only == "" or t.id == only:
				seats[t.id].targetable = true
		_toast(tr("Choose a courtier. Right click to cancel."))
		_update_guide()
		return
	_do_play(v.entry, null)


func _do_play(entry: String, target: Courtier, named := "") -> void:
	_cancel_target()
	_played_view = null
	for v in hand_views:
		if is_instance_valid(v) and v.entry == entry:
			_played_view = v
			break
	var pile_before := court.played.size()
	var played_id := Court.card_id(entry)
	if played_id == "swap" and target != null:
		_deal_from = target.seat
	var info := court.play(court.player, entry, target, named)
	_guide_advance(entry)
	if played_id == "whisper" and target != null:
		_show_hand_of(target)
	# author: no text when the table already shows it (a card turned over,
	# a hand laid out, hands swapped, a forced card in the pile)
	var shown := false
	match played_id:
		"rumour":
			for p in court.played:
				if p.get("peeked", false) and p["by"] == target:
					shown = true
		"whisper":
			shown = target != null and not target.hand.is_empty()
		"swap":
			shown = true
		"suggest":
			shown = court.played.size() > pile_before
	if info != "" and not shown:
		_toast(info, 4.0)
		court.say("[color=#%s]%s[/color]" % [PixelUI.GOLD.to_html(false), info])
	elif D.CARDS[Court.card_id(entry)]["kind"] != "instant":
		_toast(tr("Card placed face down."))
	_hide_tip()
	_rebuild_hand()
	_refresh()
	_sync_pile()
	if _played_view != null:
		# an instant card: shown big for a moment, then burns away
		var v := _played_view
		_played_view = null
		# the card itself went to the pile: the pile shows it. Only our own card counts:
		# "Whisper to the king" adds someone else's card, ours still has to burn
		for i in range(pile_before, court.played.size()):
			if court.played[i]["by"] == court.player and court.played[i]["entry"] == entry:
				return
		v.spring = false
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.z_index = 120
		v.shine = 0.0
		var tw := create_tween().set_parallel()
		tw.tween_property(v, "position", Vector2(480 - CardView.W / 2.0, 250), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(v, "scale", Vector2(1.6, 1.6), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(v, "rotation", 0.0, 0.2)
		tw.chain().tween_interval(0.35)
		Sfx.play("card_flip")
		tw.chain().tween_callback(func() -> void: Sfx.play("card_burn"))
		tw.chain().tween_property(v, "scale", Vector2(2.1, 0.2), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(v, "modulate:a", 0.0, 0.16)
		tw.chain().tween_callback(v.queue_free)


## Author: you see who puts cards, each one flies from that courtier to the pile.
func _sync_pile() -> void:
	var n := court.played.size()
	if n < _pile_flown:   # a duel sent cards back to their owners
		_pile_flown = n
		_pile_landed = mini(_pile_landed, n)
		pile_box.queue_redraw()
	for i in range(_pile_flown, n):
		var by: Courtier = court.played[i]["by"]
		if by == court.player and _played_view != null:
			_fly_to_pile(_played_view, i)
			_played_view = null
			continue
		var f := Control.new()
		f.size = Vector2(CardView.W, CardView.H) * PILE_SCALE
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.position = by.seat - f.size / 2.0
		f.modulate.a = 0.0
		var col := by.color
		f.draw.connect(func() -> void: _draw_back(f, Rect2(Vector2.ZERO, f.size), col))
		world.add_child(f)
		var k := i - _pile_flown
		var tw := create_tween()
		tw.tween_interval(0.15 * k)
		tw.tween_property(f, "modulate:a", 1.0, 0.05)
		tw.tween_property(f, "position", _pile_slot(i, n) - f.size / 2.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void:
			_pile_landed = maxi(_pile_landed, i + 1)
			pile_box.queue_redraw()
			Sfx.play("card_land", -6.0, 0.15)
			f.queue_free())
	_pile_flown = n


## Your card: lifts, spins over to the pile, turns face down and shrinks into it.
func _fly_to_pile(v: CardView, i: int) -> void:
	v.spring = false
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.hovered = false
	v.z_index = 120
	var dest := _pile_slot(i, court.played.size()) - Vector2(CardView.W, CardView.H) * 0.5
	Sfx.play("card_whoosh")
	var tw := create_tween()
	tw.tween_property(v, "scale", Vector2(1.3, 1.3), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(v, "position", v.position + Vector2(0, -24), 0.08)
	tw.set_parallel(false)
	tw.tween_property(v, "position", dest, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(v, "rotation", v.rotation + TAU, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(v, "scale", Vector2(PILE_SCALE, PILE_SCALE), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_callback(func() -> void:
		v.face_up = false
		v.queue_redraw()).set_delay(0.16)
	tw.tween_callback(func() -> void:
		_pile_landed = maxi(_pile_landed, i + 1)
		pile_box.queue_redraw()
		_shake = maxf(_shake, 0.25)
		Sfx.play("card_place")
		v.queue_free())


## Pile cards you know (Rumour, Whisper to the king) lie face up in the pile
## (author: show it on the table, not only as text). Turned over with a flip.
func _update_peeks() -> void:
	if court == null:
		return
	var n := court.played.size()
	for k in range(_peeks.size() - 1, -1, -1):
		var pk: Array = _peeks[k]
		var i := court.played.find(pk[0])
		var v: CardView = pk[1]
		if i < 0 or i >= _pile_landed or phase != "play":
			v.queue_free()
			_peeks.remove_at(k)
			continue
		v.position = _pile_slot(i, n) - Vector2(CardView.W, CardView.H) / 2.0
	if phase != "play":
		return
	for i in mini(_pile_landed, n):
		var p: Dictionary = court.played[i]
		if not p.get("peeked", false):
			continue
		var have := false
		for pk in _peeks:
			if pk[0] == p:
				have = true
		if have:
			continue
		var v := CardView.new()
		v.setup(p["entry"], false)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.played_by = p["by"]
		_color_personal(v)
		v.position = _pile_slot(i, n) - Vector2(CardView.W, CardView.H) / 2.0
		v.scale = Vector2(PILE_SCALE, PILE_SCALE)
		v.z_index = 5
		world.add_child(v)
		_peeks.append([p, v])
		var tw := v.create_tween()
		tw.tween_interval(0.15)
		tw.tween_property(v, "scale", Vector2(0.95, 0.95), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(v, "scale:x", 0.0, 0.08)
		tw.tween_callback(func() -> void:
			v.face_up = true
			v.shine = 0.0
			Sfx.play("card_reveal", -2.0, 0.1)
			v.queue_redraw())
		tw.tween_property(v, "scale:x", 0.95, 0.08)
		tw.tween_interval(0.5)
		tw.tween_property(v, "scale", Vector2(PILE_SCALE, PILE_SCALE), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Night whisper: the courtier's hand, face up, by their portrait for a while.
func _show_hand_of(c: Courtier) -> void:
	if c.hand.is_empty():
		return
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.z_index = 60
	var sc := 0.6
	var cw := CardView.W * sc
	var step := cw + 3.0
	var w := step * c.hand.size()
	var at := c.seat + (Vector2(480, 250) - c.seat).normalized() * 110.0
	box.position = Vector2(clampf(at.x - w / 2.0, 6, 954 - w), clampf(at.y - CardView.H * sc / 2.0, 26, 400 - CardView.H * sc))
	world.add_child(box)
	for i in c.hand.size():
		var v := CardView.new()
		v.setup(c.hand[i], true)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_color_personal(v)
		v.pivot_offset = Vector2.ZERO
		v.position = c.seat - box.position
		v.scale = Vector2(0.1, 0.1)
		box.add_child(v)
		var tw := v.create_tween()
		tw.tween_interval(0.06 * i)
		tw.tween_property(v, "position", Vector2(i * step, 0), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(v, "scale", Vector2(sc, sc), 0.25)
	var tw := box.create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(box, "modulate:a", 0.0, 0.4)
	tw.tween_callback(box.queue_free)


## Centre of the i-th face-down card of n: a row under the decree, 6 to a row,
## a second row a little lower and overlapping.
func _pile_slot(i: int, n: int) -> Vector2:
	var step := minf(CardView.W + 10.0, 560.0 / maxf(1.0, n - 1))
	return Vector2(480.0 + (i - (n - 1) / 2.0) * step, ROW_Y)


## A card back (the real one, assets/cards/card_back.png) with its owner's frame.
func _draw_back(ci: CanvasItem, r: Rect2, owner: Color) -> void:
	ci.draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0.04, 0.0, 0.02, 0.5))
	ci.draw_texture_rect(CardView.TEX_BACK, r, false)
	PixelUI.frame(ci, Rect2i(r), owner, 2)


func _cancel_target() -> void:
	pending = ""
	if court != null and court.tutorial:
		_update_guide.call_deferred()
	if name_panel != null:
		name_panel.visible = false
	for s in seats.values():
		s.targetable = false


func _on_seat_clicked(s: SeatView) -> void:
	if pending != "" and s.targetable:
		if D.CARDS[Court.card_id(pending)].get("name_card", false):
			_name_target = s.c
			for t in seats.values():
				t.targetable = false
			name_panel.visible = true
			return
		_do_play(pending, s.c)


# -------------------------------------------------------------- buildings ---

func _on_building_clicked(b: Dictionary) -> void:
	if phase != "play" and phase != "after":
		return
	if court.tutorial and _guide_do() != "buy":
		_toast(tr("Not yet."))
		return
	var reason := court.can_buy(court.player, b)
	if reason != "":
		_toast(reason)
		return
	court.buy(court.player, b)
	_guide_advance("buy")
	seats[court.player.id].flash(PixelUI.GOLD)
	_rebuild_hand()
	_refresh()


## Author: a successful contentment decree - you choose which houses follow you.
func _update_house_pick() -> void:
	var front := court.house_frontier(court.player)
	if court.house_area <= 0.0 or front.is_empty():
		if court.house_area > 0.0 or phase == "houses":
			_toast("", 0.0)
		court.house_area = 0.0
		city.house_pick = {}
		city.queue_redraw()
		phase = "after"
		done_button.text = tr("Next decree")
		done_button.disabled = false
		_refresh()
		_update_guide()
		return
	phase = "houses"
	done_button.disabled = true
	var d := {}
	for i in front:
		d[i] = true
	city.house_pick = d
	city.house_area = court.house_area
	city.queue_redraw()
	_update_guide()
	if court.tutorial:
		_tut_houses_hint(front)
	if not court.tutorial:   # the tutorial has its plate and hint
		_toast(tr("The city is pleased: click a house by your border - the area around it follows you."), 30.0)


func _on_house_clicked(i: int) -> void:
	if phase != "houses":
		return
	var got := court.take_area(court.player, i, court.house_area)
	court.house_area = 0.0
	Sfx.play("card_place")
	seats[court.player.id].flash(court.player.color)
	_update_house_pick()
	_toast(tr("%d houses follow you now.") % got, 3.0)


func _on_building_hovered(b: Dictionary) -> void:
	if b.is_empty():
		_hide_tip()
		return
	var t := "[b]%s[/b]\n" % tr(b["name"])
	if b["owner"] == "":
		t += tr("Nobody owns it.") + "\n"
	else:
		var o := court.get_c(b["owner"])
		t += "[color=#%s]%s[/color]\n" % [o.color.to_html(false), tr("Owner: %s") % tr(o.display_name)]
	t += tr("Income: +%dK per day.") % b["income"]
	var more := "[b]%s[/b]\n\n" % tr(b["name"]) + tr("Income: +%dK per day.") % b["income"]
	if b["card"] != "":
		var card: Dictionary = D.CARDS[b["card"]]
		more += "\n\n" + tr("Every day gives the card \"%s\": %s") % [tr(card["name"]), tr(card["text"])]
	if b["passive"] != "":
		more += "\n\n" + tr("While you own it: %s") % tr(b["passive"])
		if b["id"] == "fortress" and b["used"]:
			more += " " + tr("(already used)")
	if b["owner"] != court.player.id and not (b["owner"] != "" and b["home"] == b["owner"]) 			and not (court.tutorial and court.tut_step < TutorialData.BUY_STEP):
		var reason := court.can_buy(court.player, b)
		var pr := court.price(court.player, b)
		var buy := (tr("Click to buy for %dK.") % pr + ("" if pr == D.BUILDING_PRICE else " " + tr("(far from your houses)"))) if reason == "" else "[color=#%s]%s[/color]" % [PixelUI.DIM.lightened(0.3).to_html(false), reason]
		t += "\n" + buy
		more += "\n\n" + buy
	_show_tip(t, more)


# --------------------------------------------------------------- refresh ---

func _refresh() -> void:
	for s in seats.values():
		s.active = s.c == court.executor and phase != "over"
	var buy := {}
	if phase == "play" or phase == "after":
		for b in court.buildings:
			if court.can_buy(court.player, b) == "" and (not court.tutorial or _guide_do() == "buy"):
				buy[b["id"]] = true
	city.buyable = buy
	if phase == "play":
		var sk := court.decree_skill(court.executor)
		var t := "[center][color=#%s]%s[/color]: " % [court.executor.color.to_html(false), tr(court.executor.display_name)]
		t += tr("skill %d, needs %d") % [sk["value"], court.decree["diff"]]
		if sk["mirror"] != null and (court.player.id == "favourite"):
			t += " (" + tr("Mirror: as the %s") % tr(sk["mirror"].display_name) + ")"
		info_label.text = t + "[/center]"
	pile_box.visible = phase == "play"
	var seller := court.indulgence_seller(court.player)
	# author: in the tutorial a button shows up only when the tutorial gets to it
	var tut := court.tutorial
	indulgence_button.visible = phase == "play" and seller != null and not tut
	if indulgence_button.visible and not TutorialHint.seen("indulgence"):
		_hint_indulgence.call_deferred()
	purse_button.visible = phase == "play" and (not tut or court.tut_step >= TutorialData.PURSE_STEP)
	var pc := court.purse_next_cost(court.player)
	purse_button.text = tr("Purse: full") if pc > D.PURSE_MAX else tr("Purse +1: %dK") % pc
	purse_button.disabled = court.can_purse(court.player) != ""
	if seller != null:
		indulgence_button.text = tr("Indulgence: %dK") % D.INDULGENCE_PRICE
	var m := Vector2i(court.mood, court.war)
	if m != _meters:
		_meters = m
		if not TutorialHint.seen("city"):
			TutorialHint.show_once.call_deferred(self, "city",
				tr("The city scales are shared. Contentment at 0 or war at 20 - everyone loses."),
				Rect2(150, 0, 660, 21))
	if phase == "play" and not TutorialHint.seen("instant") and not _instant_hint_on:
		for v in hand_views:
			if is_instance_valid(v) and D.CARDS[v.card_id()]["kind"] == "instant":
				_instant_hint_on = true
				_hint_instant.call_deferred(v)
				break
	_update_guide()
	pile_box.queue_redraw()
	decree_box.queue_redraw()
	top_bar.queue_redraw()
	while _log_seen < court.log_lines.size():
		log_label.append_text(court.log_lines[_log_seen] + "\n")
		_log_seen += 1


## Author: the first time an "at once" card is in the hand, the tutorial says
## it can be played right away, without waiting (after the card has landed).
func _hint_instant(v: CardView) -> void:
	await get_tree().create_timer(1.0).timeout
	if not is_instance_valid(v) or phase != "play":
		_instant_hint_on = false
		return
	# author: the fan of the hand is tilted, a box round it caught the neighbours;
	# a straight copy of the card stands above the hand while the hint is open
	var ghost := CardView.new()
	ghost.setup(v.entry)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cx := clampf(v.get_global_rect().get_center().x - CardView.W / 2.0, 20.0, 960.0 - CardView.W - 20.0)
	ghost.position = Vector2(roundf(cx), 350.0)   # between the buttons and the hand
	ghost.z_index = 60   # over the hint's dark veil (z 50)
	add_child(ghost)
	await TutorialHint.show_once(self, "instant",
		tr("This card works at once: play it whenever you like, it acts the moment it lands, not at the reveal."),
		Rect2(ghost.position, Vector2(CardView.W, CardView.H)).grow(2))
	ghost.queue_free()


## A radial shade: clear in the middle, near black in the corners (the title's
## look). Used on the select screen and over the city map.
func _corner_shade() -> TextureRect:
	var g := Gradient.new()
	var dark := Color(0.05, 0.01, 0.03)
	g.offsets = PackedFloat32Array([0.0, 0.5, 0.8, 1.0])
	g.colors = PackedColorArray([Color(dark, 0.0), Color(dark, 0.0), Color(dark, 0.6), Color(dark, 0.95)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 1.0)
	gt.width = 240
	gt.height = 135
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.size = Vector2(960, 540)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return shade


func _toast(text: String, time := 2.5) -> void:
	toast.text = text
	_toast_time = time


# --------------------------------------------------------------- drawing ---

## The decree strip (author: no act name, wide, readable): the king's words,
## then skills / difficulty / reward, then the executor line (info_label).
func _draw_decree() -> void:
	var b := decree_box
	var d := court.decree
	var font := PixelUI.FONT
	var w := DECREE_RECT.size.x
	var h := DECREE_RECT.size.y
	b.draw_rect(Rect2(3, 4, w, h), Color(0, 0, 0, 0.45))
	# a chained decree (the act goes on) keeps its red edge: the gold frame tinted red
	PixelUI.gothic_frame(b, Rect2(0, 0, w, h), Color(1.0, 0.55, 0.5) if d["chain"] else Color.WHITE)
	# the king's words, in the middle of the space above the meta line
	var text_h := font.get_multiline_string_size(tr(d["name"]), HORIZONTAL_ALIGNMENT_CENTER, w - 20, 14, 2).y
	b.draw_multiline_string(font, Vector2(10, 6 + (h - 52 - text_h) / 2.0 + 11), tr(d["name"]), HORIZONTAL_ALIGNMENT_CENTER, w - 20, 14, 2, PixelUI.INK)
	var sk: Array[String] = []
	for s in d["skills"]:
		sk.append(tr(D.SKILLS[s]))
	var meta := "%s   %s" % [" / ".join(sk), tr("Difficulty %d") % d["diff"]]
	b.draw_string(font, Vector2(0, h - 34), meta, HORIZONTAL_ALIGNMENT_CENTER, w, 14, Color("a8a090"))
	# author: what success and failure do, right in the strip (was behind Shift)
	var ok := tr("Success: %s") % _effects(d["ok"], d["reward"], true)
	var bad := tr("Failure: %s") % (_effects(d["bad"], 0, true) + ", " + tr("blame to the executor"))
	b.draw_string(font, Vector2(8, h - 21), ok, HORIZONTAL_ALIGNMENT_CENTER, w / 2.0 - 8, 14, Color("8fd080"))
	b.draw_string(font, Vector2(w / 2.0, h - 21), bad, HORIZONTAL_ALIGNMENT_CENTER, w / 2.0 - 8, 14, Color("e07a6a"))


func _draw_pile() -> void:
	var n := court.played.size()
	var size := Vector2(CardView.W, CardView.H) * PILE_SCALE
	for i in mini(_pile_landed, n):
		var c := _pile_slot(i, n)
		_draw_back(pile_box, Rect2(c - size / 2.0, size), (court.played[i]["by"] as Courtier).color)   # whose card


func _draw_top_bar() -> void:
	var t := top_bar
	var font := PixelUI.FONT
	t.draw_rect(Rect2(0, 0, 960, 20), Color("0a090e"))
	t.draw_rect(Rect2(0, 20, 960, 1), Color("6e5a3c"))
	# author: Population was useless - only two scales left
	_meter(t, 230, tr("Contentment"), court.mood, Color("60c868"))
	_meter(t, 510, tr("War threat"), court.war, PixelUI.KING_RED)
	_draw_story_track(t)


## Author (2026-11-20): the end came out of nowhere - a strip shows how far the story is.
## One pip per decree, grouped by part: acts, crises, finale, the last decree.
func _draw_story_track(t: CanvasItem) -> void:
	if court == null or court.decree.is_empty() or court.tutorial:
		return
	var names := [tr("Acts"), tr("Crises"), tr("Finale"), tr("Last decree")]
	var cur: int = mini(court.story_part - 1, names.size() - 1)
	var step := court.part_step()
	var x := 942.0   # clear of the CRT corner
	var total := 0
	for n in court.part_sizes:
		total += int(n)
	x -= total * 5 + (court.part_sizes.size() - 1) * 5
	var label: String = names[cur]
	var lw := PixelUI.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	t.draw_string(PixelUI.FONT, Vector2(x - 8 - lw, 14), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PixelUI.GOLD)
	for part in court.part_sizes.size():
		for i in int(court.part_sizes[part]):
			var col := Color("4a4058")                           # still ahead
			if part < cur or (part == cur and i < step):
				col = Color("8a7448")                            # done
			elif part == cur and i == step:
				col = PixelUI.GOLD                               # now
			var hgt := 10.0 if part == cur and i == step else 8.0
			t.draw_rect(Rect2(x, 10 - hgt / 2.0, 3, hgt), col)
			x += 5
		x += 5


func _meter(ci: CanvasItem, x: int, label: String, v: int, col: Color) -> void:
	var font := PixelUI.FONT
	var bx := x + 72
	# label hugs its bar from the left (author: it was unclear which label goes with which bar)
	var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	ci.draw_string(font, Vector2(bx - 13 - lw, 14), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PixelUI.INK)
	# author: gothic frame from the UI pack round the blocks
	PixelUI.gothic_meter(ci, Vector2(bx - 10, 1), D.METER_MAX, v, col)
	# author: the exact number, not only the bar
	ci.draw_string(font, Vector2(bx + D.METER_MAX * 5 + 12, 14), "%d/%d" % [v, D.METER_MAX], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col.lightened(0.3))


# ---------------------------------------------------------------- tooltips ---

## Short text by the cursor; `more` (if any) is read with Shift in the window
## on the right (author: the tooltip was a solid wall of text).
func _show_tip(text: String, more := "") -> void:
	tip_label.text = ""
	tip_label.append_text(text)
	_tip_detail = more
	tip_key.visible = more != ""
	tip.visible = not detail.visible
	tip.z_index = 30   # above the hand
	_tip_card = null
	if detail.visible:
		_open_detail()   # the window follows what you point at


func _hide_tip() -> void:
	if tip != null:
		tip.visible = false
		_tip_detail = ""
		_close_detail()


func _toggle_detail() -> void:
	if detail == null:
		return
	if detail.visible:
		_close_detail()
		tip.visible = _tip_detail != ""
	elif _tip_detail != "" and tip.visible:
		_open_detail()


func _open_detail() -> void:
	if _tip_detail == "":
		_close_detail()
		return
	detail_label.text = ""
	detail_label.append_text(_tip_detail)
	detail.reset_size()
	if not detail.visible:
		detail.visible = true
		detail.scale = Vector2(0.92, 0.92)
		detail.pivot_offset = Vector2(detail.size.x, 0)
		detail.create_tween().tween_property(detail, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tip.visible = false


func _close_detail() -> void:
	if detail != null:
		detail.visible = false


## A keycap that says "Shift" (author: the bare arrow wasn't clear).
func _draw_shift_key() -> void:
	var k := tip_key
	var font := PixelUI.FONT
	var w := k.size.x
	k.draw_rect(Rect2(1, 2, w - 1, 13), Color(0, 0, 0, 0.5))
	k.draw_rect(Rect2(0, 0, w - 1, 13), Color("3a2c22"))
	PixelUI.frame(k, Rect2i(0, 0, int(w) - 1, 13), PixelUI.GOLD)
	k.draw_string(font, Vector2(0, 11), "Shift", HORIZONTAL_ALIGNMENT_CENTER, w - 1, 14, PixelUI.GOLD)


func _on_card_hover(v: CardView, on: bool) -> void:
	if not on:
		_hide_tip()
		return
	var id := v.card_id()
	var card: Dictionary = D.CARDS[id]
	var short := tr("Own decree +%d, someone else's -%d") % [card["power"], card["power"]] if card["kind"] == "influence" else tr(D.CARD_SHORT[id])
	var t := "[b]%s[/b]\n%s" % [tr(card["name"]), short]
	var reason := court.can_play(court.player, v.entry) if phase == "play" else ""
	if reason != "":
		t += "\n[color=#%s]%s[/color]" % [PixelUI.KING_RED.to_html(false), reason]
	var more := "[b]%s[/b]\n\n%s" % [tr(card["name"]), tr(card["text"])]
	if card["kind"] == "instant":
		more += "\n\n" + tr("Played at once and face up, not at the reveal.")
	if card.get("cost", 0) > 0:
		more += "\n" + tr("Costs %dK.") % card["cost"]
	if v.is_building():
		more += "\n\n[color=#%s]%s[/color]" % [PixelUI.DIM.lightened(0.3).to_html(false), tr("From your building: comes back every day, vanishes when played.")]
	_show_tip(t, more)
	_tip_card = v


func _on_seat_hover(s: SeatView, on: bool) -> void:
	if not on:
		_hide_tip()
		return
	var c := s.c
	var t := "[b][color=#%s]%s[/color][/b]\n" % [c.color.to_html(false), tr(c.display_name)]
	t += tr("Blame: %s of %d") % [Court._num(c.blame), int(Court.blame_limit(c))] + "\n"
	t += "%dK" % c.coins
	_show_tip(t, _courtier_tip(c, true))


func _courtier_tip(c: Courtier, live: bool) -> String:
	var ch: Dictionary = D.CHARACTERS[c.id]
	var t := "[b][color=#%s]%s[/color][/b]\n" % [c.color.to_html(false), tr(c.display_name)]
	var sk: Array[String] = []
	for s in D.SKILLS:
		sk.append("%s %d" % [tr(D.SKILLS[s]), c.skills[s]])
	t += ", ".join(sk) + "\n"
	if live:
		t += tr("Blame: %s of %d") % [Court._num(c.blame), int(Court.blame_limit(c))] + "\n"
		t += tr("Money: %dK, cards in hand: %d") % [c.coins, c.hand.size()] + "\n"
		var bs: Array[String] = []
		for b in court.owned(c):
			bs.append(tr(b["name"]))
		t += tr("Buildings: %s") % (", ".join(bs) if not bs.is_empty() else "-") + "\n"
	var card: Dictionary = D.CARDS[ch["card"]]
	t += "\n" + tr("Personal card: [b]%s[/b] - %s") % [tr(card["name"]), tr(card["text"])]
	t += "\n" + tr("Passive: %s") % tr(ch["passive"])
	return t


func _decree_tip() -> String:
	var d := court.decree
	var t := "[b]%s[/b]\n" % tr(d["name"])
	t += tr("Success: %s") % _effects(d["ok"], d["reward"]) + "\n"
	t += tr("Failure: %s") % _effects(d["bad"], 0) + "\n"
	t += tr("Failure: the executor takes 1 blame, the king may take a building.") + "\n"
	return t


func _effects(m: Dictionary, reward: int, short := false) -> String:
	var names := {"mood": "Contentment", "war": "War threat"}
	var parts: Array[String] = []
	if reward > 0:
		parts.append(tr("+%dK") % reward if short else tr("+%dK to the executor") % reward)
	for k in m:
		parts.append("%s %s" % [tr(names[k]), _signed(m[k])])
	return ", ".join(parts) if not parts.is_empty() else tr("nothing")


# --------------------------------------------------------------- overlays ---

## Title screen: the author's picture (art/all.pxo), animated (TitleView), under the CRT.
func _show_title() -> void:
	Music.play("feast")
	phase = "title"
	var box := Control.new()
	box.size = Vector2(960, 540)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(box)
	_title = box
	_crt.shader = CRT_TITLE_SHADER
	_apply_crt()
	var pic := TitleView.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(pic)
	var hint := Label.new()
	hint.text = tr("Click to begin")
	hint.position = Vector2(0, 508)
	hint.size = Vector2(960, 20)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_shadow_color", PixelUI.BG)
	hint.add_theme_constant_override("shadow_offset_x", 1)
	hint.add_theme_constant_override("shadow_offset_y", 1)
	box.add_child(hint)
	var tw := hint.create_tween().set_loops()
	tw.tween_property(hint, "modulate:a", 0.3, 0.9)
	tw.tween_property(hint, "modulate:a", 1.0, 0.9)
	box.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and phase == "title":
			Sfx.play("card_reveal")
			_close_title())


func _close_title() -> void:
	_title.queue_free()
	_title = null
	_show_select()


func _show_select() -> void:
	Music.play("feast")
	phase = "select"
	# author: the select screen keeps the title's CRT look; the game's own CRT
	# comes back when the game starts (_select_play)
	_crt.shader = CRT_TITLE_SHADER
	_apply_crt()
	if world != null:
		world.queue_free()
		world = null
		hand_views.clear()
		seats.clear()
	_hide_tip()
	if _over != null:
		_over.queue_free()
		_over = null
	# author (reference): burgundy damask wallpaper behind the select page
	_select = TextureRect.new()
	(_select as TextureRect).texture = SEL_WALL
	(_select as TextureRect).stretch_mode = TextureRect.STRETCH_TILE
	(_select as TextureRect).expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_select.size = Vector2(960, 540)
	_select.add_child(_corner_shade())   # author: dark corners like the title screen
	add_child(_select)
	# author: no title lines on top for now, he'll write his own
	_select_i = 0
	_select_page()


## Author: one courtier at a time, leafed with arrows (and the keys), faces of
## all six below. Portrait in the gothic frame, name, skills in a column; the
## personal card itself and what it does, the passive, the starting building,
## the difficulty in stars.
func _select_page() -> void:
	if _select == null:
		return
	if _select_box != null:
		_select_box.queue_free()
	var id: String = _sel_order()[_select_i]
	var c := Courtier.new(id)
	var ch: Dictionary = D.CHARACTERS[id]
	var box := Control.new()
	box.size = Vector2(960, 540)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_select_box = box
	_select.add_child(box)
	# the panel, the portrait frame, dividers, stars, the strip of faces
	box.draw.connect(func() -> void:
		PixelUI.gothic_frame(box, Rect2(150, 92, 660, 316), Color.WHITE, true)
		box.draw_rect(Rect2(155, 97, 650, 306), PixelUI.BG)   # dark burgundy inside, not brown
		PixelUI.gothic_frame(box, Rect2(176, 112, 144, 176), Color.WHITE, true)
		box.draw_rect(Rect2(181, 117, 134, 166), Color("12050a"))   # author: dark burgundy behind the face
		box.draw_texture_rect(c.portrait, Rect2(184, 120, 128, 160), false)
		# author: the skills get a frame of their own
		PixelUI.gothic_frame(box, Rect2(180, 316, 136, 80), Color.WHITE, true)
		box.draw_rect(Rect2(185, 321, 126, 70), Color("12050a"))
		_draw_stars(box, Vector2(662, 340), int(D.DIFFICULTY.get(id, 3)))
		# author: the faces get a long dark frame of their own, like the skills
		# author: thin lines, small corners, wide enough to clear the faces
		box.draw_rect(Rect2(318, 412, 324, 72), Color("12050a"))
		PixelUI.thin_frame(box, Rect2(318, 412, 324, 72))
		_draw_sel_corners(box, _strip_rect(_select_i, _sel_order().size()).grow(7)))
	# name and skills in a column
	var nm := Label.new()
	nm.text = tr(c.display_name).to_upper()
	nm.position = Vector2(166, 292)
	nm.position = Vector2(166, 286)
	nm.size = Vector2(164, 28)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_theme_font_size_override("font_size", 28)
	nm.add_theme_color_override("font_color", c.color)
	box.add_child(nm)
	var y := 324
	for sk in D.SKILLS:
		var l := Label.new()
		l.text = tr(D.SKILLS[sk])
		l.position = Vector2(196, y)
		l.add_theme_font_size_override("font_size", 14)
		box.add_child(l)
		var v := Label.new()
		v.text = str(c.skills[sk])
		v.position = Vector2(280, y)
		v.size = Vector2(20, 12)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.add_theme_font_size_override("font_size", 14)
		v.add_theme_color_override("font_color", PixelUI.GOLD)
		box.add_child(v)
		y += 13
	# personal card: the card itself + what it does
	var card: Dictionary = D.CARDS[ch["card"]]
	# author: face | text | the card, big, on the right
	_sel_head(box, tr("Personal card"), 104)
	var cv := CardView.new()
	cv.setup(ch["card"])
	cv.position = Vector2(690, 172)   # scales round its centre: top-left lands at (660, 130)
	cv.scale = Vector2(2, 2)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.modulate = Color(0.62, 0.58, 0.6)   # author: dimmed here so it sits in the page; in play it stays bright
	box.add_child(cv)
	var ct := _rich(Rect2(366, 124, 270, 70))
	ct.append_text("[b]%s[/b]\n%s" % [tr(card["name"]), tr(card["text"])])
	box.add_child(ct)
	# passive
	_sel_head(box, tr("Passive"), 200)
	var pt := _rich(Rect2(366, 218, 270, 50))
	pt.append_text(tr(ch["passive"]))
	box.add_child(pt)
	# starting building
	_sel_head(box, tr("Starting building"), 290)
	var bid: String = ch["building"]
	var bd: Dictionary = D.BUILDINGS[bid]
	var bt := TextureRect.new()
	bt.texture = load("res://assets/city/b_%s.png" % bid)
	bt.modulate = c.color
	bt.position = Vector2(366, 310)
	box.add_child(bt)
	var bl := _rich(Rect2(402, 310, 236, 80))
	var btxt := "[b]%s[/b]  " % tr(bd["name"]) + tr("Income: +%dK per day.") % bd["income"]
	if bd["passive"] != "":
		btxt += "\n" + tr(bd["passive"])
	bl.append_text(btxt)
	box.add_child(bl)
	# difficulty
	var dl := Label.new()
	dl.text = tr("Difficulty")
	dl.position = Vector2(662, 322)
	dl.add_theme_font_size_override("font_size", 14)
	dl.add_theme_color_override("font_color", PixelUI.GOLD)
	box.add_child(dl)
	# arrows, clicks on the faces, play
	for side in [-1, 1]:
		var a := Button.new()
		a.text = "<" if side < 0 else ">"
		a.size = Vector2(40, 26)
		a.position = Vector2(100 if side < 0 else 820, 237)
		a.pressed.connect(_select_step.bind(side))
		box.add_child(a)
	var n := _sel_order().size()
	for k in n:
		var hit := TextureRect.new()   # the face itself, full colour (author)
		hit.texture = load("res://assets/portraits/%s.png" % _sel_order()[k])
		hit.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hit.stretch_mode = TextureRect.STRETCH_SCALE
		hit.position = _strip_rect(k, n).position
		hit.size = _strip_rect(k, n).size
		hit.mouse_filter = Control.MOUSE_FILTER_STOP
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit.gui_input.connect(func(e: InputEvent) -> void:
			var mb := e as InputEventMouseButton
			if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _select_i != k:
				_select_i = k
				Sfx.play("card_flip")
				_select_page())
		box.add_child(hit)
	var play := Button.new()
	play.text = tr("Play")
	play.size = Vector2(120, 26)
	play.position = Vector2(420, 494)
	play.pressed.connect(_select_play)
	box.add_child(play)
	# author (2026-11-24): the tutorial, only by this button (always as the Treasurer)
	var tut := Button.new()
	tut.text = tr("Tutorial")
	tut.size = Vector2(110, 26)
	tut.position = Vector2(298, 494)
	tut.pressed.connect(_select_tutorial)
	box.add_child(tut)


## Author: the chosen face gets small thin corners round it, clear of the face
## (the pack's selector was wide and covered it).
func _draw_sel_corners(ci: CanvasItem, r: Rect2) -> void:
	var gold := Color("e0a030")
	var lite := Color("f0c860")
	var arm := 5
	var p0 := Vector2i(r.position)
	var p1 := Vector2i(r.end) - Vector2i.ONE
	for c in [Vector2i(p0.x, p0.y), Vector2i(p1.x, p0.y), Vector2i(p0.x, p1.y), Vector2i(p1.x, p1.y)]:
		var dx := 1 if c.x == p0.x else -1
		var dy := 1 if c.y == p0.y else -1
		for i in arm:
			ci.draw_rect(Rect2(c + Vector2i(dx * i, 0), Vector2.ONE), gold)
			ci.draw_rect(Rect2(c + Vector2i(0, dy * i), Vector2.ONE), gold)
		ci.draw_rect(Rect2(c, Vector2.ONE), lite)


func _strip_rect(k: int, n: int) -> Rect2:
	var w := 32.0
	var gap := 18.0
	var x0 := 480.0 - (n * w + (n - 1) * gap) / 2.0
	return Rect2(x0 + k * (w + gap), 428, w, 40)


func _sel_head(box: Control, text: String, y: int) -> void:
	var l := Label.new()
	l.text = text
	l.position = Vector2(366, y)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", PixelUI.GOLD)
	box.add_child(l)


## Author: the select screen goes from the easiest courtier to the hardest
## (by D.DIFFICULTY; equal stars keep the D.PLAYABLE order).
func _sel_order() -> Array:
	var ids: Array = D.PLAYABLE.duplicate()
	ids.sort_custom(func(a, b) -> bool:
		var da := int(D.DIFFICULTY.get(a, 3))
		var db := int(D.DIFFICULTY.get(b, 3))
		return da < db if da != db else D.PLAYABLE.find(a) < D.PLAYABLE.find(b))
	return ids


func _select_step(d: int) -> void:
	_select_i = posmod(_select_i + d, _sel_order().size())
	Sfx.play("card_flip")
	_select_page()


func _select_tutorial() -> void:
	_select.queue_free()
	_select = null
	_select_box = null
	_start(TutorialData.CHARACTER, true)


func _select_play() -> void:
	var id: String = _sel_order()[_select_i]
	_select.queue_free()
	_select = null
	_select_box = null
	if not RETRO_IN_GAME:
		_crt.shader = CRT_SHADER
		_apply_crt()
	_start(id)


## Pixel stars, gold for the difficulty, dark for the rest (of 5).
func _draw_stars(ci: CanvasItem, pos: Vector2, n: int) -> void:
	var star := ["....#....", "...###...", "#########", ".#######.", "..#####..", ".###.###.", ".##...##."]
	for s in 5:
		var col := PixelUI.GOLD if s < n else Color("3a2a2a")
		for sy in star.size():
			for sx in star[sy].length():
				if star[sy][sx] == "#":
					ci.draw_rect(Rect2(pos + Vector2(s * 12 + sx, sy), Vector2.ONE), col)


func _show_over() -> void:
	Music.play("throne")
	phase = "over"
	_refresh()
	_over = ColorRect.new()
	(_over as ColorRect).color = Color(PixelUI.BG, 0.92)
	_over.size = Vector2(960, 540)
	add_child(_over)
	move_child(_over, get_child_count() - 2)
	var title := Label.new()
	var text := ""
	match court.game_over:
		"executed":
			title.text = tr("EXECUTED")
			text = court.game_over_reason if court.game_over_reason != "" else tr("The king needed a scapegoat. It was you.")
			if court.story_done:
				text = tr(court.ending_text) + "\n" + text + "\n" + tr("The real poisoner was the %s.") % tr(court.poisoner.display_name)
		"run_end":
			title.text = tr("YOU WON") if court.player_won() else tr("YOU SURVIVED")
			text = tr(court.ending_text) + "\n" + court.accusation_text
		"won":
			title.text = tr("YOU SURVIVED")
			text = tr("Everyone else went to the block. The king trusts only you now.")
		"coup":
			title.text = tr("COUP") if not court.player_won() else tr("YOU TOOK THE THRONE")
			text = court.game_over_reason + " " + tr("The Marshal took power in the chaos.")
		"city_fell":
			title.text = tr("THE CITY FELL")
			text = court.game_over_reason + " " + tr("Nobody at court survived.")
	title.position = Vector2(0, 190)
	title.size = Vector2(960, 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", PixelUI.GOLD if court.player_won() else PixelUI.KING_RED)
	_over.add_child(title)
	var body := Label.new()
	# hidden goals are revealed only now (author)
	text += "\n\n" + tr("Your secret goal: %s") % tr(D.GOALS[court.player.id]) + " " \
		+ (tr("Done.") if court.goal_met(court.player) else tr("Not done."))
	var done: Array[String] = []
	for c in court.courtiers:
		if c != court.player and court.goal_met(c):
			done.append(tr(c.display_name))
	text += "\n" + tr("Secret goals fulfilled: %s") % (", ".join(done) if not done.is_empty() else tr("nobody"))
	body.text = text + "\n" + tr("Days at court: %d") % court.round_num
	body.position = Vector2(200, 230)
	body.size = Vector2(560, 160)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_over.add_child(body)
	var again := Button.new()
	again.text = tr("Play again")
	again.position = Vector2(430, 400)
	again.size = Vector2(100, 22)
	again.pressed.connect(_show_select)
	_over.add_child(again)
