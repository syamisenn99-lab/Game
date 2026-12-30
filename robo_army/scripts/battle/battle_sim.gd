class_name BattleSim
extends RefCounted
## 戦闘の計算だけを行う。画面には一切さわらず、起きたことを signal で知らせる。

signal unit_spawned(unit: BattleUnit)
signal unit_died(unit: BattleUnit)
signal unit_attacked(unit: BattleUnit, at: Vector2)
signal unit_hit(unit: BattleUnit)
signal shot_landed(shot: Shot)
signal base_hit(side: int, at: Vector2)
signal finished(victory: bool)

const ROBOT := 0
const ENEMY := 1
const STEP := 1.0 / 30.0  ## 1回の計算で進む時間
const BIN := 50.0  ## 近くの相手をすばやく探すための区切り幅
const BIN_COUNT := 34
const CELL := 42.0  ## 押し合いを調べるマスの大きさ（いちばん大きいオーガ2体分より広くする）
const CELL_COLUMNS := 42
const CELL_ROWS := 22
const PUSH := 0.35  ## 重なりを1回で押し戻す強さ


class Shot:
	extends RefCounted
	var side: int
	var kind: String
	var from: Vector2
	var to: Vector2
	var time := 0.0
	var duration: float
	var damage: float
	var splash: float
	var at_base := false  ## 拠点をねらった弾か


var units: Array = [[], []]  ## units[ROBOT], units[ENEMY]
var shots: Array[Shot] = []
var base_hp: Array[float] = [Balance.FACTORY_HP, Balance.FORT_HP]
var time := 0.0
var is_over := false
var victory := false
var built := {}  ## 種類ごとの、作ったロボの数
var killed := {}  ## 種類ごとの、倒した敵の数
var lost := 0
var land_taken := 0.0  ## 奪った土地の割合（0 = はじめのまま、1 = 砦の目前まで）

var _bins: Array = [[], []]
var _cells: Array = []
var _used_cells: Array[int] = []
var _separate_side := ROBOT
var _next_wave := Balance.FIRST_WAVE_TIME
var _wave_carry := {}
var _gate_queue: Array[String] = []  ## 砦の門から出るのを待っている敵
var _gate_wait := 0.0
var _rng := RandomNumberGenerator.new()


func _init(battle_seed: int = -1) -> void:
	if battle_seed < 0:
		_rng.randomize()
	else:
		_rng.seed = battle_seed
	for id in Balance.ROBOT_IDS:
		built[id] = 0
	for id in Balance.ENEMY_IDS:
		killed[id] = 0
		_wave_carry[id] = 0.0
	for i in CELL_COLUMNS * CELL_ROWS:
		_cells.append([])
	for side in 2:
		for i in BIN_COUNT:
			_bins[side].append([])


func step() -> void:
	if is_over:
		return
	time += STEP
	_spawn_waves()
	_fill_bins()
	for side in 2:
		for u: BattleUnit in units[side]:
			if u.hp > 0.0:
				_update_unit(u)
	# 押し合いは重い計算なので、両軍で1回ずつ交代に行う
	_separate(_separate_side)
	_separate_side = 1 - _separate_side
	_update_shots()
	_remove_dead()
	_check_end()


func spawn(id: String, side: int, at := Vector2.INF, from := Vector2.INF) -> BattleUnit:
	if at == Vector2.INF:
		var x := Balance.FACTORY_X + 12.0 if side == ROBOT else Balance.FORT_X - 12.0
		at = Vector2(x, _rng.randf_range(Balance.FIELD_TOP + 15.0, Balance.FIELD_BOTTOM - 15.0))
	var u := BattleUnit.new(id, side, at)
	u.came_from = at if from == Vector2.INF else from
	units[side].append(u)
	unit_spawned.emit(u)
	return u


## 戦闘を片付ける。ねらい合っている者どうしがメモリに残り続けるのを防ぐ。
func dispose() -> void:
	for side in 2:
		for u: BattleUnit in units[side]:
			u.target = null


func count(side: int, id: String) -> int:
	var n := 0
	for u: BattleUnit in units[side]:
		if u.id == id:
			n += 1
	return n


## 自軍が押さえている位置（横）。自軍の先頭まで。ただし敵の先頭より先へは行かない。
func held_x() -> float:
	return minf(_lead(ROBOT), _lead(ENEMY))


## 先頭から4番目の位置を、その軍の先頭とみなす（1体だけの突出に振り回されない）
func _lead(side: int) -> float:
	var home := Balance.FACTORY_X if side == ROBOT else Balance.FORT_X
	var xs: Array[float] = []
	for u: BattleUnit in units[side]:
		xs.append(u.pos.x)
	if xs.is_empty():
		return home
	xs.sort()
	if side == ROBOT:
		xs.reverse()
	return xs[mini(3, xs.size() - 1)]


