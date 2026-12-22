class_name TrackLife
extends RefCounted
## Vida em volta da pista. Cada circuito ganha uma peça-assinatura animada ligada ao próprio nome
## (estação girando, buraco negro engolindo destroços, tempestade com raios, engrenagens, farol…),
## posta onde o jogador olha (fora das curvas mais fortes ou no céu à frente), mais elementos do
## tema (tráfego no céu, cometas, água-vivas, fogos) e a torcida na largada de todos os circuitos.
## Quase tudo anima por shader (TIME) em MultiMesh; o resto são poucos nós girando (SpinNode).

const SH := "res://assets/shaders/life/%s.gdshader"
const BIG_AABB := AABB(Vector3(-6000, -3000, -6000), Vector3(12000, 6000, 12000))
const NEON := [Color("ff4fd8"), Color("4fe3ff"), Color("ffd23a"), Color("7dff8a"), Color("ff8a3c"), Color("a27bff")]

var tb: TrackBuilder
var envb: EnvironmentBuilder
var track: TrackData
var root: Node3D
var rng := RandomNumberGenerator.new()
var quality := "medium"
var center := Vector3.ZERO
var span := 600.0
var y_min := 0.0
var y_max := 0.0
var crowd_mats: Array[ShaderMaterial] = []
var features: Array[String] = []     ## nomes das peças montadas (testes/diagnóstico)
var key_view: Array = []              ## [de onde, para onde] o jogador vê a peça-assinatura (diagnóstico)
static var _shaders := {}
static var _meshes := {}


func build(t: TrackData, builder: TrackBuilder, env: EnvironmentBuilder, parent: Node3D, q := "medium") -> void:
	track = t
	tb = builder
	envb = env
	quality = q
	rng.seed = hash(t.id + "life")
	root = Node3D.new()
	root.name = "TrackLife"
	parent.add_child(root)
	var b := env.bounds
	span = maxf(b.size.x, b.size.y)
	y_min = INF
	y_max = -INF
	var d := 0.0
	while d < track.length:
		var p := track.curve.sample_baked(d)
		y_min = minf(y_min, p.y)
		y_max = maxf(y_max, p.y)
		d += 25.0
	center = Vector3(b.get_center().x, (y_min + y_max) * 0.5, b.get_center().y)
	_grandstands()
	if float(env.world.sky.stars) >= 0.5:
		_streaks(3, Color("ffffff"), Color("9fd8ff"), 70.0, 1.2, 420.0, 0.12, Vector2(260, 420), 0.25, "shooting_stars")
	_signature()
	_weather(String(envb.world.weather))


## Quantidade ajustada à qualidade gráfica.
func _n(base: int) -> int:
	return maxi(1, int(round(base * (1.0 if quality == "high" else (0.75 if quality == "medium" else 0.45)))))


# ───────────────────── peças-assinatura por circuito ─────────────────────

func _signature() -> void:
	match track.id:
		"porto_rubro":   # Estação Rubra
			_station(_ring_anchor(1.0, 70.0, 240.0), 210.0, Color("ff4a4a"))
			_traffic(_n(16), [Color("ffd0c0"), Color("ff7a6a"), Color("ffffff")], false)
		"costa_azulina":   # Anéis Azulinos
			_ice_rings()
			_jellies(_n(8), [Color("7df9ff"), Color("b8a2ff")])
		"serra_condor":   # Cinturão Condor
			_belt(y_min - 45.0, span * 0.45, span * 0.95, _n(200), 0.0, "asteroid_belt", Vector3.INF, Vector2(4.0, 15.0))
			_traffic(_n(8), [Color("ffe2a0"), Color("c0d0ff")], true)
		"dunas_sahrim":   # Sol de Sahrim
			_corona(envb.world.sun, 1.0)
			_streaks(_n(5), Color("fff4d0"), Color("ff9a4a"), 260.0, 5.0, 160.0, 0.35, Vector2(180, 360), 0.2, "comets")
		"arena_horizonte":   # Arena Nebulosa
			_stadium(3)
			_fireworks(_sky_spot(0.55, 140.0), _n(6), 260.0, 110.0)
			_nebula(_n(10), Color("c84dc8"))
		"noturno_lumen":   # Abismo de Lúmen
			_hole_life(true)
		"labirinto_kessel":   # Labirinto de Cristal
			_crystal_spires(_n(14), Color("7dffe0"))
		"reta_trovao":   # Corredor do Trovão
			_storm(_n(16), true)
		"avenida_solaris":   # Anel Solaris
			_halo_ring()
			_traffic(_n(12), [Color("ffe0b0"), Color("ffffff")], false)
		"baia_ventos":   # Baía dos Cometas
			_streaks(_n(9), Color("ffffff"), Color("6ff2e0"), 300.0, 6.0, 130.0, 0.4, Vector2(120, 380), 0.25, "comets")
			_jellies(_n(6), [Color("6ff2e0"), Color("ffffff")])
		"passo_nevado":   # Passagem Gelada
			_aurora(2)
		"canion_ferrugem":   # Cânion Ferrugem-7
			_canyon()
			_traffic(_n(8), [Color("ffb070"), Color("d0d0d0")], true)
		"complexo_vortice":   # Vórtice Neon
			_vortex()
			_fireworks(_sky_spot(0.6, 160.0), _n(5), 300.0, 120.0)
		"marina_estelar":   # Marina Estelar
			_marina()
			_lanterns(_n(40), Color("ffcf7a"))
		"circuito_relojoeiro":   # Engrenagem Lunar
			_gears()
		"velodromo_celeste":   # Velódromo Celeste
			_stadium(2)
			_fireworks(_sky_spot(0.5, 130.0), _n(6), 260.0, 100.0)
			_drone_screens()
		"centro_nova_albia":   # Doca Nova Albia
			_shipyard()
			_traffic(_n(22), [Color("e0e6ff"), Color("ffd23a"), Color("ff8a6a")], false)
		"falesias_mare":   # Marés de Aquária
			_globes(_n(12))
			_jellies(_n(8), [Color("ff9ad5"), Color("7df9ff")])
		"vale_aguias":   # Vale dos Meteoros
			_streaks(_n(26), Color("fff0c0"), Color("ff6a2a"), 90.0, 2.4, 260.0, 0.3, Vector2(60, 320), 0.85, "meteor_shower")
			_impacts(_n(10))
		"oasis_miragem":   # Miragem Solar
			_corona(envb.world.sun, 0.8)
			_solar_mirrors()
		"autodromo_prisma":   # Prisma Cósmico
			_prism()
		"rota_meia_noite":   # Rota do Vazio
			_hole_life(false)
			_jellies(_n(14), [Color("b38aff"), Color("ff7ad9"), Color("7df9ff")])
			_lanterns(_n(30), Color("ff9ad5"))
		"grampo_moinho":   # Grampo de Quartzo
			_turbine()
			_crystal_spires(_n(8), Color("c8b0ff"))
		"anel_mach":   # Anel de Mach
			_jet_formations()
		_:
			_traffic(_n(10), [Color("ffffff")], false)


# ───────────────────── posicionamento ─────────────────────

## Curvatura na distância da curva (sem deslocamento de largada).
func _kc(curve_d: float) -> float:
	var n := track.curvature.size()
	return track.curvature[int(fposmod(curve_d, track.length) / TrackData.SAMPLE_STEP) % n] if n > 0 else 0.0


