"""Grafo de dependências do COSMO RACERS (sem ferramentas externas).

Lê os scripts GDScript e as cenas, descobre quem usa quem e grava docs/arquitetura/grafo.json:
  - nós: arquivos (.gd/.tscn) + dados JSON + plugins Android, agrupados em módulos;
  - arestas: referência a class_name, autoload, preload/load de arquivo, leitura de data/*.json
    ou singleton de plugin. Cada aresta guarda o tipo e um exemplo de linha.
Também liga cada módulo às skills da biblioteca "skill-global" que valem para ele (SKILLS abaixo).

Uso: python3 tools/graph/build_graph.py   (rodar de novo depois de mudar o código)
Consulta rápida: python3 tools/graph/build_graph.py --who NomeOuArquivo
"""
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "docs", "arquitetura", "grafo.json")

# Módulo de cada pasta: (id, nome mostrado, camada de cima para baixo, descrição curta)
MODULES = {
    "scenes": ("cenas", "Cenas", 0, "Pontos de entrada: menu e corrida"),
    "src/ui": ("ui", "Interface", 1, "Menu, HUD da corrida, tema, ícones, pop-ups"),
    "src/ui/screens": ("telas", "Telas do menu", 1, "Hangar, pilotos, ligas, loja, passe, missões, ajustes"),
    "src/core": ("core", "Núcleo", 2, "GameManager, eventos, banco de dados, QA"),
    "src/racing": ("corrida", "Corrida", 2, "Simulação, IA, pista, câmera, efeitos, cenário vivo"),
    "src/vehicles": ("naves", "Naves", 2, "Modelo e visual da nave"),
    "src/world": ("mundo", "Hangar 3D", 2, "Oficina e mecânicos"),
    "src/audio": ("audio", "Áudio", 2, "Músicas e efeitos"),
    "src/economy": ("economia", "Economia e loja", 3, "Moedas, loja, compras Google Play, anúncios"),
    "src/progression": ("progressao", "Ligas e passe", 3, "Ligas e Racing Pass"),
    "src/missions": ("missoes", "Missões", 3, "Missões e conquistas"),
    "src/grandprix": ("gp", "Cosmos Prix", 3, "Campeonato"),
    "src/drivers": ("pilotos", "Pilotos", 3, "Pilotos, maestria, condição"),
    "src/upgrades": ("pecas", "Peças", 3, "Peças da nave, sorteio, fusão"),
    "src/skills": ("habilidades", "Habilidades", 3, "Habilidades dos pilotos"),
    "src/save": ("save", "Save", 4, "Perfil do jogador e gravação"),
    "data": ("dados", "Dados JSON", 4, "Cartas, circuitos, pilotos, ligas, progressão"),
    "addons": ("plugins", "Plugins Android", 4, "Google Play Billing e AdMob"),
    "tests": ("testes", "Testes", 5, "Bateria automática (CI)"),
}