## 工場で完成したロボを、組み立てた場所（from）のそばの道へ出す
func deploy(id: String, from: Vector2) -> void:
	built[id] += 1
	var middle := (Balance.FIELD_TOP + Balance.FIELD_BOTTOM) * 0.5
	var y := _rng.randf_range(Balance.FIELD_TOP, middle) if from.y < middle else _rng.randf_range(middle, Balance.FIELD_BOTTOM)
	var x := clampf(from.x, Balance.FACTORY_X + 12.0, Balance.FORT_X - 12.0)
	spawn(id, ROBOT, Vector2(x, y), from)


func has_room() -> bool:
	return units[ROBOT].size() < Balance.MAX_ROBOTS


func _spawn_waves() -> void:
	_open_gate()
	if time < _next_wave:
		return
	_next_wave += Balance.WAVE_INTERVAL
	var wave: Dictionary = Balance.WAVES[0]
	for w in Balance.WAVES:
		if time >= w["from"]:
			wave = w
	var growth := 1.0 + Balance.WAVE_GROWTH_PER_MINUTE * time / 60.0 + Balance.WAVE_GROWTH_BY_LAND * land_taken
	for id in Balance.ENEMY_IDS:
		# 端数は次の回へ持ち越す
		_wave_carry[id] += float(wave[id]) * growth
		var n := int(_wave_carry[id])
		_wave_carry[id] -= n
		for i in n:
			_gate_queue.insert(_rng.randi_range(0, _gate_queue.size()), id)


## 待っている敵を1体ずつ戦場へ出す。満員の間は待たせる。
func _open_gate() -> void:
	_gate_wait -= STEP
	if _gate_queue.is_empty() or _gate_wait > 0.0 or units[ENEMY].size() >= Balance.MAX_ENEMIES:
		return
	_gate_wait = Balance.GATE_INTERVAL
	spawn(_gate_queue.pop_front(), ENEMY)


func _bin_of(x: float) -> int:
	return clampi(int(x / BIN), 0, BIN_COUNT - 1)


func _fill_bins() -> void:
	for side in 2:
		var row: Array = _bins[side]
		for b: Array in row:
			b.clear()
		for u: BattleUnit in units[side]:
			row[_bin_of(u.pos.x)].append(u)


func _update_unit(u: BattleUnit) -> void:
	u.prev_pos = u.pos
	u.cooldown -= STEP
	u.retarget -= STEP
	if u.retarget <= 0.0 or (u.target != null and u.target.hp <= 0.0):
		# 全員が同時に選び直すと重くなるので、間隔を少しばらつかせる
		u.retarget = Balance.RETARGET_TIME * _rng.randf_range(0.7, 1.3)
		u.target = _find_target(u)
	var t := u.target
	if t != null:
		var gap := u.pos.distance_to(t.pos) - u.radius - t.radius
		if gap <= u.attack_range:
			# 近すぎる相手しかいない砲撃ロボは、撃てずに立ちつくす
			if u.cooldown <= 0.0 and gap >= u.min_range:
				_attack(u, t.pos, t)
		else:
			_move(u, (t.pos - u.pos).normalized())
		return
	var wall := Balance.FORT_X if u.side == ROBOT else Balance.FACTORY_X
	if absf(wall - u.pos.x) - u.radius <= u.attack_range:
		if u.cooldown <= 0.0:
			_attack(u, Vector2(wall, u.pos.y), null)
	else:
		_move(u, Vector2(u.dir, 0.0))


func _move(u: BattleUnit, direction: Vector2) -> void:
	u.pos += direction * u.speed * STEP
	_clamp(u)


func _clamp(u: BattleUnit) -> void:
	u.pos.x = clampf(u.pos.x, Balance.FACTORY_X + u.radius, Balance.FORT_X - u.radius)
	u.pos.y = clampf(u.pos.y, Balance.FIELD_TOP, Balance.FIELD_BOTTOM)


## 見える範囲でいちばん近い相手を探す。
## 最短射程がある者は、撃てる距離の相手を優先し、いなければ近すぎる相手を返す。
func _find_target(u: BattleUnit) -> BattleUnit:
	var row: Array = _bins[1 - u.side]
	var center := _bin_of(u.pos.x)
	var reach := int(u.sight / BIN) + 1
	var best: BattleUnit = null
	var best_d := u.sight + u.radius + 10.0
	best_d *= best_d
	var too_close: BattleUnit = null
	for off in reach + 1:
		# この区切りより手前で見つかっていれば、もう近い相手はいない
		var nearest_possible := (off - 1) * BIN
		if off > 1 and nearest_possible * nearest_possible > best_d:
			break
		for s in (1 if off == 0 else 2):
			var b := center + (off if s == 0 else -off)
			if b < 0 or b >= BIN_COUNT:
				continue
			for e: BattleUnit in row[b]:
				if e.hp <= 0.0:
					continue
				var d := u.pos.distance_squared_to(e.pos)
				if u.min_range > 0.0:
					var limit := u.min_range + u.radius + e.radius
					if d < limit * limit:
						too_close = e
						continue
				if d < best_d:
					best_d = d
					best = e
	return best if best != null else too_close