## Ponto livre (sem encostar na pista) a uma distância do centro, num azimute e altura relativos.
func _free_spot(dist: float, az_deg: float, h: float, clear: float) -> Vector3:
	var a := deg_to_rad(az_deg)
	for k in 12:
		var r := dist + k * clear * 0.5
		var p := center + Vector3(sin(a) * r, h, -cos(a) * r)
		var n := tb.nearest(p.x, p.z, 4)
		if n.x > clear or absf(p.y - n.y) > clear:
			return p
	return center + Vector3(sin(a), 0, -cos(a)) * (dist + clear * 6.0) + Vector3.UP * h


## Altura da superfície (chão ou água) em p; nos mundos sem chão devolve a própria altura.
func _ground(p: Vector3, off := 0.0) -> Vector3:
	if envb.ter.active():
		p.y = envb.ter.surface(p.x, p.z) + off
	return p


## Mantém p pelo menos `clear` metros acima da superfície.
func _above(p: Vector3, clear: float) -> Vector3:
	if envb.ter.active():
		p.y = maxf(p.y, envb.ter.surface(p.x, p.z) + clear)
	return p


## Ponto no céu visto da maior parte do circuito (fração do tamanho do circuito, altura).
func _sky_spot(frac: float, h: float) -> Vector3:
	var a := rng.randf() * TAU
	return center + Vector3(sin(a) * span * frac, h + (y_max - center.y), -cos(a) * span * frac)


## Âncora "momento-chave": à frente da entrada da curva mais forte (onde o jogador está olhando
## ao frear), deslocada para fora da curva até ficar livre da pista.
func _ring_anchor(dist_mult: float, h: float, clear: float) -> Vector3:
	var spans := tb.corner_spans()
	var best := -1.0
	var best_d := track.length * 0.5
	for sp in spans:
		var mid := (sp.x + sp.y) * 0.5
		var k := absf(_kc(mid))
		if k > best:
			best = k
			best_d = mid
	var k2 := _kc(best_d)
	var entry := best_d
	for sp in spans:
		if best_d >= sp.x and best_d <= sp.y:
			entry = sp.x
	var f := track.frame(fposmod(entry - 20.0, track.length))
	var fwd := -f.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side := -1.0 if k2 > 0.0 else 1.0
	var out := f.basis.x * side
	# procura o ponto livre mais próximo da linha de visão (à frente, puxando para fora da curva)
	var base := clear + 180.0 * dist_mult
	var p := f.origin + fwd * base + Vector3.UP * h
	var found := false
	for step in 8:
		var dist := base + step * 60.0
		for lat: float in [0.0, 0.15, -0.1, 0.3, -0.2, 0.45]:
			var q := f.origin + (fwd + out * lat).normalized() * dist + Vector3.UP * h
			var n := tb.nearest(q.x, q.z, 5)
			if n.x > clear or Vector2(n.x, q.y - n.y).length() > clear * 1.2:
				p = q
				found = true
				break
		if found:
			break
	key_view = [f.origin + f.basis.y * 6.0 + f.basis.z * 30.0, f.origin + fwd * 120.0 + Vector3.UP * 10.0]
	return p


# ───────────────────── utilitários de malha ─────────────────────

static func shader(name: String) -> Shader:
	if not _shaders.has(name):
		_shaders[name] = load(SH % name)
	return _shaders[name]


static func smat(name: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader(name)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


## Junta várias malhas (primitivas ou não) numa só, com cor por vértice e UV2 (brilho, janelas).
## parts = [[malha, Transform3D, cor, Vector2(brilho, janelas)], ...]
static func merge(parts: Array) -> ArrayMesh:
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	var C := PackedColorArray()
	var I := PackedInt32Array()
	for p in parts:
		var m: Mesh = p[0]
		var xf: Transform3D = p[1]
		var col: Color = p[2]
		var g: Vector2 = p[3] if p.size() > 3 else Vector2.ZERO
		var nb := xf.basis.inverse().transposed()
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			var base := V.size()
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ns = a[Mesh.ARRAY_NORMAL]
			var uvs = a[Mesh.ARRAY_TEX_UV]
			for i in vs.size():
				V.append(xf * vs[i])
				N.append((nb * (ns[i] if ns != null and ns.size() > i else Vector3.UP)).normalized())
				U.append(uvs[i] if uvs != null and uvs.size() > i else Vector2.ZERO)
				U2.append(g)
				C.append(col)
			var idx = a[Mesh.ARRAY_INDEX]
			if idx != null and idx.size() > 0:
				for k in idx:
					I.append(base + k)
			else:
				for k in vs.size():
					I.append(base + k)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_TEX_UV2] = U2
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_INDEX] = I
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am


static func capsule(r: float, h: float, seg := 12) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 4
	return c


static func sphere(r: float, seg := 16, hemi := false) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * (1.0 if hemi else 2.0)
	s.radial_segments = seg
	s.rings = seg / 2
	s.is_hemisphere = hemi
	return s


static func cyl(r_top: float, r_bot: float, h: float, seg := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func torus(r_in: float, r_out: float, rings := 48, seg := 10) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = r_in
	t.outer_radius = r_out
	t.rings = rings
	t.ring_segments = seg
	return t


## Laje arredondada (TrackBuilder.rounded_slab) como malha: w × h no plano XY, espessura em z.
static func slab(w: float, h: float, r: float, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	TrackBuilder.rounded_slab(st, w, h, r, depth)
	return st.commit()


const X90 := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))   ## +y → +z (deita no eixo z)


func _mm(mesh: Mesh, mat: Material, xs: Array, custom: Array = [], cols: Array = [], name := "") -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = not custom.is_empty()
	mm.use_colors = not cols.is_empty()
	mm.mesh = mesh
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
		if not custom.is_empty():
			mm.set_instance_custom_data(i, custom[i])
		if not cols.is_empty():
			mm.set_instance_color(i, cols[i])
	mm.custom_aabb = BIG_AABB
	var mi := MultiMeshInstance3D.new()
	if name != "":
		mi.name = name
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	if name != "" and not features.has(name):
		features.append(name)
	return mi


