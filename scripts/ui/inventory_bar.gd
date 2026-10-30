class_name InventoryBar
extends Node2D
## 假的物品栏：底部三个格子，点一下就能拖一张桌子出来。
##
## 现在只是原型按钮，以后会换成真正的家具仓库（带数量、翻页、分类）。

const SLOTS: Array[String] = ["table_wood", "table_coral", "table_mint"]

const SCREEN_W := 390.0
const BAR := Rect2(12, 758, 366, 74)
const SLOT_W := 100.0
const SLOT_H := 52.0
const SLOT_GAP := 9.0

var _panel: StyleBoxFlat
var _slot_box: StyleBoxFlat
var _hover_box: StyleBoxFlat
var _hover := false


func _ready() -> void:
	_panel = StyleBoxFlat.new()
	_panel.bg_color = Color("#fffdf7")
	_panel.set_corner_radius_all(18)
	_panel.border_width_bottom = 2
	_panel.border_color = Color("#eadbc6")
	_panel.shadow_color = Color(0.36, 0.24, 0.14, 0.16)
	_panel.shadow_size = 12
	_panel.shadow_offset = Vector2(0, 4)

	_slot_box = StyleBoxFlat.new()
	_slot_box.bg_color = Color("#f7ead4")
	_slot_box.set_corner_radius_all(12)
	_slot_box.border_width_bottom = 2
	_slot_box.border_color = Color("#e4cfae")

	# 拖着家具悬停在物品栏上时的高亮：红框 = 松手就收回
	_hover_box = StyleBoxFlat.new()
	_hover_box.bg_color = Color(0.85, 0.36, 0.28, 0.12)
	_hover_box.set_corner_radius_all(18)
	_hover_box.set_border_width_all(3)
	_hover_box.border_color = Color("#c9583f")


## 这个点是不是在物品栏上（拖拽松手时判断"要不要收回"）
func is_over_bar(p: Vector2) -> bool:
	return BAR.has_point(p)


func set_hover(on: bool) -> void:
	if _hover == on:
		return
	_hover = on
	queue_redraw()


func slot_rect(i: int) -> Rect2:
	var total := SLOTS.size() * SLOT_W + (SLOTS.size() - 1) * SLOT_GAP
	var x0 := (SCREEN_W - total) * 0.5
	return Rect2(x0 + i * (SLOT_W + SLOT_GAP), BAR.position.y + 11.0, SLOT_W, SLOT_H)


## 点在哪个格子上；不在格子里返回空串
func slot_at(p: Vector2) -> String:
	for i in SLOTS.size():
		if slot_rect(i).has_point(p):
			return SLOTS[i]
	return ""


func _draw() -> void:
	draw_style_box(_panel, BAR)

	for i in SLOTS.size():
		var r := slot_rect(i)
		draw_style_box(_slot_box, r)
		var def := FurnitureDefs.get_def(SLOTS[i])
		_draw_icon(r.get_center() + Vector2(0, 6), def)

	if _hover:
		draw_style_box(_hover_box, BAR)


## 格子里的小桌子图标（俯视 + 四条腿，够看就行）
func _draw_icon(c: Vector2, def: Dictionary) -> void:
	var top: Vector2 = def.get("top", Vector2(38.0, 19.0))
	var colors: Dictionary = def.get("colors", {})
	var k := 0.5  # 图标缩放

	DrawIso.ground_shadow(self, c + Vector2(0, 3), top.x * k + 4.0, top.y * k + 2.0, 0.10)

	var leg := Color(colors.get("leg", "#a87a4e"))
	for o in [
		Vector2(-top.x * 0.55, -top.y * 0.35),
		Vector2(top.x * 0.55, -top.y * 0.35),
		Vector2(-top.x * 0.55, top.y * 0.35),
		Vector2(top.x * 0.55, top.y * 0.35),
	]:
		draw_line(c + o * k, c + o * k + Vector2(0, -9.0), leg, 2.0)

	var h := 12.0
	DrawIso.ellipse(self, c + Vector2(0, -h + 4.0), top.x * k, top.y * k, Color(colors.get("edge", "#a87a4e")))
	draw_rect(Rect2(c.x - top.x * k * 0.88, c.y - h, top.x * k * 1.76, 4.0), Color(colors.get("edge", "#a87a4e")))
	DrawIso.ellipse(self, c + Vector2(0, -h), top.x * k, top.y * k, Color(colors.get("rim", "#c89a6b")))
	DrawIso.ellipse(self, c + Vector2(0, -h - 1.0), top.x * k - 2.5, top.y * k - 1.2, Color(colors.get("top", "#f7ead4")))
