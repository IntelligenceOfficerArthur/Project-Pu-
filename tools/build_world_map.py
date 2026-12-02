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

# Continents: soft blobs (centre x, centre y, radius x, radius y) as shares of the map.
CONTINENTS = [
    {"name": "the Occident", "blobs": [(0.17, 0.30, 0.10, 0.15), (0.10, 0.22, 0.05, 0.08), (0.24, 0.40, 0.07, 0.10),
                                       (0.20, 0.17, 0.06, 0.07), (0.30, 0.28, 0.04, 0.09)]},
    {"name": "the Great Plain", "blobs": [(0.66, 0.26, 0.20, 0.14), (0.52, 0.30, 0.09, 0.11), (0.80, 0.20, 0.10, 0.10),
                                          (0.86, 0.34, 0.07, 0.10), (0.60, 0.40, 0.08, 0.07), (0.45, 0.22, 0.05, 0.07)]},
    {"name": "the Middle Lands", "blobs": [(0.49, 0.62, 0.10, 0.12), (0.42, 0.57, 0.05, 0.07), (0.57, 0.70, 0.06, 0.09),
                                           (0.50, 0.52, 0.06, 0.05)]},
    {"name": "Kwenda", "blobs": [(0.21, 0.75, 0.08, 0.15), (0.15, 0.68, 0.05, 0.08), (0.27, 0.84, 0.05, 0.08),
                                 (0.25, 0.64, 0.04, 0.05)]},
    {"name": "the Eastern Isles", "blobs": [(0.80, 0.68, 0.07, 0.10), (0.89, 0.62, 0.04, 0.07), (0.73, 0.78, 0.05, 0.06),
                                            (0.86, 0.80, 0.04, 0.05)]},
]
# Small island chains: (x, y, radius, continent they belong to)
ISLANDS = [(0.03, 0.40, 0.012, 0), (0.33, 0.12, 0.010, 0), (0.37, 0.47, 0.012, 2), (0.65, 0.53, 0.012, 2),
           (0.95, 0.47, 0.010, 1), (0.92, 0.72, 0.012, 4), (0.33, 0.70, 0.010, 3), (0.68, 0.62, 0.010, 4)]

