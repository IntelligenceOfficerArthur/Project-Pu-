#!/usr/bin/env python3
"""Builds the game's world map from the real Earth (Natural Earth, public domain).

The geography is real: coastlines, lakes, mountain ranges. Each real country is
split into provinces (more for larger countries), named after its largest real
city. Peoples are placed where real cultures live, under invented names (the
generated history includes wars, repression and massacres, which must not be
pinned on real peoples). Countries, borders and history in the game are still
generated each run on top of this map.

Downloads Natural Earth GeoJSON into tools/.cache on first run (from GitHub).
Writes assets/map/heightmap.png, countries.png (province number = red + 256 x
green) and map.json. Requires numpy and Pillow:

    python3 tools/build_earth_map.py
"""
import json
import math
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "map"
CACHE = Path(__file__).resolve().parent / ".cache"
NE = "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/"
W, H = 4096, 2048
LAT_TOP, LAT_BOTTOM = 84.0, -56.0          # Antarctica and the far Arctic are left out
TARGET_PROVINCES = 430
MAX_PER_COUNTRY = 36
MIN_COUNTRY_PIXELS = 40                    # smaller island states become sea
SEED = 1949

# Peoples: (id, name, adjective, culture, [ISO A3 countries]). Invented names,
# placed where real cultures live.
PEOPLES = [
    ("albrians", "the Albrians", "Albrian", "anglo", ["GBR"]),
    ("iernians", "the Iernians", "Iernian", "anglo", ["IRL"]),
    ("columbians", "the Columbians", "Columbian", "anglo", ["USA"]),
    ("borealians", "the Borealians", "Borealian", "anglo", ["CAN"]),
    ("australs", "the Australs", "Austral", "anglo", ["AUS", "NZL"]),
    ("gallians", "the Gallians", "Gallian", "franco", ["FRA", "BEL", "LUX", "MCO", "AND"]),
    ("hesperians", "the Hesperians", "Hesperian", "franco", ["ESP"]),
    ("lusians", "the Lusians", "Lusian", "franco", ["PRT"]),
    ("latians", "the Latians", "Latian", "franco", ["ITA", "SMR", "VAT", "MLT"]),
    ("tolans", "the Tolans", "Tolan", "franco", ["MEX", "GTM", "BLZ", "HND", "SLV", "NIC", "CRI", "PAN"]),
    ("antillans", "the Antillans", "Antillan", "franco", ["CUB", "DOM", "HTI", "JAM", "PRI", "BHS", "TTO"]),
    ("verdanians", "the Verdanians", "Verdanian", "franco", ["BRA"]),
    ("platinans", "the Platinans", "Platinan", "franco", ["ARG", "URY", "PRY"]),
    ("cordillerans", "the Cordillerans", "Cordilleran", "franco", ["CHL", "PER", "BOL", "ECU", "COL", "VEN", "GUY", "SUR"]),
    ("teutans", "the Teutans", "Teutan", "germanic", ["DEU", "AUT", "CHE", "LIE"]),
    ("batavians", "the Batavians", "Batavian", "germanic", ["NLD"]),
    ("norrlanders", "the Norrlanders", "Norrish", "germanic", ["NOR", "SWE", "DNK", "ISL", "GRL", "FIN"]),
    ("rusovians", "the Rusovians", "Rusovian", "slavic", ["RUS"]),
    ("polinians", "the Polinians", "Polinian", "slavic", ["POL"]),
    ("dnieperans", "the Dnieperans", "Dnieperan", "slavic", ["UKR", "BLR"]),
    ("moravians", "the Moravians", "Moravian", "slavic", ["CZE", "SVK"]),
    ("dravians", "the Dravians", "Dravian", "slavic", ["SRB", "HRV", "BIH", "SVN", "MNE", "MKD", "XKX", "KOS"]),
    ("ambrians", "the Ambrians", "Ambrian", "balkan", ["LTU", "LVA", "EST"]),
    ("pannonians", "the Pannonians", "Pannonian", "balkan", ["HUN"]),
    ("danubians", "the Danubians", "Danubian", "balkan", ["ROU", "MDA"]),
    ("varnians", "the Varnians", "Varnian", "balkan", ["BGR"]),
    ("aquians", "the Aquians", "Aquian", "balkan", ["GRC", "CYP", "ALB"]),
    ("seljans", "the Seljans", "Seljan", "sarric", ["TUR"]),
    ("kartvelans", "the Kartvelans", "Kartvelan", "balkan", ["GEO", "ARM"]),
    ("kazars", "the Kazars", "Kazar", "sarric", ["KAZ", "UZB", "TKM", "KGZ", "TJK", "AZE"]),
    ("zagrosi", "the Zagrosi", "Zagrosi", "sarric", ["IRN", "AFG"]),
    ("jazari", "the Jazari", "Jazari", "sarric", ["SAU", "YEM", "OMN", "ARE", "QAT", "KWT", "BHR", "JOR", "IRQ", "SYR", "LBN", "ISR", "PSE"]),
    ("kemetians", "the Kemetians", "Kemetian", "sarric", ["EGY", "SDN", "SSD"]),
    ("amaziri", "the Amaziri", "Amaziri", "sarric", ["MAR", "DZA", "TUN", "LBY", "ESH", "MRT"]),
    ("sahelians", "the Sahelians", "Sahelian", "kwendan", ["MLI", "NER", "TCD", "BFA"]),
    ("kwe", "the Kwe", "Kwe", "kwendan", ["NGA", "GHA", "CIV", "SEN", "GIN", "SLE", "LBR", "TGO", "BEN", "GMB", "GNB", "CPV"]),
    ("mbaru", "the Mbaru", "Mbaru", "kwendan", ["COD", "COG", "CAF", "CMR", "GAB", "GNQ", "AGO", "STP"]),
    ("azanians", "the Azanians", "Azanian", "kwendan", ["KEN", "TZA", "UGA", "RWA", "BDI", "MOZ", "MWI", "ZMB"]),
    ("aksumites", "the Aksumites", "Aksumite", "kwendan", ["ETH", "ERI", "SOM", "DJI", "SOL"]),
    ("ndari", "the Ndari", "Ndari", "kwendan", ["ZAF", "ZWE", "BWA", "NAM", "LSO", "SWZ"]),
    ("merinans", "the Merinans", "Merinan", "malay", ["MDG", "COM", "MUS"]),
    ("sindari", "the Sindari", "Sindari", "indic", ["PAK"]),
    ("gangetans", "the Gangetans", "Gangetan", "indic", ["IND", "NPL", "BTN", "BGD"]),
    ("taprobanians", "the Taprobanians", "Taprobanian", "indic", ["LKA", "MDV"]),
    ("celestians", "the Celestians", "Celestian", "sinic", ["CHN", "TWN", "HKG", "MAC"]),
    ("khalkhans", "the Khalkhans", "Khalkhan", "sinic", ["MNG"]),
    ("choseni", "the Choseni", "Choseni", "sinic", ["KOR", "PRK"]),
    ("yamatans", "the Yamatans", "Yamatan", "sinic", ["JPN"]),
    ("mekongese", "the Mekongese", "Mekongese", "sinic", ["VNM", "LAO", "KHM"]),
    ("irrawadians", "the Irrawadians", "Irrawadian", "malay", ["MMR", "THA"]),
    ("nusantarans", "the Nusantarans", "Nusantaran", "malay", ["IDN", "MYS", "BRN", "SGP", "TLS"]),
    ("luzonians", "the Luzonians", "Luzonian", "malay", ["PHL"]),
    ("kerewans", "the Kerewans", "Kerewan", "malay", ["PNG", "SLB", "FJI", "VUT", "NCL"]),
]
# Where real cultures cross borders inside one country: (people, culture-of-override,
# country, lon_min, lon_max, lat_min, lat_max).
REGION_OVERRIDES = [
    ("laurentians", "the Laurentians", "Laurentian", "franco", "CAN", -80, -57, 44, 63),
    ("tibetans", "the Tsangpans", "Tsangpan", "sinic", "CHN", 78, 100, 27, 37),
    ("uyghurs", "the Tarimi", "Tarimi", "sarric", "CHN", 73, 96, 35, 50),
    ("kurds", "the Zagrosi", "Zagrosi", "sarric", "IRQ", 42, 46.5, 34.5, 38),
    ("tatar", "the Kazars", "Kazar", "sarric", "RUS", 45, 60, 50, 56),
    ("siberians", "the Taimyrans", "Taimyran", "sinic", "RUS", 100, 180, 60, 78),
    ("catalans", "the Catalans", "Catalan", "franco", "ESP", 0, 3.5, 40.5, 43),
    ("scots", "the Calderians", "Calderian", "anglo", "GBR", -8, -1.5, 55.2, 60),
]
ANCHORS = {"western_superpower": ["columbians"], "eastern_superpower": ["rusovians"]}
CONTINENT_NAMES = ["Europe", "Asia", "Africa", "North America", "South America", "Oceania"]
CONTINENT_OF = {"Europe": 0, "Asia": 1, "Africa": 2, "North America": 3, "South America": 4, "Oceania": 5,
                "Seven seas (open ocean)": 5}


