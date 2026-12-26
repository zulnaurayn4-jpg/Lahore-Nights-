extends Node3D

const BLOCK := 60.0
const GRID := 32
const SIZE := BLOCK * GRID

var player: CharacterBody3D
var car: CharacterBody3D = null
var camera: Camera3D
var sun: DirectionalLight3D
var hud: Label
var marker: MeshInstance3D
var cars: Array = []
var cops: Array = []
var yaw := 0.0
var pitch := -0.35
var speed := 0.0
var money := 0
var health := 100.0
var wanted := 0
var calm := 0.0
var hour := 10.0
var mats := {}
var fingers := {}
var buttons := {}
var peds: Array = []
var coin: AudioStreamPlayer
var engine: AudioStreamPlayer
var radar: Control
var time_left := 90.0

func mat(color: Color, glow := false) -> StandardMaterial3D:
	var id := str(color) + str(glow)
	if not mats.has(id):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.6
		if glow:
			m.emission_enabled = true
			m.emission = color
		mats[id] = m
	return mats[id]

func box(parent: Node, size: Vector3, pos: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat(color, glow)
	mi.position = pos
	parent.add_child(mi)
	return mi

func shape(parent: Node, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = pos
	parent.add_child(cs)

func road_point() -> Vector3:
	return Vector3(randi_range(1, GRID - 1) * BLOCK, 1.0, randf_range(10.0, SIZE - 10.0))

func make_car(pos: Vector3, color: Color) -> CharacterBody3D:
	var c := CharacterBody3D.new()
	box(c, Vector3(2.2, 0.8, 4.4), Vector3(0, 0, 0), color).material_override = shiny(color, 0.6, 0.15)
	box(c, Vector3(2.0, 0.7, 2.2), Vector3(0, 0.7, 0.3), Color(0.1, 0.2, 0.3)).material_override = shiny(Color(0.1, 0.2, 0.3), 0.9, 0.05)
	for x in [-1.1, 1.1]:
		for z in [-1.4, 1.4]:
			box(c, Vector3(0.3, 0.8, 0.8), Vector3(x, -0.4, z), Color(0.05, 0.05, 0.05))
	box(c, Vector3(1.8, 0.2, 0.1), Vector3(0, 0, -2.22), Color(1, 0.95, 0.7), true)
	shape(c, Vector3(2.2, 1.6, 4.4), Vector3.ZERO)
	c.position = pos
	add_child(c)
	return c

func _ready() -> void:
	randomize()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_density = 0.0008
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.05
	if not OS.has_feature("mobile"):
		env.ssao_enabled = true
		env.ssil_enabled = true
		env.ssr_enabled = true
		env.sdfgi_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0 if OS.has_feature("mobile") else 300.0
	sun.shadow_blur = 1.5
	add_child(sun)

	var ground := StaticBody3D.new()
	box(ground, Vector3(SIZE, 1, SIZE), Vector3(SIZE / 2, -0.5, SIZE / 2), Color(0.16, 0.16, 0.18))
	ground.get_child(0).material_override = noisy(Color(0.2, 0.2, 0.22))
	shape(ground, Vector3(SIZE, 1, SIZE), Vector3(SIZE / 2, -0.5, SIZE / 2))
	add_child(ground)

	for gx in GRID:
		for gz in GRID:
			var centre := Vector3((gx + 0.5) * BLOCK, 0, (gz + 0.5) * BLOCK)
			box(self, Vector3(46, 0.2, 46), centre + Vector3(0, 0.05, 0), Color(0.45, 0.45, 0.45))
			if (gx + gz * 3) % 7 == 0:
				box(self, Vector3(42, 0.2, 42), centre + Vector3(0, 0.1, 0), Color(0.15, 0.45, 0.2)).material_override = noisy(Color(0.2, 0.55, 0.22))
				for t in 6:
					tree(centre + Vector3(randf_range(-18, 18), 0, randf_range(-18, 18)))
				continue
			lamp(centre + Vector3(-22, 0, -22))
			var h := randf_range(12.0, 70.0)
			var b := StaticBody3D.new()
			b.position = centre
			var tone := Color.from_hsv([0.0, 0.08, 0.55, 0.62, 0.85][randi() % 5], 0.3, 0.6)
			box(b, Vector3(36, h, 36), Vector3(0, h / 2, 0), tone)
			b.get_child(0).material_override = facade(tone)
			shape(b, Vector3(36, h, 36), Vector3(0, h / 2, 0))
			add_child(b)

	for edge in [Vector3(0, 0, SIZE / 2), Vector3(SIZE, 0, SIZE / 2), Vector3(SIZE / 2, 0, 0), Vector3(SIZE / 2, 0, SIZE)]:
		var wall := StaticBody3D.new()
		wall.position = edge
		var along_x: bool = edge.x == SIZE / 2
		shape(wall, Vector3(SIZE if along_x else 2.0, 20, 2.0 if along_x else SIZE), Vector3(0, 10, 0))
		add_child(wall)

	for i in 60:
		var c := make_car(road_point(), Color.from_hsv(randf(), 0.8, 0.9))
		c.rotation.y = 0.0 if randf() < 0.5 else PI
		cars.append(c)
	cars.append(make_car(Vector3(BLOCK + 5, 1, BLOCK), Color(1, 0.2, 0.7)))

	for i in 80:
		var p := person(Color.from_hsv(randf(), 0.6, 0.8))
		p.position = road_point() + Vector3(8, -1, 0)
		p.rotation.y = 0.0 if randf() < 0.5 else PI
		add_child(p)
		peds.append(p)

	var music := AudioStreamPlayer.new()
	music.stream = load("res://music.wav")
	music.volume_db = -8.0
	add_child(music)
	music.finished.connect(music.play)
	music.play()
	coin = AudioStreamPlayer.new()
	coin.stream = load("res://coin.wav")
	add_child(coin)

	engine = AudioStreamPlayer.new()
	engine.stream = load("res://engine.wav")
	engine.volume_db = -14.0
	add_child(engine)
	engine.finished.connect(engine.play)

	var file := FileAccess.open("user://save.dat", FileAccess.READ)
	if file:
		money = file.get_32()

	player = CharacterBody3D.new()
	box(player, Vector3(0.8, 1.2, 0.5), Vector3(0, 0, 0), Color(0.1, 0.8, 1.0))
	box(player, Vector3(0.5, 0.5, 0.5), Vector3(0, 0.9, 0), Color(0.9, 0.7, 0.55))
	shape(player, Vector3(0.8, 2.0, 0.6), Vector3(0, 0.1, 0))
	player.position = Vector3(BLOCK, 1.0, BLOCK)
	add_child(player)

	camera = Camera3D.new()
	camera.far = 2500.0
	add_child(camera)
	marker = box(self, Vector3(4, 60, 4), road_point(), Color(1, 0.85, 0), true)
	time_left = 30.0 + player.position.distance_to(marker.position) / 15.0

	var layer := CanvasLayer.new()
	hud = Label.new()
	hud.position = Vector2(40, 30)
	hud.add_theme_font_size_override("font_size", 36)
	hud.add_theme_constant_override("outline_size", 10)
	layer.add_child(hud)
	radar = Control.new()
	radar.position = Vector2(1580, 30)
	radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar.draw.connect(draw_radar)
	layer.add_child(radar)
	add_child(layer)
	add_button(layer, "LEFT", KEY_A, Vector2(60, 800))
	add_button(layer, "RIGHT", KEY_D, Vector2(300, 800))
	add_button(layer, "GO", KEY_W, Vector2(1640, 600))
	add_button(layer, "BACK", KEY_S, Vector2(1640, 830))
	add_button(layer, "JUMP\nBRAKE", KEY_SPACE, Vector2(1400, 830))
	add_button(layer, "RUN", KEY_SHIFT, Vector2(1400, 600))
	add_button(layer, "CAR", KEY_E, Vector2(1640, 370))

func key(k: int) -> float:
	return 1.0 if Input.is_physical_key_pressed(k) or k in fingers.values() else 0.0

func add_button(layer: CanvasLayer, text: String, code: int, pos: Vector2) -> void:
	var b := ColorRect.new()
	b.position = pos
	b.size = Vector2(210, 200)
	b.color = Color(0, 0, 0, 0.4)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = text
	l.size = b.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 40)
	b.add_child(l)
	layer.add_child(b)
	buttons[code] = Rect2(pos, b.size)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if not event.pressed:
			fingers.erase(event.index)
			return
		for code in buttons:
			if buttons[code].has_point(event.position):
				fingers[event.index] = code
				if code == KEY_E:
					toggle_car()
	if event is InputEventScreenDrag and not fingers.has(event.index):
		yaw -= event.relative.x * 0.005
		pitch = clamp(pitch - event.relative.y * 0.005, -1.2, 0.2)

func toggle_car() -> void:
	if car:
		player.position = car.position + car.transform.basis.x * 3.0
		player.visible = true
		car = null
		speed = 0.0
		return
	for c in cars:
		if c.position.distance_to(player.position) < 5.0:
			car = c
			player.visible = false
			wanted = min(wanted + 1, 5)
			return

func _physics_process(delta: float) -> void:
	var turn := key(KEY_A) - key(KEY_D)
	var drive := key(KEY_W) - key(KEY_S)
	if car:
		speed = clamp(speed + drive * 25.0 * delta, -12.0, 55.0)
		speed *= pow(0.1 if key(KEY_SPACE) > 0.0 else 0.8, delta)
		car.rotation.y += turn * 1.8 * delta * clamp(speed / 12.0, -1.0, 1.0)
		car.velocity = -car.transform.basis.z * speed
		car.move_and_slide()
		if car.get_slide_collision_count() > 0:
			var hit := car.get_slide_collision(0).get_collider()
			if absf(speed) > 15.0:
				health -= absf(speed) * 0.2
				if hit is CharacterBody3D:
					wanted = min(wanted + 1, 5)
			speed *= 0.5
		player.position = car.position
	else:
		var move := Vector3(-turn, 0, -drive).rotated(Vector3.UP, yaw).normalized()
		var pace := 14.0 if key(KEY_SHIFT) > 0.0 else 7.0
		player.velocity.x = move.x * pace
		player.velocity.z = move.z * pace
		player.velocity.y -= 25.0 * delta
		if player.is_on_floor() and key(KEY_SPACE) > 0.0:
			player.velocity.y = 9.0
		player.move_and_slide()
		if move.length() > 0.1:
			player.rotation.y = atan2(-move.x, -move.z)

	for c in cars:
		if c == car or c.position.distance_to(player.position) > 300.0:
			continue
		c.velocity = -c.transform.basis.z * 10.0
		c.move_and_slide()
		if c.get_slide_collision_count() > 0 or c.position.z < 8.0 or c.position.z > SIZE - 8.0:
			c.rotation.y += PI

	for p in peds:
		p.position -= p.transform.basis.z * 2.0 * delta
		if p.position.z < 8.0 or p.position.z > SIZE - 8.0:
			p.rotation.y += PI

	time_left -= delta
	if time_left <= 0.0:
		new_mission()

	if car:
		if not engine.playing:
			engine.play()
		engine.pitch_scale = 0.7 + absf(speed) / 30.0
		for p in peds:
			if absf(speed) > 8.0 and p.position.distance_to(car.position) < 2.5:
				p.position = road_point() + Vector3(8, -1, 0)
				wanted = mini(wanted + 1, 5)
	else:
		engine.stop()

	radar.queue_redraw()
	update_police(delta)

	if player.position.distance_to(marker.position) < 8.0:
		money += 500 + int(time_left) * 5
		coin.play()
		new_mission()

	if health <= 0.0:
		if car:
			toggle_car()
		player.position = Vector3(BLOCK, 1, BLOCK)
		health = 100.0
		wanted = 0
		money = maxi(money - 250, 0)

	var target: Vector3 = player.position + Vector3(0, 2, 0)
	var back := Vector3(0, 0, 14.0 if car else 8.0).rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, car.rotation.y if car else yaw)
	camera.position = target + back
	camera.position.y = maxf(camera.position.y, 1.0)
	camera.look_at(target)

	hour = fmod(hour + delta / 20.0, 24.0)
	sun.rotation = Vector3(-(hour - 6.0) / 24.0 * TAU, 0.5, 0)
	sun.light_energy = clampf(sin((hour - 6.0) / 24.0 * TAU), 0.05, 1.0)
	hud.text = "TIME %d s\n" % int(time_left)
	hud.text += "HP %d   $%d   WANTED %s   %02d:00\nDistance to mission: %d m\nSwipe the screen to look around" % [health, money, "*".repeat(wanted), int(hour), int(player.position.distance_to(marker.position))]

