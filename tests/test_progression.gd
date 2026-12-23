extends TestBase

const NOW := 1781000000


func _p() -> Dictionary:
	return Profile.create(NOW)


func test_new_profile() -> void:
	var p := _p()
	check(p.parts.size() == 5, "só as 5 peças da nave, sem sobressalentes")
	for k in ["credits", "tokens", "diamonds"]:
		check(int(p.currencies[k]) == 0, "começa com zero de %s" % k)
	for pt: Dictionary in p.parts:
		check(int(pt.level) == 1, "peças iniciais no nível 1")
	for c in ShipStats.CATS:
		check(not PartInventory.find(p, int(p.equipped[c])).is_empty(), "equipada válida: %s" % c)
	check(p.drivers.size() == 26, "26 pilotos no perfil")
	check(p.drivers.values().filter(func(d: Dictionary) -> bool: return d.owned).size() == 1 and p.drivers.rafa.owned, "só um piloto inicial")


func test_merge_basic() -> void:
	var p := _p()
	check(PartInventory.find_pair(p, "thruster").is_empty(), "sem par de fusão de graça no começo")
	PartInventory.add_part(p, "thruster", 1)
	var pair := PartInventory.find_pair(p, "thruster")
	check(pair.size() == 2, "par de motores nível 1 encontrado")
	check(pair.has(int(p.equipped.thruster)), "par usa a peça equipada")
	var r := PartInventory.merge(p, pair[0], pair[1], NOW)
	check(r.ok and r.to == 2, "1+1 → 2")
	check(int(PartInventory.find(p, int(p.equipped.thruster)).level) == 2, "peça fundida fica equipada")
	check(p.stats.merges == 1 and p.merge_history.size() == 1, "histórico registrado")


func test_merge_invalid() -> void:
	var p := _p()
	var motor := int(p.equipped.thruster)
	var tires := int(p.equipped.wings)
	check(PartInventory.merge_error(p, motor, tires) != "", "categorias diferentes não fundem")
	check(PartInventory.merge_error(p, motor, motor) != "", "mesma peça não funde consigo")
	var a := PartInventory.add_part(p, "hull", 3)
	var b := PartInventory.add_part(p, "hull", 4)
	check(PartInventory.merge_error(p, a, b) != "", "níveis diferentes não fundem")
	check(not PartInventory.merge(p, a, b, NOW).ok, "merge inválido não altera")
	check(not PartInventory.find(p, a).is_empty() and not PartInventory.find(p, b).is_empty(), "peças preservadas")


func test_merge_to_13() -> void:
	var p := _p()
	var a := PartInventory.add_part(p, "reactor", 12)
	var b := PartInventory.add_part(p, "reactor", 12)
	var r := PartInventory.merge(p, a, b, NOW)
	check(r.ok and r.to == 13, "12 + 12 → 13")
	var c := PartInventory.add_part(p, "reactor", 13)
	check(PartInventory.merge_error(p, r.uid, c) != "", "13 + 13 bloqueado (nível máximo)")
	check(PartInventory.max_level(p) == 13, "nível máximo registrado")
	# cadeia completa 1 → 13 usando 2^12 peças é inviável; validamos a cadeia nível a nível
	var p2 := _p()
	var cur := PartInventory.add_part(p2, "shield", 1)
	for lv in range(1, 13):
		var other := PartInventory.add_part(p2, "shield", lv)
		var m := PartInventory.merge(p2, cur, other, NOW)
		check(m.ok and m.to == lv + 1, "cadeia %d → %d" % [lv, lv + 1])
		cur = m.uid
	check(int(PartInventory.find(p2, cur).level) == 13, "cadeia termina no 13")


func test_stats_monotonic() -> void:
	var prev := -1.0
	for lv in range(1, 14):
		var levels := {}
		for c in ShipStats.CATS:
			levels[c] = lv
		var ph := ShipStats.physics(levels)
		check(ph.v_top > prev, "velocidade cresce com o nível %d" % lv)
		prev = ph.v_top
	check(ShipStats.visual_tier(1) == 0 and ShipStats.visual_tier(13) == 4, "tiers visuais 0..4")


