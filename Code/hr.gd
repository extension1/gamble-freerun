extends Node


# thank you reddit yall the goats even yhough ur accs are deleted
const Fx = preload("res://Code/fx.gd")
const Pillar = preload("res://Code/biglongmassive.gd")
const Hud = preload("res://Code/hud.gd")
const Bot = preload("res://Code/clanker.gd")

const PLAYER_SCENE = "res://Code/player.tscn"
const ROUND_TIME = 180.0
const RESTART_AFTER = 8.0
const WARMUP = 0.6
const FIRST_PILLAR = 10.0
const PILLAR_GAP = 20.0
const TWIST_EVERY = 30.0
const TAG_RANGE = 1.8
const TAG_IMMUNITY = 2.5
const YEET_PUSH = 45.0
const YEET_UP = 24.0
const LOCKOUT = 25.0
const KILL_Y = -60.0
const SPREAD = 8.0
const PILLAR_RANGE = 40.0

@export var bots = 3

var players = []
var pillars = []
var homes = {}
var hud
var started = false
var warm = WARMUP
var round_left = ROUND_TIME
var over = false
var over_left = 0.0
var pillar_timer = FIRST_PILLAR
var twist_timer = TWIST_EVERY
var tagger_wins = 0

func _ready():
	add_to_group("game")
	hud = Hud.new()
	add_child(hud)

func _physics_process(delta: float) -> void:
	if not started:
		warm -= delta
		if warm <= 0.0 and ready_to_start():
			start()
		return
	respawn_fallen()
	if over:
		over_left -= delta
		if over_left <= 0.0:
			new_round()
		update_hud()
		return
	round_left -= delta
	for p in players:
		if not p.is_tagger:
			p.score += delta
	check_tags()
	update_pillars(delta)
	update_twists(delta)
	if round_left <= 0.0:
		finish()
	update_hud()

func ready_to_start() -> bool:
	if warm < -3.0:
		return true
	for p in get_tree().get_nodes_in_group("players"):
		if p.controlled and not p.is_on_floor():
			return false
	return true

func start() -> void:
	started = true
	players = get_tree().get_nodes_in_group("players")
	var origin = Vector3.ZERO
	var human = local()
	if human:
		origin = human.global_position
	var scene = load(PLAYER_SCENE)
	for i in bots:
		var b = scene.instantiate()
		b.controlled = false
		b.player_name = "BOT " + str(i + 1)
		b.add_child(Bot.new())
		get_parent().add_child(b)
		var spot = Vector3.INF
		for k in 8:
			var ang = TAU * i / maxf(bots, 1.0) + randf() * 0.8 + k * 0.7
			var rad = SPREAD * (1.0 if k < 4 else 0.5)
			var flat = origin + Vector3(cos(ang), 0.0, sin(ang)) * rad
			spot = ground(flat, origin.y)
			if spot.is_finite():
				break
		if not spot.is_finite():
			spot = origin
		b.global_position = spot + Vector3.UP * 1.1
		players.append(b)
	for p in players:
		homes[p] = p.global_position
	new_round()

func new_round() -> void:
	if players.is_empty():
		return
	over = false
	round_left = ROUND_TIME
	tagger_wins = 0
	pillar_timer = FIRST_PILLAR
	twist_timer = TWIST_EVERY
	for pl in pillars:
		if is_instance_valid(pl):
			pl.queue_free()
	pillars.clear()
	for p in players:
		p.reset_state()
		p.score = 0.0
		p.teleport(homes[p])
	var first = players.pick_random()
	first.set_tagger(true)
	banner(first.player_name + " IS IT", 4.0)

func finish() -> void:
	if players.is_empty():
		return
	over = true
	over_left = RESTART_AFTER
	var best = players[0]
	for p in players:
		if p.score > best.score:
			best = p
	banner("%s WINS  %ds" % [best.player_name, int(best.score)], RESTART_AFTER)

func respawn_fallen() -> void:
	for p in players:
		if p.global_position.y < KILL_Y:
			p.teleport(homes[p])

func check_tags() -> void:
	var t = tagger()
	if t == null:
		return
	for p in players:
		if p == t or p.immune > 0.0:
			continue
		if p.global_position.distance_to(t.global_position) < TAG_RANGE:
			retag(t, p)
			return

func retag(old, fresh, quiet: bool = false) -> void:
	old.set_tagger(false)
	old.immune = TAG_IMMUNITY
	fresh.set_tagger(true)
	fresh.immune = 0.0
	tagger_wins = 0
	if not quiet:
		banner(fresh.player_name + " IS IT")

func update_pillars(delta: float) -> void:
	pillars = pillars.filter(func(p): return is_instance_valid(p))
	var live = pillars.filter(func(p): return not p.done)
	if live.is_empty():
		pillar_timer -= delta
		if pillar_timer <= 0.0:
			spawn_pillar()

func spawn_pillar(quiet: bool = false) -> void:
	var pl = Pillar.new()
	pl.captured.connect(on_captured.bind(pl))
	pl.expired.connect(on_expired)
	get_parent().add_child(pl)
	pl.start(pick_spot())
	pillars.append(pl)
	pillar_timer = PILLAR_GAP
	if not quiet:
		banner("PILLAR INCOMING")

func on_expired() -> void:
	pillar_timer = PILLAR_GAP
	banner("PILLAR GONE")

