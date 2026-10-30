class_name DrawIso
extends RefCounted
## 等距场景里反复要画的几个形状。只收 CanvasItem 和颜色，不持有状态。


## 一圈椭圆点（等距世界里所有的"圆"其实都是椭圆）
static func ellipse_points(c: Vector2, rx: float, ry: float, seg: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in seg:
		var a := TAU * float(i) / float(seg)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, color: Color) -> void:
	if rx <= 0.0 or ry <= 0.0:
		return
	ci.draw_colored_polygon(ellipse_points(c, rx, ry), color)


## 地面投影：所有立着的东西都该有一个，否则画面会飘
static func ground_shadow(ci: CanvasItem, c: Vector2, rx: float, ry: float, alpha: float = 0.13) -> void:
	ellipse(ci, c, rx, ry, Color(0.36, 0.24, 0.14, alpha))


## 等距菱形（地垫、地毯、占地提示都用它）
static func diamond(ci: CanvasItem, c: Vector2, hw: float, hh: float, color: Color) -> void:
	ci.draw_colored_polygon(
		PackedVector2Array([
			c + Vector2(0, -hh),
			c + Vector2(hw, 0),
			c + Vector2(0, hh),
			c + Vector2(-hw, 0),
		]),
		color
	)
