extends Control
class_name KhartoumMinimap

signal minimap_clicked()

var _rivers: Array = []
var _nodes: Array = []
var _edges: Array = []
var _bridges: Array = []
var _fuels: Array = []
var _player_pos: Vector3 = Vector3.ZERO
var _player_yaw: float = 0.0
var _car_pos: Vector3 = Vector3.ZERO
var _gps_route: PackedVector2Array = PackedVector2Array()
var _wp_pos: Vector3 = Vector3.ZERO
var _has_wp: bool = false
var _redraw_t: float = 0.0

func setup(world_data: Dictionary) -> void:
	_rivers = world_data.get("rivers", [])
	_nodes = world_data.get("graphNodes", [])
	_edges = world_data.get("graphEdges", [])
	_bridges = world_data.get("bridges", [])
	_fuels = world_data.get("fuelStations", [])
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP

func set_gps(route: PackedVector2Array, wp: Vector3, active: bool) -> void:
	_gps_route = route
	_wp_pos = wp
	_has_wp = active
	queue_redraw()

func update_state(delta: float, pos: Vector3, yaw: float, car_p: Vector3) -> void:
	_player_pos = pos
	_player_yaw = yaw
	_car_pos = car_p
	_redraw_t += delta
	if _redraw_t >= 0.06:
		_redraw_t = 0.0
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		minimap_clicked.emit()

func _to_mini(wx: float, wz: float, center: Vector2, c_ang: float, s_ang: float, sc: float) -> Vector2:
	var dx := wx - _player_pos.x
	var dz := wz - _player_pos.z
	return Vector2(center.x + (dx * c_ang - dz * s_ang) * sc, center.y + (dx * s_ang + dz * c_ang) * sc)

func _draw() -> void:
	var sz := size
	var center := sz * 0.5
	var sc := 0.28
	var cull := 420.0
	var c_ang := cos(_player_yaw)
	var s_ang := sin(_player_yaw)

	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.06, 0.09, 0.14, 0.92), true)

	for rv in _rivers:
		var pts: Array = rv.get("p", [])
		var w := maxf(3.0, float(rv.get("w", 50.0)) * sc)
		var j := 0
		while j + 3 < pts.size():
			draw_line(_to_mini(float(pts[j]), float(pts[j + 1]), center, c_ang, s_ang, sc),
				_to_mini(float(pts[j + 2]), float(pts[j + 3]), center, c_ang, s_ang, sc), Color(0.10, 0.44, 0.72), w)
			j += 2

	var i := 0
	while i + 3 < _edges.size():
		var a := int(_edges[i]); var b := int(_edges[i + 1]); var tier := int(_edges[i + 2])
		var ax := float(_nodes[a * 2]); var az := float(_nodes[a * 2 + 1])
		var bx := float(_nodes[b * 2]); var bz := float(_nodes[b * 2 + 1])
		if absf(ax - _player_pos.x) <= cull or absf(bx - _player_pos.x) <= cull:
			if absf(az - _player_pos.z) <= cull or absf(bz - _player_pos.z) <= cull:
				var col := Color(0.92, 0.46, 0.12) if tier == 3 else (Color(0.84, 0.68, 0.16) if tier == 2 else Color(0.46, 0.52, 0.60))
				draw_line(_to_mini(ax, az, center, c_ang, s_ang, sc), _to_mini(bx, bz, center, c_ang, s_ang, sc), col, 2.8 if tier == 3 else 2.0)
		i += 4

	for br in _bridges:
		draw_line(_to_mini(float(br["x1"]), float(br["z1"]), center, c_ang, s_ang, sc),
			_to_mini(float(br["x2"]), float(br["z2"]), center, c_ang, s_ang, sc), Color(0.24, 0.78, 0.98), 3.6)

	# Live Magenta GPS Route on Rotating Minimap!
	if _gps_route.size() >= 2:
		for k in range(_gps_route.size() - 1):
			draw_line(_to_mini(_gps_route[k].x, _gps_route[k].y, center, c_ang, s_ang, sc),
				_to_mini(_gps_route[k + 1].x, _gps_route[k + 1].y, center, c_ang, s_ang, sc), Color(0.96, 0.34, 0.92), 3.4)

	for fs in _fuels:
		draw_circle(_to_mini(float(fs["x"]), float(fs["z"]), center, c_ang, s_ang, sc), 3.5, Color(0.26, 0.88, 0.46))

	# Parked car blue dot
	draw_circle(_to_mini(_car_pos.x, _car_pos.z, center, c_ang, s_ang, sc), 4.0, Color(0.32, 0.82, 1.0))

	if _has_wp:
		draw_circle(_to_mini(_wp_pos.x, _wp_pos.z, center, c_ang, s_ang, sc), 5.0, Color(0.96, 0.34, 0.92))

	var tri := PackedVector2Array([
		center + Vector2(0, -7.5), center + Vector2(-5.5, 5.5), center + Vector2(0, 2.8), center + Vector2(5.5, 5.5)
	])
	draw_colored_polygon(tri, Color(1.0, 0.95, 0.35))
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.92, 0.72, 0.20, 0.85), false, 2.5)