func _node(mesh: Mesh, mat: Material, xf: Transform3D, parent: Node3D = null, name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if name != "":
		mi.name = name
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 400.0
	(parent if parent else root).add_child(mi)
	if name != "" and not features.has(name):
		features.append(name)
	return mi


func _spinner(xf: Transform3D, axis: Vector3, speed: float, parent: Node3D = null) -> SpinNode:
	var s := SpinNode.new()
	s.transform = xf
	s.axis = axis
	s.speed = speed
	(parent if parent else root).add_child(s)
	return s


func _life_mat(params := {}) -> ShaderMaterial:
	return smat("life_mat", params)


# ───────────────────── componentes ─────────────────────

## Nave pequena de tráfego (ou cargueiro): corpo em cápsula, asas arredondadas, motores acesos.
static func ship_mesh(cargo: bool) -> ArrayMesh:
	var key := "cargo" if cargo else "ship"
	if _meshes.has(key):
		return _meshes[key]
	var k := MeshKit.new()
	var white := Color(1, 1, 1)
	var dk := Color(0.28, 0.32, 0.45)
	if cargo:
		k.rbox(4.4, 2.0, 23.0, 1.0, white, Vector2.ZERO, MeshKit.at(0, -1.4, 0))
		k.rbox(3.4, 0.9, 21.0, 0.6, dk, Vector2.ZERO, MeshKit.at(0, -2.2, 0))
		var cs := [Color(0.95, 0.42, 0.30), Color(0.25, 0.62, 0.90), Color(0.98, 0.76, 0.28), Color(0.35, 0.78, 0.55)]
		for i in 8:
			k.rbox(1.95, 1.9, 4.2, 0.25, cs[(i * 3) % 4], Vector2.ZERO, MeshKit.at(-1.05 if i % 2 == 0 else 1.05, 0.6, -5.4 + (i / 2) * 4.4))
		k.rbox(3.8, 3.4, 3.2, 0.9, white, Vector2.ZERO, MeshKit.at(0, 0.5, -9.6))
		k.rbox(3.0, 0.8, 0.4, 0.15, Color(0.6, 0.95, 1.0), Vector2(0.9, 0), MeshKit.at(0, 2.3, -11.2), 1)
		for sx: float in [-1.0, 1.0]:
			k.capsule(1.05, 7.0, 10, dk.lightened(0.2), Vector2.ZERO, Transform3D(X90, Vector3(sx * 2.9, -0.8, 8.4)))
			k.ball(0.85, 10, Color(0.45, 0.85, 1.0), Vector2(1.7, 0), MeshKit.at(sx * 2.9, -0.8, 11.8))
	else:
		k.lathe([Vector2(0.05, -4.2), Vector2(0.42, -3.3), Vector2(0.85, -1.2), Vector2(0.9, 1.4), Vector2(0.6, 2.9), Vector2(0.4, 3.1)], 12, white, Vector2.ZERO, Transform3D(X90, Vector3.ZERO), null, Vector2(1.15, 0.8))
		k.ball(0.55, 10, Color(0.45, 0.85, 1.0), Vector2(0.5, 0), Transform3D(Basis.from_scale(Vector3(0.9, 0.8, 1.9)), Vector3(0, 0.5, -1.2)))
		for sx: float in [-1.0, 1.0]:
			k.tube([Vector3(sx * 0.6, 0, 0.4), Vector3(sx * 2.0, 0.05, 1.5), Vector3(sx * 3.0, 0.35, 2.6)], 0.42, 0.14, 7, white.darkened(0.12), Vector2.ZERO, Transform3D(Basis.from_scale(Vector3(1, 0.45, 1)), Vector3.ZERO))
			k.ball(0.4, 8, Color(1.0, 0.65, 0.3), Vector2(1.8, 0), MeshKit.at(sx * 0.55, 0, 3.1))
	var m := k.commit()
	_meshes[key] = m
	return m


## Tráfego no céu: faixas retas acima e abaixo da pista, cada nave no seu ritmo.
func _traffic(n: int, cols: Array, cargo: bool) -> void:
	var xs := []
	var cu := []
	var cl := []
	for i in n:
		var above := rng.randf() < 0.65 or envb.ter.active()
		var h := (y_max + rng.randf_range(28.0, 90.0)) if above else (y_min - rng.randf_range(35.0, 90.0))
		var p := center + Vector3(rng.randf_range(-span, span) * 0.6, h - center.y, rng.randf_range(-span, span) * 0.6)
		var yaw := rng.randf() * TAU
		var s := rng.randf_range(2.6, 3.6) * (1.5 if cargo else 1.0)
		xs.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p))
		var spd := rng.randf_range(18.0, 30.0) if cargo else rng.randf_range(45.0, 90.0)
		cu.append(Color(rng.randf(), spd, span * 2.2, 1.0))
		cl.append(cols[i % cols.size()])
	_mm(ship_mesh(cargo), smat("life_lane"), xs, cu, cl, "traffic_cargo" if cargo else "traffic")


## Riscos que cruzam o céu (estrelas cadentes, cometas, chuva de meteoros).
func _streaks(n: int, head: Color, tail: Color, length: float, width: float, speed: float, duty: float, hr: Vector2, dive: float, name: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for plane in 2:
		var ax := Vector3.RIGHT if plane == 0 else Vector3.UP
		var q := [[-0.5, 0.0], [0.5, 0.0], [0.5, 1.0], [-0.5, 0.0], [0.5, 1.0], [-0.5, 1.0]]
		for v in q:
			st.set_uv(Vector2(v[0] + 0.5, v[1]))
			st.add_vertex(ax * float(v[0]) + Vector3(0, 0, float(v[1])))
	var mesh := st.commit()
	var xs := []
	var cu := []
	for i in n:
		var yaw := rng.randf() * TAU
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -dive * rng.randf_range(0.6, 1.2))
		var p := center + Vector3(rng.randf_range(-span, span) * 0.7, y_max - center.y + rng.randf_range(hr.x, hr.y), rng.randf_range(-span, span) * 0.7)
		xs.append(Transform3D(b * Basis.from_scale(Vector3(width, width, length)), p))
		cu.append(Color(rng.randf(), speed * rng.randf_range(0.8, 1.2), span * 1.6, duty))
	_mm(mesh, smat("life_streak", {"head_col": head, "tail_col": tail}), xs, cu, [], name)


func _fireworks(at: Vector3, n: int, spread: float, size: float) -> MultiMeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var xs := []
	var cu := []
	for i in n:
		var p := at + Vector3(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread) * 0.3, rng.randf_range(-spread, spread))
		var s := size * rng.randf_range(0.7, 1.2)
		xs.append(Transform3D(Basis.from_scale(Vector3.ONE * s), p))
		cu.append(Color(rng.randf(), rng.randf(), rng.randf_range(2.6, 4.2), 0))
	return _mm(q, smat("fireworks"), xs, cu, [], "fireworks")


## Arquibancadas com torcida e flashes de câmera dos dois lados da largada (todos os circuitos).
func _grandstands() -> void:
	for side: float in [-1.0, 1.0]:
		_stand(track.start_offset - 38.0, side, 70.0)


## Torcedor: corpo, cabeça e braços erguidos (poucos triângulos; pula no shader).
static func _person() -> ArrayMesh:
	if _meshes.has("person"):
		return _meshes["person"]
	var k := MeshKit.new()
	k.lathe([Vector2(0.02, -0.62), Vector2(0.30, -0.5), Vector2(0.34, 0.05), Vector2(0.20, 0.32), Vector2(0.02, 0.36)], 6, Color.WHITE)
	k.ball(0.21, 6, Color(1.0, 0.82, 0.68), Vector2.ZERO, MeshKit.at(0, 0.55, 0))
	for sx: float in [-1.0, 1.0]:
		k.tube([Vector3(sx * 0.26, 0.12, 0), Vector3(sx * 0.46, 0.72, -0.05)], 0.09, 0.07, 4, Color.WHITE)
	_meshes["person"] = k.commit()
	return _meshes["person"]


