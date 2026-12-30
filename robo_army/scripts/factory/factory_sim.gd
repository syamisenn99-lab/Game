class_name FactorySim
extends RefCounted
## 工場の計算だけを行う。設備の配置を持ち、物を流し、完成したロボを知らせる。

signal robot_built(id: String, cell: Vector2i)
signal layout_changed

const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var owned_columns := Balance.HOME_COLUMNS  ## 左から何列目までが自分の土地か
var buildings := {}  ## Vector2i -> Building
var _ores := {}  ## Vector2i -> 資源の種類
var _order: Array = []  ## 計算する順番
var _flip := false


func _init() -> void:
	for ore in Balance.ORES:
		var area: Rect2i = ore["area"]
		for x in range(area.position.x, area.end.x):
			for y in range(area.position.y, area.end.y):
				_ores[Vector2i(x, y)] = ore["item"]


# ---------- 配置 ----------

func inside(cell: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, Balance.GRID_SIZE).has_point(cell)


func ore_at(cell: Vector2i) -> String:
	return _ores.get(cell, "")


func at(cell: Vector2i) -> Building:
	return buildings.get(cell)


func is_road(cell: Vector2i) -> bool:
	return cell.y >= Balance.ROAD_TOP and cell.y < Balance.ROAD_BOTTOM


func is_owned(cell: Vector2i) -> bool:
	return cell.x < owned_columns


func can_place(kind: String, cell: Vector2i) -> bool:
	return inside(cell) and not is_road(cell) and is_owned(cell) and (kind != Building.MINER or ore_at(cell) != "")


## 設備を置く。すでに別の設備があれば置きかえる。
func place(kind: String, cell: Vector2i, dir: int) -> bool:
	if not can_place(kind, cell):
		return false
	_put(kind, cell, dir)
	_changed()
	return true


func remove(cell: Vector2i) -> void:
	if buildings.erase(cell):
		_changed()


func turn(cell: Vector2i, dir: int) -> void:
	var b := at(cell)
	if b != null and b.can_rotate() and b.dir != dir:
		b.dir = dir
		layout_changed.emit()


func _put(kind: String, cell: Vector2i, dir: int) -> void:
	var b := Building.new(kind, cell, dir)
	b.ore = ore_at(cell)
	buildings[cell] = b


## 決まった配置を読みこむ。敵地の分も置き、占領したときに動き出す。
func load_layout(layout: Array) -> void:
	buildings.clear()
	for row in layout:
		_put(row[0], Vector2i(row[1], row[2]), row[3])
	_changed()


## 配置は残したまま、流れている物だけを空にする
func clear_items() -> void:
	for b: Building in buildings.values():
		b.clear()


## 置くときの自然な向き。採掘機は隣のコンベアへ、加工機は流れの続きへ向ける。
func natural_dir(kind: String, cell: Vector2i, fallback: int) -> int:
	if kind == Building.MINER:
		for i in 4:
			var d := (fallback + i) % 4
			var next := at(cell + DIRS[d])
			if next != null and next.kind == Building.CONVEYOR and next.dir != (d + 2) % 4:
				return d
	elif kind == Building.PROCESSOR:
		for d in 4:
			var before := at(cell - DIRS[d])
			if before != null and before.can_rotate() and before.dir == d:
				return d
	return fallback


func _changed() -> void:
	_order = buildings.values()
	layout_changed.emit()


# ---------- 計算 ----------

## has_room が false の間、組立機は完成したロボを出さずに待つ
func step(delta: float, has_room: bool) -> void:
	# 合流点でどちらか片方だけが優先されないよう、毎回逆の順番で計算する
	_flip = not _flip
	var n := _order.size()
	for i in n:
		var b: Building = _order[i] if _flip else _order[n - 1 - i]
		if not is_owned(b.cell):
			continue  # 敵地にある設備は止まる
		if b.kind == Building.CONVEYOR:
			_step_conveyor(b, delta)
		elif b.kind == Building.MINER:
			_step_miner(b, delta)
		else:
			_step_machine(b, delta, has_room)


func _step_conveyor(b: Building, delta: float) -> void:
	if b.cargo.is_empty():
		b.stuck = 0.0
		return
	var head: Building.Cargo = b.cargo[0]
	if head.progress >= 1.0 and _give(b, head.item):
		b.cargo.pop_front()
		b.stuck = 0.0
	var limit := 1.0
	for c in b.cargo:
		var next := minf(c.progress + Balance.CONVEYOR_SPEED * delta, maxf(limit, c.progress))
		c.moving = next > c.progress
		c.progress = next
		limit = next - Balance.CONVEYOR_SPACING
	if not b.cargo.is_empty() and not b.cargo[0].moving:
		b.stuck += delta


func _step_miner(b: Building, delta: float) -> void:
	if b.finished == "":
		b.working = b.ore
		b.progress += delta
		if b.progress < Balance.MINER_TIME:
			return
		b.progress = 0.0
		b.finished = b.ore
	_send_out(b, delta)


func _step_machine(b: Building, delta: float, has_room: bool) -> void:
	for item in b.since_arrival:
		b.since_arrival[item] += delta
	if b.working != "":
		b.progress += delta
		var need: float = Balance.RECIPES[b.kind]["time"] if b.is_assembler() else Balance.PROCESS_TIME
		if b.progress < need:
			return
		b.finished = b.working
		b.working = ""
		b.progress = 0.0
	if b.finished != "":
		if not b.is_assembler():
			_send_out(b, delta)
		elif has_room:
			robot_built.emit(b.finished, b.cell)
			b.finished = ""
	if b.finished == "":
		_start_work(b)


func _start_work(b: Building) -> void:
	if b.is_assembler():
		var needs: Dictionary = Balance.RECIPES[b.kind]["needs"]
		for item in needs:
			if b.stock[item] < needs[item]:
				return
		for item in needs:
			b.stock[item] -= needs[item]
		b.working = b.kind
		return
	for item in Balance.PROCESS:
		var rule: Dictionary = Balance.PROCESS[item]
		if b.stock[item] >= rule["need"]:
			b.stock[item] -= rule["need"]
			b.working = rule["makes"]
			return


func _send_out(b: Building, delta: float) -> void:
	if _give(b, b.finished):
		b.finished = ""
		b.stuck = 0.0
	else:
		b.stuck += delta


## b の正面にある設備へ物を渡す。受け取ってもらえなければ false。
func _give(b: Building, item: String) -> bool:
	var next: Building = buildings.get(b.cell + DIRS[b.dir])
	if next == null or next.kind == Building.MINER or not is_owned(next.cell):
		return false
	if next.can_rotate() and next.dir == (b.dir + 2) % 4:
		return false  # 向かい合わせには渡せない
	if next.kind == Building.CONVEYOR:
		if not next.cargo.is_empty() and next.cargo[-1].progress < Balance.CONVEYOR_SPACING:
			return false
		var c := Building.Cargo.new()
		c.item = item
		c.from_dir = b.dir
		next.cargo.append(c)
		return true
	if not next.stock.has(item) or next.stock[item] >= _capacity(next, item):
		return false
	next.stock[item] += 1
	next.since_arrival[item] = 0.0
	return true


## 1種類の材料をためておける数（2回分）
func _capacity(b: Building, item: String) -> int:
	if b.is_assembler():
		return int(Balance.RECIPES[b.kind]["needs"][item]) * 2
	return int(Balance.PROCESS[item]["need"]) * 2
