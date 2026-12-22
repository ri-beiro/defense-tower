class_name MeshKit
extends RefCounted
## Oficina de malhas procedurais: junta tornos, caixas chanfradas, tubos curvos, rochas e cristais
## numa malha só (uma draw call), com cor por vértice e UV2 = (brilho próprio, tipo de superfície).
## Tipos em UV2.y: 0 liso · 1 janelas acesas (UV em metros) · 2 cristal · 3 folhagem que balança ·
## 4 rocha. Tudo com cantos arredondados e normais suaves.

const WIN := 1.0
const CRYSTAL := 2.0
const LEAF := 3.0
const ROCK := 4.0

var V := PackedVector3Array()
var N := PackedVector3Array()
var U := PackedVector2Array()
var U2 := PackedVector2Array()
var C := PackedColorArray()
var I := PackedInt32Array()


static func at(x: float, y: float, z: float, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))


## Triângulo informado no sentido anti-horário visto de fora; a engine usa o horário como frente.
func _tri(a: int, b: int, c: int) -> void:
	I.append(a)
	I.append(c)
	I.append(b)


## Superfície a partir de anéis (de baixo para cima; ângulo crescente x→z): normais suaves.
func grid(rows: Array, cols: Array, g := Vector2.ZERO, closed := true, xf := Transform3D.IDENTITY) -> void:
	var base := V.size()
	var nr := rows.size()
	var nc: int = rows[0].size()
	var nb := xf.basis.inverse().transposed()
	var per := 0.0
	for j in nr:
		var r: PackedVector3Array = rows[j]
		var r0: PackedVector3Array = rows[maxi(j - 1, 0)]
		var r1: PackedVector3Array = rows[mini(j + 1, nr - 1)]
		per = 0.0
		for i in nc:
			var a := (i - 1 + nc - 1) % (nc - 1) if closed else maxi(i - 1, 0)
			var b := (i + 1) % (nc - 1) if closed else mini(i + 1, nc - 1)
			if closed and i == nc - 1:
				a = nc - 2
				b = 1
			var du := r[b] - r[a]
			if du.length_squared() < 1e-8:      # ponta: usa o anel vizinho
				var rr := r1 if j == 0 else r0
				du = rr[b] - rr[a]
			var nn := (r1[i] - r0[i]).cross(du)
			nn = nn.normalized() if nn.length_squared() > 1e-12 else Vector3.UP
			V.append(xf * r[i])
			N.append((nb * nn).normalized())
			U.append(Vector2(per, r[i].y))
			U2.append(g)
			C.append(cols[j] if cols.size() > 1 else cols[0])
			if i < nc - 1:
				per += maxf(r[i].distance_to(r[i + 1]), 0.001)
	for j in nr - 1:
		for i in nc - 1:
			var a := base + j * nc + i
			_tri(a, a + nc + 1, a + 1)
			_tri(a, a + nc, a + nc + 1)


## Torno: gira o perfil (raio, altura). Quinas fortes (> 45°) ficam vivas, o resto é suave.
func lathe(prof: Array, seg: int, col: Color, g := Vector2.ZERO, xf := Transform3D.IDENTITY, col2 = null, squash := Vector2.ONE) -> void:
	var start := 0
	for k in range(1, prof.size()):
		var last := k == prof.size() - 1
		var crease := false
		if not last:
			var a: Vector2 = (prof[k] - prof[k - 1]).normalized()
			var b: Vector2 = (prof[k + 1] - prof[k]).normalized()
			crease = a.dot(b) < 0.7
		if last or crease:
			var rows := []
			var cols := []
			for m in range(start, k + 1):
				var p: Vector2 = prof[m]
				var row := PackedVector3Array()
				for i in seg + 1:
					var an := TAU * (i % seg) / seg
					row.append(Vector3(cos(an) * p.x * squash.x, p.y, sin(an) * p.x * squash.y))
				rows.append(row)
				var y0: float = prof[0].y
				var y1: float = prof[prof.size() - 1].y
				cols.append(col if col2 == null else col.lerp(col2, clampf((p.y - y0) / maxf(0.01, y1 - y0), 0, 1)))
			grid(rows, cols, g, true, xf)
			start = k


