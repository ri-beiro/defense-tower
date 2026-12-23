extends Node
## Autoload "GameManager": fluxo do jogo (menu ⇄ corrida), montagem das corridas a partir do
## perfil e aplicação dos resultados (economia, ligas, pilotos, missões, passe, GP).

const MAIN_SCENE := "res://scenes/main.tscn"
const RACE_SCENE := "res://scenes/race.tscn"

var race_request: Dictionary = {}
var last_summary: Dictionary = {}
var return_screen := "home"


func p() -> Dictionary:
	return Save.profile


func now() -> int:
	return int(Time.get_unix_time_from_system())


func _ready() -> void:
	refresh_time_systems()


## Atualiza sistemas dependentes do relógio (missões, passe, condição dos pilotos).
func refresh_time_systems() -> void:
	var pr := p()
	if pr.is_empty():
		return
	var t := now()
	var changed := MissionSystem.refresh(pr, t)
	changed = PassSystem.refresh(pr, t) or changed
	for id in pr.drivers:
		DriverSystem.regen(pr.drivers[id], MissionSystem.effective_now(pr, t).now)
	Save.mark_dirty()
	if changed:
		Events.missions_changed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		refresh_time_systems()


func player_setup() -> Dictionary:
	var pr := p()
	var did: String = pr.active_driver
	var st: Dictionary = pr.drivers[did]
	return {"driver": did, "levels": Profile.equipped_levels(pr), "mastery": int(st.mastery), "condition": float(st.condition)}


func player_power() -> int:
	return ShipStats.power(Profile.equipped_levels(p()))


# ───────────────────────── iniciar corridas ─────────────────────────

func start_league(n: int) -> void:
	if not LeagueSystem.is_unlocked(p(), n):
		return
	var st := DataDB.stage(n)
	race_request = {"mode": "league", "stage": n, "circuit": st.circuit, "laps": int(st.laps), "cards": true,
		"attacks": bool(p().settings.attacks), "label": "Etapa %d · %s" % [n, st.name],
		"setup": {"field": 8, "seed": int(Time.get_ticks_usec() % 1000000), "difficulty": int(st.difficulty),
			"ai_level": float(st.ai_level), "ai_offset": float(st.ai_offset), "ai_spread": float(st.ai_spread), "ai_ace": float(st.ai_ace), "player_grid": int(st.player_grid), "player": player_setup()}}
	return_screen = "leagues"
	_go_race()


func start_free(circuit_id: String) -> void:
	var top := int(p().leagues.unlocked)
	var st := DataDB.stage(top)
	race_request = {"mode": "free", "stage": top, "circuit": circuit_id, "laps": 2, "cards": true,
		"attacks": bool(p().settings.attacks), "label": "Corrida Livre · %s" % DataDB.circuit(circuit_id).name,
		"setup": {"field": 8, "seed": int(Time.get_ticks_usec() % 1000000), "difficulty": int(st.difficulty),
			"ai_level": float(st.ai_level), "ai_offset": float(st.ai_offset), "ai_spread": float(st.ai_spread), "ai_ace": float(st.ai_ace), "player_grid": 5, "player": player_setup()}}
	return_screen = "circuits"
	_go_race()


func start_gp_round() -> void:
	var pr := p()
	if not pr.gp.active:
		GrandPrix.start(pr, now())
		Save.save_now()
	var cid := GrandPrix.next_circuit(pr)
	var gp_player := player_setup()
	gp_player.driver = pr.gp.get("driver", pr.active_driver)
	race_request = {"mode": "gp", "circuit": cid, "laps": int(GrandPrix.cfg().laps), "cards": false, "attacks": false,
		"label": "Cosmos Prix · Rodada %d/%d" % [int(pr.gp.round) + 1, int(GrandPrix.cfg().rounds)],
		"setup": GrandPrix.race_cfg(pr, gp_player)}
	return_screen = "gp"
	_go_race()


## Vindo do menu, passa pela tela de preparação (circuito + competidores) antes de carregar a pista.
func _go_race() -> void:
	var cs := get_tree().current_scene
	if cs and cs.has_method("_on_screen"):
		var from: String = cs.get("current_name")
		if from != "" and from != "prerace":
			return_screen = from
		Events.screen_requested.emit("prerace", {})
		return
	go_race_now()