func _stand(d: float, side: float, length: float, tiers := 4) -> void:
	var f := track.frame(fposmod(d, track.length))
	var out := f.basis.x * side
	var base := f.origin + out * (TrackBuilder.RAIL_OUT + 10.0) + Vector3.UP * -2.5
	var zo := Vector3(out.x, 0.0, out.z).normalized()
	var basis := Basis(Vector3.UP.cross(zo), Vector3.UP, zo).scaled(Vector3.ONE * 1.6)
	# corpo: base com janelas, degraus, cobertura em curva com LED, mastros e bandeiras
	var k := MeshKit.new()
	var hull := Color(String(tb.theme[4]))
	var hot := Color(String(tb.theme[5]))
	var edge := Color(String(tb.theme[3]))
	var dk := Color(String(tb.theme[1])).darkened(0.1)
	var td := tiers * 2.4
	k.rbox(length + 3.0, 6.0, td + 4.0, 1.2, dk.darkened(0.25), Vector2(0, MeshKit.WIN), MeshKit.at(0, -5.6, 2.0 + td * 0.5))
	for t in tiers:
		k.rbox(length, 1.6 + t * 1.6, 2.7, 0.3, dk.lightened(0.05 + t * 0.03), Vector2.ZERO, MeshKit.at(0, 0.0, 2.0 + t * 2.4), 2, hull.darkened(0.25))
	k.rbox(length + 1.0, 1.5, 0.5, 0.2, hull, Vector2.ZERO, MeshKit.at(0, 0.2, 0.2))
	k.rbox(length + 1.0, 0.24, 0.6, 0.1, hot, Vector2(1.2, 0), MeshKit.at(0, 1.6, 0.2), 1)
	var top := 1.6 * tiers + 6.6
	var rows := []
	var cols := []
	for r in 7:
		var u := r / 6.0
		var row := PackedVector3Array()
		for q in [-1.0, -0.96, 0.0, 0.96, 1.0]:
			row.append(Vector3(q * (length * 0.5 + 2.0), top + sin(u * 1.9 + 0.35) * 1.9 - absf(q) * absf(q) * 0.25, -1.2 + u * (td + 3.4)))
		rows.append(row)
		cols.append(hull if r > 0 else hot)
	k.grid(rows, cols, Vector2.ZERO, false)
	rows.reverse()
	k.grid(rows, [hull.darkened(0.35)], Vector2.ZERO, false)
	k.tube([Vector3(-length * 0.5 - 2.0, top + 0.6, -1.25), Vector3(length * 0.5 + 2.0, top + 0.6, -1.25)], 0.2, 0.2, 6, edge, Vector2(1.6, 0))
	for i in 5:
		var px := (i - 2) * length * 0.24
		k.tube([Vector3(px, 0, td + 2.6), Vector3(px, top * 0.8, td + 2.9), Vector3(px, top + 1.5, td * 0.62)], 0.42, 0.3, 8, hull)
	for sx: float in [-1.0, 1.0]:
		k.lathe([Vector2(1.5, -5.6), Vector2(1.2, top + 1.0), Vector2(1.6, top + 2.0), Vector2(0.01, top + 3.4)], 12, hull, Vector2.ZERO, MeshKit.at(sx * (length * 0.5 + 2.6), 0, 1.2))
		k.torus(1.36, 0.16, 14, 5, edge, Vector2(1.6, 0), MeshKit.at(sx * (length * 0.5 + 2.6), top - 1.0, 1.2))
	var body := _node(k.commit(), tb.prop_mat, Transform3D(basis, base), null, "grandstand")
	# torcida
	var person := _person()
	var xs := []
	var cu := []
	var cl := []
	var per_row := int(length / 1.15)
	var pal := NEON + [Color("ffffff"), Color(String(tb.theme[5]))]
	for t in tiers:
		for i in per_row:
			if rng.randf() < 0.12:
				continue
			var lx := -length * 0.5 + 0.6 + i * 1.15 + rng.randf_range(-0.2, 0.2)
			var lp := Vector3(lx, 1.6 + t * 1.6 + 0.62, 1.7 + t * 2.4 + rng.randf_range(-0.3, 0.3))
			xs.append(Transform3D(Basis(), lp))
			cu.append(Color(rng.randf(), rng.randf_range(0.4, 1.0), 0, 0))
			cl.append(pal[rng.randi() % pal.size()])
	if quality == "low":
		var keep := []
		for i in xs.size():
			if i % 2 == 0:
				keep.append(i)
		xs = keep.map(func(i): return xs[i])
		cu = keep.map(func(i): return cu[i])
		cl = keep.map(func(i): return cl[i])
	var cm := smat("crowd", {"hype": 0.35})
	crowd_mats.append(cm)
	var crowd := _mm(person, cm, xs, cu, cl, "crowd")
	crowd.transform = body.transform
	# flashes de câmera
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var fx := []
	var fc := []
	var fcl := []
	for i in mini(40, xs.size()):
		var tr: Transform3D = xs[rng.randi() % xs.size()]
		fx.append(Transform3D(Basis.from_scale(Vector3.ONE * 1.4), tr.origin + Vector3(0, 0.9, -0.4)))
		fc.append(Color(rng.randf(), rng.randf_range(1.0, 2.2), 0.0, 0))
		fcl.append(Color(1, 1, 1))
	var flashes := _mm(q, smat("twinkle"), fx, fc, fcl, "camera_flashes")
	flashes.transform = body.transform


## Fogos sobre a largada/chegada quando o jogador cruza a linha.
func celebrate() -> void:
	if root == null or root.get_node_or_null("finish_fireworks"):
		return
	var f := track.frame(track.start_offset)
	var mi := _fireworks(f.origin + Vector3.UP * 70.0, _n(8), 70.0, 60.0)
	mi.name = "finish_fireworks"
	set_hype(1.0)


## Torcida em festa (largada e chegada do jogador): 0..1.
func set_hype(v: float) -> void:
	for m in crowd_mats:
		m.set_shader_parameter("hype", v)


## Estação espacial em anel girando, com janelas acesas, raios e luzes de atracação.
func _station(at: Vector3, r: float, col: Color) -> void:
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(68.0)) * Basis(Vector3.UP, rng.randf() * TAU)
	var sp := _spinner(Transform3D(tilt, at), Vector3.UP, 0.05)
	var parts := []
	parts.append([torus(r * 0.86, r, 64, 14), Transform3D(), Color("e9e4f0"), Vector2(0, 1)])
	parts.append([torus(r * 0.995, r * 1.03, 64, 6), Transform3D(), col, Vector2(1.6, 0)])
	parts.append([sphere(r * 0.22, 24), Transform3D(), Color("d8d4e6"), Vector2(0, 1)])
	parts.append([cyl(r * 0.06, r * 0.06, r * 0.9, 12), Transform3D(Basis(), Vector3(0, r * 0.2, 0)), col, Vector2(0.8, 0)])
	for k in 4:
		var a := TAU * k / 4.0
		var b := Basis(Vector3.UP, a) * Basis(Vector3.BACK, PI * 0.5)
		parts.append([cyl(r * 0.035, r * 0.035, r * 0.72, 10), Transform3D(b, Vector3(cos(a), 0, -sin(a)) * r * 0.55), Color("bfc6dc")])
	_node(merge(parts), _life_mat({"light_col": Color("ffe0a0"), "window_grid": Vector2(90.0, 5.0)}), Transform3D(), sp, "station")
	_halo_glow(at, r * 3.2, col, 0.18)


## Brilho difuso (sprite) atrás de peças grandes.
func _halo_glow(at: Vector3, size: float, col: Color, a: float) -> void:
	var s := Sprite3D.new()
	s.texture = load("res://assets/textures/glow.png")
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.pixel_size = size / 128.0
	s.modulate = Color(col, a)
	s.position = at
	s.shaded = false
	s.transparent = true
	s.render_priority = -1
	root.add_child(s)


## Anéis de gelo passando sobre o circuito: faixa translúcida + blocos de gelo em órbita.
func _ice_rings() -> void:
	var h := y_max + 120.0
	var ring := envb._ring_mesh(span * 0.7, span * 1.25, "res://assets/textures/space/ring.png", Color("bdf6ff"), true)
	var sp := _spinner(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(14.0)), Vector3(center.x, h, center.z)), Vector3.UP, 0.01)
	ring.transform = Transform3D()
	sp.add_child(ring)
	features.append("ice_rings")
	var mi := _belt(h, span * 0.75, span * 1.2, _n(140), 0.0, "ice_belt")
	mi.transform = sp.transform
	(mi.material_override as ShaderMaterial).set_shader_parameter("tint", Color("cfefff"))


