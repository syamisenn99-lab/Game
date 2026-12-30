extends RefCounted
## 難易度の確認に使う、工場の組み方の見本。
## 敵地に置いた分は、そこを占領したときに動き出す。

const R := 0
const D := 1
const L := 2
const U := 3


## 鉄の鉱脈（左端 x、幅 w）から右へ伸びる1本。row はコンベアの段。
static func iron_line(x: int, w: int, row: int, kind: String) -> Array:
	var out: Array = []
	var miner_row: int = {0: 1, 4: 3, 11: 12, 15: 14}[row]
	for i in w:
		out.append(["miner", x + i, miner_row, U if miner_row > row else D])
		out.append(["conveyor", x + i, row, R])
	out.append(["conveyor", x + w, row, R])
	out.append(["conveyor" if kind == "infantry" else "processor", x + w + 1, row, R])
	out.append([kind, x + w + 2, row, R])
	return out


## 鉄の鉱脈（左端 x、幅3）と、その7マス右の魔石で作る砲撃ロボ。row は 4 か 11。
static func artillery_line(x: int, row: int) -> Array:
	var out := iron_line(x, 3, row, "artillery")
	var far := 0 if row == 4 else 15
	var step := 1 if row == 4 else -1
	out.append(["processor", x + 6, row, L])
	for i in 3:
		out.append(["miner", x + 7 + i, row - step, D if step == 1 else U])
		out.append(["conveyor", x + 7 + i, row, L])
		out.append(["miner", x + 7 + i, far + step, U if step == 1 else D])
		out.append(["conveyor", x + 7 + i, far, L])
	for i in 4:
		out.append(["conveyor", x + 6, far + step * i, D if step == 1 else U])
	return out


static func home(top: String, low1: String, low2: String) -> Array:
	return iron_line(2, 3, 0, top) + artillery_line(2, 4) + iron_line(2, 3, 11, low1) + iron_line(2, 3, 15, low2)


static func middle() -> Array:
	return iron_line(17, 4, 0, "infantry") + iron_line(17, 4, 4, "shield") + artillery_line(15, 11) + iron_line(15, 3, 15, "shield")


static func front() -> Array:
	return iron_line(26, 3, 0, "infantry") + artillery_line(26, 4) + iron_line(29, 4, 11, "shield") + iron_line(29, 4, 15, "infantry")


static func only(kind: String) -> Array:
	var out: Array = []
	for row in [0, 4, 11, 15]:
		out += iron_line(2, 3, row, kind)
	for row in [0, 4]:
		out += iron_line(17, 4, row, kind)
	for row in [11, 15]:
		out += iron_line(15, 3, row, kind)
	return out


static func get_all() -> Dictionary:
	var base := home("infantry", "shield", "shield")
	return {
		"お手本のまま": Balance.STARTER,
		"歩兵だけ中央まで": only("infantry"),
		"盾だけ中央まで": only("shield"),
		"砲撃だけ中央まで": artillery_line(2, 4) + artillery_line(15, 11),
		"家だけ": base,
		"家だけ歩兵多め": home("infantry", "shield", "infantry"),
		"家と中央": base + middle(),
		"家と中央と奥": base + middle() + front(),
	}
