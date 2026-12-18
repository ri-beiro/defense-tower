"""Gera os dados de conteúdo do COSMO RACERS (cartas, pilotos, ligas, passe, missões, conquistas).

Uso:  python3 tools/data/build_data.py
Saída: data/cards.json, data/drivers.json, data/leagues.json, data/progression.json

Todo o conteúdo é original (COSMO RACERS). O balanceamento fica concentrado aqui para ser fácil de ajustar;
os testes automatizados (tests/) validam a consistência do resultado.
"""
import json
import os

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
OUT = os.path.join(ROOT, "data")

# ───────────────────────────── CARTAS ─────────────────────────────
# mech: mecânica implementada em src/skills/card_system.gd
# intensity: força principal (fração ou multiplicador); dur: segundos (0 = instantâneo, -1 = até o fim)
CARDS = [
    # Velocidade
    ("nitro", "Hiperpropulsão", "velocidade", "comum", 3, 0.10, "burst", "Disparo de hiperpropulsão: +10% de velocidade e arrancada por 3 s.", "bolt", "nitro"),
    ("explosao", "Ignição de Plasma", "velocidade", "raro", 4, 0.45, "accel", "Aceleração +45% por 4 s. Ideal ao sair das curvas.", "flame", "flame"),
    ("vel_max", "Dobra Rápida", "velocidade", "comum", 6, 0.06, "top", "Velocidade máxima +6% por 6 s.", "gauge", "streak"),
    ("boost_longo", "Vento Solar", "velocidade", "raro", 12, 0.04, "top", "Velocidade máxima +4% por 12 s.", "arrow", "streak"),
    ("recuperacao", "Recarga Iônica", "velocidade", "comum", 10, 0.6, "recover", "Aceleração +60% enquanto abaixo de 90% da máxima (10 s).", "refresh", "flame"),
    ("turbo_duplo", "Hiperpropulsão Dupla", "velocidade", "epico", 8, 0.09, "double_burst", "Dois disparos de hiperpropulsão: agora e em 4 s.", "bolt2", "nitro"),
    ("reta_livre", "Corredor Livre", "velocidade", "raro", 10, 0.09, "straight", "Velocidade máxima +9% apenas nas retas (10 s).", "road", "streak"),
    ("foguete", "Foguete Cometa", "velocidade", "lendario", 4, 0.12, "rocket", "Máxima +12% e aceleração +50% por 4 s.", "rocket", "nitro"),
    # Defesa
    ("escudo", "Escudo de Plasma", "defesa", "comum", 15, 1, "shield", "Anula 1 ataque ou colisão nos próximos 15 s.", "shield", "shield"),
    ("blindagem", "Blindagem Estelar", "defesa", "raro", 15, 0.6, "armor", "Perda de velocidade em colisões -60% por 15 s.", "armor", "shield"),
    ("parachoque", "Amortecedor Gravitacional", "defesa", "comum", 12, 0.35, "armor", "Perda em colisões -35% por 12 s.", "bumper", "shield"),
    ("estabilizador", "Giroscópio Quântico", "defesa", "raro", 10, 0.04, "immune", "Imune a efeitos negativos e curvas +4% por 10 s.", "gyro", "shield"),
    ("casco_reativo", "Casco Espelhado", "defesa", "epico", 15, 1, "reflect", "Anula 1 ataque e devolve o efeito ao atacante (15 s).", "reflect", "shield"),
    ("muralha", "Barreira de Força", "defesa", "epico", 12, 2, "shield", "Anula 2 ataques ou colisões nos próximos 12 s.", "wall", "shield"),
    # Estratégia
    ("troca_rapida", "Propulsor Lateral", "estrategia", "comum", 12, 0.4, "lane", "Troca de faixa 40% mais rápida e sem recarga (12 s).", "swap", "trail"),
    ("vacuo", "Rastro Iônico", "estrategia", "comum", 12, 1.2, "slip", "Efeito do rastro (vácuo) x2,2 por 12 s.", "wind", "trail"),
    ("ultrapassagem", "Caça-Cometa", "estrategia", "raro", 10, 0.07, "chase", "Máxima +7% quando houver rival até 25 m à frente (10 s).", "overtake", "streak"),
    ("aero_baixo", "Modo Leve", "estrategia", "comum", 10, 0.05, "lowdrag", "Máxima +5%, porém curvas -5% (10 s).", "wing", "trail"),
    ("tracado", "Rota Calculada", "estrategia", "raro", 10, 0.10, "grip", "Curvas +10% por 10 s.", "curve", "trail"),
    ("linha_ideal", "Navegação Estelar", "estrategia", "epico", 12, 0.08, "ideal_line", "Curvas +8% e troca de faixa 30% mais rápida (12 s).", "line", "trail"),
    ("leitura_pista", "Radar de Portão", "estrategia", "comum", 0, 1, "extra_choice", "No próximo portão você verá 4 cartas e curvas +3% até lá.", "eye", "trail"),
    # Ataque
    ("pulso_emi", "Laser Atordoante", "ataque", "raro", 4, 0.06, "atk_slow", "Rival à frente (até 80 m): máxima -6% por 4 s.", "emp", "emp"),
    ("bloqueio", "Campo de Gravidade", "ataque", "comum", 4, 1, "atk_lock", "Rival à frente (até 60 m) não troca de faixa por 4 s.", "lock", "emp"),
    ("pressao", "Míssil Teleguiado", "ataque", "comum", 5, 0.08, "atk_grip", "Rival à frente (até 40 m): curvas -8% por 5 s.", "pressure", "emp"),
    ("desestabilizar", "Pulso EMP", "ataque", "raro", 5, 0.3, "atk_accel", "Rival à frente (até 60 m): aceleração -30% por 5 s.", "spiral", "emp"),
    ("ima", "Raio Trator", "ataque", "raro", 10, 1.0, "magnet", "Rastro com alcance dobrado e força x1,8 por 10 s.", "magnet", "trail"),
    ("onda_choque", "Onda de Choque Estelar", "ataque", "epico", 0, 0.05, "atk_wave", "Todos os rivais a até 30 m perdem 5% de velocidade.", "wave", "emp"),
    # Especiais
    ("multiplicador", "Amplificador Quântico", "especial", "raro", 0, 1.5, "multiplier", "A próxima carta escolhida terá intensidade x1,5.", "x", "gold"),
    ("sequencia_turbo", "Hiperpropulsão Tripla", "especial", "epico", 9, 0.06, "triple_burst", "Três disparos de hiperpropulsão: agora, em 3 s e em 6 s.", "bolt3", "nitro"),
    ("recuperacao_emergencial", "Buraco de Minhoca", "especial", "raro", 6, 0.08, "emergency", "Se estiver em 5º ou pior: salto forte e máxima +8% (6 s). Senão, salto leve.", "medkit", "gold"),
    ("combo", "Constelação", "especial", "epico", -1, 0.018, "combo", "Máxima +1,8% por categoria diferente usada nesta corrida, até o fim.", "combo", "gold"),
    ("coracao_campeao", "Coração de Supernova", "especial", "lendario", -1, 0.04, "champion", "Até o fim: máxima +4%, curvas +4% e 1 escudo.", "heart", "gold"),
]

