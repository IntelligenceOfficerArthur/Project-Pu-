#!/usr/bin/env python3
"""Generates a PLACEHOLDER world map until the hand-made map exists.

Outputs (in assets/map/):
  heightmap.png   8-bit greyscale elevation (brighter = higher). Used for relief shading.
  countries.png   8-bit "country ID map": pixel value = region number (1..N), 0 = sea.
  map.json        region data: label position, area, neighbours, coastal.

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
W, H = 2048, 1024
LAND_FRACTION = 0.33
TARGET_REGIONS = 26
MIN_REGION_SHARE = 0.004      # regions smaller than this share of land are merged away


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


def main():
    seed = int(sys.argv[1]) if len(sys.argv) > 1 else 1978
    rng = np.random.default_rng(seed)

    # --- Elevation ----------------------------------------------------------
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
    # Continents: a few large soft blobs, broken up by noise at several scales.
    blobs = np.zeros((H, W), np.float32)
    for _ in range(5):
        cx, cy = rng.uniform(0.22, 0.78) * W, rng.uniform(0.3, 0.7) * H
        rx, ry = rng.uniform(0.1, 0.17) * W, rng.uniform(0.14, 0.26) * H
        blobs = np.maximum(blobs, np.exp(-(((xs - cx) / rx) ** 2 + ((ys - cy) / ry) ** 2)))
    continents = fbm(rng, 5, 4, 2, 0.5) - 0.5
    coast_detail = fbm(rng, 6, 16, 8, 0.55) - 0.5
    elev = blobs * 0.8 + continents * 0.9 + coast_detail * 0.45
    # Safety margin so no land touches the map edges.
    edge = np.minimum.reduce([xs / W, 1 - xs / W, ys / H, 1 - ys / H])
    elev -= np.clip(1 - edge / 0.08, 0, 1) * 2.0
    sea_level = np.quantile(elev, 1 - LAND_FRACTION)
    land = elev > sea_level

    ridges = 1 - np.abs(fbm(rng, 6, 10, 5, 0.5) * 2 - 1)
    mountain_mask = np.clip((fbm(rng, 3, 4, 2) - 0.4) * 3, 0, 1)
    relief = (elev - sea_level) * 0.6 + (ridges ** 4) * mountain_mask * 0.6 + fbm(rng, 5, 48, 24) * 0.04
    height = np.where(land,
                      0.45 + 0.55 * np.clip(relief / max(relief[land].max(), 1e-6), 0, 1),
                      0.45 * np.clip(1 + (elev - sea_level) / (sea_level - elev.min()), 0, 1))
    height_img = (np.clip(height, 0, 1) * 255).astype(np.uint8)

    # --- Countries: warped, weighted Voronoi regions on land -----------------
    land_idx = np.argwhere(land)
    min_dist = W * 0.055
    seeds = []
    for _ in range(20000):
        y, x = land_idx[rng.integers(len(land_idx))]
        if all((x - sx) ** 2 + (y - sy) ** 2 > min_dist ** 2 for sx, sy in seeds):
            seeds.append((x, y))
        if len(seeds) >= TARGET_REGIONS:
            break
    weights = rng.uniform(0, W * 0.03, len(seeds))
    warp_x = (fbm(rng, 4, 16, 8) - 0.5) * 70
    warp_y = (fbm(rng, 4, 16, 8) - 0.5) * 70
    wx, wy = xs + warp_x, ys + warp_y

    def assign(active):
        best = np.full((H, W), np.inf, np.float32)
        owner = np.zeros((H, W), np.int32)
        for i in active:
            sx, sy = seeds[i]
            d = np.sqrt((wx - sx) ** 2 + (wy - sy) ** 2) - weights[i]
            closer = d < best
            best[closer] = d[closer]
            owner[closer] = i + 1
        return np.where(land, owner, 0)

    active = list(range(len(seeds)))
    owner = assign(active)
    while True:
        counts = {i: int((owner == i + 1).sum()) for i in active}
        smallest = min(active, key=lambda i: counts[i])
        if counts[smallest] >= land.sum() * MIN_REGION_SHARE:
            break
        active.remove(smallest)
        owner = assign(active)

    # Renumber 1..N, ordered west to east for readability.
    active.sort(key=lambda i: seeds[i][0])
    ids = np.zeros((H, W), np.uint8)
    for new, old in enumerate(active, start=1):
        ids[owner == old + 1] = new

    # --- Region data ---------------------------------------------------------
    regions = []
    total_land = int(land.sum())
    for n in range(1, len(active) + 1):
        mask = ids == n
        py, px = np.nonzero(mask)
        cx, cy = px.mean(), py.mean()
        k = np.argmin((px - cx) ** 2 + (py - cy) ** 2)  # region pixel nearest the centroid
        neighbours, coastal = set(), False
        for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
            shifted = np.roll(np.roll(ids, dy, 0), dx, 1)
            touching = shifted[mask]
            neighbours |= set(int(v) for v in np.unique(touching) if v not in (0, n))
            coastal = coastal or bool((touching == 0).any())
        regions.append({
            "index": n,
            "label": [round(float(px[k]) / W, 4), round(float(py[k]) / H, 4)],
            "area": round(len(px) / total_land, 4),
            "neighbours": sorted(neighbours),
            "coastal": coastal,
        })

    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(height_img, mode="L").save(OUT / "heightmap.png", optimize=True)
    Image.fromarray(ids, mode="L").save(OUT / "countries.png", optimize=True)
    (OUT / "map.json").write_text(json.dumps({
        "placeholder": True, "seed": seed, "width": W, "height": H, "regions": regions,
    }, indent=1))
    print(f"Wrote {len(regions)} regions to {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
