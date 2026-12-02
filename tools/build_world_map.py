#!/usr/bin/env python3
"""Builds THE world map of PUČ: a fixed, designed world (the hybrid world of the
design document, section 3.1). Unlike the old placeholder, every run of this
script gives the same map: the same continents, provinces, province names,
peoples and superpower heartlands. The history, the politics and the people are
still generated each game.

Writes assets/map/heightmap.png, countries.png and map.json (with peoples,
province names and anchors). Requires numpy and Pillow:

    python3 tools/build_world_map.py

To change the world, edit CONTINENTS and PEOPLES below and run it again; or
rename provinces and peoples by editing assets/map/map.json directly.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "map"
W, H = 4096, 2048
SEED = 1949
TARGET_PROVINCES = 112
MIN_PROVINCE_SHARE = 0.0022
LABEL_DOWNSAMPLE = 8

# The land is drawn with STROKES: lines of points (u, v as shares of the map) with
# a radius, like brush strokes. Each continent is a set of strokes; SEAS cut
# water back out (inland seas, gulfs). The strokes are then warped and roughened
# with fractal noise so coasts look natural: bays, peninsulas, small islands.
CONTINENTS = [
    {"name": "the Occident", "strokes": [
        ([(0.10, 0.30), (0.17, 0.27), (0.25, 0.29), (0.31, 0.31)], 0.055),      # the main body
        ([(0.08, 0.36), (0.07, 0.41), (0.11, 0.43)], 0.035),                     # the western peninsula
        ([(0.24, 0.36), (0.26, 0.42), (0.28, 0.47)], 0.016),                     # the southern boot
        ([(0.19, 0.36), (0.18, 0.41)], 0.022),                                    # a second southern peninsula
        ([(0.26, 0.24), (0.24, 0.17), (0.27, 0.10), (0.33, 0.08)], 0.028),       # the northern peninsula
        ([(0.14, 0.22), (0.20, 0.20)], 0.035),                                    # the northern lowlands
        ([(0.05, 0.19), (0.07, 0.24)], 0.020), ([(0.03, 0.17)], 0.012),          # the western islands
    ]},
    {"name": "the Great Plain", "strokes": [
        ([(0.35, 0.27), (0.45, 0.24), (0.58, 0.20), (0.72, 0.18), (0.86, 0.20)], 0.075),  # the great plain
        ([(0.40, 0.33), (0.50, 0.34), (0.62, 0.34)], 0.055),                     # the southern steppe
        ([(0.44, 0.37), (0.46, 0.43)], 0.025),                                    # the south-western peninsula
        ([(0.70, 0.36), (0.71, 0.44), (0.70, 0.51)], 0.032),                     # the great southern peninsula
        ([(0.80, 0.30), (0.86, 0.36), (0.84, 0.42)], 0.030),                     # the south-eastern peninsula
        ([(0.90, 0.20), (0.95, 0.26)], 0.030),                                    # the far east
        ([(0.60, 0.10), (0.70, 0.08), (0.80, 0.10)], 0.035),                     # the northern tundra
        ([(0.93, 0.36)], 0.014), ([(0.96, 0.31)], 0.010),                         # eastern islands
    ]},
    {"name": "the Middle Lands", "strokes": [
        ([(0.30, 0.55), (0.40, 0.54), (0.50, 0.55), (0.58, 0.56)], 0.050),      # the desert coast
        ([(0.42, 0.60), (0.52, 0.62)], 0.050),                                    # the interior
        ([(0.59, 0.53), (0.61, 0.50)], 0.022),                                    # the land bridge to the north
        ([(0.62, 0.57), (0.66, 0.60)], 0.030),                                    # the eastern peninsula
        ([(0.36, 0.50)], 0.012), ([(0.47, 0.49)], 0.010),                         # islands of the Middle Sea
    ]},
    {"name": "Kwenda", "strokes": [
        ([(0.38, 0.68), (0.44, 0.72), (0.48, 0.80), (0.46, 0.88)], 0.055),      # the long south
        ([(0.33, 0.70), (0.36, 0.76)], 0.035),                                    # the western bulge
        ([(0.53, 0.76)], 0.020),                                                  # the eastern horn
        ([(0.57, 0.83), (0.58, 0.88)], 0.016),                                    # the great island
    ]},
    {"name": "the Eastern Isles", "strokes": [
        ([(0.74, 0.60), (0.79, 0.63)], 0.022), ([(0.83, 0.58), (0.86, 0.62)], 0.018),
        ([(0.76, 0.69), (0.82, 0.70), (0.88, 0.68)], 0.016), ([(0.91, 0.55), (0.93, 0.60)], 0.014),
        ([(0.80, 0.80), (0.88, 0.79), (0.92, 0.84)], 0.048),                     # the southern continent-island
        ([(0.72, 0.75)], 0.012), ([(0.95, 0.73)], 0.010),
    ]},
]
SEAS = [
    ([(0.12, 0.48), (0.22, 0.48), (0.34, 0.47), (0.44, 0.46), (0.54, 0.47)], 0.024),  # the Middle Sea
    ([(0.29, 0.20), (0.31, 0.26)], 0.018),                                      # the northern inland sea
    ([(0.52, 0.38), (0.56, 0.38)], 0.018),                                      # an inland sea of the steppe
    ([(0.64, 0.47), (0.66, 0.52)], 0.012),                                      # a gulf
    ([(0.13, 0.24)], 0.010), ([(0.77, 0.26)], 0.012),                           # bays
]

# Peoples: each has a homeland centre on its continent; a province belongs to the
# people whose centre is nearest (with some noise, so borders are irregular).
PEOPLES = [
    {"id": "albrians", "name": "the Albrians", "adjective": "Albrian", "culture": "anglo", "continent": 0, "at": (0.15, 0.28), "pull": 1.7},
    {"id": "calderians", "name": "the Calderians", "adjective": "Calderian", "culture": "anglo", "continent": 0, "at": (0.05, 0.20), "pull": 1.0},
    {"id": "valerians", "name": "the Valerians", "adjective": "Valerian", "culture": "franco", "continent": 0, "at": (0.09, 0.39), "pull": 1.0},
    {"id": "lusians", "name": "the Lusians", "adjective": "Lusian", "culture": "franco", "continent": 0, "at": (0.25, 0.43), "pull": 1.0},
    {"id": "hallanders", "name": "the Hallanders", "adjective": "Hallish", "culture": "germanic", "continent": 0, "at": (0.24, 0.29), "pull": 1.0},
    {"id": "norrlanders", "name": "the Norrlanders", "adjective": "Norrish", "culture": "germanic", "continent": 0, "at": (0.27, 0.12), "pull": 1.0},
    {"id": "rusovians", "name": "the Rusovians", "adjective": "Rusovian", "culture": "slavic", "continent": 1, "at": (0.72, 0.17), "pull": 1.15},
    {"id": "dravians", "name": "the Dravians", "adjective": "Dravian", "culture": "slavic", "continent": 1, "at": (0.47, 0.25), "pull": 1.0},
    {"id": "polinians", "name": "the Polinians", "adjective": "Polinian", "culture": "slavic", "continent": 1, "at": (0.40, 0.22), "pull": 0.9},
    {"id": "varnians", "name": "the Varnians", "adjective": "Varnian", "culture": "balkan", "continent": 1, "at": (0.45, 0.39), "pull": 1.0},
    {"id": "teutans", "name": "the Teutans", "adjective": "Teutan", "culture": "germanic", "continent": 1, "at": (0.36, 0.30), "pull": 0.8},
    {"id": "kazars", "name": "the Kazars", "adjective": "Kazar", "culture": "sarric", "continent": 1, "at": (0.60, 0.33), "pull": 1.0},
    {"id": "sindari", "name": "the Sindari", "adjective": "Sindari", "culture": "sarric", "continent": 1, "at": (0.71, 0.45), "pull": 1.0},
    {"id": "aquians", "name": "the Aquians", "adjective": "Aquian", "culture": "balkan", "continent": 2, "at": (0.36, 0.53), "pull": 1.0},
    {"id": "jazari", "name": "the Jazari", "adjective": "Jazari", "culture": "sarric", "continent": 2, "at": (0.47, 0.59), "pull": 1.2},
    {"id": "amaziri", "name": "the Amaziri", "adjective": "Amaziri", "culture": "sarric", "continent": 2, "at": (0.61, 0.56), "pull": 1.0},
    {"id": "kwe", "name": "the Kwe", "adjective": "Kwe", "culture": "kwendan", "continent": 3, "at": (0.36, 0.72), "pull": 1.0},
    {"id": "mbaru", "name": "the Mbaru", "adjective": "Mbaru", "culture": "kwendan", "continent": 3, "at": (0.47, 0.77), "pull": 1.1},
    {"id": "ndari", "name": "the Ndari", "adjective": "Ndari", "culture": "kwendan", "continent": 3, "at": (0.46, 0.87), "pull": 1.0},
    {"id": "malu", "name": "the Malu", "adjective": "Malu", "culture": "kwendan", "continent": 4, "at": (0.80, 0.66), "pull": 1.0},
    {"id": "ostrans", "name": "the Ostrans", "adjective": "Ostran", "culture": "franco", "continent": 4, "at": (0.86, 0.81), "pull": 1.0},
]
ANCHORS = {"western_superpower": ["albrians", "calderians"], "eastern_superpower": ["rusovians"]}


def fbm(rng, octaves, base_x, base_y, persistence=0.5):
    total = np.zeros((H, W), np.float32)
    amp, norm = 1.0, 0.0
    for o in range(octaves):
        gx, gy = base_x * 2 ** o, base_y * 2 ** o
        grid = rng.random((gy + 1, gx + 1)).astype(np.float32)
        total += np.asarray(Image.fromarray(grid, mode="F").resize((W, H), Image.BICUBIC)) * amp
        norm += amp
        amp *= persistence
    return total / norm


def erode(mask):
    m = mask.copy()
    m[1:, :] &= mask[:-1, :]
    m[:-1, :] &= mask[1:, :]
    m[:, 1:] &= mask[:, :-1]
    m[:, :-1] &= mask[:, 1:]
    return m


def label_point(mask):
    small = mask[::LABEL_DOWNSAMPLE, ::LABEL_DOWNSAMPLE]
    if not small.any():
        py, px = np.nonzero(mask)
        return float(px.mean()), float(py.mean()), LABEL_DOWNSAMPLE
    depth, current = 0, small
    while True:
        nxt = erode(current)
        if not nxt.any():
            break
        current, depth = nxt, depth + 1
    py, px = np.nonzero(current)
    k = np.argmin((px - px.mean()) ** 2 + (py - py.mean()) ** 2)
    return (float(px[k] + 0.5) * LABEL_DOWNSAMPLE, float(py[k] + 0.5) * LABEL_DOWNSAMPLE, (depth + 1) * LABEL_DOWNSAMPLE)


def neighbours_of(ids, n):
    mask = ids == n
    found = {}
    for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
        vals = np.roll(np.roll(ids, dy, 0), dx, 1)[mask]
        for v, cnt in zip(*np.unique(vals, return_counts=True)):
            if v not in (0, n):
                found[int(v)] = found.get(int(v), 0) + int(cnt)
    return found


def place_name(rng, culture, used):
    roots, endings = culture["place_roots"], culture["city_endings"]
    for _ in range(200):
        name = str(rng.choice(roots)) + str(rng.choice(endings))
        name = name[0].upper() + name[1:]
        if name not in used and 4 <= len(name) <= 12:
            used.add(name)
            return name
    name = str(rng.choice(roots)).capitalize() + str(len(used))
    used.add(name)
    return name


def main():
    rng = np.random.default_rng(SEED)
    cultures = {c["id"]: c for c in json.loads((ROOT / "data" / "cultures.json").read_text())}
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)

    # --- Land: strokes, warped and roughened -----------------------------------
    lw, lh = W // 4, H // 4                       # stroke fields at quarter size
    gy, gx = np.mgrid[0:lh, 0:lw].astype(np.float32)
    small_noise = lambda octaves, bx, by: np.asarray(Image.fromarray(fbm(rng, octaves, bx, by), mode="F").resize((lw, lh), Image.BILINEAR))
    warp_x = (small_noise(5, 8, 4) - 0.5) * lw * 0.09 + (small_noise(4, 24, 12) - 0.5) * lw * 0.025
    warp_y = (small_noise(5, 8, 4) - 0.5) * lh * 0.15 + (small_noise(4, 24, 12) - 0.5) * lh * 0.05
    px, py = gx + warp_x, gy + warp_y

    def stroke_field(points, radius):
        r = radius * lw
        f = np.zeros((lh, lw), np.float32)
        pts = [(u * lw, v * lh) for u, v in points]
        if len(pts) == 1:
            pts = pts * 2
        for (ax, ay), (bx, by) in zip(pts[:-1], pts[1:]):
            dx, dy = bx - ax, by - ay
            seg = dx * dx + dy * dy
            t = np.clip(((px - ax) * dx + (py - ay) * dy) / seg, 0, 1) if seg > 0 else np.zeros_like(px)
            d2 = (px - ax - t * dx) ** 2 + (py - ay - t * dy) ** 2
            f = np.maximum(f, np.exp(-d2 / (r * r)))
        return f

    small_fields = []
    for cont in CONTINENTS:
        f = np.zeros((lh, lw), np.float32)
        for pts, r in cont["strokes"]:
            f = np.maximum(f, stroke_field(pts, r))
        small_fields.append(f)
    sea = np.zeros((lh, lw), np.float32)
    for pts, r in SEAS:
        sea = np.maximum(sea, stroke_field(pts, r))
    up = lambda a: np.asarray(Image.fromarray(a, mode="F").resize((W, H), Image.BICUBIC))
    fields = [up(f) for f in small_fields]
    stack = np.stack(fields)
    blobs = stack.max(axis=0)
    continent_of = stack.argmax(axis=0)
    del stack, small_fields, gx, gy, px, py
    blobs = blobs - 1.3 * up(sea)
    detail = fbm(rng, 8, 20, 10, 0.66) - 0.5       # fractal coasts: bays, capes, islets
    elev = blobs * 1.0 + detail * 1.45
    edge = np.minimum.reduce([xs / W, 1 - xs / W, ys / H, 1 - ys / H])
    elev -= np.clip(1 - edge / 0.03, 0, 1) * 2.0
    land = elev > 0.40
    land_fraction = float(land.mean())

    # Mountains: ridged noise, strongest inland.
    inland = np.clip((blobs - 0.4) * 2.5, 0, 1)
    ridges = 1 - np.abs(fbm(rng, 6, 24, 12) * 2 - 1)
    chains = np.clip((fbm(rng, 3, 6, 3) - 0.48) * 4, 0, 1)
    relief = (elev - 0.40) * 0.5 + (ridges ** 3) * chains * inland * 0.8 + fbm(rng, 4, 96, 48) * 0.05
    height = np.where(land, 0.45 + 0.55 * np.clip(relief / max(float(relief[land].max()), 1e-6), 0, 1),
                      0.45 * np.clip(1 + (elev - 0.40) / (0.40 - float(elev.min())), 0, 1))
    height_img = (np.clip(height, 0, 1) * 255).astype(np.uint8)
    del relief, ridges, chains, detail, blobs, elev, inland, fields

    # --- Provinces: warped Voronoi within each continent ----------------------
    total_land = int(land.sum())
    seeds, seed_cont = [], []
    for c in range(len(CONTINENTS)):
        idx = np.argwhere(land & (continent_of == c))
        if len(idx) == 0:
            continue
        want = max(4, round(TARGET_PROVINCES * len(idx) / total_land))
        min_dist = np.sqrt(len(idx) / want) * 0.75
        placed = []
        for _ in range(30000):
            y, x = idx[rng.integers(len(idx))]
            if all((x - sx) ** 2 + (y - sy) ** 2 > min_dist ** 2 for sx, sy in placed):
                placed.append((x, y))
                if len(placed) >= want:
                    break
        seeds += placed
        seed_cont += [c] * len(placed)
    weights = rng.uniform(0, W * 0.012, len(seeds))
    wx = xs + (fbm(rng, 4, 32, 16) - 0.5) * 120
    wy = ys + (fbm(rng, 4, 32, 16) - 0.5) * 120
    best = np.full((H, W), np.inf, np.float32)
    owner = np.zeros((H, W), np.int32)
    for i, (sx, sy) in enumerate(seeds):
        d = np.sqrt((wx - sx) ** 2 + (wy - sy) ** 2) - weights[i]
        d[continent_of != seed_cont[i]] = np.inf
        closer = d < best
        best[closer] = d[closer]
        owner[closer] = i + 1
    owner[~land] = 0
    del best, wx, wy
    while True:
        labels, counts = np.unique(owner[owner > 0], return_counts=True)
        small = [(cnt, int(lab)) for lab, cnt in zip(labels, counts) if cnt < total_land * MIN_PROVINCE_SHARE]
        if not small:
            break
        _, n = min(small)
        nb = neighbours_of(owner, n)
        owner[owner == n] = max(nb, key=nb.get) if nb else 0
    remaining = sorted({int(v) for v in np.unique(owner) if v > 0}, key=lambda v: seeds[v - 1][0])
    assert len(remaining) <= 255
    ids = np.zeros((H, W), np.uint8)
    for new, old in enumerate(remaining, start=1):
        ids[owner == old] = new
    del owner
    # Specks of land too small to be a province become shallow sea.
    orphan = land & (ids == 0)
    height_img[orphan] = 110

    # --- Province data, peoples and names -------------------------------------
    used_names = set()
    regions = []
    for n in range(1, len(remaining) + 1):
        mask = ids == n
        lx, ly, depth = label_point(mask)
        cont = int(seed_cont[remaining[n - 1] - 1])
        u, v = lx / W, ly / H
        options = [p for p in PEOPLES if p["continent"] == cont] or PEOPLES
        jitter = rng.normal(0, 0.012)
        people = min(options, key=lambda p: (((p["at"][0] - u) ** 2 + (p["at"][1] - v) ** 2) ** 0.5 + jitter) / p["pull"])
        coastal = any((np.roll(np.roll(ids, dy, 0), dx, 1)[mask] == 0).any() for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)))
        regions.append({
            "index": n, "name": place_name(rng, cultures[people["culture"]], used_names), "people": people["id"],
            "continent": cont, "label": [round(u, 4), round(v, 4)], "label_radius": round(depth / W, 4),
            "area": round(int(mask.sum()) / total_land, 5), "neighbours": sorted(neighbours_of(ids, n)), "coastal": coastal,
        })
    used_peoples = {r["people"] for r in regions}
    peoples = [{k: p[k] for k in ("id", "name", "adjective", "culture")} for p in PEOPLES if p["id"] in used_peoples]
    anchors = {role: [r["index"] for r in regions if r["people"] in pids] for role, pids in ANCHORS.items()}
    continents = []
    for c, cont in enumerate(CONTINENTS):
        mask = land & (continent_of == c)
        py, px = np.nonzero(mask[::8, ::8])
        continents.append({"id": c, "name": cont["name"], "label": [round(float(px.mean() * 8) / W, 4), round(float(py.mean() * 8) / H, 4)],
                           "area": round(int(mask.sum()) / total_land, 4)})

    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(height_img, mode="L").save(OUT / "heightmap.png", optimize=True)
    Image.fromarray(ids, mode="L").save(OUT / "countries.png", optimize=True)
    (OUT / "map.json").write_text(json.dumps({
        "placeholder": False, "source": "tools/build_world_map.py", "seed": SEED, "width": W, "height": H,
        "land_fraction": round(land_fraction, 4), "continents": continents, "peoples": peoples, "anchors": anchors,
        "regions": regions,
    }, indent=1, ensure_ascii=False), encoding="utf-8")
    print(f"Wrote {len(regions)} provinces, {len(peoples)} peoples, {len(continents)} continents; "
          f"anchors: { {k: len(v) for k, v in anchors.items()} }")


if __name__ == "__main__":
    main()
