class_name Furniture
extends Node2D
## 一件家具。场景 = scenes/furniture/furniture.tscn，根节点挂这个脚本。
##
## 它只认两件事：
##   1. def（来自 FurnitureDefs 的一条数据）
##   2. cell（在 IsoGrid 上的整数坐标）
##
## 节点原点是"落地中心点"，所以配合父节点的 y_sort_enabled，
## 靠 y 坐标自动决定谁画在前面 —— 人和桌子谁挡谁不用手写。

var def_id: String = ""
var def: Dictionary = {}
var cell: Vector2i = Vector2i.ZERO


## 放到某个格子上。位置由 IsoGrid 算，不接受手写屏幕坐标。
func setup(p_def_id: String, at: Vector2i) -> void:
	def_id = p_def_id
	def = FurnitureDefs.get_def(def_id)
	cell = at
	var size: Vector2i = def.get("size", Vector2i.ONE)
	position = IsoGrid.footprint_center(cell, size)
	queue_redraw()


func _draw() -> void:
	var c: Dictionary = def.get("colors", {})
	var top: Vector2 = def.get("top", Vector2(38.0, 19.0))
	var h: float = def.get("height", 32.0)
	var seats: int = int(def.get("seats", 0))
	var rx := top.x
	var ry := top.y

	# 落地影子：整件家具的"重量"
	DrawIso.ground_shadow(self, Vector2(0, 2), rx + 12.0, ry + 6.0, 0.15)

	# 4 人桌才有后排（现在都是 2 人桌，先留着）
	if seats >= 4:
		_draw_seat(Vector2(0, -ry * 0.95), c)

	# 左右两把椅子：先画，桌面会稍微压住它们
	var seat_dx: float = FurnitureDefs.seat_offset(def)
	if seats >= 2:
		_draw_seat(Vector2(-seat_dx, 3.0), c)
		_draw_seat(Vector2(seat_dx, 3.0), c)

	# 四条桌腿
	var leg := Color(c.get("leg", "#a87a4e"))
	for o in [
		Vector2(-rx * 0.55, -ry * 0.35),
		Vector2(rx * 0.55, -ry * 0.35),
		Vector2(-rx * 0.55, ry * 0.35),
		Vector2(rx * 0.55, ry * 0.35),
	]:
		draw_line(o, o + Vector2(0, -(h - 6.0)), leg, 3.0)

	# 桌面 = 一个扁圆柱：底圈 + 侧面 + 台面
	var edge := Color(c.get("edge", "#a87a4e"))
	DrawIso.ellipse(self, Vector2(0, -h + 9.0), rx, ry, edge)
	draw_rect(Rect2(-rx * 0.88, -h, rx * 1.76, 9.0), edge)
	DrawIso.ellipse(self, Vector2(0, -h), rx, ry, Color(c.get("rim", "#c89a6b")))
	DrawIso.ellipse(self, Vector2(0, -h - 2.0), rx - 5.0, ry - 2.5, Color(c.get("top", "#f7ead4")))

	_draw_centerpiece(Vector2(0, -h - 4.0), c)

	# 4 人桌的前排
	if seats >= 4:
		_draw_seat(Vector2(0, ry * 1.15), c)


## 一把小凳子
func _draw_seat(p: Vector2, c: Dictionary) -> void:
	var leg := Color(c.get("leg", "#a87a4e"))
	DrawIso.ground_shadow(self, p + Vector2(0, 1.5), 10.5, 5.0, 0.10)
	draw_line(p + Vector2(-5, 0), p + Vector2(-5, -12), leg, 2.0)
	draw_line(p + Vector2(5, 0), p + Vector2(5, -12), leg, 2.0)
	DrawIso.ellipse(self, p + Vector2(0, -12), 10.5, 5.0, Color(c.get("seat_dark", "#c9a577")))
	DrawIso.ellipse(self, p + Vector2(0, -14), 10.5, 5.0, Color(c.get("seat", "#e6c8a0")))


## 桌面上的一小瓶花：让空桌子看起来"有人气"
func _draw_centerpiece(p: Vector2, _c: Dictionary) -> void:
	DrawIso.ground_shadow(self, p, 6.0, 3.0, 0.08)
	draw_rect(Rect2(p.x - 3.0, p.y - 9.0, 6.0, 9.0), Color("#d9a094"))
	draw_circle(p + Vector2(0, -12), 3.0, Color("#e8a598"))
	draw_circle(p + Vector2(-4.5, -10), 2.2, Color("#f0c26b"))
	draw_circle(p + Vector2(4.5, -10), 2.2, Color("#9bb08a"))
