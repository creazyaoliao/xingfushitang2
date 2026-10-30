extends Node2D
## 店面外壳：墙 + 地板 + 门、家具层、客人、存档。
##
## 家具层开了 y_sort_enabled：桌子、椅子、客人都往这一层塞，
## 谁在前谁在后由节点 y 坐标自动决定，不用手写层级。
##
## 对外接口：
##   place / move_to / remove / attach / detach   摆家具
##   can_place(def_id, cell)                      能不能放（椭圆碰撞）
##   furniture_at(屏幕坐标)                        点到了哪件家具
##   find_path(from, to)                           A* 寻路（碰撞椭圆算障碍）
##   save_layout() / load_layout()                 布局存成 user://layout.json

const FURNITURE_SCENE := preload("res://scenes/furniture/furniture.tscn")
const GUEST_SCENE := preload("res://scenes/guest.tscn")
const INVENTORY_SCRIPT := preload("res://scripts/ui/inventory_bar.gd")
const DRAG_SCRIPT := preload("res://scripts/drag.gd")

const SCREEN := Vector2(390, 844)
const WALL_TOP := 0.0
const FLOOR_TOP := 300.0  # 必须和 IsoGrid.ORIGIN.y 一致
const TW := IsoGrid.TW
const TH := IsoGrid.TH

const DOOR_POS := Vector2(195, 310)
const SAVE_PATH := "user://layout.json"

## 第一次开店的布局（没有存档时用）
const LAYOUT := [
	{"id": "table_wood", "cell": Vector2i(5, 9)},
	{"id": "table_coral", "cell": Vector2i(7, 7)},
	{"id": "table_mint", "cell": Vector2i(9, 5)},
	{"id": "table_coral", "cell": Vector2i(10, 14)},
	{"id": "table_mint", "cell": Vector2i(12, 12)},
	{"id": "table_wood", "cell": Vector2i(14, 10)},
]

const GUEST_COATS := ["#8fa9c4", "#c98f8f", "#9bb08a", "#c4a06a", "#a48fb0", "#7fa8a2"]

const C_BG := Color("#efe2cd")
const C_WALL := Color("#fdf3e2")
const C_WALL_DOT := Color("#f2e0c4")
const C_TRIM := Color("#e3cbaa")
const C_BASEBOARD := Color("#f2e1c6")
const C_FLOOR_A := Color("#f8e9cf")
const C_FLOOR_B := Color("#f1ddbd")
const C_FLOOR_EDGE := Color("#e4caa3")
const C_DOOR_FRAME := Color("#b04e36")
const C_DOOR := Color("#d2684a")
const C_DOOR_PANEL := Color("#df8064")
const C_GLASS := Color("#cfe3dd")
const C_MAT := Color("#f6dccb")
const C_MAT_EDGE := Color("#e2b6a0")
const C_HANDLE := Color("#e8b356")

var furniture_layer: Node2D
var inventory
var drag

## 场上所有家具（渲染顺序由 y_sort 管，这里只管数据）
var _furniture: Array[Furniture] = []
## 场上的客人
var _guests: Array = []
## 被占的座位：key → guest
var _seats: Dictionary = {}
var _spawn_t := 1.2
var _running := false
var _persist := true


func _ready() -> void:
	furniture_layer = Node2D.new()
	furniture_layer.name = "Actors"
	furniture_layer.y_sort_enabled = true
	add_child(furniture_layer)

	var args := OS.get_cmdline_user_args()
	_persist = not args.has("--selftest")

	var loaded := false
	if _persist:
		loaded = load_layout()
	if not loaded:
		for item in LAYOUT:
			place(item["id"], item["cell"])

	inventory = INVENTORY_SCRIPT.new()
	inventory.name = "InventoryBar"
	inventory.z_index = 110
	add_child(inventory)

	drag = DRAG_SCRIPT.new()
	drag.name = "Drag"
	drag.room = self
	drag.inventory = inventory
	add_child(drag)

	_running = true

	if args.has("--shot-guests"):
		_take_shot_with_guests()
	elif args.has("--shot") or args.has("--shot-drag") or args.has("--shot-delete"):
		_take_shot()
	elif args.has("--selftest"):
		_self_test()


