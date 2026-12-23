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
# 6 tipos (3 de ritmo + 3 de combate), cada um em 4 raridades. Os portões sorteiam 3 tipos distintos e
# uma raridade para cada um. mech = tipo (implementado em src/skills/card_system.gd).
#   intensity: força principal   power2: força secundária   duration: segundos
RARITIES = ["comum", "raro", "ultrarraro", "lendario"]
RARITY = {"comum": 52, "raro": 30, "ultrarraro": 13, "lendario": 5}
CARD_TYPES = [
    # tipo, categoria, nome, ícone, vfx, [intensidade por raridade], [secundária], [duração], descrição ({i}, {s}, {d})
    ("reta", "ritmo", "Dobra de Reta", "road", "streak", [0.05, 0.08, 0.11, 0.15], [0, 0, 0, 0], [10, 12, 14, 16],
     "Velocidade máxima +{i}% nas retas por {d} s."),
    ("curva", "ritmo", "Giroscópio de Curva", "curve", "trail", [0.10, 0.15, 0.21, 0.28], [0, 0, 0, 0], [10, 12, 14, 16],
     "Freia menos nas curvas: aderência +{i}% por {d} s."),
    ("saida", "ritmo", "Ignição de Saída", "flame", "flame", [0.5, 0.75, 1.0, 1.4], [0.02, 0.03, 0.04, 0.05], [12, 14, 16, 20],
     "Ao sair de cada curva: aceleração +{i}% e máxima +{s}% por 2,5 s. Vale por {d} s."),
    ("escudo", "combate", "Escudo de Plasma", "shield", "shield", [1, 1, 2, 3], [0.3, 0.4, 0.5, 0.6], [12, 18, 24, 30],
     "Bolha que bloqueia {n}. Batidas perdem {s}% menos. Dura {d} s."),
    ("missil", "combate", "Míssil Teleguiado", "rocket", "missile", [0.10, 0.13, 0.16, 0.20], [70, 90, 115, 150], [2, 2, 3, 3],
     "Acerta a nave logo à frente (até {sm} m): ela perde {i}% da velocidade."),
    ("impulso", "combate", "Impulso de Ultrapassagem", "overtake", "nitro", [0.06, 0.08, 0.11, 0.14], [0, 0, 0, 0], [12, 15, 18, 22],
     "Cada ultrapassagem dá um impulso de +{i}% por 1,5 s. Vale por {d} s."),
]


def build_cards():
    out = []
    for t, cat, name, icon, vfx, ints, sec, durs, desc in CARD_TYPES:
        for k, rar in enumerate(RARITIES):
            i, s2, d = ints[k], sec[k], durs[k]
            n = "1 míssil" if i == 1 else "%d mísseis" % i
            txt = desc.format(i=round(i * 100), s=round(s2 * 100), d=d, n=n, sm=s2)
            out.append({"id": "%s_%s" % (t, rar), "type": t, "name": name, "category": cat, "rarity": rar,
                        "duration": d, "intensity": i, "power2": s2, "mech": t, "desc": txt, "icon": icon, "vfx": vfx})
    return out


# sem sinergias por enquanto (o foco é nos 6 tipos de carta)
SYNERGIES = {"category": {}, "combos": []}

