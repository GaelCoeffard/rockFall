# Mur magique : planche d'étincelles de Gaël (4 x 4 vignettes d'une case, lecture gauche → droite, haut → bas)
# -> assets/sprites/magic_sparkle.png : une ligne de 16 vignettes de 128 px, fond transparent.
# Le voile de fond de la planche (alpha ~20-35, couleurs bruitées) est supprimé : seules restent les étincelles
# et leur halo, pour que le mur ressemble à un mur standard entre deux scintillements.
#   python3 magic_sparkle.py <planche.png> <sortie.png> [seuil bas]
# Planches : mur en sommeil -> magic_sparkle.png (seuil 42, voile marqué) ;
#            mur actif      -> magic_active.png  (seuil 12, fond déjà presque transparent).
import sys
from PIL import Image
import numpy as np

FR = 128
LOW, HIGH = (int(sys.argv[3]) if len(sys.argv) > 3 else 42), 200   # alpha d'origine : en dessous de LOW = transparent, au-dessus de HIGH = opaque

src = Image.open(sys.argv[1]).convert('RGBA')
W, H = src.width / 4, src.height / 4
sheet = Image.new('RGBA', (FR * 16, FR))
for k in range(16):
    x, y = (k % 4) * W, (k // 4) * H
    cell = src.crop((round(x), round(y), round(x + W), round(y + H))).resize((FR, FR), Image.LANCZOS)
    a = np.array(cell).astype(np.float32)
    al = np.clip((a[..., 3] - LOW) / (HIGH - LOW), 0, 1)
    a[..., 3] = al ** 1.2 * 255
    sheet.paste(Image.fromarray(a.astype(np.uint8), 'RGBA'), (k * FR, 0))
sheet.save(sys.argv[2])
