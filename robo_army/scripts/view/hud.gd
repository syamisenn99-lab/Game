class_name Hud
extends CanvasLayer
## 操作画面：耐久・時間・速度ボタン・生産比率・敵の数・結果画面

signal pause_pressed
signal speed_pressed(value: int)
signal ratio_changed(id: String, value: int)
signal retry_pressed

const SPEEDS: Array[int] = [1, 2, 4]
const PANEL := Color("161c2c")
const CARD := Color("222b42")
const BUTTON := Color("33405f")
const ACTIVE := Color("f2b632")
const DIM := Color("aebbd6")

var sim: BattleSim

var _root := Control.new()
var _base_bars: Array[ProgressBar] = []
var _base_labels: Array[Label] = []
var _time: Label
var _pause: Button
var _speed_buttons := {}
var _cards := {}  ## ロボの種類 -> その欄の部品
var _enemy_counts := {}
var _paused_label: Label
var _next_label: Label
var _next_bar: ProgressBar
var _result: Control
var _result_title: Label
var _result_text: Label


func _ready() -> void:
	var theme := Theme.new()
	theme.default_font = GameFont.get_font()
	theme.default_font_size = 22
	_root.theme = theme
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_top()
	_build_bottom()
	_build_result()


func setup(new_sim: BattleSim) -> void:
	sim = new_sim
	_result.hide()
	show_ratio()


func refresh() -> void:
	var full := [Balance.FACTORY_HP, Balance.FORT_HP]
	for i in 2:
		_base_bars[i].value = sim.base_hp[i] / full[i] * 100.0
		_base_labels[i].text = "%d ／ %d" % [ceili(sim.base_hp[i]), int(full[i])]
	_time.text = _clock(sim.time)
	for id in Balance.ROBOT_IDS:
		_cards[id]["count"].text = "戦場に %d体" % sim.count(BattleSim.ROBOT, id)
	for id in Balance.ENEMY_IDS:
		_enemy_counts[id].text = "%d体" % sim.count(BattleSim.ENEMY, id)
	var line := sim.production
	if sim.units[BattleSim.ROBOT].size() >= Balance.MAX_ROBOTS:
		_next_label.text = "戦場が満員のため、生産は待機中（上限%d体）" % Balance.MAX_ROBOTS
	elif line.current != "":
		_next_label.text = "生産中：%s" % Balance.UNITS[line.current]["name"]
	else:
		_next_label.text = "生産中"
	if line.current != "":
		_next_bar.value = line.progress / float(Balance.UNITS[line.current]["build_time"]) * 100.0
	else:
		_next_bar.value = 0.0


func show_speed(speed: int, paused: bool) -> void:
	_paint(_pause, ACTIVE if paused else BUTTON)
	_pause.text = "再開" if paused else "一時停止"
	_paused_label.visible = paused
	for s in SPEEDS:
		_paint(_speed_buttons[s], ACTIVE if s == speed and not paused else BUTTON)


func show_ratio() -> void:
	for id in Balance.ROBOT_IDS:
		var card: Dictionary = _cards[id]
		card["slider"].set_value_no_signal(sim.production.ratio[id])
		card["percent"].text = "%d%%" % roundi(sim.production.share(id) * 100.0)


func show_result() -> void:
	_result_title.text = "勝利！ 砦を落とした" if sim.victory else "敗北… 工場が壊された"
	_result_title.add_theme_color_override("font_color", Color("ffd95a") if sim.victory else Color("ff8a80"))
	var made := PackedStringArray()
	var built_total := 0
	for id in Balance.ROBOT_IDS:
		made.append("%s %d体" % [Balance.UNITS[id]["name"], sim.built[id]])
		built_total += sim.built[id]
	var beaten := PackedStringArray()
	var killed_total := 0
	for id in Balance.ENEMY_IDS:
		beaten.append("%s %d体" % [Balance.UNITS[id]["name"], sim.killed[id]])
		killed_total += sim.killed[id]
	_result_text.text = "かかった時間　%s\n\n送り出したロボ　%d体\n%s\n\n倒した敵　%d体\n%s" % [
		_clock(sim.time), built_total, "　".join(made), killed_total, "　".join(beaten)]
	_paused_label.hide()
	_result.show()


