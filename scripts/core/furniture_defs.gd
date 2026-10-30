class_name FurnitureDefs
extends RefCounted
## 家具数据表。
##
## 一个家具 = 一条数据 + 一个通用组件（scenes/furniture/furniture.tscn）。
## 想加新桌子：**只在这里加一条**，不用写新脚本、不用做新场景。
##
## 字段说明：
##   size      占几格（Vector2i），现在桌子都是 1×1
##   top       桌面椭圆半径（等距世界里"圆桌"就是椭圆）
##   height    桌面离地高度
##   seats     画几把椅子（0 表示没有）
##   colors    全部颜色，改配色只改这里

const DEFS := {
	"table_wood": {
		"name": "原木圆桌",
		"kind": "table",
		"size": Vector2i(1, 1),
		"shape": "round",
		"top": Vector2(38.0, 19.0),
		"height": 32.0,
		"seats": 2,
		"colors": {
			"top": "#f7ead4",
			"rim": "#c89a6b",
			"edge": "#a87a4e",
			"leg": "#a87a4e",
			"seat": "#e6c8a0",
			"seat_dark": "#c9a577",
		},
	},
	"table_coral": {
		"name": "珊瑚圆桌",
		"kind": "table",
		"size": Vector2i(1, 1),
		"shape": "round",
		"top": Vector2(38.0, 19.0),
		"height": 32.0,
		"seats": 2,
		"colors": {
			"top": "#fbded2",
			"rim": "#d98b6a",
			"edge": "#b96a4c",
			"leg": "#a87a4e",
			"seat": "#f0cdb9",
			"seat_dark": "#d3a38c",
		},
	},
	"table_mint": {
		"name": "薄荷方桌",
		"kind": "table",
		"size": Vector2i(1, 1),
		"shape": "round",
		"top": Vector2(38.0, 19.0),
		"height": 32.0,
		"seats": 2,
		"colors": {
			"top": "#e7f0dd",
			"rim": "#8fae7a",
			"edge": "#6f8f5c",
			"leg": "#8a7a5e",
			"seat": "#d9e6c9",
			"seat_dark": "#b8cba5",
		},
	},
}


static func get_def(id: String) -> Dictionary:
	return DEFS.get(id, DEFS["table_wood"])


## 椅子尺寸：画和碰撞共用，改一处别漏一处
const SEAT_RX := 12.0
const SEAT_RY := 6.0
const SEAT_GAP := 9.0


## 椅子相对桌子中心的水平偏移
static func seat_offset(def: Dictionary) -> float:
	var top: Vector2 = def.get("top", Vector2(38.0, 19.0))
	return top.x + SEAT_GAP


## 碰撞椭圆：桌子和左右两把椅子一起框进去（座位也算碰撞）
static func collide_of(def: Dictionary) -> Vector2:
	var top: Vector2 = def.get("top", Vector2(38.0, 19.0))
	var seats := int(def.get("seats", 0))
	var hx := top.x + 6.0
	var hy := top.y + 8.0
	if seats >= 2:
		hx = maxf(hx, top.x + SEAT_GAP + SEAT_RX)
		hy = maxf(hy, top.y + SEAT_RY + 4.0)
	return Vector2(hx, hy)


static func all_ids() -> Array:
	return DEFS.keys()

