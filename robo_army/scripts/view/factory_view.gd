class_name FactoryView
extends Node2D
## 工場の絵と、設備を置く・回す・消す操作。

signal hint_changed(text: String)
signal dir_changed(dir: int)

const CELL := Balance.CELL
const ORIGIN := Vector2(0, Balance.MAP_TOP)
const FLASH_TIME := 0.9
const ERASE := "erase"
const GOOD := Color("7dff9a")
const WAIT := Color("ffd23e")
const JAM := Color("ff4b4b")

var factory: FactorySim
var tool := Building.CONVEYOR
var tool_dir := 0:
	set(value):
		tool_dir = value
		dir_changed.emit(value)

var _hover := Vector2i(-1, -1)
var _dragging := false
var _erasing := false
var _last := Vector2i.ZERO
var _turn_on_release := false
var _clock := 0.0
var _step_part := 0.0
var _flashes := {}  ## 占領・失陥した列 -> 光る演出の情報
var _hint := ""

var _floor := Node2D.new()
var _live := Node2D.new()


func _ready() -> void:
	position = ORIGIN
	add_child(_floor)
	add_child(_live)
	_floor.draw.connect(_draw_floor)
	_live.draw.connect(_draw_live)


func setup(new_factory: FactorySim) -> void:
	factory = new_factory
	factory.layout_changed.connect(_floor.queue_redraw)
	_floor.queue_redraw()


## 新しい戦闘のはじめに、土地の表示を最初へ戻す
func reset_land() -> void:
	_flashes.clear()
	_floor.queue_redraw()


## 土地が広がったら明るく、失ったら赤く、その列を光らせる
func on_columns_changed(from: int, to: int) -> void:
	for x in range(mini(from, to), maxi(from, to)):
		_flashes[x] = {"age": 0.0, "won": to > from}
	_floor.queue_redraw()


func select_tool(id: String) -> void:
	tool = id
	_update_hint()


## 回すボタンとRキー。設備の上ならその設備を、何もなければ次に置く向きを回す。
func rotate_here() -> void:
	var b := factory.at(_hover)
	if b != null and b.can_rotate():
		factory.turn(_hover, (b.dir + 1) % 4)
	else:
		rotate_tool()


func rotate_tool() -> void:
	tool_dir = (tool_dir + 1) % 4
	_update_hint()


func refresh(step_part: float, delta: float) -> void:
	_clock += delta
	_step_part = step_part if delta > 0.0 else 0.0
	for x in _flashes.keys():
		_flashes[x]["age"] += delta
		if _flashes[x]["age"] >= FLASH_TIME:
			_flashes.erase(x)
	_update_hint()
	_live.queue_redraw()


# ---------- 操作 ----------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.pressed and not event.echo and event.keycode == KEY_R:
			rotate_here()
		return
	if not event is InputEventMouse:
		return
	var local: InputEventMouse = make_input_local(event)
	var cell := Vector2i((local.position / CELL).floor())
	_hover = cell if factory.inside(cell) else Vector2i(-1, -1)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			if not event.pressed:
				_release()
			elif factory.inside(cell) and not factory.is_road(cell):
				_press(cell, event.button_index == MOUSE_BUTTON_RIGHT)
	elif event is InputEventMouseMotion and _dragging:
		if event.button_mask == 0:
			_release()  # 工場の外でボタンが離されていた
		else:
			_drag_to(cell)


func _press(cell: Vector2i, erase: bool) -> void:
	_dragging = true
	_erasing = erase or tool == ERASE
	_last = cell
	_turn_on_release = false
	if _erasing:
		factory.remove(cell)
		return
	var b := factory.at(cell)
	# 同じ設備の上を押したら回す。コンベアの道具は、どの設備の上でも置きかえずに回す。
	if b != null and (b.kind == tool or tool == Building.CONVEYOR):
		_turn_on_release = true
	else:
		factory.place(tool, cell, factory.natural_dir(tool, cell, tool_dir))


func _release() -> void:
	if _turn_on_release:
		var b := factory.at(_last)
		if b != null:
			factory.turn(_last, (b.dir + 1) % 4)
	_dragging = false
	_turn_on_release = false


