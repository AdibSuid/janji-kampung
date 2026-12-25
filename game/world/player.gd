extends CharacterBody3D
## Mat: third-person CharacterBody3D controller with procedural animation and riding support.

const Human = preload("res://game/world/human.gd")
const Data = preload("res://game/core/game_data.gd")

var human: Human
var shape_node: CollisionShape3D
var move_dir: Vector3 = Vector3.ZERO
var target_speed: float = 0.0
var current_speed: float = 0.0
var facing_yaw: float = 0.0
var riding: String = ""
var carrying: bool = false
var pose_override: String = ""
var control_enabled: bool = true
var bounds_min := Vector2(-162, -160)
var bounds_max := Vector2(162, 354)

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.3
	shape_node = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.6
	shape_node.shape = cap
	shape_node.position = Vector3(0, 0.8, 0)
	add_child(shape_node)
	human = Human.new()
	human.name = "MatHuman"
	add_child(human)
	human.build({
		"shirt": 0x2f8c84, "pants": 0x2c3a52, "skin": 0xb07a52, "headwear": "cap", "hat": 0x1f2a33,
		"bag": true, "bag_color": 0xf2c14e, "height": 1.04, "width": 0.98, "shoes": 0x24211e,
	})

func set_move(world_dir: Vector3, speed: float) -> void:
	if riding != "" or not control_enabled:
		move_dir = Vector3.ZERO
		target_speed = 0.0
		return
	move_dir = world_dir
	target_speed = speed

func teleport(pos: Vector3, yaw: float = NAN) -> void:
	global_position = Vector3(pos.x, 0.0, pos.z)
	velocity = Vector3.ZERO
	current_speed = 0.0
	if not is_nan(yaw):
		facing_yaw = yaw
		human.rotation.y = yaw

func set_riding(mode: String) -> void:
	riding = mode
	if mode == "":
		collision_layer = 2
		collision_mask = 1
		shape_node.set_deferred("disabled", false)
		human.visible = true
		control_enabled = true
	else:
		collision_layer = 0
		collision_mask = 0
		shape_node.set_deferred("disabled", true)
		human.visible = true
		human.position = Vector3(0, 0.0, 0)

func set_carrying(on: bool) -> void:
	carrying = on
	human.set_sack(on)

func _physics_process(delta: float) -> void:
	if riding != "":
		return
	var has_input := move_dir.length_squared() > 0.001 and target_speed > 0.01
	var desired := Vector3.ZERO
	if has_input:
		desired = move_dir.normalized() * target_speed
	var accel := 26.0 if has_input else 30.0
	velocity.x = move_toward(velocity.x, desired.x, accel * delta)
	velocity.z = move_toward(velocity.z, desired.z, accel * delta)
	velocity.y = -1.0
	move_and_slide()
	# keep inside map bounds
	global_position.x = clampf(global_position.x, bounds_min.x, bounds_max.x)
	global_position.z = clampf(global_position.z, bounds_min.y, bounds_max.y)
	global_position.y = 0.0
	current_speed = Vector2(velocity.x, velocity.z).length()
	if has_input:
		var want_yaw := atan2(-desired.x, -desired.z)
		facing_yaw = lerp_angle(facing_yaw, want_yaw, clampf(delta * 12.0, 0.0, 1.0))
		human.rotation.y = facing_yaw

func animate(delta: float) -> void:
	if riding != "":
		human.animate(delta, 0.0, "ride")
		return
	var m := pose_override
	if m == "":
		if carrying:
			m = "carry"
		elif current_speed > 0.3:
			m = "walk"
		else:
			m = "idle"
	human.animate(delta, current_speed, m)
