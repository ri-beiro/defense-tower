class_name SceneryBuilder
extends RefCounted
## Construções, plantas e formações de cada mundo, assentadas no relevo ao redor da pista
## (mais densas perto dela: dá velocidade). Cada tipo é uma malha do MeshKit em MultiMesh,
## dividido em quadrantes para o que está atrás da câmera não ser desenhado.

const FLOATING := {"balloon": Vector2(6, 46), "float_island": Vector2(-14, 34), "outpost": Vector2(-12, 14)}
const CHUNK := 340.0

static var _cache := {}

var tb: TrackBuilder
var track: TrackData
var ter: TerrainBuilder
var world: Dictionary
var root: Node3D
var rng := RandomNumberGenerator.new()
var quality := "medium"
var mat: ShaderMaterial
var g0: Color; var g1: Color; var g2: Color; var g3: Color     # chão: baixo, médio, alto, penhasco
var edge: Color; var rail: Color; var hot: Color; var deck: Color
var count := 0


func build(t: TrackData, builder: TrackBuilder, terrain: TerrainBuilder, w: Dictionary, parent: Node3D, q := "medium") -> void:
	track = t
	tb = builder
	ter = terrain
	world = w
	quality = q
	rng.seed = hash(t.id + "cenario")
	root = Node3D.new()
	root.name = "Scenery"
	parent.add_child(root)
	_palette()
	mat = prop_material(w)
	for p in w.props:
		_place(String(p[0]), int(p[1]), float(p[2]), float(p[3]), Vector2(float(p[4]), float(p[5])))
	if w.has("rocks"):
		_asteroids(w.rocks)


static func prop_material(w: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/world/world_prop.gdshader")
	m.set_shader_parameter("noise_tex", load("res://assets/textures/world_noise.png"))
	m.set_shader_parameter("rim_col", Color(String(w.sky.mid)))
	m.set_shader_parameter("night", clampf(1.15 - Color(String(w.sky.hor)).get_luminance() * 1.1, 0.25, 1.0))
	m.set_shader_parameter("strata", float(w.ground.get("strata", 0.0)))
	return m


func _palette() -> void:
	var cs: Array = world.ground.get("cols", ["4a4066", "6a5a8a", "a08ac0", "3a3050"])
	g0 = Color(String(cs[0]))
	g1 = Color(String(cs[1]))
	g2 = Color(String(cs[2]))
	g3 = Color(String(cs[3]))
	deck = Color(String(world.road[0]))
	edge = Color(String(world.road[3]))
	rail = Color(String(world.road[4]))
	hot = Color(String(world.road[5]))


func _place(kind: String, n: int, dmin: float, dmax: float, scl: Vector2) -> void:
	n = maxi(2, int(n * (1.5 if quality == "high" else (1.2 if quality == "medium" else 0.6))))
	var fl: bool = FLOATING.has(kind)
	var chunks := {}
	var land: bool = ter.sea > -INF and not ["seastack", "boat", "lamp", "billboard", "tower_block", "hoop_stand", "prism", "neon_tower"].has(kind)
	var vegetal: bool = ["palm", "pine", "puff_tree", "hut", "tent", "windmill", "cactus", "mushroom"].has(kind)
	for i in n:
		for _try in 14:
			var d := track.length * (float(i) + rng.randf()) / n
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var f := track.frame(d)
			var off := dmin + (dmax - dmin) * pow(rng.randf(), 2.1)
			var out := Vector3(f.basis.x.x, 0, f.basis.x.z).normalized()
			var p := f.origin + out * side * off
			var s := rng.randf_range(scl.x, scl.y)
			var near := tb.nearest(p.x, p.z, 1 + int(dmin / 40.0))
			if near.x < dmin * 0.92:
				continue
			# peças grandes só longe da pista (o tamanho cresce com a distância)
			s = lerpf(scl.x, s, clampf((near.x - dmin) / maxf(10.0, (dmax - dmin) * 0.35), 0.0, 1.0))
			if fl:
				var h: Vector2 = FLOATING[kind]
				var lift := maxf(0.0, 26.0 - near.x) * 0.4
				p.y = near.y + rng.randf_range(h.x, h.y) + lift
				if ter.active():
					p.y = maxf(p.y, ter.surface(p.x, p.z) + 16.0)
			else:
				var gy := ter.height(p.x, p.z)
				if land and gy < ter.sea + 0.6:
					continue
				if kind == "seastack" or kind == "boat":
					if gy > ter.sea - 0.5:
						continue
					gy = ter.sea - (1.5 if kind == "seastack" else 0.0)
				elif gy < ter.sea:
					gy = maxf(gy, ter.sea - 3.0)
				if vegetal and ter.slope(p.x, p.z) > 0.75:
					continue
				if kind == "boat" or kind == "seastack":
					p.y = gy
				else:
					p.y = gy - 0.6 - (5.0 if ter.kind == "clouds" else 0.0) - ter.slope(p.x, p.z) * 2.0
			var yaw := rng.randf() * TAU
			if kind in ["billboard", "lamp"]:
				yaw = atan2(-out.x * side, -out.z * side) + (0.5 * side if kind == "billboard" else 0.0)
			elif kind == "hoop_stand":
				yaw = atan2(f.basis.z.x, f.basis.z.z)
			var b := Basis(Vector3.UP, yaw)
			if ["spire", "seastack", "crystal", "ice_shard", "palm", "coral"].has(kind):
				b = b * Basis(Vector3.RIGHT, rng.randf_range(-0.10, 0.10))
			var key := Vector2i(int(floor(p.x / CHUNK)), int(floor(p.z / CHUNK)))
			if not chunks.has(key):
				chunks[key] = []
			chunks[key].append(Transform3D(b.scaled(Vector3(s, s * rng.randf_range(0.88, 1.18), s)), p))
			count += 1
			break
	var mesh := mesh_of(kind)
	# poucos por quadrante → junta tudo (menos draw calls)
	if n < 30:
		var all := []
		for k in chunks:
			all.append_array(chunks[k])
		chunks = {Vector2i.ZERO: all}
	for k in chunks:
		_mm(mesh, mat, chunks[k], kind)


func _mm(mesh: Mesh, m: Material, xs: Array, nm: String) -> void:
	if xs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = "P_" + nm
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Asteroides (mundos sem chão): pequenos perto da pista, enormes longe.
func _asteroids(r: Dictionary) -> void:
	var c := Color(String(r.col))
	for v in 3:
		var k := MeshKit.new()
		k.boulder(1.0, [0.8, 0.62, 0.95][v], 14, 0.34, 40 + v * 7, c.darkened(0.45), c.lightened(0.12))
		var mesh := k.commit()
		var chunks := {}
		var n := int(float(r.n) / 3.0 * (1.0 if quality == "high" else (0.8 if quality == "medium" else 0.5)))
		for i in n:
			var f := track.frame(track.length * (i + rng.randf()) / n)
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var q := pow(rng.randf(), 1.8)
			var s := lerpf(1.6, float(r.big), q) * rng.randf_range(0.6, 1.2)
			var off := float(r.near) + s * 1.6 + q * 280.0
			var p := f.origin + f.basis.x * side * off + Vector3.UP * rng.randf_range(-0.55, 0.32) * (24.0 + off * 0.6)
			var nr := tb.nearest(p.x, p.z, 2)
			if Vector2(nr.x, p.y - nr.y).length() < TrackBuilder.RAIL_OUT + s * 1.7 + 4.0:
				continue
			var key := Vector2i(int(floor(p.x / CHUNK)), int(floor(p.z / CHUNK)))
			if not chunks.has(key):
				chunks[key] = []
			chunks[key].append(Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf()) ).scaled(Vector3.ONE * s), p))
			count += 1
		for key in chunks:
			_mm(mesh, mat, chunks[key], "asteroide")


