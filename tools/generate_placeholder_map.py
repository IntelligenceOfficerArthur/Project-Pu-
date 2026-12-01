#!/usr/bin/env python3
"""Generates a PLACEHOLDER world map until the hand-made map exists.

Outputs (in assets/map/):
  heightmap.png   8-bit greyscale elevation (brighter = higher). Used for relief shading.
  countries.png   8-bit "country ID map": pixel value = region number (1..N), 0 = sea.
  map.json        regions (label position and size, area, continent, neighbours, coastal)
                  and continents.

The real map will replace these three files (see docs/world-map-tools.md).
Requires numpy and Pillow:  python3 tools/generate_placeholder_map.py [seed]
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "map"
W, H = 4096, 2048
CONTINENTS = 5
LAND_FRACTION = 0.34
TARGET_REGIONS = 84          # countries across all continents (max 255)
MIN_REGION_SHARE = 0.0025    # smaller regions are merged into a neighbour
LABEL_DOWNSAMPLE = 8         # resolution step for finding label positions


def fbm(rng, octaves, base_x, base_y, persistence=0.5):
    """Fractal noise: sum of smoothly upscaled random grids."""
    total = np.zeros((H, W), np.float32)
    amp, norm = 1.0, 0.0
    for o in range(octaves):
        gx, gy = base_x * 2 ** o, base_y * 2 ** o
        grid = rng.random((gy + 1, gx + 1)).astype(np.float32)
        layer = np.asarray(Image.fromarray(grid, mode="F").resize((W, H), Image.BICUBIC))
        total += layer * amp
        norm += amp
        amp *= persistence
    return total / norm


def spread_points(rng, count, min_dist, x_range, y_range):
    points = []
    for _ in range(100000):
        p = (rng.uniform(*x_range), rng.uniform(*y_range))
        if all((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 > min_dist ** 2 for q in points):
            points.append(p)
            if len(points) == count:
                break
    return points


def erode(mask):
    m = mask.copy()
    m[1:, :] &= mask[:-1, :]
    m[:-1, :] &= mask[1:, :]
    m[:, 1:] &= mask[:, :-1]
    m[:, :-1] &= mask[:, 1:]
    return m


def label_point(region_mask):
    """The point deepest inside the region (repeated erosion), and its depth in pixels."""
    small = region_mask[::LABEL_DOWNSAMPLE, ::LABEL_DOWNSAMPLE]
    if not small.any():
        py, px = np.nonzero(region_mask)
        return float(px.mean()), float(py.mean()), LABEL_DOWNSAMPLE
    depth = 0
    current = small
    while True:
        nxt = erode(current)
        if not nxt.any():
            break
        current = nxt
        depth += 1
    py, px = np.nonzero(current)
    cx, cy = px.mean(), py.mean()
    k = np.argmin((px - cx) ** 2 + (py - cy) ** 2)
    return (float(px[k] + 0.5) * LABEL_DOWNSAMPLE, float(py[k] + 0.5) * LABEL_DOWNSAMPLE,
            (depth + 1) * LABEL_DOWNSAMPLE)


def main():
    seed = int(sys.argv[1]) if len(sys.argv) > 1 else 1978
    rng = np.random.default_rng(seed)
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)

    # --- Continents: each a cluster of soft blobs ---------------------------
    centres = spread_points(rng, CONTINENTS, W * 0.26, (0.14 * W, 0.86 * W), (0.24 * H, 0.76 * H))
    fields = []
    for i, (cx, cy) in enumerate(centres):
        size = rng.uniform(0.7, 1.25)
        field = np.zeros((H, W), np.float32)
        for _ in range(rng.integers(2, 5)):
            bx = cx + rng.normal(0, W * 0.05 * size)
            by = cy + rng.normal(0, H * 0.07 * size)
            rx = rng.uniform(0.05, 0.1) * W * size
            ry = rng.uniform(0.08, 0.17) * H * size
            field = np.maximum(field, np.exp(-(((xs - bx) / rx) ** 2 + ((ys - by) / ry) ** 2)))
        fields.append(field)
    # A few island chains, attached to the nearest continent.
    for _ in range(6):
        bx, by = rng.uniform(0.08, 0.92) * W, rng.uniform(0.15, 0.85) * H
        nearest = int(np.argmin([(bx - cx) ** 2 + (by - cy) ** 2 for cx, cy in centres]))
        r = rng.uniform(0.012, 0.03) * W
        fields[nearest] = np.maximum(fields[nearest], 0.8 * np.exp(-(((xs - bx) / r) ** 2 + ((ys - by) / (r * 0.6)) ** 2)))

    stack = np.stack(fields)
    blobs = stack.max(axis=0)
    continent_of = stack.argmax(axis=0)
    del stack

    noise = fbm(rng, 5, 8, 4, 0.5) - 0.5
    coast_detail = fbm(rng, 6, 32, 16, 0.55) - 0.5
    elev = blobs * 0.85 + noise * 0.7 + coast_detail * 0.35
    edge = np.minimum.reduce([xs / W, 1 - xs / W, ys / H, 1 - ys / H])
    elev -= np.clip(1 - edge / 0.06, 0, 1) * 2.0
    sea_level = np.quantile(elev, 1 - LAND_FRACTION)
    land = elev > sea_level

    ridges = 1 - np.abs(fbm(rng, 6, 20, 10, 0.5) * 2 - 1)
    mountain_mask = np.clip((fbm(rng, 3, 8, 4) - 0.42) * 3, 0, 1)
    relief = (elev - sea_level) * 0.6 + (ridges ** 4) * mountain_mask * 0.6 + fbm(rng, 4, 96, 48) * 0.04
    height = np.where(land,
                      0.45 + 0.55 * np.clip(relief / max(relief[land].max(), 1e-6), 0, 1),
                      0.45 * np.clip(1 + (elev - sea_level) / (sea_level - elev.min()), 0, 1))
    height_img = (np.clip(height, 0, 1) * 255).astype(np.uint8)
    del relief, ridges, mountain_mask, noise, coast_detail, blobs

    # --- Countries: warped, weighted Voronoi regions within each continent ----
    land_counts = [int((land & (continent_of == c)).sum()) for c in range(CONTINENTS)]
    total_land = int(land.sum())
    seeds, seed_continent = [], []
    for c in range(CONTINENTS):
        want = max(3, round(TARGET_REGIONS * land_counts[c] / total_land))
        idx = np.argwhere(land & (continent_of == c))
        if len(idx) == 0:
            continue
        min_dist = np.sqrt(land_counts[c] / want) * 0.75
        placed = []
        for _ in range(20000):
            y, x = idx[rng.integers(len(idx))]
            if all((x - sx) ** 2 + (y - sy) ** 2 > min_dist ** 2 for sx, sy in placed):
                placed.append((x, y))
                if len(placed) >= want:
                    break
        seeds += placed
        seed_continent += [c] * len(placed)
    weights = rng.uniform(0, W * 0.012, len(seeds))
    wx = xs + (fbm(rng, 4, 32, 16) - 0.5) * 120
    wy = ys + (fbm(rng, 4, 32, 16) - 0.5) * 120
    del xs, ys

    best = np.full((H, W), np.inf, np.float32)
    owner = np.zeros((H, W), np.int32)
    for i, (sx, sy) in enumerate(seeds):
        d = np.sqrt((wx - sx) ** 2 + (wy - sy) ** 2) - weights[i]
        d[continent_of != seed_continent[i]] = np.inf   # never across the sea
        closer = d < best
        best[closer] = d[closer]
        owner[closer] = i + 1
    owner[~land] = 0
    del best, wx, wy

    # Merge tiny regions into the neighbour they share the longest border with.
    def neighbours_of(ids, n):
        mask = ids == n
        found = {}
        for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
            vals = np.roll(np.roll(ids, dy, 0), dx, 1)[mask]
            for v, cnt in zip(*np.unique(vals, return_counts=True)):
                if v not in (0, n):
                    found[int(v)] = found.get(int(v), 0) + int(cnt)
        return found

    while True:
        labels, counts = np.unique(owner[owner > 0], return_counts=True)
        small = [(cnt, int(lab)) for lab, cnt in zip(labels, counts) if cnt < total_land * MIN_REGION_SHARE]
        if not small:
            break
        _, n = min(small)
        nb = neighbours_of(owner, n)
        owner[owner == n] = max(nb, key=nb.get) if nb else 0

    # Renumber 1..N, west to east.
    remaining = [int(v) for v in np.unique(owner) if v > 0]
    remaining.sort(key=lambda v: seeds[v - 1][0])
    assert len(remaining) <= 255, "too many regions for an 8-bit ID map"
    ids = np.zeros((H, W), np.uint8)
    for new, old in enumerate(remaining, start=1):
        ids[owner == old] = new
    del owner

    # --- Region and continent data -------------------------------------------
    regions = []
    for n in range(1, len(remaining) + 1):
        mask = ids == n
        lx, ly, depth = label_point(mask)
        nb = neighbours_of(ids, n)
        coastal = False
        for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
            if (np.roll(np.roll(ids, dy, 0), dx, 1)[mask] == 0).any():
                coastal = True
                break
        regions.append({
            "index": n,
            "continent": int(seed_continent[remaining[n - 1] - 1]),
            "label": [round(lx / W, 4), round(ly / H, 4)],
            "label_radius": round(depth / W, 4),
            "area": round(int(mask.sum()) / total_land, 5),
            "neighbours": sorted(nb),
            "coastal": coastal,
        })
    continents = [{"id": c, "label": [round(cx / W, 4), round(cy / H, 4)],
                   "area": round(land_counts[c] / total_land, 4)} for c, (cx, cy) in enumerate(centres)]

    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(height_img, mode="L").save(OUT / "heightmap.png", optimize=True)
    Image.fromarray(ids, mode="L").save(OUT / "countries.png", optimize=True)
    (OUT / "map.json").write_text(json.dumps({
        "placeholder": True, "seed": seed, "width": W, "height": H,
        "land_fraction": LAND_FRACTION, "continents": continents, "regions": regions,
    }, indent=1))
    print(f"Wrote {len(regions)} regions on {CONTINENTS} continents to {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