func cyl(r0: float, r1: float, h: float, seg: int, col: Color, g := Vector2.ZERO, xf := Transform3D.IDENTITY) -> void:
	lathe([Vector2(r0, 0), Vector2(r1, h), Vector2(0.001, h)], seg, col, g, xf)


func ball(r: float, seg: int, col: Color, g := Vector2.ZERO, xf := Transform3D.IDENTITY, sq := 1.0) -> void:
	var p := []
	var m := maxi(4, seg / 2)
	for k in m + 1:
		var a := -PI * 0.5 + PI * k / m
		p.append(Vector2(maxf(0.001, cos(a) * r), sin(a) * r * sq))
	lathe(p, seg, col, g, xf)


func capsule(r: float, h: float, seg: int, col: Color, g := Vector2.ZERO, xf := Transform3D.IDENTITY) -> void:
	var p := []
	for k in 5:
		var a := -PI * 0.5 + PI * 0.5 * k / 4.0
		p.append(Vector2(maxf(0.001, cos(a) * r), -h * 0.5 + r + sin(a) * r))
	for k in 5:
		var a := PI * 0.5 * k / 4.0
		p.append(Vector2(maxf(0.001, cos(a) * r), h * 0.5 - r + sin(a) * r))
	lathe(p, seg, col, g, xf)


func torus(r: float, t: float, seg: int, ts: int, col: Color, g := Vector2.ZERO, xf := Transform3D.IDENTITY, flat := 1.0, a0 := 0.0, a1 := TAU) -> void:
	var rows := []
	for j in ts + 1:
		var b := TAU * j / ts
		var row := PackedVector3Array()
		for i in seg + 1:
			var a := a0 + (a1 - a0) * i / seg
			var rr := r + cos(b) * t
			row.append(Vector3(cos(a) * rr, sin(b) * t * flat, sin(a) * rr))
		rows.append(row)
	var full := absf(a1 - a0 - TAU) < 0.001
	grid(rows, [col], g, full, xf)


## Caixa em pé (y de 0 a h) com cantos arredondados na planta e chanfro no topo.
func rbox(w: float, h: float, d: float, r: float, col: Color, g := Vector2.ZERO, xf := Transform3D.IDENTITY, seg := 2, top_col = null, taper := 1.0) -> void:
	r = minf(r, minf(w, d) * 0.49)
	var bev := minf(r * 0.6, h * 0.3)
	var ring := func(inset: float, y: float, sc: float) -> PackedVector3Array:
		var row := PackedVector3Array()
		var cs := [Vector2(w * 0.5 - r, d * 0.5 - r), Vector2(-w * 0.5 + r, d * 0.5 - r), Vector2(-w * 0.5 + r, -d * 0.5 + r), Vector2(w * 0.5 - r, -d * 0.5 + r)]
		for ci in 4:
			for k in seg + 1:
				var a := (float(ci) + float(k) / seg) * PI * 0.5
				var p: Vector2 = cs[ci] + Vector2(cos(a), sin(a)) * maxf(r - inset, 0.0)
				row.append(Vector3(p.x * sc, y, p.y * sc))
		row.append(row[0])
		return row
	# normais analíticas (faces planas de verdade)
	var rows := [ring.call(0.0, 0.0, 1.0), ring.call(0.0, h - bev, taper), ring.call(bev, h, taper)]
	var nb := xf.basis.inverse().transposed()
	var tc: Color = col if top_col == null else top_col
	for pass_i in 2:
		var base := V.size()
		for j in 2:
			var row: PackedVector3Array = rows[pass_i + j]
			var per := 0.0
			for i in row.size():
				var ci := (i / (seg + 1)) % 4
				var k := i % (seg + 1) if i < row.size() - 1 else 0
				var a := (float(ci) + float(k) / seg) * PI * 0.5
				if i == row.size() - 1:
					a = 0.0
				var nn := Vector3(cos(a), 0.0 if pass_i == 0 else (0.3 if j == 0 else 1.2), sin(a)).normalized()
				V.append(xf * row[i])
				N.append((nb * nn).normalized())
				U.append(Vector2(per, row[i].y))
				U2.append(g if pass_i == 0 else Vector2(g.x if g.y < 0.5 else 0.0, 0.0 if g.y < 2.5 else g.y))
				C.append(col if pass_i == 0 else tc)
				if i < row.size() - 1:
					per += row[i].distance_to(row[i + 1])
		var nc: int = rows[0].size()
		for i in nc - 1:
			var a := base + i
			_tri(a, a + nc + 1, a + 1)
			_tri(a, a + nc, a + nc + 1)
	# tampa
	var top: PackedVector3Array = rows[2]
	var b2 := V.size()
	V.append(xf * Vector3(0, h, 0))
	N.append((nb * Vector3.UP).normalized())
	U.append(Vector2.ZERO)
	U2.append(Vector2(g.x if g.y < 0.5 else 0.0, 0.0))
	C.append(tc)
	for p in top:
		V.append(xf * p)
		N.append((nb * Vector3.UP).normalized())
		U.append(Vector2.ZERO)
		U2.append(Vector2(g.x if g.y < 0.5 else 0.0, 0.0))
		C.append(tc)
	for i in top.size() - 1:
		_tri(b2, b2 + 2 + i, b2 + 1 + i)