# ───────────────────── modelos ─────────────────────

func mesh_of(kind: String) -> ArrayMesh:
	var key := "%s|%s" % [kind, track.id]
	if _cache.has(key):
		return _cache[key]
	if _cache.size() > 24:
		_cache.clear()
	var k := MeshKit.new()
	call("_m_" + kind, k)
	var m := k.commit()
	_cache[key] = m
	return m


const T := Transform3D.IDENTITY


func _up(x: float, y: float, z: float, yaw := 0.0) -> Transform3D:
	return MeshKit.at(x, y, z, yaw)


func _tilt(p: Vector3, yaw: float, lean: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, lean), p)


# — formações naturais —

func _m_spire(k: MeshKit) -> void:
	k.rock([Vector2(6.2, -3), Vector2(4.6, 3), Vector2(3.9, 8), Vector2(4.4, 12), Vector2(3.2, 17), Vector2(3.5, 21), Vector2(2.5, 25), Vector2(1.6, 27.5), Vector2(0.05, 28.5)], 13, 0.2, 3, g3.darkened(0.15), g2.lerp(g3, 0.35))
	k.rock([Vector2(4.4, -3), Vector2(3.0, 3), Vector2(2.7, 8), Vector2(2.9, 11), Vector2(1.7, 14.5), Vector2(0.05, 15.6)], 11, 0.22, 9, g3.darkened(0.1), g1, MeshKit.ROCK, _up(5.6, 0, 2.2))
	k.boulder(2.4, 0.7, 10, 0.25, 4, g3, g1, MeshKit.ROCK, _up(-4.6, 0.6, 3.6))


func _m_seastack(k: MeshKit) -> void:
	var rk := g3 if world.has("water") else g1
	k.rock([Vector2(7.6, -4), Vector2(6.0, 1), Vector2(4.7, 5), Vector2(5.4, 10), Vector2(6.2, 14), Vector2(6.0, 16)], 13, 0.16, 5, rk.darkened(0.3), rk.lightened(0.08))
	k.rock([Vector2(6.5, 15.2), Vector2(6.8, 16.4), Vector2(5.0, 17.6), Vector2(0.05, 18.4)], 13, 0.1, 5, g1, g1.lerp(g2, 0.4), MeshKit.ROCK)
	for i in 4:
		var a := i * 1.7
		k.boulder(1.9 + (i % 2) * 0.9, 0.85, 8, 0.15, i, g1.darkened(0.15), g1.lightened(0.15), MeshKit.LEAF, _up(cos(a) * 3.2, 18.4, sin(a) * 3.2))
	k.rock([Vector2(3.2, -4), Vector2(2.4, 1), Vector2(2.0, 4), Vector2(0.05, 6)], 9, 0.2, 8, rk.darkened(0.3), rk, MeshKit.ROCK, _up(8.4, 0, 1.5))


func _m_float_island(k: MeshKit) -> void:
	var rk := g3.lerp(Color("8a7088"), 0.4)
	k.rock([Vector2(0.05, -15), Vector2(2.4, -11), Vector2(4.6, -7), Vector2(8.6, -2.5), Vector2(10.4, 0), Vector2(10.0, 0.8)], 15, 0.18, 21, rk.darkened(0.3), rk.lightened(0.06))
	k.rock([Vector2(10.3, 0.2), Vector2(10.5, 1.0), Vector2(8.0, 1.9), Vector2(0.05, 2.5)], 15, 0.10, 21, Color("4cae68"), Color("8fe08a"), MeshKit.ROCK)
	for i in 6:
		var a := i * 1.05 + 0.4
		var r := 3.4 + (i % 3) * 2.0
		var h := 3.0 + (i % 3)
		k.cyl(0.34, 0.24, h, 7, Color("8a5a44"), Vector2.ZERO, _up(cos(a) * r, 1.6, sin(a) * r))
		k.boulder(2.1 + (i % 2) * 0.7, 0.92, 9, 0.12, i, Color("3f9e62"), hot.lerp(Color("a8f09a"), 0.65), MeshKit.LEAF, _up(cos(a) * r, 2.6 + h, sin(a) * r))
	k.rbox(3.6, 2.6, 3.0, 0.5, rail, Vector2(0, 1), _up(0, 2.0, 0, 0.4))
	k.lathe([Vector2(3.1, 4.4), Vector2(2.2, 5.6), Vector2(0.3, 6.6), Vector2(0.01, 6.7)], 14, hot)


func _m_basalt(k: MeshKit) -> void:
	for i in 12:
		var a := i * 2.4
		var r := sqrt(float(i)) * 1.75
		var h := 11.0 - r * 1.5 + (i * 7 % 5) * 0.9
		k.lathe([Vector2(1.25, -3), Vector2(1.2, h - 0.25), Vector2(1.0, h), Vector2(0.01, h + 0.03)], 6, g3.lightened(0.05 + 0.02 * (i % 4)), Vector2(0, MeshKit.ROCK), _up(cos(a) * r, 0, sin(a) * r, i))