func update_police(delta: float) -> void:
	while cops.size() < wanted:
		var p := player.position + Vector3(0, 0, 90).rotated(Vector3.UP, randf() * TAU)
		p.x = clampf(roundf(p.x / BLOCK) * BLOCK, BLOCK, SIZE - BLOCK)
		p.z = clampf(p.z, 10.0, SIZE - 10.0)
		p.y = 1.0
		cops.append(make_car(p, Color(0.1, 0.2, 1.0)))
	var near := false
	for c in cops:
		var to: Vector3 = player.position - c.position
		to.y = 0
		if to.length() < 80.0:
			near = true
		if to.length() > 3.0:
			c.look_at(c.position + to)
			c.velocity = to.normalized() * (12.0 + wanted * 4.0)
			c.move_and_slide()
		if to.length() < 6.0:
			health -= 8.0 * delta
	calm = 0.0 if near else calm + delta
	if wanted > 0 and calm > 10.0:
		wanted -= 1
		calm = 0.0
		cops.pop_back().queue_free()

func textured(img: Image, scale: float) -> StandardMaterial3D:
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	return m

func facade(tone: Color) -> StandardMaterial3D:
	var id := "f" + str(tone)
	if not mats.has(id):
		var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
		img.fill(tone)
		for x in 4:
			for y in 4:
				var glass := Color(1.0, 0.85, 0.5) if randf() < 0.2 else Color(0.15, 0.3, 0.45)
				img.fill_rect(Rect2i(x * 32 + 6, y * 32 + 6, 20, 22), glass)
		mats[id] = textured(img, 1.0 / 16.0)
		mats[id].metallic = 0.35
		mats[id].roughness = 0.25
	return mats[id]

