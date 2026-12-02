# Making the World Map — Tools

**The world map comes from Azgaar.** The current world was generated with Azgaar's Fantasy Map
Generator ("continents" template, Azgaar seed 578824314, the map covering 70% of the globe from
about 68°N to 57°S, "world" culture set) and converted with `tools/import_azgaar.py`:
two large continents facing each other across a narrow strait, 554 provinces, 23 peoples, the
superpowers' heartlands at the far west and the far east, and real climates: taiga and tundra
in the north, temperate forest and steppe in the middle, savanna, desert and rainforest in the
south, a snow-capped range and sea ice.

To make another one automatically (needs Node, Playwright and network access to
azgaar.github.io):

```bash
node tools/azgaar_generate.js continents 0 mine '{"mapSize":70,"latitude":40}'
```

```bash
python3 tools/import_azgaar.py export_mine.json --out assets/map
```

The first command saves a screenshot (`azgaar_mine.png`) and the full export
(`export_mine.json`, about 75 MB, not kept in the repository). `mapSize` (percent of the globe
the map covers) and `latitude` set the climate: Azgaar's default puts a small map in the
tropics, which turns most of the land into desert and savanna.

Older alternatives, kept but no longer used: `tools/build_world_map.py` (an invented world
drawn from hand-written strokes) and `tools/build_earth_map.py` (real Earth from Natural
Earth data, cached in `tools/.cache/`).

**Decision: a hybrid world.** The map, its provinces and its peoples are made once;
the history, politics and people are generated each game (see the design document §3.1).

