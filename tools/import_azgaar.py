#!/usr/bin/env python3
"""Turns a map made in Azgaar's Fantasy Map Generator into the game's world map.

HYBRID WORLD: the map, its provinces and its peoples are made by hand (in Azgaar);
the 500-year history, the 1978 politics and all the people are still generated
each game.

In Azgaar:  Tools -> Export -> "Export to JSON" -> Full  (a *.json file)

    python3 tools/import_azgaar.py my_world.json [--world world.json] [--out assets/map]

Reads from the Azgaar export:
  pack.cells     each cell's polygon (vertex ids), height (h; 20+ is land),
                 neighbours (c), province, culture and state
  pack.vertices  vertex coordinates
  pack.provinces province names    pack.cultures  culture names and name bases
  pack.states    state names (only to find anchors)   nameBases  name base names

Writes (into --out, default assets/map/):
  heightmap.png  8-bit elevation: sea 0..115, land 116..255 (the renderer's convention)
  countries.png  8-bit province ID map: pixel = province number 1..N, 0 = sea
  map.json       provinces (name, people, continent, label, area, neighbours, coastal),
                 continents, peoples, anchors

PROVINCES are Azgaar's provinces. Land without a province joins the neighbouring
province it touches most; an island with no province at all becomes its own,
or joins the nearest province if it is tiny.
At most 1023 provinces (the ID map stores red + 256 x green).
Also writes terrain.png, painted from Azgaar's biomes (forest, desert, tundra...).

PEOPLES are Azgaar's cultures: each province belongs to the culture of most of its
cells. Their names and the naming style our generator uses for them come from the
optional --world file; without it, the culture's name is used and the style is
guessed from its Azgaar name base (English -> anglo, Ruthenian -> slavic, ...).

CONTINENTS: connected land masses holding at least 5% of all land; smaller islands
belong to the nearest continent.

The optional --world file (JSON), all keys optional:
{
  "peoples": {
    "<Azgaar culture name>": {"name": "the Aquians", "adjective": "Aquian", "culture": "franco"}
  },
  "provinces": {
    "<Azgaar province name>": {"name": "Proano", "people": "<Azgaar culture name>"}
  },
  "anchors": {
    "western_superpower": "<Azgaar state name>",
    "eastern_superpower": "<Azgaar state name>"
  }
}
Our cultures (naming styles): anglo, franco, germanic, slavic, balkan, sarric, kwendan.
An anchor's provinces start the history as one strong state that is never swallowed,
and become that superpower after the Second Great War.

Requires numpy and Pillow.
"""
import argparse
import json
import re
import sys
import time
from collections import Counter, deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT_W, OUT_H = 4096, 2048          # the renderer's plane is 2:1
LAND_HEIGHT = 20                   # Azgaar: h >= 20 is land
SEA_TOP = 115                      # heightmap value just below the coast
CONTINENT_SHARE = 0.05
MIN_ISLAND_SHARE = 0.004          # smaller islands without a province join the nearest one
LABEL_DOWNSAMPLE = 8
CULTURES = ["anglo", "franco", "germanic", "slavic", "balkan", "sarric", "kwendan", "sinic", "indic", "malay"]
ROLES = ["western_superpower", "eastern_superpower"]

# Azgaar name base -> our naming style.
NAME_BASE_STYLE = {
    "english": "anglo", "celtic": "anglo", "gaelic": "anglo", "welsh": "anglo", "scottish": "anglo", "irish": "anglo",
    "french": "franco", "italian": "franco", "castillian": "franco", "spanish": "franco",
    "portuguese": "franco", "roman": "franco", "latin": "franco", "basque": "franco",
    "german": "germanic", "nordic": "germanic", "norse": "germanic", "finnic": "germanic", "dutch": "germanic",
    "ruthenian": "slavic", "russian": "slavic", "polish": "slavic", "czech": "slavic", "serbian": "slavic",
    "ukrainian": "slavic", "slovak": "slavic", "croatian": "slavic", "bulgarian": "balkan", "lithuanian": "balkan",
    "greek": "balkan", "hungarian": "balkan", "romanian": "balkan", "albanian": "balkan",
    "turkish": "sarric", "arabic": "sarric", "berber": "sarric", "iranian": "sarric",
    "persian": "sarric", "mesopotamian": "sarric", "hebrew": "sarric", "egyptian": "sarric",
    "nigerian": "kwendan", "swahili": "kwendan", "bantu": "kwendan", "yoruba": "kwendan", "zulu": "kwendan",
    "ethiopian": "kwendan", "akan": "kwendan",
    "chinese": "sinic", "cantonese": "sinic", "japanese": "sinic", "korean": "sinic", "vietnamese": "sinic",
    "mongolian": "sinic", "tibetan": "sinic", "thai": "malay",
    "karnataka": "indic", "hindi": "indic", "sanskrit": "indic", "bengali": "indic", "tamil": "indic",
    "hawaiian": "malay", "malay": "malay", "indonesian": "malay", "filipino": "malay", "polynesian": "malay",
    "maori": "malay", "inuit": "germanic", "quechua": "franco", "nahuatl": "franco", "aztec": "franco", "maya": "franco",
}


