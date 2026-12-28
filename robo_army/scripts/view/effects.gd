class_name BattleEffects
extends Node2D
## 攻撃・撃破・爆発の簡単な演出と、飛んでいる弾をまとめて描く。

const MAX_EFFECTS := 350  ## 多すぎるときは新しい演出を省いて軽さを保つ

enum Kind { SLASH, RING, DEBRIS, FLASH }


class Effect:
	extends RefCounted
	var kind: Kind
	var pos: Vector2
	var vel := Vector2.ZERO
	var size: float
	var color: Color
	var age := 0.0
	var life: float


var _effects: Array[Effect] = []
var _shots: Array = []
var _step_part := 0.0


func clear() -> void:
	_effects.clear()
	_shots = []


func refresh(delta: float, shots: Array, step_part: float) -> void:
	_shots = shots
	_step_part = step_part
	var alive: Array[Effect] = []
	for e in _effects:
		e.age += delta
		if e.age >= e.life:
			continue
		if e.kind == Kind.DEBRIS:
			e.vel.y += 420.0 * delta
			e.pos += e.vel * delta
		alive.append(e)
	_effects = alive
	queue_redraw()


## 近接攻撃の斬撃
func slash(at: Vector2, facing: float, size: float, color: Color) -> void:
	_add(Kind.SLASH, at, size * facing, color, 0.16)


## 弾を撃った瞬間の光
func muzzle(at: Vector2, color: Color) -> void:
	_add(Kind.FLASH, at, 9.0, color, 0.1)


## 弾の着弾
func blast(at: Vector2, size: float, color: Color) -> void:
	_add(Kind.FLASH, at, size * 0.7, color, 0.14)
	_add(Kind.RING, at, size, color, 0.3)


## 撃破：輪が広がり、破片が飛び散る
func destroyed(at: Vector2, radius: float, color: Color) -> void:
	_add(Kind.RING, at, radius * 2.0, color, 0.35)
	var pieces := 4 if radius < 15.0 else 10
	for i in pieces:
		var e := _add(Kind.DEBRIS, at, radius * randf_range(0.25, 0.5), color, randf_range(0.35, 0.6))
		if e != null:
			e.vel = Vector2(randf_range(-110, 110), randf_range(-190, -50))


## 拠点の破壊に使う大爆発
func explosion(at: Vector2) -> void:
	_add(Kind.FLASH, at, randf_range(45, 85), Color("fff0b0"), 0.25)
	_add(Kind.RING, at, randf_range(80, 140), Color("ff9040"), 0.5)
	for i in 8:
		var e := _add(Kind.DEBRIS, at, randf_range(5, 13), [Color("ff9040"), Color("8a6a70"), Color("ffd76a")].pick_random(), randf_range(0.6, 1.1))
		if e != null:
			e.vel = Vector2(randf_range(-260, 260), randf_range(-380, -80))


func _add(kind: Kind, at: Vector2, size: float, color: Color, life: float) -> Effect:
	if _effects.size() >= MAX_EFFECTS:
		return null
	var e := Effect.new()
	e.kind = kind
	e.pos = at
	e.size = size
	e.color = color
	e.life = life
	_effects.append(e)
	return e


func _draw() -> void:
	for s: BattleSim.Shot in _shots:
		var t := clampf((s.time + _step_part * BattleSim.STEP) / s.duration, 0.0, 1.0)
		var p := s.from.lerp(s.to, t)
		if s.side == BattleSim.ROBOT:
			var ground := p
			p.y -= sin(t * PI) * 70.0 + 10.0  # 砲弾は山なりに飛ぶ
			draw_circle(ground, 4.0, Color(0, 0, 0, 0.25))
			draw_circle(p, 5.5, Color("ffffff"))
			draw_circle(p, 4.0, Color("ffb347"))
		else:
			draw_circle(p, 8.0, Color(0.84, 0.4, 0.96, 0.4))
			draw_circle(p, 4.5, Color("ffd6ff"))
	for e in _effects:
		var k := e.age / e.life
		var c := e.color
		c.a = 1.0 - k
		match e.kind:
			Kind.SLASH:
				var r := absf(e.size)
				var from := -1.0 if e.size > 0.0 else PI - 1.0
				draw_arc(e.pos, r * (0.8 + k * 0.4), from, from + 2.0, 6, c, 3.0)
			Kind.RING:
				draw_arc(e.pos, maxf(e.size * k, 1.0), 0.0, TAU, 16, c, 3.0)
			Kind.DEBRIS:
				draw_rect(Rect2(e.pos - Vector2.ONE * e.size * 0.5, Vector2.ONE * e.size), c)
			Kind.FLASH:
				draw_circle(e.pos, e.size * (1.0 - k * 0.5), c)