## Cinturão (ou espiral) de rochas orbitando o centro do circuito.
func _belt(h: float, r0: float, r1: float, n: int, spiral: float, name: String, at := Vector3.INF, size := Vector2(2.0, 9.0)) -> MultiMeshInstance3D:
	var xs := []
	var cu := []
	var cl := []
	for i in n:
		var s := rng.randf_range(size.x, size.y)
		xs.append(Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO))
		var rr := rng.randf_range(r0, r1)
		cu.append(Color(rng.randf() * TAU, rr, rng.randf_range(0.6, 1.4) * 9.0 / rr, spiral))
		cl.append(Color(1, 1, 1).darkened(rng.randf() * 0.3))
	var mi := _mm(envb._prop_mesh("rock_%d" % (rng.randi() % 3)), smat("life_orbit", {"tint": Color(String(envb.th.get("rock", "8a86b8")))}), xs, cu, cl, name)
	mi.position = Vector3(center.x, h, center.z) if at == Vector3.INF else at
	return mi


## Coroa do sol com labaredas (Sol de Sahrim / Miragem Solar).
func _corona(sun: Array, scale: float) -> void:
	var pos := Vector3(center.x, 0, center.z) + envb.sun_dir * float(sun[2])
	var r := float(sun[1]) * scale
	var q := QuadMesh.new()
	q.size = Vector2.ONE * (r / 0.32) * 2.0
	_node(q, smat("corona", {"col": Color(String(sun[0]))}), Transform3D(Basis(), pos), null, "corona")


## Nebulosas grandes (nuvens suaves, sem raios).
func _nebula(n: int, col: Color) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var xs := []
	var cu := []
	for i in n:
		var p := _sky_spot(rng.randf_range(0.7, 1.2), rng.randf_range(60.0, 200.0))
		xs.append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(260.0, 420.0)), p))
		cu.append(Color(rng.randf(), 0, 0, 0))
	_mm(q, smat("storm_cloud", {"cloud_col": col.darkened(0.3), "lightning": 0.0, "opacity": 0.35}), xs, cu, [], "nebula")


## Tempestade: nuvens em volta e acima do corredor, com relâmpagos.
func _storm(n: int, low: bool) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var xs := []
	var cu := []
	for i in n:
		var d := track.length * float(i) / n
		var f := track.frame(d)
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := f.origin + f.basis.x * side * rng.randf_range(110.0, 220.0) + Vector3.UP * rng.randf_range(-10.0, 90.0)
		xs.append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(150.0, 240.0)), p))
		cu.append(Color(rng.randf(), 0, 0, 0))
	_mm(q, smat("storm_cloud", {"cloud_col": Color(String(envb.world.sky.mid)).darkened(0.15), "opacity": 0.6}), xs, cu, [], "storm")
	if low:
		_nebula(_n(6), Color(String(envb.world.sky.mid)).lightened(0.2))


## Arquibancadas extras nas curvas (arena/velódromo).
func _stadium(extra: int) -> void:
	var spans := tb.corner_spans()
	for i in mini(extra, spans.size()):
		var sp: Vector2 = spans[(i * 2) % spans.size()]
		var mid := (sp.x + sp.y) * 0.5
		var k := _kc(mid)
		_stand(mid, -1.0 if k > 0.0 else 1.0, 60.0, 5)
	features.append("stadium")


## Telões flutuantes com moldura luminosa (velódromo).
func _drone_screens() -> void:
	for i in 3:
		var d := track.length * (0.2 + i * 0.27)
		var f := track.frame(d)
		var side := -1.0 if i % 2 == 0 else 1.0
		var at := f.origin + f.basis.x * side * 40.0 + Vector3.UP * 22.0
		var b := Basis.looking_at(-(f.basis.z * 0.7 + f.basis.x * side * 0.5).normalized(), Vector3.UP)
		var sp := _spinner(Transform3D(b, at), Vector3.UP, 0.0)
		var parts := [[slab(18.0, 10.0, 1.6, 1.0), Transform3D(), Color("1a2250")],
			[slab(16.5, 8.5, 1.2, 1.1), Transform3D(), Color(String(tb.theme[5])), Vector2(0, 1)],
			[sphere(1.4, 14), Transform3D(Basis(), Vector3(-7.5, 6.2, 0)), Color("e8ecff")], [sphere(1.4, 14), Transform3D(Basis(), Vector3(7.5, 6.2, 0)), Color("e8ecff")]]
		_node(merge(parts), _life_mat({"light_col": Color("ffffff"), "window_grid": Vector2(24.0, 12.0)}), Transform3D(), sp, "drone_screens")


## Buraco negro: discos girando, destroços espiralando e esquentando até sumir.
func _hole_life(spiral: bool) -> void:
	var hole: Array = envb.world.hole
	var pos := envb._sky_pos(float(hole[1]), float(hole[2]), float(hole[3]))
	var r := float(hole[0])
	if spiral:
		var mi := _belt(0.0, r * 0.9, r * 2.4, _n(120), 1.0, "hole_spiral", pos, Vector2(14.0, 40.0))
		mi.rotation = Vector3(deg_to_rad(78.0), deg_to_rad(20.0), deg_to_rad(8.0))
		(mi.material_override as ShaderMaterial).set_shader_parameter("hot", Color("ffb070"))
		_lanterns(_n(30), Color("b38aff"))
	features.append("black_hole")


## Lanternas flutuantes que brilham suave (marina, rota do vazio).
func _lanterns(n: int, col: Color) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var xs := []
	var cu := []
	var cl := []
	for i in n:
		var d := rng.randf() * track.length
		var f := track.frame(d)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var p := f.origin + f.basis.x * side * rng.randf_range(22.0, 90.0) + Vector3.UP * rng.randf_range(-12.0, 30.0)
		xs.append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(2.5, 5.0)), _above(p, 5.0)))
		cu.append(Color(rng.randf(), 0.0, 1.0, 0))
		cl.append(col.lerp(Color.WHITE, rng.randf() * 0.3))
	_mm(q, smat("twinkle"), xs, cu, cl, "lanterns")


## Cristais gigantes pulsando em ondas de luz.
func _crystal_spires(n: int, col: Color) -> void:
	var mesh := envb._prop_mesh("crystal_0")
	var xs := []
	for i in n:
		var p := _ground(_free_spot(rng.randf_range(span * 0.35, span * 0.8), rng.randf() * 360.0, rng.randf_range(-60.0, 10.0), 50.0), -4.0)
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3))
		xs.append(Transform3D(b.scaled(Vector3.ONE * rng.randf_range(12.0, 26.0)), p))
	_mm(mesh, _life_mat({"tint": col, "pulse": 1.0, "glow_energy": 1.0}), xs, [], [], "crystal_spires")


## Aurora: cortinas de luz enormes acima da pista.
func _aurora(n: int) -> void:
	for i in n:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var L := span * 1.6
		var H := 160.0
		var seg := 64
		for k in seg:
			var u0 := float(k) / seg
			var u1 := float(k + 1) / seg
			var x0 := (u0 - 0.5) * L
			var x1 := (u1 - 0.5) * L
			var z0 := sin(u0 * 5.0 + i) * 60.0
			var z1 := sin(u1 * 5.0 + i) * 60.0
			for v in [[x0, z0, u0, 0.0], [x1, z1, u1, 0.0], [x1, z1, u1, 1.0], [x0, z0, u0, 0.0], [x1, z1, u1, 1.0], [x0, z0, u0, 1.0]]:
				st.set_uv(Vector2(v[2], v[3]))
				st.add_vertex(Vector3(v[0], v[3] * H, v[1]))
		var at := center + Vector3(0, y_max - center.y + 30.0 + i * 40.0, (i - 0.5) * span * 0.7)
		_node(st.commit(), smat("aurora", {"low_col": [Color("40ff9a"), Color("4fe3ff")][i % 2], "high_col": [Color("c060ff"), Color("ff6ad5")][i % 2]}), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)), at), null, "aurora")


