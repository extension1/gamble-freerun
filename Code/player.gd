extends CharacterBody3D


# CONSTANTSSSSSSSsSSS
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
const WALL_CD = 0.2
const HEAD_ON = -0.85
const HOP_PUSH = 10.0
const HOP_UP = 7.0
const PUSH_DECAY = 12.0
const ROLL_TIME = 0.45
const ROLL_WINDOW = 0.3
const ROLL_LATE = 0.15
const ROLL_MIN_AIR = 0.2
const ROLL_BOOST = 3.0
const HARD_LAND = 14.0
const STUMBLE = 0.5
const VAULT_MIN = 0.25
const VAULT_MAX = 1.4
const VAULT_REACH = 0.35
const VAULT_ARC = 0.15
const WALL_TILT = 12.0
const TILT_RATE = 1.2
const CAM_RATE = 4.0
const FOV_KICK = 12.0
const FOV_RATE = 40.0
const sens = 0.003


# hey not constants
var controlled = true
var player_name = "PLAYER"
var look_mode = Input.MOUSE_MODE_CAPTURED
var inputs = {}
var inputs_prev = {}
var mods = {"speed": 1.0, "jump": 1.0, "grav": 1.0, "turn": 1.0, "curve": 1.0, "slick": 1.0, "fov": 0.0}
var effects = []
var is_tagger = false
var immune = 0.0
var zone_lock = 0.0
var score = 0.0
var speed = SPEED
var push = Vector3.ZERO
var sliding = false
var low = false
var rolling = false
var roll_left = 0.0
var roll_arm = 0.0
var land_time = 9.0
var air_time = 0.0
var last_air = 0.0
var fall_speed = 0.0
var was_air = false
var vaulting = false
var vault_t = 0.0
var vault_len = 0.3
var vault_from = Vector3.ZERO
var vault_to = Vector3.ZERO
var wallrun = false
var can_wallrun = true
var wall_time = 0.0
var wall_cd = 0.0
var coyote = 0.0
var buffer = 0.0
var shape: CapsuleShape3D
var stand_height = 0.0
var slide_height = 0.0
var stand_y = 0.0
var cam_stand = 0.0
var cam_low = 0.0
var base_fov = 0.0
var skin: MeshInstance3D
var body_mat: StandardMaterial3D

@onready var pivot: Node3D = $pivot
@onready var cam: Camera3D = $pivot/Camera3D
@onready var col: CollisionShape3D = $CollisionShape3D

func _ready():
	add_to_group("players")
	shape = col.shape.duplicate() as CapsuleShape3D
	col.shape = shape
	stand_height = shape.height
	slide_height = max(shape.radius * 2.0, stand_height * LOW_RATIO)
	stand_y = col.position.y
	cam_stand = pivot.position.y
	cam_low = cam_stand - (stand_height - slide_height)
	base_fov = cam.fov
	cam.current = controlled
	if controlled:
		Input.mouse_mode = look_mode
	else:
		make_body()

func _physics_process(delta: float) -> void:
	update_effects(delta)
	immune = maxf(0.0, immune - delta)
	zone_lock = maxf(0.0, zone_lock - delta)
	if not vaulting:
		update_roll(delta)
		try_vault()
	if vaulting:
		buffer = BUFFER if tapped("jump") else maxf(0.0, buffer - delta)
		update_vault(delta)
		update_height(delta)
		update_camera(delta)
		inputs_prev = inputs.duplicate()
		return
	update_speed(delta)
	update_wallrun(delta)
	update_jump(delta)
	apply_gravity(delta)
	move_horizontal(delta)
	update_height(delta)
	update_camera(delta)
	move_and_slide()
	inputs_prev = inputs.duplicate()

func held(a: String) -> bool:
	if controlled:
		return Input.is_action_pressed(a)
	return inputs.get(a, false)

func tapped(a: String) -> bool:
	if controlled:
		return Input.is_action_just_pressed(a)
	return inputs.get(a, false) and not inputs_prev.get(a, false)

func forward() -> Vector3:
	return -global_transform.basis.z

func turn(d: float) -> float:
	var c = minf(mods["curve"], 2.2)
	return clampf(sign(d) * pow(abs(d), c) * sens * mods["turn"], -0.5, 0.5)

func target_speed() -> float:
	var base = SPEED
	if low and not rolling:
		base = CROUCH_SPEED
	elif held("sprint") and held("movement"):
		base = SPRINT_SPEED
	return base * mods["speed"]

func update_effects(delta: float) -> void:
	for e in effects:
		e.time -= delta
	effects = effects.filter(func(e): return e.time > 0.0)
	var m = {"speed": 1.0, "jump": 1.0, "grav": 1.0, "turn": 1.0, "curve": 1.0, "slick": 1.0, "fov": 0.0}
	for e in effects:
		for k in e.mods:
			if k == "fov":
				m[k] += e.mods[k]
			else:
				m[k] *= e.mods[k]
	mods = m