## 速く動かしてもマスを飛ばさないよう、1マスずつ進める
func _drag_to(cell: Vector2i) -> void:
	while _last != cell and _dragging:
		var gap := cell - _last
		var move := Vector2i(signi(gap.x), 0) if absi(gap.x) >= absi(gap.y) else Vector2i(0, signi(gap.y))
		var next := _last + move
		if not factory.inside(next) or factory.is_road(next):
			return
		_turn_on_release = false
		if _erasing:
			factory.remove(next)
		elif tool == Building.CONVEYOR:
			_draw_belt(_last, next, FactorySim.DIRS.find(move))
		elif factory.at(next) == null:
			factory.place(tool, next, factory.natural_dir(tool, next, tool_dir))
		_last = next


## なぞった方向へコンベアを伸ばす。通り道の設備は消さずにつなぐ。
func _draw_belt(from: Vector2i, to: Vector2i, dir: int) -> void:
	factory.turn(from, dir)
	tool_dir = dir
	var b := factory.at(to)
	if b == null:
		factory.place(Building.CONVEYOR, to, dir)
	elif b.kind != Building.CONVEYOR:
		_dragging = false  # 設備に着いたら、そこでつなぎ終わり


# ---------- 案内文 ----------

func _update_hint() -> void:
	var text := _describe(factory.at(_hover))
	if factory.inside(_hover):
		if factory.is_road(_hover):
			text = "ここは戦場の道。設備は置けない"
		elif not factory.is_owned(_hover):
			text = "まだ魔王軍の土地。前線を押し上げると使える" if factory.at(_hover) == null else "敵地にあるので止まっている。取り返すと、また動き出す"
	if text != _hint:
		_hint = text
		hint_changed.emit(text)


func _describe(b: Building) -> String:
	if b == null:
		match tool:
			Building.CONVEYOR: return "コンベア：なぞった向きに物を運ぶ。設備から設備へなぞるとつながる"
			Building.MINER: return "採掘機：茶色（鉄）か紫（魔石）の地面に置く。三角の向きに物を出す"
			Building.PROCESSOR: return "加工機：鉄2個で鉄板1個、魔石2個で魔力核1個。三角の向きに出す"
			ERASE: return "消す：クリックかなぞって消す（無料）。右クリックならいつでも消せる"
		return "%s：%s。材料は上下左右どこからでも入る" % [Balance.UNITS[tool]["name"], Balance.UNITS[tool]["note"]]
	var title := building_name(b.kind)
	if b.is_jammed():
		if b.kind == Building.CONVEYOR and not b.cargo.is_empty():
			return "%s：%sが詰まっている。行き先が満杯か、受け取れない物が混ざっている" % [title, Balance.ITEMS[b.cargo[0].item]["name"]]
		return "%s：出口が詰まっている。三角の先をコンベアにつなごう" % title
	var missing := b.missing()
	if missing != "":
		if b.kind == Building.PROCESSOR and b.stock["iron"] + b.stock["magic"] == 0:
			return "%s：鉄か魔石が届いていない" % title
		return "%s：%sが足りない" % [title, Balance.ITEMS[missing]["name"]]
	if b.is_assembler():
		var parts := PackedStringArray()
		var needs: Dictionary = Balance.RECIPES[b.kind]["needs"]
		for item in needs:
			parts.append("%s %d／%d" % [Balance.ITEMS[item]["name"], mini(b.stock[item], needs[item]), needs[item]])
		return "%s：順調（%s）" % [title, "、".join(parts)]
	return "%s：順調" % title


static func building_name(kind: String) -> String:
	match kind:
		Building.CONVEYOR: return "コンベア"
		Building.MINER: return "採掘機"
		Building.PROCESSOR: return "加工機"
	return "組立機（%s）" % Balance.UNITS[kind]["name"]


# ---------- 絵 ----------

func _center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * CELL


## 列 from から to の手前までの、道をのぞいた上下の土地
func _land_rects(from: int, to: int) -> Array[Rect2]:
	var w := (to - from) * CELL
	return [
		Rect2(from * CELL, 0, w, Balance.ROAD_TOP * CELL),
		Rect2(from * CELL, Balance.ROAD_BOTTOM * CELL, w, (Balance.GRID_SIZE.y - Balance.ROAD_BOTTOM) * CELL),
	]