def fetch(name):
    CACHE.mkdir(exist_ok=True)
    path = CACHE / (name + ".geojson")
    if not path.exists():
        print("downloading", name)
        urllib.request.urlretrieve(NE + name + ".geojson", path)
    return json.loads(path.read_text(encoding="utf-8"))


def to_px(lon, lat):
    return ((lon + 180.0) / 360.0 * W, (LAT_TOP - lat) / (LAT_TOP - LAT_BOTTOM) * H)


def polygons(geometry):
    if geometry is None:
        return []
    if geometry["type"] == "Polygon":
        return [geometry["coordinates"]]
    if geometry["type"] == "MultiPolygon":
        return geometry["coordinates"]
    return []


def draw_geometry(draw, geometry, fill):
    for poly in polygons(geometry):
        outer = [to_px(x, y) for x, y in poly[0]]
        if len(outer) >= 3:
            draw.polygon(outer, fill=fill)
        for hole in poly[1:]:
            pts = [to_px(x, y) for x, y in hole]
            if len(pts) >= 3:
                draw.polygon(pts, fill=0)


def fbm(rng, octaves, bx, by, persistence=0.5):
    total = np.zeros((H, W), np.float32)
    amp = norm = 0.0
    amp = 1.0
    for o in range(octaves):
        grid = rng.random((by * 2 ** o + 1, bx * 2 ** o + 1)).astype(np.float32)
        total += np.asarray(Image.fromarray(grid, mode="F").resize((W, H), Image.BICUBIC)) * amp
        norm += amp
        amp *= persistence
    return total / norm


