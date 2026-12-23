extends Node3D

static var quality := 1
const QN = ["BAIXO", "MÉDIO", "ALTO"]
var state := "menu"
var player: CharacterBody3D
var arm: SpringArm3D
var cam: Camera3D
var bots := []
var loot := []
var hud: Control
var zone: MeshInstance3D
var radius := 110.0
var hp := 100.0
var ammo := 30
var reserve := 60
var cool := 0.0
var reload_t := 0.0
var pitch := -0.15
var move := Vector2.ZERO
var move_id := -1
var move_from := Vector2.ZERO
var look_id := -1
var fire_id := -1
var jump := false
var aim := false

func _ready():
	Engine.max_fps = 60
	get_viewport().scaling_3d_scale = [0.6, 0.8, 1.0][quality]
	var env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("8ec9f0")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
	add_child(env)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.shadow_enabled = quality == 2
	add_child(sun)
	build_map()
	player = make_actor(Color("2d6cdf"), Vector3(0, 1, 40))
	arm = SpringArm3D.new()
	arm.position = Vector3(0.7, 1.9, 0)
	arm.spring_length = 4.0
	arm.add_excluded_object(player.get_rid())
	player.add_child(arm)
	cam = Camera3D.new()
	cam.far = [120.0, 180.0, 300.0][quality]
	arm.add_child(cam)
	for i in 15:
		var a = TAU * i / 15.0
		var b = make_actor(Color.from_hsv(randf() * 0.12, 0.8, 0.8), Vector3(cos(a), 0, sin(a)) * randf_range(45, 90) + Vector3.UP)
		b.set_meta("hp", 100.0)
		b.set_meta("cool", 3.0)
		b.set_meta("goal", b.position)
		bots.append(b)
	for i in 30:
		var med = i % 2 == 0
		var m = box(Vector3(randf_range(-80, 80), 0.3, randf_range(-80, 80)), Vector3.ONE * 0.6, Color.GREEN if med else Color.YELLOW, false)
		m.set_meta("med", med)
		loot.append(m)
	zone = MeshInstance3D.new()
	var c = CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = 30.0
	c.cap_top = false
	c.cap_bottom = false
	var zm = mat(Color(0.2, 0.5, 1, 0.25))
	zm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	zm.cull_mode = BaseMaterial3D.CULL_DISABLED
	c.material = zm
	zone.mesh = c
	add_child(zone)
	var layer = CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(draw_hud)
	layer.add_child(hud)

