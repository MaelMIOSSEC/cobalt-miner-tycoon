class_name UIPalette
extends RefCounted

## Palette centralisée — Maquette « Mine de Cobalt » (Style Moon Sweepers)
## Alignée sur les tokens CSS de maquettes_ui.html :
## - Surfaces dominantes : gris ardoise mat (#202226 / #1E2024 / #191B1E / #24272D / #1D2025)
## - Accents chantier : orange vif (#F58220), ambre (#F59E0B), or (#FBBF24)
## - Signature ressource : bleu cobalt électrique (#38BDF8 / #0284C7)
## - Sémantique : émeraude (#22C55E / #4ADE80), danger (#EF4444 / #F87171)

# --- Surfaces dominantes (gris ardoise mat) ---
const SLATE_BG: Color = Color(0.1255, 0.1333, 0.1490, 1.0)         # #202226
const SLATE_DARK: Color = Color(0.0980, 0.1059, 0.1176, 1.0)       # #191B1E
const SLATE_PANEL: Color = Color(0.1176, 0.1255, 0.1412, 0.96)     # rgba(30,32,36,0.96)
const SLATE_SECTION: Color = Color(0.1412, 0.1529, 0.1765, 1.0)    # #24272D
const SLATE_CARD: Color = Color(0.1529, 0.1647, 0.1882, 1.0)       # #272A30
const SLATE_ROW: Color = Color(0.1137, 0.1255, 0.1451, 1.0)        # #1D2025
const SLATE_HOVER: Color = Color(0.2196, 0.2314, 0.2588, 1.0)      # #383B42
const SLATE_BORDER: Color = Color(0.2275, 0.2471, 0.2784, 1.0)     # #3A3F47
const SLATE_BORDER_SOFT: Color = Color(0.2039, 0.2235, 0.2588, 1.0)# #343942
const SLATE_DIVIDER: Color = Color(0.1843, 0.2000, 0.2314, 1.0)    # #2F333B
const HUD_PILL_BG: Color = Color(0.1020, 0.1098, 0.1333, 0.86)     # rgba(26,28,34,0.86)

# Alias rétro-compatibles
const BG_DEEP: Color = Color(0.0784, 0.0863, 0.1020, 0.96)         # #14161A
const SURFACE_PANEL: Color = SLATE_PANEL
const SURFACE_HUD: Color = HUD_PILL_BG
const SURFACE_ELEVATED: Color = SLATE_ROW
const SURFACE_HOVER: Color = SLATE_HOVER
const SURFACE_INSET: Color = Color(0.0784, 0.0863, 0.1020, 0.98)   # #14161A
const OVERLAY_DIM: Color = Color(0.0549, 0.0627, 0.0784, 0.82)     # rgba(14,16,20,0.82)

# --- Accents chantier (Orange vif / Ambre / Or) ---
const HAZARD_ORANGE: Color = Color(0.9608, 0.5098, 0.1255, 1.0)    # #F58220
const AMBER: Color = Color(0.9608, 0.6196, 0.0431, 1.0)            # #F59E0B
const GOLD: Color = Color(0.9843, 0.7490, 0.1412, 1.0)             # #FBBF24
const GOLD_LIGHT: Color = Color(0.9922, 0.8784, 0.2784, 1.0)       # #FDE047

const COPPER_BRIGHT: Color = HAZARD_ORANGE
const COPPER_PRIMARY: Color = AMBER
const COPPER_DARK: Color = Color(0.4706, 0.2078, 0.0588, 1.0)      # #78350F
const COPPER_BORDER: Color = SLATE_BORDER
const COPPER_BORDER_SOFT: Color = SLATE_BORDER_SOFT

const AMBER_WARM: Color = GOLD
const AMBER_SOFT: Color = Color(0.9961, 0.9412, 0.5412, 1.0)       # #FEF08A
const AMBER_FILL: Color = AMBER
const AMBER_FILL_HOVER: Color = GOLD
const AMBER_FILL_PRESSED: Color = Color(0.8510, 0.4667, 0.0235, 1.0) # #D97706

# --- Signature Cobalt électrique ---
const COBALT_ELECTRIC: Color = Color(0.2196, 0.7412, 0.9725, 1.0)  # #38BDF8
const COBALT_GLOW: Color = Color(0.4902, 0.8275, 0.9882, 1.0)      # #7DD3FC
const COBALT_DEEP: Color = Color(0.0078, 0.5176, 0.7804, 1.0)      # #0284C7
const COBALT_FILL: Color = COBALT_DEEP
const COBALT_FILL_HOVER: Color = COBALT_ELECTRIC
const COBALT_FILL_PRESSED: Color = Color(0.0118, 0.4118, 0.6314, 1.0) # #0369A1

# --- Couleurs sémantiques ---
const SUCCESS: Color = Color(0.1333, 0.7725, 0.3686, 1.0)          # #22C55E
const SUCCESS_SOFT: Color = Color(0.2902, 0.8706, 0.5020, 1.0)     # #4ADE80
const SUCCESS_FILL: Color = Color(0.0863, 0.6392, 0.2902, 1.0)     # #16A34A
const SUCCESS_FILL_HOVER: Color = SUCCESS
const SUCCESS_FILL_PRESSED: Color = Color(0.0824, 0.5020, 0.2392, 1.0)

const WARNING: Color = AMBER

const URGENT: Color = Color(0.9373, 0.2667, 0.2667, 1.0)           # #EF4444
const URGENT_SOFT: Color = Color(0.9725, 0.4431, 0.4431, 1.0)      # #F87171
const URGENT_PINK: Color = Color(0.9882, 0.6471, 0.6471, 1.0)      # #FCA5A5
const URGENT_FILL: Color = Color(0.7255, 0.1098, 0.1098, 1.0)      # #B91C1C
const URGENT_FILL_HOVER: Color = URGENT
const URGENT_FILL_PRESSED: Color = Color(0.6000, 0.1059, 0.1059, 1.0)

# --- Typographie (contraste élevé) ---
const TEXT_PRIMARY: Color = Color(0.9529, 0.9569, 0.9647, 1.0)     # #F3F4F6
const TEXT_LIGHT: Color = Color(0.8980, 0.9059, 0.9216, 1.0)       # #E5E7EB
const TEXT_SECONDARY: Color = Color(0.7961, 0.8353, 0.8824, 1.0)   # #CBD5E1
const TEXT_MUTED: Color = Color(0.6118, 0.6392, 0.6863, 1.0)       # #9CA3AF
const TEXT_DIM: Color = Color(0.4902, 0.5216, 0.5765, 1.0)         # #7D8593
const TEXT_ON_ACCENT: Color = Color(0.0784, 0.0863, 0.1020, 1.0)   # #14161A

# --- Relief & ombres ---
const SHADOW_SOFT: Color = Color(0.0, 0.0, 0.0, 0.45)
const SHADOW_DEEP: Color = Color(0.0, 0.0, 0.0, 0.68)
const DIVIDER_COLOR: Color = SLATE_DIVIDER

# --- Métriques cohérentes ---
const RADIUS_SM: int = 6
const RADIUS_MD: int = 10
const RADIUS_LG: int = 14
const BORDER_THIN: int = 1
const BORDER_MED: int = 2

# --- Objectif Liberté ---
const FREEDOM_GOAL: int = 1000000
