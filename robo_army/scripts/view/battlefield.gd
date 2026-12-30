class_name Battlefield
extends Node2D
## 戦場の絵。計算結果（BattleSim）を読み取って表示するだけで、勝敗には影響しない。

signal ending_finished

const GROUND_TOP := 150.0
const GROUND_BOTTOM := 430.0
const ROBOT_GROUND := Color("28465f")
const ENEMY_GROUND := Color("4d2636")
const ENDING_TIME := 2.6  ## 決着してから結果画面が出るまでの秒数

var sim: BattleSim
var _views := {}  ## BattleUnit -> UnitView
var _front := 800.0
var _ending := 0.0
var _next_boom := 0.0

var _ground := Node2D.new()
var _unit_layer := Node2D.new()
var _bar_layer := Node2D.new()
var _effects := BattleEffects.new()
var _bases: Array[BaseView] = [BaseView.new(), BaseView.new()]


func _ready() -> void:
	_unit_layer.y_sort_enabled = true
	for n: Node in [_ground, _bases[0], _bases[1], _unit_layer, _bar_layer, _effects]:
		add_child(n)
	_bases[0].setup(false, Vector2(Balance.FACTORY_X - 34.0, 424.0))
	_bases[1].setup(true, Vector2(Balance.FORT_X + 36.0, 424.0))
	_ground.draw.connect(_draw_ground)
	_bar_layer.draw.connect(_draw_bars)


func setup(new_sim: BattleSim) -> void:
	sim = new_sim
	for v: UnitView in _views.values():
		v.queue_free()
	_views.clear()
	_effects.clear()
	_front = 800.0
	_ending = 0.0
	_next_boom = 0.0
	for b in _bases:
		b.reset()
	sim.unit_spawned.connect(_on_spawned)
	sim.unit_died.connect(_on_died)
	sim.unit_attacked.connect(_on_attacked)
	sim.unit_hit.connect(_on_hit)
	sim.shot_landed.connect(_on_shot_landed)
	sim.base_hit.connect(_on_base_hit)


func refresh(step_part: float, delta: float) -> void:
	for v: UnitView in _views.values():
		v.refresh(step_part, delta)
	if sim.is_over:
		_play_ending(delta)
	else:
		_front = lerpf(_front, sim.front_x(), 1.0 - exp(-delta * 1.5))
	var full := [Balance.FACTORY_HP, Balance.FORT_HP]
	for i in 2:
		_bases[i].refresh(delta, 1.0 - sim.base_hp[i] / full[i])
	_effects.refresh(delta, [] if sim.is_over else sim.shots, step_part)
	_ground.queue_redraw()
	_bar_layer.queue_redraw()


func _on_spawned(u: BattleUnit) -> void:
	var v := UnitView.new()
	v.setup(u)
	_unit_layer.add_child(v)
	_views[u] = v


func _on_died(u: BattleUnit) -> void:
	_effects.destroyed(u.pos, u.radius, UnitArt.COLORS[u.id])
	_views[u].queue_free()
	_views.erase(u)


func _on_attacked(u: BattleUnit, at: Vector2) -> void:
	_views[u].attack()
	var color: Color = UnitArt.COLORS[u.id].lightened(0.5)
	if u.shot_speed > 0.0:
		_effects.muzzle(u.pos + Vector2(u.dir * u.radius * 1.3, -u.radius), color)
	else:
		var reach := maxf(u.splash, u.radius * 1.3)
		_effects.slash(u.pos.lerp(at, 0.5), u.dir, reach, color)


func _on_hit(u: BattleUnit) -> void:
	_views[u].hit()


func _on_shot_landed(s: BattleSim.Shot) -> void:
	var color := Color("ffb347") if s.side == BattleSim.ROBOT else Color("e58bff")
	_effects.blast(s.to, s.splash, color)


func _on_base_hit(side: int, _at: Vector2) -> void:
	_bases[side].hit()


## 決着の演出：負けた側の拠点が爆発しながらくずれ、残った兵も消える
func _play_ending(delta: float) -> void:
	if _ending >= ENDING_TIME:
		return
	_ending += delta
	var loser := BattleSim.ENEMY if sim.victory else BattleSim.ROBOT
	var base := _bases[loser]
	base.collapse = clampf((_ending - 0.5) / 1.4, 0.0, 1.0)
	_next_boom -= delta
	if _next_boom <= 0.0 and _ending < 2.1:
		_next_boom = 0.11
		_effects.explosion(base.position + Vector2(randf_range(-40, 40), randf_range(-230, -15) * (1.0 - base.collapse * 0.7)))
		_burst_losers(loser)
	var edge := Balance.FORT_X if sim.victory else Balance.FACTORY_X
	_front = lerpf(_front, edge, 1.0 - exp(-delta * 3.0))
	if _ending >= ENDING_TIME:
		ending_finished.emit()


func _burst_losers(side: int) -> void:
	var left := 12
	for u: BattleUnit in _views.keys():
		if u.side == side and left > 0:
			left -= 1
			_on_died(u)


func _draw_ground() -> void:
	var h := GROUND_BOTTOM - GROUND_TOP
	_ground.draw_rect(Rect2(0, 72, 1600, GROUND_TOP - 72), Color("1a2033"))
	# 遠くの山
	for i in 9:
		var x := i * 200.0 - 60.0
		var top := 100.0 + (i * 53 % 30)
		_ground.draw_colored_polygon(PackedVector2Array([Vector2(x, GROUND_TOP), Vector2(x + 130, top), Vector2(x + 270, GROUND_TOP)]), Color("232b42"))
	# 自軍の陣地は青、魔王軍の陣地は赤。境目が前線。
	_ground.draw_rect(Rect2(0, GROUND_TOP, _front, h), ROBOT_GROUND)
	_ground.draw_rect(Rect2(_front, GROUND_TOP, 1600 - _front, h), ENEMY_GROUND)
	for i in 4:
		var y := GROUND_TOP + 40.0 + i * 65.0
		_ground.draw_line(Vector2(0, y), Vector2(1600, y), Color(1, 1, 1, 0.035), 2.0)
	_ground.draw_rect(Rect2(_front - 14, GROUND_TOP, 28, h), Color(1, 0.95, 0.7, 0.08))
	_ground.draw_line(Vector2(_front, GROUND_TOP), Vector2(_front, GROUND_BOTTOM), Color(1, 0.95, 0.7, 0.55), 3.0)
	var tag := Rect2(_front - 34, GROUND_TOP - 30, 68, 28)
	_ground.draw_rect(tag, Color("fff2b3"))
	_ground.draw_string(GameFont.get_font(), Vector2(_front - 22, GROUND_TOP - 8), "前線", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("3a2c10"))


## 傷ついた者だけ、頭の上に体力を出す
func _draw_bars() -> void:
	for u: BattleUnit in _views:
		if u.hp >= u.max_hp:
			continue
		var at: Vector2 = _views[u].position
		var w := u.radius * 2.0
		var corner := at + Vector2(-u.radius, -u.radius * 1.5 - 6.0)
		_bar_layer.draw_rect(Rect2(corner, Vector2(w, 4)), Color(0, 0, 0, 0.6))
		var color := Color("6fe3ff") if u.side == BattleSim.ROBOT else Color("ff7a66")
		_bar_layer.draw_rect(Rect2(corner, Vector2(w * maxf(u.hp / u.max_hp, 0.0), 4)), color)
