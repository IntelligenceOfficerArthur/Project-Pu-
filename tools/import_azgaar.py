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
At most 255 provinces (8-bit ID map): merge provinces in Azgaar if there are more.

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
CULTURES = ["anglo", "franco", "germanic", "slavic", "balkan", "sarric", "kwendan"]
ROLES = ["western_superpower", "eastern_superpower"]

# Azgaar name base -> our naming style.
NAME_BASE_STYLE = {
    "english": "anglo", "celtic": "anglo", "gaelic": "anglo",
    "french": "franco", "italian": "franco", "castillian": "franco", "spanish": "franco",
    "portuguese": "franco", "roman": "franco", "latin": "franco", "basque": "franco",
    "german": "germanic", "nordic": "germanic", "norse": "germanic", "finnic": "germanic", "dutch": "germanic",
    "ruthenian": "slavic", "russian": "slavic", "polish": "slavic", "czech": "slavic",
    "greek": "balkan", "hungarian": "balkan", "romanian": "balkan", "albanian": "balkan",
    "turkish": "sarric", "arabic": "sarric", "berber": "sarric", "iranian": "sarric",
    "persian": "sarric", "mesopotamian": "sarric", "mongolian": "sarric",
    "nigerian": "kwendan", "swahili": "kwendan", "bantu": "kwendan", "yoruba": "kwendan",
}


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
    small = region_mask[::LABEL_DOWNSAMPLE, ::LABEL_DOWNSAMPLE]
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
    return (float(px[k] + 0.5) * LABEL_DOWNSAMPLE, float(py[k] + 0.5) * LABEL_DOWNSAMPLE,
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

    data = json.loads(Path(args.export).read_text(encoding="utf-8"))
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

    used = sorted({p for p in prov if p})
    if not used:
        fail("the map has no land")
    if len(used) > 255:
        fail(f"{len(used)} provinces; the ID map holds at most 255. Merge provinces in Azgaar.")

    def centre(pid):
        pts = [cells[i]["p"] for i in range(n_cells) if prov[i] == pid]
        return sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)

    centres = {pid: centre(pid) for pid in used}
    used.sort(key=lambda pid: centres[pid][0])          # number them west to east
    number = {pid: n for n, pid in enumerate(used, start=1)}

    # --- Rasterise ------------------------------------------------------------
    scale = min(OUT_W / src_w, OUT_H / src_h)
    ox, oy = (OUT_W - src_w * scale) / 2, (OUT_H - src_h * scale) / 2
    ids_img = Image.new("L", (OUT_W, OUT_H), 0)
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
        if land[i]:
            draw_ids.polygon(poly, fill=number[prov[i]], outline=number[prov[i]])
    ids = np.array(ids_img, dtype=np.uint8)
    # Smooth the terraced cells into slopes, but keep the coastline exact.
    smooth = np.array(hgt_img.filter(ImageFilter.GaussianBlur(radius=max(2.0, 3.0 * scale))), dtype=np.int16)
    is_land = ids > 0
    heights = np.where(is_land, np.maximum(smooth, SEA_TOP + 1), np.minimum(smooth, SEA_TOP)).astype(np.uint8)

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

    # --- Peoples --------------------------------------------------------------
    world_peoples = world.get("peoples", {})
    world_provinces = world.get("provinces", {})

    def style_of(culture):
        base = culture.get("base")
        base_name = ""
        if isinstance(base, int) and 0 <= base < len(name_bases) and isinstance(name_bases[base], dict):
            base_name = str(name_bases[base].get("name", "")).lower()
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

    # --- Regions --------------------------------------------------------------
    total_land_px = int(is_land.sum())
    regions, seen_names = [], set()
    for pid in used:
        n = number[pid]
        mask = ids == n
        if not mask.any():
            # Too small to show at this size: give it the pixel nearest its centre.
            cx, cy = centres[pid]
            px, py = int(cx * scale + ox), int(cy * scale + oy)
            ids[min(max(py, 0), OUT_H - 1), min(max(px, 0), OUT_W - 1)] = n
            mask = ids == n
        members = [i for i in range(n_cells) if prov[i] == pid]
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
        coastal = any(not land[j] for i in members for j in neigh[i] if 0 <= j < n_cells)
        regions.append({
            "index": n, "name": name, "people": people_for(culture_index),
            "continent": comp_votes.most_common(1)[0][0],
            "label": [round(lx / OUT_W, 4), round(ly / OUT_H, 4)],
            "label_radius": round(depth / OUT_W, 4),
            "area": round(int(mask.sum()) / total_land_px, 5),
            "neighbours": sorted(neighbours_of(ids, n)),
            "coastal": coastal,
            "_states": Counter(int(cells[i].get("state", 0)) for i in members),
        })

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
    for r in regions:
        del r["_states"]

    continents = []
    for c in range(len(big)):
        mask = np.isin(ids, [r["index"] for r in regions if r["continent"] == c])
        py, px = np.nonzero(mask)
        continents.append({"id": c, "label": [round(float(px.mean()) / OUT_W, 4), round(float(py.mean()) / OUT_H, 4)],
                           "area": round(int(mask.sum()) / total_land_px, 4)})

    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    Image.fromarray(heights, mode="L").save(out / "heightmap.png", optimize=True)
    Image.fromarray(ids, mode="L").save(out / "countries.png", optimize=True)
    (out / "map.json").write_text(json.dumps({
        "placeholder": False, "source": "azgaar", "source_name": info.get("mapName", ""),
        "width": OUT_W, "height": OUT_H, "land_fraction": round(total_land_px / (OUT_W * OUT_H), 4),
        "continents": continents, "peoples": peoples, "anchors": anchors, "regions": regions,
    }, indent=1, ensure_ascii=False), encoding="utf-8")
    print(f"Wrote {len(regions)} provinces, {len(peoples)} peoples, {len(continents)} continents"
          f"{', anchors: ' + ', '.join(anchors) if anchors else ''} to {out}")


if __name__ == "__main__":
    main()