func _draw_floor() -> void:
	var own := factory.owned_columns
	for rect in _land_rects(0, own):
		_floor.draw_rect(rect, Color("1d2940"))
	for rect in _land_rects(own, Balance.GRID_SIZE.x):
		_floor.draw_rect(rect, Color("2a1822"))
	for x in Balance.GRID_SIZE.x:
		for y in Balance.GRID_SIZE.y:
			var ore := factory.ore_at(Vector2i(x, y))
			if ore == "":
				continue
			var c: Color = FactoryArt.ITEM_COLORS[ore]
			_floor.draw_rect(Rect2(x * CELL, y * CELL, CELL, CELL), Color(c, 0.3))
			for i in 3:
				var spot := Vector2(0.25 + 0.25 * i, 0.3 + 0.4 * ((x + y + i) % 2))
				_floor.draw_circle((Vector2(x, y) + spot) * CELL, 4.0, Color(c, 0.65))
	for x in own + 1:
		for rect in _land_rects(x, x + 1):
			_floor.draw_line(rect.position, rect.position + Vector2(0, rect.size.y), Color(1, 1, 1, 0.06))
	for y in Balance.GRID_SIZE.y + 1:
		if y <= Balance.ROAD_TOP or y >= Balance.ROAD_BOTTOM:
			_floor.draw_line(Vector2(0, y * CELL), Vector2(own * CELL, y * CELL), Color(1, 1, 1, 0.06))
	for b: Building in factory.buildings.values():
		if b.kind == Building.CONVEYOR:
			FactoryArt.draw_building(_floor, b.kind, b.dir, b.ore, _center(b.cell), CELL)


func _draw_live() -> void:
	var all: Array = []
	for b: Building in factory.buildings.values():
		if factory.is_owned(b.cell):
			all.append(b)
		elif b.kind != Building.CONVEYOR:
			_draw_machine(b)
	# 敵地の設備は止まっているので、暗く沈める
	for rect in _land_rects(factory.owned_columns, Balance.GRID_SIZE.x):
		_live.draw_rect(rect, Color(0.12, 0.03, 0.07, 0.55))
	for b: Building in all:
		if b.kind == Building.CONVEYOR:
			_draw_flow(b)
	for b: Building in all:
		if b.kind == Building.CONVEYOR:
			_draw_cargo(b)
	for b: Building in all:
		if b.kind != Building.CONVEYOR:
			_draw_machine(b)
	for b: Building in all:
		_draw_badge(b)
	_draw_hover()
	for x in _flashes:
		var k: float = 1.0 - _flashes[x]["age"] / FLASH_TIME
		var c := Color(0.75, 0.95, 1.0, 0.45 * k) if _flashes[x]["won"] else Color(1.0, 0.2, 0.2, 0.4 * k)
		for rect in _land_rects(x, x + 1):
			_live.draw_rect(rect, c)


## コンベアの流れる向きを示す矢印
func _draw_flow(b: Building) -> void:
	var forward := Vector2(FactorySim.DIRS[b.dir])
	var side := Vector2(-forward.y, forward.x)
	var shift := 0.0 if b.is_jammed() else fmod(_clock * Balance.CONVEYOR_SPEED, 1.0) - 0.5
	var tip := _center(b.cell) + forward * (shift * CELL * 0.7 + 5.0)
	var c := Color(JAM, 0.8) if b.is_jammed() else Color(1, 1, 1, 0.22)
	_live.draw_polyline(PackedVector2Array([tip - forward * 8 + side * 8, tip, tip - forward * 8 - side * 8]), c, 3.0)


func _draw_cargo(b: Building) -> void:
	var middle := _center(b.cell)
	var way_out := Vector2(FactorySim.DIRS[b.dir]) * CELL
	for c in b.cargo:
		var p := c.progress
		if c.moving:
			p = minf(p + Balance.CONVEYOR_SPEED * BattleSim.STEP * _step_part, 1.0)
		# 前半は入ってきた側から中央へ、後半は中央から出口へ
		var way := Vector2(FactorySim.DIRS[c.from_dir]) * CELL if p < 0.5 else way_out
		FactoryArt.draw_item(_live, c.item, middle + way * (p - 0.5), 7.5)