func _m_vent(k: MeshKit) -> void:
	k.rock([Vector2(10, -3), Vector2(6.6, 3), Vector2(4.2, 8), Vector2(2.9, 11.5), Vector2(2.3, 12.4)], 15, 0.14, 12, g3.darkened(0.1), g2)
	k.lathe([Vector2(2.3, 12.4), Vector2(1.7, 11.4), Vector2(0.01, 11.3)], 14, Color("ff6a1a"), Vector2(1.5, 0))
	for i in 3:
		var a := i * 2.1 + 0.4
		var pts := []
		for s in 6:
			var t := s / 5.0
			var r := lerpf(2.6, 8.8, t)
			pts.append(Vector3(cos(a + sin(t * 5.0) * 0.12) * r, lerpf(12.2, -0.5, pow(t, 0.62)), sin(a + sin(t * 5.0) * 0.12) * r))
		k.tube(pts, 0.42, 0.75, 6, Color("ff7a1e"), Vector2(1.2, 0))


func _m_crystal(k: MeshKit) -> void:
	var c := edge
	k.crystal(2.1, 17.0, 6, c.darkened(0.45), c.lightened(0.1), _up(0, -1.5, 0))
	for i in 6:
		var a := i * 1.047 + 0.3
		var h := 6.0 + (i * 5 % 4) * 1.7
		k.crystal(0.9 + (i % 3) * 0.3, h, 6, c.darkened(0.5), (c if i % 2 == 0 else hot).lightened(0.12), _tilt(Vector3(cos(a) * 1.7, -1.0, sin(a) * 1.7), -a, -0.42 - (i % 2) * 0.2))
	k.boulder(4.0, 0.4, 11, 0.2, 7, g3, g1)


func _m_ice_shard(k: MeshKit) -> void:
	for i in 5:
		var a := i * 1.3
		var h: float = [13.0, 9.0, 7.0, 8.0, 5.0][i]
		k.crystal(1.5 + (i % 2) * 0.4, h, 5, Color("7fb4e8"), Color("eefaff"), _tilt(Vector3(cos(a) * 1.6 * signf(i), -1.2, sin(a) * 1.6 * signf(i)), -a, -0.3 * signf(i)), 0.10)
	k.boulder(4.2, 0.35, 11, 0.12, 3, Color("a8c4ea"), Color("ffffff"))


func _m_crystal_arch(k: MeshKit) -> void:
	for sd: float in [-1.0, 1.0]:
		for i in 5:
			var t := i / 4.0
			var a := t * PI * 0.46
			k.crystal(3.0 - t * 1.3, 11.0 - t * 2.0, 6, edge.darkened(0.45), edge.lightened(0.1), _tilt(Vector3(sd * (15.0 * cos(a)), 15.0 * sin(a) * 1.35 - 2.0, 0), 0.0 if sd > 0 else PI, 0.12 + a * 0.95), 0.3)
	k.boulder(6.0, 0.4, 11, 0.2, 5, g3, g1, MeshKit.ROCK, _up(15, 0, 0))
	k.boulder(6.0, 0.4, 11, 0.2, 6, g3, g1, MeshKit.ROCK, _up(-15, 0, 0))


# — plantas —

func _m_palm(k: MeshKit) -> void:
	var pts := []
	for s in 7:
		var t := s / 6.0
		pts.append(Vector3(t * t * 3.4, t * 14.0 - 0.8, 0))
	k.tube(pts, 0.62, 0.36, 8, Color("9a6a48"), Vector2.ZERO, T, Color("c89a68"))
	var top := Vector3(3.4, 13.2, 0)
	for i in 9:
		var a := i * TAU / 9.0
		k.frond(6.6, 1.0, 3.6 + (i % 3) * 0.9, Color("2f9e62").lerp(Color("7fd86a"), (i % 3) * 0.4), Transform3D(Basis(Vector3.UP, a), top))
	for i in 3:
		k.ball(0.5, 8, Color("b8703a"), Vector2.ZERO, MeshKit.at(top.x + cos(i * 2.1) * 0.6, top.y - 0.45, sin(i * 2.1) * 0.6))


func _m_pine(k: MeshKit) -> void:
	k.cyl(0.55, 0.4, 4.0, 7, Color("6a4a42"), Vector2.ZERO, _up(0, -1, 0))
	var g := Color("1f6a62")
	for i in 4:
		var y := 2.2 + i * 3.0
		var r := 4.0 - i * 0.86
		k.lathe([Vector2(r * 0.55, y + 0.35), Vector2(r, y), Vector2(r * 0.94, y + 0.45), Vector2(r * 0.42, y + 2.9), Vector2(0.3, y + 4.1)], 10, g.lightened(0.04 * i), Vector2(0, MeshKit.LEAF), T)
		k.lathe([Vector2(r * 0.70, y + 1.75), Vector2(r * 0.62, y + 2.25), Vector2(r * 0.36, y + 3.3), Vector2(0.05, y + 4.4)], 10, Color("dcebfa"), Vector2(0, MeshKit.LEAF), T)


func _m_puff_tree(k: MeshKit) -> void:
	k.tube([Vector3(0, -1, 0), Vector3(0.3, 2.5, 0), Vector3(-0.2, 5, 0.2), Vector3(0, 7.5, 0)], 0.7, 0.4, 7, Color("7a5a8a"), Vector2.ZERO, T, Color("b894c8"))
	var c0 := Color("ff9ed0")
	var c1 := Color("ffe4f6")
	for p in [[0.0, 10.0, 0.0, 4.0], [2.8, 8.6, 0.8, 2.6], [-2.6, 8.9, -0.9, 2.7], [0.5, 8.4, -2.8, 2.4], [-0.4, 8.3, 2.7, 2.5]]:
		k.boulder(p[3], 0.86, 12, 0.10, int(p[0] * 10), c0, c1, MeshKit.LEAF, _up(p[0], p[1], p[2]))


func _m_cactus(k: MeshKit) -> void:
	var g := Color("3fa07a")
	var g_ := Color("8fd89a")
	k.lathe([Vector2(1.05, -1), Vector2(1.25, 4), Vector2(1.15, 9), Vector2(0.75, 10.6), Vector2(0.01, 11.1)], 11, g, Vector2.ZERO, T, g_)
	for sd in [[1.0, 3.6, 4.2], [-1.0, 5.2, 3.0]]:
		k.tube([Vector3(sd[0] * 0.8, sd[1], 0), Vector3(sd[0] * 2.2, sd[1] + 0.1, 0), Vector3(sd[0] * 2.9, sd[1] + 1.0, 0), Vector3(sd[0] * 3.0, sd[1] + sd[2], 0)], 0.72, 0.66, 9, g, Vector2.ZERO, T, g_)
		k.ball(0.67, 9, g_, Vector2.ZERO, _up(sd[0] * 3.0, sd[1] + sd[2], 0))
	k.ball(0.55, 8, Color("ff6fa8"), Vector2(0.15, 0), _up(0, 11.2, 0))
	k.boulder(1.6, 0.6, 9, 0.2, 2, g3, g2, MeshKit.ROCK, _up(2.6, -0.2, 1.6))