SYNERGIES = {
    "category": {
        "velocidade": {"name": "Embalado", "need": 2, "desc": "2 cartas de Velocidade: máxima +2% até o fim.", "mods": {"top": 0.02}},
        "defesa": {"name": "Casca Grossa", "need": 2, "desc": "2 cartas de Defesa: perda em colisões -25% até o fim.", "mods": {"armor": 0.25}},
        "estrategia": {"name": "Leitura Fina", "need": 2, "desc": "2 cartas de Estratégia: troca de faixa 15% mais rápida.", "mods": {"lane": 0.15}},
        "ataque": {"name": "Predador", "need": 2, "desc": "2 cartas de Ataque: efeitos de ataque duram +25%.", "mods": {"atk_dur": 0.25}},
        "especial": {"name": "Showman", "need": 2, "desc": "2 cartas Especiais: aceleração +6% até o fim.", "mods": {"accel": 0.06}},
    },
    "combos": [
        {"id": "turbilhao", "name": "Turbilhão", "cards": ["vacuo", "ima"], "desc": "Rastro Iônico + Raio Trator: rastro +30% até o fim.", "mods": {"slip": 0.3}},
        {"id": "fortaleza", "name": "Fortaleza", "cards": ["escudo", "blindagem"], "desc": "Escudo de Plasma + Blindagem Estelar: +1 escudo extra.", "mods": {"shield": 1}},
        {"id": "ignicao", "name": "Ignição Total", "cards": ["nitro", "explosao"], "desc": "Hiperpropulsão + Ignição de Plasma: aceleração +8% até o fim.", "mods": {"accel": 0.08}},
        {"id": "cirurgiao", "name": "Piloto Cirúrgico", "cards": ["tracado", "linha_ideal"], "desc": "Rota Calculada + Navegação Estelar: curvas +4% até o fim.", "mods": {"grip": 0.04}},
    ],
}

