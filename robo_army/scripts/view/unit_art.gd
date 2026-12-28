class_name UnitArt
extends Node2D
## ロボ・敵・拠点の見た目。
## assets/units/ に「種類の名前.png」（例: infantry.png）があればその絵を、
## なければ単純な図形を表示する。絵はすべて右向き・足元が下で用意する。

const ART_DIR := "res://assets/units/"

const COLORS := {
	"infantry": Color("4fc3ff"),
	"shield": Color("3f7bff"),
	"artillery": Color("52f0d0"),
	"goblin": Color("a6d93b"),
	"ogre": Color("f0553c"),
	"mage": Color("d565f5"),
}
const ROBOT_EDGE := Color("f2fbff")
const ENEMY_EDGE := Color("3a0d18")

var id: String
var radius: float


## 1体分の見た目を作る。facing は向き（右 = 1、左 = -1）。
static func create(unit_id: String, body_radius: float, facing: float) -> Node2D:
	var path := ART_DIR + unit_id + ".png"
	var node: Node2D
	if ResourceLoader.exists(path):
		var sprite := Sprite2D.new()
		sprite.texture = load(path)
		# 絵の高さを、体の大きさの約3倍に合わせる
		var size := body_radius * 3.0 / sprite.texture.get_height()
		sprite.scale = Vector2(size * facing, size)
		sprite.position.y = -body_radius * 0.5
		node = Node2D.new()
		node.add_child(sprite)
	else:
		var art := UnitArt.new()
		art.id = unit_id
		art.radius = body_radius
		art.scale.x = facing
		node = art
	return node


func _draw() -> void:
	var r := radius
	var c: Color = COLORS[id]
	# 足元の影
	draw_set_transform(Vector2(0, r * 0.95), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, r * 1.05, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	match id:
		"infantry":  # 小さな四角＋剣
			_box(Rect2(-r * 0.85, -r * 0.9, r * 1.7, r * 1.8), c, ROBOT_EDGE)
			draw_rect(Rect2(0, -r * 0.45, r * 0.7, r * 0.4), Color("12324a"))
			draw_line(Vector2(r * 0.6, r * 0.4), Vector2(r * 1.7, -r * 0.3), ROBOT_EDGE, 2.5)
		"shield":  # 縦長の四角＋前に大きな盾
			_box(Rect2(-r * 0.9, -r * 0.9, r * 1.4, r * 1.8), c, ROBOT_EDGE)
			draw_rect(Rect2(-r * 0.3, -r * 0.5, r * 0.6, r * 0.3), Color("0d1d4a"))
			_box(Rect2(r * 0.6, -r * 1.25, r * 0.5, r * 2.4), Color("c9defa"), Color("3f7bff"))
		"artillery":  # 台形＋長い砲身
			_shape([Vector2(-r, r * 0.8), Vector2(-r * 0.65, -r * 0.4), Vector2(r * 0.5, -r * 0.4), Vector2(r * 0.95, r * 0.8)], c, ROBOT_EDGE)
			draw_line(Vector2(-r * 0.1, -r * 0.3), Vector2(r * 1.5, -r * 1.3), ROBOT_EDGE, 7.0)
			draw_line(Vector2(-r * 0.1, -r * 0.3), Vector2(r * 1.4, -r * 1.23), Color("1c8f7d"), 4.0)
			draw_circle(Vector2(-r * 0.45, r * 0.8), r * 0.3, Color("12463d"))
			draw_circle(Vector2(r * 0.45, r * 0.8), r * 0.3, Color("12463d"))
		"goblin":  # とがった三角
			_shape([Vector2(-r, r * 0.9), Vector2(-r * 0.9, -r * 1.1), Vector2(0, -r * 0.5), Vector2(r * 0.9, -r * 1.1), Vector2(r, r * 0.9)], c, ENEMY_EDGE)
			draw_circle(Vector2(r * 0.45, -r * 0.05), r * 0.22, Color("b3001e"))
		"ogre":  # 大きな丸＋角
			_shape([Vector2(-r * 0.8, -r * 0.5), Vector2(-r * 0.75, -r * 1.35), Vector2(-r * 0.2, -r * 0.8)], Color("ffe1b8"), ENEMY_EDGE)
			_shape([Vector2(r * 0.8, -r * 0.5), Vector2(r * 0.75, -r * 1.35), Vector2(r * 0.2, -r * 0.8)], Color("ffe1b8"), ENEMY_EDGE)
			draw_circle(Vector2.ZERO, r, ENEMY_EDGE)
			draw_circle(Vector2.ZERO, r - 2.5, c)
			draw_circle(Vector2(r * 0.5, -r * 0.2), r * 0.15, Color("ffee58"))
			draw_circle(Vector2(r * 0.05, -r * 0.2), r * 0.15, Color("ffee58"))
			draw_line(Vector2(r * 0.7, r * 0.5), Vector2(r * 1.35, -r * 0.6), Color("6b3f22"), 7.0)
		"mage":  # ひし形＋杖
			_shape([Vector2(0, -r * 1.4), Vector2(r * 0.9, 0), Vector2(0, r), Vector2(-r * 0.9, 0)], c, ENEMY_EDGE)
			draw_circle(Vector2(r * 0.2, -r * 0.2), r * 0.22, Color("fff59d"))
			draw_line(Vector2(r * 1.1, r * 0.8), Vector2(r * 1.1, -r * 0.9), Color("7a5a3a"), 2.5)
			draw_circle(Vector2(r * 1.1, -r * 1.05), r * 0.32, Color("ffb3ff"))


func _box(rect: Rect2, fill: Color, edge: Color) -> void:
	draw_rect(rect.grow(1.5), edge)
	draw_rect(rect, fill)


func _shape(points: Array, fill: Color, edge: Color) -> void:
	var p := PackedVector2Array(points)
	draw_colored_polygon(p, fill)
	p.append(p[0])
	draw_polyline(p, edge, 2.0)
