extends RefCounted
## 難易度の確認に使う、工場の組み方の見本。
## 採掘機4台を1列に並べたものを「1本」と数える（鉄は最大4本、魔石は最大2本）。

const R := 0
const D := 1
const L := 2
const U := 3


## 左の鉄鉱石から右へ伸びる1本。row はコンベアの段（0, 4, 6, 10）。
static func iron_line(row: int, kind: String, end_x := 9) -> Array:
	var out: Array = []
	var miner_row: int = {0: 1, 4: 3, 6: 7, 10: 9}[row]
	for x in range(1, 5):
		out.append(["miner", x, miner_row, U if miner_row > row else D])
	for x in range(1, end_x):
		out.append(["conveyor", x, row, R])
	if kind != "infantry":
		out.append(["processor", 7, row, R])
	out.append([kind, end_x, row, 0])
	return out


## 中段の鉄1本と魔石で作る砲撃ロボ。belts は使う魔石の本数（1か2）。
static func artillery_line(row: int, belts: int) -> Array:
	var out := iron_line(row, "artillery")
	# 魔石は右から左へ運び、row が 4 のとき上から、6 のとき下から組立機へ入れる
	var rows := [3, 7] if row == 4 else [7, 3]
	for i in belts:
		var r: int = rows[i]
		for x in range(12, 16):
			out.append(["miner", x, 4 if r == 3 else 6, U if r == 3 else D])
		var toward := D if r == 3 else U
		if i == 0:
			for x in range(10, 16):
				out.append(["conveyor", x, r, L])
			out.append(["processor", 10, r, L])
			out.append(["conveyor", 9, r, toward])
		else:
			# 反対側の魔石は組立機の右横から入れる
			for x in range(11, 16):
				out.append(["conveyor", x, r, L])
			out.append(["conveyor", 10, r, toward])
			out.append(["processor", 10, r + (1 if r == 3 else -1), toward])
			var y := r + (2 if r == 3 else -2)
			out.append(["conveyor", 10, y, toward])
			out.append(["conveyor", 10, row, L])
	return out


static func get_all() -> Dictionary:
	return {
		"お手本のまま": Balance.STARTER,
		"歩兵だけ4本": iron_line(0, "infantry") + iron_line(4, "infantry") + iron_line(6, "infantry") + iron_line(10, "infantry"),
		"盾だけ4本": iron_line(0, "shield") + iron_line(4, "shield") + iron_line(6, "shield") + iron_line(10, "shield"),
		"砲撃だけ": artillery_line(4, 2),
		"歩兵2盾2": iron_line(0, "infantry") + iron_line(4, "shield") + iron_line(6, "shield") + iron_line(10, "infantry"),
		"歩兵3砲撃": iron_line(0, "infantry") + iron_line(6, "infantry") + iron_line(10, "infantry") + artillery_line(4, 2),
		"盾3砲撃": iron_line(0, "shield") + iron_line(6, "shield") + iron_line(10, "shield") + artillery_line(4, 2),
		"歩兵1盾2砲撃": iron_line(0, "infantry") + iron_line(6, "shield") + iron_line(10, "shield") + artillery_line(4, 2),
		"歩兵2盾1砲撃": iron_line(0, "infantry") + iron_line(6, "infantry") + iron_line(10, "shield") + artillery_line(4, 2),
		"歩兵1盾1砲撃(小さめ)": iron_line(0, "infantry") + iron_line(10, "shield") + artillery_line(4, 1),
	}
