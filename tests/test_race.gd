extends TestBase


## Piloto/maestria típicos de quem chegou à etapa sem gastar dinheiro (começo do zero).
static func typical_driver(stage_n: int) -> Array:
	if stage_n >= 25:
		return ["valentina", 6]
	if stage_n >= 18:
		return ["valentina", 4]
	if stage_n >= 10:
		return ["iris", 3]
	if stage_n >= 5:
		return ["rafa", 2]
	return ["rafa", 1]


func _cfg(stage_n: int, levels_val: int, seed: int, driver := "") -> Dictionary:
	var st := DataDB.stage(stage_n)
	var td := typical_driver(stage_n)
	if driver == "":
		driver = td[0]
	var lv := {}
	for c in ShipStats.CATS:
		lv[c] = levels_val
	return {"field": 8, "seed": seed, "difficulty": st.difficulty, "ai_level": st.ai_level, "ai_offset": st.ai_offset, "ai_spread": st.ai_spread, "ai_ace": st.ai_ace,
		"player_grid": st.player_grid, "player": {"driver": driver, "levels": lv, "mastery": td[1], "condition": 100.0}}


func _sim(stage_n: int, levels_val: int, seed: int, autopilot := true) -> RaceSim:
	var st := DataDB.stage(stage_n)
	var racers := RaceSetup.build(_cfg(stage_n, levels_val, seed))
	var sim := RaceSim.new()
	sim.setup(DataDB.track(st.circuit), racers, st.laps, seed)
	if autopilot:
		# habilidade fixa do piloto automático (mediana): só os rivais mudam de uma liga para outra
		sim.player.ai = AIBrain.from_driver(DataDB.driver(sim.player.driver_id), 5)
	return sim


func test_full_race_finishes() -> void:
	var sim := _sim(1, 1, 42)
	sim.run_to_end()
	check(sim.phase == RaceSim.Phase.FINISHED, "todos terminam")
	var res := sim.results()
	check(res.size() == 8, "8 competidores no resultado")
	var seen := {}
	for r in res:
		seen[r.pos] = true
		check(r.time > 40.0 and r.time < 240.0, "tempo plausível (%.1f s)" % r.time)
	check(seen.size() == 8, "posições únicas")
	for i in range(1, res.size()):
		check(res[i].time >= res[i - 1].time, "ordem por tempo")


func test_deterministic() -> void:
	var a := _sim(3, 2, 7)
	a.run_to_end()
	var b := _sim(3, 2, 7)
	b.run_to_end()
	var ra := a.results()
	var rb := b.results()
	var same := true
	for i in ra.size():
		if ra[i].idx != rb[i].idx or absf(ra[i].time - rb[i].time) > 0.0001:
			same = false
	check(same, "mesma semente = mesmo resultado")


func test_lane_change() -> void:
	var sim := _sim(1, 1, 3, false)
	check(not sim.player_steer(1), "sem direção durante a contagem")
	while sim.phase == RaceSim.Phase.COUNTDOWN:
		sim.step()
	for i in 240:
		sim.step()
	var p := sim.player
	check(p.free_steer, "jogador usa direção livre")
	# afasta os rivais para testar sem contato
	for r in sim.racers:
		if r != p:
			r.dist = p.dist - 400.0
	p.x = 0.0
	p.vx = 0.0
	# toque curto: desloca só um pouco (não pula para a próxima faixa)
	check(sim.player_steer(1), "toque aceito")
	for i in 5:
		sim.step()
	sim.player_steer(0, false)
	for i in 60:
		sim.step()
	near(p.x, RaceSim.STEER_NUDGE, 0.15, "toque desloca ~meia faixa (%.2f m)" % p.x)
	check(p.x < TrackData.LANE_W * 0.75, "toque não pula a faixa inteira")
	check(absf(p.vx) < 0.01, "solta: a nave endireita")
	# dois toques somam
	var x0 := p.x
	sim.player_steer(-1)
	sim.step()
	sim.player_steer(0, false)
	sim.player_steer(-1)
	sim.step()
	sim.player_steer(0, false)
	for i in 60:
		sim.step()
	near(x0 - p.x, RaceSim.STEER_NUDGE * 2.0, 0.2, "dois toques = dois desvios")
	# segurar: vai mais longe e cada vez mais rápido
	p.x = -TrackData.X_MAX + 0.5
	p.vx = 0.0
	p.has_target = false
	sim.player_steer(1)
	var v_early := 0.0
	for i in 30:
		sim.step()
		if i == 14:
			v_early = p.vx
	check(p.vx > v_early + 2.0, "segurando acelera a curva (%.1f → %.1f m/s)" % [v_early, p.vx])
	check(p.x > -TrackData.X_MAX + 0.5 + RaceSim.STEER_NUDGE * 1.5, "segurar vai além do toque")
	for i in 120:
		sim.step()
	near(p.x, TrackData.X_MAX, 0.01, "para na borda da pista")
	check(p.lane == TrackData.LANE_MAX, "faixa calculada pela posição")
	sim.player_steer(0, false)
	check(not sim.player_steer(1), "não sai da pista pela direita")
	# pista mais larga: 5 faixas para a IA
	check(TrackData.LANES == 5 and TrackData.ROAD_HALF > 8.0, "pista larga (5 faixas)")