func test_economy() -> void:
	var p := _p()
	check(Economy.draw_part(p, RandomNumberGenerator.new()).is_empty(), "sem moedas, sem sorteio")
	p.currencies.credits = 5000
	var c0 := int(p.currencies.credits)
	check(not Economy.spend(p, {"credits": c0 + 1}), "não gasta além do saldo")
	check(int(p.currencies.credits) == c0, "saldo intacto")
	var price := Economy.part_price(1)
	var uid := Economy.buy_part(p, "thruster", 1)
	check(uid > 0 and int(p.currencies.credits) == c0 - price, "compra debita o preço")
	check(Economy.buy_part(p, "thruster", 9) == -1, "não compra acima do nível da oficina")
	p.currencies.diamonds = Economy.CHOICE_COST
	var cr0 := int(p.currencies.credits)
	var got := Economy.buy_choice(p, "shield")
	check(String(got.get("cat", "")) == "shield" and int(got.level) == Economy.kit_level(p), "peça à escolha entrega a categoria e o nível mostrados")
	check(int(p.currencies.diamonds) == 0 and int(p.currencies.credits) == cr0, "peça à escolha custa só diamantes")
	check(Economy.buy_choice(p, "shield").is_empty(), "sem diamantes, sem peça")
	check(Economy.buy_choice(p, "inexistente").is_empty(), "categoria inválida não cobra")
	var st := DataDB.stage(5)
	var r1 := Economy.race_reward(st, 1, 8, false)
	var r8 := Economy.race_reward(st, 8, 8, false)
	check(r1.credits > r8.credits, "recompensa cai com a posição")
	for k in r1:
		check(k in ["credits", "xp"], "corrida só paga moedas e XP (%s)" % k)
	var dc := Economy.draw_cost(p)
	var w1 := Economy.race_reward(st, 1, 8, false, dc)
	var w2 := Economy.race_reward(st, 2, 8, false, dc)
	var w3 := Economy.race_reward(st, 3, 8, false, dc)
	check(int(w1.credits) < dc * 0.4 and int(w1.credits) > dc * 0.28, "vencer paga cerca de um terço de sorteio")
	check(int(Economy.race_reward(st, 1, 8, true, dc).credits) < int(w1.credits), "corrida livre paga menos que a liga")
	check(int(w1.credits) > int(w2.credits) and int(w2.credits) > int(w3.credits), "2º e 3º ganham menos")
	var prev := dc + 1
	var ok := true
	for pos in range(1, 9):
		var c := Economy.race_credits(dc, pos, 8)
		ok = ok and c < prev and c > 0
		prev = c
	check(ok, "créditos caem a cada posição")
	check(Economy.race_credits(dc, 1, 16) == Economy.race_credits(dc, 1, 8) and Economy.race_credits(dc, 16, 16) < Economy.race_credits(dc, 8, 16), "Cosmos Prix: mesma escala esticada")
	# peça no pódio é sorte (1º tem mais chance que o 3º; fora do pódio nunca)
	var prng := RandomNumberGenerator.new()
	prng.seed = 5
	var hits := [0, 0, 0, 0, 0]
	for i in 2000:
		for q in 5:
			if not Economy.podium_part(p, q + 1, prng).is_empty():
				hits[q] += 1
	check(hits[0] > hits[1] and hits[1] > hits[2] and hits[2] > 0 and hits[3] == 0 and hits[0] < 400, "peça do pódio é chance, não garantia %s" % [hits])
	for l in range(1, ShipStats.MAX_LEVEL + 1):
		check(PartInventory.sell_value(l) < Economy.part_price(l) * 0.3, "vender peça nível %d não paga outro sorteio" % l)
	check(Economy.draws_value(p, 1.0) == dc and int(Economy.resolve(p, {"draws": 0.5}).credits) == Economy.draws_value(p, 0.5), "prêmio em fração de sorteio vira Moedas")
	var lv0 := int(p.level)
	Economy.add_xp(p, 5000)
	check(int(p.level) > lv0, "XP sobe nível do jogador")


func test_draw_parts() -> void:
	var p := _p()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	p.currencies.credits = 1000000
	var base := Economy.draw_base(p)
	var c0 := int(p.currencies.credits)
	var cost := Economy.draw_cost(p)
	var got := Economy.draw_part(p, rng)
	check(not got.is_empty() and int(p.currencies.credits) == c0 - cost, "sorteio debita o custo")
	check(int(got.level) >= base and int(got.level) <= base + 2, "nível sorteado entre base e base+2")
	check(not PartInventory.find(p, int(got.uid)).is_empty(), "peça sorteada entra no inventário")
	# odds somam 1 e melhoram com o nível do sorteio
	var prev := 0.0
	for dl in range(1, Economy.DRAW_MAX_LEVEL + 1):
		var o := Economy.draw_odds(dl)
		check(absf(o[0] + o[1] + o[2] - 1.0) < 0.0001, "chances somam 100%% (nv %d)" % dl)
		check(o[1] + o[2] >= prev, "chances de nível alto não caem (nv %d)" % dl)
		prev = o[1] + o[2]
	# nível do sorteio sobe com a contagem
	p.draw = {"level": 1, "count": 0}
	var ups := 0
	for i in Economy.draws_to_next(1):
		if Economy.inv_full(p):
			p.inv_slots = Economy.INV_MAX_SLOTS
		if bool(Economy.draw_part(p, rng).get("level_up", false)):
			ups += 1
	check(ups == 1 and int(p.draw.level) == 2 and int(p.draw.count) == 0, "nível de sorteio sobe após %d sorteios" % Economy.draws_to_next(1))
	# inventário cheio bloqueia o sorteio sem cobrar
	p.inv_slots = Economy.INV_BASE_SLOTS
	while not Economy.inv_full(p):
		PartInventory.add_part(p, "hull", 1)
	var c1 := int(p.currencies.credits)
	check(Economy.draw_part(p, rng).is_empty() and int(p.currencies.credits) == c1, "inventário cheio: sem sorteio e sem cobrança")
	p.currencies.diamonds = Economy.INV_EXPAND_COST
	check(Economy.expand_inventory(p) and Economy.inv_slots(p) == Economy.INV_BASE_SLOTS + 5, "+5 vagas com diamantes")
	check(not Economy.expand_inventory(p), "sem diamantes, sem vagas")
	# sem créditos
	p.currencies.credits = 0
	check(Economy.draw_part(p, rng).is_empty(), "sem créditos, sem sorteio")
	# bônus das etiquetas do Hangar cresce com o nível
	for c in ShipStats.CATS:
		check(ShipStats.part_bonus(c, 1) > 0.0 and ShipStats.part_bonus(c, 13) > ShipStats.part_bonus(c, 7), "bônus de %s cresce com o nível" % c)


func test_leagues() -> void:
	var p := _p()
	check(LeagueSystem.is_unlocked(p, 1) and not LeagueSystem.is_unlocked(p, 2), "só a etapa 1 liberada")
	var r := LeagueSystem.complete(p, 1, 5)
	check(not r.completed and not LeagueSystem.is_unlocked(p, 2), "5º lugar não cumpre objetivo top 3")
	r = LeagueSystem.complete(p, 1, 2)
	check(r.completed and r.first_clear and r.unlocked_next and r.stars == 2, "2º lugar libera a 2 (2 estrelas)")
	r = LeagueSystem.complete(p, 1, 1)
	check(not r.first_clear and LeagueSystem.record(p, 1).stars == 3, "melhora para 3 estrelas sem repetir bônus")
	check(DataDB.stages().size() == 30, "30 etapas")
	var tiers := {}
	for s in DataDB.stages():
		tiers[s.tier] = true
		check(DataDB.circuit(s.circuit).size() > 0, "etapa %d tem circuito válido" % s.n)
	check(tiers.size() == 7, "7 ligas")
	for i in 29:
		LeagueSystem.complete(p, int(p.leagues.unlocked), 1)
	check(int(p.leagues.unlocked) == 30 and LeagueSystem.cleared_count(p) == 30, "progressão até a etapa 30")
	check(LeagueSystem.unlocked_circuits(p).size() == 24, "todos os circuitos liberados ao fim")


