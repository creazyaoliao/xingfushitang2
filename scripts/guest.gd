class_name Guest
extends Node2D
## 一个客人。从门口走到座位上坐下，过一会儿再走回门口。
##
## 它只会"沿路径走"这件事：路径由 room 用 A* 算好丢进来。
## 节点原点是脚底，所以在 y-sort 的层里会和桌子正确遮挡。

signal arrived

var path: Array = []
var speed := 62.0
var state := "walk"   # walk | sit
var face := 1.0

var _coat := Color("#8fa9c4")
var _t := 0.0


func setup(coat: Color) -> void:
	_coat = coat
	queue_redraw()


## 换成一条新路径；空路径表示原地不动
func walk_along(points: Array) -> void:
	path.clear()
	for p in points:
		path.append(p)
	state = "walk"
	set_process(not path.is_empty())


func _process(delta: float) -> void:
	_t += delta
	if path.is_empty():
		set_process(false)
		return

	var target: Vector2 = path[0]
	var to := target - position
	var d := to.length()
	var step := speed * delta

	if d <= step or d < 0.5:
		position = target
		path.pop_front()
		if path.is_empty():
			state = "sit"
			set_process(false)
			arrived.emit()
	else:
		position += to / d * step
		if absf(to.x) > 1.0:
			face = -1.0 if to.x < 0.0 else 1.0
	queue_redraw()


func _draw() -> void:
	DrawIso.ground_shadow(self, Vector2(0, 2), 13.0, 6.0, 0.13)

	# 走路时上下颠一下
	var bob := 0.0 if state == "sit" else sin(_t * 9.0) * 1.4
	var x := 0.0

	# 身体（肩圆 + 身子矩形）
	draw_circle(Vector2(x, -23.0 + bob), 8.0, _coat)
	draw_rect(Rect2(x - 8.0, -23.0 + bob, 16.0, 23.0), _coat)

	# 围裙
	draw_rect(Rect2(x - 5.0, -14.0 + bob, 10.0, 14.0), Color(1, 0.98, 0.94, 0.55))

	# 头
	draw_circle(Vector2(x, -34.0 + bob), 8.5, Color("#f4cda6"))

	# 头发
	draw_arc(Vector2(x, -35.0 + bob), 8.5, PI * 1.05, PI * 1.95, 14, Color("#4a3326"), 4.0)

	# 眼睛
	draw_circle(Vector2(x - 3.0, -33.0 + bob), 1.3, Color("#3d2c1d"))
	draw_circle(Vector2(x + 3.0, -33.0 + bob), 1.3, Color("#3d2c1d"))