## A virada é contínua: do toque ao segurar a velocidade nunca cai, a inversão passa por zero sem
## salto e nenhum passo da simulação dá tranco.
func test_steer_smooth() -> void:
	var sim := _sim(1, 1, 3, false)
	while sim.phase == RaceSim.Phase.COUNTDOWN:
		sim.step()
	for i in 240:
		sim.step()
	var p := sim.player
	for r in sim.racers:
		if r != p:
			r.dist = p.dist - 400.0
	p.x = -6.0
	p.vx = 0.0
	p.has_target = false
	var jerk := 0.0
	var a_prev := 0.0
	var v_prev := 0.0
	var dips := 0
	var back := 0
	var v_turn := 0.0
	var first := 0.0
	for i in 100:
		if i == 0:
			sim.player_steer(1)
		if i == 50:
			v_turn = p.vx
			sim.player_steer(-1, false)
		sim.step()
		if i == 1:
			first = p.vx
		var a := (p.vx - v_prev) / RaceSim.DT
		jerk = maxf(jerk, absf(a - a_prev))
		if i < 50 and p.vx < v_prev - 0.001:
			dips += 1
		if i >= 50 and i < 80 and p.vx > v_prev + 0.001:
			back += 1
		a_prev = a
		v_prev = p.vx
	check(first > 0.0, "responde já no primeiro instante")
	check(dips == 0, "segurando, a velocidade lateral nunca cai (%d quedas)" % dips)
	check(back == 0, "inversão de lado sem vaivém (%d)" % back)
	check(v_turn > 5.0 and p.vx < -5.0, "inverte o lado de verdade (%.1f → %.1f m/s)" % [v_turn, p.vx])
	check(jerk < 130.0, "sem tranco (maior salto de aceleração %.0f m/s²)" % jerk)


func _launch_q(hold_time: float) -> float:
	var sim := _sim(1, 1, 5, false)
	var t := 0.0
	while sim.phase == RaceSim.Phase.COUNTDOWN:
		sim.set_hold(t >= RaceSim.COUNTDOWN - hold_time)
		sim.step()
		t += RaceSim.DT
	return sim.player.launch_q


func test_turbo_start() -> void:
	var w := RaceSim.WINDOW_CENTER / RaceSim.CHARGE_RATE
	check(_launch_q(w) >= 1.0, "segurar até o centro da janela = largada perfeita")
	check(_launch_q(0.3) < 0.6, "soltar cedo = largada fraca")
	near(_launch_q(2.9), 0.15, 0.001, "segurar demais = motor afogado")
	check(_launch_q(0.0) < 0.2, "sem turbo = largada mínima")


func test_turbo_advantage() -> void:
	# mesma corrida, largada perfeita x afogada: a perfeita deve estar à frente após 5 s
	var d := []
	for hold in [RaceSim.WINDOW_CENTER / RaceSim.CHARGE_RATE, 2.9]:
		var sim := _sim(1, 1, 9, false)
		var t := 0.0
		while sim.phase == RaceSim.Phase.COUNTDOWN:
			sim.set_hold(t >= RaceSim.COUNTDOWN - hold)
			sim.step()
			t += RaceSim.DT
		for i in 300:
			sim.step()
		d.append(sim.player.dist)
	check(d[0] > d[1] + 5.0, "largada perfeita rende vantagem (%.1f m vs %.1f m)" % [d[0], d[1]])