func add_effect(id: String, text: String, time: float, m: Dictionary) -> void:
	for e in effects:
		if e.id == id:
			e.time = time
			return
	effects.append({"id": id, "text": text, "time": time, "mods": m})

func update_roll(delta: float) -> void:
	var grounded = is_on_floor()
	land_time += delta
	roll_arm -= delta
	if tapped("slide"):
		roll_arm = ROLL_WINDOW
		if grounded and not rolling and land_time < ROLL_LATE and last_air >= ROLL_MIN_AIR:
			start_roll()
	if not grounded:
		air_time += delta
		fall_speed = maxf(0.0, -velocity.y)
	elif was_air:
		land_time = 0.0
		last_air = air_time
		air_time = 0.0
		if roll_arm > 0.0 and last_air >= ROLL_MIN_AIR and not rolling:
			start_roll()
		elif fall_speed > HARD_LAND and not rolling:
			speed *= STUMBLE
		fall_speed = 0.0
	was_air = not grounded
	if rolling:
		roll_left -= delta
		cam.rotation.x = -TAU * (1.0 - clampf(roll_left / ROLL_TIME, 0.0, 1.0))
		if roll_left <= 0.0:
			rolling = false
			cam.rotation.x = 0.0

func start_roll() -> void:
	rolling = true
	roll_left = ROLL_TIME
	roll_arm = 0.0
	speed = minf(speed + ROLL_BOOST, SLIDE_SPEED * mods["speed"])

func try_vault() -> void:
	if sliding or rolling or wallrun or low or not held("movement") or not is_on_wall():
		return
	var f = forward()
	if f.dot(get_wall_normal()) > -0.5:
		return
	var feet = global_position.y + stand_y - stand_height * 0.5
	var space = get_world_3d().direct_space_state
	var hit = {}
	for k in [VAULT_REACH, VAULT_REACH * 0.4]:
		var ahead = global_position + f * (shape.radius + k)
		var q = PhysicsRayQueryParameters3D.create(Vector3(ahead.x, feet + VAULT_MAX + 0.05, ahead.z), Vector3(ahead.x, feet + 0.05, ahead.z))
		q.collision_mask = collision_mask
		q.exclude = [get_rid()]
		hit = space.intersect_ray(q)
		if not hit.is_empty():
			break
	if hit.is_empty() or hit.normal.y < 0.7:
		return
	var rise = hit.position.y - feet
	if rise < VAULT_MIN or rise > VAULT_MAX:
		return
	var to = Vector3(hit.position.x, hit.position.y + stand_height * 0.5 - stand_y + 0.04, hit.position.z)
	if test_move(Transform3D(global_transform.basis, to), Vector3.ZERO, null, 0.001, true):
		return
	vaulting = true
	vault_t = 0.0
	vault_len = 0.18 + rise * 0.12
	vault_from = global_position
	vault_to = to
	fall_speed = 0.0
	air_time = 0.0
	was_air = false

func update_vault(delta: float) -> void:
	vault_t += delta / vault_len
	var e = clampf(vault_t, 0.0, 1.0)
	var k = e * e * (3.0 - 2.0 * e)
	global_position = vault_from.lerp(vault_to, k) + Vector3.UP * sin(PI * e) * VAULT_ARC
	velocity = Vector3.ZERO
	if vault_t >= 1.0:
		vaulting = false
		global_position = vault_to

func update_speed(delta: float) -> void:
	if not sliding and not rolling and is_on_floor() and tapped("slide") and held("movement") and held("sprint"):
		sliding = true
		speed = SLIDE_SPEED * mods["speed"]
	if sliding:
		speed = move_toward(speed, 0.0, FRICTION * mods["slick"] * delta)
		if speed <= MIN_SLIDE or not is_on_floor():
			sliding = false
	else:
		speed = move_toward(speed, target_speed(), AXLR * delta)

func update_wallrun(delta: float) -> void:
	wall_cd = maxf(0.0, wall_cd - delta)
	if is_on_floor():
		can_wallrun = true
	if wallrun:
		wall_time -= delta
		if wall_time <= 0.0 or is_on_floor() or not is_on_wall() or not held("movement"):
			wallrun = false
	elif wall_cd <= 0.0 and can_wallrun and not low and is_on_wall_only() and held("sprint") and held("movement"):
		if forward().dot(get_wall_normal()) > HEAD_ON:
			wallrun = true
			can_wallrun = false
			wall_time = WALL_TIME
			velocity.y = 0.0
			push = Vector3.ZERO

