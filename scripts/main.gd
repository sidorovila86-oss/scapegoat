extends Control
## Prototype screen, 960x540. Left: the power tree (king, queen at his side,
## you, your five people). Right: the decree, the city, the outcome, the chronicle.

const PORTRAIT_KING := preload("res://assets/portraits/king.png")
const CRT_SHADER := preload("res://shaders/crt.gdshader")

const HALF := 480
const KING_POS := Vector2(208, 6)
const QUEEN_POS := Vector2(332, 6)
const YOU_POS := Vector2(206, 120)
const SUB_Y := 254
const SUB_STEP := 82
const CITY_POS := Vector2(560, 92)

var game: Game
var cards: Array[OfficialCard] = []   ## your five people, in tree order
var queen_card: OfficialCard
var city: City
var waiting_next := false

var _favour_label: Label
var _day_label: Label
var _decree_label: Label
var _needs_label: Label
var _hint_label: RichTextLabel
var _dossier: RichTextLabel
var _result: RichTextLabel
var _log: RichTextLabel
var _next_button: Button
var _over: Control
var _over_title: Label
var _over_text: Label


## Language of the game: "ru" while testing, "en" for the jam build.
const LOCALE := "ru"


func _ready() -> void:
	TranslationServer.set_locale(LOCALE)
	theme = PixelUI.make_theme()
	_build()
	_new_game()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F11:
		var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)


# ---------------------------------------------------------------- build ---

