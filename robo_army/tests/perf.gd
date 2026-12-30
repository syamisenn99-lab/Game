extends SceneTree
## 200体が乱戦を続け、広い工場も動いているときの重さを測る。
## 使い方: godot --path . --disable-vsync --script tests/perf.gd -- 4 満杯   （数字は倍速。満杯は省略できる）
## 描画を除いた重さは、--headless --fixed-fps 60 を付けて測る。

func _init() -> void:
	_run()


func _run() -> void:
	var speed := int(OS.get_cmdline_user_args()[0])
	Engine.max_fps = 0
	var screen: Node = load("res://scenes/battle_screen.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	var sim: BattleSim = screen.sim
	for i in 100:
		var y := 295.0 + (i / 10) * 20.0
		var robot := sim.spawn(Balance.ROBOT_IDS[i % 3], 0, Vector2(700 - i % 10 * 20, y))
		var enemy := sim.spawn(Balance.ENEMY_IDS[i % 3], 1, Vector2(800 + i % 10 * 20, y))
		robot.hp = 1e9
		enemy.hp = 1e9
	screen.factory.load_layout(preload("res://tests/layouts.gd").get_all()["家と中央と奥"])
	# 「満杯」を付けると、空き地もコンベアで埋めつくす
	for x in range(13, 40) if "満杯" in OS.get_cmdline_user_args() else []:
		for y in [0, 1, 2, 3, 4, 11, 12, 13, 14, 15]:
			screen.factory._put("conveyor", Vector2i(x, y), 0)
			for i in 3:
				var c := Building.Cargo.new()
				c.item = "iron"
				c.progress = 0.9 - i * 0.35
				screen.factory.at(Vector2i(x, y)).cargo.append(c)
	screen.factory._changed()
	screen.war.line = 1500.0
	screen.factory.owned_columns = 37
	screen._on_pause_pressed()
	screen._on_speed_pressed(speed)
	# 1コマごとに、実際にかかった時間を記録する
	var costs: Array[float] = []
	var last := Time.get_ticks_usec()
	var begin := last
	while last - begin < 10_000_000 and costs.size() < 600:
		await process_frame
		var now := Time.get_ticks_usec()
		costs.append((now - last) / 1000.0)
		last = now
	costs.sort()
	var total := 0.0
	for c in costs:
		total += c
	var t := Time.get_ticks_usec()
	for i in 100:
		sim.step()
	var step_ms := (Time.get_ticks_usec() - t) / 100000.0
	print("%d倍速 %d体: 1コマ 平均%.1fミリ秒、遅い方から1%%の所で%.1fミリ秒（16.7以下なら毎秒60コマ）、戦闘計算1回 %.2fミリ秒" % [
		speed, sim.units[0].size() + sim.units[1].size(), total / costs.size(), costs[int(costs.size() * 0.99)], step_ms])
	quit()