func _process(delta: float) -> void:
	if not _running:
		return
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = randf_range(3.2, 5.5)
		_spawn_guest()


# ---------------------------------------------------------------- 家具接口

func place(def_id: String, cell: Vector2i) -> Furniture:
	if not can_place(def_id, cell):
		push_warning("放不下：%s @ %s" % [def_id, cell])
		return null
	var f: Furniture = FURNITURE_SCENE.instantiate()
	furniture_layer.add_child(f)
	attach(f, cell)
	return f


func attach(f: Furniture, cell: Vector2i) -> void:
	f.setup(f.def_id, cell)
	if not _furniture.has(f):
		_furniture.append(f)


func detach(f: Furniture) -> void:
	_furniture.erase(f)


func move_to(f: Furniture, cell: Vector2i) -> bool:
	if not is_instance_valid(f):
		return false
	detach(f)
	if not can_place(f.def_id, cell):
		attach(f, f.cell)
		return false
	attach(f, cell)
	return true


func remove(f: Furniture) -> void:
	if not is_instance_valid(f):
		return
	detach(f)
	f.queue_free()


func furniture_at_cell(cell: Vector2i) -> Furniture:
	for f in _furniture:
		if is_instance_valid(f) and f.cell == cell:
			return f
	return null


func furniture_at(pos: Vector2) -> Furniture:
	var best: Furniture = null
	var best_d := INF
	for f in _furniture:
		if not is_instance_valid(f):
			continue
		var r := FurnitureDefs.collide_of(f.def)
		var d := Vector2((pos.x - f.position.x) / r.x, (pos.y - f.position.y) / r.y).length()
		if d <= 1.0 and d < best_d:
			best_d = d
			best = f
	return best


## 能不能放：地板范围 + 不和别的家具的碰撞椭圆重叠
func can_place(def_id: String, cell: Vector2i, ignore: Furniture = null) -> bool:
	var def := FurnitureDefs.get_def(def_id)
	var size: Vector2i = def.get("size", Vector2i.ONE)
	var center := IsoGrid.footprint_center(cell, size)
	var me := FurnitureDefs.collide_of(def)

	if center.x < 42.0 or center.x > 348.0 or center.y < 332.0 or center.y > 736.0:
		return false

	for f in _furniture:
		if not is_instance_valid(f) or f == ignore:
			continue
		var other := FurnitureDefs.collide_of(f.def)
		var dx := (center.x - f.position.x) / (me.x + other.x)
		var dy := (center.y - f.position.y) / (me.y + other.y)
		if dx * dx + dy * dy < 1.0:
			return false
	return true


func pick_cell(screen_pos: Vector2) -> Vector2i:
	return IsoGrid.snap(screen_pos)


# ---------------------------------------------------------------- 座位

## 一张桌子有两个座位：左、右
func seat_world_positions(f: Furniture) -> Array:
	var out: Array = []
	if int(f.def.get("seats", 0)) < 2:
		return out
	var dx: float = FurnitureDefs.seat_offset(f.def)
	out.append(f.position + Vector2(-dx, 3.0))
	out.append(f.position + Vector2(dx, 3.0))
	return out


func _free_seat() -> Dictionary:
	var candidates: Array = []
	for f in _furniture:
		if not is_instance_valid(f):
			continue
		var dx: float = FurnitureDefs.seat_offset(f.def)
		for side in [-1, 1]:
			var key := "%d,%d:%d" % [f.cell.x, f.cell.y, side]
			if _seats.has(key):
				continue
			candidates.append({
				"key": key,
				"pos": f.position + Vector2(dx * side, 3.0),
			})
	if candidates.is_empty():
		return {}
	return candidates[randi() % candidates.size()]


# ---------------------------------------------------------------- 客人

