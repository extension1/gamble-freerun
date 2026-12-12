extends CharacterBody3D


const SPEED = 7
const SLIDE_SPEED = 20
const FRICTION = 6
const AXLR = 6.0
const MIN_SLIDE = 3.0
const JUMP_VELOCITY = 6
const sens = 0.003
const SPRINT_SPEED = 15

var speed = SPEED
var sliding = false

@onready var pivot = $pivot

func _ready():
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _physics_process(delta: float) -> void:
	var dir = -global_transform.basis.z
	var target = SPRINT_SPEED if Input.is_action_pressed("sprint") else SPEED
	print(speed, "  ", target) ##debugggg

	if Input.is_action_just_pressed("slide") and is_on_floor() and not sliding and Input.is_action_pressed("movement") and Input.is_action_pressed("sprint"):
		sliding = true
		speed = SLIDE_SPEED

	if sliding:
		speed = move_toward(speed, 0.0, FRICTION * delta)
		if speed <= MIN_SLIDE or not is_on_floor():
			sliding = false
	else:
		speed = move_toward(speed, target, AXLR * delta)
		

	if Input.is_action_pressed("movement") or sliding:
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	if not is_on_floor():
		velocity += get_gravity() * delta
	if Input.is_action_just_pressed("esc"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY
		sliding = false

	move_and_slide()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		rotation.y -= event.relative.x * sens
		pivot.rotation.x -= event.relative.y * sens
		pivot.rotation.x = clamp(pivot.rotation.x, deg_to_rad(-80), deg_to_rad(60))
		# print(rotation.y) ##debug
