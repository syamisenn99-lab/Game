class_name Hud
extends CanvasLayer
## 操作画面：耐久・時間・速度ボタン・建設の道具・両軍の数・結果画面

signal pause_pressed
signal speed_pressed(value: int)
signal tool_pressed(id: String)
signal rotate_pressed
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
var _tools := {}  ## 道具の種類 -> ボタン
var _built := {}  ## ロボの種類 -> 作った数の文字
var _counts := {}  ## ロボ・敵の種類 -> 戦場にいる数の文字
var _turn: Button
var _hint: Label
var _paused_label: Label
var _full: Label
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


func refresh() -> void:
	var full := [Balance.FACTORY_HP, Balance.FORT_HP]
	for i in 2:
		_base_bars[i].value = sim.base_hp[i] / full[i] * 100.0
		_base_labels[i].text = "%d ／ %d" % [ceili(sim.base_hp[i]), int(full[i])]
	_time.text = _clock(sim.time)
	for id in Balance.ROBOT_IDS:
		_counts[id].text = "%d" % sim.count(BattleSim.ROBOT, id)
		_built[id].text = "計%d体" % sim.built[id]
	for id in Balance.ENEMY_IDS:
		_counts[id].text = "%d" % sim.count(BattleSim.ENEMY, id)
	_full.visible = not sim.has_room() and not sim.is_over


func show_speed(speed: int, paused: bool, started: bool) -> void:
	_paint(_pause, ACTIVE if paused else BUTTON)
	_pause.text = "戦闘開始" if not started else ("再開" if paused else "一時停止")
	_paused_label.text = "一時停止中（工場は作れます）" if started else "工場を作って「戦闘開始」！ 前線を押すと土地が広がる"
	_paused_label.visible = paused
	for s in SPEEDS:
		_paint(_speed_buttons[s], ACTIVE if s == speed and (not paused or not started) else BUTTON)


func show_tool(id: String) -> void:
	for t in _tools:
		_paint(_tools[t], ACTIVE if t == id else BUTTON)
		for l: Label in _tools[t].find_children("*", "Label", true, false):
			l.add_theme_color_override("font_color", Color("2b1d00") if t == id else Color.WHITE)


func show_dir(dir: int) -> void:
	_turn.text = "次に置く向き：%s（R）" % ["右", "下", "左", "上"][dir]


func show_hint(text: String) -> void:
	_hint.text = text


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
	_box(_root, Rect2(0, 0, 1600, 72), PANEL)
	_build_base_bar("自軍工場の耐久", Rect2(24, 6, 480, 60), Color("3fa9ff"), HORIZONTAL_ALIGNMENT_LEFT)
	_build_base_bar("魔王軍の砦の耐久", Rect2(1096, 6, 480, 60), Color("ef5350"), HORIZONTAL_ALIGNMENT_RIGHT)
	_time = _label(_root, Rect2(520, 16, 125, 40), "", 24, HORIZONTAL_ALIGNMENT_CENTER)
	_pause = _button(_root, Rect2(650, 12, 130, 48), "一時停止")
	_pause.pressed.connect(func() -> void: pause_pressed.emit())
	for i in SPEEDS.size():
		var s := SPEEDS[i]
		var b := _button(_root, Rect2(790 + i * 96, 12, 88, 48), "%d倍" % s)
		b.pressed.connect(func() -> void: speed_pressed.emit(s))
		_speed_buttons[s] = b
	_paused_label = _label(_root, Rect2(400, 280, 800, 40), "", 26, HORIZONTAL_ALIGNMENT_CENTER)
	_paused_label.add_theme_color_override("font_color", ACTIVE)
	_full = _label(_root, Rect2(500, 474, 600, 32), "戦場が満員のため、組立機は待機中（上限%d体）" % Balance.MAX_ROBOTS, 20, HORIZONTAL_ALIGNMENT_CENTER)


## 戦場にいる数
func _build_count(parent: Node, id: String, at: Vector2, facing: float) -> void:
	_icon(parent, id, at, facing, 14.0)
	_counts[id] = _label(parent, Rect2(at + Vector2(26, -18), Vector2(50, 36)), "", 24)


func _build_base_bar(title: String, rect: Rect2, color: Color, align: HorizontalAlignment) -> void:
	_label(_root, Rect2(rect.position, Vector2(rect.size.x, 28)), title, 20, align)
	var bar := _bar(_root, Rect2(rect.position + Vector2(0, 30), Vector2(rect.size.x, 28)), color)
	# 砦の耐久は右端を基準に減らす（画面の左右対称に合わせる）
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	_base_bars.append(bar)
	_base_labels.append(_label(bar, Rect2(0, 0, rect.size.x, 28), "", 18, HORIZONTAL_ALIGNMENT_CENTER))