func _spawn_guest() -> void:
	if _guests.size() >= 6:
		return
	var seat := _free_seat()
	if seat.is_empty():
		return
	var path := find_path(DOOR_POS, seat["pos"])
	if path.is_empty():
		return

	var g = GUEST_SCENE.instantiate()
	furniture_layer.add_child(g)
	g.position = DOOR_POS
	g.setup(Color(GUEST_COATS[randi() % GUEST_COATS.size()]))
	g.set_meta("seat_key", seat["key"])
	g.set_meta("leaving", false)
	g.arrived.connect(_on_guest_arrived.bind(g))
	g.walk_along(path)

	_guests.append(g)
	_seats[seat["key"]] = g


func _on_guest_arrived(g) -> void:
	if not is_instance_valid(g):
		return

	if g.get_meta("leaving", false):
		_seats.erase(g.get_meta("seat_key", ""))
		_guests.erase(g)
		g.queue_free()
		return

	await get_tree().create_timer(randf_range(5.0, 9.0)).timeout
	if not is_instance_valid(g):
		return
	g.set_meta("leaving", true)
	g.walk_along(find_path(g.position, DOOR_POS))


# ---------------------------------------------------------------- 寻路

## A*：格子图上的四邻搜索，障碍 = 家具碰撞椭圆（外扩一点当人身宽）
func find_path(from_world: Vector2, to_world: Vector2) -> Array:
	var goal = _nearest_walkable(IsoGrid.snap(to_world))
	var start := IsoGrid.snap(from_world)
	if goal == null:
		return []

	var open: Array = [start]
	var came: Dictionary = {}
	var cost: Dictionary = {start: 0.0}
	var score: Dictionary = {start: _heuristic(start, goal)}
	var closed: Dictionary = {}
	var guard := 0

	while not open.is_empty() and guard < 3000:
		guard += 1
		var bi := 0
		for i in open.size():
			if score.get(open[i], 1.0e9) < score.get(open[bi], 1.0e9):
				bi = i
		var cur: Vector2i = open[bi]
		open.remove_at(bi)

		if cur == goal:
			var cells: Array = [cur]
			while came.has(cur):
				cur = came[cur]
				cells.push_front(cur)
			return _cells_to_world(cells, to_world)

		closed[cur] = true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = cur + d
			if closed.has(nb) or not _walkable_cell(nb):
				continue
			var t: float = cost[cur] + 1.0
			if not cost.has(nb) or t < cost[nb]:
				came[nb] = cur
				cost[nb] = t
				score[nb] = t + _heuristic(nb, goal)
				if not open.has(nb):
					open.append(nb)
	return []


func _walkable_cell(cell: Vector2i) -> bool:
	var c := IsoGrid.to_screen(cell.x, cell.y)
	if c.x < 16.0 or c.x > 374.0 or c.y < 306.0 or c.y > 830.0:
		return false
	for f in _furniture:
		if not is_instance_valid(f):
			continue
		var r := FurnitureDefs.collide_of(f.def) + Vector2(6.0, 4.0)
		var dx := (c.x - f.position.x) / r.x
		var dy := (c.y - f.position.y) / r.y
		if dx * dx + dy * dy < 1.0:
			return false
	return true


func _nearest_walkable(cell: Vector2i):
	for r in range(0, 4):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var n := cell + Vector2i(dx, dy)
				if _walkable_cell(n):
					return n
	return null


func _heuristic(a: Vector2i, b: Vector2i) -> float:
	return absf(float(a.x - b.x)) + absf(float(a.y - b.y))


## 格子路径 → 世界坐标路径；最后一点用真实目标（座位）收尾
func _cells_to_world(cells: Array, final_pos: Vector2) -> Array:
	var pts: Array = []
	for cell in cells:
		pts.append(IsoGrid.to_screen(cell.x, cell.y))
	# 去掉共线的中间点，走位更顺
	var out: Array = []
	for i in pts.size():
		if i == 0 or i == pts.size() - 1:
			out.append(pts[i])
			continue
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var c: Vector2 = pts[i + 1]
		if absf((b - a).cross(c - b)) > 0.01:
			out.append(b)
	out.append(final_pos)
	return out