func _m_mushroom(k: MeshKit) -> void:
	for m in [[0.0, 0.0, 1.0], [3.6, 1.4, 0.55], [-2.8, 2.2, 0.42]]:
		var s: float = m[2]
		var x := Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3(m[0], -0.5, m[1]))
		k.lathe([Vector2(1.3, -1), Vector2(0.85, 3), Vector2(0.75, 8), Vector2(1.1, 10.4)], 10, Color("8f86d8"), Vector2(0.10, 0), x, Color("d8d0ff"))
		k.lathe([Vector2(1.0, 10.2), Vector2(4.6, 9.6), Vector2(5.0, 9.9)], 16, edge.lightened(0.2), Vector2(0.75, 0), x)
		k.lathe([Vector2(5.0, 9.9), Vector2(4.9, 10.9), Vector2(3.9, 12.8), Vector2(2.0, 14.1), Vector2(0.01, 14.6)], 16, hot.darkened(0.35), Vector2(0.10, 0), x, hot)
		for i in 6:
			var a := i * 1.047
			k.ball(0.55, 7, edge.lightened(0.35), Vector2(0.9, 0), x * _up(cos(a) * 3.3, 13.1, sin(a) * 3.3), 0.5)


func _m_coral(k: MeshKit) -> void:
	var c := [Color("ff7a8a"), Color("ffb05a"), Color("d86ad8")]
	for i in 3:
		var a := i * 2.1
		var base := Vector3(cos(a) * 1.7, -1, sin(a) * 1.7)
		var cc: Color = c[i]
		k.tube([base, base + Vector3(cos(a) * 0.5, 3.4, sin(a) * 0.5), base + Vector3(cos(a) * 1.4, 7.5, sin(a) * 1.4)], 0.85, 0.5, 8, cc.darkened(0.25), Vector2.ZERO, T, cc.lightened(0.2))
		for j in 3:
			var b := a + (j - 1) * 1.1
			var p := base + Vector3(cos(a) * 0.9, 3.6 + j * 1.1, sin(a) * 0.9)
			var e := p + Vector3(cos(b) * 2.6, 3.2, sin(b) * 2.6)
			k.tube([p, p + Vector3(cos(b) * 1.6, 0.9, sin(b) * 1.6), e], 0.55, 0.42, 7, cc.darkened(0.1), Vector2.ZERO, T, cc.lightened(0.25))
			k.ball(0.62, 7, cc.lightened(0.35), Vector2(0.12, 0), _up(e.x, e.y, e.z))
	k.boulder(3.6, 0.4, 10, 0.2, 4, g3, g0)


# — cidade e indústria —

func _m_skyscraper(k: MeshKit) -> void:
	var body := deck.lerp(Color("5a6a92"), 0.45)
	k.rbox(15, 4, 15, 2.0, body.darkened(0.3), Vector2.ZERO, _up(0, -2, 0))
	k.rbox(12, 34, 12, 2.6, body, Vector2(0, MeshKit.WIN), _up(0, 2, 0))
	k.rbox(12.5, 0.9, 12.5, 2.7, edge, Vector2(0.9, 0), _up(0, 20, 0))
	k.rbox(8.6, 14, 8.6, 2.0, body.lightened(0.12), Vector2(0, MeshKit.WIN), _up(0, 36, 0))
	k.rbox(9.0, 0.7, 9.0, 2.0, hot, Vector2(0.9, 0), _up(0, 49.6, 0))
	k.cyl(0.35, 0.12, 9.0, 6, rail, Vector2.ZERO, _up(1.6, 50, 0))
	k.ball(0.55, 8, Color("ff4a4a"), Vector2(1.4, 0), _up(1.6, 59, 0))
	k.rbox(3.2, 2.0, 3.2, 0.6, body.darkened(0.15), Vector2.ZERO, _up(-1.8, 50, 1))


func _m_tower_block(k: MeshKit) -> void:
	var c := rail.lerp(g1, 0.25)
	k.rbox(14, 3, 11, 1.5, c.darkened(0.35), Vector2.ZERO, _up(0, -2, 0))
	k.lathe([Vector2(5.2, 1), Vector2(5.0, 17), Vector2(4.2, 19), Vector2(0.01, 20)], 18, c, Vector2(0, MeshKit.WIN), _up(-2.2, 0, 0))
	k.lathe([Vector2(5.4, 17.2), Vector2(5.4, 17.8)], 18, edge, Vector2(1.1, 0), _up(-2.2, 0, 0))
	k.rbox(7.5, 12, 8.5, 1.8, c.darkened(0.08), Vector2(0, MeshKit.WIN), _up(4.2, 1, 0))
	k.rbox(5.0, 0.5, 6.0, 1.0, hot, Vector2(0.7, 0), _up(4.2, 13, 0))


func _m_neon_tower(k: MeshKit) -> void:
	var c := deck.darkened(0.15)
	k.lathe([Vector2(6.0, -2), Vector2(4.2, 1.5), Vector2(2.9, 9), Vector2(2.6, 22), Vector2(3.8, 27), Vector2(3.8, 29), Vector2(2.2, 31.5), Vector2(0.01, 32.2)], 16, c, Vector2.ZERO, T, c.lightened(0.18))
	for i in 5:
		k.torus(3.2 - (0.2 if i > 0 else 0.0), 0.22, 22, 6, edge if i % 2 == 0 else hot, Vector2(1.5, 0), _up(0, 7.0 + i * 3.6, 0))
	k.torus(6.2, 0.3, 30, 6, hot, Vector2(1.5, 0), _up(0, 28, 0))
	for i in 4:
		var a := i * PI * 0.5
		k.tube([Vector3(cos(a) * 3.6, 28, sin(a) * 3.6), Vector3(cos(a) * 6.2, 28, sin(a) * 6.2)], 0.18, 0.18, 5, rail)
	k.cyl(0.3, 0.08, 7, 6, rail, Vector2.ZERO, _up(0, 32, 0))
	k.ball(0.6, 8, edge, Vector2(1.6, 0), _up(0, 39, 0))


