extends SceneTree
## 動作確認。使い方: godot --headless --path . --script tests/run_tests.gd

const Layouts := preload("res://tests/layouts.gd")

var _failed := 0


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	print(("  OK  " if ok else "  NG  ") + what)
	if not ok:
		_failed += 1


func _run() -> void:
	_test_factory()
	_test_combat()
	_test_land()
	_test_font()
	await _test_screen()
	print("結果: " + ("すべて成功" if _failed == 0 else "%d件失敗" % _failed))
	quit(0 if _failed == 0 else 1)


## 工場を seconds 秒動かして、できたロボの数を返す
func _produce(f: FactorySim, seconds: float, has_room := true) -> Dictionary:
	var made := {"infantry": 0, "shield": 0, "artillery": 0}
	var count := func(id: String, _cell: Vector2i) -> void: made[id] += 1
	f.robot_built.connect(count)
	for i in int(seconds / BattleSim.STEP):
		f.step(BattleSim.STEP, has_room)
	f.robot_built.disconnect(count)
	return made


func _test_factory() -> void:
	print("工場")
	var f := FactorySim.new()
	f.load_layout(Balance.STARTER)
	var made := _produce(f, 64.0)
	# 採掘機3台が64秒で掘る鉄は60個、歩兵1体に3個
	_check(made["infantry"] >= 16 and made["infantry"] <= 20, "お手本の工場が歩兵を作る %s" % made)
	f.load_layout(Layouts.get_all()["家だけ"])
	made = _produce(f, 120.0)
	_check(made["infantry"] > 0 and made["shield"] > 0 and made["artillery"] > 0, "素材しだいで3種類を作り分ける %s" % made)
	var jams := 0
	var waits := 0
	for b: Building in f.buildings.values():
		jams += int(b.is_jammed())
		waits += int(b.missing() != "")
	_check(jams == 0 and waits == 0, "正しい工場には困りごとの印が出ない（詰まり%d 待ち%d）" % [jams, waits])

	f.load_layout([["miner", 4, 1, 0], ["conveyor", 5, 1, 0], ["shield", 6, 1, 0]])
	made = _produce(f, 40.0)
	_check(f.at(Vector2i(5, 1)).is_jammed() and f.at(Vector2i(4, 1)).is_jammed(), "受け取れない材料は詰まりの印が出る")
	_check(f.at(Vector2i(6, 1)).missing() == "plate", "足りない材料が分かる")
	f.load_layout([["conveyor", 6, 1, 0], ["conveyor", 7, 1, 2]])
	_check(not f.place("miner", Vector2i(6, 0), 0), "採掘機は資源のない場所に置けない")
	f.load_layout(Balance.STARTER)
	made = _produce(f, 60.0, false)
	_check(made["infantry"] == 0 and f.at(Vector2i(7, 0)).finished == "infantry", "戦場が満員の間は完成品を出さずに待つ")
	f.clear_items()
	_check(f.buildings.size() == Balance.STARTER.size() and f.at(Vector2i(3, 0)).cargo.is_empty(), "再挑戦では配置が残り、流れている物だけ空になる")


func _test_combat() -> void:
	print("戦闘")
	var sim := BattleSim.new(1)
	var near := sim.spawn("goblin", BattleSim.ENEMY, Vector2(1490, 400))
	var robot := sim.spawn("infantry", BattleSim.ROBOT, Vector2(1470, 400))
	for i in 20:
		sim.step()
	_check(near.hp < near.max_hp and sim.base_hp[1] == Balance.FORT_HP, "敵がいれば砦より先に敵を攻撃する")
	near.hp = 0.0
	robot.hp = 99999.0
	for i in 40:
		sim.step()
	_check(sim.base_hp[1] < Balance.FORT_HP, "敵がいなければ砦を攻撃する")

	sim.dispose()
	sim = BattleSim.new(1)
	var gun := sim.spawn("artillery", BattleSim.ROBOT, Vector2(700, 400))
	var foe := sim.spawn("ogre", BattleSim.ENEMY, Vector2(730, 400))
	foe.speed = 0.0
	foe.damage = 0.0
	for i in 60:
		sim.step()
	_check(foe.hp == foe.max_hp and gun.hp > 0.0, "砲撃ロボは近すぎる相手を撃てない")
	sim.dispose()


