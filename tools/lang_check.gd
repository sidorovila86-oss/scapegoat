extends SceneTree
## Author (2026-12-01): does the game run in English? Walks the screens and prints
## every visible label; fails loudly if a Russian string shows up with locale en.

var t: Control
var bad: Array[String] = []
var checked := 0


func _init() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _scan(where: String) -> void:
	if t == null or not is_instance_valid(t):
		return
	var found: Array[String] = []
	_collect(t, found)
	for s in found:
		checked += 1
		if _has_cyrillic(s):
			bad.append("%s: %s" % [where, s])
	print("%-14s labels %d" % [where, found.size()])


func _collect(n: Node, out: Array[String]) -> void:
	if n is Label:
		var l := n as Label
		if l.visible and l.text.strip_edges() != "":
			out.append(l.text)
	elif n is RichTextLabel:
		var r := n as RichTextLabel
		if r.visible and r.get_parsed_text().strip_edges() != "":
			out.append(r.get_parsed_text())
	elif n is Button:
		var b := n as Button
		if b.visible and b.text.strip_edges() != "":
			out.append(b.text)
	for c in n.get_children():
		_collect(c, out)


func _has_cyrillic(s: String) -> bool:
	for i in s.length():
		var c := s.unicode_at(i)
		if (c >= 0x0410 and c <= 0x044F) or c == 0x0401 or c == 0x0451:
			return true
	return false


func _run() -> void:
	t = load("res://scenes/table.tscn").instantiate()
	root.add_child(t)
	await _wait(30)
	# the table loads the locale from user://settings.cfg, so set it AFTER and re-apply
	SettingsPanel.locale = "en"
	SettingsPanel.apply()
	await _wait(10)
	_scan("title")
	t._close_title()
	await _wait(15)
	_scan("select")
	t._select_play()
	await _wait(20)
	_scan("prologue")
	t._on_done()
	await _wait(40)
	_scan("play")
	# the settings panel
	t._open_settings()
	await _wait(15)
	_scan("settings")
	t._settings.close()
	await _wait(10)
	# reveal
	t._on_done()
	await _wait(400)
	_scan("reveal+after")
	# the tutorial too
	t._start(TutorialData.CHARACTER, true)
	await _wait(60)
	_scan("tutorial")
	print("---")
	print("labels checked: ", checked)
	if bad.is_empty():
		print("OK: no Russian text with locale=en")
	else:
		print("FOUND ", bad.size(), " Russian labels:")
		for b in bad:
			print("  ", b)
	quit()
