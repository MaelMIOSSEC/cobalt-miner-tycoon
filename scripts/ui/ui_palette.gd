class_name UIPalette
extends RefCounted

## Palette centralisée — Direction artistique « Industriel & Minier Chaleureux »
## Ambiance chantier d'extraction de cobalt tactile et rétro-industriel :
## - Surfaces dominantes : gris ardoise chaud & métal brossé sombre
## - Accents secondaires : cuivre brossé & ambre chaleureux
## - Signature ressource : bleu cobalt électrique
## - Sémantique : vert franc (gains/validations), ambre (attention), rouge-orangé (urgence/alerte/taxe)

# --- Surfaces dominantes (gris ardoise chaud & métal brossé sombre) ---
const BG_DEEP: Color = Color(0.082, 0.075, 0.071, 0.96)
const SURFACE_PANEL: Color = Color(0.145, 0.133, 0.125, 0.94)
const SURFACE_HUD: Color = Color(0.122, 0.114, 0.108, 0.84)
const SURFACE_ELEVATED: Color = Color(0.192, 0.176, 0.165, 0.96)
const SURFACE_HOVER: Color = Color(0.242, 0.220, 0.204, 0.98)
const SURFACE_INSET: Color = Color(0.098, 0.090, 0.085, 0.96)
const OVERLAY_DIM: Color = Color(0.055, 0.048, 0.044, 0.74)

# --- Accents secondaires (cuivre / bronze / ambre chaleureux) ---
const COPPER_BRIGHT: Color = Color(0.88, 0.56, 0.26, 1.0)
const COPPER_PRIMARY: Color = Color(0.76, 0.45, 0.21, 1.0)
const COPPER_DARK: Color = Color(0.42, 0.26, 0.14, 1.0)
const COPPER_BORDER: Color = Color(0.54, 0.36, 0.22, 0.86)
const COPPER_BORDER_SOFT: Color = Color(0.36, 0.28, 0.22, 0.72)

const AMBER_WARM: Color = Color(0.97, 0.75, 0.32, 1.0)
const AMBER_SOFT: Color = Color(0.95, 0.84, 0.58, 1.0)
const AMBER_FILL: Color = Color(0.78, 0.48, 0.16, 1.0)
const AMBER_FILL_HOVER: Color = Color(0.88, 0.57, 0.20, 1.0)
const AMBER_FILL_PRESSED: Color = Color(0.62, 0.36, 0.12, 1.0)

# --- Signature Cobalt électrique ---
const COBALT_ELECTRIC: Color = Color(0.20, 0.70, 1.0, 1.0)
const COBALT_GLOW: Color = Color(0.48, 0.86, 1.0, 1.0)
const COBALT_FILL: Color = Color(0.13, 0.40, 0.64, 1.0)
const COBALT_FILL_HOVER: Color = Color(0.18, 0.50, 0.78, 1.0)
const COBALT_FILL_PRESSED: Color = Color(0.10, 0.30, 0.48, 1.0)

# --- Couleurs sémantiques ---
# Vert franc : gains, vente, validations, recharge active
const SUCCESS: Color = Color(0.26, 0.80, 0.45, 1.0)
const SUCCESS_SOFT: Color = Color(0.56, 0.92, 0.68, 1.0)
const SUCCESS_FILL: Color = Color(0.15, 0.48, 0.28, 1.0)
const SUCCESS_FILL_HOVER: Color = Color(0.20, 0.60, 0.35, 1.0)
const SUCCESS_FILL_PRESSED: Color = Color(0.11, 0.36, 0.21, 1.0)

# Ambre alerte : précaution, seuil intermédiaire
const WARNING: Color = Color(0.96, 0.65, 0.20, 1.0)

# Rouge-orangé : urgence (taxe des geôliers, sac plein, rappel critique, danger, quitter)
const URGENT: Color = Color(0.94, 0.34, 0.18, 1.0)
const URGENT_SOFT: Color = Color(0.98, 0.56, 0.42, 1.0)
const URGENT_FILL: Color = Color(0.52, 0.18, 0.11, 1.0)
const URGENT_FILL_HOVER: Color = Color(0.66, 0.23, 0.14, 1.0)
const URGENT_FILL_PRESSED: Color = Color(0.40, 0.13, 0.08, 1.0)

# --- Typographie (contraste élevé & chaleureux) ---
const TEXT_PRIMARY: Color = Color(0.96, 0.93, 0.88, 1.0)
const TEXT_SECONDARY: Color = Color(0.77, 0.73, 0.67, 1.0)
const TEXT_MUTED: Color = Color(0.55, 0.52, 0.48, 1.0)
const TEXT_ON_ACCENT: Color = Color(0.10, 0.08, 0.06, 1.0)

# --- Relief & ombres ---
const SHADOW_SOFT: Color = Color(0.02, 0.015, 0.012, 0.48)
const SHADOW_DEEP: Color = Color(0.015, 0.010, 0.008, 0.65)
const DIVIDER_COLOR: Color = Color(0.48, 0.34, 0.22, 0.45)

# --- Métriques cohérentes ---
const RADIUS_SM: int = 5
const RADIUS_MD: int = 8
const RADIUS_LG: int = 12
const BORDER_THIN: int = 1
const BORDER_MED: int = 2