def erode(m):
    r = m.copy()
    r[1:, :] &= m[:-1, :]
    r[:-1, :] &= m[1:, :]
    r[:, 1:] &= m[:, :-1]
    r[:, :-1] &= m[:, 1:]
    return r


def label_point(mask):
    depth, current = 0, mask
    while True:
        nxt = erode(current)
        if not nxt.any():
            break
        current, depth = nxt, depth + 1
    py, px = np.nonzero(current)
    k = np.argmin((px - px.mean()) ** 2 + (py - py.mean()) ** 2)
    return float(px[k]) + 0.5, float(py[k]) + 0.5, depth + 1


def main():
    rng = np.random.default_rng(SEED)
    cultures = {c["id"]: c for c in json.loads((ROOT / "data" / "cultures.json").read_text())}
    land_geo = fetch("ne_50m_land")
    countries_geo = fetch("ne_50m_admin_0_countries")
    lakes_geo = fetch("ne_50m_lakes")
    places_geo = fetch("ne_10m_populated_places_simple")
    regions_geo = fetch("ne_10m_geography_regions_polys")

    # --- Land, lakes, countries -------------------------------------------------
    land_img = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(land_img)
    for f in land_geo["features"]:
        draw_geometry(d, f["geometry"], 255)
    for f in lakes_geo["features"]:
        draw_geometry(d, f["geometry"], 0)
    land = np.array(land_img) > 127

    country_img = Image.new("I", (W, H), 0)
    d = ImageDraw.Draw(country_img)
    infos = []
    for f in countries_geo["features"]:
        p = f["properties"]
        iso = p.get("ADM0_A3") or p.get("ISO_A3")
        infos.append({"iso": iso, "name": p.get("ADMIN", iso), "continent": p.get("CONTINENT", "Asia")})
        draw_geometry(d, f["geometry"], len(infos))
    country = np.array(country_img, dtype=np.int32)
    country[~land] = 0
    # Land outside every country polygon (slivers): give it to the nearest country.
    orphan = land & (country == 0)
    if orphan.any():
        filled = Image.fromarray(country.astype(np.int32), mode="I")
        for _ in range(6):
            filled = filled.filter(ImageFilter.MaxFilter(5))
        grown = np.array(filled)
        country[orphan] = grown[orphan]
    land &= country > 0

    # --- Provinces: each country split by area (corrected for latitude) ----------
    ys = np.arange(H)
    lat_of_row = LAT_TOP - (ys + 0.5) / H * (LAT_TOP - LAT_BOTTOM)
    row_weight = np.cos(np.radians(lat_of_row)).astype(np.float32)
    true_area = {}
    for ci in range(1, len(infos) + 1):
        rows, cols = np.nonzero(country == ci)
        true_area[ci] = float(row_weight[rows].sum()) if len(rows) else 0.0
    total_area = sum(true_area.values())
    per_province = total_area / TARGET_PROVINCES
    wx_noise = (fbm(rng, 4, 48, 24) - 0.5) * 40
    wy_noise = (fbm(rng, 4, 48, 24) - 0.5) * 40
    province = np.zeros((H, W), np.int32)
    next_id = 1
    province_country = {}
    for ci in range(1, len(infos) + 1):
        mask = country == ci
        count_px = int(mask.sum())
        if count_px < MIN_COUNTRY_PIXELS:
            land &= ~mask
            continue
        n = int(min(MAX_PER_COUNTRY, max(1, round(true_area[ci] / per_province))))
        rows, cols = np.nonzero(mask)
        y0, y1, x0, x1 = rows.min(), rows.max() + 1, cols.min(), cols.max() + 1
        sub = mask[y0:y1, x0:x1]
        if n == 1:
            province[y0:y1, x0:x1][sub] = next_id
            province_country[next_id] = ci
            next_id += 1
            continue
        pts = np.argwhere(sub)
        # Seeds: farthest-point sampling gives even provinces.
        seeds = [pts[rng.integers(len(pts))]]
        dist = np.full(len(pts), np.inf)
        for _ in range(n - 1):
            dist = np.minimum(dist, ((pts - seeds[-1]) ** 2).sum(axis=1))
            seeds.append(pts[int(np.argmax(dist))])
        gy, gx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
        gx = gx + wx_noise[y0:y1, x0:x1]
        gy = gy + wy_noise[y0:y1, x0:x1]
        best = np.full(sub.shape, np.inf, np.float32)
        owner = np.zeros(sub.shape, np.int32)
        for k, (sy, sx) in enumerate(seeds):
            dd = (gx - (sx + x0)) ** 2 + (gy - (sy + y0)) ** 2
            closer = dd < best
            best[closer] = dd[closer]
            owner[closer] = k
        for k in range(len(seeds)):
            part = sub & (owner == k)
            if part.sum() == 0:
                continue
            province[y0:y1, x0:x1][part] = next_id
            province_country[next_id] = ci
            next_id += 1
    count = next_id - 1
    assert count < 1024, count
    print(count, "provinces")

    # --- Relief ---------------------------------------------------------------
    mountains_img = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(mountains_img)
    for f in regions_geo["features"]:
        cla = str(f["properties"].get("FEATURECLA", ""))
        if cla in ("Range/mtn", "Plateau"):
            draw_geometry(d, f["geometry"], 255 if cla == "Range/mtn" else 140)
    mountains = np.asarray(mountains_img.filter(ImageFilter.GaussianBlur(6)), dtype=np.float32) / 255.0
    ridges = 1 - np.abs(fbm(rng, 6, 64, 32) * 2 - 1)
    hills = fbm(rng, 5, 32, 16)
    relief = 0.10 * hills + mountains * (0.45 + 0.55 * ridges ** 2)
    coast_blur = np.asarray(Image.fromarray((land * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(14)), dtype=np.float32) / 255.0
    height = np.where(land, 0.46 + 0.54 * np.clip(relief, 0, 1), 0.08 + 0.36 * coast_blur)
    height_img = (np.clip(height, 0, 1) * 255).astype(np.uint8)

    # --- Peoples and names ------------------------------------------------------
    people_of_iso = {}
    peoples = []
    for pid, name, adj, culture, isos in PEOPLES:
        peoples.append({"id": pid, "name": name, "adjective": adj, "culture": culture})
        for iso in isos:
            people_of_iso[iso] = pid
    for pid, name, adj, culture, *_ in REGION_OVERRIDES:
        if not any(p["id"] == pid for p in peoples) and not any(p["name"] == name for p in peoples):
            peoples.append({"id": pid, "name": name, "adjective": adj, "culture": culture})
    name_to_id = {p["name"]: p["id"] for p in peoples}
    fallback_by_continent = {"Europe": "teutans", "Asia": "celestians", "Africa": "mbaru", "North America": "tolans",
                             "South America": "cordillerans", "Oceania": "kerewans"}
    culture_of = {p["id"]: p["culture"] for p in peoples}

    cities = []
    for f in places_geo["features"]:
        p = f["properties"]
        lon, lat = f["geometry"]["coordinates"][:2]
        if not (LAT_BOTTOM < lat < LAT_TOP):
            continue
        x, y = to_px(lon, lat)
        xi, yi = min(int(x), W - 1), min(int(y), H - 1)
        pv = int(province[yi, xi])
        if pv:
            cities.append((int(p.get("pop_max", 0) or 0), pv, str(p.get("name", ""))))
    cities.sort(reverse=True)
    best_city = {}
    for pop, pv, nm in cities:
        best_city.setdefault(pv, []).append(nm)

    regions = []
    used_names = set()
    labels = {}
    for pv in range(1, count + 1):
        rows, cols = np.nonzero(province == pv)
        if len(rows) == 0:
            continue
        y0, y1, x0, x1 = max(rows.min() - 1, 0), min(rows.max() + 2, H), max(cols.min() - 1, 0), min(cols.max() + 2, W)
        box = province[y0:y1, x0:x1]
        mask = box == pv
        lx, ly, depth = label_point(mask)
        lx += x0
        ly += y0
        lon = lx / W * 360.0 - 180.0
        lat = LAT_TOP - ly / H * (LAT_TOP - LAT_BOTTOM)
        info = infos[province_country[pv] - 1]
        pid = people_of_iso.get(info["iso"], fallback_by_continent.get(info["continent"], "mbaru"))
        for opid, oname, _adj, _cul, iso, lo0, lo1, la0, la1 in REGION_OVERRIDES:
            if info["iso"] == iso and lo0 <= lon <= lo1 and la0 <= lat <= la1:
                pid = name_to_id.get(oname, opid)
        name = ""
        for nm in best_city.get(pv, []):
            if nm and nm not in used_names:
                name = nm
                break
        if not name:
            c = cultures[culture_of[pid]]
            for _ in range(100):
                cand = str(rng.choice(c["place_roots"])) + str(rng.choice(c["city_endings"]))
                cand = cand[0].upper() + cand[1:]
                if cand not in used_names:
                    name = cand
                    break
        used_names.add(name)
        neigh = set()
        for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
            shifted = np.roll(np.roll(box, dy, 0), dx, 1)
            neigh.update(int(v) for v in np.unique(shifted[mask]))
        coastal = 0 in neigh
        neigh.discard(0)
        neigh.discard(pv)
        area = float(row_weight[rows].sum()) / total_area
        regions.append({"index": pv, "name": name, "people": pid, "continent": CONTINENT_OF.get(info["continent"], 1),
                        "label": [round(lx / W, 4), round(ly / H, 4)], "label_radius": round(depth / W, 4),
                        "area": round(area, 6), "neighbours": sorted(neigh), "coastal": coastal})
    used_peoples = {r["people"] for r in regions}
    peoples = [p for p in peoples if p["id"] in used_peoples]
    anchors = {role: [r["index"] for r in regions if r["people"] in pids] for role, pids in ANCHORS.items()}
    continents = []
    for c, name in enumerate(CONTINENT_NAMES):
        members = [r for r in regions if r["continent"] == c]
        if members:
            continents.append({"id": c, "name": name,
                               "label": [round(sum(r["label"][0] for r in members) / len(members), 4),
                                         round(sum(r["label"][1] for r in members) / len(members), 4)],
                               "area": round(sum(r["area"] for r in members), 4)})

    ids_rgb = np.zeros((H, W, 3), np.uint8)
    ids_rgb[..., 0] = province % 256
    ids_rgb[..., 1] = province // 256
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(height_img, mode="L").save(OUT / "heightmap.png", optimize=True)
    Image.fromarray(ids_rgb, mode="RGB").save(OUT / "countries.png", optimize=True)
    (OUT / "map.json").write_text(json.dumps({
        "placeholder": False, "source": "tools/build_earth_map.py (Natural Earth, public domain)", "seed": SEED,
        "width": W, "height": H, "land_fraction": round(float(land.mean()), 4), "continents": continents,
        "peoples": peoples, "anchors": anchors, "regions": regions,
    }, indent=1, ensure_ascii=False), encoding="utf-8")
    print(f"Wrote {len(regions)} provinces, {len(peoples)} peoples; anchors {({k: len(v) for k, v in anchors.items()})}")


if __name__ == "__main__":
    main()