func _clock(seconds: float) -> String:
	return "%d分%02d秒" % [int(seconds) / 60, int(seconds) % 60]


# ---------- 画面の組み立て ----------

func _build_top() -> void:
	_box(_root, Rect2(0, 0, 1600, 80), PANEL)
	_build_base_bar("自軍工場の耐久", Rect2(24, 10, 480, 60), Color("3fa9ff"), HORIZONTAL_ALIGNMENT_LEFT)
	_build_base_bar("魔王軍の砦の耐久", Rect2(1096, 10, 480, 60), Color("ef5350"), HORIZONTAL_ALIGNMENT_RIGHT)
	_time = _label(_root, Rect2(520, 20, 125, 40), "", 24, HORIZONTAL_ALIGNMENT_CENTER)
	_pause = _button(_root, Rect2(650, 16, 130, 48), "一時停止")
	_pause.pressed.connect(func() -> void: pause_pressed.emit())
	for i in SPEEDS.size():
		var s := SPEEDS[i]
		var b := _button(_root, Rect2(790 + i * 96, 16, 88, 48), "%d倍" % s)
		b.pressed.connect(func() -> void: speed_pressed.emit(s))
		_speed_buttons[s] = b
	_paused_label = _label(_root, Rect2(600, 88, 400, 44), "一時停止中（比率は変えられます）", 24, HORIZONTAL_ALIGNMENT_CENTER)
	_paused_label.add_theme_color_override("font_color", ACTIVE)


func _build_base_bar(title: String, rect: Rect2, color: Color, align: HorizontalAlignment) -> void:
	_label(_root, Rect2(rect.position, Vector2(rect.size.x, 28)), title, 20, align)
	var bar := _bar(_root, Rect2(rect.position + Vector2(0, 30), Vector2(rect.size.x, 28)), color)
	# 砦の耐久は右端を基準に減らす（画面の左右対称に合わせる）
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	_base_bars.append(bar)
	_base_labels.append(_label(bar, Rect2(0, 0, rect.size.x, 28), "", 18, HORIZONTAL_ALIGNMENT_CENTER))


func _build_bottom() -> void:
	_box(_root, Rect2(0, 645, 1600, 255), PANEL)
	_label(_root, Rect2(24, 652, 300, 32), "ロボの生産比率", 24)
	_next_label = _label(_root, Rect2(420, 652, 520, 32), "", 20, HORIZONTAL_ALIGNMENT_RIGHT)
	_next_bar = _bar(_root, Rect2(955, 660, 209, 18), Color("8bd450"))
	for i in Balance.ROBOT_IDS.size():
		_build_card(Balance.ROBOT_IDS[i], Rect2(24 + i * 385, 692, 370, 192))
	_build_enemy_panel(Rect2(1190, 655, 386, 229))


func _build_card(id: String, rect: Rect2) -> void:
	var d: Dictionary = Balance.UNITS[id]
	var card := _box(_root, rect, CARD)
	_icon(card, id, Vector2(38, 38), 1.0)
	_label(card, Rect2(76, 8, 170, 34), d["name"], 26)
	var count := _label(card, Rect2(216, 12, 140, 28), "", 18, HORIZONTAL_ALIGNMENT_RIGHT)
	count.add_theme_color_override("font_color", DIM)
	var note := _label(card, Rect2(76, 42, 290, 28), d["note"], 16)
	note.add_theme_color_override("font_color", DIM)
	var percent := _label(card, Rect2(0, 72, rect.size.x, 50), "", 36, HORIZONTAL_ALIGNMENT_CENTER)
	percent.add_theme_color_override("font_color", UnitArt.COLORS[id].lightened(0.35))
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = Balance.RATIO_MAX
	slider.step = 1
	slider.tick_count = Balance.RATIO_MAX + 1
	slider.ticks_on_borders = true
	slider.focus_mode = Control.FOCUS_NONE
	slider.position = Vector2(72, 132)
	slider.size = Vector2(rect.size.x - 144, 44)
	card.add_child(slider)
	slider.value_changed.connect(func(v: float) -> void: ratio_changed.emit(id, int(v)))
	var minus := _button(card, Rect2(12, 130, 50, 48), "－")
	minus.pressed.connect(func() -> void: slider.value -= 1)
	var plus := _button(card, Rect2(rect.size.x - 62, 130, 50, 48), "＋")
	plus.pressed.connect(func() -> void: slider.value += 1)
	_cards[id] = {"slider": slider, "percent": percent, "count": count, "minus": minus, "plus": plus}