RARITY = {"comum": 55, "raro": 30, "epico": 12, "lendario": 3}

# ───────────────────────────── PILOTOS ─────────────────────────────
# atributos 0-100: largada, ritmo, curvas, estrategia. Personalidade usada pela IA.
NATIONS = {
    "valdoria": ("Valdória Prime", "#c8102e"), "costa_lumen": ("Lúmen IV", "#0091d5"), "nordia": ("Nórdia Gélida", "#5e7cbf"),
    "ilhas_corais": ("Coral-9", "#ff7f50"), "altamira": ("Altamira Orbital", "#2e8b57"), "sahrim": ("Sahrim Solar", "#d4a017"),
    "kessel": ("Kestra", "#6a5acd"), "nova_albia": ("Estação Nova Albia", "#9aa4b1"),
}
DRIVERS = [
    # id, nome, nação, raridade, [largada, ritmo, curvas, estrategia], habilidade, cartas, personalidade(agr, cons, estilo, faixa), cor capacete, cor equipe
    ("rafa", "Rafa Moreno", "valdoria", "comum", [62, 55, 52, 50], "reflexo", ["nitro", "vel_max"], [0.45, 0.6, "velocidade", 0], "#f4c430", "#d7261e"),
    ("lena", "Lena Kovak", "nordia", "comum", [50, 56, 60, 52], "curva_rapida", ["tracado", "escudo"], [0.3, 0.7, "defesa", 1], "#e8e8e8", "#3b6fd8"),
    ("diego", "Diego Arantes", "altamira", "comum", [54, 60, 50, 50], "reta_forte", ["reta_livre", "vacuo"], [0.55, 0.55, "velocidade", -1], "#22b14c", "#1f8a4c"),
    ("mika", "Mika Tanaro", "ilhas_corais", "comum", [52, 52, 54, 60], "carta_extra", ["leitura_pista", "troca_rapida"], [0.4, 0.62, "estrategia", 0], "#ff7f50", "#ff6a2b"),
    ("bruno", "Bruno Sallis", "costa_lumen", "comum", [55, 54, 55, 52], "defesa_firme", ["parachoque", "blindagem"], [0.6, 0.58, "defesa", 1], "#4fc3f7", "#0b7bc4"),
    ("iris", "Iris Calloway", "nova_albia", "incomum", [60, 60, 62, 58], "vacuo_mestre", ["vacuo", "ima"], [0.5, 0.68, "estrategia", 0], "#c39bd3", "#7a3fb0"),
    ("jonas", "Jonas Ferreira", "valdoria", "incomum", [66, 62, 56, 56], "turbo_frio", ["nitro", "explosao"], [0.62, 0.64, "velocidade", -1], "#ffd54f", "#c9a227"),
    ("nadia", "Nadia Volkova", "nordia", "incomum", [58, 58, 60, 64], "ataque_preciso", ["pulso_emi", "pressao"], [0.72, 0.66, "ataque", 1], "#ef5350", "#a51d2d"),
    ("kofi", "Kofi Mensah", "sahrim", "incomum", [60, 64, 58, 56], "recuperador", ["recuperacao", "recuperacao_emergencial"], [0.48, 0.7, "equilibrado", 0], "#ffb300", "#e07b00"),
    ("valentina", "Valentina Duarte", "costa_lumen", "raro", [68, 66, 66, 64], "ultrapassadora", ["ultrapassagem", "troca_rapida"], [0.68, 0.74, "estrategia", -1], "#ec407a", "#d81b60"),
    ("elias", "Elias Brandt", "kessel", "raro", [64, 70, 64, 62], "sangue_frio", ["estabilizador", "boost_longo"], [0.42, 0.8, "defesa", 0], "#90a4ae", "#455a64"),
    ("yuki", "Yuki Hoshida", "ilhas_corais", "raro", [70, 64, 68, 66], "largada_janela", ["explosao", "linha_ideal"], [0.55, 0.78, "equilibrado", 1], "#ffffff", "#e53935"),
    ("vex", "Marco Aurélio Vex", "altamira", "epico", [72, 74, 70, 70], "ultima_volta", ["turbo_duplo", "foguete"], [0.66, 0.82, "velocidade", 0], "#00e5ff", "#00838f"),
    ("aiyana", "Aiyana Storm", "sahrim", "epico", [74, 70, 74, 74], "combo_mestre", ["combo", "onda_choque"], [0.74, 0.8, "ataque", -1], "#7c4dff", "#311b92"),
    ("lobo", "Henrik \"Lobo\" Thorsen", "nordia", "lendario", [80, 80, 78, 76], "caçador", ["ima", "coracao_campeao"], [0.8, 0.88, "ataque", 0], "#b0bec5", "#263238"),
    ("cometa", "Sofia \"Cometa\" Rinaldi", "valdoria", "lendario", [82, 78, 80, 80], "cometa", ["sequencia_turbo", "foguete"], [0.7, 0.9, "velocidade", 1], "#ff9100", "#ff3d00"),
]
ABILITIES = {
    "reflexo": ("Reflexo Afiado", "Janela verde da largada 20% maior."),
    "curva_rapida": ("Curva Rápida", "Curvas +4% em todo o setor."),
    "reta_forte": ("Reta Forte", "Velocidade máxima +2,5% nas retas."),
    "carta_extra": ("Leitor de Portões", "Vê 4 cartas no primeiro portão de cada corrida."),
    "defesa_firme": ("Defesa Firme", "Perda de velocidade em colisões -30%."),
    "vacuo_mestre": ("Mestre do Rastro", "Rastro iônico (vácuo) 40% mais forte."),
    "turbo_frio": ("Turbo Frio", "Superaquecer na largada não afoga o reator (largada boa)."),
    "ataque_preciso": ("Ataque Preciso", "Cartas de ataque duram 30% mais."),
    "recuperador": ("Recuperador", "Aceleração +15% após colisões e abaixo de 85% da máxima."),
    "ultrapassadora": ("Ultrapassadora", "Troca de faixa 20% mais rápida."),
    "sangue_frio": ("Sangue Frio", "O primeiro ataque sofrido em cada corrida é anulado."),
    "largada_janela": ("Largada de Ouro", "Janela verde 30% maior e arrancada +10%."),
    "ultima_volta": ("Última Volta", "Velocidade máxima +3% na última volta."),
    "combo_mestre": ("Mestre do Combo", "Sinergias de categoria ativam com 1 carta a menos (mín. 2 cartas no total)."),
    "caçador": ("Caçador", "Máxima +4% quando há rival até 15 m à frente."),
    "cometa": ("Cauda de Cometa", "Cada ultrapassagem dá uma mini hiperpropulsão (+4% por 1,5 s)."),
}
DRIVER_COST = {"comum": 0, "incomum": 4, "raro": 9, "epico": 16, "lendario": 28}
STARTING_DRIVERS = ["rafa", "lena"]