func _m_dome(k: MeshKit) -> void:
	k.lathe([Vector2(10.5, -2), Vector2(10.2, 2.0), Vector2(9.4, 2.8)], 26, rail.darkened(0.08), Vector2(0, MeshKit.WIN))
	var p := []
	for i in 8:
		var a := PI * 0.5 * i / 7.0
		p.append(Vector2(maxf(0.01, cos(a) * 9.3), 2.8 + sin(a) * 7.6))
	k.lathe(p, 26, edge.lerp(Color("e8f8ff"), 0.45).darkened(0.12), Vector2(0.10, MeshKit.CRYSTAL))
	for i in 6:
		var a := i * TAU / 6.0
		var pts := []
		for s in 7:
			var b := PI * 0.5 * s / 6.0
			pts.append(Vector3(cos(a) * cos(b) * 9.45, 2.8 + sin(b) * 7.75, sin(a) * cos(b) * 9.45))
		k.tube(pts, 0.26, 0.2, 5, rail)
	k.torus(9.6, 0.3, 28, 6, hot, Vector2(1.0, 0), _up(0, 2.7, 0))
	k.rbox(4.2, 3.4, 5, 0.8, rail, Vector2.ZERO, _up(0, -1, 10.5))
	k.rbox(2.4, 2.4, 0.4, 0.2, edge, Vector2(1.0, 0), _up(0, -0.6, 13))
	k.cyl(0.25, 0.1, 5, 6, rail, Vector2.ZERO, _up(0, 10.4, 0))


func _m_antenna(k: MeshKit) -> void:
	k.lathe([Vector2(4.2, -2), Vector2(3.6, 1.6), Vector2(2.6, 2.4)], 16, rail.darkened(0.12), Vector2(0, MeshKit.WIN))
	k.lathe([Vector2(1.7, 2.2), Vector2(1.05, 12), Vector2(1.3, 14)], 12, rail)
	var x := _tilt(Vector3(0, 15.0, 0), 0.6, 0.62)
	k.lathe([Vector2(0.9, -1.4), Vector2(2.6, -0.4), Vector2(5.6, 1.6), Vector2(7.4, 4.2)], 22, rail, Vector2.ZERO, x)
	k.lathe([Vector2(7.4, 4.2), Vector2(5.4, 1.9), Vector2(2.4, 0.0), Vector2(0.01, -0.5)], 22, rail.darkened(0.16), Vector2.ZERO, x)
	k.torus(7.4, 0.22, 26, 6, edge, Vector2(1.2, 0), x * _up(0, 4.2, 0))
	for i in 3:
		var a := i * 2.094
		k.tube([Vector3(cos(a) * 5.0, 1.6, sin(a) * 5.0), Vector3(0, 7.2, 0)], 0.14, 0.14, 5, rail.darkened(0.2), Vector2.ZERO, x)
	k.ball(0.75, 10, hot, Vector2(1.5, 0), x * _up(0, 7.2, 0))


func _m_containers(k: MeshKit) -> void:
	var cs := [Color("e8553f"), Color("2f8fd0"), Color("f2b233"), Color("3fae7a"), Color("e8e8f0"), Color("8a5ad0")]
	var i := 0
	for p in [[0, 0, 0], [0, 0, 1], [0, 0, 2], [0, 1, 0], [0, 1, 1], [0, 2, 0], [1, 0, 0], [1, 0, 1], [1, 1, 0]]:
		var c: Color = cs[(i * 5 + 1) % 6]
		var x := _up(p[0] * 13.0 - 6.0 + (p[1] % 2) * 0.7, -1.0 + p[1] * 4.3, p[2] * 5.0 - 5.0)
		k.rbox(12, 4.2, 4.5, 0.35, c, Vector2.ZERO, x, 2, c.lightened(0.12))
		for r in 5:
			k.rbox(0.35, 3.4, 4.66, 0.1, c.darkened(0.22), Vector2.ZERO, x * _up(-4.6 + r * 2.3, 0.35, 0), 1)
		i += 1


func _m_crane(k: MeshKit) -> void:
	var c := Color("f2a92e")
	for sx in [-3.0, 3.0]:
		for sz in [-2.4, 2.4]:
			k.tube([Vector3(sx * 1.5, -2, sz * 1.5), Vector3(sx, 15, sz), Vector3(sx * 0.55, 30, sz * 0.55)], 0.5, 0.36, 6, c)
	for i in 4:
		var y := 4.0 + i * 7.0
		var s := lerpf(1.35, 0.62, i / 3.0)
		k.rbox(6.4 * s, 0.6, 5.2 * s, 0.25, c.darkened(0.12), Vector2.ZERO, _up(0, y, 0), 1)
	k.rbox(5.4, 4.2, 4.6, 0.8, rail, Vector2(0, MeshKit.WIN), _up(0, 29, 0))
	k.rbox(38, 1.7, 1.7, 0.4, c, Vector2.ZERO, _up(10, 34, 0), 1)
	k.rbox(6, 3.2, 3.2, 0.5, Color("4a5064"), Vector2.ZERO, _up(-8, 32.6, 0), 1)
	k.tube([Vector3(0, 40, 0), Vector3(27, 35.7, 0)], 0.16, 0.16, 5, rail)
	k.tube([Vector3(0, 40, 0), Vector3(-8, 35.7, 0)], 0.16, 0.16, 5, rail)
	k.cyl(0.6, 0.3, 7, 6, c, Vector2.ZERO, _up(0, 33.4, 0))
	k.tube([Vector3(22, 34, 0), Vector3(22, 17, 0)], 0.12, 0.12, 5, Color("3a4054"))
	k.rbox(7, 3.2, 3.6, 0.35, Color("2f8fd0"), Vector2.ZERO, _up(22, 13.6, 0), 1)
	for p in [Vector3(29, 36, 0), Vector3(0, 41, 0)]:
		k.ball(0.55, 8, Color("ff4a4a"), Vector2(1.5, 0), _up(p.x, p.y, p.z))


