class_name WarSim
extends RefCounted
## 工場・戦闘・土地の取り合いを、1つの時計で進める。

signal columns_changed(from: int, to: int)

const HOME_X := Balance.HOME_COLUMNS * Balance.CELL
const HYSTERESIS := 26.0  ## 境目で設備が点滅しないよう、失う判定に持たせる余裕

var factory: FactorySim
var battle: BattleSim
var line := HOME_X  ## 自軍の土地の端（横）。画面の「前線」


func _init(shared_factory: FactorySim, battle_seed := -1) -> void:
	factory = shared_factory
	factory.owned_columns = Balance.HOME_COLUMNS
	factory.clear_items()
	factory.robot_built.connect(_on_robot_built)
	battle = BattleSim.new(battle_seed)


func dispose() -> void:
	factory.robot_built.disconnect(_on_robot_built)
	battle.dispose()


func step() -> void:
	factory.step(BattleSim.STEP, battle.has_room())
	battle.step()
	if not battle.is_over:
		_move_line()


static func cell_center(cell: Vector2i) -> Vector2:
	return Vector2(0, Balance.MAP_TOP) + (Vector2(cell) + Vector2(0.5, 0.5)) * Balance.CELL


func _on_robot_built(id: String, cell: Vector2i) -> void:
	battle.deploy(id, cell_center(cell))


func _move_line() -> void:
	# 敵が家の中まで攻めこんでも、はじめの土地は失わない
	var goal := maxf(battle.held_x(), HOME_X)
	var speed := Balance.CAPTURE_SPEED if goal > line else Balance.LOSE_SPEED
	line = move_toward(line, goal, speed * BattleSim.STEP)
	battle.land_taken = (line - HOME_X) / (Balance.FORT_X - HOME_X)
	var before := factory.owned_columns
	var now := before
	while (now + 1) * Balance.CELL <= line:
		now += 1
	while now > Balance.HOME_COLUMNS and now * Balance.CELL - HYSTERESIS > line:
		now -= 1
	if now != before:
		factory.owned_columns = now
		columns_changed.emit(before, now)
