class_name GameConfig
extends RefCounted
## Tous les réglages du jeu au même endroit (comme config.gd de VoltRiders).
## Les durées de la simulation sont en ticks entiers : la logique n'utilise jamais de float,
## pour que le téléphone et le serveur calculent exactement la même partie.
## Toute modification d'une constante de simulation impose d'incrémenter Net.PROTOCOL_VERSION (phase 4).

# --- Simulation -------------------------------------------------------------
const TICK_RATE := 20                          ## ticks logiques par seconde
const TICK_DT := 1.0 / TICK_RATE               ## durée d'un tick en secondes (affichage uniquement)
const MOVE_TICKS := 4                          ## ticks par case du mineur : 20 / 4 = 5 cases/s (CdC §6)
const FALL_TICKS := MOVE_TICKS                 ## ticks par case d'un rocher qui tombe : même vitesse que le mineur,
											   ## qui peut fuir vers le bas en creusant puis s'écarter
const FALL_GRACE_TICKS := 4                    ## délai avant la chute quand le soutien disparaît (0,2 s)
const CRYSTALS_FALL := true                    ## les cristaux tombent, roulent et tuent comme les rochers

# --- Ruée vers les cristaux (CdC §9) ----------------------------------------
const RUSH_DURATION_TICKS := 5 * 60 * TICK_RATE    ## 5 minutes
const RESPAWN_TICKS := 3 * TICK_RATE               ## réapparition après 3 s
const INVULNERABLE_TICKS := 2 * TICK_RATE          ## invulnérabilité 2 s
const MAX_PLAYERS := 4
const CAVE_WIDTH := 40
const CAVE_HEIGHT := 40

# --- Cristaux (CdC §8) : valeur par type -------------------------------------
const CRYSTAL_VALUES := {
	"sapphire": 1,
	"emerald": 3,
	"amethyst": 5,
	"ruby": 10,
	"sun_crystal": 25,
}

# --- Gadgets (CdC §11) -------------------------------------------------------
const START_SUPPORTS := 2
const START_DYNAMITE := 1
const SUPPORT_PICKUP_AMOUNT := 1                   ## supports gagnés en ramassant une caisse de supports
const DYNAMITE_PICKUP_AMOUNT := 1                  ## charges gagnées en ramassant une caisse de dynamite
const DYNAMITE_FUSE_TICKS := 2 * TICK_RATE
const DYNAMITE_RADIUS := 1                         ## 1 = zone 3 × 3
const DYNAMITE_DESTROYS_ROCKS := true

# --- Créatures (CdC §12) -------------------------------------------------------
const CREATURE_MOVE_TICKS := 6                     ## une case tous les 6 ticks (3,3 cases/s)
## Cristaux laissés par un papillon écrasé ou pris dans une explosion (codes Cell.Obj).
const BUTTERFLY_DROP: Array[int] = [4, 4, 3, 3, 3]   # 2 améthystes + 3 émeraudes = 19

# --- Magma (phase 5) : se propage dans la terre et le vide --------------------------
const MAGMA_CHECK_TICKS := 10                      ## la propagation est tentée toutes les 0,5 s
const MAGMA_GROW_PERCENT := 4                      ## chance qu'une case de magma s'étende, à chaque tentative
const MAGMA_FAST_TICKS := 90 * TICK_RATE           ## au bout de 90 s, le magma s'emballe…
const MAGMA_FAST_PERCENT := 10                     ## … et s'étend plus vite
const MAGMA_MAX_CELLS := 160                       ## au-delà, il durcit d'un coup en rochers
const MAGMA_COOL_OBJ := 3                          ## enfermé (plus rien à envahir), il refroidit en émeraudes (Cell.Obj)

# --- Mur magique : un objet qui tombe le traverse et change de nature (MagicWallSystem) ------------
const MAGIC_WALL_TICKS := 30 * TICK_RATE           ## actif 30 s après le premier passage, puis mur standard
const MAGIC_WALL_CRYSTAL := 2                      ## un rocher en ressort en saphir (Cell.Obj.SAPPHIRE)

# --- Phase 8 : gadgets spéciaux (caisse mystère « ? », un seul à la fois) ------------
const SHIELD_TICKS := 6 * TICK_RATE                ## Bouclier : invulnérable 6 s
const DRILL_LENGTH := 5                            ## Foreuse : galerie droite de 5 cases devant le mineur
const MAGNET_RADIUS := 3                           ## Aimant : ramasse les cristaux à 3 cases ou moins (carré 7 × 7)
const GADGET_WEIGHTS: Array[int] = [0, 3, 3, 3, 2] ## chances de tirage par Cell.Gadget (téléporteur plus rare)

# --- Phase 8 : créatures supplémentaires ------------------------------------------
const HUNTER_MOVE_TICKS := 8                       ## chasseur : 2,5 cases/s, plus lent qu'un mineur
const HUNTER_RANGE := 10                           ## il poursuit un mineur à 10 cases ou moins (Manhattan)
const MOLE_MOVE_TICKS := 10                        ## taupe : 2 cases/s, creuse la terre, inoffensive
const MOLE_TURN_PERCENT := 12                      ## chance de changer de direction à chaque pas

# --- Phase 8 : autres modes de jeu (CdC §10) ------------------------------------------
const MODES := ["rush", "race", "survival", "expedition"]   ## modes multijoueurs, dans l'ordre des menus
## Noms des modes, traduits à l'affichage (Lang.t, voir _i18n).
const MODE_NAMES := {"rush": "Ruée", "race": "Course", "survival": "Survie", "expedition": "Expédition",
	"adventure": "Aventure"}
const RACE_QUOTAS: Array[int] = [30, 50, 80, 120]  ## Course à l'extraction : butin à sécuriser
const RACE_QUOTA := 50
const SURVIVAL_LIVES := 3                          ## Survie : vies par mineur
const QUAKE_TICKS := 6 * TICK_RATE                 ## Survie : une secousse toutes les 6 s…
const QUAKE_ROCKS := 2                             ## … qui change 2 cases de terre en rochers…
const QUAKE_ROCKS_PER_MINUTE := 2                  ## … plus 2 par minute écoulée
const EXPEDITION_PERCENT := 45                     ## Expédition : quota d'équipe = 45 % des cristaux de la grotte
const ADVENTURE_LIVES := 3                         ## Aventure : vies par niveau

# --- Affichage -----------------------------------------------------------------
const CELL_PIXELS := 64                            ## taille d'une case à l'écran (avant mise à l'échelle)
const CAMERA_WIDTH_CELLS := 11                     ## cases visibles en largeur (réglable, CdC §16)
const PLAYER_COLORS: Array[Color] = [
	Color(0.10, 0.80, 1.00),   # P1 bleu cyan
	Color(1.00, 0.25, 0.25),   # P2 rouge
	Color(0.30, 0.90, 0.30),   # P3 vert
	Color(1.00, 0.85, 0.15),   # P4 jaune
]

# --- Réseau (phase 4, architecture de VoltRiders) -------------------------------
const DEFAULT_SERVER := "rockfall.coeffard.com"
const DEFAULT_PORT := 7780                         ## 7777 BlockFight, 7778 HyperRoll, 7779 VoltRiders


## Textes des constantes, pour l'outil d'extraction (tools/i18n_extract.gd) : traduits à l'affichage.
static func _i18n() -> void:
	Lang.mark("Ruée")
	Lang.mark("Course")
	Lang.mark("Survie")
	Lang.mark("Expédition")