func noisy(tone: Color) -> StandardMaterial3D:
	var id := "n" + str(tone)
	if not mats.has(id):
		var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
		for x in 128:
			for y in 128:
				img.set_pixel(x, y, tone.darkened(randf() * 0.3))
		mats[id] = textured(img, 0.125)
	return mats[id]

func ball(parent: Node, radius: float, pos: Vector3, color: Color) -> void:
	var mi := box(parent, Vector3.ONE, pos, color)
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	mi.mesh = mesh

func tree(pos: Vector3) -> void:
	box(self, Vector3(0.6, 3, 0.6), pos + Vector3(0, 1.5, 0), Color(0.35, 0.22, 0.1))
	ball(self, 2.2, pos + Vector3(0, 4.2, 0), Color(0.1, 0.4, 0.15))

func lamp(pos: Vector3) -> void:
	box(self, Vector3(0.25, 6, 0.25), pos + Vector3(0, 3, 0), Color(0.2, 0.2, 0.2))
	box(self, Vector3(0.9, 0.3, 0.9), pos + Vector3(0, 6, 0), Color(1, 0.85, 0.5), true)

func person(shirt: Color) -> Node3D:
	var n := Node3D.new()
	for x in [-0.2, 0.2]:
		box(n, Vector3(0.25, 0.8, 0.25), Vector3(x, 0.4, 0), Color(0.15, 0.15, 0.3))
	box(n, Vector3(0.7, 0.8, 0.4), Vector3(0, 1.2, 0), shirt)
	ball(n, 0.28, Vector3(0, 1.9, 0), Color(0.9, 0.7, 0.55))
	return n

func new_mission() -> void:
	marker.position = road_point()
	time_left = 30.0 + player.position.distance_to(marker.position) / 15.0
	var file := FileAccess.open("user://save.dat", FileAccess.WRITE)
	if file:
		file.store_32(money)

func draw_radar() -> void:
	var k := 300.0 / SIZE
	radar.draw_rect(Rect2(0, 0, 300, 300), Color(0, 0, 0, 0.5))
	radar.draw_circle(Vector2(marker.position.x, marker.position.z) * k, 7, Color.YELLOW)
	for c in cops:
		radar.draw_circle(Vector2(c.position.x, c.position.z) * k, 5, Color.RED)
	radar.draw_circle(Vector2(player.position.x, player.position.z) * k, 6, Color.CYAN)

func shiny(color: Color, metal: float, rough: float) -> StandardMaterial3D:
	var id := "s" + str(color) + str(metal)
	if not mats.has(id):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.metallic = metal
		m.roughness = rough
		mats[id] = m
	return mats[id]