# ───────────────────────────── LIGAS ─────────────────────────────
TIERS = [("bronze", "Bronze", 5), ("prata", "Prata", 5), ("ouro", "Ouro", 4), ("platina", "Platina", 4),
         ("diamante", "Diamante", 4), ("elite", "Elite", 4), ("campeao", "Campeão", 4)]
# ordem dos circuitos pela dificuldade crescente
CIRCUIT_ORDER = ["reta_trovao", "costa_azulina", "dunas_sahrim", "arena_horizonte", "velodromo_celeste",
                 "porto_rubro", "baia_ventos", "noturno_lumen", "canion_ferrugem", "anel_mach",
                 "marina_estelar", "complexo_vortice", "serra_condor", "falesias_mare", "oasis_miragem",
                 "avenida_solaris", "autodromo_prisma", "vale_aguias", "passo_nevado", "rota_meia_noite",
                 "labirinto_kessel", "centro_nova_albia", "circuito_relojoeiro", "grampo_moinho"]
STAGE_NAMES = ["Estreia", "Primeiras Curvas", "Ritmo de Corrida", "Pressão no Pelotão", "Final Bronze",
               "Prata Aberta", "Duelo nos Anéis", "Corrida no Vazio", "Poeira Estelar", "Final Prata",
               "Copa Ouro", "Vento Solar", "Muralha de Ouro", "Final Ouro",
               "Platina I", "Linha Fina", "Tempestade", "Final Platina",
               "Diamante Bruto", "Lapidação", "Brilho de Supernova", "Final Diamante",
               "Elite I", "Sem Margem", "Mestres da Curva", "Final Elite",
               "Rumo ao Título", "Rivais Lendários", "Órbita Decisiva", "Grande Final"]