func test_gates_offer_cards() -> void:
	var sim := _sim(1, 1, 11, true)
	var gates := 0
	var cards_ok := true
	while sim.phase != RaceSim.Phase.FINISHED and sim.time < 400.0:
		if sim.phase == RaceSim.Phase.COUNTDOWN:
			sim.set_hold(sim.player.charge < 0.8)
		if sim.phase == RaceSim.Phase.GATE:
			gates += 1
			var uniq := {}
			for c in sim.offered:
				uniq[c] = true
			cards_ok = cards_ok and sim.offered.size() >= 3 and uniq.size() == sim.offered.size()
			sim.pick_card(0)
			check(sim.phase == RaceSim.Phase.RUNNING, "corrida retoma após escolha")
		sim.step()
	check(gates == RaceSim.GATE_FRACTIONS.size() * sim.laps, "um portão por posição e volta (%d)" % gates)
	check(cards_ok, "3+ cartas distintas por portão")
	check(sim.player.cards_used.size() == gates, "cartas aplicadas")


func test_boost_pads() -> void:
	var sim := _sim(1, 3, 7)
	check(sim.pad_dists.size() == sim.track.boost_pads().size() * sim.laps, "placas em todas as voltas")
	# coloca o jogador logo antes da 1ª placa, na faixa dela, e compara com a faixa errada
	var hit := 0
	for wrong in [false, true]:
		var s2 := _sim(1, 3, 7)
		s2.cards_enabled = false
		s2.gate_dists.clear()
		var r := s2.player
		var lane: int = s2.pad_lanes[0]
		if wrong:
			lane = 1 if lane != 1 else -1
		r.lane = lane
		r.lane_from = lane
		r.x = r.lane_x(lane)
		r.dist = s2.pad_dists[0] - 3.0
		r.speed = 40.0
		s2.phase = RaceSim.Phase.RUNNING
		r.ai = null
		for i in 30:
			s2.step()
		var got := false
		for e in r.effects:
			if e.get("id", "") == "turbo_pad":
				got = true
		if not wrong:
			check(got and r.pads_hit == 1, "placa na faixa certa dá turbo")
		else:
			check(not got and r.pads_hit == 0, "faixa errada não pega a placa")
		hit += r.pads_hit
	check(hit == 1, "só uma placa coletada")


func test_no_attacks_mode() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var r := RaceSetup.make_racer(0, "rafa", {"thruster": 1, "hull": 1, "wings": 1, "shield": 1, "reactor": 1}, 1, 100)
	var bad := 0
	for i in 400:
		for id in CardSystem.offer(r, 3, false, rng):
			if DataDB.card(id).type == "missil":
				bad += 1
	check(bad == 0, "modo sem ataques nunca oferece mísseis")


func test_cards_data() -> void:
	var types := {}
	var rars := {}
	for c in DataDB.cards():
		types[c.type] = int(types.get(c.type, 0)) + 1
		rars[c.rarity] = true
		for k in ["id", "type", "name", "category", "rarity", "desc", "duration", "intensity", "power2", "icon"]:
			check(c.has(k), "carta %s tem %s" % [c.get("id", "?"), k])
	check(DataDB.cards().size() == 24, "24 cartas (6 tipos x 4 raridades)")
	check(types.size() == 6, "6 tipos de carta")
	for t in types:
		check(types[t] == 4, "%s em 4 raridades" % t)
	check(rars.size() == 4 and rars.has("ultrarraro") and rars.has("lendario"), "raridades comum/raro/ultrarraro/lendário")
	# raridade maior = carta mais forte
	for t in DataDB.card_types():
		var prev := 0.0
		for rar in ["comum", "raro", "ultrarraro", "lendario"]:
			var c := DataDB.card("%s_%s" % [t, rar])
			var v := float(c.intensity) + float(c.power2) * 0.001 + float(c.duration) * 0.0001
			check(v > prev, "%s %s mais forte que a anterior" % [t, rar])
			prev = v