func _m_refinery(k: MeshKit) -> void:
	var c := rail.lerp(deck, 0.25)
	k.rbox(20, 2.4, 15, 1.4, c.darkened(0.4), Vector2.ZERO, _up(0, -1.8, 0))
	for t in [[-6.0, -3.0, 3.0, 13.0], [-6.0, 4.0, 2.4, 9.0], [1.0, -3.4, 2.2, 19.0]]:
		var r: float = t[2]
		var h: float = t[3]
		k.lathe([Vector2(r, 0), Vector2(r, h - r * 0.7), Vector2(r * 0.72, h - r * 0.2), Vector2(0.01, h)], 16, c, Vector2.ZERO, _up(t[0], 0.4, t[1]))
		k.torus(r + 0.08, 0.2, 18, 5, hot, Vector2(1.0, 0), _up(t[0], h * 0.55, t[1]))
	k.rbox(7, 8, 8, 1.0, c.darkened(0.1), Vector2(0, MeshKit.WIN), _up(6, 0.4, 2))
	k.cyl(0.7, 0.5, 24, 8, c.darkened(0.2), Vector2.ZERO, _up(5, 0, -5))
	k.ball(1.1, 9, Color("ff9a3a"), Vector2(1.6, 0), _up(5, 25, -5), 1.5)
	k.tube([Vector3(-6, 6, -3), Vector3(-2, 7.5, -3.4), Vector3(1, 7.5, -3.4)], 0.5, 0.5, 6, hot.darkened(0.1))
	k.tube([Vector3(-6, 5, 4), Vector3(0, 5.6, 3), Vector3(4, 5.6, 2)], 0.45, 0.45, 6, edge.darkened(0.15))


func _m_billboard(k: MeshKit) -> void:
	for sx in [-5.0, 5.0]:
		k.cyl(0.6, 0.45, 16, 8, deck, Vector2.ZERO, _up(sx, -2, 0))
	k.rbox(15, 8.6, 1.2, 0.5, deck.darkened(0.3), Vector2.ZERO, _up(0, 13, 0))
	k.rbox(14, 7.6, 0.3, 0.15, edge.darkened(0.25), Vector2(0.55, 0), _up(0, 13.5, 0.6), 1)
	k.rbox(6.4, 1.3, 0.3, 0.15, Color.WHITE, Vector2(0.9, 0), _up(-2.4, 18, 0.75), 1)
	k.rbox(9.6, 0.8, 0.3, 0.15, hot, Vector2(0.9, 0), _up(-0.8, 16.2, 0.75), 1)
	k.lathe([Vector2(1.5, 0), Vector2(1.5, 0.3), Vector2(0.01, 0.3)], 18, hot, Vector2(1.0, 0), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(4.4, 17.6, 0.7)))


func _m_lamp(k: MeshKit) -> void:
	k.lathe([Vector2(1.0, -2), Vector2(0.75, 0.4), Vector2(0.28, 1.4), Vector2(0.22, 13)], 9, deck.lightened(0.1))
	k.tube([Vector3(0, 13, 0), Vector3(0, 14.4, 0.7), Vector3(0, 14.7, 2.4)], 0.22, 0.18, 6, deck.lightened(0.1))
	k.ball(0.95, 12, hot.lightened(0.25), Vector2(1.5, 0), _up(0, 13.7, 2.6))
	k.lathe([Vector2(1.25, 14.1), Vector2(0.7, 14.8), Vector2(0.01, 15.0)], 12, deck, Vector2.ZERO, _up(0, 0, 2.6))


func _m_rod(k: MeshKit) -> void:
	k.lathe([Vector2(5.0, -6), Vector2(3.4, 4), Vector2(1.6, 12), Vector2(0.9, 30), Vector2(0.6, 40)], 12, rail.darkened(0.25), Vector2.ZERO, T, rail)
	for i in 4:
		k.torus(2.4 - i * 0.35, 0.42, 18, 7, edge, Vector2(0.9, 0), _up(0, 16 + i * 5.0, 0))
		k.lathe([Vector2(2.2 - i * 0.3, 14.6 + i * 5.0), Vector2(2.2 - i * 0.3, 15.2 + i * 5.0), Vector2(0.01, 15.5 + i * 5.0)], 14, deck.lightened(0.15))
	k.ball(1.9, 14, Color("cfe0ff"), Vector2(1.2, 0), _up(0, 41.5, 0))


func _m_gear(k: MeshKit) -> void:
	var gold := Color("e0a848")
	var x := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 5.5, 0))
	k.lathe([Vector2(5.4, -1), Vector2(8.6, -1), Vector2(8.8, -0.7), Vector2(8.8, 0.7), Vector2(8.6, 1), Vector2(5.4, 1), Vector2(5.4, -1)], 30, gold, Vector2.ZERO, x)
	for i in 12:
		var a := i * TAU / 12.0
		k.block(2.2, 1.7, 1.9, 0.4, gold.darkened(0.08), Vector2.ZERO, x * Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 9.4, 0, sin(a) * 9.4)))
	for i in 5:
		var a := i * TAU / 5.0
		k.tube([Vector3(cos(a) * 1.4, 0, sin(a) * 1.4), Vector3(cos(a) * 5.8, 0, sin(a) * 5.8)], 0.7, 0.55, 7, gold.darkened(0.15), Vector2.ZERO, x)
	k.lathe([Vector2(2.2, -1.4), Vector2(2.2, 1.4), Vector2(1.6, 1.8), Vector2(0.01, 1.8)], 16, Color("fff0c0"), Vector2(0.4, 0), x)
	k.torus(5.5, 0.2, 28, 5, hot, Vector2(1.2, 0), x * _up(0, 1.05, 0))
	k.rbox(9, 4, 6, 1.0, g3.lightened(0.1), Vector2.ZERO, _up(0, -5.5, 0))


func _m_mine(k: MeshKit) -> void:
	k.rbox(12, 2.4, 10, 1.0, g3.darkened(0.25), Vector2.ZERO, _up(0, -1.6, 0))
	k.lathe([Vector2(3.0, 0.6), Vector2(3.0, 8), Vector2(2.2, 9.4), Vector2(0.01, 10)], 14, Color("d8d0c8"), Vector2(0, MeshKit.WIN), _up(-2.4, 0, 0))
	for sx in [-1.8, 1.8]:
		k.tube([Vector3(3.4 + sx, 0, 2.6), Vector3(3.4, 17, 0)], 0.36, 0.3, 6, Color("e88a2e"))
		k.tube([Vector3(3.4 + sx, 0, -2.6), Vector3(3.4, 17, 0)], 0.36, 0.3, 6, Color("e88a2e"))
	k.torus(2.0, 0.34, 20, 6, Color("4a4654"), Vector2.ZERO, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(3.4, 17, 0)))
	k.ball(0.6, 8, edge, Vector2(1.6, 0), _up(3.4, 19.6, 0))
	k.boulder(3.0, 0.6, 9, 0.25, 6, g3, g1, MeshKit.ROCK, _up(-6, 0, 5))
	k.tube([Vector3(-2, 7.6, 1), Vector3(-5, 5, 4), Vector3(-6, 2.6, 5)], 0.5, 0.6, 6, Color("4a4654"))