# Peoples: each has a homeland centre on its continent; a province belongs to the
# people whose centre is nearest (with some noise, so borders are irregular).
PEOPLES = [
    {"id": "albrians", "name": "the Albrians", "adjective": "Albrian", "culture": "anglo", "continent": 0, "at": (0.10, 0.26), "pull": 1.25},
    {"id": "calderians", "name": "the Calderians", "adjective": "Calderian", "culture": "anglo", "continent": 0, "at": (0.20, 0.15), "pull": 0.8},
    {"id": "valerians", "name": "the Valerians", "adjective": "Valerian", "culture": "franco", "continent": 0, "at": (0.21, 0.40), "pull": 1.0},
    {"id": "lusians", "name": "the Lusians", "adjective": "Lusian", "culture": "franco", "continent": 0, "at": (0.27, 0.47), "pull": 0.7},
    {"id": "hallanders", "name": "the Hallanders", "adjective": "Hallish", "culture": "germanic", "continent": 0, "at": (0.27, 0.27), "pull": 1.0},
    {"id": "norrlanders", "name": "the Norrlanders", "adjective": "Norrish", "culture": "germanic", "continent": 0, "at": (0.31, 0.19), "pull": 0.7},
    {"id": "rusovians", "name": "the Rusovians", "adjective": "Rusovian", "culture": "slavic", "continent": 1, "at": (0.78, 0.22), "pull": 1.4},
    {"id": "dravians", "name": "the Dravians", "adjective": "Dravian", "culture": "slavic", "continent": 1, "at": (0.53, 0.25), "pull": 1.0},
    {"id": "polinians", "name": "the Polinians", "adjective": "Polinian", "culture": "slavic", "continent": 1, "at": (0.62, 0.17), "pull": 0.9},
    {"id": "varnians", "name": "the Varnians", "adjective": "Varnian", "culture": "balkan", "continent": 1, "at": (0.57, 0.38), "pull": 0.9},
    {"id": "teutans", "name": "the Teutans", "adjective": "Teutan", "culture": "germanic", "continent": 1, "at": (0.45, 0.23), "pull": 0.8},
    {"id": "kazars", "name": "the Kazars", "adjective": "Kazar", "culture": "sarric", "continent": 1, "at": (0.80, 0.37), "pull": 1.0},
    {"id": "aquians", "name": "the Aquians", "adjective": "Aquian", "culture": "balkan", "continent": 2, "at": (0.48, 0.52), "pull": 0.9},
    {"id": "jazari", "name": "the Jazari", "adjective": "Jazari", "culture": "sarric", "continent": 2, "at": (0.47, 0.64), "pull": 1.2},
    {"id": "amaziri", "name": "the Amaziri", "adjective": "Amaziri", "culture": "sarric", "continent": 2, "at": (0.57, 0.73), "pull": 0.9},
    {"id": "kwe", "name": "the Kwe", "adjective": "Kwe", "culture": "kwendan", "continent": 3, "at": (0.16, 0.68), "pull": 1.0},
    {"id": "mbaru", "name": "the Mbaru", "adjective": "Mbaru", "culture": "kwendan", "continent": 3, "at": (0.22, 0.78), "pull": 1.1},
    {"id": "ndari", "name": "the Ndari", "adjective": "Ndari", "culture": "kwendan", "continent": 3, "at": (0.27, 0.87), "pull": 0.8},
    {"id": "sindari", "name": "the Sindari", "adjective": "Sindari", "culture": "sarric", "continent": 4, "at": (0.79, 0.63), "pull": 1.0},
    {"id": "malu", "name": "the Malu", "adjective": "Malu", "culture": "kwendan", "continent": 4, "at": (0.76, 0.77), "pull": 1.0},
    {"id": "ostrans", "name": "the Ostrans", "adjective": "Ostran", "culture": "franco", "continent": 4, "at": (0.89, 0.66), "pull": 0.7},
]
ANCHORS = {"western_superpower": "albrians", "eastern_superpower": "rusovians"}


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

    # --- Land ---------------------------------------------------------------
    fields = []
    for cont in CONTINENTS:
        f = np.zeros((H, W), np.float32)
        for (cx, cy, rx, ry) in cont["blobs"]:
            f = np.maximum(f, np.exp(-(((xs - cx * W) / (rx * W)) ** 2 + ((ys - cy * H) / (ry * H)) ** 2)))
        fields.append(f)
    for (ix, iy, r, c) in ISLANDS:
        fields[c] = np.maximum(fields[c], 0.85 * np.exp(-(((xs - ix * W) / (r * W)) ** 2 + ((ys - iy * H) / (r * W * 0.6)) ** 2)))
    stack = np.stack(fields)
    blobs = stack.max(axis=0)
    continent_of = stack.argmax(axis=0)
    del stack
    noise = fbm(rng, 5, 8, 4) - 0.5
    coast = fbm(rng, 6, 32, 16, 0.55) - 0.5
    elev = blobs * 0.9 + noise * 0.55 + coast * 0.3
    edge = np.minimum.reduce([xs / W, 1 - xs / W, ys / H, 1 - ys / H])
    elev -= np.clip(1 - edge / 0.05, 0, 1) * 2.0
    land = elev > 0.42
    land_fraction = float(land.mean())

    ridges = 1 - np.abs(fbm(rng, 6, 20, 10) * 2 - 1)
    mountains = np.clip((fbm(rng, 3, 8, 4) - 0.45) * 3, 0, 1)
    relief = (elev - 0.42) * 0.6 + (ridges ** 4) * mountains * 0.6 + fbm(rng, 4, 96, 48) * 0.04
    height = np.where(land, 0.45 + 0.55 * np.clip(relief / max(float(relief[land].max()), 1e-6), 0, 1),
                      0.45 * np.clip(1 + (elev - 0.42) / (0.42 - float(elev.min())), 0, 1))
    height_img = (np.clip(height, 0, 1) * 255).astype(np.uint8)
    del relief, ridges, mountains, noise, coast, blobs, elev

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
    anchors = {role: [r["index"] for r in regions if r["people"] == pid] for role, pid in ANCHORS.items()}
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
