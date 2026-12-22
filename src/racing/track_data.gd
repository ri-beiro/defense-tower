class_name TrackData
extends RefCounted
## Geometria de um circuito: Curve3D fechada (Catmull-Rom), curvatura amostrada e
## conversões distância de corrida <-> posição 3D. Usada tanto pela simulação (headless)
## quanto pelo construtor visual, garantindo que ambos vejam exatamente a mesma pista.

const LANE_W := 3.4          ## largura de cada faixa (m)
const LANES := 5             ## faixas da IA: -2..2 (o jogador dirige livre entre as bordas)
const LANE_MAX := 2          ## faixa mais externa de cada lado
const ROAD_HALF := LANE_W * LANES * 0.5   ## meia largura do asfalto (8,5 m)
const X_MAX := ROAD_HALF - 1.15          ## até onde o centro da nave chega (meia nave + folga)
const SAMPLE_STEP := 2.0     ## resolução das tabelas de curvatura (m)

var id: String
var name: String
var style: String
var lighting: String
var difficulty: int = 1
var curve: Curve3D
var length: float = 0.0
var start_offset: float = 0.0
## curvatura assinada (1/m) por amostra; positiva = curva à direita (no sentido da corrida)
var curvature := PackedFloat32Array()
## raio mínimo à frente (para a IA e o limite de velocidade), por amostra
var corners: int = 0
## inclinação lateral do deque por amostra (rad; positiva = lado direito desce, curva à direita)
var bank := PackedFloat32Array()
var _gate_cache: Array[float] = []
var _pad_cache: Array[Vector2] = []
var _pads_built := false


static func from_dict(d: Dictionary) -> TrackData:
	var t := TrackData.new()
	t.id = d.get("id", "")
	t.name = d.get("name", "")
	t.style = d.get("style", "moderno")
	t.lighting = d.get("lighting", "tarde")
	t.difficulty = int(d.get("difficulty", 1))
	t.corners = int(d.get("corners", 0))
	t.start_offset = float(d.get("start_offset", 0.0))
	var pts: Array = d.get("points", [])
	t._build_curve(pts)
	return t


func _build_curve(pts: Array) -> void:
	curve = Curve3D.new()
	curve.bake_interval = 1.0
	var n := pts.size()
	var P: Array[Vector3] = []
	for p in pts:
		P.append(Vector3(p[0], p[1], p[2]))
	# Catmull-Rom -> alças Bézier (mesma regra do gerador Python)
	for i in n:
		var p0 := P[(i - 1 + n) % n]
		var p2 := P[(i + 1) % n]
		var tan := (p2 - p0) / 6.0
		curve.add_point(P[i], -tan, tan)
	curve.add_point(P[0], -(P[1] - P[n - 1]) / 6.0, (P[1] - P[n - 1]) / 6.0)
	length = curve.get_baked_length()
	_sample_curvature()


func _sample_curvature() -> void:
	var n := int(ceil(length / SAMPLE_STEP))
	curvature.resize(n)
	for i in n:
		var d := i * SAMPLE_STEP
		var a := _flat_dir(d - 6.0)
		var b := _flat_dir(d + 6.0)
		# ângulo assinado entre direções; com -Z à frente e +X à direita, a.x*b.z - a.z*b.x > 0 = vira à direita
		var ang := atan2(a.x * b.z - a.z * b.x, a.dot(b))
		curvature[i] = ang / 12.0
	_sample_bank()


const BANK_MAX := 0.19       ## ~11°
const BANK_SMOOTH := 13      ## amostras para cada lado (entra e sai da inclinação sem tranco)


## Só visual: a simulação usa distância e posição lateral, que não mudam com a inclinação.
func _sample_bank() -> void:
	var n := curvature.size()
	var raw := PackedFloat32Array()
	raw.resize(n)
	for i in n:
		raw[i] = clampf(curvature[i] * 9.0, -BANK_MAX, BANK_MAX)
	# duas médias móveis = perfil em sino, contínuo
	for _p in 2:
		var out := PackedFloat32Array()
		out.resize(n)
		var acc := 0.0
		for j in range(-BANK_SMOOTH, BANK_SMOOTH + 1):
			acc += raw[posmod(j, n)]
		for i in n:
			out[i] = acc / (2 * BANK_SMOOTH + 1)
			acc += raw[(i + BANK_SMOOTH + 1) % n] - raw[posmod(i - BANK_SMOOTH, n)]
		raw = out
	bank = raw


func bank_at(curve_d: float) -> float:
	var n := bank.size()
	if n == 0:
		return 0.0
	var x := fposmod(curve_d, length) / SAMPLE_STEP
	var i := int(x)
	return lerpf(bank[i % n], bank[(i + 1) % n], x - i)


