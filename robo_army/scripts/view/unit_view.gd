class_name UnitView
extends Node2D
## 1体分の表示。位置合わせと、歩く・攻撃する・ダメージの小さな動きを担当する。

var unit: BattleUnit
var _art: Node2D
var _lunge := 0.0
var _flash := 0.0
var _walk := randf() * TAU
var _entry := 0.0  ## 1 = 組立機の中、0 = 道に出た


func setup(u: BattleUnit) -> void:
	unit = u
	_entry = 1.0 if u.came_from != u.pos else 0.0
	position = u.came_from
	_art = UnitArt.create(u.id, u.radius, u.dir)
	add_child(_art)


func attack() -> void:
	_lunge = 1.0


func hit() -> void:
	_flash = 1.0


func refresh(step_part: float, delta: float) -> void:
	var next := unit.prev_pos.lerp(unit.pos, step_part)
	_entry = maxf(_entry - delta * 1.4, 0.0)
	next = next.lerp(unit.came_from, _entry * _entry)
	_walk += absf(next.x - position.x) * 0.35
	position = next
	_lunge = maxf(_lunge - delta * 6.0, 0.0)
	_flash = maxf(_flash - delta * 7.0, 0.0)
	# 近接は前へ踏み込み、弾を撃つ者は反動で下がる
	var push := -4.0 if unit.shot_speed > 0.0 else 6.0
	_art.position = Vector2(unit.dir * _lunge * push, -absf(sin(_walk)) * 2.5)
	var bright := 1.0 + _flash * 1.2
	_art.modulate = Color(bright, bright, bright)