# ───────────────────────────── PILOTOS ─────────────────────────────
# atributos 0-100: largada, ritmo, curvas, estrategia. Personalidade usada pela IA.
NATIONS = {
    "valdoria": ("Valdória Prime", "#c8102e"), "costa_lumen": ("Lúmen IV", "#0091d5"), "nordia": ("Nórdia Gélida", "#5e7cbf"),
    "ilhas_corais": ("Coral-9", "#ff7f50"), "altamira": ("Altamira Orbital", "#2e8b57"), "sahrim": ("Sahrim Solar", "#d4a017"),
    "kessel": ("Kestra", "#6a5acd"), "nova_albia": ("Estação Nova Albia", "#9aa4b1"),
}
DRIVERS = [
    # id, nome, nação, raridade, [largada, ritmo, curvas, estrategia], habilidade, cartas, personalidade(agr, cons, estilo, faixa), cor capacete, cor equipe
    ("rafa", "Rafa Estrela", "valdoria", "comum", [62, 55, 52, 50], "reflexo", ["reta", "saida"], [0.45, 0.6, "ritmo", 0], "#f4c430", "#d7261e"),
    ("lena", "Lena Ventania", "nordia", "comum", [50, 56, 60, 52], "curva_rapida", ["curva", "escudo"], [0.3, 0.7, "combate", 1], "#e8e8e8", "#3b6fd8"),
    ("diego", "Diego Órbita", "altamira", "comum", [54, 60, 50, 50], "reta_forte", ["reta", "impulso"], [0.55, 0.55, "ritmo", -1], "#22b14c", "#1f8a4c"),
    ("mika", "Mika Faísca", "ilhas_corais", "comum", [52, 52, 54, 60], "carta_extra", ["saida", "impulso"], [0.4, 0.62, "ritmo", 0], "#ff7f50", "#ff6a2b"),
    ("bruno", "Bruno Raio", "costa_lumen", "comum", [55, 54, 55, 52], "defesa_firme", ["escudo", "curva"], [0.6, 0.58, "combate", 1], "#4fc3f7", "#0b7bc4"),
    ("iris", "Iris Melodia", "nova_albia", "incomum", [60, 60, 62, 58], "vacuo_mestre", ["impulso", "reta"], [0.5, 0.68, "ritmo", 0], "#c39bd3", "#7a3fb0"),
    ("jonas", "BIPO-9", "valdoria", "incomum", [66, 62, 56, 56], "turbo_frio", ["saida", "reta"], [0.62, 0.64, "ritmo", -1], "#ffd54f", "#c9a227"),
    ("nadia", "Nadia Chama", "nordia", "incomum", [58, 58, 60, 64], "ataque_preciso", ["missil", "escudo"], [0.72, 0.66, "combate", 1], "#ef5350", "#a51d2d"),
    ("kofi", "Augusto Prata", "sahrim", "incomum", [60, 64, 58, 56], "recuperador", ["saida", "curva"], [0.48, 0.7, "equilibrado", 0], "#ffb300", "#e07b00"),
    ("valentina", "Valentina Nébula", "costa_lumen", "raro", [68, 66, 66, 64], "ultrapassadora", ["impulso", "missil"], [0.68, 0.74, "ritmo", -1], "#ec407a", "#d81b60"),
    ("elias", "Elarion Vey", "kessel", "raro", [64, 70, 64, 62], "sangue_frio", ["escudo", "reta"], [0.42, 0.8, "combate", 0], "#90a4ae", "#455a64"),
    ("yuki", "Yuki Laser", "ilhas_corais", "raro", [70, 64, 68, 66], "largada_janela", ["saida", "curva"], [0.55, 0.78, "equilibrado", 1], "#ffffff", "#e53935"),
    ("vex", "Vexa Prisma", "altamira", "epico", [72, 74, 70, 70], "ultima_volta", ["reta", "missil"], [0.66, 0.82, "ritmo", 0], "#00e5ff", "#00838f"),
    ("aiyana", "Selene Aurora", "sahrim", "epico", [74, 70, 74, 74], "combo_mestre", ["missil", "impulso"], [0.74, 0.8, "combate", -1], "#7c4dff", "#311b92"),
    ("lobo", "Kit Raposo", "nordia", "lendario", [80, 80, 78, 76], "caçador", ["missil", "impulso"], [0.8, 0.88, "combate", 0], "#b0bec5", "#263238"),
    ("cometa", "Nyx Cometa", "valdoria", "lendario", [82, 78, 80, 80], "cometa", ["impulso", "saida"], [0.7, 0.9, "ritmo", 1], "#ff9100", "#ff3d00"),
    # pilotos 17-20 (retratos enviados pelo usuário)
    ("tomas", "Tomás Ventura", "altamira", "incomum", [62, 60, 60, 58], "reta_forte", ["reta", "escudo"], [0.5, 0.66, "equilibrado", 0], "#8bc34a", "#558b2f"),
    ("zeke", "Zeke Verdano", "kessel", "raro", [66, 68, 66, 64], "ultrapassadora", ["impulso", "curva"], [0.64, 0.76, "ritmo", 1], "#76ff03", "#2e7d32"),
    ("aura", "AURA-7", "nova_albia", "epico", [72, 72, 74, 72], "sangue_frio", ["escudo", "saida"], [0.5, 0.86, "equilibrado", 0], "#b39ddb", "#5e35b1"),
    ("ignis", "Ignis Brasa", "sahrim", "lendario", [81, 80, 78, 79], "ultima_volta", ["reta", "missil"], [0.78, 0.86, "combate", -1], "#ff7043", "#e65100"),
    # míticos: os mais difíceis de conseguir (60 tokens + etapa 20 concluída); não correm como rivais nas ligas
    ("barao", "Barão Ferrugem", "kessel", "mitico", [86, 84, 82, 88], "ataque_preciso", ["missil", "impulso"], [0.82, 0.88, "combate", 0], "#8e24aa", "#4a148c"),
    ("halley", "Capitão Halley", "nova_albia", "mitico", [90, 84, 84, 82], "largada_janela", ["saida", "reta"], [0.6, 0.92, "ritmo", 1], "#eceff1", "#1e4fa8"),
    ("gladiax", "Soberano Zyx", "altamira", "mitico", [84, 86, 88, 84], "defesa_firme", ["escudo", "curva"], [0.76, 0.9, "combate", -1], "#d4a73a", "#6a3fb5"),
    ("quasar", "Dr. Quasar & Pip", "costa_lumen", "mitico", [84, 86, 86, 90], "combo_mestre", ["impulso", "saida"], [0.6, 0.9, "equilibrado", 0], "#e8e2d0", "#1fa39a"),
    ("orion", "Orion Mascarado", "nordia", "mitico", [88, 88, 84, 84], "caçador", ["missil", "reta"], [0.84, 0.88, "combate", 1], "#f2f2f2", "#1e3a8a"),
    ("gravitas", "Rico Turbina", "sahrim", "mitico", [86, 90, 88, 86], "cometa", ["curva", "impulso"], [0.5, 0.94, "ritmo", 0], "#d32f2f", "#2b2b2b"),
]
ABILITIES = {
    "reflexo": ("Reflexo Afiado", "Janela verde da largada 20% maior."),
    "curva_rapida": ("Curva Rápida", "Curvas +4% em todo o setor."),
    "reta_forte": ("Reta Forte", "Velocidade máxima +2,5% nas retas."),
    "carta_extra": ("Leitor de Portões", "Vê 4 cartas no primeiro portão de cada corrida."),
    "defesa_firme": ("Defesa Firme", "Perda de velocidade em colisões -30%."),
    "vacuo_mestre": ("Mestre do Rastro", "Rastro iônico (vácuo) 40% mais forte."),
    "turbo_frio": ("Turbo Frio", "Superaquecer na largada não afoga o reator (largada boa)."),
    "ataque_preciso": ("Míssil Preciso", "Mísseis 25% mais fortes e com 30% mais alcance."),
    "recuperador": ("Recuperador", "Aceleração +15% após colisões e abaixo de 85% da máxima."),
    "ultrapassadora": ("Ultrapassadora", "Troca de faixa 20% mais rápida."),
    "sangue_frio": ("Sangue Frio", "O primeiro míssil sofrido em cada corrida é anulado."),
    "largada_janela": ("Largada de Ouro", "Janela verde 30% maior e arrancada +10%."),
    "ultima_volta": ("Última Volta", "Velocidade máxima +3% na última volta."),
    "combo_mestre": ("Mestre das Cartas", "Cartas de ritmo e de impulso duram 25% mais."),
    "caçador": ("Caçador", "Máxima +4% quando há rival até 15 m à frente."),
    "cometa": ("Cauda de Cometa", "Cada ultrapassagem dá uma mini hiperpropulsão (+4% por 1,5 s)."),
}
DRIVER_COST = {"comum": 2, "incomum": 5, "raro": 10, "epico": 18, "lendario": 30, "mitico": 60}
DRIVER_UNLOCK_STAGE = {"mitico": 20}  # etapa da liga que precisa estar concluída para recrutar
STARTING_DRIVERS = ["rafa"]  # começo do zero: os outros pilotos são recrutados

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