func _flat_dir(curve_d: float) -> Vector3:
	var a := curve.sample_baked(wrapf(curve_d - 1.0, 0.0, length))
	var b := curve.sample_baked(wrapf(curve_d + 1.0, 0.0, length))
	var v := b - a
	v.y = 0.0
	return v.normalized()


## Converte distância de corrida (desde a largada, cresce com as voltas) para distância na curva.
func curve_dist(race_d: float) -> float:
	return wrapf(start_offset + race_d, 0.0, length)


func curvature_at(race_d: float) -> float:
	var i := int(curve_dist(race_d) / SAMPLE_STEP) % curvature.size()
	return curvature[i]


## Fração de reta (|curvatura| < 0.004) nos próximos `ahead` metros.
func straight_frac_ahead(race_d: float, ahead: float) -> float:
	var steps := maxi(1, int(ahead / 8.0))
	var n := 0
	for s in steps:
		if absf(curvature_at(race_d + s * 8.0)) < 0.004:
			n += 1
	return float(n) / float(steps)


## Menor raio (m) nos próximos `ahead` metros e a distância até ele.
func tightest_ahead(race_d: float, ahead: float) -> Vector2:
	var best_k := 0.0
	var best_d := ahead
	var steps := int(ahead / 6.0)
	for s in steps + 1:
		var dd := s * 6.0
		var k := absf(curvature_at(race_d + dd))
		if k > best_k:
			best_k = k
			best_d = dd
	return Vector2(1.0 / maxf(best_k, 0.0001), best_d)


## Transform na pista: origem no centro da faixa lateral `lateral` (m, + = direita), -Z = frente.
func transform_at(race_d: float, lateral: float, lift: float = 0.0) -> Transform3D:
	var cd := curve_dist(race_d)
	var p := curve.sample_baked(cd, true)
	var p2 := curve.sample_baked(wrapf(cd + 2.0, 0.0, length), true)
	var fwd := (p2 - p).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	var bk := bank_at(cd)
	if absf(bk) > 0.0005:
		right = right * cos(bk) - up * sin(bk)
		up = right.cross(fwd).normalized()
	var basis := Basis(right, up, -fwd)
	return Transform3D(basis, p + right * lateral + up * lift)


## Frame na distância da curva (sem deslocamento de largada) — usado pelo construtor visual.
func frame(curve_d: float) -> Transform3D:
	return transform_at(curve_d - start_offset, 0.0)


func lane_x(lane: int) -> float:
	return float(lane) * LANE_W


## Posição (fração da volta) de cada portão de habilidade: perto da posição nominal
## (RaceSim.GATE_FRACTIONS), deslocada para o trecho mais reto em ±7% da volta.
func gate_fracs() -> Array[float]:
	if not _gate_cache.is_empty():
		return _gate_cache
	for f in RaceSim.GATE_FRACTIONS:
		var best := f
		var best_k := INF
		var o := -0.07
		while o <= 0.0701:
			var d := (f + o) * length
			var acc := 0.0
			var s := -30.0
			while s <= 30.0:
				acc += absf(curvature_at(d + s))
				s += 6.0
			acc += absf(o) * 0.02
			if acc < best_k:
				best_k = acc
				best = f + o
			o += 0.01
		_gate_cache.append(best)
	return _gate_cache


## Placas de turbo (power-ups na pista): Vector2(distância na volta, faixa -2..2).
## Ficam na saída das curvas, no início de cada reta com 60 m ou mais, longe da largada e
## dos portões. Determinístico: depende só do traçado.
func boost_pads() -> Array[Vector2]:
	if _pads_built:
		return _pad_cache
	_pads_built = true
	var gates := gate_fracs()
	var was_corner := false
	var last_k := 0.0
	var last_pad := -INF
	var d := 160.0
	var i := 0
	while d < length - 140.0:
		var k := curvature_at(d)
		if absf(k) > 0.005:
			was_corner = true
			last_k = k
		elif was_corner and absf(k) < 0.004:
			var clear := true
			var s := 0.0
			while s <= 40.0:
				if absf(curvature_at(d + s)) > 0.0055:
					clear = false
				s += 6.0
			for g in gates:
				if absf(g * length - (d + 15.0)) < 45.0:
					clear = false
			if clear and d - last_pad > 140.0:
				# alterna entre a faixa de fora da curva que terminou, o meio e a de dentro
				var out_lane := -1 if last_k > 0.0 else 1
				var lane: int = [out_lane * 2, 0, -out_lane, out_lane, -out_lane * 2][(i + id.length()) % 5]
				_pad_cache.append(Vector2(d + 15.0, lane))
				last_pad = d
				i += 1
			was_corner = false
		d += 4.0
	return _pad_cache