# ---------------------------------------------------------------- 存档

func save_layout() -> void:
	if not _persist:
		return
	var arr: Array = []
	for f in _furniture:
		if is_instance_valid(f):
			arr.append({"id": f.def_id, "cell": [f.cell.x, f.cell.y]})
	var fp := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if fp == null:
		push_warning("存档写不了：%s" % SAVE_PATH)
		return
	fp.store_string(JSON.stringify({"version": 1, "furniture": arr}, "\t"))
	fp.close()


func load_layout() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var fp := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if fp == null:
		return false
	var txt := fp.get_as_text()
	fp.close()
	var data = JSON.parse_string(txt)
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var arr = data.get("furniture", [])
	if typeof(arr) != TYPE_ARRAY:
		return false
	for item in arr:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var cell = item.get("cell", [])
		if typeof(cell) != TYPE_ARRAY or cell.size() < 2:
			continue
		place(str(item.get("id", "")), Vector2i(int(cell[0]), int(cell[1])))
	return true


# ---------------------------------------------------------------- 自测

func _self_test() -> void:
	await get_tree().process_frame
	var n0 := furniture_layer.get_child_count()
	var slot: Vector2 = inventory.slot_rect(0).get_center()
	var empty := Vector2(150, 600)
	var occupied := IsoGrid.to_screen(7, 7)
	var bar := Vector2(195, 790)

	_send_mouse(slot, true)
	await get_tree().process_frame
	print("[1] 按下物品栏 → dragging=", drag._active)

	_send_motion(empty)
	await get_tree().process_frame
	print("[2] 移到空地 → cell=", drag._cell, " valid=", drag._valid)

	_send_mouse(empty, false)
	await get_tree().process_frame
	print("[3] 松手 → 家具数 ", n0, " -> ", furniture_layer.get_child_count())

	var placed: Vector2i = drag._cell
	var placed_pos := IsoGrid.to_screen(placed.x, placed.y)
	_send_mouse(placed_pos, true)
	await get_tree().process_frame
	_send_motion(occupied)
	await get_tree().process_frame
	print("[4] 拖到别的桌子上 → valid=", drag._valid, "（应为 false）")
	_send_mouse(occupied, false)
	await get_tree().process_frame
	print("[5] 松手后家具数 = ", furniture_layer.get_child_count(), "（应保持 ", n0 + 1, "）")

	_send_mouse(placed_pos, true)
	await get_tree().process_frame
	_send_motion(bar)
	await get_tree().process_frame
	print("[6] 悬停在物品栏 → hover=", inventory._hover, "（应为 true）")
	_send_mouse(bar, false)
	await get_tree().process_frame
	print("[7] 松手删除 → 家具数 = ", furniture_layer.get_child_count(), "（应回到 ", n0, "）")

	# 寻路：从门口能不能走到第一张桌子的座位
	var t: Furniture = _furniture[0]
	var seat: Vector2 = seat_world_positions(t)[0]
	var path := find_path(DOOR_POS, seat)
	print("[8] 门口 → 座位 路径点数 = ", path.size(), "（应 > 1）")
	print("[9] 座位是否被碰撞挡住（应为 false）: ", _walkable_cell(IsoGrid.snap(seat)))

	get_tree().quit()