# Skills da biblioteca skill-global indicadas para cada módulo, com o motivo.
SKILLS = {
    "cenas": [("ponytail", "alterar código"), ("orch-fix-defect", "corrigir erro de carregamento")],
    "ui": [("visual-critique:critique-screen", "tela feia ou estranha"), ("interaction-design:map-states", "estados do HUD e botões"),
           ("ui-design:responsive-audit", "telas de celular de vários tamanhos"), ("accessibility", "toque, contraste, leitura")],
    "telas": [("visual-critique:critique-ux", "tela difícil de usar"), ("ux-writing", "textos dos botões e avisos"),
              ("ui-design:design-screen", "desenhar tela nova"), ("interaction-design:design-onboarding", "primeiro acesso / tutorial")],
    "core": [("ponytail", "alterar código"), ("ponytail-review", "revisar mudança no núcleo"), ("untangle-codebase", "reduzir acoplamento do GameManager")],
    "corrida": [("tdd-workflow", "simulação determinística testável"), ("orch-change-feature", "mudar física, IA ou cartas"),
                ("orch-fix-defect", "corrigir bug de corrida")],
    "naves": [("ponytail", "alterar código")],
    "mundo": [("ponytail", "alterar código")],
    "audio": [("ponytail", "alterar código")],
    "economia": [("security-review", "pagamento, compras, verificação de assinatura"), ("tdd-workflow", "regras de preço e limite de anúncios"),
                 ("plan", "mudanças de monetização em várias partes")],
    "progressao": [("orch-change-feature", "balancear ligas e passe"), ("behavioural-analytics", "onde os jogadores desistem")],
    "missoes": [("orch-change-feature", "novas missões"), ("tdd-workflow", "relógio e renovação diária")],
    "gp": [("orch-change-feature", "regras do campeonato")],
    "pilotos": [("orch-change-feature", "habilidades e maestria")],
    "pecas": [("tdd-workflow", "sorteio, fusão e probabilidades")],
    "habilidades": [("orch-change-feature", "novas habilidades")],
    "save": [("security-review", "save adulterado, backup"), ("database-migrations", "migração de versão do perfil")],
    "dados": [("plan-prd", "requisitos de conteúdo novo"), ("verification-loop", "conferir dados depois de mudar")],
    "plugins": [("security-review", "SDKs de pagamento e anúncios"), ("build-fix", "build Gradle/AAB quebrado")],
    "testes": [("tdd-workflow", "teste antes da mudança"), ("test-coverage", "o que falta testar"), ("verification-loop", "conferência final")],
}
GLOBAL_SKILLS = [
    ("ponytail-audit", "auditar o projeto inteiro"),
    ("refactor-clean", "limpar código morto"),
    ("token-efficiency", "gastar menos tokens"),
    ("pacote design", "ícone, banner e posts da Play Store"),
    ("pacote brand", "identidade da marca COSMO RACERS"),
]

PLUGIN_SINGLETONS = {"GodotGooglePlayBilling": "addons/GodotGooglePlayBilling", "AdmobPlugin": "addons/AdmobPlugin"}


def module_of(rel):
    d = os.path.dirname(rel)
    while d and d not in MODULES:
        d = os.path.dirname(d)
    return MODULES[d][0] if d in MODULES else None


def strip_code(line):
    line = re.sub(r'"(?:\\.|[^"\\])*"', '""', line)
    return line.split("#", 1)[0]