# nível de peças recomendado em cada etapa (inteiro: é a meta que o jogador vê como Potência)
STAGE_LEVEL = [1, 1, 2, 2, 3,  3, 4, 4, 5, 5,  6, 6, 7, 7,  7, 8, 8, 9,  9, 9, 10, 10,  10, 11, 11, 11,  12, 12, 12, 12]
# por liga: dispersão dos rivais (pelotão cada vez mais parelho) e vantagem do ás da liga (em níveis)
TIER_SPREAD = [1.4, 1.3, 1.2, 1.1, 1.0, 0.9, 0.8]
TIER_ACE = [0.0, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7]
# nível médio dos rivais em relação ao recomendado, etapa a etapa. Calibrado por simulação
# (tests/test_race.gd::test_balance_*) para a chance de cumprir o objetivo com a nave
# recomendada cair suavemente de ~80% no Bronze para ~35% na liga Campeão, seja qual for a pista.
STAGE_OFFSET = [-1.20, -1.42, -0.57, -0.66, -1.20, -0.81, -0.86, -0.87, -0.83, -1.10, -1.35, -0.85, -0.98, -1.41, -0.96, -1.16, -1.08, -1.31, -0.99, -0.86, -1.00, -1.48, -1.07, -1.42, -1.28, -1.37, -1.19, -1.16, -1.60, -1.57]


