#!/usr/bin/env python3
"""Tests tools/import_azgaar.py on a small map in Azgaar's full-JSON layout (square cells).

    python3 tests/tools/test_import_azgaar.py
"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def fake_export():
    rng = np.random.default_rng(3)
    cx, cy, s = 120, 60, 10
    ys, xs = np.mgrid[0:cy, 0:cx]
    field = np.zeros((cy, cx))
    for bx, by, rx, ry in [(30, 30, 20, 16), (90, 28, 20, 16), (60, 54, 4, 3)]:
        field = np.maximum(field, np.exp(-(((xs - bx) / rx) ** 2 + ((ys - by) / ry) ** 2)))
    h = np.clip((field * 110).astype(int), 0, 100)
    land = h >= 20
    verts, vlist = {}, []

    def vid(x, y):
        if (x, y) not in verts:
            verts[(x, y)] = len(vlist)
            vlist.append({"i": len(vlist), "p": [x * s, y * s]})
        return verts[(x, y)]

    seeds = [(x, y) for y, x in zip(*np.nonzero(land))]
    rng.shuffle(seeds)
    seeds = seeds[:20]
    cells = []
    for y in range(cy):
        for x in range(cx):
            nb = [(y + dy) * cx + (x + dx) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))
                  if 0 <= x + dx < cx and 0 <= y + dy < cy]
            prov = 0
            if land[y, x] and not (55 <= x <= 65 and y >= 48):      # the islet has no province
                prov = int(np.argmin([(sx - x) ** 2 + (sy - y) ** 2 for sx, sy in seeds])) + 1
            cells.append({"i": y * cx + x, "v": [vid(x, y), vid(x + 1, y), vid(x + 1, y + 1), vid(x, y + 1)],
                          "c": nb, "p": [x * s + s / 2, y * s + s / 2], "h": int(h[y, x]),
                          "province": prov, "culture": (1 if x < 60 else 2) if land[y, x] else 0,
                          "state": (1 if x < 60 else 2) if land[y, x] else 0})
    provinces = [0] + [{"i": k, "name": f"Prov{k}", "state": 1} for k in range(1, 21)]
    return {
        "info": {"width": cx * s, "height": cy * s, "mapName": "Test"},
        "pack": {"cells": cells, "vertices": vlist, "provinces": provinces,
                 "cultures": [{"i": 0, "name": "Wildlands", "base": 1}, {"i": 1, "name": "Aquian", "base": 2},
                              {"i": 2, "name": "Dravish", "base": 5}],
                 "states": [{"i": 0, "name": "Neutrals"}, {"i": 1, "name": "Westmark"}, {"i": 2, "name": "Krasnia"}]},
        "nameBases": [{"name": n} for n in ["German", "English", "French", "Italian", "Castillian", "Ruthenian"]],
    }


def main():
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        (tmp / "export.json").write_text(json.dumps(fake_export()))
        (tmp / "world.json").write_text(json.dumps({
            "peoples": {"Aquian": {"name": "the Aquians", "adjective": "Aquian", "culture": "franco"}},
            "provinces": {"Prov3": {"name": "Proano"}},
            "anchors": {"western_superpower": "Westmark", "eastern_superpower": "Krasnia"},
        }))
        subprocess.run([sys.executable, str(ROOT / "tools" / "import_azgaar.py"), str(tmp / "export.json"),
                        "--world", str(tmp / "world.json"), "--out", str(tmp / "out")], check=True)
        m = json.loads((tmp / "out" / "map.json").read_text())
        rgb = np.array(Image.open(tmp / "out" / "countries.png")).astype(np.int32)
        ids = rgb[..., 0] + 256 * rgb[..., 1]          # province number = red + 256 x green
        terrain = Image.open(tmp / "out" / "terrain.png")
        heights = np.array(Image.open(tmp / "out" / "heightmap.png"))

        assert ids.shape == (2048, 4096) and heights.shape == (2048, 4096), "2:1 images"
        assert terrain.size == (2048, 1024) and terrain.mode == "RGB", "terrain texture at half size"
        regions = m["regions"]
        assert 1 <= len(regions) <= 21, len(regions)
        assert sorted(int(v) for v in np.unique(ids) if v) == [r["index"] for r in regions], "every province drawn"
        assert (heights[ids > 0] > 115).all() and (heights[ids == 0] <= 115).all(), "coastline kept exact"
        assert abs(sum(r["area"] for r in regions) - 1.0) < 0.01, "areas add up"
        assert len(m["continents"]) == 2, m["continents"]
        peoples = {p["id"]: p for p in m["peoples"]}
        assert peoples["aquian"]["name"] == "the Aquians" and peoples["aquian"]["culture"] == "franco"
        assert peoples["dravish"]["culture"] == "slavic", "style guessed from the Ruthenian name base"
        assert all(r["people"] in peoples for r in regions)
        assert any(r["name"] == "Proano" for r in regions), "renamed province"
        assert set(m["anchors"]) == {"western_superpower", "eastern_superpower"}
        assert not set(m["anchors"]["western_superpower"]) & set(m["anchors"]["eastern_superpower"])
        for r in regions:
            assert all(r["index"] in next(o for o in regions if o["index"] == n)["neighbours"] for n in r["neighbours"]), \
                "neighbours are mutual"
    print("import_azgaar: all checks passed")


if __name__ == "__main__":
    main()