def build():
    files = []
    for base in ("src", "scenes", "tests"):
        for dp, _, fs in os.walk(os.path.join(ROOT, base)):
            for f in fs:
                if f.endswith((".gd", ".tscn")) and "/tmp" not in dp:
                    files.append(os.path.relpath(os.path.join(dp, f), ROOT))
    files.sort()
    text = {f: open(os.path.join(ROOT, f), encoding="utf-8").read() for f in files}

    autoloads = dict(re.findall(r'^(\w+)="\*?res://([^"]+)"', open(os.path.join(ROOT, "project.godot")).read(), re.M))
    names = {}
    for f in files:
        m = re.search(r"^class_name\s+(\w+)", text[f], re.M)
        if m:
            names[m.group(1)] = f
    for k, v in autoloads.items():
        names[k] = v

    nodes = {}
    for f in files:
        cls = next((k for k, v in names.items() if v == f and k not in autoloads), "")
        al = next((k for k, v in autoloads.items() if v == f), "")
        nodes[f] = {"id": f, "module": module_of(f), "lines": text[f].count("\n") + 1,
                    "class": cls, "autoload": al, "kind": "cena" if f.endswith(".tscn") else "script"}
    for j in sorted(os.listdir(os.path.join(ROOT, "data"))):
        if j.endswith(".json"):
            nodes["data/" + j] = {"id": "data/" + j, "module": "dados", "kind": "dados", "class": "", "autoload": "",
                                  "lines": open(os.path.join(ROOT, "data", j)).read().count("\n") + 1}
    for p in PLUGIN_SINGLETONS.values():
        nodes[p] = {"id": p, "module": "plugins", "kind": "plugin", "class": "", "autoload": "", "lines": 0}

    edges = {}

    def add(a, b, kind, ex):
        if a == b or b not in nodes:
            return
        e = edges.setdefault((a, b), {"from": a, "to": b, "kind": kind, "count": 0, "example": ex.strip()[:120]})
        e["count"] += 1

    word = re.compile(r"\b(" + "|".join(sorted(map(re.escape, names), key=len, reverse=True)) + r")\b")
    for f in files:
        for raw in text[f].splitlines():
            for p in re.findall(r'res://([\w/.\-]+\.(?:gd|tscn))', raw):
                add(f, p, "carrega", raw)
            for j in re.findall(r'res://data/([\w\-]+\.json)', raw):
                add(f, "data/" + j, "lê dados", raw)
            for s, p in PLUGIN_SINGLETONS.items():
                if s in raw:
                    add(f, p, "plugin Android", raw)
            if f.endswith(".gd"):
                code = strip_code(raw)
                if re.match(r"\s*class_name\b", code):
                    continue
                for n in word.findall(code):
                    add(f, names[n], "autoload" if n in autoloads else "usa classe", raw)

    # resumo por módulo
    mods = {}
    for key, (mid, name, layer, desc) in MODULES.items():
        ns = [n for n in nodes.values() if n["module"] == mid]
        if not ns:
            continue
        mods[mid] = {"id": mid, "name": name, "layer": layer, "desc": desc, "path": key,
                     "files": len(ns), "lines": sum(n["lines"] for n in ns),
                     "skills": [{"skill": s, "why": w} for s, w in SKILLS.get(mid, [])]}
    medges = {}
    for e in edges.values():
        a, b = nodes[e["from"]]["module"], nodes[e["to"]]["module"]
        if a != b and a and b:
            m = medges.setdefault((a, b), {"from": a, "to": b, "count": 0, "kinds": set()})
            m["count"] += 1
            m["kinds"].add(e["kind"])
    for n in nodes.values():
        n["in"] = sum(1 for e in edges.values() if e["to"] == n["id"])
        n["out"] = sum(1 for e in edges.values() if e["from"] == n["id"])

    return {
        "project": "COSMO RACERS",
        "generator": "tools/graph/build_graph.py",
        "modules": list(mods.values()),
        "module_edges": [dict(m, kinds=sorted(m["kinds"])) for m in sorted(medges.values(), key=lambda m: -m["count"])],
        "nodes": sorted(nodes.values(), key=lambda n: n["id"]),
        "edges": sorted(edges.values(), key=lambda e: (e["from"], e["to"])),
        "global_skills": [{"skill": s, "why": w} for s, w in GLOBAL_SKILLS],
    }


def who(g, q):
    q = q.lower()
    hit = [n for n in g["nodes"] if q in n["id"].lower() or q == n["class"].lower() or q == n["autoload"].lower()]
    for n in hit:
        print(f'{n["id"]}  [{n["module"]}] {n["class"] or n["autoload"]} — {n["lines"]} linhas')
        for e in g["edges"]:
            if e["from"] == n["id"]:
                print(f'   usa  → {e["to"]} ({e["kind"]})')
        for e in g["edges"]:
            if e["to"] == n["id"]:
                print(f'   usado ← {e["from"]} ({e["kind"]})')


if __name__ == "__main__":
    g = build()
    if len(sys.argv) > 2 and sys.argv[1] == "--who":
        who(g, sys.argv[2])
        sys.exit()
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(g, fh, ensure_ascii=False, indent=1)
    print(f'{len(g["nodes"])} nós, {len(g["edges"])} arestas, {len(g["modules"])} módulos → {os.path.relpath(OUT, ROOT)}')
