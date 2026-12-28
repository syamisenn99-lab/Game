extends SceneTree
## 画面なしで自動対戦し、比率ごとの勝敗と時間を表示する（難易度の確認用）
## 使い方: godot --headless --path . --script tests/auto_battle.gd -- 5,5,5 10,0,0
## 数字は「歩兵,盾,砲撃」のつまみの位置。1つの比率につき3回戦う。

const LIMIT := 720.0


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		var r := arg.split(",")
		for s in 3:
			var sim := BattleSim.new(1000 + s)
			sim.production.ratio = {"infantry": int(r[0]), "shield": int(r[1]), "artillery": int(r[2])}
			var peak := 0
			var fronts := PackedStringArray()
			var next := 30.0
			while not sim.is_over and sim.time < LIMIT:
				sim.step()
				peak = maxi(peak, sim.units[0].size() + sim.units[1].size())
				if sim.time >= next:
					next += 30.0
					fronts.append(str(int(sim.front_x())))
			var res := "時間切れ" if not sim.is_over else ("勝利" if sim.victory else "敗北")
			print("%s #%d %s %d秒 工場%d%% 砦%d%% 最大%d体 前線 %s" % [arg, s, res, sim.time,
				sim.base_hp[0] / Balance.FACTORY_HP * 100, sim.base_hp[1] / Balance.FORT_HP * 100, peak, " ".join(fronts)])
			sim.dispose()
	quit()
