#!/usr/bin/env python3
"""Builds THE world map of PUČ: an invented world drawn to look like real Earth
geography (the hybrid world of the design document, section 3.1). The same map
every run: continents, mountain ranges, deserts, provinces and their names,
peoples, and the superpowers' heartlands. History and politics are generated
each game on top of it.

Writes into assets/map/:
  heightmap.png  elevation (sea 0..115 deepening offshore, land 116..255)
  terrain.png    painted terrain (forest, grassland, steppe, desert, jungle,
                 tundra, ice, rock; shelf and deep ocean), 2048 x 1024
  countries.png  province number = red + 256 x green (0 = sea)
  map.json       provinces, peoples, anchors, continents

Requires numpy and Pillow:  python3 tools/build_world_map.py
Edit the CONTINENTS, SEAS, RANGES, DESERTS, WETLANDS and PEOPLES lists to
reshape the world.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "map"
W, H = 4096, 2048
SEED = 1949
TARGET_PROVINCES = 320
MIN_PROVINCE_SHARE = 0.0009
LABEL_DOWNSAMPLE = 4
EQUATOR = 0.50


def arc(points, count, radius, jitter=0.25, seed=0):
    """Small islands strung along a curve (an island arc)."""
    r = np.random.default_rng(seed)
    pts = np.array(points, dtype=float)
    seg = np.linalg.norm(np.diff(pts, axis=0), axis=1)
    cum = np.cumsum(seg)
    result = []
    for t in np.linspace(0, seg.sum(), count):
        i = min(int(np.searchsorted(cum, t)), len(seg) - 1)
        start = cum[i] - seg[i]
        f = (t - start) / seg[i] if seg[i] else 0
        p = pts[i] + (pts[i + 1] - pts[i]) * f + r.normal(0, radius * jitter, 2)
        result.append(([tuple(p), tuple(p + r.normal(0, radius, 2))], radius * r.uniform(0.6, 1.3)))
    return result


# Continents: strokes (polyline of points as shares of the map, radius).
CONTINENTS = [
    {"name": "Columbia", "strokes": [   # the northern New World
        ([(0.10, 0.22), (0.15, 0.26), (0.19, 0.31)], 0.060),
        ([(0.05, 0.15), (0.12, 0.13), (0.21, 0.14)], 0.036),
        ([(0.22, 0.19), (0.25, 0.24)], 0.025),
        ([(0.07, 0.31), (0.10, 0.37)], 0.030), ([(0.08, 0.37), (0.09, 0.42)], 0.008),
        ([(0.20, 0.34), (0.22, 0.38), (0.225, 0.43)], 0.013),
        ([(0.13, 0.36), (0.16, 0.40), (0.19, 0.43)], 0.020),
        ([(0.275, 0.09), (0.29, 0.14)], 0.026), ([(0.18, 0.085)], 0.013), ([(0.11, 0.09)], 0.011),
        ([(0.03, 0.18), (0.02, 0.24)], 0.012),
    ] + arc([(0.03, 0.11), (0.015, 0.14)], 3, 0.007, seed=1)},
    {"name": "Meridia", "strokes": [     # the southern New World
        ([(0.20, 0.45), (0.22, 0.49), (0.24, 0.52)], 0.010),
        ([(0.25, 0.55), (0.29, 0.60)], 0.050),
        ([(0.28, 0.64), (0.26, 0.73)], 0.040),
        ([(0.255, 0.77), (0.24, 0.86)], 0.022), ([(0.235, 0.88), (0.235, 0.91)], 0.010),
    ] + arc([(0.22, 0.42), (0.26, 0.44), (0.29, 0.47)], 6, 0.006, seed=2)},
    {"name": "the Occident", "strokes": [
        ([(0.40, 0.26), (0.46, 0.25), (0.52, 0.27)], 0.035),
        ([(0.38, 0.33), (0.41, 0.36)], 0.022), ([(0.47, 0.31), (0.495, 0.37)], 0.009),
        ([(0.52, 0.31), (0.535, 0.36)], 0.013),
        ([(0.47, 0.20), (0.455, 0.15), (0.48, 0.10), (0.53, 0.095)], 0.017),
        ([(0.36, 0.19), (0.37, 0.23)], 0.012), ([(0.34, 0.20)], 0.007),
        ([(0.435, 0.33)], 0.008), ([(0.505, 0.385)], 0.005),
    ] + arc([(0.50, 0.13), (0.52, 0.17)], 4, 0.005, seed=3)},
    {"name": "the Great Plain", "strokes": [
        ([(0.55, 0.20), (0.65, 0.17), (0.78, 0.15), (0.90, 0.14)], 0.060),
        ([(0.62, 0.11), (0.80, 0.10), (0.93, 0.11)], 0.026),
        ([(0.58, 0.29), (0.68, 0.27)], 0.040),
        ([(0.94, 0.14), (0.975, 0.20)], 0.015), ([(0.96, 0.22), (0.965, 0.27)], 0.008),
    ] + arc([(0.66, 0.06), (0.76, 0.055), (0.86, 0.06)], 7, 0.007, seed=4)},
    {"name": "the Celestial Lands", "strokes": [
        ([(0.79, 0.28), (0.84, 0.33), (0.86, 0.38)], 0.050),
        ([(0.83, 0.40), (0.85, 0.44)], 0.025),
        ([(0.90, 0.27), (0.91, 0.31)], 0.009),
    ] + arc([(0.925, 0.23), (0.945, 0.28), (0.955, 0.34)], 6, 0.010, jitter=0.15, seed=5)},
    {"name": "the Subcontinent", "strokes": [
        ([(0.68, 0.36), (0.77, 0.37)], 0.030),
        ([(0.72, 0.42), (0.735, 0.50)], 0.022),
        ([(0.75, 0.53)], 0.008),
    ]},
    {"name": "the Middle Lands", "strokes": [
        ([(0.48, 0.43), (0.56, 0.41), (0.62, 0.44)], 0.040),
        ([(0.60, 0.45), (0.64, 0.50)], 0.030),
        ([(0.55, 0.37), (0.60, 0.37)], 0.020),
    ]},
    {"name": "Kwenda", "strokes": [
        ([(0.43, 0.48), (0.50, 0.51), (0.55, 0.56)], 0.055),
        ([(0.52, 0.61), (0.55, 0.71), (0.54, 0.79)], 0.040),
        ([(0.59, 0.53), (0.615, 0.555)], 0.012),
        ([(0.60, 0.69), (0.61, 0.76)], 0.012),
    ]},
    {"name": "the Eastern Isles", "strokes": [
        ([(0.84, 0.70), (0.92, 0.72), (0.90, 0.80)], 0.045),
        ([(0.95, 0.80), (0.97, 0.86)], 0.010),
    ] + arc([(0.78, 0.47), (0.84, 0.50), (0.90, 0.51)], 9, 0.012, jitter=0.2, seed=6)
      + arc([(0.92, 0.42), (0.93, 0.48)], 4, 0.009, seed=7)
      + arc([(0.88, 0.56), (0.94, 0.58), (0.98, 0.62)], 6, 0.010, seed=8)},
]
SEAS = [
    ([(0.42, 0.40), (0.50, 0.395), (0.58, 0.39)], 0.017),     # the Middle Sea
    ([(0.585, 0.47), (0.60, 0.53)], 0.006),                     # a narrow red gulf
    ([(0.64, 0.44)], 0.009),                                    # a gulf
    ([(0.565, 0.33)], 0.012), ([(0.62, 0.30)], 0.010),          # inland seas
    ([(0.50, 0.20), (0.52, 0.24)], 0.011),                      # the northern inland sea
    ([(0.15, 0.17), (0.17, 0.19)], 0.025),                      # the great northern bay
    ([(0.16, 0.39), (0.18, 0.40)], 0.028),                      # the gulf of the New World
    ([(0.77, 0.47)], 0.024), ([(0.885, 0.36)], 0.010),          # bays
    ([(0.12, 0.28)], 0.006), ([(0.53, 0.62)], 0.007), ([(0.55, 0.57)], 0.005),  # great lakes
]
# Mountain ranges: (polyline, half width, height 0..1).
RANGES = [
    ([(0.05, 0.15), (0.08, 0.25), (0.11, 0.35), (0.15, 0.42), (0.21, 0.50), (0.235, 0.60), (0.235, 0.75), (0.23, 0.88)], 0.012, 1.0),
    ([(0.20, 0.24), (0.22, 0.31)], 0.009, 0.4),
    ([(0.43, 0.30), (0.47, 0.29), (0.51, 0.30)], 0.008, 0.85),
    ([(0.39, 0.32), (0.41, 0.33)], 0.005, 0.5),
    ([(0.465, 0.16), (0.50, 0.09)], 0.007, 0.5),
    ([(0.56, 0.10), (0.57, 0.20), (0.575, 0.27)], 0.006, 0.45),
    ([(0.59, 0.31), (0.62, 0.32)], 0.006, 0.8),
    ([(0.70, 0.30), (0.78, 0.31)], 0.028, 0.72),                # the high plateau
    ([(0.68, 0.34), (0.74, 0.35), (0.80, 0.355)], 0.008, 1.0),  # the roof of the world
    ([(0.66, 0.26), (0.74, 0.24)], 0.008, 0.6),
    ([(0.61, 0.37), (0.65, 0.41)], 0.006, 0.6),
    ([(0.43, 0.44), (0.47, 0.44)], 0.006, 0.6),
    ([(0.565, 0.54), (0.565, 0.67)], 0.012, 0.6),
    ([(0.52, 0.76), (0.55, 0.79)], 0.007, 0.5),
    ([(0.93, 0.72), (0.92, 0.80)], 0.006, 0.45),
    ([(0.93, 0.24), (0.955, 0.33)], 0.006, 0.6),
    ([(0.86, 0.13), (0.93, 0.10)], 0.008, 0.45),
]
# Dry zones and wet zones: (centre u, v, radius u, radius v, strength).
DESERTS = [(0.50, 0.45, 0.09, 0.035, 1.0), (0.62, 0.47, 0.04, 0.04, 1.0), (0.48, 0.50, 0.08, 0.03, 0.85),
           (0.66, 0.28, 0.06, 0.03, 0.8), (0.74, 0.31, 0.04, 0.02, 0.6), (0.88, 0.75, 0.045, 0.03, 0.9),
           (0.10, 0.34, 0.03, 0.03, 0.7), (0.235, 0.72, 0.012, 0.06, 0.6), (0.52, 0.75, 0.02, 0.02, 0.6),
           (0.80, 0.24, 0.04, 0.02, 0.6), (0.69, 0.375, 0.015, 0.015, 0.6)]
WETLANDS = [(0.27, 0.60, 0.045, 0.045, 1.0), (0.51, 0.59, 0.04, 0.03, 1.0), (0.85, 0.50, 0.08, 0.03, 0.9),
            (0.75, 0.42, 0.03, 0.04, 0.7), (0.84, 0.42, 0.03, 0.02, 0.8), (0.20, 0.47, 0.02, 0.02, 0.7)]

# (id, name, adjective, culture, continent, homeland centre, pull)
PEOPLES = [
    ("columbians", "the Columbians", "Columbian", "anglo", 0, (0.14, 0.27), 1.6),
    ("borealians", "the Borealians", "Borealian", "anglo", 0, (0.11, 0.11), 1.0),
    ("laurentians", "the Laurentians", "Laurentian", "franco", 0, (0.22, 0.20), 0.9),
    ("tolans", "the Tolans", "Tolan", "franco", 0, (0.13, 0.40), 1.0),
    ("verdanians", "the Verdanians", "Verdanian", "franco", 1, (0.28, 0.61), 1.2),
    ("cordillerans", "the Cordillerans", "Cordilleran", "franco", 1, (0.235, 0.66), 0.9),
    ("platinans", "the Platinans", "Platinan", "franco", 1, (0.25, 0.80), 1.0),
    ("antillans", "the Antillans", "Antillan", "franco", 1, (0.23, 0.46), 0.8),
    ("albrians", "the Albrians", "Albrian", "anglo", 2, (0.36, 0.21), 1.0),
    ("gallians", "the Gallians", "Gallian", "franco", 2, (0.42, 0.27), 1.0),
    ("hesperians", "the Hesperians", "Hesperian", "franco", 2, (0.39, 0.34), 1.0),
    ("latians", "the Latians", "Latian", "franco", 2, (0.485, 0.345), 0.9),
    ("teutans", "the Teutans", "Teutan", "germanic", 2, (0.47, 0.25), 1.1),
    ("norrlanders", "the Norrlanders", "Norrish", "germanic", 2, (0.48, 0.11), 1.0),
    ("polinians", "the Polinians", "Polinian", "slavic", 2, (0.52, 0.25), 0.9),
    ("dravians", "the Dravians", "Dravian", "slavic", 2, (0.51, 0.31), 0.8),
    ("aquians", "the Aquians", "Aquian", "balkan", 2, (0.53, 0.35), 0.8),
    ("rusovians", "the Rusovians", "Rusovian", "slavic", 3, (0.70, 0.15), 1.6),
    ("dnieperans", "the Dnieperans", "Dnieperan", "slavic", 3, (0.57, 0.24), 1.0),
    ("kazars", "the Kazars", "Kazar", "sarric", 3, (0.64, 0.27), 1.0),
    ("taimyrans", "the Taimyrans", "Taimyran", "sinic", 3, (0.88, 0.09), 1.0),
    ("celestians", "the Celestians", "Celestian", "sinic", 4, (0.83, 0.34), 1.4),
    ("khalkhans", "the Khalkhans", "Khalkhan", "sinic", 4, (0.80, 0.28), 0.8),
    ("choseni", "the Choseni", "Choseni", "sinic", 4, (0.905, 0.29), 0.8),
    ("yamatans", "the Yamatans", "Yamatan", "sinic", 4, (0.945, 0.29), 1.0),
    ("mekongese", "the Mekongese", "Mekongese", "sinic", 4, (0.84, 0.42), 0.9),
    ("gangetans", "the Gangetans", "Gangetan", "indic", 5, (0.73, 0.39), 1.3),
    ("sindari", "the Sindari", "Sindari", "indic", 5, (0.685, 0.37), 0.9),
    ("taprobanians", "the Taprobanians", "Taprobanian", "indic", 5, (0.735, 0.48), 0.9),
    ("seljans", "the Seljans", "Seljan", "sarric", 6, (0.575, 0.37), 0.9),
    ("amaziri", "the Amaziri", "Amaziri", "sarric", 6, (0.47, 0.43), 1.0),
    ("jazari", "the Jazari", "Jazari", "sarric", 6, (0.61, 0.46), 1.2),
    ("zagrosi", "the Zagrosi", "Zagrosi", "sarric", 6, (0.635, 0.41), 0.8),
    ("sahelians", "the Sahelians", "Sahelian", "kwendan", 7, (0.49, 0.52), 1.0),
    ("kwe", "the Kwe", "Kwe", "kwendan", 7, (0.445, 0.55), 1.0),
    ("mbaru", "the Mbaru", "Mbaru", "kwendan", 7, (0.52, 0.62), 1.0),
    ("azanians", "the Azanians", "Azanian", "kwendan", 7, (0.565, 0.63), 1.0),
    ("aksumites", "the Aksumites", "Aksumite", "kwendan", 7, (0.59, 0.54), 0.9),
    ("ndari", "the Ndari", "Ndari", "kwendan", 7, (0.535, 0.76), 1.0),
    ("merinans", "the Merinans", "Merinan", "malay", 7, (0.605, 0.73), 0.9),
    ("nusantarans", "the Nusantarans", "Nusantaran", "malay", 8, (0.84, 0.50), 1.2),
    ("luzonians", "the Luzonians", "Luzonian", "malay", 8, (0.925, 0.45), 1.0),
    ("kerewans", "the Kerewans", "Kerewan", "malay", 8, (0.93, 0.58), 1.0),
    ("australs", "the Australs", "Austral", "anglo", 8, (0.88, 0.75), 1.3),
]
ANCHORS = {"western_superpower": ["columbians"], "eastern_superpower": ["rusovians"]}

# Terrain colours (0..1 RGB).
C = {
    "deep": (0.07, 0.15, 0.27), "sea": (0.12, 0.25, 0.40), "shelf": (0.24, 0.43, 0.55),
    "ice": (0.92, 0.94, 0.96), "tundra": (0.58, 0.58, 0.48), "taiga": (0.22, 0.34, 0.24),
    "forest": (0.25, 0.42, 0.21), "grass": (0.50, 0.57, 0.30), "steppe": (0.67, 0.64, 0.42),
    "desert": (0.85, 0.75, 0.52), "jungle": (0.14, 0.33, 0.13), "savanna": (0.66, 0.62, 0.34),
    "rock": (0.48, 0.43, 0.38), "snow": (0.95, 0.95, 0.97),
}


def fbm(rng, octaves, bx, by, persistence=0.5, w=W, h=H):
    total = np.zeros((h, w), np.float32)
    amp, norm = 1.0, 0.0
    for o in range(octaves):
        grid = rng.random((by * 2 ** o + 1, bx * 2 ** o + 1)).astype(np.float32)
        total += np.asarray(Image.fromarray(grid, mode="F").resize((w, h), Image.BICUBIC)) * amp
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
    return float(px[k] + 0.5) * LABEL_DOWNSAMPLE, float(py[k] + 0.5) * LABEL_DOWNSAMPLE, (depth + 1) * LABEL_DOWNSAMPLE


def zone_field(zones, gx, gy, lw, lh):
    f = np.zeros((lh, lw), np.float32)
    for (u, v, ru, rv, s) in zones:
        f = np.maximum(f, s * np.exp(-(((gx - u * lw) / (ru * lw)) ** 2 + ((gy - v * lh) / (rv * lh)) ** 2)))
    return f


def main():
    rng = np.random.default_rng(SEED)
    cultures = {c["id"]: c for c in json.loads((ROOT / "data" / "cultures.json").read_text())}
    lw, lh = W // 4, H // 4
    gy, gx = np.mgrid[0:lh, 0:lw].astype(np.float32)
    small = lambda o, bx, by, p=0.5: fbm(rng, o, bx, by, p, lw, lh)
    warp_x = (small(5, 8, 4) - 0.5) * lw * 0.08 + (small(4, 24, 12) - 0.5) * lw * 0.022
    warp_y = (small(5, 8, 4) - 0.5) * lh * 0.13 + (small(4, 24, 12) - 0.5) * lh * 0.045
    px, py = gx + warp_x, gy + warp_y

    def stroke_field(points, radius, ux=None, uy=None):
        ux = px if ux is None else ux
        uy = py if uy is None else uy
        r = radius * lw
        f = np.zeros((lh, lw), np.float32)
        pts = [(u * lw, v * lh) for u, v in points]
        if len(pts) == 1:
            pts = pts * 2
        for (ax, ay), (bx, by) in zip(pts[:-1], pts[1:]):
            dx, dy = bx - ax, by - ay
            seg = dx * dx + dy * dy
            t = np.clip(((ux - ax) * dx + (uy - ay) * dy) / seg, 0, 1) if seg > 0 else np.zeros_like(ux)
            d2 = (ux - ax - t * dx) ** 2 + (uy - ay - t * dy) ** 2
            f = np.maximum(f, np.exp(-d2 / (r * r)))
        return f

    up = lambda a: np.asarray(Image.fromarray(a.astype(np.float32), mode="F").resize((W, H), Image.BICUBIC))
    small_fields = []
    for cont in CONTINENTS:
        f = np.zeros((lh, lw), np.float32)
        for pts, r in cont["strokes"]:
            f = np.maximum(f, stroke_field(pts, r))
        small_fields.append(f)
    sea_small = np.zeros((lh, lw), np.float32)
    for pts, r in SEAS:
        sea_small = np.maximum(sea_small, stroke_field(pts, r))
    mount_small = np.zeros((lh, lw), np.float32)
    for pts, width, height in RANGES:
        mount_small = np.maximum(mount_small, height * stroke_field(pts, width * 1.6, gx + warp_x * 0.4, gy + warp_y * 0.4))
    dry_small = zone_field(DESERTS, gx + warp_x * 0.5, gy + warp_y * 0.5, lw, lh)
    wet_small = zone_field(WETLANDS, gx + warp_x * 0.5, gy + warp_y * 0.5, lw, lh)

    stack = np.stack([up(f) for f in small_fields])
    blobs = stack.max(axis=0)
    continent_of = stack.argmax(axis=0)
    del stack, small_fields
    blobs = blobs - 1.3 * up(sea_small)
    detail = fbm(rng, 8, 28, 14, 0.70) - 0.5
    elev = blobs + detail * 1.55
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
    edge = np.minimum.reduce([xs / W, 1 - xs / W, ys / H, 1 - ys / H])
    elev -= np.clip(1 - edge / 0.02, 0, 1) * 2.0
    land = elev > 0.40

    # --- Elevation -------------------------------------------------------------
    mountains = up(mount_small)
    ridges = 1 - np.abs(fbm(rng, 7, 48, 24, 0.55) * 2 - 1)
    hills = fbm(rng, 6, 32, 16, 0.55)
    inland = np.clip((blobs - 0.35) * 1.5, 0, 1)
    relief = 0.06 + 0.14 * hills * inland + mountains * (0.35 + 0.65 * ridges ** 2)
    relief = np.clip(relief + (elev - 0.40) * 0.05, 0, 1)
    coast = np.asarray(Image.fromarray((land * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(18)), dtype=np.float32) / 255.0
    sea_depth = np.clip(coast * 1.6, 0, 1)                      # 1 at the coast (shelf), 0 far out
    height = np.where(land, 0.46 + 0.54 * relief, 0.05 + 0.40 * sea_depth)

    # --- Provinces -------------------------------------------------------------
    total_land = int(land.sum())
    seeds, seed_cont = [], []
    for c in range(len(CONTINENTS)):
        idx = np.argwhere(land & (continent_of == c))
        if len(idx) == 0:
            continue
        want = max(4, round(TARGET_PROVINCES * len(idx) / total_land))
        pick = idx[rng.choice(len(idx), size=min(len(idx), want * 40), replace=False)]
        chosen = [pick[0]]
        dist = ((pick - chosen[0]) ** 2).sum(axis=1).astype(np.float64)
        for _ in range(want - 1):
            chosen.append(pick[int(np.argmax(dist))])
            dist = np.minimum(dist, ((pick - chosen[-1]) ** 2).sum(axis=1))
        seeds += [(int(x), int(y)) for y, x in chosen]
        seed_cont += [c] * len(chosen)
    wx = xs + (fbm(rng, 4, 32, 16) - 0.5) * 70
    wy = ys + (fbm(rng, 4, 32, 16) - 0.5) * 70
    best = np.full((H, W), np.inf, np.float32)
    owner = np.zeros((H, W), np.int32)
    for i, (sx, sy) in enumerate(seeds):
        d = (wx - sx) ** 2 + (wy - sy) ** 2
        d[continent_of != seed_cont[i]] = np.inf
        closer = d < best
        best[closer] = d[closer]
        owner[closer] = i + 1
    owner[~land] = 0
    del best, wx, wy
    # Merge tiny pieces into their largest neighbour.
    while True:
        labels, counts = np.unique(owner[owner > 0], return_counts=True)
        tiny = [(cnt, int(lab)) for lab, cnt in zip(labels, counts) if cnt < total_land * MIN_PROVINCE_SHARE]
        if not tiny:
            break
        _, n = min(tiny)
        mask = owner == n
        found = {}
        for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
            vals = np.roll(np.roll(owner, dy, 0), dx, 1)[mask]
            for v, cnt in zip(*np.unique(vals, return_counts=True)):
                if v not in (0, n):
                    found[int(v)] = found.get(int(v), 0) + int(cnt)
        owner[mask] = max(found, key=found.get) if found else 0
    land &= owner > 0
    height = np.where(land, height, np.minimum(height, 0.44))
    height_img = (np.clip(height, 0, 1) * 255).astype(np.uint8)
    remaining = sorted({int(v) for v in np.unique(owner) if v > 0}, key=lambda v: seeds[v - 1][0])
    assert len(remaining) < 1024
    remap = np.zeros(owner.max() + 1, np.int32)
    for new, old in enumerate(remaining, start=1):
        remap[old] = new
    ids = remap[owner]
    del owner

    # --- Terrain texture (half size) ------------------------------------------
    tw, th = W // 2, H // 2
    h_small = np.asarray(Image.fromarray(height.astype(np.float32), mode="F").resize((tw, th), Image.BILINEAR))
    land_small = np.asarray(Image.fromarray((land * 255).astype(np.uint8)).resize((tw, th), Image.BILINEAR)) > 127
    v = (np.mgrid[0:th, 0:tw][0] + 0.5) / th
    lat = np.abs(v - EQUATOR) / 0.5                              # 0 at the equator, 1 at the poles
    lat = lat + (fbm(rng, 5, 12, 6, 0.6, tw, th) - 0.5) * 0.16  # climate bands wander
    tg = lambda a: np.asarray(Image.fromarray(a.astype(np.float32), mode="F").resize((tw, th), Image.BILINEAR))
    dry = tg(dry_small) + (fbm(rng, 6, 16, 8, 0.65, tw, th) - 0.5) * 0.55
    wet = tg(wet_small) + (fbm(rng, 6, 16, 8, 0.65, tw, th) - 0.5) * 0.45
    coast_t = np.asarray(Image.fromarray((land_small * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(30)), dtype=np.float32) / 255.0
    dry = dry + np.clip(coast_t - 0.75, 0, 1) * 0.8              # interiors are drier
    e = np.clip((h_small - 0.46) / 0.54, 0, 1)
    peaks = tg(mount_small)
    col = np.zeros((th, tw, 3), np.float32)
    every = np.ones_like(lat, bool)

    def paint(mask, key, weight=1.0):
        c = np.array(C[key], np.float32)
        w8 = np.clip(mask.astype(np.float32) * weight, 0, 1)[..., None]
        col[:] = col * (1 - w8) + c * w8

    ramp = lambda a: np.clip(a, 0, 1)
    band = lambda lo, hi, soft=0.07: ramp((lat - lo) / soft + 0.5) * ramp((hi - lat) / soft + 0.5)
    paint(every, "savanna")
    paint(every, "grass", band(0.28, 2.0))
    paint(every, "taiga", band(0.63, 2.0))
    paint(every, "tundra", band(0.80, 2.0))
    moist = ramp(0.55 - dry + wet * 0.5)
    paint(every, "forest", ramp(moist * 1.6 - 0.3) * band(0.30, 0.66) * 0.9)
    paint(every, "jungle", ramp(wet * 1.3 - 0.15) * band(-1.0, 0.36))
    paint(every, "steppe", ramp((dry - 0.30) * 2.2) * band(0.22, 0.75))
    paint(every, "desert", ramp((dry - 0.50) * 2.6))
    paint(every, "rock", ramp((e - 0.16) * 3.0) * ramp(peaks * 2.5))
    paint(every, "snow", ramp((e - 0.52) * 5.0) + ramp((e - 0.30) * 4.0) * ramp((lat - 0.62) * 4))
    paint(every, "ice", ramp((lat - 0.88) * 8))
    grain = (fbm(rng, 6, 64, 32, 0.6, tw, th) - 0.5) * 0.10
    col *= (1 + grain)[..., None]
    # The sea: deep blue offshore, lighter over the shelves.
    depth = np.clip(h_small / 0.45, 0, 1)
    sea = np.array(C["deep"]) * (1 - depth[..., None]) + np.array(C["sea"]) * depth[..., None]
    shelf = ramp((depth - 0.7) * 3.3)[..., None]
    sea = sea * (1 - shelf) + np.array(C["shelf"]) * shelf
    sea += ((fbm(rng, 4, 32, 16, 0.5, tw, th) - 0.5) * 0.04)[..., None]
    col = np.where(land_small[..., None], col, sea)
    terrain_img = (np.clip(col, 0, 1) * 255).astype(np.uint8)

    # --- Provinces' data, peoples, names ---------------------------------------
    used_names = set()
    regions = []
    for n in range(1, len(remaining) + 1):
        rows, cols_ = np.nonzero(ids == n)
        y0, y1 = max(rows.min() - 1, 0), min(rows.max() + 2, H)
        x0, x1 = max(cols_.min() - 1, 0), min(cols_.max() + 2, W)
        box = ids[y0:y1, x0:x1]
        mask = box == n
        lx, ly, depth_px = label_point(mask)
        lx += x0
        ly += y0
        cont = int(seed_cont[remaining[n - 1] - 1])
        u, vv = lx / W, ly / H
        options = [p for p in PEOPLES if p[4] == cont] or PEOPLES
        jitter = rng.normal(0, 0.008)
        person = min(options, key=lambda p: (((p[5][0] - u) ** 2 + (p[5][1] - vv) ** 2) ** 0.5 + jitter) / p[6])
        c = cultures[person[3]]
        name = ""
        for _ in range(300):
            cand = str(rng.choice(c["place_roots"])) + str(rng.choice(c["city_endings"]))
            cand = cand[0].upper() + cand[1:]
            if cand not in used_names and 4 <= len(cand) <= 13:
                name = cand
                break
        if not name:
            name = "%s %d" % (str(rng.choice(c["place_roots"])).capitalize(), n)
        used_names.add(name)
        neigh = set()
        for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
            neigh.update(int(x) for x in np.unique(np.roll(np.roll(box, dy, 0), dx, 1)[mask]))
        coastal = 0 in neigh
        neigh.discard(0)
        neigh.discard(n)
        regions.append({"index": n, "name": name, "people": person[0], "continent": cont,
                        "label": [round(u, 4), round(vv, 4)], "label_radius": round(depth_px / W, 4),
                        "area": round(len(rows) / total_land, 6), "neighbours": sorted(neigh), "coastal": coastal})
    used = {r["people"] for r in regions}
    peoples = [{"id": p[0], "name": p[1], "adjective": p[2], "culture": p[3]} for p in PEOPLES if p[0] in used]
    anchors = {role: [r["index"] for r in regions if r["people"] in pids] for role, pids in ANCHORS.items()}
    continents = []
    for c_i, cont in enumerate(CONTINENTS):
        members = [r for r in regions if r["continent"] == c_i]
        if members:
            continents.append({"id": c_i, "name": cont["name"],
                               "label": [round(sum(r["label"][0] for r in members) / len(members), 4),
                                         round(sum(r["label"][1] for r in members) / len(members), 4)],
                               "area": round(sum(r["area"] for r in members), 4)})

    ids_rgb = np.zeros((H, W, 3), np.uint8)
    ids_rgb[..., 0] = ids % 256
    ids_rgb[..., 1] = ids // 256
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(height_img, mode="L").save(OUT / "heightmap.png", optimize=True)
    Image.fromarray(terrain_img, mode="RGB").save(OUT / "terrain.png", optimize=True)
    Image.fromarray(ids_rgb, mode="RGB").save(OUT / "countries.png", optimize=True)
    (OUT / "map.json").write_text(json.dumps({
        "placeholder": False, "source": "tools/build_world_map.py", "seed": SEED, "width": W, "height": H,
        "land_fraction": round(float(land.mean()), 4), "continents": continents, "peoples": peoples,
        "anchors": anchors, "regions": regions,
    }, indent=1, ensure_ascii=False), encoding="utf-8")
    print(f"Wrote {len(regions)} provinces, {len(peoples)} peoples, {len(continents)} continents; "
          f"anchors {({k: len(v) for k, v in anchors.items()})}")


if __name__ == "__main__":
    main()