func _build_enemy_panel(rect: Rect2) -> void:
	var panel := _box(_root, rect, Color("35202e"))
	_label(panel, Rect2(16, 6, 350, 32), "戦場にいる魔王軍", 22)
	for i in Balance.ENEMY_IDS.size():
		var id := Balance.ENEMY_IDS[i]
		var y := 44.0 + i * 60.0
		_icon(panel, id, Vector2(40, y + 28), 1.0)
		_label(panel, Rect2(80, y, 180, 32), Balance.UNITS[id]["name"], 22)
		var note := _label(panel, Rect2(80, y + 28, 290, 26), Balance.UNITS[id]["note"], 16)
		note.add_theme_color_override("font_color", DIM)
		_enemy_counts[id] = _label(panel, Rect2(250, y, 120, 32), "", 22, HORIZONTAL_ALIGNMENT_RIGHT)


func _build_result() -> void:
	_result = Control.new()
	_result.size = Vector2(1600, 900)
	_root.add_child(_result)
	_box(_result, Rect2(0, 0, 1600, 900), Color(0.02, 0.03, 0.06, 0.65))
	var panel := _box(_result, Rect2(400, 180, 800, 500), CARD)
	_result_title = _label(panel, Rect2(0, 30, 800, 70), "", 48, HORIZONTAL_ALIGNMENT_CENTER)
	_result_text = _label(panel, Rect2(0, 115, 800, 270), "", 24, HORIZONTAL_ALIGNMENT_CENTER)
	var retry := _button(panel, Rect2(250, 405, 300, 70), "もう一度戦う")
	retry.add_theme_font_size_override("font_size", 30)
	_paint(retry, ACTIVE)
	retry.pressed.connect(func() -> void: retry_pressed.emit())
	_result.hide()


# ---------- 部品 ----------

func _style(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(8)
	return s


func _box(parent: Node, rect: Rect2, color: Color) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.add_theme_stylebox_override("panel", _style(color))
	parent.add_child(p)
	return p


func _label(parent: Node, rect: Rect2, text: String, font_size: int, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	l.position = rect.position
	l.size = rect.size
	return l


func _bar(parent: Node, rect: Rect2, color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.step = 0.01
	b.add_theme_stylebox_override("background", _style(Color("0b0f1a")))
	b.add_theme_stylebox_override("fill", _style(color))
	parent.add_child(b)
	b.position = rect.position
	b.size = rect.size
	return b


func _button(parent: Node, rect: Rect2, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	b.position = rect.position
	b.size = rect.size
	_paint(b, BUTTON)
	return b


func _paint(b: Button, color: Color) -> void:
	b.add_theme_stylebox_override("normal", _style(color))
	b.add_theme_stylebox_override("hover", _style(color.lightened(0.15)))
	b.add_theme_stylebox_override("pressed", _style(color.darkened(0.2)))
	var text := Color("2b1d00") if color == ACTIVE else Color.WHITE
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, text)


func _icon(parent: Node, id: String, at: Vector2, facing: float) -> void:
	var art := UnitArt.create(id, 18.0, facing)
	art.position = at
	parent.add_child(art)
