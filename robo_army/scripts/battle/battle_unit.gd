class_name BattleUnit
extends RefCounted
## 戦場にいる1体（ロボまたは敵）の状態。見た目は持たない。

var id: String
var side: int  ## 0 = 自軍, 1 = 魔王軍
var dir: float  ## 進む向き（自軍は +1、魔王軍は -1）
var pos: Vector2
var prev_pos: Vector2  ## 1つ前の計算時の位置（表示をなめらかにするため）
var came_from: Vector2  ## 組み立てられた場所（表示用）
var hp: float
var max_hp: float
var damage: float
var interval: float
var attack_range: float
var min_range: float
var sight: float
var speed: float
var radius: float
var splash: float
var shot_speed: float
var cooldown := 0.0
var retarget := 0.0
var target: BattleUnit = null


func _init(unit_id: String, unit_side: int, at: Vector2) -> void:
	var d: Dictionary = Balance.UNITS[unit_id]
	id = unit_id
	side = unit_side
	dir = 1.0 if side == 0 else -1.0
	pos = at
	prev_pos = at
	max_hp = d["hp"]
	hp = max_hp
	damage = d["damage"]
	interval = d["interval"]
	attack_range = d["range"]
	min_range = d.get("min_range", 0.0)
	sight = maxf(Balance.SIGHT, attack_range)
	speed = d["speed"]
	radius = d["radius"]
	splash = d["splash"]
	shot_speed = d["shot_speed"]


func is_alive() -> bool:
	return hp > 0.0
