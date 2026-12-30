extends SceneTree
## 画面なしで自動対戦し、工場の組み方ごとの勝敗と時間を表示する（難易度の確認用）
## 使い方: godot --headless --path . --script tests/auto_battle.gd -- 歩兵だけ4本
## 名前は tests/layouts.gd にある。「一覧」で名前だけを表示する。

const Layouts := preload("res://tests/layouts.gd")
const LIMIT := 600.0


func _init() -> void:
	var all: Dictionary = Layouts.get_all()
	for arg in OS.get_cmdline_user_args():
		if arg == "一覧":
			print("\n".join(all.keys()))
			continue
		for s in 3:
			var factory := FactorySim.new()
			factory.load_layout(all[arg])
			var sim := BattleSim.new(1000 + s)
			factory.robot_built.connect(func(id: String, _cell: Vector2i) -> void: sim.deploy(id))
			var fronts := PackedStringArray()
			var next := 30.0
			var peak := 0
			while not sim.is_over and sim.time < LIMIT:
				factory.step(BattleSim.STEP, sim.has_room())
				sim.step()
				peak = maxi(peak, sim.units[0].size() + sim.units[1].size())
				if sim.time >= next:
					next += 30.0
					fronts.append(str(int(sim.front_x())))
			var result := "時間切れ" if not sim.is_over else ("勝利" if sim.victory else "敗北")
			print("#%s %s %d秒 砦%d%% 最大%d体 ロボ%s 前線 %s" % [arg, result, sim.time,
				sim.base_hp[1] / Balance.FORT_HP * 100, peak, sim.built.values(), " ".join(fronts)])
			sim.dispose()
	quit()
