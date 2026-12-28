extends Node
## 戦闘画面全体の進行役。計算（BattleSim）、戦場の絵、操作画面をつなぐ。

const MAX_STEPS_PER_FRAME := 16  ## 重いときに計算が雪だるま式に増えるのを防ぐ

var sim: BattleSim
var paused := false
var speed := 1

var _ratio: Dictionary = Balance.DEFAULT_RATIO.duplicate()
var _pending := 0.0

@onready var battlefield: Battlefield = $Battlefield
@onready var hud: Hud = $Hud


func _ready() -> void:
	hud.pause_pressed.connect(_on_pause_pressed)
	hud.speed_pressed.connect(_on_speed_pressed)
	hud.ratio_changed.connect(_on_ratio_changed)
	hud.retry_pressed.connect(start_battle)
	battlefield.ending_finished.connect(_on_ending_finished)
	start_battle()


## 新しい戦闘を始める。生産比率は前の戦闘のものを引き継ぐ。
func start_battle() -> void:
	if sim != null:
		sim.dispose()
	sim = BattleSim.new()
	sim.production.ratio = _ratio.duplicate()
	paused = false
	_pending = 0.0
	battlefield.setup(sim)
	hud.setup(sim)
	hud.show_speed(speed, paused)


func _exit_tree() -> void:
	sim.dispose()
	GameFont.release()


func _process(delta: float) -> void:
	var running := not paused and not sim.is_over
	if running:
		_pending += delta * speed
		var steps := 0
		while _pending >= BattleSim.STEP and not sim.is_over:
			_pending -= BattleSim.STEP
			sim.step()
			steps += 1
			if steps >= MAX_STEPS_PER_FRAME:
				_pending = 0.0
	# 一時停止中は演出も止める。決着後の演出は常に等倍で見せる。
	var effect_delta := 0.0
	if sim.is_over:
		effect_delta = delta
	elif running:
		effect_delta = delta * speed
	battlefield.refresh(_pending / BattleSim.STEP, effect_delta)
	hud.refresh()


func _on_pause_pressed() -> void:
	paused = not paused
	hud.show_speed(speed, paused)


func _on_speed_pressed(value: int) -> void:
	speed = value
	paused = false
	hud.show_speed(speed, paused)


func _on_ratio_changed(id: String, value: int) -> void:
	sim.production.set_ratio(id, value)
	_ratio = sim.production.ratio.duplicate()
	hud.show_ratio()


func _on_ending_finished() -> void:
	hud.show_result()