func _test_land() -> void:
	print("土地の取り合い")
	var f := FactorySim.new()
	_check(not f.place("conveyor", Vector2i(20, 2), 0), "敵地には設備を置けない")
	_check(not f.place("conveyor", Vector2i(3, 7), 0), "戦場の道には設備を置けない")
	f.load_layout(Layouts.home("infantry", "shield", "shield") + Layouts.middle())
	var war := WarSim.new(f, 3)
	var ahead := f.at(Vector2i(17, 1))
	for i in 60:
		war.step()
	_check(ahead.progress == 0.0, "敵地にある設備は止まっている")
	while f.owned_columns < 18 and war.battle.time < 60.0:
		war.step()
	for i in 10:
		war.step()
	_check(f.owned_columns >= 18 and ahead.progress > 0.0, "前線を押すと土地が広がり、そこの設備が動き出す")
	_check(f.can_place("conveyor", Vector2i(16, 2)), "奪った土地に設備を置ける")
	# 敵の大軍を目の前に出して押し返させる
	for i in 100:
		var foe := war.battle.spawn("ogre", BattleSim.ENEMY, Vector2(300 + i * 5, 300 + i % 10 * 19))
		foe.damage = 9999.0
	for i in 600:
		war.step()
	_check(f.owned_columns == Balance.HOME_COLUMNS and f.at(Vector2i(17, 1)) != null, "押し返されると土地を失うが、設備は壊れない")
	_check(f.at(Vector2i(2, 1)).kind == "miner" and f.is_owned(Vector2i(13, 0)), "はじめの土地は失わない")
	war.dispose()

	# 同じ工場でも、途中で奪った土地へ増設するかどうかで勝敗が変わる
	for grow in [false, true]:
		var wins := 0
		for s in 3:
			f = FactorySim.new()
			f.load_layout(Layouts.home("infantry", "shield", "shield"))
			war = WarSim.new(f, 20 + s)
			var queue := Layouts.middle()
			while not war.battle.is_over and war.battle.time < 600.0:
				war.step()
				# 人が建てるくらいの速さ（1秒に1個）で、占領した所から置いていく
				if grow and war.battle.time > 20.0 and fmod(war.battle.time, 1.0) < BattleSim.STEP:
					for row in queue:
						if f.place(row[0], Vector2i(row[1], row[2]), row[3]):
							queue.erase(row)
							break
			wins += int(war.battle.is_over and war.battle.victory)
			war.dispose()
		_check(wins == (3 if grow else 0), "%s → 3戦%d勝" % ["奪った土地に増設する" if grow else "最初の土地だけで戦う", wins])


## 画面に出す文字が、同梱した字の中にすべてあるか
func _test_font() -> void:
	print("文字")
	var missing := {}
	for path in ["res://scripts/view/hud.gd", "res://scripts/config/balance.gd", "res://scripts/view/battlefield.gd", "res://scripts/view/battle_screen.gd", "res://scripts/view/factory_view.gd"]:
		for ch in FileAccess.get_file_as_string(path):
			if ch.unicode_at(0) > 32 and not GameFont.get_font().has_char(ch.unicode_at(0)):
				missing[ch] = true
	_check(missing.is_empty(), "表示できない文字がない %s" % [missing.keys()])


