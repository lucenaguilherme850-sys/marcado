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
    rng = random.Random(seed)
    g = blank()
    # corredores em anel (2 de largura)
    rect(g, 2, 6, 41, 7)
    rect(g, 2, 19, 41, 20)
    rect(g, 2, 6, 3, 20)
    rect(g, 40, 6, 41, 20)
    rect(g, 21, 6, 22, 20)
    rect(g, 42, 12, 42, 14)
    elevator(g)
    rooms, doors = [], []
    # fileira de cima (y 1..4), porta em y=5
    for (x0, x1) in [(2, 9), (11, 19), (24, 31), (33, 39)]:
        rect(g, x0, 1, x1, 4)
        xm = (x0 + x1) // 2
        g[5][xm] = "D"
        doors.append((xm, 5))
        rooms.append((x0, 1, x1, 4))
    # fileira de baixo (y 22..25), porta em y=21
    for (x0, x1) in [(2, 9), (11, 19), (24, 31), (33, 39)]:
        rect(g, x0, 22, x1, 25)
        xm = (x0 + x1) // 2
        g[21][xm] = "D"
        doors.append((xm, 21))
        rooms.append((x0, 22, x1, 25))
    # blocos do meio: salas de cima (y 9..12) com porta em y=8 e de baixo (y 15..17) com porta em y=18
    for (x0, x1) in [(5, 12), (14, 19), (24, 31), (34, 38)]:
        rect(g, x0, 9, x1, 12)
        xm = (x0 + x1) // 2
        g[8][xm] = "D"
        doors.append((xm, 8))
        rooms.append((x0, 9, x1, 12))
        rect(g, x0, 14, x1, 17)
        g[18][xm] = "D"
        doors.append((xm, 18))
        rooms.append((x0, 14, x1, 17))
    # escada lacrada: parede ao lado do corredor da esquerda
    g[7][1] = "T"
    furnish(g, rng, rooms, doors, crate_rooms={0, 2, 3, 5, 6, 8, 9, 11, 12, 14}, closet_chance=0.75, prop_count=(3, 6))
    lights(g, [(5, 6), (12, 7), (18, 6), (26, 7), (33, 6), (38, 7), (21, 10), (22, 16), (3, 10), (3, 16), (41, 10), (40, 16), (10, 19), (30, 20)])
    fix_blocking(g)
    return g


def floor3(seed=33):
    rng = random.Random(seed)
    g = blank()
    rect(g, 2, 12, 42, 14)  # salão comprido
    elevator(g)
    rooms, doors = [], []
    cols = [(2, 8), (10, 16), (18, 24), (26, 32), (34, 40)]
    for (x0, x1) in cols:
        xm = (x0 + x1) // 2
        # em cima: sala da frente (y 7..10), porta em y=11; sala dos fundos (y 1..5), porta em y=6
        rect(g, x0, 7, x1, 10)
        g[11][xm] = "D"
        rect(g, x0, 1, x1, 5)
        g[6][xm] = "D"
        # embaixo: sala da frente (y 16..19), porta em y=15; sala dos fundos (y 21..25), porta em y=20
        rect(g, x0, 16, x1, 19)
        g[15][xm] = "D"
        rect(g, x0, 21, x1, 25)
        g[20][xm] = "D"
        for r, d in (((x0, 7, x1, 10), (xm, 11)), ((x0, 1, x1, 5), (xm, 6)), ((x0, 16, x1, 19), (xm, 15)), ((x0, 21, x1, 25), (xm, 20))):
            rooms.append(r)
            doors.append(d)
    # colunas no salão
    for x in (7, 14, 21, 28, 35):
        g[12 if (x // 7) % 2 else 14][x] = "P"
    g[13][1] = "T"
    # fusíveis (mestres) só nos fundos
    back = {i for i, r in enumerate(rooms) if r[1] in (1, 21)}
    furnish(g, rng, rooms, doors, crate_rooms=back, closet_chance=0.85, prop_count=(2, 5))
    lights(g, [(4, 13), (20, 13), (36, 13), (40, 13)])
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
