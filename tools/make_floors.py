#!/usr/bin/env python3
"""Gera scripts/floors.gd: o mapa do 1º andar (desenhado à mão) e os andares 2 e 3 (gerados).
Uso: python3 tools/make_floors.py   (os mapas já gerados ficam em scripts/floors.gd)"""
import random, re, sys
from collections import deque

W, H = 46, 27
WALKABLE = set(".SGDXL")


def blank():
    return [["#"] * W for _ in range(H)]


def rect(g, x0, y0, x1, y1, ch="."):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            g[y][x] = ch


def elevator(g):
    rect(g, 43, 12, 44, 14, "X")
    rect(g, 45, 12, 45, 14, "E")


def bfs(g, starts):
    seen = set(starts)
    q = deque(starts)
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < W and 0 <= ny < H and (nx, ny) not in seen and g[ny][nx] in WALKABLE:
                seen.add((nx, ny))
                q.append((nx, ny))
    return seen


def furnish(g, rng, rooms, doors, crate_rooms, closet_chance, prop_count):
    """rooms: lista de (x0,y0,x1,y1); doors: células de porta (ficam livres na frente)."""
    keep = set()
    for (dx, dy) in doors:
        for ddx, ddy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            keep.add((dx + ddx, dy + ddy))
    for i, (x0, y0, x1, y1) in enumerate(rooms):
        cells = [(x, y) for y in range(y0, y1 + 1) for x in range(x0, x1 + 1) if (x, y) not in keep]
        rng.shuffle(cells)
        edge = [c for c in cells if c[0] in (x0, x1) or c[1] in (y0, y1)]
        # armários nas bordas
        if rng.random() < closet_chance and edge:
            c = edge.pop()
            cells.remove(c)
            g[c[1]][c[0]] = "H"
        if i in crate_rooms:
            for _ in range(2):
                if edge:
                    c = edge.pop()
                    if c in cells:
                        cells.remove(c)
                    g[c[1]][c[0]] = "F"
        for _ in range(rng.randint(*prop_count)):
            if cells:
                c = cells.pop()
                g[c[1]][c[0]] = "P"
        if rng.random() < 0.55 and cells:
            c = cells[len(cells) // 2]
            if g[c[1]][c[0]] == ".":
                g[c[1]][c[0]] = "L"


def fix_blocking(g):
    """Se algum chão ficou isolado por móveis, tira os móveis em volta até tudo ser alcançável."""
    for _ in range(40):
        reach = bfs(g, [(43, 13)])
        lost = [(x, y) for y in range(H) for x in range(W) if g[y][x] in ".LD" and (x, y) not in reach]
        for y in range(H):
            for x in range(W):
                if g[y][x] in "FH" and not any((x + dx, y + dy) in reach for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    lost.append((x, y))
        if not lost:
            return
        for (x, y) in lost:
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    nx, ny = x + dx, y + dy
                    if g[ny][nx] in "PFH":
                        g[ny][nx] = "."
    raise SystemExit("não consegui deixar tudo alcançável")


def lights(g, cells):
    for (x, y) in cells:
        if g[y][x] == ".":
            g[y][x] = "L"


def to_text(g):
    return "\n".join("".join(r) for r in g)


def floor2(seed=22):
    """2º andar: escritório aberto. Um salão grande com divisórias, baias e colunas."""
    rng = random.Random(seed)
    g = blank()
    rect(g, 2, 1, 41, 25)
    elevator(g)
    rect(g, 42, 12, 42, 14)
    rooms, doors = [], []
    # divisórias horizontais compridas, com passagens de 2 células em lugares diferentes
    lines = {5: (8, 20, 32), 9: (14, 26, 37), 17: (6, 18, 29), 21: (11, 24, 35)}
    for y, gaps in lines.items():
        for x in range(2, 42):
            g[y][x] = "#"
        for gx in gaps:
            g[y][gx] = "."
            g[y][gx + 1] = "."
    # baias: divisórias verticais com uma abertura no meio de cada faixa
    bands = [(1, 4), (6, 8), (18, 20), (22, 25)]
    for (y0, y1) in bands:
        xs = [2, 14, 26, 41] if y0 in (1, 22) else [2, 11, 21, 31, 41]
        for xd in xs[1:-1]:
            for y in range(y0, y1 + 1):
                g[y][xd] = "#"
            ymid = (y0 + y1) // 2
            g[ymid][xd] = "D"
            doors.append((xd, ymid))
        for a_, b_ in zip(xs[:-1], xs[1:]):
            rooms.append((a_ + (1 if a_ != 2 else 0), y0, b_ - 1, y1))
    # átrio central com colunas
    for x in range(8, 40, 6):
        g[10][x] = "#"
        g[16][x] = "#"
    rooms.append((3, 11, 11, 15))
    rooms.append((14, 11, 23, 15))
    rooms.append((26, 11, 38, 15))
    g[7][1] = "T"
    furnish(g, rng, rooms, doors, crate_rooms=set(range(0, len(rooms), 2)), closet_chance=0.8, prop_count=(2, 4))
    lights(g, [(5, 3), (20, 3), (33, 3), (6, 7), (16, 7), (28, 7), (9, 12), (20, 13), (32, 13), (9, 19), (24, 19), (33, 23), (8, 23), (20, 23)])
    fix_blocking(g)
    return g


def floor3(seed=33):
    """Último andar: o sótão. Corredores estreitos em labirinto, com becos sem saída."""
    rng = random.Random(seed)
    g = blank()
    cols, rows = 13, 8
    node = lambda i, j: (2 + 3 * i, 1 + 3 * j)
    seen = {(0, 0)}
    stack = [(0, 0)]
    links = set()

    def carve(i, j):
        x, y = node(i, j)
        rect(g, x, y, x + 1, y + 1)

    carve(0, 0)
    while stack:
        i, j = stack[-1]
        opts = [(i + di, j + dj) for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1))
                if 0 <= i + di < cols and 0 <= j + dj < rows and (i + di, j + dj) not in seen]
        if not opts:
            stack.pop()
            continue
        n = rng.choice(opts)
        seen.add(n)
        carve(*n)
        links.add(((i, j), n))
        stack.append(n)
    # liga as passagens
    def open_link(a, b):
        (ax, ay), (bx, by) = node(*a), node(*b)
        rect(g, min(ax, bx), min(ay, by), max(ax, bx) + 1, max(ay, by) + 1)
    for a, b in links:
        open_link(a, b)
    # alguns atalhos (laços) para ninguém ficar preso num beco
    for _ in range(26):
        i, j = rng.randrange(cols), rng.randrange(rows)
        di, dj = rng.choice(((1, 0), (0, 1)))
        if i + di < cols and j + dj < rows:
            open_link((i, j), (i + di, j + dj))
    # um salão no meio: a casa de máquinas
    rect(g, 14, 10, 25, 16)
    for x in (16, 19, 22):
        g[12][x] = "P"
        g[14][x] = "P"
    # caminho até o elevador
    rect(g, 36, 13, 42, 14)
    elevator(g)
    rect(g, 42, 12, 42, 14)
    g[13][1] = "T"
    rooms, doors = [], []
    for j in range(rows):
        for i in range(cols):
            x, y = node(i, j)
            rooms.append((x, y, x + 1, y + 1))
    rooms.append((14, 10, 25, 16))
    crate_rooms = set(rng.sample(range(len(rooms) - 1), 24)) | {len(rooms) - 1}
    # no labirinto, no máximo uma coisa por cruzamento (para não fechar a passagem)
    for idx, (x0, y0, x1, y1) in enumerate(rooms[:-1]):
        corner = rng.choice([(x0, y0), (x1, y0), (x0, y1), (x1, y1)])
        if g[corner[1]][corner[0]] != ".":
            continue
        if idx in crate_rooms:
            g[corner[1]][corner[0]] = "F"
        elif rng.random() < 0.3:
            g[corner[1]][corner[0]] = "H"
        elif rng.random() < 0.3:
            g[corner[1]][corner[0]] = "P"
    furnish(g, rng, [rooms[-1]], doors, crate_rooms={0}, closet_chance=0.9, prop_count=(0, 1))
    lights(g, [(x, y) for (x, y) in [node(i, j) for i in range(0, cols, 3) for j in range(0, rows, 2)]])
    fix_blocking(g)
    return g