# modelo da nave de cada piloto quando corre como rival (assets/models/rivals, build_rivals.py)
DRIVER_SHIP = {
    "rafa": "foguete", "lena": "manta", "diego": "agulha", "mika": "besouro", "bruno": "martelo", "iris": "disco", "jonas": "sidecar",
    "nadia": "bumerangue", "kofi": "bigorna", "valentina": "catamara", "elias": "tubarao", "yuki": "agulha", "vex": "tridente",
    "aiyana": "manta", "lobo": "bumerangue", "cometa": "anel", "tomas": "catamara", "zeke": "vespa", "aura": "anel", "ignis": "bigorna",
    "barao": "bigorna", "halley": "foguete", "gladiax": "tridente", "quasar": "disco", "orion": "tubarao", "gravitas": "martelo",
}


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
            ai_level = float(STAGE_LEVEL[n - 1])
            stages.append({
                "n": n, "name": STAGE_NAMES[n - 1], "tier": tid, "tier_name": tname, "circuit": circuit,
                "laps": 2 if n < 20 else 3 if final else 2,
                "difficulty": min(10, 1 + (n - 1) * 9 // 29),
                "ai_level": ai_level, "ai_offset": STAGE_OFFSET[n - 1], "ai_spread": TIER_SPREAD[ti], "ai_ace": TIER_ACE[ti],
                "player_grid": (3 if n == 30 else 6) if n > 2 else 3,  # grande final: largada um pouco mais à frente
                "objective": {"type": "position", "max": objective_pos},
                "recommended_power": int(10 + (ai_level - 1) * 7) * 5,
                "reward": {"credits": int(300 * 1.115 ** (n - 1)), "xp": 70 + n * 12,
                           "tokens": (1 + ti) if final else 0},
                "final": final,
            })
    return stages


GP = {
    "rounds": 4, "field": 16, "laps": 2,
    "points": [25, 18, 15, 12, 10, 8, 6, 4, 2, 1],
    "unlock_stage": 5,
    "reward_by_rank": [
        {"draws": 1.4, "tokens": 3, "xp": 600},
        {"draws": 0.9, "tokens": 2, "xp": 450},
        {"draws": 0.6, "tokens": 1, "xp": 350},
        {"draws": 0.4, "tokens": 0, "xp": 250},
        {"draws": 0.25, "tokens": 0, "xp": 160},
    ],
}

# ───────────────────────────── PASSE / MISSÕES / CONQUISTAS ─────────────────────────────
# "draws" = fração do custo de um sorteio de peça no nível atual do jogador (Economy.resolve).
# "kit" = peças definidas (nada sorteado) no nível atual do Hangar: tudo o que é pago mostra
# exatamente o que entrega (ECA Digital, Lei 15.211/2025, veda caixa aleatória paga em jogo
# acessível a menores). A trilha paga também não dá Moedas, porque Moedas compram sorteio.
KIT_ORDER = ["thruster", "wings", "hull", "shield", "reactor"]


def pass_levels():
    out = []
    turn = 0

    def kit(n):
        nonlocal turn
        cats = [KIT_ORDER[(turn + i) % len(KIT_ORDER)] for i in range(n)]
        turn += n
        return cats

    for lv in range(1, 31):
        # trilha grátis: um agrado pequeno por nível; peças só na metade e no fim
        if lv in (15, 30):
            free = {"kit": ["wings" if lv == 15 else "thruster"]}
        elif lv in (10, 20, 25):
            free = {"tokens": 1}
        else:
            free = {"draws": 0.2 if lv % 5 == 0 else (0.15 if lv % 2 == 0 else 0.1)}
        # trilha premium: peças da nave definidas, peças de piloto e diamantes
        if lv % 5 == 0:
            prem = {"kit": kit(2 if lv == 30 else 1), "diamonds": {5: 15, 10: 20, 15: 20, 20: 25, 25: 30, 30: 50}[lv]}
        elif lv % 5 == 3:
            prem = {"tokens": 2 if lv < 20 else 3}
        elif lv % 5 == 2:
            prem = {"diamonds": 5}
        else:
            prem = {"kit": kit(1)}
        out.append({"level": lv, "xp": 280 + 12 * lv, "reward": free, "premium": prem})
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
    {"id": "m_races", "stat": "races", "targets": [2, 3, 4], "desc": "Complete {n} corridas", "reward": {"draws": 0.15}},
    {"id": "m_overtakes", "stat": "overtakes", "targets": [6, 10, 15], "desc": "Faça {n} ultrapassagens", "reward": {"draws": 0.15}},
    {"id": "m_perfect", "stat": "perfect_starts", "targets": [1, 2, 3], "desc": "Consiga {n} largada(s) perfeita(s)", "reward": {"draws": 0.15}},
    {"id": "m_podiums", "stat": "podiums", "targets": [1, 2, 3], "desc": "Termine no pódio {n} vez(es)", "reward": {"draws": 0.25}},
    {"id": "m_cards", "stat": "cards_used", "targets": [4, 6, 9], "desc": "Use {n} cartas nos portões", "reward": {"draws": 0.15}},
    {"id": "m_merge", "stat": "merges", "targets": [1, 2, 3], "desc": "Faça {n} fusão(ões) de peças", "reward": {"draws": 0.15}},
    {"id": "m_wins", "stat": "wins", "targets": [2, 3], "desc": "Vença {n} corrida(s)", "reward": {"tokens": 1}},
    {"id": "m_clean", "stat": "clean_races", "targets": [1, 2], "desc": "Termine {n} corrida(s) sem colisões", "reward": {"draws": 0.2}},
]

