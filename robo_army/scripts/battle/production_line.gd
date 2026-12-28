class_name ProductionLine
extends RefCounted
## 工場の生産。比率にしたがって次に作るロボを選び、生産時間がたつと完成させる。
## 第2段階では、ここを本物の工場（コンベアなど）に置きかえる。

var ratio: Dictionary = Balance.DEFAULT_RATIO.duplicate()
var current := ""
var progress := 0.0  ## 今作っているロボにかけた時間（秒）
var _credit: Dictionary = {}


func _init() -> void:
	for id in Balance.ROBOT_IDS:
		_credit[id] = 0.0


## 比率を変える。3種類とも0になる変更は受け付けず false を返す。
func set_ratio(id: String, value: int) -> bool:
	var next := ratio.duplicate()
	next[id] = clampi(value, 0, Balance.RATIO_MAX)
	if _sum(next) == 0:
		return false
	ratio = next
	# 0にした種類は、たまっていた順番待ちも消す
	if ratio[id] == 0:
		_credit[id] = 0.0
	return true


## 全体の中での割合（0〜1）
func share(id: String) -> float:
	return float(ratio[id]) / float(_sum(ratio))


## 完成したロボの種類を返す。まだなら空文字。
func tick(delta: float, has_room: bool) -> String:
	if current == "":
		current = _pick_next()
	var need: float = Balance.UNITS[current]["build_time"]
	progress = minf(progress + delta, need)
	if progress < need or not has_room:
		return ""
	var done := current
	current = _pick_next()
	progress = 0.0
	return done


## 作った数が比率どおりになるよう、いちばん不足している種類を選ぶ。
func _pick_next() -> String:
	var best := ""
	for id in Balance.ROBOT_IDS:
		if ratio[id] == 0:
			continue
		_credit[id] += share(id)
		if best == "" or _credit[id] > _credit[best]:
			best = id
	_credit[best] -= 1.0
	return best


func _sum(r: Dictionary) -> int:
	var total := 0
	for id in r:
		total += int(r[id])
	return total