func _build() -> void:
	var king := TextureRect.new()
	king.texture = PORTRAIT_KING
	king.position = KING_POS
	king.size = Vector2(64, 80)
	king.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	add_child(king)
	_label(tr("THE KING"), Vector2(KING_POS.x - 40, 88), 144, PixelUI.KING_RED, HORIZONTAL_ALIGNMENT_CENTER)

	queen_card = OfficialCard.new()
	queen_card.position = QUEEN_POS
	add_child(queen_card)
	queen_card.hovered.connect(_on_card_hovered)
	queen_card.unhovered.connect(_on_card_unhovered)

	_label(tr("YOU"), Vector2(YOU_POS.x - 40, YOU_POS.y + 85), 148, PixelUI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_favour_label = _label("", Vector2(0, YOU_POS.y + 102), HALF, PixelUI.INK, HORIZONTAL_ALIGNMENT_CENTER)

	for i in 5:
		var card := OfficialCard.new()
		card.position = Vector2(_sub_x(i), SUB_Y)
		add_child(card)
		cards.append(card)
		card.hovered.connect(_on_card_hovered)
		card.unhovered.connect(_on_card_unhovered)
		card.picked.connect(_on_card_picked)

	_dossier = _rich(Rect2(16, 366, 448, 168))

	var rx := HALF + 16
	_day_label = _label("", Vector2(rx, 6), 448, PixelUI.DIM)
	_label(tr("THE KING DECREES:"), Vector2(rx, 18), 448, PixelUI.KING_RED)
	_decree_label = _label("", Vector2(rx, 30), 448, PixelUI.INK)
	_decree_label.add_theme_font_size_override("font_size", 14)
	_decree_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_decree_label.size.y = 32
	_needs_label = _label("", Vector2(rx, 62), 448, PixelUI.DIM)
	_hint_label = _rich(Rect2(rx, 76, 448, 12))

	city = City.new()
	city.position = CITY_POS
	add_child(city)

	_result = _rich(Rect2(rx, 292, 448, 110))
	_next_button = Button.new()
	_next_button.text = tr("Next decree")
	_next_button.position = Vector2(rx, 404)
	_next_button.pressed.connect(_on_next)
	add_child(_next_button)
	_next_button.size = Vector2(100, 16)
	_label(tr("CHRONICLE"), Vector2(rx, 426), 448, PixelUI.DIM)
	_log = _rich(Rect2(rx, 438, 448, 96))
	_log.scroll_following = true

	_build_game_over()
	_build_crt()


func _sub_x(i: int) -> float:
	var total := 5 * OfficialCard.W + 4 * (SUB_STEP - OfficialCard.W)
	return (HALF - total) / 2.0 + i * SUB_STEP


func _build_game_over() -> void:
	_over = ColorRect.new()
	(_over as ColorRect).color = Color(PixelUI.BG, 0.94)
	_over.size = Vector2(960, 540)
	_over.visible = false
	add_child(_over)
	_over_title = Label.new()
	_over_title.position = Vector2(0, 200)
	_over_title.size = Vector2(960, 30)
	_over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_over_title.add_theme_font_size_override("font_size", 28)
	_over.add_child(_over_title)
	_over_text = Label.new()
	_over_text.position = Vector2(280, 238)
	_over_text.size = Vector2(400, 40)
	_over_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_over_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_over.add_child(_over_text)
	var again := Button.new()
	again.text = tr("Serve a new king")
	again.position = Vector2(430, 292)
	again.pressed.connect(_new_game)
	_over.add_child(again)
	again.size = Vector2(100, 16)


## Full-screen CRT post-effect on top of everything.
func _build_crt() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var rect := ColorRect.new()
	rect.size = Vector2(960, 540)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = CRT_SHADER
	rect.material = mat
	layer.add_child(rect)


func _label(text: String, pos: Vector2, width: float, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = Vector2(width, 10)
	l.horizontal_alignment = align
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _rich(rect: Rect2) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.position = rect.position
	r.size = rect.size
	r.bbcode_enabled = true
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func _draw() -> void:
	var c := PixelUI.DIM
	var kx := KING_POS.x + 32
	# King -> queen (side branch) and king -> you.
	draw_rect(Rect2(KING_POS.x + 64, KING_POS.y + 40, QUEEN_POS.x - KING_POS.x - 64, 1), c)
	draw_rect(Rect2(kx, 100, 1, YOU_POS.y - 100), c)
	# Empty frame for you (the author will draw the advisor later).
	PixelUI.frame(self, Rect2i(Vector2i(YOU_POS), Vector2i(68, 84)), PixelUI.INK.darkened(0.4))
	# Favour bar.
	if game:
		var col := PixelUI.KING_RED if game.execution_risk() > 0.0 else PixelUI.GOLD
		PixelUI.bar(self, Vector2i(roundi(kx - PixelUI.bar_width(20) / 2.0), roundi(YOU_POS.y + 97)), game.king_favour, col, 20)
	# You -> your five people.
	var y0 := YOU_POS.y + 112
	var first := _sub_x(0) + OfficialCard.W / 2.0
	var last := _sub_x(4) + OfficialCard.W / 2.0
	draw_rect(Rect2(kx, y0, 1, 246 - y0), c)
	draw_rect(Rect2(first, 246, last - first + 1, 1), c)
	for i in 5:
		draw_rect(Rect2(_sub_x(i) + OfficialCard.W / 2.0, 246, 1, SUB_Y - 246), c)
	# City frame and the split between halves.
	PixelUI.frame(self, Rect2i(Vector2i(CITY_POS) - Vector2i(2, 2), Vector2i(City.TW * City.TILE + 4, City.TH * City.TILE + 4)), c)
	draw_rect(Rect2(HALF, 6, 1, 528), c)


# ----------------------------------------------------------------- flow ---

func _new_game() -> void:
	game = Game.new()
	var subs := game.subordinates()
	for i in cards.size():
		_bind(cards[i], subs[i])
	for o in game.officials:
		if not o.subordinate:
			_bind(queen_card, o)
			queen_card.enabled = false
	city.setup(game)
	_log.text = ""
	_over.visible = false
	_show_decree()


func _bind(card: OfficialCard, o: Official) -> void:
	if card.official == null:
		card.setup(o)
	else:
		card.official = o  # same people in the same order, only numbers change


func _show_decree() -> void:
	waiting_next = false
	_next_button.visible = false
	_result.text = ""
	_day_label.text = tr("DAY %d") % game.day
	_decree_label.text = tr(game.decree.text)
	var names := []
	for s in game.decree.skills:
		names.append(tr(Game.SKILL_NAMES[s]))
	_needs_label.text = tr("Needs: %s.   Hand it to one of your people.") % " + ".join(names)
	_hint_label.text = ""
	_dossier.text = "[color=#4a4e66]%s[/color]" % tr("Hover a portrait to see their chance. Click to hand them the decree.")
	_refresh()


func _refresh() -> void:
	var risk := game.execution_risk()
	_favour_label.text = tr("King's favour: %d") % roundi(game.king_favour)
	if risk > 0.0:
		_favour_label.text += tr("   EXECUTION RISK %d%%") % roundi(risk * 100)
	_favour_label.add_theme_color_override("font_color", PixelUI.KING_RED if risk > 0.0 else PixelUI.INK)
	for card in cards:
		card.enabled = not waiting_next
		card.queue_redraw()
	queen_card.queue_redraw()
	queue_redraw()


func _on_card_hovered(card: OfficialCard) -> void:
	card.highlight = true
	card.queue_redraw()
	_show_dossier(card.official)
	if waiting_next or not card.official.subordinate:
		return
	var o := card.official
	var c := game.chance(o, game.decree)
	var verdict := ("[color=#d83a34]%s[/color]" % tr("a setup, and they will know it")) if game.is_setup(o, game.decree) \
		else ("[color=#e8d8b0]%s[/color]" % tr("a fair task"))
	_hint_label.text = "[color=#%s]%s[/color]" % [o.color.to_html(false), tr(o.display_name)] + tr(": %d%% chance, %s") % [c, verdict]


func _on_card_unhovered(card: OfficialCard) -> void:
	card.highlight = false
	card.queue_redraw()
	if not waiting_next:
		_hint_label.text = ""


func _show_dossier(o: Official) -> void:
	var t := "[color=#%s]%s[/color]\n" % [o.color.to_html(false), tr(o.display_name).to_upper()]
	if not o.subordinate:
		t += "[color=#4a4e66]%s[/color]\n" % tr("At the king's side, not under you. You cannot give her orders.")
	t += tr("Trust in you: %d") % roundi(o.trust_you) + "      " + tr("King's trust in them:") + " [color=#d83a34]%d[/color]" % roundi(o.trust_king)
	if o.subordinate and o.trust_king > game.king_favour:
		t += "   [color=#d83a34]%s[/color]" % tr("the king trusts them more than you")
	t += "\n"
	if o.trust_you >= Cfg.REVEAL_SKILLS:
		var parts := []
		for s in Game.SKILL_NAMES:
			parts.append("%s %d" % [tr(Game.SKILL_NAMES[s]), o.skills[s]])
		t += ", ".join(parts) + "\n"
	else:
		t += "[color=#4a4e66]%s[/color]\n" % (tr("Skills: ???  (trust %d+)") % Cfg.REVEAL_SKILLS)
	if o.trust_you >= Cfg.REVEAL_TRAITS:
		for trait_id in o.traits:
			t += tr(Game.TRAIT_NAMES[trait_id]) + "\n"
	else:
		t += "[color=#4a4e66]%s[/color]" % (tr("Character: ???  (trust %d+)") % Cfg.REVEAL_TRAITS)
	_dossier.text = t


func _on_card_picked(card: OfficialCard) -> void:
	if waiting_next or game.game_over != "" or not card.official.subordinate:
		return
	var r := game.assign(card.official)
	var o: Official = r["official"]
	var t := ""
	t += ("[color=#60c868]%s[/color] " % tr("DONE.")) if r["success"] else ("[color=#d83a34]%s[/color] " % tr("FAILED."))
	t += tr("The %s took it on (%d%%).") % [tr(o.display_name), r["chance"]] + "\n"
	for line in r["lines"]:
		t += line + "\n"
	t += "\n"
	t += _delta_line(tr("%s's trust in you") % tr(o.display_name), r["trust_you_before"], o.trust_you)
	t += _delta_line(tr("King's trust in the %s") % tr(o.display_name), r["trust_king_before"], o.trust_king)
	t += _delta_line(tr("King's favour to you"), r["favour_before"], game.king_favour)
	if r.has("rival"):
		var rival: Official = r["rival"]
		t += "[color=#d83a34]%s[/color]\n" % (tr("The king trusts the %s more than you. Chance they take your place: %d%%.") % [tr(rival.display_name), roundi(r["coup_chance"] * 100)])
	_result.text = t
	city.flash(o.id, r["success"])

	var mark := ("[color=#60c868]%s[/color]" % tr("done")) if r["success"] else ("[color=#d83a34]%s[/color]" % tr("failed"))
	_log.append_text(tr("Day %d: ") % game.day + "[color=#%s]%s[/color] %s. %s\n" % [o.color.to_html(false), tr(o.display_name), mark, tr((r["decree"] as Decree).text)])

	waiting_next = true
	_next_button.visible = true
	_show_dossier(o)
	_hint_label.text = ""
	_refresh()
	if game.game_over != "":
		_next_button.text = "..."
		_next_button.disabled = true
		get_tree().create_timer(1.5).timeout.connect(_show_game_over)


func _delta_line(what: String, before: float, after: float) -> String:
	var d := roundi(after) - roundi(before)
	var col := "#60c868" if d > 0 else ("#d83a34" if d < 0 else "#4a4e66")
	return "%s: %d -> %d [color=%s](%+d)[/color]\n" % [what, roundi(before), roundi(after), col, d]


func _on_next() -> void:
	game.next_decree()
	_show_decree()


func _show_game_over() -> void:
	_next_button.text = tr("Next decree")
	_next_button.disabled = false
	_over.visible = true
	if game.game_over == "execution":
		_over_title.text = tr("EXECUTED")
		_over_title.add_theme_color_override("font_color", PixelUI.KING_RED)
		_over_text.text = tr("The king needed someone to blame. It was you.") + "\n" + tr("You served %d days.") % game.day
	else:
		_over_title.text = tr("REPLACED")
		_over_title.add_theme_color_override("font_color", game.usurper.color)
		_over_text.text = tr("The king trusted the %s more than you. They took your chair.") % tr(game.usurper.display_name) + "\n" + tr("You served %d days.") % game.day