func go_race_now() -> void:
	LoadingScreen.open(get_tree(), "PREPARANDO A PISTA", 0.25)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(RACE_SCENE)


func back_to_menu(screen := "") -> void:
	if screen != "":
		return_screen = screen
	LoadingScreen.open(get_tree(), "VOLTANDO AO HANGAR", 0.4)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(MAIN_SCENE)


# ───────────────────────── resultado ─────────────────────────

## Aplica o resultado de uma corrida concluída e devolve o resumo para a tela de resultados.
func apply_result(sim: RaceSim) -> Dictionary:
	var pr := p()
	var t: int = MissionSystem.effective_now(pr, now()).now
	var req := race_request
	var pl := sim.player
	var pos := pl.position
	var field := sim.racers.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = t
	var s := {"mode": req.mode, "pos": pos, "field": field, "time": pl.finish_time, "label": req.label,
		"overtakes": pl.overtakes, "collisions": pl.collisions, "launch_q": pl.launch_q, "cards": pl.cards_used.duplicate(),
		"results": sim.results(), "granted": {}, "parts": [], "league": {}, "gp": {}, "missions_done": [], "pass_ups": 0}
	# estatísticas
	var st: Dictionary = pr.stats
	st.races = int(st.races) + 1
	if pos == 1:
		st.wins = int(st.wins) + 1
	if pos <= 3:
		st.podiums = int(st.podiums) + 1
	st.overtakes = int(st.overtakes) + pl.overtakes
	if pl.launch_q >= 1.0:
		st.perfect_starts = int(st.perfect_starts) + 1
	st.cards_used = int(st.cards_used) + pl.cards_used.size()
	st.collisions = int(st.collisions) + pl.collisions
	if pl.collisions == 0:
		st.clean_races = int(st.clean_races) + 1
	st.distance_km = float(st.distance_km) + sim.race_len / 1000.0
	var best: Dictionary = st.best_lap
	var cid: String = req.circuit
	if not best.has(cid) or pl.finish_time < float(best[cid]):
		best[cid] = pl.finish_time
		s.record = true
	# recompensas
	var reward := {}
	match req.mode:
		"league", "free":
			var stage := DataDB.stage(int(req.stage))
			reward = Economy.race_reward(stage, pos, field, req.mode == "free", Economy.draw_cost(pr))
			var part := Economy.podium_part(pr, pos, rng)
			if not part.is_empty():
				reward.part = part
			if req.mode == "league":
				var lr := LeagueSystem.complete(pr, int(req.stage), pos)
				s.league = lr
				if lr.first_clear and lr.tier_done and int(stage.reward.tokens) > 0:
					reward.tokens = int(reward.get("tokens", 0)) + int(stage.reward.tokens)
		"gp":
			var res_list: Array = []
			for r in sim.racers:
				res_list.append({"driver": r.driver_id, "pos": r.position, "player": r.is_player})
			var g := GrandPrix.record_round(pr, res_list)
			s.gp = g
			reward = {"credits": Economy.race_credits(Economy.draw_cost(pr), pos, field), "xp": 60 + 8 * (16 - pos)}
			if g.finished:
				g.reward = Economy.resolve(pr, g.reward)
				for k in g.reward:
					reward[k] = int(reward.get(k, 0)) + int(g.reward[k])
	var granted := Economy.grant(pr, reward, rng)
	s.granted = reward
	s.parts = granted.parts
	s.level_ups = granted.level_ups
	# piloto: condição, histórico e maestria
	var did: String = pl.driver_id
	s.driver = DriverSystem.on_race(pr.drivers[did], pos, field, t, req.label)
	# passe e missões
	s.pass_ups = PassSystem.add_xp(pr, int(reward.get("xp", 0)))
	s.pass_challenges = PassSystem.check_challenges(pr)
	var hist: Array = pr.race_history
	hist.push_front({"label": req.label, "pos": pos, "field": field, "time": pl.finish_time, "ts": t, "circuit": cid})
	if hist.size() > 30:
		hist.resize(30)
	Save.save_now()
	Events.currencies_changed.emit()
	Events.profile_changed.emit()
	last_summary = s
	return s
