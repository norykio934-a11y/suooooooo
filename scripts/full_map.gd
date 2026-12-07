extends Control
class_name KhartoumFullMap

# Interactive Full-Screen Real Khartoum 1:8 Tactical Map:
# Drag to pan, Zoom +/- buttons, Tap ANYWHERE to set real-road Dijkstra GPS route!

signal waypoint_picked(world_pos: Vector3)

var _rivers: Array = []
var _tuti: Array = []
var _nodes: Array = []
var _edges: Array = []
var _bridges: Array = []
var _fuels: Array = []
var _landmarks: Array = []
var _font: Font

var cam_center: Vector2 = Vector2(80.0, -140.0)
var zoom: float = 1.35
var _span_base: Vector2 = Vector2(3250.0, 3500.0)

var player_pos: Vector3 = Vector3.ZERO
var player_yaw: float = 0.0
var car_pos: Vector3 = Vector3.ZERO
var gps_route: PackedVector2Array = PackedVector2Array()
var waypoint_pos: Vector3 = Vector3.ZERO
var has_waypoint: bool = false

var _dragging: bool = false
var _drag_moved: float = 0.0
var _last_pt: Vector2 = Vector2.ZERO

func setup(world_data: Dictionary, arabic_font: Font) -> void:
	_rivers = world_data.get("rivers", [])
	_tuti = world_data.get("tuti", [])
	_nodes = world_data.get("graphNodes", [])
	_edges = world_data.get("graphEdges", [])
	_bridges = world_data.get("bridges", [])
	_fuels = world_data.get("fuelStations", [])
	_landmarks = world_data.get("landmarks", [])
	_font = arabic_font
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP

func center_on(pos: Vector3) -> void:
	cam_center = Vector2(pos.x, pos.z)
	queue_redraw()

func zoom_by(factor: float) -> void:
	zoom = clampf(zoom * factor, 0.9, 5.5)
	queue_redraw()

func set_gps(route: PackedVector2Array, wp: Vector3, active: bool) -> void:
	gps_route = route
	waypoint_pos = wp
	has_waypoint = active
	queue_redraw()

func _world_to_screen(wx: float, wz: float) -> Vector2:
	var span := _span_base / zoom
	# Preserve aspect ratio so Khartoum never stretches!
	var s := minf(size.x / span.x, size.y / span.y)
	return size * 0.5 + Vector2((wx - cam_center.x) * s, (wz - cam_center.y) * s)

