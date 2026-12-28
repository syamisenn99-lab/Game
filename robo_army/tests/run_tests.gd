extends SceneTree
## 動作確認。使い方: godot --headless --path . --script tests/run_tests.gd

var _failed := 0


func _init() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	print(("  OK  " if ok else "  NG  ") + what)
	if not ok:
		_failed += 1


func _run() -> void:
	_test_production()
	_test_combat()
	_test_midway_change()
	_test_font()
	await _test_screen()
	print("結果: " + ("すべて成功" if _failed == 0 else "%d件失敗" % _failed))
	quit(0 if _failed == 0 else 1)


func _test_production() -> void:
	print("生産")
	var line := ProductionLine.new()
	line.ratio = {"infantry": 6, "shield": 3, "artillery": 1}
	var made := {"infantry": 0, "shield": 0, "artillery": 0}
	var total := 0
	while total < 100:
		var id := line.tick(0.1, true)
		if id != "":
			made[id] += 1
			total += 1
	_check(absi(made["infantry"] - 60) <= 1 and absi(made["shield"] - 30) <= 1, "100体が比率6:3:1どおり %s" % made)
	line.ratio = {"infantry": 1, "shield": 0, "artillery": 0}
	_check(not line.set_ratio("infantry", 0), "3種類とも0にはできない")
	_check(line.tick(99.0, false) == "", "満員の間は生産が待機する")


func _test_combat() -> void:
	print("戦闘")
	var sim := BattleSim.new(1)
	var near := sim.spawn("goblin", BattleSim.ENEMY, Vector2(1460, 400))
	var robot := sim.spawn("infantry", BattleSim.ROBOT, Vector2(1440, 400))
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


## 開始時の比率は負ける。途中で比率を直せば勝てる。
func _test_midway_change() -> void:
	print("比率の効果")
	for change in [false, true]:
		var sim := BattleSim.new(5)
		while not sim.is_over and sim.time < 600.0:
			sim.step()
			if change and sim.time >= 45.0:
				sim.production.ratio = {"infantry": 4, "shield": 5, "artillery": 5}
		_check(sim.is_over and sim.victory == change, "%s → %s（%d秒）" % [
			"45秒で比率を直す" if change else "最初の比率のまま", "勝利" if sim.victory else "敗北", sim.time])
		sim.dispose()


## 画面に出す文字が、同梱した字の中にすべてあるか
func _test_font() -> void:
	print("文字")
	var missing := {}
	for path in ["res://scripts/view/hud.gd", "res://scripts/config/balance.gd", "res://scripts/view/battlefield.gd"]:
		for ch in FileAccess.get_file_as_string(path):
			if ch.unicode_at(0) > 32 and not GameFont.get_font().has_char(ch.unicode_at(0)):
				missing[ch] = true
	_check(missing.is_empty(), "表示できない文字がない %s" % [missing.keys()])


func _click(at: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await process_frame


func _center(c: Control) -> Vector2:
	return c.global_position + c.size * 0.5


func _test_screen() -> void:
	print("画面の操作（実際のクリック）")
	var screen: Node = load("res://scenes/battle_screen.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	var hud: Hud = screen.hud
	await _click(_center(hud._pause))
	var stopped: float = screen.sim.time
	for i in 10:
		await process_frame
	_check(screen.paused and screen.sim.time == stopped, "一時停止で時間が止まる")
	var card: Dictionary = hud._cards["shield"]
	var before: int = screen.sim.production.ratio["shield"]
	await _click(_center(card["plus"]))
	_check(screen.sim.production.ratio["shield"] == before + 1, "停止中に＋で比率が増える")
	await _click(_center(card["minus"]))
	_check(screen.sim.production.ratio["shield"] == before, "－で比率が減る")
	var slider: HSlider = card["slider"]
	await _click(slider.global_position + Vector2(slider.size.x * 0.5, slider.size.y * 0.5))
	_check(screen.sim.production.ratio["shield"] == 5, "つまみの中央を押すと5になる")
	for id in ["infantry", "artillery", "shield"]:
		for i in 11:
			await _click(_center(hud._cards[id]["minus"]))
	_check(screen.sim.production.ratio["shield"] == 1 and slider.value == 1, "最後の1種類は0にできず、つまみも1に戻る")
	for s in Hud.SPEEDS:
		await _click(_center(hud._speed_buttons[s]))
		_check(screen.speed == s and not screen.paused, "%d倍速" % s)

	screen.sim.base_hp[1] = 1.0
	screen.sim.spawn("infantry", BattleSim.ROBOT, Vector2(1470, 400))
	var waited := 0.0
	while not hud._result.visible and waited < 8.0:
		await process_frame
		waited += root.get_process_delta_time()
	_check(hud._result.visible and screen.sim.victory, "砦の耐久が0で勝利画面が出る")
	var retry: Button = hud._result.find_children("*", "Button", true, false)[0]
	await _click(_center(retry))
	_check(not hud._result.visible and not screen.sim.is_over and screen.sim.base_hp[1] == Balance.FORT_HP, "「もう一度戦う」で最初から始まる")
	_check(screen.sim.production.ratio["shield"] == 1 and screen.sim.production.ratio["infantry"] == 0, "比率は再挑戦に引き継がれる")

	screen.sim.base_hp[0] = 1.0
	for i in 3:
		screen.sim.spawn("goblin", BattleSim.ENEMY, Vector2(135, 300 + i * 80))
	waited = 0.0
	while not hud._result.visible and waited < 8.0:
		await process_frame
		waited += root.get_process_delta_time()
	_check(hud._result.visible and not screen.sim.victory, "工場の耐久が0で敗北画面が出る")
	screen.queue_free()
	await process_frame
