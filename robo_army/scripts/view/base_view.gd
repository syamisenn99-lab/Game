class_name BaseView
extends Node2D
## 工場と砦の見た目。assets/units/ に factory.png / fort.png があればその絵を使う。
## 原点は建物の足元の中央。

const SIZE := 0.53  ## 建物の表示倍率
const FACTORY_WINDOW := Color("ffd76a")

var is_fort := false
var damage_rate := 0.0  ## 0 = 無傷、1 = 壊滅寸前
var collapse := 0.0  ## 0 = 立っている、1 = くずれ落ちた
var _shake := 0.0
var _sprite: Sprite2D
var _home: Vector2


func setup(fort: bool, at: Vector2) -> void:
	is_fort = fort
	_home = at
	var path := UnitArt.ART_DIR + ("fort.png" if fort else "factory.png")
	if ResourceLoader.exists(path):
		_sprite = Sprite2D.new()
		_sprite.texture = load(path)
		var size := 440.0 / _sprite.texture.get_height()
		_sprite.scale = Vector2(size, size)
		_sprite.position.y = -220.0
		add_child(_sprite)
	reset()


func reset() -> void:
	damage_rate = 0.0
	collapse = 0.0
	_shake = 0.0
	refresh(0.0, 0.0)
	queue_redraw()


func hit() -> void:
	_shake = 1.0


func refresh(delta: float, new_damage: float) -> void:
	_shake = maxf(_shake - delta * 5.0, 0.0)
	var amount := _shake * 2.5 + (6.0 if collapse > 0.0 and collapse < 1.0 else 0.0)
	position = _home + Vector2(randf_range(-amount, amount), 0.0)
	scale = Vector2(SIZE, SIZE * (1.0 - collapse * 0.85))
	modulate = Color.WHITE.lerp(Color(0.35, 0.3, 0.3), collapse)
	# ひびは10%きざみで増えるので、変わったときだけ描き直す
	if int(new_damage * 10.0) != int(damage_rate * 10.0):
		queue_redraw()
	damage_rate = new_damage


func _draw() -> void:
	if _sprite == null:
		if is_fort:
			_draw_fort()
		else:
			_draw_factory()
	var cracks := int(damage_rate * 10.0)
	for i in cracks:
		var x := -40.0 + fmod(i * 37.0, 85.0)
		var y := -60.0 - fmod(i * 97.0, 280.0)
		draw_polyline(PackedVector2Array([Vector2(x, y), Vector2(x + 9, y + 16), Vector2(x - 4, y + 28), Vector2(x + 7, y + 46)]), Color(0.03, 0.02, 0.04, 0.9), 3.0)


func _draw_factory() -> void:
	var wall := Color("2f5f8f")
	var edge := Color("9fd8ff")
	for x in [-42.0, -12.0]:
		draw_rect(Rect2(x, -440, 20, 140), Color("48708f"))
		draw_rect(Rect2(x, -440, 20, 12), Color("ff9d5c"))
	draw_rect(Rect2(-58, -340, 110, 340), wall)
	# のこぎり屋根
	for i in 3:
		var x := -58.0 + i * 36.6
		draw_colored_polygon(PackedVector2Array([Vector2(x, -340), Vector2(x, -372), Vector2(x + 36.6, -340)]), Color("3f7bb5"))
	draw_rect(Rect2(-58, -340, 110, 340), edge, false, 3.0)
	for y in [-310.0, -260.0]:
		for x in [-44.0, -12.0, 20.0]:
			draw_rect(Rect2(x, y, 20, 26), FACTORY_WINDOW)
	# ロボが出てくる搬出口
	draw_rect(Rect2(4, -200, 48, 180), Color("0c1a28"))
	for i in 5:
		draw_line(Vector2(6, -190 + i * 38), Vector2(50, -190 + i * 38), Color("e8c02e"), 4.0)


func _draw_fort() -> void:
	var wall := Color("4a2440")
	var edge := Color("ff6d7a")
	draw_colored_polygon(PackedVector2Array([Vector2(5, -340), Vector2(32, -450), Vector2(59, -340)]), Color("7a1f3a"))
	draw_colored_polygon(PackedVector2Array([Vector2(-58, -320), Vector2(-33, -410), Vector2(-8, -320)]), Color("7a1f3a"))
	draw_rect(Rect2(-54, -330, 112, 330), wall)
	for i in 4:
		draw_rect(Rect2(-54 + i * 30, -350, 20, 24), wall)
	draw_rect(Rect2(-54, -326, 112, 326), edge, false, 3.0)
	for x in [-30.0, 18.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(x - 11, -270), Vector2(x + 15, -258), Vector2(x + 2, -240)]), Color("ffcf3f"))
	draw_rect(Rect2(-54, -200, 48, 180), Color("14060f"))
	for i in 4:
		draw_line(Vector2(-48 + i * 12, -198), Vector2(-48 + i * 12, -22), Color("8d4a5f"), 3.0)