## Clima do mundo: MultiMesh cuja posição acompanha a câmera no shader.
const WEATHER := {
	"rain": {"n": 420, "col": "c8dcff", "alpha": 0.34, "vel": Vector3(3, -46, 2), "size": 0.05, "stretch": 0.045},
	"snow": {"n": 360, "col": "ffffff", "alpha": 0.95, "vel": Vector3(2.5, -5, 1), "size": 0.22, "sway": 0.8},
	"dust": {"n": 170, "col": "ffe6c0", "alpha": 0.42, "vel": Vector3(7, -0.4, 3), "size": 0.16, "sway": 1.4},
	"embers": {"n": 190, "col": "ff8a30", "alpha": 0.95, "vel": Vector3(2, 3.4, 1), "size": 0.17, "sway": 1.2, "twinkle": 1.0, "energy": 2.2},
	"spores": {"n": 170, "col": "", "alpha": 0.9, "vel": Vector3(0.6, 0.8, 0.4), "size": 0.20, "sway": 1.6, "twinkle": 1.0, "energy": 1.6},
	"petals": {"n": 170, "col": "ffb0dc", "alpha": 0.95, "vel": Vector3(3, -2.0, 1), "size": 0.26, "sway": 1.6, "petal": 1.0},
}


func _weather(kind: String) -> void:
	if not WEATHER.has(kind):
		return
	var w: Dictionary = WEATHER[kind]
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var xs := []
	var cu := []
	for i in _n(int(w.n)):
		xs.append(Transform3D())
		cu.append(Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/world/weather.gdshader")
	for k in w:
		if k != "n" and k != "col":
			m.set_shader_parameter(k, w[k])
	m.set_shader_parameter("col", Color(String(w.col)) if w.col != "" else Color(String(tb.theme[3])))
	m.render_priority = 4
	_mm(q, m, xs, cu, [], kind)
	if kind == "rain":
		var lg := Lightning.new()
		lg.setup(envb.sun, envb.env)
		root.add_child(lg)


## Sondas de mineração pairando sobre o cânion, com feixes que puxam rochas.
func _canyon() -> void:
	# sondas de mineração apontando feixes para rochas abaixo
	for i in 4:
		var at := _above(_free_spot(span * rng.randf_range(0.2, 0.5), rng.randf() * 360.0, 60.0, 50.0), 118.0)
		var parts := [[capsule(5.0, 26.0, 14), Transform3D(), Color("d8dce8")], [sphere(3.2, 14), Transform3D(Basis(), Vector3(0, -13.5, 0)), Color("ff9a4a"), Vector2(2.0, 0)],
			[torus(6.0, 7.2, 32, 8), Transform3D(Basis(), Vector3(0, 4.0, 0)), Color("ff9a4a"), Vector2(1.2, 0)]]
		var sp := _spinner(Transform3D(Basis(), at), Vector3.UP, 0.15)
		_node(merge(parts), _life_mat(), Transform3D(), sp, "mining_rigs")
		var beam := cyl(1.4, 9.0, 90.0, 16)
		beam.cap_top = false
		beam.cap_bottom = false
		_node(beam, smat("life_beam", {"col": Color("ff8a3c"), "energy": 0.9, "pulse": 0.6, "phase": float(i)}), Transform3D(Basis(), Vector3(0, -60.0, 0)), sp)
		var rr := envb._prop_mesh("rock_2")
		_node(rr, _life_mat({"tint": Color("b86a4a")}), Transform3D(Basis.from_scale(Vector3.ONE * 14.0), Vector3(0, -110.0, 0)), sp)


## Vórtice neon no céu (disco em espiral voltado para o circuito).
func _vortex() -> void:
	var at := _ring_anchor(2.2, 230.0, 260.0)
	var eye: Vector3 = key_view[0] if not key_view.is_empty() else center
	var q := QuadMesh.new()
	q.size = Vector2.ONE * span * 0.9
	var mi := _node(q, smat("vortex"), Transform3D(), null, "vortex")
	mi.position = at
	mi.look_at(eye, Vector3.UP)
	mi.rotate_object_local(Vector3.UP, PI)
	mi.rotate_object_local(Vector3.RIGHT, deg_to_rad(20.0))
	var rings := []
	for k in 3:
		rings.append([torus(span * (0.22 + k * 0.08), span * (0.225 + k * 0.08), 96, 6), Transform3D(Basis(Vector3.RIGHT, PI * 0.5)), NEON[k], Vector2(2.0, 0)])
	var sp := _spinner(mi.transform, Vector3.BACK, 0.25)
	_node(merge(rings), _life_mat(), Transform3D(), sp)


## Marina: farol com feixe girando + píer com naves atracadas (janelas acesas).
func _marina() -> void:
	var at := _ring_anchor(0.6, -10.0, 70.0)
	at.y = envb.ter.sea + 2.0
	var tower := [[cyl(3.0, 4.6, 46.0, 20), Transform3D(Basis(), Vector3(0, 23.0, 0)), Color("f4f4ff")],
		[cyl(3.05, 3.4, 6.0, 20), Transform3D(Basis(), Vector3(0, 30.0, 0)), Color("ff4f5f")],
		[cyl(3.3, 3.7, 6.0, 20), Transform3D(Basis(), Vector3(0, 14.0, 0)), Color("ff4f5f")],
		[sphere(3.6, 18), Transform3D(Basis(), Vector3(0, 49.0, 0)), Color("fff0b0"), Vector2(2.5, 0)],
		[slab(30.0, 30.0, 8.0, 3.0), Transform3D(X90.inverse(), Vector3(0, -1.0, 0)), Color("3a4070")]]
	_node(merge(tower), _life_mat(), Transform3D(Basis(), at), null, "lighthouse")
	var sp := _spinner(Transform3D(Basis(), at + Vector3.UP * 49.0), Vector3.UP, 0.9)
	for k in 2:
		var beam := cyl(0.8, 15.0, 260.0, 18)
		beam.cap_top = false
		beam.cap_bottom = false
		var b := Basis(Vector3.UP, PI * k) * Basis(Vector3.BACK, PI * 0.5)
		_node(beam, smat("life_beam", {"col": Color("fff0c0"), "energy": 0.09}), Transform3D(b, b * Vector3(0, -130.0, 0)), sp)
	# píer e naves atracadas
	var pier_at := at + Vector3(60.0, -6.0, 0)
	var parts := [[slab(140.0, 16.0, 6.0, 3.0), Transform3D(X90.inverse(), Vector3.ZERO), Color("4a5288")],
		[slab(140.0, 1.0, 0.4, 3.2), Transform3D(X90.inverse(), Vector3(0, 0.3, 8.2)), Color("4fe3ff"), Vector2(2.0, 0)]]
	for i in 3:
		parts.append([ship_mesh(true), Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * 2.2), Vector3(-45.0 + i * 45.0, 9.0, -22.0)), Color("f0f0ff")])
	_node(merge(parts), _life_mat({"window_grid": Vector2(30.0, 4.0)}), Transform3D(Basis(Vector3.UP, rng.randf() * TAU), pier_at), null, "marina")


## Engrenagens gigantes girando no horizonte da lua (Engrenagem Lunar).
func _gears() -> void:
	var at := _ring_anchor(1.0, 90.0, 200.0)
	var face := (center - at).normalized()
	var gb := Basis.looking_at(face, Vector3.UP)
	var defs := [[90.0, Vector3(0, 0, 0)], [55.0, Vector3(90.0 + 55.0 + 6.0, -30.0, 0)], [38.0, Vector3(-90.0 - 38.0 - 6.0, 52.0, 0)], [26.0, Vector3(10.0, 90.0 + 26.0 + 6.0, 0)]]
	var dir := 1.0
	for g in defs:
		var r: float = g[0]
		var sp := _spinner(Transform3D(gb, at + gb * g[1]), Vector3.BACK, dir * 9.0 / r)
		_node(_gear_mesh(r), _life_mat({"glow_energy": 1.6}), Transform3D(), sp, "gears")
		dir = -dir