func test_offer_distinct_types() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var r := RaceSetup.make_racer(0, "rafa", {"thruster": 1, "hull": 1, "wings": 1, "shield": 1, "reactor": 1}, 1, 100)
	var ok := true
	var rar := {}
	var types := {}
	for i in 2000:
		var o := CardSystem.offer(r, 3, true, rng)
		var seen := {}
		for id in o:
			var c := DataDB.card(id)
			if c.is_empty() or seen.has(c.type):
				ok = false
			seen[c.type] = true
			rar[c.rarity] = int(rar.get(c.rarity, 0)) + 1
			types[c.type] = true
		if o.size() != 3:
			ok = false
	check(ok, "3 cartas válidas de tipos distintos por portão")
	check(types.size() == 6, "todos os 6 tipos aparecem")
	check(int(rar.get("comum", 0)) > int(rar.get("raro", 0)) and int(rar.get("raro", 0)) > int(rar.get("ultrarraro", 0)) and int(rar.get("ultrarraro", 0)) > int(rar.get("lendario", 0)) and int(rar.get("lendario", 0)) > 0, "raridades ponderadas (lendária é rara)")


func test_every_card_applies() -> void:
	for c in DataDB.cards():
		var sim := _sim(2, 2, 21, true)
		while sim.phase == RaceSim.Phase.COUNTDOWN:
			sim.step()
		for i in 400:
			sim.step()
			if sim.phase == RaceSim.Phase.GATE:
				sim.pick_card(0)
		var p := sim.player
		var ev := CardSystem.apply(sim, p, c.id)
		check(ev.size() >= 1 and ev[0].type == "card", "%s aplica" % c.id)
		for i in 120:
			sim.step()
			if sim.phase == RaceSim.Phase.GATE:
				sim.pick_card(0)
		check(p.speed > 0.0 and p.speed < 130.0, "%s mantém velocidade plausível" % c.id)


func _running_sim(seed: int) -> RaceSim:
	var sim := _sim(1, 1, seed, false)
	sim.cards_enabled = false
	sim.gate_dists.clear()
	while sim.phase == RaceSim.Phase.COUNTDOWN:
		sim.step()
	for i in 200:
		sim.step()
	return sim


func test_missile_and_shield() -> void:
	var sim := _running_sim(31)
	var p := sim.player
	var target := sim.nearest_ahead(p, 70.0)
	if target == null:
		p.dist -= 30.0
		target = sim.nearest_ahead(p, 70.0)
	check(target != null, "existe alvo à frente")
	if target == null:
		return
	CardSystem.apply(sim, target, "escudo_comum")
	check(target.shields() == 1, "escudo comum: 1 bloqueio")
	var ev := CardSystem.apply(sim, p, "missil_comum")
	var fired := false
	for e in ev:
		if e.type == "missile_fire" and int(e.target) == target.idx:
			fired = true
	check(fired, "míssil disparado contra a nave à frente")
	check(sim.missiles.size() == 1, "míssil em voo (impacto depois do tempo de voo)")
	var blocked := false
	var hit := false
	for i in 120:
		sim.step()
		for e in sim.drain_events():
			if e.type == "attack_blocked" and int(e.racer) == target.idx:
				blocked = true
			if e.type == "attack_hit" and int(e.racer) == target.idx:
				hit = true
	check(blocked and not hit, "escudo bloqueia o míssil")
	check(target.shields() == 0, "escudo consumido")
	for r in sim.racers:
		if r != p and r != target:
			r.dist = target.dist - 400.0
	p.dist = target.dist - 40.0
	var v_before := target.speed
	CardSystem.apply(sim, p, "missil_lendario")
	for i in 60:
		sim.step()
		for e in sim.drain_events():
			if e.type == "attack_hit" and int(e.racer) == target.idx:
				hit = true
				v_before = v_before
	check(hit, "segundo míssil acerta")
	check(target.attacks_hit == 1, "alvo registra o acerto")
	# sem ninguém no alcance: dispara sem alvo
	var sim2 := _running_sim(32)
	for r in sim2.racers:
		if r != sim2.player:
			r.dist = sim2.player.dist - 300.0
	var ev3 := CardSystem.apply(sim2, sim2.player, "missil_comum")
	check(ev3[1].type == "missile_fire" and int(ev3[1].target) == -1 and sim2.missiles.is_empty(), "míssil sem alvo não acerta ninguém")


