class_name LaneConstants

const LANE_WIDTH: float = 1280.0   # horizontal extent (spawn → base)
const LANE_HEIGHT: float = 360.0   # vertical height of the lane band
const LANE_MARGIN_TOP: float = 80.0    # x-offset for SpawnPoint from left
const LANE_MARGIN_BOTTOM: float = 80.0  # x-offset for Base from right
## Écart vertical entre deux lignes d'équipe dans le monde partagé (Phase 22).
## Assez grand pour qu'aucune portée (aggro Assassin 400, Mortier 350…) ne déborde
## d'une ligne à l'autre, et qu'une caméra centrée sur une ligne ne voie pas la voisine.
const LINE_SPACING: float = 1400.0