ACHIEVEMENTS = [
    ("a_first_race", "Primeira Bandeirada", "races", 1, {"draws": 0.3}),
    ("a_races_50", "Rodagem", "races", 50, {"tokens": 1}),
    ("a_races_200", "Anos-Luz", "races", 200, {"tokens": 3}),
    ("a_first_win", "Primeira Vitória", "wins", 1, {"draws": 0.5}),
    ("a_wins_25", "Vencedor Nato", "wins", 25, {"tokens": 2}),
    ("a_wins_100", "Lenda das Galáxias", "wins", 100, {"tokens": 5}),
    ("a_overtakes_100", "Ultrapassador", "overtakes", 100, {"draws": 0.5}),
    ("a_overtakes_1000", "Sem Retrovisor", "overtakes", 1000, {"tokens": 3}),
    ("a_perfect_10", "Reflexo Puro", "perfect_starts", 10, {"draws": 0.5}),
    ("a_perfect_100", "Mestre da Largada", "perfect_starts", 100, {"tokens": 2}),
    ("a_merge_10", "Mecânico de Hangar", "merges", 10, {"draws": 0.6}),
    ("a_merge_100", "Engenheiro-Chefe", "merges", 100, {"tokens": 2}),
    ("a_level13", "Peça Suprema", "max_part_level", 13, {"tokens": 5}),
    ("a_level7", "Peça de Elite", "max_part_level", 7, {"draws": 0.7}),
    ("a_cards_100", "Estrategista", "cards_used", 100, {"draws": 0.5}),
    ("a_drivers_6", "Equipe Montada", "drivers_owned", 6, {"tokens": 2}),
    ("a_drivers_20", "Todos a Bordo", "drivers_owned", 20, {"tokens": 5}),
    ("a_drivers_26", "Panteão Mítico", "drivers_owned", 26, {"tokens": 10}),
    ("a_mastery_10", "Maestria Total", "max_mastery", 10, {"tokens": 3}),
    ("a_stage_10", "Prata Conquistada", "stage_cleared", 10, {"tokens": 2}),
    ("a_stage_30", "Campeão Cósmico", "stage_cleared", 30, {"tokens": 8}),
    ("a_gp_win", "Rei do Cosmos Prix", "gp_wins", 1, {"tokens": 3}),
    ("a_clean_20", "Pilotagem Limpa", "clean_races", 20, {"draws": 0.5}),
]