func test_missile_slows_target() -> void:
	var sim := _running_sim(33)
	var p := sim.player
	var o: Racer = null
	for r in sim.racers:
		if r != p:
			o = r
			break
	for r in sim.racers:
		if r != p and r != o:
			r.dist = p.dist - 200.0
	o.dist = p.dist + 30.0
	o.lane = (p.lane + 1) if p.lane < 1 else -1
	o.x = o.lane_x(o.lane)
	o.lane_from = o.lane
	var ev := CardSystem.missile_hit(sim, p, o, 0.3, "missil_lendario")
	check(ev[0].type == "attack_hit", "acerto direto")
	check(o.mods(true, false).top < 0.0, "alvo com máxima reduzida por instantes")


func test_rarity_scaling_reta() -> void:
	# reta lendária deixa a nave mais rápida em reta do que a comum
	var res := {}
	for rar in ["comum", "lendario"]:
		var sim := _running_sim(34)
		var p := sim.player
		CardSystem.apply(sim, p, "reta_" + rar)
		res[rar] = p.mods(true, false).top
		check(p.mods(false, false).top == 0.0, "reta_%s não vale em curva" % rar)
	check(float(res.lendario) > float(res.comum) * 2.0, "lendária bem mais forte que comum")


func test_exit_and_pass_boost() -> void:
	var sim := _running_sim(35)
	var p := sim.player
	CardSystem.apply(sim, p, "saida_raro")
	p.exit_t = 0.0
	check(p.mods(true, false).accel < 0.5, "sem bônus fora da saída de curva")
	p.exit_t = 1.0
	check(p.mods(true, false).accel >= 0.75, "bônus de aceleração na saída de curva")
	# saída real: atravessar o circuito gera eventos de exit_boost
	var exits := 0
	p.ai = AIBrain.from_driver(DataDB.driver(p.driver_id), 3)
	CardSystem.apply(sim, p, "saida_lendario")
	for i in 900:
		sim.step()
		for e in sim.drain_events():
			if e.type == "exit_boost" and int(e.racer) == p.idx:
				exits += 1
	check(exits >= 1, "saída de curva detectada (%d)" % exits)
	# impulso: ultrapassagem com a carta ativa
	var before := p.effects.size()
	CardSystem.apply(sim, p, "impulso_comum")
	CardSystem.on_overtake(sim, p)
	var got := false
	for e in p.effects:
		if e.id == "impulso_pass":
			got = true
	check(got, "ultrapassagem com impulso dá turbo")
	var q: Racer = sim.racers[(p.idx + 1) % sim.racers.size()]
	var n0 := q.effects.size()
	CardSystem.on_overtake(sim, q)
	check(q.effects.size() == n0, "sem a carta, ultrapassar não dá impulso")


func test_rear_collision() -> void:
	var sim := _running_sim(36)
	var p := sim.player
	var o: Racer = null
	for r in sim.racers:
		if r != p:
			o = r
			break
	for r in sim.racers:
		if r != p and r != o:
			r.dist = p.dist - 300.0
	o.lane = p.lane
	o.lane_from = o.lane
	o.x = p.x
	o.lane_t = 1.0
	o.dist = p.dist + 6.0
	o.speed = 30.0
	p.speed = 60.0
	p.ai = null
	var hit := false
	var loss := 0.0
	for i in 20:
		sim.step()
		for e in sim.drain_events():
			if e.type == "rear_hit" and int(e.racer) == p.idx:
				hit = true
				loss = float(e.loss)
	check(hit, "bater por trás gera batida traseira")
	check(loss >= RaceSim.REAR_LOSS, "quem bate perde velocidade (%.2f)" % loss)
	check(p.speed < o.speed, "nave de trás fica mais lenta que a da frente")
	check(p.collisions >= 1, "batida registrada")
	# com escudo a perda cai pela metade (e a armadura reduz ainda mais)
	var sim2 := _running_sim(36)
	var p2 := sim2.player
	var o2: Racer = sim2.racers[o.idx]
	for r in sim2.racers:
		if r != p2 and r != o2:
			r.dist = p2.dist - 300.0
	CardSystem.apply(sim2, p2, "escudo_comum")
	o2.lane = p2.lane
	o2.lane_from = o2.lane
	o2.x = p2.x
	o2.lane_t = 1.0
	o2.dist = p2.dist + 6.0
	o2.speed = 30.0
	p2.speed = 60.0
	p2.ai = null
	var loss2 := -1.0
	for i in 20:
		sim2.step()
		for e in sim2.drain_events():
			if e.type == "rear_hit" and int(e.racer) == p2.idx:
				loss2 = float(e.loss)
	check(loss2 >= 0.0 and loss2 < loss * 0.6, "escudo reduz a perda na batida (%.2f < %.2f)" % [loss2, loss])


