class_name Building
extends RefCounted
## 工場に置いた設備1つの状態。見た目は持たない。

## コンベアの上を流れる物
class Cargo:
	extends RefCounted
	var item: String
	var progress := 0.0  ## マスの入口 = 0、出口 = 1
	var from_dir: int  ## どちら向きに入ってきたか
	var moving := true


const CONVEYOR := "conveyor"
const MINER := "miner"
const PROCESSOR := "processor"

var kind: String  ## conveyor / miner / processor、またはロボの種類（その組立機）
var cell: Vector2i
var dir: int  ## 0=右 1=下 2=左 3=上
var ore := ""  ## 採掘機が掘る資源

var cargo: Array[Cargo] = []  ## コンベア用。先頭が出口に近い
var stock := {}  ## 加工機・組立機の中にたまっている材料
var since_arrival := {}  ## 材料ごとの、最後に届いてからの秒数
var working := ""  ## 作っている最中の物。空なら休み
var progress := 0.0
var finished := ""  ## できたが、まだ外へ出せていない物
var stuck := 0.0  ## 物を出せずに止まっている秒数


func _init(building_kind: String, at: Vector2i, direction: int) -> void:
	kind = building_kind
	cell = at
	dir = direction
	clear()


## 中の物をすべて空にする
func clear() -> void:
	cargo.clear()
	stock.clear()
	since_arrival.clear()
	for item in wanted():
		stock[item] = 0
		since_arrival[item] = 0.0
	working = ""
	progress = 0.0
	finished = ""
	stuck = 0.0


func is_assembler() -> bool:
	return Balance.RECIPES.has(kind)


## 向きに意味がある設備か（組立機はどこからでも受け取るので向きがない）
func can_rotate() -> bool:
	return not is_assembler()


## 受け取る材料の種類
func wanted() -> Array:
	if is_assembler():
		return Balance.RECIPES[kind]["needs"].keys()
	if kind == PROCESSOR:
		return Balance.PROCESS.keys()
	return []


func is_jammed() -> bool:
	return stuck >= Balance.JAM_WARNING


## しばらく届いていない材料。困っていなければ空文字。
func missing() -> String:
	if working != "" or finished != "":
		return ""
	if is_assembler():
		var needs: Dictionary = Balance.RECIPES[kind]["needs"]
		for item in needs:
			if stock[item] < needs[item] and since_arrival[item] >= Balance.WAIT_WARNING:
				return item
	elif kind == PROCESSOR:
		# 加工機は鉄か魔石のどちらかが届いていればよい
		var best := ""
		for item in stock:
			if since_arrival[item] < Balance.WAIT_WARNING:
				return ""
			if best == "" or stock[item] > stock[best]:
				best = item
		return best
	return ""