func test_drivers() -> void:
	var p := _p()
	check(DataDB.drivers().size() == 26, "26 pilotos")
	var rar := {}
	for d in DataDB.drivers():
		rar[d.rarity] = true
		for k in ["name", "nation", "rarity", "attrs", "ability", "ability_desc", "cards", "ai"]:
			check(d.has(k), "%s tem %s" % [d.id, k])
	check(rar.size() == 6, "6 raridades (com mítico)")
	# mítico: exige etapa 20 concluída e 60 tokens
	var pm := _p()
	pm.currencies.tokens = 999
	check(DriverSystem.recruit(pm, "halley") != "", "mítico bloqueado antes da etapa 20")
	pm.leagues.unlocked = 21
	for i in range(1, 21):
		var k := str(i)
		if not pm.leagues.stages.has(k):
			pm.leagues.stages[k] = {}
		pm.leagues.stages[k].completed = true
	var cleared := MissionSystem.stat_value(pm, "stage_cleared")
	if cleared >= 20:
		check(DriverSystem.recruit(pm, "halley") == "", "mítico recrutável após a etapa 20")
		check(int(pm.currencies.tokens) == 999 - 60, "mítico custa 60 tokens")
	else:
		check(false, "stage_cleared não refletiu as etapas (%d)" % cleared)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for did in RaceSetup.pick_ai_drivers(15, "rafa", 10, rng):
		check(DataDB.driver(did).rarity != "mitico", "mítico não corre como rival")
	var st: Dictionary = p.drivers.rafa
	DriverSystem.on_race(st, 1, 8, NOW + 10, "teste")
	check(float(st.condition) == 100.0 - DriverSystem.COND_PER_RACE and int(st.races) == 1 and int(st.wins) == 1, "condição e histórico após corrida")
	DriverSystem.regen(st, NOW + 10 + 3600)
	near(float(st.condition), 100.0, 0.01, "regenera 15/h (limitado a 100)")
	st.condition = 50.0
	st.cond_ts = NOW + 9000
	DriverSystem.regen(st, NOW)   # relógio voltou
	near(float(st.condition), 50.0, 0.001, "relógio voltando não regenera")
	check(DriverSystem.condition_penalty(20.0) <= 0.025, "penalidade baixa mesmo exausto")
	# quem tem um piloto só corre pelo menos 12 vezes seguidas sem perder ritmo; recuperar cobra só o que falta
	check(DriverSystem.condition_penalty(100.0 - 12 * DriverSystem.COND_PER_RACE) == 0.0, "12 corridas seguidas sem cansaço")
	var rp := Profile.create(NOW)
	check(Economy.recover_cost(rp, 95.0) < Economy.recover_cost(rp, 50.0) and Economy.recover_cost(rp, 50.0) < Economy.recover_cost(rp, 0.0), "recuperação proporcional ao cansaço")
	check(Economy.recover_cost(rp, 50.0) < Economy.race_credits(Economy.draw_cost(rp), 1, 8), "uma vitória paga meia recuperação")
	st.mastery_xp = DriverSystem.mastery_xp_needed(1)
	check(DriverSystem.can_level_mastery(st, 99), "maestria pronta com XP + diamantes")
	check(not DriverSystem.can_level_mastery(st, 0), "maestria exige diamantes")
	p.currencies.diamonds = DriverSystem.mastery_cost(1)
	check(DriverSystem.level_mastery(p, "rafa") == "" and int(p.currencies.diamonds) == 0 and int(st.mastery) == 2, "maestria consome diamantes")
	var a1 := DriverSystem.attrs("rafa", 1)
	var a10 := DriverSystem.attrs("rafa", 10)
	check(a10.ritmo > a1.ritmo, "maestria melhora atributos")


func test_missions_and_clock() -> void:
	var p := _p()
	check(MissionSystem.refresh(p, NOW), "primeiras missões geradas")
	check(p.missions.list.size() == 3, "3 missões por dia")
	check(not MissionSystem.refresh(p, NOW + 60), "mesmo dia não rola de novo")
	var m: Dictionary = p.missions.list[0]
	check(MissionSystem.progress(p, m) == 0, "progresso começa em zero")
	p.stats[m.stat] = int(p.stats.get(m.stat, 0)) + int(m.target)
	if m.stat == "merges":
		pass
	check(MissionSystem.progress(p, m) >= int(m.target) or m.stat in ["max_part_level"], "progresso conta estatísticas novas")
	var c0: Dictionary = p.currencies.duplicate()
	var got := MissionSystem.claim(p, 0)
	check(not got.is_empty(), "missão concluída pode ser resgatada")
	check(MissionSystem.claim(p, 0).is_empty(), "não resgata duas vezes")
	# relógio para trás: nada é regenerado e o relógio efetivo não volta
	var day := String(p.missions.day)
	MissionSystem.refresh(p, NOW - 86400 * 3)
	check(p.missions.day == day, "voltar a data não troca missões")
	check(MissionSystem.effective_now(p, NOW - 86400).clock_back, "detecta relógio voltando")
	# dia seguinte: novas missões com base nas estatísticas atuais
	check(MissionSystem.refresh(p, NOW + 86400 + 10), "novo dia gera novas missões")
	for mm in p.missions.list:
		check(MissionSystem.progress(p, mm) == 0, "missões novas exigem progresso novo")