def main():
    os.makedirs(OUT, exist_ok=True)
    cards = build_cards()
    assert len({c["id"] for c in cards}) == len(cards) == 24
    json.dump({"version": 1, "rarity_weights": RARITY, "cards": cards, "synergies": SYNERGIES},
              open(os.path.join(OUT, "cards.json"), "w"), ensure_ascii=False, indent=1)
    ids = {t[0] for t in CARD_TYPES}
    drivers = []
    for d in DRIVERS:
        for c in d[6]:
            assert c in ids, c
        ab = ABILITIES[d[5]]
        drivers.append({"id": d[0], "name": d[1], "nation": d[2], "nation_name": NATIONS[d[2]][0], "nation_color": NATIONS[d[2]][1],
                        "rarity": d[3], "attrs": dict(zip(["largada", "ritmo", "curvas", "estrategia"], d[4])),
                        "ability": d[5], "ability_name": ab[0], "ability_desc": ab[1], "cards": d[6],
                        "ai": {"aggression": d[7][0], "consistency": d[7][1], "style": d[7][2], "lane_pref": d[7][3]},
                        "helmet": d[8], "team_color": d[9], "cost_tokens": DRIVER_COST[d[3]], "unlock_stage": DRIVER_UNLOCK_STAGE.get(d[3], 0),
                        "starter": d[0] in STARTING_DRIVERS, "ship": DRIVER_SHIP[d[0]]})
    assert len(drivers) == 26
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
