extends Node
## 画面全体の進行役。工場（FactorySim）と戦闘（BattleSim）を同じ時計で進め、絵と操作画面をつなぐ。

const MAX_STEPS_PER_FRAME := 16  ## 重いときに計算が雪だるま式に増えるのを防ぐ

var sim: BattleSim
var factory := FactorySim.new()
var paused := true
var started := false  ## 「戦闘開始」を押したか
var speed := 1

var _pending := 0.0

@onready var battlefield: Battlefield = $Battlefield
@onready var factory_view: FactoryView = $FactoryView
@onready var hud: Hud = $Hud


func _ready() -> void:
	factory.load_layout(Balance.STARTER)
	factory.robot_built.connect(func(id: String, _cell: Vector2i) -> void: sim.deploy(id))
	factory_view.setup(factory)
	factory_view.hint_changed.connect(hud.show_hint)
	factory_view.dir_changed.connect(hud.show_dir)
	hud.show_dir(factory_view.tool_dir)
	hud.pause_pressed.connect(_on_pause_pressed)
	hud.speed_pressed.connect(_on_speed_pressed)
	hud.tool_pressed.connect(_on_tool_pressed)
	hud.rotate_pressed.connect(factory_view.rotate_tool)
	hud.retry_pressed.connect(prepare_battle)
	battlefield.ending_finished.connect(hud.show_result)
	_on_tool_pressed(Building.CONVEYOR)
	prepare_battle()


## 新しい戦闘を用意し、「戦闘開始」が押されるまで待つ。工場の配置はそのまま残る。
func prepare_battle() -> void:
	if sim != null:
		sim.dispose()
	sim = BattleSim.new()
	factory.clear_items()
	factory_view.clear_effects()
	paused = true
	started = false
	_pending = 0.0
	battlefield.setup(sim)
	hud.setup(sim)
	_show_speed()


func _exit_tree() -> void:
	sim.dispose()
	GameFont.release()
	FactoryArt.release()


func _process(delta: float) -> void:
	var running := not paused and not sim.is_over
	if running:
		_pending += delta * speed
		var steps := 0
		while _pending >= BattleSim.STEP and not sim.is_over:
			_pending -= BattleSim.STEP
			factory.step(BattleSim.STEP, sim.has_room())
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
	var part := _pending / BattleSim.STEP
	battlefield.refresh(part, effect_delta)
	factory_view.refresh(part, effect_delta if running else 0.0)
	hud.refresh()


func _show_speed() -> void:
	hud.show_speed(speed, paused, started)


func _on_pause_pressed() -> void:
	paused = not paused
	started = true
	_show_speed()


func _on_speed_pressed(value: int) -> void:
	speed = value
	# 戦闘開始前は、速さだけを選んでおける
	if started:
		paused = false
	_show_speed()


func _on_tool_pressed(id: String) -> void:
	factory_view.select_tool(id)
	hud.show_tool(id)
