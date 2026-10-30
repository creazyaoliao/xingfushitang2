class_name DragController
extends Node2D
## 拖拽摆放：从物品栏拖新桌子，或者把店里已有的桌子挪位置。
##
## 流程：
##   按下   → 判断按的是物品栏还是某张桌子
##   拖动   → IsoGrid.snap() 吸格子，实时判断能不能放（绿/红）
##   松手   → 能放就放，不能放就退回原处
##
## 这个类只做交互；"能不能放"永远问 room.can_place()，不自己复制一份规则。

const FURNITURE_SCENE := preload("res://scenes/furniture/furniture.tscn")

## 房间和物品栏都用动态类型：它们的方法在对方脚本里定义，
## 写死 Node2D 会让 GDScript 在编译期找不到 slot_at / can_place。
var room
var inventory

var _active := false
var _def_id := ""
var _cell := Vector2i.ZERO
var _valid := false
var _ghost: Furniture
var _source: Furniture = null
var _source_cell := Vector2i.ZERO


func _ready() -> void:
	z_index = 100
	set_process_unhandled_input(true)


# ---------------------------------------------------------------- 输入

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press(event.position)
		elif _active:
			_release(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _active:
		_update(event.position)
		get_viewport().set_input_as_handled()


func _press(pos: Vector2) -> void:
	if _active:
		return

	# 1) 点在物品栏：拖一张新的
	var slot_id = inventory.slot_at(pos)
	if slot_id != "":
		_begin(slot_id, null, Vector2i.ZERO, pos)
		return

	# 2) 点在已有的家具上：把它挪走（按碰撞椭圆命中，不是按格子中心）
	var f = room.furniture_at(pos)
	if f != null:
		_begin(f.def_id, f, f.cell, pos)


func _begin(def_id: String, source: Furniture, source_cell: Vector2i, pos: Vector2) -> void:
	_active = true
	_def_id = def_id
	_source = source
	_source_cell = source_cell

	if _source != null:
		# 先从网格上摘下来：这样它自己原来的格子就不算被占用了
		room.detach(_source)
		_source.visible = false

	_ghost = FURNITURE_SCENE.instantiate()
	add_child(_ghost)
	_ghost.modulate.a = 0.65
	_ghost.setup(def_id, IsoGrid.snap(pos))

	_update(pos)


func _update(pos: Vector2) -> void:
	_cell = IsoGrid.snap(pos)
	_valid = room.can_place(_def_id, _cell)
	if is_instance_valid(_ghost):
		_ghost.setup(_def_id, _cell)
	# 拖到物品栏上：提示"松手收回"
	if inventory != null:
		inventory.set_hover(_source != null and inventory.is_over_bar(pos))
	queue_redraw()


func _release(pos: Vector2) -> void:
	# 拖到底部物品栏 = 收回 / 删除
	if _source != null and inventory != null and inventory.is_over_bar(pos):
		room.remove(_source)
		room.save_layout()
		_source = null
		_finish()
		return

	_update(pos)

	if _valid:
		if _source != null:
			room.attach(_source, _cell)
			_source.visible = true
		else:
			room.place(_def_id, _cell)
		room.save_layout()
	elif _source != null:
		# 放不下：退回原位
		room.attach(_source, _source_cell)
		_source.visible = true

	_source = null
	_finish()


func _finish() -> void:
	_active = false
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	if inventory != null:
		inventory.set_hover(false)
	queue_redraw()


# ---------------------------------------------------------------- 调试

## 给 --shot-drag 用：不用真的按鼠标也能进拖拽状态，方便截图验收
func debug_start(def_id: String, pos: Vector2) -> void:
	_begin(def_id, null, Vector2i.ZERO, pos)


## 给 --shot-delete 用：拖着一件家具悬停在物品栏上（红框状态）
func debug_hover_bar(f: Furniture) -> void:
	_begin(f.def_id, f, f.cell, f.position)
	_update(Vector2(195, 790))


# ---------------------------------------------------------------- 画

func _draw() -> void:
	if not _active:
		return

	var c := IsoGrid.footprint_center(_cell, Vector2i.ONE)
	var hw := IsoGrid.TW * 0.5
	var hh := IsoGrid.TH * 0.5
	var fill := Color(0.45, 0.72, 0.42, 0.38) if _valid else Color(0.85, 0.36, 0.28, 0.38)
	var line := Color(0.36, 0.62, 0.33, 0.9) if _valid else Color(0.76, 0.28, 0.2, 0.9)

	DrawIso.diamond(self, c, hw, hh, fill)
	draw_polyline(
		PackedVector2Array([
			c + Vector2(0, -hh),
			c + Vector2(hw, 0),
			c + Vector2(0, hh),
			c + Vector2(-hw, 0),
			c + Vector2(0, -hh),
		]),
		line,
		2.0
	)