## Caixa centrada (todas as direções), fechada embaixo.
func block(w: float, h: float, d: float, r: float, col: Color, g := Vector2.ZERO, xf := Transform3D.IDENTITY) -> void:
	rbox(w, h * 0.5, d, r, col, g, xf)
	rbox(w, h * 0.5, d, r, col, g, xf * Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO))


## Tubo por pontos (tronco curvo, arco, cabo): raio de r0 a r1.
func tube(pts: Array, r0: float, r1: float, seg: int, col: Color, g := Vector2.ZERO, xf := Transform3D.IDENTITY, col2 = null) -> void:
	var rows := []
	var cols := []
	var n := pts.size()
	var ref := Vector3.RIGHT
	for k in n:
		var t: Vector3 = (pts[mini(k + 1, n - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var bx := (ref - t * ref.dot(t))
		bx = bx.normalized() if bx.length() > 0.05 else (Vector3.BACK - t * t.z).normalized()
		ref = bx
		var bz := bx.cross(t).normalized()
		var r := lerpf(r0, r1, float(k) / (n - 1))
		var row := PackedVector3Array()
		for i in seg + 1:
			var a := TAU * (i % seg) / seg
			row.append(pts[k] + bx * cos(a) * r + bz * sin(a) * r)
		rows.append(row)
		cols.append(col if col2 == null else col.lerp(col2, float(k) / (n - 1)))
	grid(rows, cols, g, true, xf)


## Rocha: coluna girada com ruído no raio. prof = [(raio, altura)], cor de baixo para cima.
func rock(prof: Array, seg: int, amp: float, sd: int, col0: Color, col1: Color, kind := ROCK, xf := Transform3D.IDENTITY, freq := 0.35, glow := 0.0) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = sd
	nz.frequency = freq
	nz.fractal_octaves = 2
	var rows := []
	var cols := []
	var y0: float = prof[0].y
	var y1: float = prof[prof.size() - 1].y
	var rm := 0.0
	for p in prof:
		rm = maxf(rm, p.x)
	for p in prof:
		var row := PackedVector3Array()
		for i in seg + 1:
			var a := TAU * (i % seg) / seg
			var q := Vector3(cos(a) * 3.0, p.y / rm * 3.0, sin(a) * 3.0)
			var r: float = p.x * (1.0 + nz.get_noise_3dv(q) * amp * 2.0)
			row.append(Vector3(cos(a) * r, p.y + nz.get_noise_3dv(q + Vector3(9, 9, 9)) * amp * p.x * 0.6, sin(a) * r))
		rows.append(row)
		cols.append(col0.lerp(col1, pow(clampf((p.y - y0) / maxf(0.01, y1 - y0), 0, 1), 0.8)))
	grid(rows, cols, Vector2(glow, kind), true, xf)


## Pedregulho / copa: esfera achatada com ruído.
func boulder(r: float, sq: float, seg: int, amp: float, sd: int, col0: Color, col1: Color, kind := ROCK, xf := Transform3D.IDENTITY) -> void:
	var p := []
	var m := maxi(4, seg * 2 / 3)
	for k in m + 1:
		var a := -PI * 0.5 + PI * k / m
		p.append(Vector2(maxf(0.002, cos(a) * r), sin(a) * r * sq))
	rock(p, seg, amp, sd, col0, col1, kind, xf, 0.3)


## Cristal: prisma de n lados com facetas vivas e ponta chanfrada.
func crystal(r: float, h: float, sides: int, col0: Color, col1: Color, xf := Transform3D.IDENTITY, glow := 0.35) -> void:
	var nb := xf.basis.inverse().transposed()
	var ring := [Vector2(r * 0.72, 0.0), Vector2(r, h * 0.62), Vector2(r * 0.16, h)]
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		for k in 2:
			var p0: Vector2 = ring[k]
			var p1: Vector2 = ring[k + 1]
			var q := [Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x), Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x),
				Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x), Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x)]
			var nn: Vector3 = (nb * (q[2] - q[0]).cross(q[1] - q[0])).normalized()
			var b := V.size()
			for m in 4:
				V.append(xf * q[m])
				N.append(nn)
				U.append(Vector2(q[m].x, q[m].y))
				U2.append(Vector2(glow, CRYSTAL))
				C.append(col0.lerp(col1, clampf(q[m].y / h, 0, 1)) * (1.0 + 0.10 * ((i % 3) - 1)))
			_tri(b, b + 3, b + 1)
			_tri(b, b + 2, b + 3)
	var b2 := V.size()
	V.append(xf * Vector3(0, h * 1.02, 0))
	N.append((nb * Vector3.UP).normalized())
	U.append(Vector2.ZERO)
	U2.append(Vector2(glow * 1.6, CRYSTAL))
	C.append(col1.lightened(0.3))
	for i in sides + 1:
		var a := TAU * i / sides
		V.append(xf * Vector3(cos(a) * r * 0.16, h, sin(a) * r * 0.16))
		N.append((nb * Vector3.UP).normalized())
		U.append(Vector2.ZERO)
		U2.append(Vector2(glow * 1.6, CRYSTAL))
		C.append(col1.lightened(0.3))
	for i in sides:
		_tri(b2, b2 + 2 + i, b2 + 1 + i)