def farthest(g):
    dist = {}
    q = deque([(43, 13)])
    dist[(43, 13)] = 0
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (x + dx, y + dy)
            if n not in dist and g[n[1]][n[0]] in WALKABLE:
                dist[n] = dist[(x, y)] + 1
                q.append(n)
    cand = [c for c in dist if g[c[1]][c[0]] == "."]
    return max(cand, key=lambda c: dist[c])


def check(name, text, need_fuses, need_closets):
    g = [list(r) for r in text.split("\n")]
    assert len(g) == H and all(len(r) == W for r in g), name
    n_f = sum(r.count("F") for r in g)
    n_h = sum(r.count("H") for r in g)
    assert n_f >= need_fuses + 3, (name, "poucas caixas", n_f)
    assert n_h >= need_closets, (name, "poucos armários", n_h)
    reach = bfs(g, [(43, 13)])
    for y in range(H):
        for x in range(W):
            if g[y][x] in "FHP":
                ok = any((x + dx, y + dy) in reach for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                assert ok or g[y][x] == "P", (name, "item inalcançável", x, y)
    print(name, "caixas", n_f, "armários", n_h, "chão alcançável", len(reach))


def main():
    src = open("scripts/world.gd", encoding="utf-8").read() if "--from-world" in sys.argv else None
    old = open("tools/floor1.txt", encoding="utf-8").read().strip("\n")
    f1 = [list(r) for r in old.split("\n")]
    f1[6][45] = "T"  # escada lacrada no fim do corredor norte
    t1 = to_text(f1)
    g2, g3 = floor2(), floor3()
    t2, t3 = to_text(g2), to_text(g3)
    check("andar1", t1, 5, 10)
    check("andar2", t2, 4, 8)
    check("andar3", t3, 4, 8)
    s2, s3 = farthest(g2), farthest(g3)
    out = '''extends RefCounted
## Os andares do prédio. Gerado por tools/make_floors.py (pode editar à mão também).
## Legenda: # parede  . chão  S saguão  G portão  D porta  E elevador  X área do elevador
##          P móvel  F caixa de fusível  H armário  L lâmpada  T escada lacrada com tijolos

const FLOORS := [
	{
		"name": "1º ANDAR", "label": "FUSÍVEIS", "item": "fusível", "fuses": 5, "notes": 5,
		"monster_start": Vector2i(40, 7), "dead_lights": 0.15,
		"wall": Color(0.46, 0.44, 0.38), "floor": Color(0.24, 0.22, 0.2), "ceiling": Color(0.3, 0.29, 0.27), "light": Color(1.0, 0.82, 0.6), "fog": 0.035,
		"map": """
%s
""",
	},
	{
		"name": "2º ANDAR", "label": "DISJUNTORES", "item": "disjuntor", "fuses": 4, "notes": 4,
		"monster_start": Vector2i(%d, %d), "dead_lights": 0.3,
		"wall": Color(0.36, 0.42, 0.38), "floor": Color(0.17, 0.2, 0.19), "ceiling": Color(0.26, 0.29, 0.28), "light": Color(0.82, 0.95, 0.85), "fog": 0.042,
		"map": """
%s
""",
	},
	{
		"name": "ÚLTIMO ANDAR", "label": "FUSÍVEIS-MESTRES", "item": "fusível-mestre", "fuses": 3, "notes": 4,
		"monster_start": Vector2i(%d, %d), "dead_lights": 0.45,
		"wall": Color(0.43, 0.33, 0.29), "floor": Color(0.26, 0.18, 0.12), "ceiling": Color(0.24, 0.2, 0.18), "light": Color(1.0, 0.68, 0.42), "fog": 0.05,
		"map": """
%s
""",
	},
]
''' % (t1, s2[0], s2[1], t2, s3[0], s3[1], t3)
    open("scripts/floors.gd", "w", encoding="utf-8").write(out)
    print("scripts/floors.gd escrito")


main()
