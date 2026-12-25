extends Camera3D
## Third-person follow camera with obstruction-aware distance, adjustable sensitivity and
## accessibility options (reduced motion, follow assist, adjustable distance).

const Data = preload("res://game/core/game_data.gd")

var yaw: float = 0.0
var pitch: float = 0.30
var distance: float = 6.2
var sensitivity: float = 1.0
var reduced_motion: bool = false
var follow_assist: bool = false
var _cur_dist: float = 6.2
var _cur_pivot: Vector3 = Vector3.ZERO
var _initialised: bool = false
var _shake: float = 0.0
var player_rid: RID = RID()

var min_pitch: float = -0.12
var max_pitch: float = 0.95
var min_dist: float = 4.0
var max_dist: float = 9.5

func _ready() -> void:
	fov = 53.0
	near = 0.22
	far = 380.0
	current = true

func configure(settings: Dictionary, p_rid: RID) -> void:
	player_rid = p_rid
	sensitivity = float(settings.get("sensitivity", 1.0))
	reduced_motion = bool(settings.get("reduced_motion", false))
	follow_assist = bool(settings.get("follow_assist", false))
	distance = clampf(float(settings.get("camera_distance", 6.2)), min_dist, max_dist)
	if reduced_motion:
		_initialised = false

func rotate_camera(dx: float, dy: float) -> void:
	var s := 0.0042 * sensitivity
	yaw -= dx * s
	pitch = clampf(pitch + dy * s, min_pitch, max_pitch)

func zoom(amount: float) -> void:
	distance = clampf(distance + amount, min_dist, max_dist)

func snap_behind(target_pos: Vector3, target_yaw: float) -> void:
	yaw = target_yaw
	pitch = 0.188
	_initialised = false
	_cur_pivot = target_pos + Vector3(0, 1.5, 0)

func add_shake(amount: float) -> void:
	if not reduced_motion:
		_shake = maxf(_shake, amount)

func update_camera(delta: float, target_pos: Vector3, target_yaw: float, moving: bool) -> void:
	var pivot := target_pos + Vector3(0, 1.22, 0)
	if follow_assist and moving:
		yaw = lerp_angle(yaw, target_yaw, clampf(delta * 1.6, 0.0, 1.0))
	var cp := cos(pitch)
	var dir := Vector3(sin(yaw) * cp, sin(pitch), cos(yaw) * cp)
	var desired_dist := distance
	fov = lerpf(fov,53.0 if not moving or reduced_motion else 56.0,1.-exp(-delta*4.))
	var space := get_world_3d().direct_space_state
	if space != null:
		var from := pivot
		var to := pivot + dir * distance
		var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 16)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var hd: float = from.distance_to(hit["position"])
			desired_dist = clampf(hd - 0.35, .53, distance)
	if not _initialised:
		_cur_dist = desired_dist
		_cur_pivot = pivot
		_initialised = true
	# pull in fast when obstructed, ease back out
	if desired_dist < _cur_dist:
		_cur_dist = desired_dist
	elif not reduced_motion:
		_cur_dist = lerpf(_cur_dist, desired_dist, clampf(delta * 3.0, 0.0, 1.0))
	else:
		_cur_dist = desired_dist
	if not reduced_motion:
		_cur_pivot = _cur_pivot.lerp(pivot, clampf(delta * 12.0, 0.0, 1.0))
	else:
		_cur_pivot = pivot
	var cam_pos := _cur_pivot + dir * _cur_dist
	if _shake > 0.001:
		_shake = maxf(_shake - delta * 2.4, 0.0)
		cam_pos += Vector3(sin(Time.get_ticks_msec() * 0.07), cos(Time.get_ticks_msec() * 0.09), 0.0) * _shake * 0.18
	global_position = cam_pos
	look_at(_cur_pivot + Vector3(0, 0.1, 0), Vector3.UP)

func conversation(person: Node3D, observer: Vector3) -> void:
	var focus := person.global_position+Vector3.UP*1.33*person.scale.y
	var d := (observer-person.global_position).slide(Vector3.UP).normalized()
	if d.is_zero_approx(): d = Vector3.BACK
	d = d.rotated(Vector3.UP,.28)
	var right := Vector3.UP.cross(d)
	var eye := focus + d*1.53 + right*.66 + Vector3.UP*.11
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(focus,eye,1))
	if not hit.is_empty():
		eye = focus.lerp(hit.position,.83)
	fov = 48.
	global_position = eye
	look_at(focus + right*.61,Vector3.UP)
