class_name FactoryArt
extends RefCounted
## 工場の設備と素材の絵。assets/factory/ に「種類の名前.png」があればその絵を、
## なければ単純な図形を描く。設備の絵は右向きで用意する。

const ART_DIR := "res://assets/factory/"
const ITEM_COLORS := {
	"iron": Color("b9835a"),
	"magic": Color("c06bff"),
	"plate": Color("d8e4ee"),
	"core": Color("ff7ad9"),
}

static var _textures := {}


static func release() -> void:
	_textures.clear()


static func _texture(id: String) -> Texture2D:
	if not _textures.has(id):
		var path := ART_DIR + id + ".png"
		_textures[id] = load(path) if ResourceLoader.exists(path) else null
	return _textures[id]


## 素材。鉄=茶色の丸、魔石=紫のひし形、鉄板=白い四角、魔力核=桃色の六角。
static func draw_item(on: CanvasItem, item: String, at: Vector2, r: float) -> void:
	var t := _texture(item)
	if t != null:
		on.draw_texture_rect(t, Rect2(at - Vector2(r, r) * 1.2, Vector2(r, r) * 2.4), false)
		return
	var c: Color = ITEM_COLORS[item]
	var edge := Color(0.05, 0.06, 0.1)
	match item:
		"iron":
			on.draw_circle(at, r, edge)
			on.draw_circle(at, r - 1.5, c)
		"magic":
			on.draw_colored_polygon(_ring(at, r * 1.25, 4, 0.0), edge)
			on.draw_colored_polygon(_ring(at, r * 1.25 - 2.0, 4, 0.0), c)
		"plate":
			on.draw_rect(Rect2(at - Vector2(r, r * 0.75), Vector2(r * 2, r * 1.5)), edge)
			on.draw_rect(Rect2(at - Vector2(r - 1.5, r * 0.75 - 1.5), Vector2(r * 2 - 3, r * 1.5 - 3)), c)
		"core":
			on.draw_colored_polygon(_ring(at, r * 1.15, 6, 0.0), edge)
			on.draw_colored_polygon(_ring(at, r * 1.15 - 1.8, 6, 0.0), c)
			on.draw_circle(at, r * 0.35, Color.WHITE)


## 設備の本体。center はマスの中央、size はマスの大きさ。
static func draw_building(on: CanvasItem, kind: String, dir: int, ore: String, center: Vector2, size: float, alpha := 1.0) -> void:
	var angle := dir * PI * 0.5
	var h := size * 0.5
	var t := _texture(kind)
	on.draw_set_transform(center, 0.0 if Balance.RECIPES.has(kind) else angle)
	if t != null:
		on.draw_texture_rect(t, Rect2(-h, -h, size, size), false, Color(1, 1, 1, alpha))
	elif kind == Building.CONVEYOR:
		on.draw_rect(Rect2(-h, -h * 0.72, size, h * 1.44), Color(0.23, 0.27, 0.36, alpha))
		on.draw_line(Vector2(-h, -h * 0.72), Vector2(h, -h * 0.72), Color(0.5, 0.57, 0.7, alpha), 2.0)
		on.draw_line(Vector2(-h, h * 0.72), Vector2(h, h * 0.72), Color(0.5, 0.57, 0.7, alpha), 2.0)
	elif kind == Building.MINER:
		_body(on, h, Color(0.86, 0.6, 0.2, alpha))
		_arrow(on, h, alpha)
		on.draw_circle(Vector2(-h * 0.15, 0), h * 0.5, Color(0.2, 0.15, 0.1, alpha))
		if ore != "":
			draw_set_item(on, ore, center, angle, h)
	elif kind == Building.PROCESSOR:
		_body(on, h, Color(0.25, 0.62, 0.55, alpha))
		_arrow(on, h, alpha)
		on.draw_rect(Rect2(-h * 0.62, -h * 0.4, h * 0.95, h * 0.8), Color(0.07, 0.2, 0.19, alpha))
	else:
		var c: Color = UnitArt.COLORS[kind]
		_body(on, h, Color(c.r * 0.45, c.g * 0.45, c.b * 0.5, alpha))
		on.draw_rect(Rect2(-h * 0.86, -h * 0.86, h * 1.72, h * 1.72), Color(c, alpha), false, 2.5)
	on.draw_set_transform(Vector2.ZERO)


static func draw_set_item(on: CanvasItem, ore: String, center: Vector2, angle: float, h: float) -> void:
	on.draw_set_transform(center + Vector2(-h * 0.15, 0).rotated(angle))
	draw_item(on, ore, Vector2.ZERO, h * 0.3)
	on.draw_set_transform(center, angle)


static func _body(on: CanvasItem, h: float, color: Color) -> void:
	on.draw_rect(Rect2(-h * 0.92, -h * 0.92, h * 1.84, h * 1.84), Color(0.05, 0.06, 0.1, color.a))
	on.draw_rect(Rect2(-h * 0.84, -h * 0.84, h * 1.68, h * 1.68), color)


## 出口の向き
static func _arrow(on: CanvasItem, h: float, alpha: float) -> void:
	on.draw_colored_polygon(PackedVector2Array([Vector2(h * 0.5, -h * 0.42), Vector2(h * 0.98, 0), Vector2(h * 0.5, h * 0.42)]), Color(1, 1, 1, alpha))


static func _ring(at: Vector2, r: float, sides: int, turn: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in sides:
		p.append(at + Vector2.from_angle(turn + TAU * i / sides) * r)
	return p