func on_captured(p, pl) -> void:
	if p.is_tagger:
		tagger_wins += 1
		pillar_timer = 0.0
		if tagger_wins >= 3:
			tagger_wins = 0
			var out = p.global_position - pl.global_position
			out.y = 0.0
			out = out.normalized() if out.length() > 0.1 else Vector3.RIGHT
			p.launch(out * YEET_PUSH, YEET_UP)
			p.zone_lock = LOCKOUT
			banner(p.player_name + " GOT YEETED")
		else:
			give(p, Fx.roll(true, tagger_wins >= 2))
	else:
		tagger_wins = 0
		pillar_timer = PILLAR_GAP
		give(p, Fx.roll(false, false))

func give(p, id: String) -> void:
	var e = Fx.EFFECTS[id]
	p.add_effect(id, e.text, e.time, e.mods)
	banner(p.player_name + ": " + e.text)

func update_twists(delta: float) -> void:
	twist_timer -= delta
	if twist_timer <= 0.0:
		twist_timer = TWIST_EVERY
		apply_twist(Fx.TWISTS.keys().pick_random())

func apply_twist(id: String) -> void:
	var t = Fx.TWISTS[id]
	if t.has("instant"):
		match t.instant:
			"sneeze":
				banner(t.text, 3.5)
				for p in players:
					p.launch(Vector3.ZERO, 22.0)
			"swap":
				var fresh = swap_tagger()
				if fresh:
					banner(t.text + " - " + fresh.player_name + " IS IT", 3.5)
				else:
					banner(t.text, 3.5)
			"rain":
				banner(t.text, 3.5)
				spawn_pillar(true)
	else:
		banner(t.text, 3.5)
		for p in players:
			p.add_effect(id, t.text, t.time, t.mods)

func swap_tagger():
	var t = tagger()
	var others = players.filter(func(p): return p != t)
	if t and others.size() > 0:
		var pick = others.pick_random()
		retag(t, pick, true)
		return pick
	return null

func pick_spot() -> Vector3:
	var marks = get_tree().get_nodes_in_group("pillar_spots")
	if marks.size() > 0:
		return marks.pick_random().global_position
	var c = centroid()
	for i in 20:
		var ang = randf() * TAU
		var r = randf_range(10.0, PILLAR_RANGE)
		var flat = c + Vector3(cos(ang), 0.0, sin(ang)) * r
		var g = ground(flat, c.y)
		if g.is_finite() and clear(g):
			return g
	var fallback = ground(c, c.y)
	return fallback if fallback.is_finite() else c

func clear(pos: Vector3) -> bool:
	for p in players:
		var d = p.global_position - pos
		if Vector2(d.x, d.z).length() < Pillar.BODY_R + 3.0:
			return false
	return true

func centroid() -> Vector3:
	var c = Vector3.ZERO
	for p in players:
		c += p.global_position
	return c / maxf(players.size(), 1.0)

func ground(pos: Vector3, ref_y: float) -> Vector3:
	var space = get_viewport().world_3d.direct_space_state
	var q = PhysicsRayQueryParameters3D.create(Vector3(pos.x, ref_y + 25.0, pos.z), Vector3(pos.x, ref_y - 60.0, pos.z))
	q.collision_mask = 1
	var hit = space.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.7:
		return Vector3.INF
	return hit.position

func tagger():
	for p in players:
		if p.is_tagger:
			return p
	return null

func local():
	for p in players:
		if p.controlled:
			return p
	return null

func live_pillar(near = null):
	var best = null
	var best_d = 1000000000.0
	for pl in pillars:
		if not is_instance_valid(pl) or pl.done:
			continue
		if near == null:
			return pl
		if pl.active and pl.inside(near):
			return pl
		var d = pl.global_position.distance_to(near.global_position)
		if d < best_d:
			best_d = d
			best = pl
	return best

func active_pillar():
	for pl in pillars:
		if is_instance_valid(pl) and pl.active:
			return pl
	return null

func banner(t: String, time: float = 3.0) -> void:
	hud.banner(t, time)

func clock(t: float) -> String:
	return "%d:%02d" % [floori(t / 60.0), int(t) % 60]

func update_hud() -> void:
	var me = local()
	if me == null:
		return
	var lines = []
	hud.dot.color = Color(1.0, 0.2, 0.2, 0.9) if me.is_tagger else Color(1.0, 1.0, 1.0, 0.8)
	lines.append("%s   %s" % ["TAGGER" if me.is_tagger else "RUNNER", clock(maxf(round_left, 0.0))])
	if me.immune > 0.0:
		lines.append("IMMUNE %.1f" % me.immune)
	if me.zone_lock > 0.0:
		lines.append("ZONE LOCKED %d" % ceili(me.zone_lock))
	for e in me.effects:
		lines.append("%s  %d" % [e.text, ceili(e.time)])
	var pl = live_pillar(me)
	if pl:
		lines.append(pillar_line(pl, me))
	hud.set_info("\n".join(lines))
	hud.set_board(board_text())

func pillar_line(pl, me) -> String:
	if not pl.active:
		return "PILLAR INCOMING"
	if pl.inside(me):
		if me.zone_lock > 0.0:
			return "PILLAR LOCKED"
		return "PILLAR %d%%" % int(pl.progress.get(me, 0.0) * 100.0)
	var d = pl.global_position - me.global_position
	return "PILLAR %dm" % int(Vector2(d.x, d.z).length())

func board_text() -> String:
	var rank = players.duplicate()
	rank.sort_custom(func(a, b): return a.score > b.score)
	var lines = []
	for p in rank:
		lines.append("%s%s  %d" % ["[IT] " if p.is_tagger else "", p.player_name, int(p.score)])
	return "\n".join(lines)
