class_name Palette
extends RefCounted
## The game's colours: a flat, dark operations-room interface (GDD section 28; replaces the paper look of section 14).
## The old names (PAPER, INK) are kept so older screens follow the new look:
## PAPER is now the panel colour and INK the text on it.

const BG := Color("#0f1216")           ## behind everything
const PANEL := Color("#191d23")        ## panels and cards
const PANEL_RAISED := Color("#222831") ## hover, headers, raised rows
const LINE := Color("#2e353f")         ## borders and rules
const TEXT := Color("#e3e1db")
const TEXT_DIM := Color("#8b919a")
const ACCENT := Color("#d9573f")       ## alerts, classification, the plot's red
const GOOD := Color("#6fbf73")
const GOLD := Color("#d8b45a")

const PAPER := PANEL
const PAPER_DARK := PANEL_RAISED
const INK := TEXT
const INK_FADED := TEXT_DIM
const NIGHT := BG                      ## coup-night operations map
