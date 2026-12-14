extends AnimatableBody3D

signal captured(player)
signal expired

const BODY_R = 2.5
const HEIGHT = 40.0
const ZONE_R = 10.0
const ZONE_UP = 14.0
const ZONE_DOWN = 3.0
const CAPTURE_TIME = 8.0
const TAGGER_FACTOR = 0.5
const DROP_HEIGHT = 80.0
const DROP_ACCEL = 70.0
const SINK_SPEED = 14.0
const LIFE = 50.0
const SHOVE = 14.0

var active = false
var done = false
var landing = Vector3.ZERO
var drop_v = 0.0
var life = LIFE
var progress = {}
var zone_mat: StandardMaterial3D

func _ready():
	sync_to_physics = false
	var c = CollisionShape3D.new()
	var s = CylinderShape3D.new()
	s.radius = BODY_R
	s.height = HEIGHT
	c.shape = s
	c.position.y = HEIGHT * 0.5
	add_child(c)
	var m = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = BODY_R
	cm.bottom_radius = BODY_R
	cm.height = HEIGHT
	m.mesh = cm
	m.position.y = HEIGHT * 0.5
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.55, 0.6)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.8, 0.2)
	mat.emission_energy_multiplier = 0.25
	m.material_override = mat
	add_child(m)
	var z = MeshInstance3D.new()
	var zm = CylinderMesh.new()
	zm.top_radius = ZONE_R
	zm.bottom_radius = ZONE_R
	zm.height = 0.1
	z.mesh = zm
	zone_mat = StandardMaterial3D.new()
	zone_mat.albedo_color = Color(1.0, 0.85, 0.1, 0.3)
	zone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	zone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	z.material_override = zone_mat
	z.position.y = 0.08
	add_child(z)

func start(pos: Vector3) -> void:
	landing = pos
	global_position = pos + Vector3.UP * DROP_HEIGHT

func _physics_process(delta: float) -> void:
	if done:
		global_position.y -= SINK_SPEED * delta
		if global_position.y < landing.y - HEIGHT - 2.0:
			queue_free()
		return
	if not active:
		drop_v += DROP_ACCEL * delta
		global_position.y -= drop_v * delta
		if global_position.y <= landing.y:
			global_position.y = landing.y
			active = true
			shove()
		return
	life -= delta
	if life <= 0.0:
		done = true
		active = false
		expired.emit()
		return
	update_progress(delta)

func inside(p) -> bool:
	var d = p.global_position - global_position
	return Vector2(d.x, d.z).length() <= ZONE_R and d.y >= -ZONE_DOWN and d.y <= ZONE_UP

func update_progress(delta: float) -> void:
	var lead = 0.0
	for p in get_tree().get_nodes_in_group("players"):
		if inside(p) and p.zone_lock <= 0.0:
			var need = CAPTURE_TIME * (TAGGER_FACTOR if p.is_tagger else 1.0)
			progress[p] = progress.get(p, 0.0) + delta / need
			lead = maxf(lead, progress[p])
			if progress[p] >= 1.0:
				done = true
				active = false
				captured.emit(p)
				return
		else:
			progress.erase(p)
	zone_mat.albedo_color = Color(1.0, 0.85 - lead * 0.6, 0.1, 0.3 + lead * 0.3)

func shove() -> void:
	for p in get_tree().get_nodes_in_group("players"):
		var d = p.global_position - global_position
		var flat = Vector3(d.x, 0.0, d.z)
		if flat.length() < BODY_R + 1.3 and d.y > -2.0 and d.y < HEIGHT:
			var away = flat.normalized() if flat.length() > 0.01 else Vector3.RIGHT
			if flat.length() < BODY_R + 0.8:
				p.global_position.x = global_position.x + away.x * (BODY_R + 0.8)
				p.global_position.z = global_position.z + away.z * (BODY_R + 0.8)
			p.launch(away * SHOVE, 8.0)