func _gear_mesh(r: float) -> ArrayMesh:
	var key := "gear_%d" % int(r)
	if _meshes.has(key):
		return _meshes[key]
	var gold := Color("e8b04a")
	var parts := [[cyl(r, r, r * 0.16, 48), Transform3D(Basis(Vector3.RIGHT, PI * 0.5)), gold],
		[cyl(r * 0.25, r * 0.25, r * 0.24, 24), Transform3D(Basis(Vector3.RIGHT, PI * 0.5)), Color("ffe7a0"), Vector2(1.5, 0)],
		[torus(r * 0.55, r * 0.62, 48, 8), Transform3D(Basis(Vector3.RIGHT, PI * 0.5)), Color("4fe3ff"), Vector2(2.0, 0)]]
	var teeth := int(r * 0.32) + 8
	for k in teeth:
		var a := TAU * k / teeth
		var b := Basis(Vector3.BACK, a - PI * 0.5)
		parts.append([capsule(r * 0.07, r * 0.26, 10), Transform3D(b, Vector3(cos(a), sin(a), 0) * r * 1.02), gold.darkened(0.08)])
	var m := merge(parts)
	_meshes[key] = m
	return m


## Estaleiro: nave gigante em construção com anéis de andaime e faíscas de solda.
func _shipyard() -> void:
	var at := _ring_anchor(0.9, 40.0, 140.0)
	var face := (center - at).normalized()
	var b := Basis.looking_at(face.cross(Vector3.UP).normalized(), Vector3.UP)
	var parts := [[capsule(26.0, 230.0, 28), Transform3D(X90), Color("dfe3f2"), Vector2(0, 1)],
		[slab(40.0, 70.0, 12.0, 8.0), Transform3D(X90.inverse(), Vector3(0, 24.0, 40.0)), Color("b8c0dc")]]
	for k in 4:
		parts.append([torus(36.0, 40.0, 48, 10), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -80.0 + k * 50.0)), Color("ffd23a"), Vector2(0.6, 0)])
	for sx in [-14.0, 14.0]:
		parts.append([sphere(11.0, 18), Transform3D(Basis(), Vector3(sx, 0, 112.0)), Color("6fd8ff"), Vector2(1.8, 0)])
	_node(merge(parts), _life_mat({"window_grid": Vector2(80.0, 10.0)}), Transform3D(b, at), null, "shipyard")
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var xs := []
	var cu := []
	var cl := []
	for i in 36:
		var lp := Vector3(rng.randf_range(-30, 30), rng.randf_range(-30, 30), rng.randf_range(-100, 100))
		xs.append(Transform3D(Basis.from_scale(Vector3.ONE * 5.0), at + b * lp))
		cu.append(Color(rng.randf(), rng.randf_range(3.0, 6.0), 0.0, 0))
		cl.append(Color("bfe8ff"))
	_mm(q, smat("twinkle"), xs, cu, cl, "welding")


## Globos de água flutuando (Marés de Aquária).
func _globes(n: int) -> void:
	var xs := []
	for i in n:
		var p := _free_spot(rng.randf_range(span * 0.2, span * 0.7), rng.randf() * 360.0, rng.randf_range(-6.0, 70.0), 40.0)
		var r := rng.randf_range(8.0, 24.0)
		xs.append(Transform3D(Basis.from_scale(Vector3.ONE * r), _above(p, r + 3.0)))
	var mi := _mm(sphere(1.0, 28), smat("water_globe"), xs, [], [], "water_globes")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Água-vivas espaciais (criaturas originais) flutuando perto da pista.
func _jellies(n: int, cols: Array) -> void:
	if not _meshes.has("jelly"):
		var parts := [[sphere(2.2, 20, true), Transform3D(), Color.WHITE, Vector2(0, 0)]]
		for k in 8:
			var a := TAU * k / 8.0
			parts.append([cyl(0.08, 0.03, 6.0, 6), Transform3D(Basis(), Vector3(cos(a) * 1.5, -3.0, sin(a) * 1.5)), Color.WHITE, Vector2(1, 0)])
		for k in 3:
			var a2 := TAU * k / 3.0
			parts.append([cyl(0.22, 0.08, 4.5, 8), Transform3D(Basis(), Vector3(cos(a2) * 0.4, -2.25, sin(a2) * 0.4)), Color.WHITE, Vector2(1, 0)])
		_meshes["jelly"] = merge(parts)
	var xs := []
	var cu := []
	var cl := []
	for i in n:
		var d := rng.randf() * track.length
		var f := track.frame(d)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var p := f.origin + f.basis.x * side * rng.randf_range(30.0, 110.0) + Vector3.UP * rng.randf_range(-6.0, 40.0)
		xs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(1.4, 3.6)), _above(p, 24.0)))
		cu.append(Color(rng.randf(), 0, 0, 0))
		cl.append(cols[i % cols.size()])
	_mm(_meshes["jelly"], smat("jelly"), xs, cu, cl, "jellyfish")


## Clarões de impacto de meteoros em rochas distantes.
func _impacts(n: int) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var xs := []
	var cu := []
	var cl := []
	for i in n:
		var p := _ground(_free_spot(rng.randf_range(span * 0.5, span * 1.0), rng.randf() * 360.0, rng.randf_range(-80.0, -20.0), 60.0), 6.0)
		xs.append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(30.0, 60.0)), p))
		cu.append(Color(rng.randf(), rng.randf_range(0.5, 0.9), 0.05, 0))
		cl.append(Color("ff8a3c"))
	_mm(q, smat("twinkle"), xs, cu, cl, "meteor_impacts")


## Espelhos solares girando em volta de uma torre que brilha (Miragem Solar).
func _solar_mirrors() -> void:
	var at := _ground(_ring_anchor(0.8, -20.0, 120.0), 2.0)
	var parts := [[cyl(6.0, 9.0, 90.0, 20), Transform3D(Basis(), Vector3(0, 45.0, 0)), Color("f0e6d8")],
		[sphere(10.0, 20), Transform3D(Basis(), Vector3(0, 95.0, 0)), Color("fff0b0"), Vector2(3.0, 0)],
		[slab(150.0, 150.0, 40.0, 6.0), Transform3D(X90.inverse(), Vector3(0, -3.0, 0)), Color("c89a6a")]]
	_node(merge(parts), _life_mat(), Transform3D(Basis(), at), null, "solar_tower")
	_halo_glow(at + Vector3.UP * 95.0, 120.0, Color("ffd27a"), 0.45)
	var dish := merge([[cyl(9.0, 9.0, 0.8, 28), Transform3D(), Color("bfe8ff"), Vector2(0.4, 0)], [cyl(0.8, 1.0, 8.0, 10), Transform3D(Basis(), Vector3(0, -4.0, 0)), Color("8a8aa0")]])
	for k in 10:
		var a := TAU * k / 10.0
		var p := at + Vector3(cos(a) * 58.0, 6.0, sin(a) * 58.0)
		var sp := _spinner(Transform3D(Basis(), p), Vector3.UP, 0.12)
		var tilt := Basis(Vector3.RIGHT, deg_to_rad(40.0))
		_node(dish, _life_mat(), Transform3D(tilt, Vector3.ZERO), sp)
		var top := at + Vector3.UP * 95.0
		var dirv := (top - p)
		var beam := cyl(1.2, 2.0, dirv.length(), 8)
		beam.cap_top = false
		beam.cap_bottom = false
		var bb := Basis(Quaternion(Vector3.UP, dirv.normalized()))
		_node(beam, smat("life_beam", {"col": Color("fff0b0"), "energy": 0.35, "pulse": 0.4, "phase": float(k)}), Transform3D(bb, (p + top) * 0.5), null, "solar_beams")