func mat(color: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	return m

func box(pos: Vector3, size: Vector3, color: Color, solid := true, material: Material = null) -> Node3D:
	var root: Node3D = StaticBody3D.new() if solid else Node3D.new()
	var mi = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = size
	mesh.material = material if material else mat(color)
	mi.mesh = mesh
	root.add_child(mi)
	if solid:
		var cs = CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		cs.shape.size = size
		root.add_child(cs)
	root.position = pos
	add_child(root)
	return root

func build_map():
	var tex = NoiseTexture2D.new()
	tex.width = [256, 512, 1024][quality]
	tex.height = tex.width
	tex.seamless = true
	tex.noise = FastNoiseLite.new()
	tex.noise.frequency = 0.03
	var g = Gradient.new()
	g.colors = PackedColorArray([Color("4f7d32"), Color("86ad4c")])
	tex.color_ramp = g
	var gm = mat(Color.WHITE)
	gm.albedo_texture = tex
	gm.uv1_triplanar = true
	gm.uv1_scale = Vector3.ONE * 0.08
	box(Vector3(0, -0.5, 0), Vector3(240, 1, 240), Color.WHITE, true, gm)
	seed(7)
	for i in 22:
		var p = Vector3(randf_range(-75, 75), 0, randf_range(-75, 75))
		var wall = Color.from_hsv(randf(), 0.25, 0.85)
		box(p + Vector3(0, 1.5, -3), Vector3(7, 3, 0.3), wall)
		box(p + Vector3(-3.5, 1.5, 0), Vector3(0.3, 3, 6), wall)
		box(p + Vector3(3.5, 1.5, 0), Vector3(0.3, 3, 6), wall)
		box(p + Vector3(0, 3.2, 0), Vector3(7.6, 0.3, 6.6), Color("a5482f"))
	for i in 70:
		var p = Vector3(randf_range(-100, 100), 0, randf_range(-100, 100))
		box(p + Vector3(0, 1.5, 0), Vector3(0.6, 3, 0.6), Color("6b4428"))
		box(p + Vector3(0, 4, 0), Vector3(3, 2.5, 3), Color("2f6b34"), false)
	randomize()

func make_actor(color: Color, pos: Vector3) -> CharacterBody3D:
	var a = CharacterBody3D.new()
	var cs = CollisionShape3D.new()
	cs.shape = CapsuleShape3D.new()
	cs.shape.radius = 0.4
	cs.shape.height = 1.8
	cs.position.y = 0.9
	a.add_child(cs)
	for part in [[Vector3(0, 1.15, 0), Vector3(0.6, 0.7, 0.35), color], [Vector3(0, 1.72, 0), Vector3(0.38, 0.38, 0.38), Color("d9a066")], [Vector3(-0.17, 0.4, 0), Vector3(0.22, 0.8, 0.25), Color("333844")], [Vector3(0.17, 0.4, 0), Vector3(0.22, 0.8, 0.25), Color("333844")], [Vector3(0.38, 1.2, -0.45), Vector3(0.12, 0.16, 0.9), Color("222222")]]:
		var mi = MeshInstance3D.new()
		var m = BoxMesh.new()
		m.size = part[1]
		m.material = mat(part[2])
		mi.mesh = m
		mi.position = part[0]
		a.add_child(mi)
	a.position = pos
	add_child(a)
	return a

func ray(from: Vector3, to: Vector3, me: CollisionObject3D) -> Dictionary:
	var q = PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [me.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)

func shoot():
	if cool > 0 or reload_t > 0:
		return
	if ammo <= 0:
		reload()
		return
	ammo -= 1
	cool = 0.15
	var from = cam.global_position
	var dir = -cam.global_basis.z
	var spread = 0.005 if aim else 0.025
	dir += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * spread
	var hit = ray(from, from + dir * 150, player)
	if hit and hit.collider in bots:
		var b = hit.collider
		b.set_meta("hp", b.get_meta("hp") - (50 if hit.position.y - b.position.y > 1.5 else 25))
		if b.get_meta("hp") <= 0:
			bots.erase(b)
			b.queue_free()

func reload():
	if reload_t <= 0 and ammo < 30 and reserve > 0:
		reload_t = 1.6

func _physics_process(dt):
	hud.queue_redraw()
	if state != "play":
		return
	cool -= dt
	if reload_t > 0:
		reload_t -= dt
		if reload_t <= 0:
			var n = min(30 - ammo, reserve)
			ammo += n
			reserve -= n
	var dir = player.basis * Vector3(move.x, 0, move.y)
	player.velocity.x = dir.x * (3.5 if aim else 7.0)
	player.velocity.z = dir.z * (3.5 if aim else 7.0)
	player.velocity.y = 6.0 if jump and player.is_on_floor() else player.velocity.y - 18 * dt
	jump = false
	player.move_and_slide()
	arm.rotation.x = pitch
	cam.fov = 45.0 if aim else 70.0
	if fire_id >= 0:
		shoot()
	radius = max(8.0, radius - 0.6 * dt)
	zone.scale = Vector3(radius, 1, radius)
	if Vector2(player.position.x, player.position.z).length() > radius:
		hp -= 5 * dt
	for l in loot.duplicate():
		if l.position.distance_to(player.position) < 1.5:
			if l.get_meta("med"):
				hp = min(100.0, hp + 35)
			else:
				reserve += 30
			loot.erase(l)
			l.queue_free()
	for b in bots.duplicate():
		bot_think(b, dt)
	if hp <= 0:
		state = "lose"
	elif bots.is_empty():
		state = "win"

func bot_think(b: CharacterBody3D, dt: float):
	var target = player
	var best = b.position.distance_to(player.position)
	for o in bots:
		var d = b.position.distance_to(o.position)
		if o != b and d < best:
			best = d
			target = o
	var goal: Vector3 = b.get_meta("goal")
	var outside = Vector2(b.position.x, b.position.z).length() > radius - 3
	if outside:
		goal = Vector3.ZERO
	elif b.position.distance_to(goal) < 2 or randf() < dt * 0.2:
		goal = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * radius * 0.7
		b.set_meta("goal", goal)
	var to = goal - b.position
	to.y = 0
	var v = to.normalized() * 3.5
	b.velocity = Vector3(v.x, b.velocity.y - 18 * dt, v.z)
	var face = v
	var cd: float = b.get_meta("cool") - dt
	if best < 35:
		var hit = ray(b.position + Vector3.UP * 1.5, target.position + Vector3.UP, b)
		if hit and hit.collider == target:
			face = target.position - b.position
			if cd <= 0:
				cd = randf_range(0.8, 1.6)
				if randf() < 0.4:
					if target == player:
						hp -= 8
					else:
						target.set_meta("hp", target.get_meta("hp") - 12)
						if target.get_meta("hp") <= 0:
							bots.erase(target)
							target.queue_free()
	b.set_meta("cool", cd)
	if Vector2(face.x, face.z).length() > 0.1:
		b.rotation.y = atan2(-face.x, -face.z)
	if outside and radius < Vector2(b.position.x, b.position.z).length():
		b.set_meta("hp", b.get_meta("hp") - 5 * dt)
		if b.get_meta("hp") <= 0:
			bots.erase(b)
			b.queue_free()
	b.move_and_slide()

func buttons() -> Dictionary:
	var s = hud.size
	return {"ATIRAR": s + Vector2(-150, -170), "PULAR": s + Vector2(-320, -100), "MIRA": s + Vector2(-110, -350), "RECARGA": s + Vector2(-310, -260)}

func _input(e):
	if e is InputEventScreenTouch:
		if not e.pressed:
			if e.index == move_id:
				move_id = -1
				move = Vector2.ZERO
			if e.index == look_id: look_id = -1
			if e.index == fire_id: fire_id = -1
			return
		if state == "menu":
			if e.position.y > hud.size.y * 0.65:
				quality = (quality + 1) % 3
				get_tree().reload_current_scene()
			else:
				state = "play"
			return
		if state != "play":
			get_tree().reload_current_scene()
			return
		var b = buttons()
		for k in b:
			if e.position.distance_to(b[k]) < 80:
				if k == "ATIRAR": fire_id = e.index
				elif k == "PULAR": jump = true
				elif k == "MIRA": aim = not aim
				else: reload()
				return
		if e.position.x < hud.size.x * 0.4:
			move_id = e.index
			move_from = e.position
		else:
			look_id = e.index
	elif e is InputEventScreenDrag and state == "play":
		if e.index == move_id:
			move = ((e.position - move_from) / 90.0).limit_length(1)
		elif e.index == look_id or e.index == fire_id:
			player.rotate_y(-e.relative.x * (0.002 if aim else 0.005))
			pitch = clamp(pitch - e.relative.y * 0.003, -0.9, 0.6)

func text(pos: Vector2, t: String, size := 30):
	var f = ThemeDB.fallback_font
	var w = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	hud.draw_string_outline(f, pos - Vector2(w / 2, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color.BLACK)
	hud.draw_string(f, pos - Vector2(w / 2, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size)

func draw_hud():
	var s = hud.size
	if state != "play":
		hud.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.5))
		text(Vector2(s.x / 2, s.y * 0.3), {"menu": "ÚLTIMA ZONA", "win": "VITÓRIA!", "lose": "ELIMINADO"}[state], 80)
		text(Vector2(s.x / 2, s.y * 0.5), "TOQUE PARA JOGAR" if state == "menu" else "TOQUE PARA VOLTAR", 40)
		if state == "menu":
			text(Vector2(s.x / 2, s.y * 0.8), "GRÁFICOS: " + QN[quality])
		return
	hud.draw_rect(Rect2(s.x / 2 - 200, s.y - 50, 400 * max(hp, 0) / 100, 20), Color.LIME_GREEN)
	text(Vector2(s.x / 2, s.y - 70), "%d / %d" % [ammo, reserve] if reload_t <= 0 else "RECARREGANDO")
	text(Vector2(s.x - 140, 50), "VIVOS: %d" % (bots.size() + 1))
	text(Vector2(140, 50), "ZONA: %d m" % radius)
	text(Vector2(s.x / 2, s.y / 2 + 10), "+", 40)
	var b = buttons()
	for k in b:
		hud.draw_circle(b[k], 70, Color(0, 0, 0, 0.35))
		text(b[k] + Vector2(0, 8), k, 24)
	if move_id >= 0:
		hud.draw_circle(move_from, 90, Color(1, 1, 1, 0.15))
		hud.draw_circle(move_from + move * 90, 35, Color(1, 1, 1, 0.5))
