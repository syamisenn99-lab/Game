class_name ToolIcon
extends Control
## 道具ボタンや材料表に使う小さな絵

var building := ""
var item := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if building != "":
		FactoryArt.draw_building(self, building, 0, "iron" if building == Building.MINER else "", size * 0.5, size.y)
		if building == Building.CONVEYOR:
			var c := size * 0.5
			draw_polyline(PackedVector2Array([c + Vector2(-5, -7), c + Vector2(4, 0), c + Vector2(-5, 7)]), Color.WHITE, 3.0)
	elif item != "":
		FactoryArt.draw_item(self, item, size * 0.5, size.y * 0.4)