func test_achievements() -> void:
	var p := _p()
	var a: Dictionary = DataDB.progression().achievements[0]
	check(MissionSystem.achievement_state(p, a) == "locked", "conquista bloqueada no início")
	p.stats.races = 1
	check(MissionSystem.achievement_state(p, a) == "ready", "conquista pronta")
	check(not MissionSystem.claim_achievement(p, a.id).is_empty(), "conquista resgatada")
	check(MissionSystem.achievement_state(p, a) == "claimed", "permanece resgatada")


func test_pass() -> void:
	var p := _p()
	PassSystem.refresh(p, NOW)
	check(int(p.pass.season) >= 1, "temporada calculada")
	var lvs := PassSystem.levels()
	var ups := PassSystem.add_xp(p, int(lvs[0].xp) + int(lvs[1].xp))
	check(ups == 2 and int(p.pass.level) == 2, "XP sobe níveis do passe")
	check(PassSystem.can_claim(p, 1) and not PassSystem.can_claim(p, 3), "resgate só de níveis alcançados")
	check(not PassSystem.claim(p, 1).is_empty() and not PassSystem.can_claim(p, 1), "resgate único")
	p.stats.wins = int(p.stats.wins) + 50
	var done := PassSystem.check_challenges(p)
	check(done.has("pc_wins"), "desafio da temporada concluído")
	var s := int(p.pass.season)
	PassSystem.refresh(p, PassSystem.season_end(s) + 10)
	check(int(p.pass.season) == s + 1 and int(p.pass.level) == 0, "nova temporada reinicia o passe")


## Passe premium: segunda trilha paga, retroativa, uma temporada por compra.
func test_pass_premium() -> void:
	var p := _p()
	PassSystem.refresh(p, NOW)
	for l in PassSystem.levels():
		check(l.has("premium") and not l.reward.has("diamonds"), "nível %d: trilha paga existe e a grátis não dá diamantes" % int(l.level))
	var f := PassSystem.track_total(p, false)
	var g := PassSystem.track_total(p, true)
	check(int(g.kit) > int(f.kit) * 4 and int(g.tokens) > int(f.tokens) and int(g.diamonds) > 0, "premium dá bem mais que o grátis")
	p.pass.level = 5
	check(not PassSystem.can_claim(p, 1, true) and PassSystem.claim(p, 1, true).is_empty(), "sem compra, trilha premium bloqueada")
	check(ShopSystem.product_ids().has(PassSystem.PRODUCT), "produto do passe consultado na Play")
	check(ShopSystem.grant_purchase(p, "pass-1", [PassSystem.PRODUCT]) == 0 and PassSystem.is_premium(p), "compra libera o premium")
	ShopSystem.grant_purchase(p, "pass-1", [PassSystem.PRODUCT])
	check(int(p.pass.queued) == 0, "mesma compra não vale duas vezes")
	var d0 := int(p.currencies.diamonds)
	check(PassSystem.claimable_count(p) == 10, "níveis já alcançados liberam na hora")
	PassSystem.claim_all(p)
	check(PassSystem.claimable_count(p) == 0 and int(p.currencies.diamonds) > d0, "resgatar tudo entrega as duas trilhas")
	# save e volta: números viram float no JSON e não podem liberar resgate repetido
	var back: Dictionary = JSON.parse_string(JSON.stringify(p))
	check(PassSystem.claimable_count(back) == 0, "resgates sobrevivem ao save")
	p.pass.level = 10
	d0 = int(p.currencies.diamonds)
	ShopSystem.grant_purchase(p, "pass-2", [PassSystem.PRODUCT])
	var s := int(p.pass.season)
	PassSystem.refresh(p, PassSystem.season_end(s) + 10)
	check(int(p.currencies.diamonds) > d0, "prêmio pago esquecido é entregue na virada")
	check(PassSystem.is_premium(p) and int(p.pass.queued) == 0 and p.pass.claimed_premium.is_empty(), "segunda compra vale para a temporada seguinte")
	PassSystem.refresh(p, PassSystem.season_end(s + 1) + 10)
	check(not PassSystem.is_premium(p), "premium termina com a temporada")
	var old := _p()
	for k in ["premium", "claimed_premium", "queued"]:
		old.pass.erase(k)
	old = Profile.migrate(old, NOW)
	check(old.pass.premium == false and old.pass.claimed_premium == [], "save antigo ganha os campos do premium")


func test_grand_prix() -> void:
	var p := _p()
	GrandPrix.start(p, NOW)
	check(p.gp.active and p.gp.field.size() == 15 and p.gp.circuits.size() == 4, "GP com 16 e 4 rodadas")
	var ids := {}
	for f in p.gp.field:
		ids[f.driver] = true
	check(ids.size() == 15 and not ids.has(p.active_driver), "rivais distintos, sem o piloto do jogador")
	for rnd in 4:
		var cfg := GrandPrix.race_cfg(p, {"driver": "rafa", "levels": Profile.equipped_levels(p), "mastery": 1, "condition": 100.0})
		var racers := RaceSetup.build(cfg)
		check(racers.size() == 16, "16 carros na rodada %d" % (rnd + 1))
		var sim := RaceSim.new()
		sim.setup(DataDB.track(GrandPrix.next_circuit(p)), racers, 1, 77 + rnd, false, false)
		sim.player.ai = AIBrain.from_driver(DataDB.driver("rafa"), 3)
		sim.run_to_end()
		check(sim.gate_dists.is_empty(), "GP sem portões de cartas")
		var res: Array = []
		for r in sim.racers:
			res.append({"driver": r.driver_id, "pos": r.position, "player": r.is_player})
		var out := GrandPrix.record_round(p, res)
		check(out.finished == (rnd == 3), "fim só na 4ª rodada")
	var total := 0
	for k in p.gp.standings:
		total += int(p.gp.standings[k])
	check(total == 101 * 4, "pontos distribuídos (101 por rodada)")
	check(not p.gp.active, "GP encerrado")
	check(GrandPrix.table(p).size() == 16, "tabela com 16")