# Azgaar biome name -> our terrain colour (0..1 RGB).
BIOME_COLOURS = {
    "marine": (0.12, 0.25, 0.40), "hot desert": (0.86, 0.76, 0.52), "cold desert": (0.66, 0.64, 0.50),
    "savanna": (0.68, 0.64, 0.36), "grassland": (0.52, 0.60, 0.31), "tropical seasonal forest": (0.30, 0.47, 0.20),
    "temperate deciduous forest": (0.27, 0.44, 0.22), "tropical rainforest": (0.13, 0.33, 0.13),
    "temperate rainforest": (0.18, 0.37, 0.22), "taiga": (0.22, 0.34, 0.25), "tundra": (0.58, 0.58, 0.48),
    "glacier": (0.93, 0.94, 0.97), "wetland": (0.32, 0.45, 0.33),
}


def terrain_texture(biome_ids, heights, land, biomes, out):
    """A painted terrain texture at half size: biome colours, rock and snow on
    high ground, deep and shallow sea, a little grain."""
    rng = np.random.default_rng(7)
    names = {int(b.get("i", k)): str(b.get("name", "")).lower() for k, b in enumerate(biomes) if isinstance(b, dict)}
    lut = np.zeros((256, 3), np.float32)
    for i, name in names.items():
        lut[i % 256] = BIOME_COLOURS.get(name, (0.5, 0.55, 0.35))
    col = lut[biome_ids.astype(np.int32) % 256]
    # Soften the cell edges between biomes.
    col = np.stack([np.asarray(Image.fromarray((col[..., k] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3)),
                               dtype=np.float32) / 255.0 for k in range(3)], -1)
    e = np.clip((heights.astype(np.float32) - SEA_TOP) / (255 - SEA_TOP), 0, 1)
    rock = np.clip((e - 0.45) * 3.0, 0, 1)[..., None]
    snow = np.clip((e - 0.72) * 5.0, 0, 1)[..., None]
    col = col * (1 - rock) + np.array([0.48, 0.43, 0.38]) * rock
    col = col * (1 - snow) + np.array([0.95, 0.95, 0.97]) * snow
    depth = np.clip(heights.astype(np.float32) / SEA_TOP, 0, 1)[..., None]
    sea = np.array([0.07, 0.15, 0.27]) * (1 - depth) + np.array([0.20, 0.38, 0.52]) * depth
    col = np.where(land[..., None], col, sea)
    col *= 1 + (rng.random(col.shape[:2]).astype(np.float32)[..., None] - 0.5) * 0.06
    img = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8), mode="RGB")
    img.resize((img.width // 2, img.height // 2), Image.LANCZOS).save(out / "terrain.png", optimize=True)


def fail(message):
    print("import_azgaar: " + message, file=sys.stderr)
    sys.exit(1)


def slug(text):
    s = re.sub(r"[^a-z0-9]+", "_", text.lower()).strip("_")
    return s or "people"


def plural(adjective):
    if adjective.endswith(("ish", "ese", "i", "s", "x", "z")):
        return adjective
    if adjective.endswith("y") and adjective[-2:-1] not in "aeiou":
        return adjective[:-1] + "ies"
    return adjective + "s"


def erode(mask):
    m = mask.copy()
    m[1:, :] &= mask[:-1, :]
    m[:-1, :] &= mask[1:, :]
    m[:, 1:] &= mask[:, :-1]
    m[:, :-1] &= mask[:, 1:]
    return m


def label_point(region_mask):
    """The point deepest inside the region, and its depth in pixels."""
    # A border of empty pixels, so erosion wears the region away from every side.
    small = np.pad(region_mask[::LABEL_DOWNSAMPLE, ::LABEL_DOWNSAMPLE], 1)
    if not small.any():
        py, px = np.nonzero(region_mask)
        return float(px.mean()), float(py.mean()), LABEL_DOWNSAMPLE
    depth, current = 0, small
    while True:
        nxt = erode(current)
        if not nxt.any():
            break
        current, depth = nxt, depth + 1
    py, px = np.nonzero(current)
    cx, cy = px.mean(), py.mean()
    k = np.argmin((px - cx) ** 2 + (py - cy) ** 2)
    return (float(px[k] - 0.5) * LABEL_DOWNSAMPLE, float(py[k] - 0.5) * LABEL_DOWNSAMPLE,
            (depth + 1) * LABEL_DOWNSAMPLE)


def neighbours_of(ids, n):
    mask = ids == n
    found = set()
    for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
        found.update(int(v) for v in np.unique(np.roll(np.roll(ids, dy, 0), dx, 1)[mask]))
    found.discard(0)
    found.discard(n)
    return found


def by_index(items):
    """Azgaar lists are indexed by i; entry 0 is a placeholder and removed ones stay."""
    out = {}
    for item in items or []:
        if isinstance(item, dict) and "i" in item and not item.get("removed"):
            out[int(item["i"])] = item
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("export", help="Azgaar full JSON export")
    ap.add_argument("--world", help="hand-written names, peoples and anchors (JSON)")
    ap.add_argument("--out", default=str(ROOT / "assets" / "map"), help="output folder")
    args = ap.parse_args()

    started = time.time()

    def step(what):
        print(f"  {time.time() - started:6.1f}s  {what}", file=sys.stderr, flush=True)

    data = json.loads(Path(args.export).read_text(encoding="utf-8"))
    step("export read")
    world = json.loads(Path(args.world).read_text(encoding="utf-8")) if args.world else {}
    pack = data.get("pack")
    if not isinstance(pack, dict) or "cells" not in pack or "vertices" not in pack:
        fail("this is not a FULL JSON export (pack.cells and pack.vertices are missing). "
             "In Azgaar use Tools -> Export -> Export to JSON -> Full.")
    info = data.get("info", {})
    src_w, src_h = float(info.get("width", 0)), float(info.get("height", 0))
    cells = pack["cells"]
    vertices = [v["p"] for v in pack["vertices"]]
    if src_w <= 0 or src_h <= 0:
        xs = [p[0] for p in vertices]
        ys = [p[1] for p in vertices]
        src_w, src_h = max(xs), max(ys)

    n_cells = len(cells)
    height = [int(c.get("h", 0)) for c in cells]
    land = [h >= LAND_HEIGHT for h in height]
    neigh = [list(c.get("c", [])) for c in cells]
    provinces_az = by_index(pack.get("provinces"))
    cultures_az = by_index(pack.get("cultures"))
    states_az = by_index(pack.get("states"))
    name_bases = data.get("nameBases") or []

    step("cells read")
    # --- Provinces per cell ---------------------------------------------------
    prov = [int(c.get("province", 0)) if land[i] else 0 for i, c in enumerate(cells)]
    prov = [p if p in provinces_az else 0 for p in prov]
    queue = deque(i for i in range(n_cells) if prov[i])
    while queue:                      # land without a province joins its neighbour
        i = queue.popleft()
        for j in neigh[i]:
            if 0 <= j < n_cells and land[j] and not prov[j]:
                prov[j] = prov[i]
                queue.append(j)
    # Islands with no province at all: a big one becomes its own province, an
    # islet joins the nearest province.
    next_id = max(list(provinces_az) + [0]) + 1
    extra_names = {}
    land_cells = sum(land)
    has_prov = [i for i in range(n_cells) if prov[i]]
    for i in range(n_cells):
        if land[i] and not prov[i]:
            island, queue = [i], deque([i])
            prov[i] = -1
            while queue:
                a = queue.popleft()
                for j in neigh[a]:
                    if 0 <= j < n_cells and land[j] and not prov[j]:
                        prov[j] = -1
                        island.append(j)
                        queue.append(j)
            if len(island) >= MIN_ISLAND_SHARE * land_cells or not has_prov:
                pid, next_id = next_id, next_id + 1
                extra_names[pid] = f"Isle {len(extra_names) + 1}"
            else:
                x, y = cells[i]["p"]
                near = min(has_prov[::max(1, len(has_prov) // 4000)],
                           key=lambda k: (cells[k]["p"][0] - x) ** 2 + (cells[k]["p"][1] - y) ** 2)
                pid = prov[near]
            for a in island:
                prov[a] = pid

    step("provinces filled")
    used = sorted({p for p in prov if p})
    if not used:
        fail("the map has no land")
    if len(used) > 1023:
        fail(f"{len(used)} provinces; the ID map holds at most 1023. Merge provinces in Azgaar.")

    def centre(pid):
        pts = [cells[i]["p"] for i in range(n_cells) if prov[i] == pid]
        return sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)

    centres = {pid: centre(pid) for pid in used}
    used.sort(key=lambda pid: centres[pid][0])          # number them west to east
    number = {pid: n for n, pid in enumerate(used, start=1)}

    step("centres")
    # --- Rasterise ------------------------------------------------------------
    scale = min(OUT_W / src_w, OUT_H / src_h)
    ox, oy = (OUT_W - src_w * scale) / 2, (OUT_H - src_h * scale) / 2
    ids_img = Image.new("I", (OUT_W, OUT_H), 0)
    biome_img = Image.new("L", (OUT_W, OUT_H), 0)
    draw_b = ImageDraw.Draw(biome_img)
    biome = [int(c.get("biome", 0)) for c in cells]
    hgt_img = Image.new("L", (OUT_W, OUT_H), 40)
    draw_ids, draw_h = ImageDraw.Draw(ids_img), ImageDraw.Draw(hgt_img)
    for i, c in enumerate(cells):
        poly = [(vertices[v][0] * scale + ox, vertices[v][1] * scale + oy)
                for v in c.get("v", []) if 0 <= v < len(vertices)]
        if len(poly) < 3:
            continue
        h = height[i]
        hv = SEA_TOP + 1 + round((h - LAND_HEIGHT) / 80 * (254 - SEA_TOP)) if land[i] else round(h / LAND_HEIGHT * SEA_TOP)
        draw_h.polygon(poly, fill=int(min(max(hv, 0), 255)), outline=int(min(max(hv, 0), 255)))
        draw_b.polygon(poly, fill=biome[i] if land[i] else 0, outline=biome[i] if land[i] else 0)
        if land[i]:
            draw_ids.polygon(poly, fill=number[prov[i]], outline=number[prov[i]])
    ids = np.array(ids_img, dtype=np.int32)
    # Smooth the terraced cells into slopes, but keep the coastline exact.
    smooth = np.array(hgt_img.filter(ImageFilter.GaussianBlur(radius=max(2.0, 3.0 * scale))), dtype=np.int16)
    is_land = ids > 0
    # The sea floor from the distance to the coast (Azgaar's sea cells would show
    # as facets): a shallow shelf along every shore, deep water far out.
    land_l = Image.fromarray((is_land * 255).astype(np.uint8))
    near = np.asarray(land_l.filter(ImageFilter.GaussianBlur(10)), dtype=np.float32) / 255.0
    far = np.asarray(land_l.filter(ImageFilter.GaussianBlur(45)), dtype=np.float32) / 255.0
    shelf = np.clip(np.sqrt(np.clip(near * 2.2, 0, 1)) * 0.65 + np.clip(far * 2.5, 0, 1) * 0.35, 0, 1)
    sea_floor = (6 + shelf * (SEA_TOP - 6)).astype(np.int16)
    heights = np.where(is_land, np.maximum(smooth, SEA_TOP + 1), np.minimum(sea_floor, SEA_TOP)).astype(np.uint8)

    step("rasterised")
    # --- Continents -----------------------------------------------------------
    comp = [-1] * n_cells
    comps = []
    for i in range(n_cells):
        if land[i] and comp[i] < 0:
            k = len(comps)
            comp[i], members = k, [i]
            queue.append(i)
            while queue:
                a = queue.popleft()
                for j in neigh[a]:
                    if 0 <= j < n_cells and land[j] and comp[j] < 0:
                        comp[j] = k
                        members.append(j)
                        queue.append(j)
            comps.append(members)
    total_land_cells = sum(len(m) for m in comps)
    big = [k for k, m in enumerate(comps) if len(m) >= CONTINENT_SHARE * total_land_cells]
    if not big:
        big = [max(range(len(comps)), key=lambda k: len(comps[k]))]
    big.sort(key=lambda k: -len(comps[k]))

    def comp_centre(k):
        pts = [cells[i]["p"] for i in comps[k]]
        return sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)

    big_centres = {k: comp_centre(k) for k in big}
    continent_of_comp = {}
    for k in range(len(comps)):
        if k in big_centres:
            continent_of_comp[k] = big.index(k)
        else:
            cx, cy = comp_centre(k)
            nearest = min(big, key=lambda b: (big_centres[b][0] - cx) ** 2 + (big_centres[b][1] - cy) ** 2)
            continent_of_comp[k] = big.index(nearest)

    step("continents")
    # --- Peoples --------------------------------------------------------------
    world_peoples = world.get("peoples", {})
    world_provinces = world.get("provinces", {})

    def style_of(culture):
        base = culture.get("base")
        base_name = ""
        if isinstance(base, int) and 0 <= base < len(name_bases) and isinstance(name_bases[base], dict):
            base_name = str(name_bases[base].get("name", "")).lower()
        elif isinstance(base, str):   # newer Azgaar names the base directly
            base_name = base.lower()
        for key, style in NAME_BASE_STYLE.items():
            if key in base_name:
                return style
        return CULTURES[(int(culture.get("i", 0)) * 3) % len(CULTURES)]

    people_of_culture = {}
    peoples = []

    def people_for(culture_index):
        if culture_index in people_of_culture:
            return people_of_culture[culture_index]
        culture = cultures_az.get(culture_index, {"i": culture_index, "name": f"People {culture_index}"})
        az_name = str(culture.get("name", f"People {culture_index}"))
        given = world_peoples.get(az_name, {})
        adjective = str(given.get("adjective", az_name))
        entry = {
            "id": slug(given.get("id", az_name)),
            "name": str(given.get("name", "the " + plural(adjective))),
            "adjective": adjective,
            "culture": str(given.get("culture", style_of(culture))),
        }
        if entry["culture"] not in CULTURES:
            fail(f"people '{az_name}': unknown culture '{entry['culture']}' (use one of {', '.join(CULTURES)})")
        while any(p["id"] == entry["id"] for p in peoples):
            entry["id"] += "_x"
        peoples.append(entry)
        people_of_culture[culture_index] = entry["id"]
        return entry["id"]

    culture_name_to_index = {str(c.get("name")): i for i, c in cultures_az.items()}

    step("peoples ready")
    # --- Regions --------------------------------------------------------------
    total_land_px = int(is_land.sum())
    regions, seen_names = [], set()
    # Provinces too small to show at this size get the pixel nearest their centre.
    present = set(int(v) for v in np.unique(ids))
    for pid in used:
        if number[pid] not in present:
            cx, cy = centres[pid]
            ids[min(max(int(cy * scale + oy), 0), OUT_H - 1), min(max(int(cx * scale + ox), 0), OUT_W - 1)] = number[pid]
    # Neighbours, all at once: pairs of different provinces side by side.
    pairs = set()
    for a, b in ((ids[:, :-1], ids[:, 1:]), (ids[:-1, :], ids[1:, :])):
        diff = (a != b) & (a > 0) & (b > 0)
        codes = np.unique(a[diff].astype(np.int64) * 4096 + b[diff])
        for code in codes:
            x, y = int(code // 4096), int(code % 4096)
            pairs.add((x, y))
            pairs.add((y, x))
    neighbours_all = {}
    for x, y in pairs:
        neighbours_all.setdefault(x, set()).add(y)
    members_of = {}
    for i in range(n_cells):
        if prov[i]:
            members_of.setdefault(prov[i], []).append(i)
    boxes = {}
    ys_all, xs_all = np.nonzero(ids)
    vals = ids[ys_all, xs_all]
    order = np.argsort(vals, kind="stable")
    vals, ys_all, xs_all = vals[order], ys_all[order], xs_all[order]
    starts = np.searchsorted(vals, np.arange(len(used) + 2))
    for pid in used:
        n = number[pid]
        r0, r1 = starts[n], starts[n + 1]
        rows, cols_ = ys_all[r0:r1], xs_all[r0:r1]
        y0, y1, x0, x1 = rows.min(), rows.max() + 1, cols_.min(), cols_.max() + 1
        boxes[pid] = (y0, y1, x0, x1, len(rows))
    for pid in used:
        n = number[pid]
        y0, y1, x0, x1, pixels = boxes[pid]
        mask = ids[y0:y1, x0:x1] == n
        members = members_of.get(pid, [])
        az_name = str(provinces_az.get(pid, {}).get("name", extra_names.get(pid, f"Province {n}")))
        override = world_provinces.get(az_name, {})
        cultures = Counter(int(cells[i].get("culture", 0)) for i in members)
        cultures.pop(0, None)                                  # 0 = wildlands
        culture_index = cultures.most_common(1)[0][0] if cultures else 0
        if "people" in override:
            if override["people"] not in culture_name_to_index:
                fail(f"province '{az_name}': unknown people (Azgaar culture) '{override['people']}'")
            culture_index = culture_name_to_index[override["people"]]
        name = str(override.get("name", az_name))
        while name in seen_names:
            name += " II"
        seen_names.add(name)
        comp_votes = Counter(continent_of_comp[comp[i]] for i in members)
        lx, ly, depth = label_point(mask)
        lx += x0
        ly += y0
        coastal = any(not land[j] for i in members for j in neigh[i] if 0 <= j < n_cells)
        regions.append({
            "index": n, "name": name, "people": people_for(culture_index),
            "continent": comp_votes.most_common(1)[0][0],
            "label": [round(lx / OUT_W, 4), round(ly / OUT_H, 4)],
            "label_radius": round(depth / OUT_W, 4),
            "area": round(pixels / total_land_px, 6),
            "neighbours": sorted(neighbours_all.get(n, set())),
            "coastal": coastal,
            "_states": Counter(int(cells[i].get("state", 0)) for i in members),
        })

    step("regions")
    # --- Anchors --------------------------------------------------------------
    anchors = {}
    state_name_to_index = {str(s.get("name")): i for i, s in states_az.items()}
    for role, state_name in world.get("anchors", {}).items():
        if role not in ROLES:
            fail(f"unknown anchor '{role}' (use {', '.join(ROLES)})")
        if state_name not in state_name_to_index:
            fail(f"anchor {role}: no Azgaar state called '{state_name}'")
        si = state_name_to_index[state_name]
        anchors[role] = [r["index"] for r in regions if r["_states"].most_common(1)[0][0] == si]
        if not anchors[role]:
            fail(f"anchor {role}: state '{state_name}' holds no province")
    if not anchors:
        # No anchors named: the two biggest states farthest apart become the
        # superpowers' heartlands (the western one the Western superpower).
        by_state = {}
        for r in regions:
            si = r["_states"].most_common(1)[0][0]
            if si:
                by_state.setdefault(si, []).append(r)
        big_states = sorted(by_state.values(), key=len, reverse=True)[:5]
        if len(big_states) >= 2:
            cx = lambda rs: sum(r["label"][0] for r in rs) / len(rs)
            a, b = max(((x, y) for i, x in enumerate(big_states) for y in big_states[i + 1:]),
                       key=lambda pair: abs(cx(pair[0]) - cx(pair[1])) * min(len(pair[0]), len(pair[1])))
            west, east = (a, b) if cx(a) <= cx(b) else (b, a)
            anchors = {"western_superpower": [r["index"] for r in west], "eastern_superpower": [r["index"] for r in east]}
    for r in regions:
        del r["_states"]

    continents = []
    for c in range(len(big)):
        mask = np.isin(ids, [r["index"] for r in regions if r["continent"] == c])
        py, px = np.nonzero(mask)
        continents.append({"id": c, "label": [round(float(px.mean()) / OUT_W, 4), round(float(py.mean()) / OUT_H, 4)],
                           "area": round(int(mask.sum()) / total_land_px, 4)})

    step("anchors and continents")
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    Image.fromarray(heights, mode="L").save(out / "heightmap.png", optimize=True)
    ids_rgb = np.zeros((OUT_H, OUT_W, 3), np.uint8)
    ids_rgb[..., 0] = ids % 256
    ids_rgb[..., 1] = ids // 256
    Image.fromarray(ids_rgb, mode="RGB").save(out / "countries.png", optimize=True)
    terrain_texture(np.array(biome_img), heights, ids > 0, pack.get("biomes", []), out)
    (out / "map.json").write_text(json.dumps({
        "placeholder": False, "source": "azgaar", "source_name": info.get("mapName", ""),
        "width": OUT_W, "height": OUT_H, "land_fraction": round(total_land_px / (OUT_W * OUT_H), 4),
        "continents": continents, "peoples": peoples, "anchors": anchors, "regions": regions,
    }, indent=1, ensure_ascii=False), encoding="utf-8")
    print(f"Wrote {len(regions)} provinces, {len(peoples)} peoples, {len(continents)} continents"
          f"{', anchors: ' + ', '.join(anchors) if anchors else ''} to {out}")


if __name__ == "__main__":
    main()