## target が null のときは拠点への攻撃
func _attack(u: BattleUnit, at: Vector2, target: BattleUnit) -> void:
	u.cooldown = u.interval
	unit_attacked.emit(u, at)
	if u.shot_speed > 0.0:
		# 弾は撃った瞬間の相手の位置へ飛ぶ。歩いている相手には外れやすく、
		# 前衛が足止めしている相手にはよく当たる。
		var s := Shot.new()
		s.side = u.side
		s.kind = u.id
		s.from = u.pos
		s.to = at
		s.duration = maxf(u.pos.distance_to(at) / u.shot_speed, STEP)
		s.damage = u.damage
		s.splash = u.splash
		s.at_base = target == null
		shots.append(s)
	elif target == null:
		_damage_base(1 - u.side, u.damage, at)
	elif u.splash > 0.0:
		_damage_area(1 - u.side, at, u.splash, u.damage)
	else:
		_damage_unit(target, u.damage)


func _damage_unit(u: BattleUnit, amount: float) -> void:
	if u.hp <= 0.0:
		return
	u.hp -= amount
	unit_hit.emit(u)


func _damage_area(side: int, at: Vector2, area: float, amount: float) -> void:
	for b in range(_bin_of(at.x - area - 25.0), _bin_of(at.x + area + 25.0) + 1):
		for e: BattleUnit in _bins[side][b]:
			if e.pos.distance_to(at) - e.radius <= area:
				_damage_unit(e, amount)


func _damage_base(side: int, amount: float, at: Vector2) -> void:
	base_hp[side] = maxf(base_hp[side] - amount, 0.0)
	base_hit.emit(side, at)


## 味方どうしが重ならないように、少しずつ押し合う。
## 戦場をマス目に分け、同じマスと隣のマスの相手だけを調べる。
func _separate(side: int) -> void:
	for c in _used_cells:
		_cells[c].clear()
	_used_cells.clear()
	for u: BattleUnit in units[side]:
		var c := int(u.pos.x / CELL) + int(u.pos.y / CELL) * CELL_COLUMNS
		if _cells[c].is_empty():
			_used_cells.append(c)
		_cells[c].append(u)
	for c in _used_cells:
		var here: Array = _cells[c]
		var near: Array = here
		# 右・左下・下・右下を見れば、どの組も1回ずつ調べられる
		for offset: int in [1, CELL_COLUMNS - 1, CELL_COLUMNS, CELL_COLUMNS + 1]:
			if not _cells[c + offset].is_empty():
				near = near + _cells[c + offset]
		var total := near.size()
		for i in here.size():
			var a: BattleUnit = here[i]
			var at := a.pos
			for j in range(i + 1, total):
				var b: BattleUnit = near[j]
				var need := a.radius + b.radius
				var diff := b.pos - at
				var d2 := diff.length_squared()
				if d2 >= need * need:
					continue
				var d := sqrt(d2)
				var push := (diff / d if d > 0.01 else Vector2.DOWN) * (need - d) * PUSH
				at -= push
				b.pos += push
			a.pos = at
	for u: BattleUnit in units[side]:
		_clamp(u)


func _update_shots() -> void:
	var flying: Array[Shot] = []
	for s in shots:
		s.time += STEP
		if s.time < s.duration:
			flying.append(s)
			continue
		if s.at_base:
			_damage_base(1 - s.side, s.damage, s.to)
		else:
			_damage_area(1 - s.side, s.to, s.splash, s.damage)
		shot_landed.emit(s)
	shots = flying


func _remove_dead() -> void:
	for side in 2:
		var alive: Array = []
		for u: BattleUnit in units[side]:
			if u.hp > 0.0:
				alive.append(u)
				continue
			u.target = null
			if side == ENEMY:
				killed[u.id] += 1
			else:
				lost += 1
			unit_died.emit(u)
		if alive.size() != units[side].size():
			units[side] = alive


func _check_end() -> void:
	if base_hp[ENEMY] <= 0.0:
		victory = true
	elif base_hp[ROBOT] > 0.0:
		return
	is_over = true
	finished.emit(victory)