func test_collision_side() -> void:
	var sim := _sim(1, 1, 41, false)
	while sim.phase == RaceSim.Phase.COUNTDOWN:
		sim.step()
	for i in 120:
		sim.step()
	var p := sim.player
	var o: Racer = null
	for r in sim.racers:
		if r != p:
			o = r
			break
	# força um rival ao lado e manda o jogador trocar para cima dele
	p.lane = 0
	p.lane_from = 0
	p.x = 0.0
	p.lane_t = 1.0
	p.lane_cd = 0.0
	o.lane = 1
	o.lane_from = 1
	o.x = 4.0
	o.lane_t = 1.0
	o.dist = p.dist + 1.0
	o.speed = p.speed
	for r in sim.racers:
		if r != p and r != o and absf(r.dist - p.dist) < 12.0:
			r.dist -= 40.0
	var v0 := p.speed
	check(sim.change_lane(p, 1), "troca iniciada")
	var collided := false
	for i in 40:
		sim.step()
		for e in sim.drain_events():
			if e.type == "collision":
				collided = true
	check(collided, "colisão lateral detectada")
	check(p.lane == 0, "instigador volta para a faixa de origem")
	check(p.collisions >= 1 and o.collisions >= 1, "ambos registram o contato")


func test_blocking_no_pass_through() -> void:
	var sim := _sim(1, 1, 51, false)
	while sim.phase == RaceSim.Phase.COUNTDOWN:
		sim.step()
	var p := sim.player
	var ok := true
	for i in 2400:
		sim.step()
		if sim.phase == RaceSim.Phase.GATE:
			sim.pick_card(0)
		for o in sim.racers:
			if o != p and absf(o.x - p.x) < 1.0 and not o.is_changing() and not p.is_changing():
				var dd := o.dist - p.dist
				if absf(dd) < RaceSim.CAR_GAP - 0.05:
					ok = false
	check(ok, "carros na mesma faixa nunca se sobrepõem")


func test_ai_behaviour() -> void:
	var sim := _sim(10, 4, 61, true)
	var lane_changes := 0
	while sim.phase != RaceSim.Phase.FINISHED and sim.time < 500.0:
		if sim.phase == RaceSim.Phase.GATE:
			sim.pick_card(0)
		sim.step()
		for e in sim.drain_events():
			if e.type == "lane" and e.racer != sim.player.idx:
				lane_changes += 1
	var ot := 0
	for r in sim.racers:
		if not r.is_player:
			ot += r.overtakes
	check(lane_changes > 10, "IA troca de faixa (%d)" % lane_changes)
	check(ot > 0, "IA ultrapassa (%d)" % ot)


## Meta de cada liga: chance de cumprir o objetivo com a nave recomendada e um piloto mediano.
## A STAGE_OFFSET de tools/data/build_data.py foi calibrada por simulação para essa curva.
const TARGET := {"bronze": 0.80, "prata": 0.70, "ouro": 0.62, "platina": 0.55, "diamante": 0.48, "elite": 0.42, "campeao": 0.35}