func _screen_to_world(sp: Vector2) -> Vector2:
	var span := _span_base / zoom
	var s := maxf(0.0001, minf(size.x / span.x, size.y / span.y))
	var d := (sp - size * 0.5) / s
	return cam_center + d

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom_by(1.18)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom_by(0.85)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_dragging = true; _drag_moved = 0.0; _last_pt = event.position
			else:
				if _dragging and _drag_moved < 12.0:
					var wp := _screen_to_world(event.position)
					waypoint_picked.emit(Vector3(wp.x, 0.0, wp.y))
				_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		var delta_px: Vector2 = event.position - _last_pt
		_last_pt = event.position
		_drag_moved += delta_px.length()
		var span := _span_base / zoom
		var s := maxf(0.0001, minf(size.x / span.x, size.y / span.y))
		cam_center -= delta_px / s
		cam_center.x = clampf(cam_center.x, -1400.0, 1650.0)
		cam_center.y = clampf(cam_center.y, -1450.0, 1850.0)
		queue_redraw()
	elif event is InputEventScreenTouch:
		if event.index == 0:
			if event.pressed:
				_dragging = true; _drag_moved = 0.0; _last_pt = event.position
			else:
				if _dragging and _drag_moved < 16.0:
					var wp := _screen_to_world(event.position)
					waypoint_picked.emit(Vector3(wp.x, 0.0, wp.y))
				_dragging = false
	elif event is InputEventScreenDrag and event.index == 0 and _dragging:
		var delta_px: Vector2 = event.position - _last_pt
		_last_pt = event.position
		_drag_moved += delta_px.length()
		var span := _span_base / zoom
		var s := maxf(0.0001, minf(size.x / span.x, size.y / span.y))
		cam_center -= delta_px / s
		cam_center.x = clampf(cam_center.x, -1400.0, 1650.0)
		cam_center.y = clampf(cam_center.y, -1450.0, 1850.0)
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.09, 0.14, 1.0), true)
	var span := _span_base / zoom
	var sc := minf(size.x / span.x, size.y / span.y)

	# 1. Curved Blue Nile, White Nile & Main Nile
	for rv in _rivers:
		var pts: Array = rv.get("p", [])
		var w := maxf(4.0, float(rv.get("w", 52.0)) * sc)
		var j := 0
		while j + 3 < pts.size():
			draw_line(_world_to_screen(float(pts[j]), float(pts[j + 1])), _world_to_screen(float(pts[j + 2]), float(pts[j + 3])), Color(0.09, 0.42, 0.72), w)
			j += 2

	# 2. Tuti Island Polygon
	if _tuti.size() >= 6:
		var tpoly := PackedVector2Array()
		var i := 0
		while i + 1 < _tuti.size():
			tpoly.append(_world_to_screen(float(_tuti[i]), float(_tuti[i + 1])))
			i += 2
		draw_colored_polygon(tpoly, Color(0.14, 0.38, 0.22))

	# 3. Unified Khartoum Street Graph
	var ei := 0
	while ei + 3 < _edges.size():
		var a := int(_edges[ei]); var b := int(_edges[ei + 1]); var tier := int(_edges[ei + 2])
		var p1 := _world_to_screen(float(_nodes[a * 2]), float(_nodes[a * 2 + 1]))
		var p2 := _world_to_screen(float(_nodes[b * 2]), float(_nodes[b * 2 + 1]))
		var col := Color(0.92, 0.44, 0.10) if tier == 3 else (Color(0.84, 0.66, 0.14) if tier == 2 else Color(0.36, 0.42, 0.50))
		draw_line(p1, p2, col, maxf(1.2, (11.0 if tier == 3 else (8.0 if tier == 2 else 5.0)) * sc))
		ei += 4

	# 4. All 9 Real Bridges
	for br in _bridges:
		draw_line(_world_to_screen(float(br["x1"]), float(br["z1"])), _world_to_screen(float(br["x2"]), float(br["z2"])), Color(0.24, 0.80, 0.98), maxf(3.0, 14.0 * sc))

	# 5. Active Magenta Real-Road GPS Route!
	if gps_route.size() >= 2:
		for i in range(gps_route.size() - 1):
			draw_line(_world_to_screen(gps_route[i].x, gps_route[i].y), _world_to_screen(gps_route[i + 1].x, gps_route[i + 1].y), Color(0.96, 0.34, 0.92), 4.2)

	# 6. Fuel Stations
	for fs in _fuels:
		draw_circle(_world_to_screen(float(fs["x"]), float(fs["z"])), 4.5, Color(0.24, 0.88, 0.45))

	# 7. Landmark Labels
	if _font:
		for lm in _landmarks:
			var sp := _world_to_screen(float(lm["x"]), float(lm["z"]))
			if sp.x < -30 or sp.x > size.x + 30 or sp.y < -15 or sp.y > size.y + 15: continue
			var lid := str(lm.get("id", ""))
			if zoom < 1.7 and not (lid in ["home", "palace", "mugran", "airport", "omd", "bahri", "tuti", "kalakla", "soba", "saha"]):
				continue
			var txt := str(lm.get("short", lm.get("n", "")))
			draw_circle(sp, 3.5, Color(0.30, 0.95, 0.50) if lid == "home" else Color(1.0, 0.90, 0.35))
			draw_string(_font, sp + Vector2(-42, -7), txt, HORIZONTAL_ALIGNMENT_CENTER, 96, 12, Color(0.45, 1.0, 0.55) if lid == "home" else Color(1.0, 0.94, 0.68))

	# 8. Car Marker + GPS Waypoint Pin + Player Arrow
	var cp := _world_to_screen(car_pos.x, car_pos.z)
	draw_circle(cp, 5.0, Color(0.32, 0.82, 1.0))

	if has_waypoint:
		var wp := _world_to_screen(waypoint_pos.x, waypoint_pos.z)
		draw_arc(wp, 10.0, 0.0, TAU, 20, Color(0.96, 0.34, 0.92), 3.0)
		draw_circle(wp, 4.5, Color(1.0, 0.92, 0.45))

	var pp := _world_to_screen(player_pos.x, player_pos.z)
	var pts := PackedVector2Array([
		pp + Vector2(0, -10).rotated(-player_yaw),
		pp + Vector2(-6.5, 7).rotated(-player_yaw),
		pp + Vector2(0, 3.5).rotated(-player_yaw),
		pp + Vector2(6.5, 7).rotated(-player_yaw)
	])
	draw_colored_polygon(pts, Color.WHITE)