func update_jump(delta: float) -> void:
	coyote = COYOTE if is_on_floor() else maxf(0.0, coyote - delta)
	buffer = BUFFER if tapped("jump") else maxf(0.0, buffer - delta)
	if buffer <= 0.0:
		return
	if wallrun:
		var n = get_wall_normal()
		push = Vector3(n.x, 0.0, n.z) * HOP_PUSH
		velocity.y = HOP_UP * mods["jump"]
		wallrun = false
		can_wallrun = true
		wall_cd = WALL_CD
		buffer = 0.0
	elif coyote > 0.0:
		velocity.y = JUMP_VELOCITY * mods["jump"]
		sliding = false
		rolling = false
		cam.rotation.x = 0.0
		coyote = 0.0
		buffer = 0.0

func apply_gravity(delta: float) -> void:
	if is_on_floor():
		return
	var g = get_gravity() * delta * mods["grav"]
	if wallrun:
		g *= WALL_GRAVITY
	velocity += g

func move_horizontal(delta: float) -> void:
	var want = Vector3.ZERO
	if held("movement") or sliding or rolling:
		want = forward() * speed
	if wallrun:
		var n = get_wall_normal()
		want = forward().slide(n) * speed - n * WALL_STICK
	push = push.move_toward(Vector3.ZERO, PUSH_DECAY * delta)
	velocity.x = want.x + push.x
	velocity.z = want.z + push.z

func update_height(delta: float) -> void:
	var want = sliding or rolling or held("crouch")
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
	if skin:
		skin.mesh.height = h
		skin.position.y = col.position.y

func can_stand() -> bool:
	return not test_move(global_transform, Vector3.UP * (stand_height - slide_height))

func update_camera(delta: float) -> void:
	var tilt = 0.0
	if wallrun:
		tilt = -get_wall_normal().dot(global_transform.basis.x) * deg_to_rad(WALL_TILT)
	pivot.rotation.z = move_toward(pivot.rotation.z, tilt, TILT_RATE * delta)
	var flat = Vector2(velocity.x, velocity.z).length()
	var kick = clamp((flat - SPEED) / (SLIDE_SPEED - SPEED), 0.0, 1.0)
	var want_fov = clampf(base_fov + FOV_KICK * kick + mods["fov"], 30.0, 150.0)
	cam.fov = move_toward(cam.fov, want_fov, FOV_RATE * delta)

func set_tagger(on: bool) -> void:
	is_tagger = on
	refresh_look()

func launch(dir: Vector3, up: float) -> void:
	push = Vector3(dir.x, 0.0, dir.z)
	velocity.y = up
	sliding = false
	rolling = false
	vaulting = false
	wallrun = false
	cam.rotation.x = 0.0

func teleport(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	push = Vector3.ZERO
	fall_speed = 0.0
	air_time = 0.0
	was_air = false
	sliding = false
	rolling = false
	vaulting = false
	wallrun = false
	cam.rotation.x = 0.0
	pivot.rotation.z = 0.0

func reset_state() -> void:
	effects.clear()
	mods = {"speed": 1.0, "jump": 1.0, "grav": 1.0, "turn": 1.0, "curve": 1.0, "slick": 1.0, "fov": 0.0}
	inputs.clear()
	inputs_prev.clear()
	speed = SPEED
	push = Vector3.ZERO
	velocity = Vector3.ZERO
	sliding = false
	rolling = false
	roll_left = 0.0
	roll_arm = 0.0
	land_time = 9.0
	air_time = 0.0
	last_air = 0.0
	fall_speed = 0.0
	was_air = false
	vaulting = false
	wallrun = false
	can_wallrun = true
	wall_cd = 0.0
	coyote = 0.0
	buffer = 0.0
	immune = 0.0
	zone_lock = 0.0
	cam.rotation.x = 0.0
	pivot.rotation.z = 0.0
	cam.fov = base_fov
	if low:
		set_low(false)
	pivot.position.y = cam_stand
	set_tagger(false)

func make_body() -> void:
	skin = MeshInstance3D.new()
	var mesh = CapsuleMesh.new()
	mesh.radius = shape.radius
	mesh.height = shape.height
	skin.mesh = mesh
	skin.position.y = col.position.y
	body_mat = StandardMaterial3D.new()
	skin.material_override = body_mat
	add_child(skin)
	refresh_look()

func refresh_look() -> void:
	if body_mat:
		body_mat.albedo_color = Color(1.0, 0.15, 0.15) if is_tagger else Color(0.2, 0.7, 1.0)

func _unhandled_input(event: InputEvent) -> void:
	if not controlled:
		return
	if event.is_action_pressed("esc"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = look_mode
	if event is InputEventMouseMotion and Input.mouse_mode == look_mode:
		rotation.y -= turn(event.relative.x)
		pivot.rotation.x = clamp(pivot.rotation.x - turn(event.relative.y), deg_to_rad(-80), deg_to_rad(60))