## A dificuldade sobe liga a liga de forma racional: nave recomendada nunca cai, ás cada vez mais
## forte, rivais mais parelhos entre si e pilotos melhores.
func test_difficulty_curve() -> void:
	var last := {}
	var order: Array = TARGET.keys()
	for st: Dictionary in DataDB.stages():
		if not last.is_empty():
			check(order.find(st.tier) >= order.find(last.tier), "ligas em ordem (etapa %d)" % st.n)
			check(float(st.ai_level) >= float(last.ai_level) and float(st.ai_level) - float(last.ai_level) <= 1.0, "nível recomendado sobe sem saltos (etapa %d)" % st.n)
			check(int(st.recommended_power) >= int(last.recommended_power), "potência recomendada não cai (etapa %d)" % st.n)
			check(int(st.difficulty) >= int(last.difficulty), "pilotagem dos rivais não cai (etapa %d)" % st.n)
			check(float(st.ai_ace) >= float(last.ai_ace) and float(st.ai_spread) <= float(last.ai_spread), "ás mais forte e grid mais parelho (etapa %d)" % st.n)
		check(float(st.ai_level) == floorf(float(st.ai_level)), "nível recomendado é inteiro: dá para igualar (etapa %d)" % st.n)
		check(float(st.ai_offset) >= -2.2 and float(st.ai_offset) <= 0.0, "ajuste dos rivais dentro da faixa (etapa %d)" % st.n)
		last = st


## Cada rival corre com uma nave diferente e só um deles é o ás (da prata em diante).
func test_rival_ships() -> void:
	check(DataDB.ships().size() >= 14, "coleção de naves dos rivais")
	for d: Dictionary in DataDB.drivers():
		var sh := DataDB.ship(String(d.ship))
		check(not sh.is_empty() and ResourceLoader.exists("res://assets/models/rivals/%s.glb" % d.ship), "%s tem nave própria" % d.id)
		check(ResourceLoader.exists("res://assets/icons/ships/%s.png" % d.id), "%s tem miniatura da nave" % d.id)
		check((sh.nozzles as Array).size() >= 1 and float(sh.tip[0]) > 0.8, "%s: bocais e pontas para as chamas e rastros" % d.ship)
	for n: int in [1, 6, 12, 20, 30]:
		for seed in 6:
			var seen := {}
			var aces := 0
			for r in RaceSetup.build(_cfg(n, 3, 900 + seed)):
				if r.is_player:
					check(r.is_ace == false, "jogador não é o ás")
					continue
				check(not seen.has(r.ship) and r.ship != "", "etapa %d: naves sem repetição" % n)
				seen[r.ship] = true
				aces += int(r.is_ace)
			check(aces == (0 if DataDB.stage(n).tier == "bronze" else 1), "etapa %d: um ás da prata em diante (%d)" % [n, aces])


## Simulação: com a nave recomendada o objetivo sai perto da meta da liga (sem rubber-banding);
## três níveis abaixo raramente sai. Uma função por etapa: a suíte roda em paralelo.
func test_balance_e01() -> void: _balance(1)
func test_balance_e05() -> void: _balance(5)
func test_balance_e10() -> void: _balance(10)
# e30 é o mais longo: fica nesta ordem para cair sozinho em uma das 4 partes
func test_balance_e30() -> void: _balance(30)
func test_balance_e20() -> void: _balance(20)
func test_balance_e25() -> void: _balance(25)
func test_balance_e15() -> void: _balance(15)


func _balance(stage: int) -> void:
	var st := DataDB.stage(stage)
	var lv := int(st.ai_level)
	var n := 24
	var ok := {"eq": 0, "weak": 0}
	var avg := 0.0
	for s in n:
		for mode: String in (["eq", "weak"] if s < 10 and lv > 3 else ["eq"]):
			var sim := _sim(stage, lv if mode == "eq" else lv - 3, 1000 + s * 17 + stage)
			sim.run_to_end()
			if sim.player.position <= int(st.objective.max):
				ok[mode] += 1
			if mode == "eq":
				avg += float(sim.player.position) / n
	var t: float = TARGET[st.tier]
	# folga de ~2,6 desvios da amostra: pega erro de calibração sem depender da sorte
	var slack := 2.6 * sqrt(n * t * (1.0 - t))
	print("    etapa %d (%s, nv %d): objetivo %d/%d (meta %d%%), pos média %.1f; nv-3: %d/10" % [stage, st.tier, lv, ok.eq, n, roundi(t * 100.0), avg, ok.weak])
	check(ok.eq >= n * t - slack, "etapa %d alcançável com a nave recomendada (%d/%d)" % [stage, ok.eq, n])
	check(ok.eq <= n * t + slack, "etapa %d não sai de graça (%d/%d)" % [stage, ok.eq, n])
	check(ok.weak <= 3, "etapa %d: nave 3 níveis abaixo raramente cumpre (%d/10)" % [stage, ok.weak])