def leagues():
    stages = []
    n = 0
    for ti, (tid, tname, count) in enumerate(TIERS):
        for k in range(count):
            n += 1
            circuit = CIRCUIT_ORDER[(n - 1) % len(CIRCUIT_ORDER)] if n <= 24 else CIRCUIT_ORDER[[16, 19, 9, 13, 7, 20][n - 25]]
            final = k == count - 1
            objective_pos = 3 if n <= 3 else (2 if final and n < 25 else (1 if final else 3))
            if n >= 24 and not final:
                objective_pos = 2
            ai_level = round(min(1.0 + (n - 1) * 0.40, 12.5), 2)  # nv 13 é o teto do jogador
            stages.append({
                "n": n, "name": STAGE_NAMES[n - 1], "tier": tid, "tier_name": tname, "circuit": circuit,
                "laps": 2 if n < 20 else 3 if final else 2,
                "difficulty": min(10, 1 + (n - 1) * 9 // 29),
                "ai_level": ai_level, "ai_spread": 1.2,
                "player_grid": (4 if n == 30 else 6) if n > 2 else 3,  # grande final: largada um pouco mais à frente
                "objective": {"type": "position", "max": objective_pos},
                "recommended_power": int(10 + (ai_level - 1) * 7) * 5,
                "reward": {"credits": int(300 * 1.115 ** (n - 1)), "fragments": 3 + n // 3, "materials": 1 + n // 4, "xp": 70 + n * 12,
                           "tokens": (3 + ti * 2) if final else 0},
                "final": final,
            })
    return stages


GP = {
    "rounds": 4, "field": 16, "laps": 2,
    "points": [25, 18, 15, 12, 10, 8, 6, 4, 2, 1],
    "unlock_stage": 5,
    "reward_by_rank": [
        {"credits": 6000, "tokens": 8, "materials": 12, "xp": 600},
        {"credits": 4200, "tokens": 5, "materials": 8, "xp": 450},
        {"credits": 3000, "tokens": 3, "materials": 6, "xp": 350},
        {"credits": 1800, "tokens": 1, "materials": 4, "xp": 250},
        {"credits": 1000, "tokens": 0, "materials": 2, "xp": 160},
    ],
}

# ───────────────────────────── PASSE / MISSÕES / CONQUISTAS ─────────────────────────────
def pass_levels():
    out = []
    for lv in range(1, 31):
        if lv % 10 == 0:
            r = {"tokens": 4, "materials": 10}
        elif lv % 5 == 0:
            r = {"part_crate": 1, "credits": 1500}
        elif lv % 3 == 0:
            r = {"materials": 4, "fragments": 8}
        elif lv % 2 == 0:
            r = {"credits": 600 + lv * 40}
        else:
            r = {"fragments": 6 + lv // 3}
        out.append({"level": lv, "xp": 250, "reward": r})
    return out


PASS_CHALLENGES = [
    {"id": "pc_races", "stat": "races", "target": 25, "xp": 500, "desc": "Complete 25 corridas"},
    {"id": "pc_overtakes", "stat": "overtakes", "target": 120, "xp": 600, "desc": "Faça 120 ultrapassagens"},
    {"id": "pc_perfect", "stat": "perfect_starts", "target": 20, "xp": 500, "desc": "20 largadas perfeitas"},
    {"id": "pc_wins", "stat": "wins", "target": 12, "xp": 700, "desc": "Vença 12 corridas"},
    {"id": "pc_merges", "stat": "merges", "target": 15, "xp": 400, "desc": "Faça 15 fusões de peças"},
    {"id": "pc_cards", "stat": "cards_used", "target": 60, "xp": 400, "desc": "Use 60 cartas"},
]

MISSION_TEMPLATES = [
    {"id": "m_races", "stat": "races", "targets": [2, 3, 4], "desc": "Complete {n} corridas", "reward": {"credits": 500}},
    {"id": "m_overtakes", "stat": "overtakes", "targets": [6, 10, 15], "desc": "Faça {n} ultrapassagens", "reward": {"fragments": 6}},
    {"id": "m_perfect", "stat": "perfect_starts", "targets": [1, 2, 3], "desc": "Consiga {n} largada(s) perfeita(s)", "reward": {"materials": 3}},
    {"id": "m_podiums", "stat": "podiums", "targets": [1, 2, 3], "desc": "Termine no pódio {n} vez(es)", "reward": {"credits": 800}},
    {"id": "m_cards", "stat": "cards_used", "targets": [4, 6, 9], "desc": "Use {n} cartas nos portões", "reward": {"fragments": 5}},
    {"id": "m_merge", "stat": "merges", "targets": [1, 2, 3], "desc": "Faça {n} fusão(ões) de peças", "reward": {"materials": 2}},
    {"id": "m_wins", "stat": "wins", "targets": [1, 2], "desc": "Vença {n} corrida(s)", "reward": {"tokens": 1}},
    {"id": "m_clean", "stat": "clean_races", "targets": [1, 2], "desc": "Termine {n} corrida(s) sem colisões", "reward": {"credits": 700}},
]

ACHIEVEMENTS = [
    ("a_first_race", "Primeira Bandeirada", "races", 1, {"credits": 300}),
    ("a_races_50", "Rodagem", "races", 50, {"tokens": 2}),
    ("a_races_200", "Anos-Luz", "races", 200, {"tokens": 5}),
    ("a_first_win", "Primeira Vitória", "wins", 1, {"credits": 800}),
    ("a_wins_25", "Vencedor Nato", "wins", 25, {"tokens": 3}),
    ("a_wins_100", "Lenda das Galáxias", "wins", 100, {"tokens": 8}),
    ("a_overtakes_100", "Ultrapassador", "overtakes", 100, {"fragments": 20}),
    ("a_overtakes_1000", "Sem Retrovisor", "overtakes", 1000, {"tokens": 5}),
    ("a_perfect_10", "Reflexo Puro", "perfect_starts", 10, {"materials": 8}),
    ("a_perfect_100", "Mestre da Largada", "perfect_starts", 100, {"tokens": 4}),
    ("a_merge_10", "Mecânico de Hangar", "merges", 10, {"credits": 1200}),
    ("a_merge_100", "Engenheiro-Chefe", "merges", 100, {"tokens": 4}),
    ("a_level13", "Peça Suprema", "max_part_level", 13, {"tokens": 10}),
    ("a_level7", "Peça de Elite", "max_part_level", 7, {"materials": 10}),
    ("a_cards_100", "Estrategista", "cards_used", 100, {"fragments": 25}),
    ("a_drivers_6", "Equipe Montada", "drivers_owned", 6, {"tokens": 3}),
    ("a_drivers_16", "Todos a Bordo", "drivers_owned", 16, {"tokens": 10}),
    ("a_mastery_10", "Maestria Total", "max_mastery", 10, {"tokens": 6}),
    ("a_stage_10", "Prata Conquistada", "stage_cleared", 10, {"tokens": 3}),
    ("a_stage_30", "Campeão Cósmico", "stage_cleared", 30, {"tokens": 15}),
    ("a_gp_win", "Rei do Grand Prix", "gp_wins", 1, {"tokens": 5}),
    ("a_clean_20", "Pilotagem Limpa", "clean_races", 20, {"materials": 10}),
]


def main():
    os.makedirs(OUT, exist_ok=True)
    cards = [{"id": c[0], "name": c[1], "category": c[2], "rarity": c[3], "duration": c[4], "intensity": c[5],
              "mech": c[6], "desc": c[7], "icon": c[8], "vfx": c[9]} for c in CARDS]
    assert len({c["id"] for c in cards}) == len(cards) >= 30
    json.dump({"version": 1, "rarity_weights": RARITY, "cards": cards, "synergies": SYNERGIES},
              open(os.path.join(OUT, "cards.json"), "w"), ensure_ascii=False, indent=1)
    ids = {c["id"] for c in cards}
    drivers = []
    for d in DRIVERS:
        for c in d[6]:
            assert c in ids, c
        ab = ABILITIES[d[5]]
        drivers.append({"id": d[0], "name": d[1], "nation": d[2], "nation_name": NATIONS[d[2]][0], "nation_color": NATIONS[d[2]][1],
                        "rarity": d[3], "attrs": dict(zip(["largada", "ritmo", "curvas", "estrategia"], d[4])),
                        "ability": d[5], "ability_name": ab[0], "ability_desc": ab[1], "cards": d[6],
                        "ai": {"aggression": d[7][0], "consistency": d[7][1], "style": d[7][2], "lane_pref": d[7][3]},
                        "helmet": d[8], "team_color": d[9], "cost_tokens": DRIVER_COST[d[3]],
                        "starter": d[0] in STARTING_DRIVERS})
    assert len(drivers) == 16
    json.dump({"version": 1, "drivers": drivers, "nations": {k: {"name": v[0], "color": v[1]} for k, v in NATIONS.items()}},
              open(os.path.join(OUT, "drivers.json"), "w"), ensure_ascii=False, indent=1)
    st = leagues()
    assert len(st) == 30
    json.dump({"version": 1, "tiers": [{"id": t[0], "name": t[1], "stages": t[2]} for t in TIERS], "stages": st, "grand_prix": GP},
              open(os.path.join(OUT, "leagues.json"), "w"), ensure_ascii=False, indent=1)
    json.dump({"version": 1, "pass": {"season_days": 28, "levels": pass_levels(), "challenges": PASS_CHALLENGES},
               "missions": {"per_day": 3, "templates": MISSION_TEMPLATES},
               "achievements": [{"id": a[0], "name": a[1], "stat": a[2], "target": a[3], "reward": a[4]} for a in ACHIEVEMENTS]},
              open(os.path.join(OUT, "progression.json"), "w"), ensure_ascii=False, indent=1)
    print("ok", len(cards), "cartas,", len(drivers), "pilotos,", len(st), "etapas")


if __name__ == "__main__":
    main()
