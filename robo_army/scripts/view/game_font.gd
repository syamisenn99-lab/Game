class_name GameFont
extends RefCounted
## 画面で使う日本語の文字。どのパソコンでも同じ字で表示されるよう、同梱したものを使う。

static var _font: FontFile


static func get_font() -> Font:
	if _font == null:
		_font = load("res://assets/fonts/m-plus-rounded-1c-japanese-700-normal.woff2")
		var latin: Font = load("res://assets/fonts/m-plus-rounded-1c-latin-700-normal.woff2")
		_font.fallbacks = [latin]
	return _font


## ゲーム終了時に片付ける
static func release() -> void:
	_font = null