## Folha larga e arqueada (palmeira): duas faces, com nervura.
func frond(length: float, width: float, droop: float, col: Color, xf: Transform3D) -> void:
	var n := 5
	var rows := [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for k in n + 1:
		var t := float(k) / n
		var y := sin(t * 1.7) * length * 0.26 - t * t * droop
		var w := width * sin(PI * (0.12 + 0.86 * t))
		rows[0].append(Vector3(t * length, y - w * 0.35, w))
		rows[1].append(Vector3(t * length, y, 0))
		rows[2].append(Vector3(t * length, y - w * 0.35, -w))
	var nb := xf.basis.inverse().transposed()
	var b := V.size()
	for j in 3:
		for k in n + 1:
			V.append(xf * rows[j][k])
			N.append((nb * Vector3(0, 1.0, (1 - j) * 0.55)).normalized())
			U.append(Vector2(float(k) / n, j))
			U2.append(Vector2(0, LEAF))
			C.append(col.lightened(0.12 if j == 1 else 0.0))
	for j in 2:
		for k in n:
			var a := b + j * (n + 1) + k
			_tri(a, a + n + 1, a + 1)
			_tri(a + 1, a + n + 1, a + n + 2)
			_tri(a, a + 1, a + n + 1)
			_tri(a + 1, a + n + 2, a + n + 1)


func commit(m: ArrayMesh = null) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_TEX_UV2] = U2
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_INDEX] = I
	if m == null:
		m = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
