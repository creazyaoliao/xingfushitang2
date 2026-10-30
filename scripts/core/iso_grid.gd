class_name IsoGrid
extends RefCounted
## 等距网格的唯一真相：格子 ⇄ 屏幕。
##
## 房间、家具、以后客人的走位，全部只认这里算出来的坐标。
## 改格子大小、改原点，只改这个文件。

## 地砖尺寸：64 × 32（2:1，标准等距）
const TW := 64.0
const TH := 32.0

## 格子 (0,0) 的屏幕位置 = 地板最上角的顶点
const ORIGIN := Vector2(195.0, 300.0)


## 格子坐标 → 屏幕坐标（可以传小数，格子中心就是 +0.5）
static func to_screen(gx: float, gy: float) -> Vector2:
	return ORIGIN + Vector2((gx - gy) * TW * 0.5, (gx + gy) * TH * 0.5)


## 屏幕坐标 → 格子坐标（小数）
static func to_grid(p: Vector2) -> Vector2:
	var d := p - ORIGIN
	var a := d.x / (TW * 0.5)
	var b := d.y / (TH * 0.5)
	return Vector2((a + b) * 0.5, (b - a) * 0.5)


## 屏幕坐标 → 最近的整数格（格子中心在整数坐标上，所以是四舍五入）
static func snap(p: Vector2) -> Vector2i:
	var g := to_grid(p)
	return Vector2i(roundi(g.x), roundi(g.y))


## 占 N×M 格的家具，它的"落地中心点"。
## 1×1 就是格子中心；2×2 是四格中间的那个点。
static func footprint_center(cell: Vector2i, size: Vector2i) -> Vector2:
	return to_screen(
		float(cell.x) + (float(size.x) - 1.0) * 0.5,
		float(cell.y) + (float(size.y) - 1.0) * 0.5
	)