## Prisma cósmico: cristal triangular girando que abre a luz em feixes de arco-íris.
func _prism() -> void:
	var at := _ring_anchor(0.9, 70.0, 130.0)
	var sp := _spinner(Transform3D(Basis(), at), Vector3.UP, 0.12)
	# cristal de duas pontas com facetas, segurado por dois anéis
	var k6 := MeshKit.new()
	k6.crystal(30.0, 74.0, 6, Color("7fc4ff"), Color("ff9ae8"), Transform3D(), 0.30)
	k6.crystal(30.0, 74.0, 6, Color("7fc4ff"), Color("9affe0"), Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO), 0.30)
	_node(k6.commit(), SceneryBuilder.prop_material(envb.world), Transform3D(), sp, "prism_core")
	var parts := [[torus(40.0, 43.0, 48, 8), Transform3D(Basis(), Vector3(0, 48.0, 0)), Color("ffffff"), Vector2(2.0, 0)],
		[torus(40.0, 43.0, 48, 8), Transform3D(Basis(), Vector3(0, -48.0, 0)), Color("ffffff"), Vector2(2.0, 0)]]
	_node(merge(parts), _life_mat({"pulse": 1.0}), Transform3D(), sp, "prism")
	var rainbow := [Color("ff4a4a"), Color("ff9a3a"), Color("ffe04a"), Color("5aff7a"), Color("4ab8ff"), Color("9a6aff")]
	for k in rainbow.size():
		var beam := cyl(6.0, 30.0, 520.0, 16)
		beam.cap_top = false
		beam.cap_bottom = false
		var b := Basis(Vector3.UP, deg_to_rad(-25.0 + k * 10.0)) * Basis(Vector3.BACK, PI * 0.5 + deg_to_rad(-8.0 + k * 3.0))
		_node(beam, smat("life_beam", {"col": rainbow[k], "energy": 0.5, "pulse": 0.3, "phase": float(k)}), Transform3D(b, b * Vector3(0, -260.0, 0)), sp)
	var inb := cyl(5.0, 9.0, 600.0, 14)
	inb.cap_top = false
	inb.cap_bottom = false
	var ib := Basis(Vector3.BACK, deg_to_rad(-35.0))
	_node(inb, smat("life_beam", {"col": Color("ffffff"), "energy": 0.20}), Transform3D(ib, at + ib * Vector3(0, 300.0, 0)), null, "prism_input")


## Anel Solaris: anel colossal (mundo-anel) girando devagar com cidades acesas.
func _halo_ring() -> void:
	var at := center + Vector3(0, y_max - center.y + 150.0, -span * 0.9)
	var sp := _spinner(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(72.0)) * Basis(Vector3.BACK, deg_to_rad(15.0)), at), Vector3.UP, 0.02)
	var r := span * 0.9
	var parts := [[torus(r * 0.93, r, 128, 8), Transform3D(Basis.from_scale(Vector3(1, 0.25, 1))), Color("e8e0d0"), Vector2(0, 1)],
		[torus(r * 0.925, r * 0.94, 128, 6), Transform3D(), Color("ffb347"), Vector2(1.8, 0)]]
	_node(merge(parts), _life_mat({"light_col": Color("ffe0a0"), "window_grid": Vector2(260.0, 3.0)}), Transform3D(), sp, "halo_ring")
	_halo_glow(at, r * 0.8, Color("ffb347"), 0.2)


## Turbina gigante com pás de cristal girando (Grampo de Quartzo).
func _turbine() -> void:
	var at := _ring_anchor(0.8, 50.0, 120.0)
	var face := (center - at).normalized()
	face.y = 0.0
	var b := Basis.looking_at(face.normalized(), Vector3.UP)
	var base := [[cyl(6.0, 12.0, 110.0, 18), Transform3D(Basis(), Vector3(0, -55.0, 0)), Color("d8d0f0")],
		[capsule(8.0, 30.0, 16), Transform3D(X90, Vector3(0, 0, -6.0)), Color("e8e4ff")]]
	_node(merge(base), _life_mat(), Transform3D(b, at), null, "turbine")
	var sp := _spinner(Transform3D(b, at + b * Vector3(0, 0, 10.0)), Vector3.BACK, 0.45)
	var blades := [[sphere(7.0, 18), Transform3D(), Color("ffffff"), Vector2(1.5, 0)]]
	for k in 3:
		var a := TAU * k / 3.0
		var bb := Basis(Vector3.BACK, a)
		blades.append([capsule(5.5, 80.0, 12), Transform3D(bb * Basis.from_scale(Vector3(1.0, 1.0, 0.35)), bb * Vector3(0, 44.0, 0)), Color("b89cff"), Vector2(0.5, 2)])
	_node(merge(blades), _life_mat({"pulse": 1.0, "glow_energy": 1.0}), Transform3D(), sp)


## Esquadrilhas de jatos em V com rastros brancos (Anel de Mach).
func _jet_formations() -> void:
	if not _meshes.has("jet"):
		_meshes["jet"] = merge([[capsule(0.8, 8.0), Transform3D(X90), Color("f0f4ff")],
			[cyl(1.0, 1.0, 0.16, 20), Transform3D(Basis.from_scale(Vector3(3.6, 1, 1.6)), Vector3(0, 0, 1.4)), Color("ffd23a")],
			[sphere(0.5, 10), Transform3D(Basis(), Vector3(0, 0, 4.0)), Color("6fd8ff"), Vector2(2.5, 0)]])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for plane in 2:
		var ax := Vector3.RIGHT if plane == 0 else Vector3.UP
		for v in [[-0.5, 0.0], [0.5, 0.0], [0.5, 1.0], [-0.5, 0.0], [0.5, 1.0], [-0.5, 1.0]]:
			st.set_uv(Vector2(v[0] + 0.5, v[1]))
			st.add_vertex(ax * float(v[0]) + Vector3(0, 0, float(v[1])))
	var trail := st.commit()
	var jx := []
	var tx := []
	var cu := []
	for f in _n(4):
		var yaw := rng.randf() * TAU
		var b := Basis(Vector3.UP, yaw)
		var p := center + Vector3(rng.randf_range(-0.3, 0.3) * span, y_max - center.y + rng.randf_range(50.0, 120.0), rng.randf_range(-0.3, 0.3) * span)
		var c := Color(rng.randf(), 140.0, span * 2.6, 0.45)
		for k in 5:
			var off := Vector3((k - 2) * 9.0, 0, absf(k - 2) * 9.0)
			jx.append(Transform3D(b.scaled(Vector3.ONE * 1.4), p + b * off))
			tx.append(Transform3D(b * Basis.from_scale(Vector3(1.6, 1.6, 120.0)), p + b * (off + Vector3(0, 0, 6.0))))
			cu.append(c)
	_mm(_meshes["jet"], smat("life_lane"), jx, cu, [], "jets")
	_mm(trail, smat("life_streak", {"head_col": Color("ffffff"), "tail_col": Color("bfe8ff"), "energy": 0.9}), tx, cu, [], "contrails")
	_streaks(_n(6), Color("ffffff"), Color("ffd23a"), 120.0, 1.5, 300.0, 0.2, Vector2(150, 300), 0.15, "shooting_stars")