func _draw_machine(b: Building) -> void:
	var at := _center(b.cell)
	if b.is_assembler() or b.kind == Building.PROCESSOR:
		if b.working != "":
			at += Vector2(sin(_clock * 45.0) * 1.2, 0)  # 動いている間は小きざみに震える
	FactoryArt.draw_building(_live, b.kind, b.dir, b.ore, at, CELL)
	var rate := 0.0
	if b.is_assembler():
		_draw_robot_mark(b.kind, at)
		if b.working != "":
			rate = b.progress / float(Balance.RECIPES[b.kind]["time"])
	elif b.kind == Building.PROCESSOR:
		if b.working != "":
			FactoryArt.draw_item(_live, b.working, at, 6.0)
			rate = b.progress / Balance.PROCESS_TIME
	else:
		rate = b.progress / Balance.MINER_TIME
	if rate > 0.0:
		_live.draw_rect(Rect2(at + Vector2(-15, 13), Vector2(30, 4)), Color(0, 0, 0, 0.6))
		_live.draw_rect(Rect2(at + Vector2(-15, 13), Vector2(30 * rate, 4)), GOOD)


## どのロボの組立機か分かる印（ロボの色と形に合わせる）
func _draw_robot_mark(kind: String, at: Vector2) -> void:
	var c: Color = UnitArt.COLORS[kind]
	match kind:
		"infantry":
			_live.draw_rect(Rect2(at - Vector2(7, 8), Vector2(14, 14)), c)
			_live.draw_line(at + Vector2(5, 2), at + Vector2(13, -5), Color.WHITE, 2.5)
		"shield":
			_live.draw_rect(Rect2(at - Vector2(10, 9), Vector2(10, 16)), c)
			_live.draw_rect(Rect2(at + Vector2(3, -11), Vector2(6, 20)), Color("c9defa"))
		"artillery":
			_live.draw_rect(Rect2(at - Vector2(10, 2), Vector2(18, 9)), c)
			_live.draw_line(at + Vector2(-2, -1), at + Vector2(12, -11), Color.WHITE, 4.0)


## 困っている設備の右上に印を出す。赤い×=詰まり、黄色の丸=足りない材料。
func _draw_badge(b: Building) -> void:
	var at := _center(b.cell) + Vector2(13, -13)
	var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.12
	if b.is_jammed():
		# 列全体に印が並ばないよう、コンベアは先頭の1か所だけ
		if b.kind == Building.CONVEYOR and _next_is_jammed_belt(b):
			return
		_live.draw_circle(at, 11.0 * pulse, Color(0.1, 0, 0))
		_live.draw_circle(at, 9.5 * pulse, JAM)
		_live.draw_line(at + Vector2(-4, -4), at + Vector2(4, 4), Color.WHITE, 3.0)
		_live.draw_line(at + Vector2(4, -4), at + Vector2(-4, 4), Color.WHITE, 3.0)
		return
	var missing := b.missing()
	if missing != "":
		_live.draw_circle(at, 13.0 * pulse, Color(0.15, 0.1, 0))
		_live.draw_circle(at, 11.5 * pulse, WAIT)
		FactoryArt.draw_item(_live, missing, at, 6.5)


func _next_is_jammed_belt(b: Building) -> bool:
	var next := factory.at(b.cell + FactorySim.DIRS[b.dir])
	return next != null and next.kind == Building.CONVEYOR and next.is_jammed() and next.dir != (b.dir + 2) % 4


func _draw_hover() -> void:
	if not factory.inside(_hover) or factory.is_road(_hover):
		return
	var rect := Rect2(Vector2(_hover) * CELL, Vector2(CELL, CELL))
	var b := factory.at(_hover)
	if tool == ERASE:
		_live.draw_rect(rect, Color(JAM, 0.35))
	elif b == null:
		if factory.can_place(tool, _hover):
			var dir := factory.natural_dir(tool, _hover, tool_dir)
			FactoryArt.draw_building(_live, tool, dir, factory.ore_at(_hover), _center(_hover), CELL, 0.55)
			if tool == Building.CONVEYOR:
				var f := Vector2(FactorySim.DIRS[dir])
				var side := Vector2(-f.y, f.x)
				var tip := _center(_hover) + f * 6
				_live.draw_polyline(PackedVector2Array([tip - f * 9 + side * 9, tip, tip - f * 9 - side * 9]), Color.WHITE, 3.0)
			elif Balance.RECIPES.has(tool):
				_draw_robot_mark(tool, _center(_hover))
		else:
			_live.draw_rect(rect, Color(JAM, 0.25))
	_live.draw_rect(rect, Color(1, 1, 1, 0.8), false, 2.0)
