extends CharacterBody3D


const SPEED = 7.0
const SPRINT_SPEED = 15.0
const SLIDE_SPEED = 20.0
const CROUCH_SPEED = 3.0
const FRICTION = 6.0
const AXLR = 6.0
const MIN_SLIDE = 3.0
const LOW_RATIO = 0.5
const JUMP_VELOCITY = 6.0
const COYOTE = 0.12
const BUFFER = 0.12
const WALL_TIME = 4.5
const WALL_GRAVITY = 0.1
const WALL_STICK = 2.0
const HEAD_ON = -0.85
const HOP_PUSH = 10.0
const HOP_UP = 7.0
const PUSH_DECAY = 12.0
const WALL_TILT = 12.0
const TILT_RATE = 1.2
const CAM_RATE = 4.0
const FOV_KICK = 12.0
const FOV_RATE = 40.0
const sens = 0.003

var look_mode = Input.MOUSE_MODE_CAPTURED
var speed = SPEED
var push = Vector3.ZERO
var sliding = false
var low = false
var wallrun = false
var can_wallrun = true
var wall_time = 0.0
var coyote = 0.0
var buffer = 0.0
var shape: CapsuleShape3D
var stand_height = 0.0
var slide_height = 0.0
var stand_y = 0.0
var cam_stand = 0.0
var cam_low = 0.0
var base_fov = 0.0

@onready var pivot: Node3D = $pivot
@onready var cam: Camera3D = $pivot/Camera3D
@onready var col: CollisionShape3D = $CollisionShape3D

func _ready():
	Input.mouse_mode = look_mode
	shape = col.shape.duplicate() as CapsuleShape3D
	col.shape = shape
	stand_height = shape.height
	slide_height = max(shape.radius * 2.0, stand_height * LOW_RATIO)
	stand_y = col.position.y
	cam_stand = pivot.position.y
	cam_low = cam_stand - (stand_height - slide_height)
	base_fov = cam.fov

# putting all this shi under just one func was UNHOLY-ly unreadable so yeah 
func _physics_process(delta: float) -> void:
	update_speed(delta)
	update_wallrun(delta)
	update_jump(delta)
	apply_gravity(delta)
	move_horizontal(delta)
	update_height(delta)
	update_camera(delta)
	move_and_slide()

func forward() -> Vector3:
	return -global_transform.basis.z

func target_speed() -> float:
	if low:
		return CROUCH_SPEED
	if Input.is_action_pressed("sprint") and Input.is_action_pressed("movement"):
		return SPRINT_SPEED
	return SPEED

func update_speed(delta: float) -> void:
	if not sliding and is_on_floor() and Input.is_action_just_pressed("slide") and Input.is_action_pressed("movement") and Input.is_action_pressed("sprint"):
		sliding = true
		speed = SLIDE_SPEED
	if sliding:
		speed = move_toward(speed, 0.0, FRICTION * delta)
		if speed <= MIN_SLIDE or not is_on_floor():
			sliding = false
	else:
		speed = move_toward(speed, target_speed(), AXLR * delta)

func update_wallrun(delta: float) -> void:
	if is_on_floor():
		can_wallrun = true
	if wallrun:
		wall_time -= delta
		if wall_time <= 0.0 or is_on_floor() or not is_on_wall() or not Input.is_action_pressed("movement"):
			wallrun = false
	elif can_wallrun and not low and is_on_wall_only() and Input.is_action_pressed("sprint") and Input.is_action_pressed("movement"):
		if forward().dot(get_wall_normal()) > HEAD_ON:
			wallrun = true
			can_wallrun = false
			wall_time = WALL_TIME
			velocity.y = 0.0
			push = Vector3.ZERO

func update_jump(delta: float) -> void:
	coyote = COYOTE if is_on_floor() else coyote - delta
	buffer = BUFFER if Input.is_action_just_pressed("jump") else buffer - delta
	if buffer <= 0.0:
		return
	if wallrun:
		var n = get_wall_normal()
		push = Vector3(n.x, 0.0, n.z) * HOP_PUSH
		velocity.y = HOP_UP
		wallrun = false
		can_wallrun = true
		buffer = 0.0
	elif coyote > 0.0:
		velocity.y = JUMP_VELOCITY
		sliding = false
		coyote = 0.0
		buffer = 0.0

func apply_gravity(delta: float) -> void:
	if is_on_floor():
		return
	var g = get_gravity() * delta
	if wallrun:
		g *= WALL_GRAVITY
	velocity += g

func move_horizontal(delta: float) -> void:
	var want = Vector3.ZERO
	if Input.is_action_pressed("movement") or sliding:
		want = forward() * speed
	if wallrun:
		var n = get_wall_normal()
		want = forward().slide(n) * speed - n * WALL_STICK
	push = push.move_toward(Vector3.ZERO, PUSH_DECAY * delta)
	velocity.x = want.x + push.x
	velocity.z = want.z + push.z

func update_height(delta: float) -> void:
	var want = sliding or Input.is_action_pressed("crouch")
	if low and not want and not can_stand():
		want = true
	if want != low:
		set_low(want)
	pivot.position.y = move_toward(pivot.position.y, cam_low if low else cam_stand, CAM_RATE * delta)

func set_low(on: bool) -> void:
	low = on
	var h = slide_height if on else stand_height
	shape.height = h
	col.position.y = stand_y - (stand_height - h) * 0.5

func can_stand() -> bool:
	return not test_move(global_transform, Vector3.UP * (stand_height - slide_height))

func update_camera(delta: float) -> void:
	var tilt = 0.0
	if wallrun:
		tilt = -get_wall_normal().dot(global_transform.basis.x) * deg_to_rad(WALL_TILT)
	pivot.rotation.z = move_toward(pivot.rotation.z, tilt, TILT_RATE * delta)
	var flat = Vector2(velocity.x, velocity.z).length()
	var kick = clamp((flat - SPEED) / (SLIDE_SPEED - SPEED), 0.0, 1.0)
	cam.fov = move_toward(cam.fov, base_fov + FOV_KICK * kick, FOV_RATE * delta)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("esc"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = look_mode
	if event is InputEventMouseMotion and Input.mouse_mode == look_mode:
		rotation.y -= event.relative.x * sens
		pivot.rotation.x = clamp(pivot.rotation.x - event.relative.y * sens, deg_to_rad(-80), deg_to_rad(60))
