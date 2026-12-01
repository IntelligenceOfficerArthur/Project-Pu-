# Making the World Map — Tools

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
4. I write a Godot importer that reads the GeoJSON and builds clickable country shapes
   (polygons), capital markers and the data the generator needs (which countries border
   which, coast or landlocked, size).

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

## How the map fits the engine
- The map gives **fixed geography**: country shapes, neighbours, capitals, coasts.
- The `WorldGenerator` will then use those slots instead of creating countries out of nothing:
  one becomes the home country, two become superpowers, the rest get regimes, blocs, leaders
  and names generated per run.