func _mouse(at: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = at
	e.global_position = at
	root.push_input(e, true)
	await process_frame


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	await _mouse(at, true, button)
	await _mouse(at, false, button)


func _move(at: Vector2, held := MOUSE_BUTTON_MASK_LEFT) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	e.button_mask = held
	root.push_input(e, true)
	await process_frame


## マスからマスへなぞる
func _drag(from: Vector2i, to: Vector2i, button := MOUSE_BUTTON_LEFT) -> void:
	await _mouse(_cell(from), true, button)
	await _move(_cell(to), MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT)
	await _mouse(_cell(to), false, button)


func _cell(c: Vector2i) -> Vector2:
	return FactoryView.ORIGIN + (Vector2(c) + Vector2(0.5, 0.5)) * FactoryView.CELL


func _center(c: Control) -> Vector2:
	return c.global_position + c.size * 0.5


func _test_screen() -> void:
	print("画面の操作（実際のマウス操作）")
	var screen: Node = load("res://scenes/battle_screen.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	var hud: Hud = screen.hud
	var f: FactorySim = screen.factory
	for i in 5:
		await process_frame
	_check(screen.paused and screen.sim.time == 0.0, "はじめは「戦闘開始」を押すまで待つ")

	# 盾ロボの工場を、最初から最後までマウスだけで組む
	await _click(_center(hud._tools["miner"]))
	await _drag(Vector2i(2, 14), Vector2i(4, 14))
	_check(f.at(Vector2i(2, 14)) != null and f.at(Vector2i(4, 14)) != null, "なぞって採掘機を3台置ける")
	await _click(_cell(Vector2i(8, 13)))
	_check(f.at(Vector2i(8, 13)) == null, "資源のない場所には採掘機を置けない")
	await _click(_center(hud._tools["processor"]))
	await _click(_cell(Vector2i(6, 15)))
	await _click(_center(hud._tools["shield"]))
	await _click(_cell(Vector2i(9, 13)))
	await _click(_center(hud._tools["conveyor"]))
	await _drag(Vector2i(2, 15), Vector2i(6, 15))
	await _drag(Vector2i(6, 15), Vector2i(9, 15))
	await _drag(Vector2i(9, 15), Vector2i(9, 13))
	_check(f.at(Vector2i(6, 15)).kind == "processor" and f.at(Vector2i(9, 13)).kind == "shield", "コンベアをなぞっても設備は消えない")
	_check(f.at(Vector2i(9, 15)).dir == 3 and f.at(Vector2i(9, 14)).dir == 3, "曲がり角もなぞった向きになる")
	for x in range(2, 5):
		await _click(_cell(Vector2i(x, 14)))
		for i in 3:
			if f.at(Vector2i(x, 14)).dir != 1:
				await _click(_cell(Vector2i(x, 14)))
	_check(f.at(Vector2i(2, 14)).dir == 1 and f.at(Vector2i(4, 14)).dir == 1, "設備をクリックすると回る")

	await _click(_center(hud._pause))
	await _click(_center(hud._speed_buttons[4]))
	var limit := Time.get_ticks_msec() + 25000
	while screen.sim.built["shield"] == 0 and Time.get_ticks_msec() < limit:
		await process_frame
	_check(screen.sim.built["shield"] > 0 and screen.sim.built["infantry"] > 0, "組んだ工場から盾ロボが出撃する %s" % screen.sim.built)

	await _click(_center(hud._pause))
	var stopped: float = screen.sim.time
	await _click(_center(hud._tools["infantry"]))
	await _click(_cell(Vector2i(12, 13)))
	for i in 5:
		await process_frame
	_check(screen.paused and screen.sim.time == stopped and f.at(Vector2i(12, 13)) != null, "一時停止中も建設できる")
	await _click(_cell(Vector2i(12, 13)), MOUSE_BUTTON_RIGHT)
	_check(f.at(Vector2i(12, 13)) == null, "右クリックで消せる")
	await _click(_center(hud._tools["erase"]))
	await _drag(Vector2i(7, 15), Vector2i(9, 15))
	_check(f.at(Vector2i(7, 15)) == null and f.at(Vector2i(9, 15)) == null, "「消す」でなぞって消せる")
	await _click(_center(hud._tools["conveyor"]))
	var before: int = screen.factory_view.tool_dir
	await _click(_center(hud._turn))
	_check(screen.factory_view.tool_dir == (before + 1) % 4, "向きボタンで置く向きが変わる")
	for s in Hud.SPEEDS:
		await _click(_center(hud._speed_buttons[s]))
		_check(screen.speed == s and not screen.paused, "%d倍速" % s)

	screen.sim.base_hp[1] = 1.0
	for i in 5:
		screen.sim.spawn("infantry", BattleSim.ROBOT, Vector2(1498, 300 + i * 40))
	await _wait_result(hud)
	_check(hud._result.visible and screen.sim.victory, "砦の耐久が0で勝利画面が出る")
	var count := f.buildings.size()
	await _click(_center(hud._result.find_children("*", "Button", true, false)[0]))
	_check(not hud._result.visible and screen.paused and screen.sim.base_hp[1] == Balance.FORT_HP, "再挑戦で最初の状態に戻る")
	_check(f.buildings.size() == count, "工場は再挑戦に引き継がれる")
	await _click(_center(hud._pause))
	screen.sim.base_hp[0] = 1.0
	for i in 5:
		screen.sim.spawn("goblin", BattleSim.ENEMY, Vector2(102, 300 + i * 40))
	await _wait_result(hud)
	_check(hud._result.visible and not screen.sim.victory, "工場の耐久が0で敗北画面が出る")
	screen.queue_free()
	await process_frame


func _wait_result(hud: Hud) -> void:
	var limit := Time.get_ticks_msec() + 8000
	while not hud._result.visible and Time.get_ticks_msec() < limit:
		await process_frame