func _build_bottom() -> void:
	var panel := _box(_root, Rect2(0, 716, 1600, 184), PANEL)
	_build_tool(panel, Building.CONVEYOR, "コンベア", Rect2(12, 10, 160, 50))
	_build_tool(panel, Building.MINER, "採掘機", Rect2(180, 10, 160, 50))
	_build_tool(panel, Building.PROCESSOR, "加工機", Rect2(12, 66, 160, 50))
	_build_tool(panel, FactoryView.ERASE, "消す", Rect2(180, 66, 160, 50))
	_turn = _button(panel, Rect2(12, 124, 328, 48), "")
	_turn.pressed.connect(func() -> void: rotate_pressed.emit())
	for i in Balance.ROBOT_IDS.size():
		_build_assembler(panel, Balance.ROBOT_IDS[i], Rect2(356, 10 + i * 56, 428, 50))
	_hint = _label(panel, Rect2(804, 10, 400, 116), "", 19)
	_hint.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_hint.size = Vector2(400, 116)
	_legend(panel, Vector2(816, 150), FactoryView.WAIT, "材料待ち")
	_legend(panel, Vector2(960, 150), FactoryView.JAM, "詰まり")
	_label(panel, Rect2(1226, 6, 360, 30), "戦場にいる数", 18).add_theme_color_override("font_color", DIM)
	for i in 3:
		_build_count(panel, Balance.ROBOT_IDS[i], Vector2(1250 + i * 118, 66), 1.0)
		_build_count(panel, Balance.ENEMY_IDS[i], Vector2(1250 + i * 118, 136), -1.0)


func _build_tool(parent: Node, id: String, title: String, rect: Rect2) -> Button:
	var b := _button(parent, rect, "")
	b.pressed.connect(func() -> void: tool_pressed.emit(id))
	_tools[id] = b
	if id == FactoryView.ERASE:
		_label(b, Rect2(0, 0, rect.size.x, rect.size.y), title, 22, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_tool_icon(b, Rect2(8, 7, 36, 36)).building = id
		_label(b, Rect2(52, 0, 105, rect.size.y), title, 21)
	return b


## 組立機のボタン。ロボの絵、名前、必要な材料、作った数を並べる。
func _build_assembler(parent: Node, id: String, rect: Rect2) -> void:
	var b := _button(parent, rect, "")
	b.pressed.connect(func() -> void: tool_pressed.emit(id))
	_tools[id] = b
	_icon(b, id, Vector2(26, 26), 1.0, 14.0)
	_label(b, Rect2(54, 0, 120, rect.size.y), Balance.UNITS[id]["name"], 22)
	var x := 176.0
	var needs: Dictionary = Balance.RECIPES[id]["needs"]
	for item in needs:
		_tool_icon(b, Rect2(x, 13, 24, 24)).item = item
		_label(b, Rect2(x + 26, 0, 54, rect.size.y), "×%d" % needs[item], 20)
		x += 72.0
	_built[id] = _label(b, Rect2(328, 0, 92, rect.size.y), "", 18, HORIZONTAL_ALIGNMENT_RIGHT)


func _tool_icon(parent: Node, rect: Rect2) -> ToolIcon:
	var icon := ToolIcon.new()
	icon.position = rect.position
	icon.size = rect.size
	parent.add_child(icon)
	return icon


func _legend(parent: Node, at: Vector2, color: Color, text: String) -> void:
	var dot := _box(parent, Rect2(at - Vector2(9, 9), Vector2(18, 18)), color)
	dot.add_theme_stylebox_override("panel", _style(color, 9))
	_label(parent, Rect2(at + Vector2(16, -18), Vector2(120, 36)), text, 18)


func _build_result() -> void:
	_result = Control.new()
	_result.size = Vector2(1600, 900)
	_root.add_child(_result)
	_box(_result, Rect2(0, 0, 1600, 900), Color(0.02, 0.03, 0.06, 0.65))
	var panel := _box(_result, Rect2(400, 180, 800, 500), CARD)
	_result_title = _label(panel, Rect2(0, 30, 800, 70), "", 48, HORIZONTAL_ALIGNMENT_CENTER)
	_result_text = _label(panel, Rect2(0, 115, 800, 270), "", 24, HORIZONTAL_ALIGNMENT_CENTER)
	var retry := _button(panel, Rect2(220, 405, 360, 70), "工場へ戻って再挑戦")
	retry.add_theme_font_size_override("font_size", 30)
	_paint(retry, ACTIVE)
	retry.pressed.connect(func() -> void: retry_pressed.emit())
	_result.hide()


# ---------- 部品 ----------

func _style(color: Color, corner := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(corner)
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


func _icon(parent: Node, id: String, at: Vector2, facing: float, radius: float) -> void:
	var art := UnitArt.create(id, radius, facing)
	art.position = at
	parent.add_child(art)