## Quick start
1. Make the map in Azgaar (https://azgaar.github.io/Fantasy-Map-Generator/): shape the land,
   then edit **provinces** (these become the game's provinces, at most 1023) and **cultures**
   (these become the game's peoples). States only matter for the two superpower anchors.
2. Save the map with **Save -> .map** and keep the `.map` file in `assets/map/source/`, so it
   can be reopened and edited later.
3. Export with **Tools -> Export -> Export to JSON -> Full**.
4. Optionally write `assets/map/source/world.json` (start from `tools/world_template.json`):
   peoples' names and naming styles, renamed provinces, and the anchors.
5. Convert:

   ```bash
   python3 tools/import_azgaar.py assets/map/source/my_world.json --world assets/map/source/world.json
   ```

6. Open Godot once so it re-imports the images, then start a game.

### What the converter does
- **Provinces:** Azgaar's provinces, numbered west to east. Land without a province joins the
  neighbouring province it touches most; an island with none becomes its own province, or
  joins the nearest one if it is tiny.
- **Peoples:** each province belongs to the Azgaar culture of most of its cells. Without
  `world.json` the people is named after the culture ("Aquian" -> "the Aquians") and its naming
  style (for generated person and place names) is guessed from the Azgaar name base: English
  -> anglo, French/Italian/Spanish -> franco, German/Nordic -> germanic, Ruthenian -> slavic,
  Greek/Hungarian -> balkan, Arabic/Turkish/Persian -> sarric, Nigerian/Swahili -> kwendan.
- **Continents:** connected land masses with at least 5% of the land; smaller islands belong to
  the nearest continent.
- **Heightmap:** Azgaar's heights, smoothed, with the coastline kept exact. The sea floor comes
  from the distance to the coast (a shallow shelf along every shore), so Azgaar's sea cells
  don't show as facets.
- **Province image (`countries.png`):** each pixel's province number = red + 256 x green.
- **Terrain texture (`terrain.png`, half size):** Azgaar's biomes painted in atlas colours
  (forest greens, steppe, savanna and desert yellows, taiga, tundra, glacier white), rock and
  snow on the highest ground, a deep-to-shallow sea gradient. The map shader lays the country
  colours over it as a wash; the Terrain map mode shows it alone.
- **Anchors without world.json:** the two largest states farthest apart; the western one
  becomes the Western superpower's heartland.
- **Anchors:** the provinces of the Azgaar state named in `world.json`.

### world.json
```json
{
  "peoples": {
    "Aquian": {"name": "the Aquians", "adjective": "Aquian", "culture": "franco"}
  },
  "provinces": {
    "Prov3": {"name": "Proano", "people": "Luari"}
  },
  "anchors": {
    "western_superpower": "Westmark",
    "eastern_superpower": "Krasnia"
  }
}
```
Keys under `peoples` and `provinces` are the names as they are in Azgaar; `people` under a
province is an Azgaar culture name. Naming styles: anglo, franco, germanic, slavic, balkan,
sarric, kwendan. Everything is optional.

### map.json (what the game reads)
On top of the fields listed further down, a hand-made map adds `name` and `people` to every
region, a `peoples` list (`id`, `name`, `adjective`, `culture`) and `anchors` (role -> list of
province numbers). A map without `peoples` (the placeholder) gets generated names and peoples.

---

# Background: the tools considered

We want one hand-made fictional world map: continents, countries (borders), capitals and
cities. The game then generates each country's details per run. This note lists tools that
can make it and how the map would get into Godot.

## Recommended: Azgaar's Fantasy Map Generator
**https://azgaar.github.io/Fantasy-Map-Generator/** (free, runs in the browser, open source)

- Generates a whole world from a seed: continents, oceans, rivers, biomes, **states
  (countries)**, provinces, cultures, religions and cities ("burgs").
- Everything is editable: redraw borders, merge or split states, move and rename cities,
  change coastlines, lock what you like and regenerate the rest.
- It looks like a fantasy map by default, but the style can be changed to a plain political
  map that suits a Cold War atlas.
- **Exports** that matter for us:
  - **GeoJSON** of states, provinces, cities, rivers and routes. This is the important one:
    the borders as polygons that code can read.
  - SVG and PNG images, as a background or reference.
  - Its own full `.map` file, so the map can be reopened and edited later. Keep this file in
    the repository.
- Check the project's licence and terms before shipping, but it is widely used for games and
  tabletop campaigns.

**Suggested workflow:**
1. Generate worlds until the shape feels right (a few continents, room for roughly 20–40 countries).
2. Edit states into the countries we want: size, borders, capitals. Name them freely; the
   game generates names per run anyway, so map names are only for us.
3. Save the `.map` file to `assets/map/` and export the states and cities as GeoJSON.
4. *(Superseded: the converter now reads Azgaar's full JSON export instead of GeoJSON; see
   Quick start.)*

## Other tools
| Tool | What it is | Good for |
|---|---|---|
| **Inkarnate** (inkarnate.com) | Browser map painter, free tier and paid | Beautiful artistic maps; but images only, no border data |
| **Wonderdraft** | Desktop map painter, one-time purchase | Artistic maps with hand-drawn style; images only |
| **Worldographer** | Desktop hex-map world builder | Hex-based worlds; less suited to political borders |
| **QGIS** (qgis.org) | Free, professional geographic software | Cleaning up or editing GeoJSON borders exported from Azgaar |
| **Inkscape** (inkscape.org) | Free vector drawing program | Editing the exported SVG for the final look |

The artistic tools make pretty pictures but not data the game can use for borders and clicks,
so they are better for a final art pass than as the source of the map.

## What the game needs (the three files)
The renderer is built. Right now it uses a **placeholder** generated by
`tools/generate_placeholder_map.py`: 4096×2048 pixels, 5 continents, 84 countries, island
chains. Countries never cross the sea, and each label sits at the point deepest inside its
country. To use the real map, replace these three files in
`assets/map/`:

| File | Format | What it is |
|---|---|---|
| `heightmap.png` | Greyscale PNG, 2:1 (e.g. 4096×2048; up to 8192×4096) | Elevation: brighter = higher. Sea can be darker. Drives the relief shading. |
| `countries.png` | Greyscale PNG, same size | The **country ID map**: every pixel's value is its region number (1, 2, 3 ... up to 255); **0 = sea**. No anti-aliasing: hard pixel edges only. |
| `map.json` | JSON | `land_fraction`, `continents` (`id`, `label`, `area`) and one entry per region: `index`, `continent`, `label` (x, y from 0 to 1: where the name goes), `label_radius` (room for the label, share of map width), `area` (share of all land), `neighbours`, `coastal`. |

`tools/import_azgaar.py` writes all three from an Azgaar full JSON export (see Quick start).

Important: the `.import` files next to the PNGs keep them **lossless, without mipmaps, and
without 3D compression**. Godot would otherwise compress the ID map and scramble the
country numbers. Keep those settings if the files are replaced.

## How the map is drawn
`ui/world_map/world_map.gdshader`, on a flat plane viewed by a tilted 3D camera:
1. **Relief:** the slope of the heightmap, lit from the north-west (hillshading).
2. **Country colour:** looked up per region from a small palette texture the game rewrites
   whenever colours change (map modes: political, blocs, stability). Laid over the relief at
   about 70%, so the mountains show through.
3. **Borders and coastlines:** wherever a neighbouring pixel belongs to another region.
4. **Hatching:** diagonal red stripes over countries flagged in the palette (currently:
   stability below 35, "unrest").
5. **Labels:** `Label3D` nodes lying on the map, letter-spaced capitals, sized to the country.

## How the map fits the engine
- Each map region is a **province**. A country can hold several provinces (the 500-year history
  decides which), so `countries.png` stores provinces, not countries; the game colours every
  province of a country the same and draws faint lines between them.
- The map gives **fixed geography**: country shapes, neighbours, capitals, coasts.
- The `WorldGenerator` uses those slots (`MapData`): the two largest regions that do not
  border each other become the superpowers, a mid-sized region becomes the home country, and
  every region gets a generated country (name, regime, bloc, leader) each run.