func test_save_codec() -> void:
	var p := _p()
	var text := SaveCodec.encode(p)
	var back := SaveCodec.decode(text)
	check(back.size() > 0 and int(back.currencies.credits) == int(p.currencies.credits), "ida e volta")
	check(SaveCodec.decode(text.replace("\"credits\\\":0", "\"credits\\\":999999")).is_empty(), "adulteração detectada (checksum)")
	check(SaveCodec.decode(text.substr(0, text.length() / 2)).is_empty(), "arquivo truncado rejeitado")
	check(SaveCodec.decode("lixo{").is_empty(), "lixo rejeitado")


func test_save_files_and_recovery() -> void:
	var dir := "user://test_save"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/p.save"
	var bak := dir + "/p.bak"
	var p := _p()
	p.currencies.credits = 4321
	check(SaveCodec.write_atomic(path, SaveCodec.encode(p)), "gravação atômica")
	check(int(SaveCodec.read(path).currencies.credits) == 4321, "leitura do disco")
	SaveCodec.write_atomic(bak, FileAccess.get_file_as_string(path))
	# corrompe o principal
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{corrompido")
	f.close()
	check(SaveCodec.read(path).is_empty(), "principal corrompido detectado")
	check(int(SaveCodec.read(bak).currencies.credits) == 4321, "backup recupera o progresso")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(bak)


func test_migration() -> void:
	var p := _p()
	# simula perfil v1 antigo e incompleto
	p.version = 1
	p.stats.erase("clean_races")
	p.settings.erase("camera")
	p.erase("pass")
	p.drivers.erase("cometa")
	p.equipped.thruster = 99999
	var m := Profile.migrate(p, NOW)
	check(int(m.version) == Profile.VERSION, "versão atualizada")
	check(m.stats.has("clean_races") and m.settings.has("camera") and m.has("pass"), "chaves faltantes recriadas")
	check(m.drivers.has("cometa"), "piloto novo adicionado")
	check(not PartInventory.find(m, int(m.equipped.thruster)).is_empty(), "equipamento inválido reparado")


func test_migration_cars_to_ships() -> void:
	# perfil v2 (tema de carros): categorias antigas devem virar as peças da nave, níveis preservados
	var p := _p()
	var old := {"thruster": "motor", "hull": "body", "wings": "tires", "shield": "fwing", "reactor": "rwing"}
	var lv := {}
	for part in p.parts:
		part.level = 3
		part.cat = old[part.cat]
	var eq := {}
	for k in p.equipped:
		eq[old[k]] = p.equipped[k]
		lv[k] = int(PartInventory.find(p, int(p.equipped[k])).level)
	p.equipped = eq
	p.merge_history = [{"cat": "rwing", "from": 2, "to": 3, "ts": NOW}]
	p.version = 2
	var m := Profile.migrate(p, NOW)
	for c in ShipStats.CATS:
		check(m.equipped.has(c), "equipado migrado: " + c)
		check(int(PartInventory.find(m, int(m.equipped[c])).level) == 3, "nível preservado: " + c)
	for part in m.parts:
		check(part.cat in ShipStats.CATS, "categoria da peça migrada")
	check(m.merge_history[0].cat == "reactor", "histórico de fusão migrado")
	check(not m.equipped.has("motor"), "categoria antiga removida")


func test_three_currencies() -> void:
	# só existem Moedas, Peças de piloto e Diamantes
	check(Economy.CURRENCIES == ["credits", "tokens", "diamonds"], "moedas: só três")
	var fresh := Profile.create(NOW)
	check(fresh.currencies.keys().size() == 3 and int(fresh.currencies.diamonds) == 0, "moedas: perfil novo só tem as três")
	for k in ShopSystem.PACKS:
		for g in k.give:
			check(g in Economy.CURRENCIES, "loja: pacote %s entrega moeda válida" % k.id)
	# save antigo: Fragmentos e Materiais viram Moedas
	var old := Profile.create(NOW)
	old.version = 3
	old.currencies.fragments = 10
	old.currencies.materials = 2
	var c0 := int(old.currencies.credits)
	old = Profile.migrate(old, NOW)
	check(not old.currencies.has("fragments") and not old.currencies.has("materials"), "migração: moedas antigas removidas")
	check(int(old.currencies.credits) == c0 + 10 * 15 + 2 * 40, "migração: moedas antigas viram Moedas")
	# recompensa antiga (dados de terceiros/saves) também vira Moedas
	var q := Profile.create(NOW)
	var c1 := int(q.currencies.credits)
	var out := Economy.grant(q, {"fragments": 2, "credits": 10})
	check(int(q.currencies.credits) == c1 + 40 and int(out.credits) == 40 and not q.currencies.has("fragments"), "recompensa antiga vira Moedas")
	# nenhum dado do jogo paga Fragmentos ou Materiais
	for lv in PassSystem.levels():
		for g in lv.reward:
			check(g not in Economy.LEGACY, "passe sem moeda antiga")


func test_shop() -> void:
	var p := _p()
	var now := 1_800_000_000
	p.missions.max_seen = now
	check(int(Profile.create(NOW).currencies.diamonds) == 0, "loja: todo jogador começa com 0 diamantes")
	var old := Profile.create(NOW)
	old.currencies.erase("diamonds")
	old.shop.erase("ads")
	old = Profile.migrate(old, NOW)
	check(int(old.currencies.get("diamonds", -1)) == 0 and old.shop.has("granted"), "loja: save antigo ganha 0 diamantes na migração")
	p.currencies.diamonds = 0
	var offers := ShopSystem.daily_offers(p, now)
	check(offers.size() == 3 and offers[0].cost.is_empty(), "loja: 3 ofertas do dia, presente grátis")
	for o in offers.slice(1):
		check(o.cost.keys() == ["diamonds"], "loja: oferta %s custa diamantes" % o.id)
	for k in ShopSystem.PACKS:
		check(ShopSystem.pack_cost(p, k.id).keys() == ["diamonds"], "loja: pacote %s custa diamantes" % k.id)
	var c0 := int(p.currencies.credits)
	var g := ShopSystem.buy_offer(p, now, "gift")
	check(not g.is_empty() and int(p.currencies.credits) > c0, "loja: presente diário concede moedas")
	check(ShopSystem.buy_offer(p, now, "gift").is_empty(), "loja: presente só uma vez por dia")
	check(ShopSystem.free_count(p, now) == 0, "loja: sem presente pendente depois de resgatar")
	p.currencies.credits = 10_000_000
	check(ShopSystem.buy_offer(p, now, "part").is_empty() and ShopSystem.buy_pack(p, "tok_s").is_empty(), "loja: moedas não compram nada, só diamantes")
	p.currencies.diamonds = 500
	var n0: int = p.parts.size()
	var r := ShopSystem.buy_offer(p, now, "part")
	check(not r.is_empty() and p.parts.size() == n0 + 1 and int(p.currencies.diamonds) == 500 - ShopSystem.PART_PRICE, "loja: oferta de peça paga com diamantes")
	var f0 := int(p.currencies.tokens)
	var d1 := int(p.currencies.diamonds)
	var k := ShopSystem.buy_pack(p, "tok_m")
	check(int(p.currencies.tokens) == f0 + int(k.tokens) and int(p.currencies.diamonds) == d1 - int(ShopSystem.pack("tok_m").price), "loja: pacote debita diamantes e entrega peças de piloto")
	p.currencies.diamonds = 0
	check(ShopSystem.buy_pack(p, "tok_s").is_empty(), "loja: sem diamantes, sem compra")
	check(ShopSystem.free_count(p, now + 86400) == 1 and ShopSystem.buy_offer(p, now + 86400, "gift").size() > 0, "loja: novo dia renova o presente")
	# anúncios: no máximo 10 diamantes por dia
	var q := _p()
	q.missions.max_seen = now
	q.currencies.diamonds = 0
	var ad_total := 0
	for i in 20:
		ad_total += ShopSystem.claim_ad(q, now)
	check(ad_total == ShopSystem.AD_DAILY_CAP and ShopSystem.AD_DAILY_CAP == 10 and int(q.currencies.diamonds) == 10, "loja: anúncios dão no máximo 10 diamantes por dia")
	check(ShopSystem.ad_left(q, now) == 0 and ShopSystem.claim_ad(q, now) == 0, "loja: limite de anúncio atingido")
	check(ShopSystem.claim_ad(q, now + 86400) == ShopSystem.AD_REWARD, "loja: limite de anúncio renova no dia seguinte")
	# compra real: credita uma vez por token
	q.currencies.diamonds = 0
	check(ShopSystem.grant_purchase(q, "tok-1", ["diamonds_80"]) == 80 and int(q.currencies.diamonds) == 80, "loja: compra real credita o pacote")
	check(ShopSystem.grant_purchase(q, "tok-1", ["diamonds_80"]) == 0 and int(q.currencies.diamonds) == 80, "loja: mesma compra não é creditada duas vezes")
	check(ShopSystem.grant_purchase(q, "tok-2", ["produto_desconhecido"]) == 0, "loja: produto desconhecido não credita")


## Configuração de compras/anúncios válida: com is_real=true e ID errado o app fecharia ao abrir.
func test_monetization_config() -> void:
	var probs := MonetizationConfig.problems()
	check(probs.is_empty(), "config/monetizacao.cfg sem problemas: %s" % [probs])
	check(MonetizationConfig.privacy_url().begins_with("https://"), "link da política de privacidade")
	# o APK de teste nunca mostra anúncio real; o pacote da Play mostra
	var pre := ConfigFile.new()
	pre.load("res://export_presets.cfg")
	check("apk_teste" in String(pre.get_value("preset.0", "custom_features")), "APK de teste marcado como teste")
	check(not "apk_teste" in String(pre.get_value("preset.1", "custom_features")), "pacote da Play sem a marca de teste")
	check(FileAccess.file_exists("res://addons/GodotGooglePlayBilling/bin/release/GodotGooglePlayBilling-release.aar"), "plugin de compras (AAR release) no projeto")
	check(FileAccess.file_exists("res://addons/AdmobPlugin/bin/release/AdmobPlugin-release.aar"), "plugin AdMob (AAR release) no projeto")
	var ids := ShopSystem.product_ids()
	var re := RegEx.create_from_string("^[a-z0-9][a-z0-9_.]{0,138}$")
	for id in ids:
		check(re.search(String(id)) != null, "id de produto válido para a Play: %s" % id)


## Compras: a assinatura da Play é conferida com a chave pública (SHA1withRSA).
func test_purchase_signature() -> void:
	var crypto := Crypto.new()
	var priv := crypto.generate_rsa(2048)
	var pem := priv.save_to_string(true)
	var b64 := pem.replace("-----BEGIN PUBLIC KEY-----", "").replace("-----END PUBLIC KEY-----", "").replace("\n", "").strip_edges()
	var json := '{"orderId":"GPA.1234","productId":"diamonds_80","purchaseToken":"tok"}'
	var sig := Marshalls.raw_to_base64(crypto.sign(HashingContext.HASH_SHA1, json.sha1_buffer(), priv))
	check(Billing.verify_signature(json, sig, b64), "assinatura válida aceita")
	check(not Billing.verify_signature(json.replace("80", "2600"), sig, b64), "compra adulterada recusada")
	check(not Billing.verify_signature(json, "", b64), "sem assinatura recusada")
	check(Billing.verify_signature(json, "", ""), "sem chave configurada confia na Play")


## Anúncios: sem plugin só simula em depuração; a recompensa respeita o limite diário.
func test_ads_fallback() -> void:
	check(not Ads.has_plugin(), "sem plugin AdMob fora do Android")
	check(Ads.simulated() == OS.is_debug_build(), "anúncio simulado só em build de depuração")
	check(not Ads.ready_to_show() and not Ads.show_rewarded(), "sem plugin não mostra anúncio real")
	var p := Profile.create(NOW)
	var now := NOW
	var total := 0
	for i in 8:
		total += ShopSystem.claim_ad(p, now)
	check(total == ShopSystem.AD_DAILY_CAP, "anúncios rendem no máximo %d diamantes por dia (%d)" % [ShopSystem.AD_DAILY_CAP, total])


## Lei 15.211/2025 (ECA Digital): nada pago com dinheiro ou diamantes pode ser sorteado.
func test_nothing_paid_is_random() -> void:
	for l in PassSystem.levels():
		for k in l.premium:
			check(k in ["kit", "diamonds", "tokens"], "passe pago nível %d: prêmio definido (%s)" % [int(l.level), k])
		for cat in l.premium.get("kit", []) + l.reward.get("kit", []):
			check(cat in ShipStats.CATS, "kit com categoria válida")
	var used := {}
	for l in PassSystem.levels():
		for cat in l.premium.get("kit", []):
			used[cat] = int(used.get(cat, 0)) + 1
	check(used.size() == ShipStats.CATS.size(), "passe pago cobre todas as categorias")
	check(used.values().max() - used.values().min() <= 1, "categorias distribuídas por igual")
	var p := _p()
	var lv := Economy.kit_level(p)
	var got := Economy.grant(p, {"kit": ["wings", "reactor"]})
	check(got.parts.size() == 2 and got.parts[0].cat == "wings" and int(got.parts[1].level) == lv, "kit entrega exatamente o que mostra")
	for day in 40:
		var offers := ShopSystem.daily_offers(p, NOW + day * 86400)
		for o in offers.slice(1):
			check(o.give.keys() == ["part"] and String(o.give.part.cat) == o.cat and int(o.give.part.level) == int(o.level) and String(o.title).contains(str(int(o.level))),
				"oferta do dia mostra a peça e o nível")
		check(offers[1].cat != offers[2].cat, "as duas peças do dia são diferentes")
	# o dinheiro real nunca vira Moedas (que pagam o sorteio do Hangar)
	var q := _p()
	var c0 := int(q.currencies.credits)
	ShopSystem.grant_purchase(q, "law-1", ["diamonds_2600", PassSystem.PRODUCT])
	q.pass.level = 30
	for n in range(1, 31):
		PassSystem.claim(q, n, true)
	check(int(q.currencies.credits) == c0, "compras e passe pago não dão Moedas")
	check(q.shop.history.size() == 2 and String(q.shop.history[1].id) == "diamonds_2600", "recibo das compras fica nos Ajustes")
	check(ShopSystem.product_name("diamonds_2600").contains("2600"), "nome do produto no recibo")


## Faixa etária informada pela Play: até 12 anos sem compras nem anúncios; 13 a 17 pede responsável.
func test_age_rules() -> void:
	Play.apply_age(null, null)
	check(not Play.age_known and Play.purchases_allowed() and Play.ads_allowed() and not Play.is_minor(), "sem idade informada: regras padrão")
	Play.apply_age(0, 12)
	check(Play.is_child() and not Play.purchases_allowed() and not Play.ads_allowed(), "criança: sem compras nem anúncios")
	check(not Ads.ready_to_show(), "criança: anúncio nunca fica pronto")
	var said := []
	var cb := func(m: String) -> void: said.append(m)
	Billing.failed.connect(cb)
	Billing.buy("diamonds_30")
	Billing.failed.disconnect(cb)
	check(said.size() == 1 and String(said[0]).contains("não estão disponíveis"), "criança: compra recusada com aviso")
	Play.apply_age(13, 15)
	check(Play.is_minor() and Play.purchases_allowed() and Play.ads_allowed(), "adolescente: compra com o responsável")
	Play.apply_age(18, null)
	check(Play.age_known and not Play.is_minor(), "adulto: sem restrição")
	Play.apply_age(null, null)
	check(not MonetizationConfig.personalized_ads(), "anúncios não usam o perfil do usuário")


func test_review_prompt() -> void:
	var p := _p()
	var svc: GDScript = load("res://src/core/play_services.gd")
	check(not svc.review_due(p, NOW), "novato não recebe pedido de avaliação")
	p.stats.races = 12
	p.stats.wins = 3
	check(svc.review_due(p, NOW), "depois de algumas vitórias pode pedir")
	p.review_at = NOW
	check(not svc.review_due(p, NOW + 86400) and svc.review_due(p, NOW + 46 * 86400), "no máximo um pedido a cada 45 dias")


## Entalhe da câmera e barra de gestos.
func test_safe_area() -> void:
	var ui := Vector2(720, 1600)
	near(SafeArea.from_rects(Vector2i(1080, 2400), Rect2i(0, 0, 1080, 2400), ui).length(), 0.0, 0.01, "tela sem entalhe não recua")
	var s := SafeArea.from_rects(Vector2i(1080, 2400), Rect2i(0, 105, 1080, 2250), ui)
	near(s.x, 60.0, 0.01, "câmera de 105 px vira 60 px de interface (com a folga)")
	near(s.y, 20.0, 0.01, "barra de gestos recua a base")
	check(SafeArea.from_rects(Vector2i(1080, 2400), Rect2i(), ui) == Vector2.ZERO, "área vazia é ignorada")
	check(SafeArea.from_rects(Vector2i(1080, 2400), Rect2i(0, 1200, 1080, 100), ui).x <= 160.0, "leitura absurda não esconde a tela")


## Qualidade automática: desce quando engasga, sobe só depois de folga repetida.
func test_auto_quality() -> void:
	var before: Dictionary = Save.profile
	Save.profile = _p()
	var st: Dictionary = Save.profile.settings
	st.quality = "auto"
	for k in ["auto_level", "auto_good", "auto_need", "auto_tried"]:
		st.erase(k)
	var a := AutoQuality.new()
	check(not a.sample(12.0), "a primeira medição (carregando shaders) não conta")
	check(not a.sample(58.0) and AutoQuality.level() == 0, "corrida fluida mantém a resolução")
	check(a.sample(40.0) and AutoQuality.level() == 1, "engasgou: baixa um degrau")
	check(not a.sample(30.0), "espera a mudança assentar antes de medir de novo")
	check(a.sample(41.0) and AutoQuality.level() == 2, "continuou ruim: baixa outro")
	a.free()
	for i in AutoQuality.GOOD_RACES:
		check(AutoQuality.level() == 2, "ainda não sobe na corrida folgada %d" % i)
		var b := AutoQuality.new()
		b.sample(60.0)
		b.sample(60.0)
		b.race_done()
		b.free()
	check(AutoQuality.level() == 1, "três corridas folgadas: sobe um degrau")
	var c := AutoQuality.new()
	c.sample(60.0)
	c.sample(35.0)
	check(AutoQuality.level() == 2 and int(st.auto_need) == AutoQuality.GOOD_RACES * 2, "subir não deu certo: espera o dobro da próxima vez")
	c.sample(20.0)
	c.sample(20.0)
	check(AutoQuality.level() == AutoQuality.LOW, "último degrau monta a pista em Baixa")
	c.free()
	Save.profile = before


## Quem já jogava não vê o tutorial; perfil novo vê.
func test_tutorial_flags() -> void:
	var p := _p()
	check((p.tutorial as Dictionary).is_empty(), "perfil novo começa com tutorial")
	p.stats.races = 5
	p.erase("tutorial")
	p["tutorial_done"] = false
	p = Profile.migrate(p, NOW)
	check(bool(p.tutorial.get("race", false)) and not p.has("tutorial_done"), "save antigo com corridas pula o tutorial")
	var q := Profile.migrate(_p(), NOW)
	check(not bool(q.tutorial.get("race", false)), "save novo mantém o tutorial")


## Apagar o progresso não apaga o que foi comprado, e não devolve prêmios já resgatados.
func test_reset_keeps_purchases() -> void:
	var p := _p()
	PassSystem.refresh(p, NOW)
	ShopSystem.grant_purchase(p, "tok-r", ["diamonds_80", PassSystem.PRODUCT])
	p.pass.level = 4
	PassSystem.claim(p, 2, true)
	p.currencies.credits = 999
	p.settings.music = 0.2
	var d := int(p.currencies.diamonds)
	var q := Profile.keep_purchases(Profile.create(NOW), p)
	check(int(q.currencies.diamonds) == d and int(q.currencies.credits) == 0, "diamantes ficam, moedas zeram")
	check(PassSystem.is_premium(q) and PassSystem.is_claimed(q, 2, true) and int(q.pass.level) == 4, "passe da temporada continua")
	PassSystem.refresh(q, NOW + 60)
	check(PassSystem.is_premium(q), "passe continua depois de abrir o jogo de novo")
	check(ShopSystem.grant_purchase(q, "tok-r", ["diamonds_80"]) == 0, "a mesma compra não é creditada duas vezes")
	check(q.shop.history.size() == 2 and is_equal_approx(float(q.settings.music), 0.2), "recibos e ajustes continuam")
	var r := Profile.keep_purchases(Profile.create(NOW), _p())
	check(not PassSystem.is_premium(r) and int(r.pass.level) == 0, "sem passe comprado, a trilha recomeça")
	check(Profile.migrate(JSON.parse_string(JSON.stringify(q)), NOW).currencies.diamonds == d, "perfil novo salva e abre")


## Barra de três botões: o Android avisa ao apertar e ao soltar. Um toque só pode valer uma vez.
func test_back_button_once() -> void:
	var path := "res://src/core/back_button.gd"
	var b: Node = load(path).new()
	# toque normal (aviso antes da tecla), solto em 90 ms
	check(b.accept(1000), "aperta: vale")
	b.key(true, 1003)
	b.key(false, 1090)
	check(not b.accept(1091), "solta: mesmo toque")
	# solto devagar, com a tecla chegando antes do aviso
	b.key(true, 3000)
	check(b.accept(3002), "novo toque vale")
	check(not b.accept(3500), "repetição de quem segura não vale")
	b.key(false, 4200)
	check(not b.accept(4201), "soltar devagar: mesmo toque")
	# o aviso de soltar pode chegar antes da tecla
	b.key(true, 6000)
	check(b.accept(6001), "outro toque")
	check(not b.accept(6800), "soltou, tecla ainda não avisou")
	b.key(false, 6801)
	# dois toques seguidos
	b.key(true, 8000)
	check(b.accept(8001), "primeiro de dois")
	b.key(false, 8060)
	check(not b.accept(8061), "soltar do primeiro")
	b.key(true, 8500)
	check(b.accept(8501), "segundo de dois")
	b.key(false, 8560)
	check(not b.accept(8561), "soltar do segundo")
	# gesto de voltar: só um aviso, sem tecla
	check(b.accept(12000), "gesto vale")
	check(b.accept(13000), "outro gesto vale")
	b.free()