# — monumentos e vilarejos —

func _m_obelisk(k: MeshKit) -> void:
	var s := g2.lightened(0.15)
	k.rbox(7.4, 3.4, 7.4, 0.6, s.darkened(0.2), Vector2.ZERO, _up(0, -2, 0))
	k.rbox(4.8, 19, 4.8, 0.5, s, Vector2.ZERO, _up(0, 1.4, 0), 2, null, 0.70)
	k.lathe([Vector2(2.4, 20.2), Vector2(0.3, 23.2), Vector2(0.01, 23.3)], 4, hot, Vector2(0.7, 0), _up(0, 0, 0, PI * 0.25))
	for sd in 4:
		var x := MeshKit.at(0, 0, 0, sd * PI * 0.5)
		for i in 4:
			k.rbox(1.5 - i * 0.2, 1.1, 0.24, 0.1, edge, Vector2(1.0, 0), x * _up(0, 4.0 + i * 3.2, 2.42 - (4.0 + i * 3.2) * 0.036), 1)


func _m_ruin(k: MeshKit) -> void:
	var s := g2.lightened(0.12)
	k.rbox(24, 2.6, 12, 0.8, s.darkened(0.22), Vector2.ZERO, _up(0, -1.8, 0))
	for i in 4:
		var x := -8.4 + i * 5.6
		var h: float = [13.0, 13.0, 13.0, 6.5][i]
		k.lathe([Vector2(1.7, 0.6), Vector2(1.45, 1.4), Vector2(1.2, h - 1.2), Vector2(1.6, h - 0.3), Vector2(1.7, h)], 12, s, Vector2.ZERO, _up(x, 0, 0))
		k.lathe([Vector2(1.7, h), Vector2(0.01, h + 0.01)], 12, s, Vector2.ZERO, _up(x, 0, 0))
	k.rbox(15.5, 2.3, 3.6, 0.5, s.darkened(0.06), Vector2.ZERO, _up(-2.8, 13, 0))
	k.rbox(12.0, 0.5, 3.8, 0.2, edge, Vector2(0.8, 0), _up(-2.8, 13.8, 0), 1)
	k.capsule(1.2, 6, 11, s.darkened(0.08), Vector2.ZERO, Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.RIGHT, 0.3), Vector3(9.5, 1.0, 4.2)))


func _m_column(k: MeshKit) -> void:
	k.lathe([Vector2(3.2, -14), Vector2(3.2, 0), Vector2(2.4, 1.6), Vector2(1.9, 3), Vector2(1.7, 21), Vector2(2.8, 23.4), Vector2(2.9, 24.4), Vector2(0.01, 24.5)], 16, Color("f2f6ff"))
	k.torus(1.95, 0.24, 18, 6, hot, Vector2(0.8, 0), _up(0, 4.2, 0))
	k.torus(1.95, 0.24, 18, 6, hot, Vector2(0.8, 0), _up(0, 20.4, 0))
	k.ball(1.8, 14, edge.lightened(0.2), Vector2(0.9, 0), _up(0, 26.6, 0))


func _m_hut(k: MeshKit) -> void:
	var wall := Color("fff0dc")
	var roof := hot if track.id != "passo_nevado" else Color("e8553f")
	k.rbox(9, 1.4, 8, 0.6, Color("8a5f48"), Vector2.ZERO, _up(0, -0.8, 0))
	k.rbox(7.4, 5, 6.4, 0.9, wall, Vector2(0, MeshKit.WIN), _up(0, 0.6, 0))
	k.lathe([Vector2(6.6, 5.0), Vector2(6.0, 5.9), Vector2(3.2, 8.4), Vector2(0.8, 10.2), Vector2(0.01, 10.6)], 16, roof.darkened(0.12), Vector2.ZERO, T, roof.lightened(0.1), Vector2(1.0, 0.9))
	if track.id == "passo_nevado":
		k.lathe([Vector2(5.4, 6.7), Vector2(3.2, 8.75), Vector2(0.8, 10.6), Vector2(0.01, 11.0)], 16, Color("ffffff"), Vector2.ZERO, T, null, Vector2(1.0, 0.9))
	k.rbox(1.9, 3.2, 0.4, 0.2, Color("7a4a3a"), Vector2.ZERO, _up(0, 0.6, 3.2), 1)
	k.ball(0.45, 8, Color("ffd98a"), Vector2(1.5, 0), _up(1.7, 3.8, 3.6))


func _m_tent(k: MeshKit) -> void:
	var a := Color("fff4e2")
	for i in 10:
		var a0 := TAU * i / 10.0
		var c := a if i % 2 == 0 else hot
		var rows := []
		for p in [Vector2(5.6, -0.6), Vector2(5.2, 3.0), Vector2(3.2, 5.4), Vector2(1.2, 7.8), Vector2(0.15, 9.4)]:
			var row := PackedVector3Array()
			for s in 4:
				var an: float = a0 + TAU / 10.0 * s / 3.0
				var r: float = p.x * (1.0 + 0.05 * sin(PI * s / 3.0))
				row.append(Vector3(cos(an) * r, p.y, sin(an) * r))
			rows.append(row)
		k.grid(rows, [c], Vector2(0.04, 0), false)
	k.cyl(0.16, 0.12, 3, 6, Color("8a5f48"), Vector2.ZERO, _up(0, 9, 0))
	k.ball(0.45, 8, edge, Vector2(1.0, 0), _up(0, 12, 0))
	k.rbox(2.4, 3.2, 0.5, 0.2, Color("6a3a3a"), Vector2.ZERO, _up(0, -0.6, 5.1), 1)


func _m_windmill(k: MeshKit) -> void:
	k.lathe([Vector2(4.2, -2), Vector2(3.6, 2), Vector2(2.4, 15), Vector2(2.7, 15.6), Vector2(2.5, 17), Vector2(1.4, 18.8), Vector2(0.01, 19.4)], 16, Color("fff6fb"))
	k.lathe([Vector2(3.0, 15.4), Vector2(2.7, 17.0), Vector2(1.5, 19.0), Vector2(0.01, 19.7)], 16, hot)
	k.torus(3.2, 0.3, 20, 6, edge, Vector2(0.5, 0), _up(0, 7, 0))
	for i in 4:
		var b := Transform3D(Basis(Vector3.BACK, i * PI * 0.5 + 0.5), Vector3(0, 16.2, 3.4))
		k.rbox(0.5, 11, 0.35, 0.12, Color("8a6a9a"), Vector2.ZERO, b, 1)
		k.rbox(2.6, 8, 0.2, 0.1, Color("ffe8f6"), Vector2(0.08, 0), b * _up(1.1, 2.6, 0), 1, null, 1.0)
	k.ball(0.9, 10, hot, Vector2(0.3, 0), _up(0, 16.2, 3.6))
	k.rbox(1.8, 3.2, 0.5, 0.2, Color("7a5a9a"), Vector2.ZERO, _up(0, -1, 3.6), 1)