func _send_mouse(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	Input.parse_input_event(ev)


func _send_motion(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	Input.parse_input_event(ev)


# ---------------------------------------------------------------- 截图

func _take_shot() -> void:
	var args := OS.get_cmdline_user_args()
	if "--shot-drag" in args:
		await get_tree().process_frame
		drag.debug_start("table_wood", Vector2(160, 470))
	elif "--shot-delete" in args:
		await get_tree().process_frame
		var f := furniture_at(IsoGrid.to_screen(7, 7))
		if f != null:
			drag.debug_hover_bar(f)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://preview.png")
	get_tree().quit()


func _take_shot_with_guests() -> void:
	await get_tree().process_frame
	for i in 5:
		_spawn_guest()
	await get_tree().create_timer(2.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://preview.png")
	get_tree().quit()


# ---------------------------------------------------------------- 画

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN), C_BG)
	_draw_floor()
	_draw_wall()
	_draw_door()


func _draw_floor() -> void:
	draw_rect(Rect2(0, FLOOR_TOP, SCREEN.x, SCREEN.y - FLOOR_TOP), C_FLOOR_A)

	for i in range(-14, 27):
		for j in range(-14, 27):
			var c := IsoGrid.to_screen(i, j)
			if c.y < FLOOR_TOP - TH * 0.5 or c.y > SCREEN.y + 40.0:
				continue
			var color := C_FLOOR_A if (i + j) % 2 == 0 else C_FLOOR_B
			DrawIso.diamond(self, c, TW * 0.5, TH * 0.5, color)
			draw_line(c + Vector2(-TW * 0.5, 0), c + Vector2(0, TH * 0.5), Color(C_FLOOR_EDGE, 0.5), 1.0)
			draw_line(c + Vector2(0, TH * 0.5), c + Vector2(TW * 0.5, 0), Color(C_FLOOR_EDGE, 0.5), 1.0)


func _draw_wall() -> void:
	draw_rect(Rect2(0, WALL_TOP, SCREEN.x, FLOOR_TOP - WALL_TOP), C_WALL)

	for row in range(0, 10):
		var y := 30.0 + row * 44.0
		if y > FLOOR_TOP - 60.0:
			break
		for col in range(0, 10):
			var x := 18.0 + col * 44.0 + (22.0 if row % 2 == 1 else 0.0)
			draw_circle(Vector2(x, y), 2.2, C_WALL_DOT)

	draw_rect(Rect2(0, FLOOR_TOP - 26, SCREEN.x, 26), C_BASEBOARD)
	draw_line(Vector2(0, FLOOR_TOP - 26), Vector2(SCREEN.x, FLOOR_TOP - 26), C_TRIM, 2.0)
	draw_line(Vector2(0, FLOOR_TOP - 1), Vector2(SCREEN.x, FLOOR_TOP - 1), Color(C_TRIM, 0.9), 2.0)
	draw_rect(Rect2(0, FLOOR_TOP, SCREEN.x, 14), Color(0.36, 0.24, 0.14, 0.08))


func _draw_door() -> void:
	var cx := SCREEN.x * 0.5
	var w := 78.0
	var h := 118.0
	var bottom := FLOOR_TOP + 3.0

	_arch(cx, bottom, w + 12.0, h + 9.0, C_DOOR_FRAME)
	_arch(cx, bottom, w, h, C_DOOR)
	_arch(cx, bottom - 9.0, w - 26.0, h - 30.0, C_DOOR_PANEL)

	var win_y := bottom - h + 46.0
	draw_circle(Vector2(cx, win_y), 14.0, C_DOOR_FRAME)
	draw_circle(Vector2(cx, win_y), 11.0, C_GLASS)
	draw_line(Vector2(cx - 11, win_y), Vector2(cx + 11, win_y), Color(C_DOOR_FRAME, 0.85), 1.6)
	draw_line(Vector2(cx, win_y - 11), Vector2(cx, win_y + 11), Color(C_DOOR_FRAME, 0.85), 1.6)

	draw_circle(Vector2(cx + 24, bottom - 38), 3.6, C_HANDLE)

	var mat_c := Vector2(cx, FLOOR_TOP + 26.0)
	DrawIso.diamond(self, mat_c + Vector2(0, 4), 46.0, 23.0, Color(0.36, 0.24, 0.14, 0.10))
	DrawIso.diamond(self, mat_c, 46.0, 23.0, C_MAT_EDGE)
	DrawIso.diamond(self, mat_c, 41.0, 20.5, C_MAT)


func _arch(cx: float, bottom: float, w: float, h: float, color: Color) -> void:
	var r := w * 0.5
	var top := bottom - h
	draw_rect(Rect2(cx - r, top + r, w, h - r), color)
	draw_circle(Vector2(cx, top + r), r, color)