func _m_balloon(k: MeshKit) -> void:
	var cs := [hot, Color("fff6ea"), edge.lerp(Color("4a7aff"), 0.25), Color("fff6ea")]
	for i in 12:
		var a0 := TAU * i / 12.0
		var rows := []
		for p in [Vector2(1.2, 4.5), Vector2(3.4, 7.6), Vector2(5.6, 11.4), Vector2(6.3, 15), Vector2(5.6, 18.4), Vector2(3.4, 20.8), Vector2(0.05, 21.8)]:
			var row := PackedVector3Array()
			for s in 4:
				var an: float = a0 + TAU / 12.0 * s / 3.0
				var r: float = p.x * (1.0 + 0.045 * sin(PI * s / 3.0))
				row.append(Vector3(cos(an) * r, p.y, sin(an) * r))
			rows.append(row)
		k.grid(rows, [cs[i % 4]], Vector2(0.05, 0), false)
	k.rbox(2.4, 2.0, 2.4, 0.5, Color("a06a44"), Vector2.ZERO, _up(0, 0, 0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.tube([Vector3(sx, 1.8, sz), Vector3(sx * 0.9, 4.6, sz * 0.9)], 0.07, 0.07, 4, Color("5a4040"))
	k.ball(0.6, 8, Color("ffc05a"), Vector2(1.6, 0), _up(0, 3.6, 0), 1.4)


func _m_boat(k: MeshKit) -> void:
	k.lathe([Vector2(0.01, -1.0), Vector2(1.6, -0.6), Vector2(2.4, 0.6), Vector2(2.6, 1.9), Vector2(2.3, 2.1), Vector2(0.01, 1.8)], 18, rail, Vector2.ZERO, T, null, Vector2(3.0, 1.0))
	k.torus(2.55, 0.2, 24, 5, hot, Vector2(0.7, 0), Transform3D(Basis.from_scale(Vector3(3.0, 1, 1)), Vector3(0, 1.9, 0)))
	k.rbox(6, 2.2, 3, 0.7, Color("fdf6ec"), Vector2(0, MeshKit.WIN), _up(-1.5, 1.8, 0))
	k.rbox(3.4, 1.5, 2.4, 0.5, edge.darkened(0.2), Vector2(0.2, 0), _up(-1.8, 4.0, 0))
	k.cyl(0.14, 0.08, 6, 5, rail, Vector2.ZERO, _up(1.6, 1.8, 0))
	k.ball(0.35, 8, Color("ffd98a"), Vector2(1.6, 0), _up(1.6, 8, 0))


func _m_pyramid(k: MeshKit) -> void:
	var c := deck.darkened(0.1)
	for i in 4:
		var s := 15.0 - i * 4.0
		k.rbox(s, 4.2, s, 0.5, c.lightened(0.05 * i), Vector2.ZERO, _up(0, -1.0 + i * 4.2, 0), 2, null, 0.86)
		k.rbox(s * 0.88, 0.35, s * 0.88, 0.3, edge if i % 2 == 0 else hot, Vector2(1.3, 0), _up(0, 3.1 + i * 4.2, 0), 1)
	k.crystal(1.4, 5.5, 4, edge, Color.WHITE, _up(0, 16.2, 0), 0.9)


func _m_prism(k: MeshKit) -> void:
	k.crystal(2.5, 17, 3, Color("ff8ae0"), Color("8ae8ff"), _up(0, -1.5, 0), 0.32)
	k.crystal(1.5, 10, 3, Color("8a9aff"), Color("ffe08a"), _tilt(Vector3(2.4, -1.2, 0.8), 0.5, -0.28), 0.32)
	k.crystal(1.2, 7, 3, Color("6affd0"), Color("ffb0f0"), _tilt(Vector3(-1.8, -1.2, 1.6), 3.4, -0.36), 0.32)


func _m_hoop_stand(k: MeshKit) -> void:
	k.lathe([Vector2(2.2, -4), Vector2(1.3, 1), Vector2(0.7, 6), Vector2(0.9, 10)], 10, rail)
	var x := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 17.5, 0))
	k.torus(7.4, 0.75, 34, 8, deck.lightened(0.12), Vector2.ZERO, x)
	k.torus(6.7, 0.24, 34, 6, edge, Vector2(1.6, 0), x)
	k.torus(8.15, 0.2, 34, 6, hot, Vector2(1.6, 0), x)


func _m_outpost(k: MeshKit) -> void:
	k.rock([Vector2(0.05, -13), Vector2(4, -9), Vector2(8.4, -4), Vector2(9.6, -1), Vector2(8.6, 0.6), Vector2(0.05, 1.0)], 13, 0.22, 31, g3.lerp(Color("8a6a9a"), 0.4), g1.lerp(Color("c8a8d8"), 0.4))
	k.lathe([Vector2(5.4, 0), Vector2(5.2, 3), Vector2(3.8, 5.4), Vector2(0.01, 6.4)], 18, rail, Vector2(0, MeshKit.WIN))
	k.torus(5.3, 0.26, 24, 6, hot, Vector2(1.3, 0), _up(0, 3.0, 0))
	k.lathe([Vector2(1.7, 0), Vector2(1.5, 9), Vector2(2.3, 10), Vector2(2.2, 11.4), Vector2(0.01, 12.4)], 12, rail.darkened(0.08), Vector2(0, MeshKit.WIN), _up(5.0, 0, 2.6))
	k.cyl(0.18, 0.08, 6, 5, rail, Vector2.ZERO, _up(5.0, 12, 2.6))
	k.ball(0.5, 8, Color("ff5a5a"), Vector2(1.6, 0), _up(5.0, 18, 2.6))
	k.lathe([Vector2(3.4, 0.4), Vector2(3.4, 1.0), Vector2(0.01, 1.05)], 18, deck.lightened(0.1), Vector2.ZERO, _up(-5.2, 0.2, -2.4))
	k.torus(2.7, 0.16, 20, 5, edge, Vector2(1.3, 0), _up(-5.2, 1.25, -2.4))
