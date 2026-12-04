# Porte de sortie de l'Aventure : planche de Gaël (à gauche 4 x 4 vignettes de la porte fermée, à droite 4 x 4 de la
# porte ouverte, lecture gauche -> droite, haut -> bas) -> assets/sprites/exit_closed.png et exit_open.png :
# une ligne de 16 vignettes de 128 px chacune, fond transparent.
# Le fond de la planche est un faux damier clair (opaque) : il est retiré par remplissage depuis les bords sur les
# pixels clairs et peu saturés ; le contour noir des portes arrête le remplissage. Toutes les vignettes sont
# recadrées sur une même taille, centrées sur leur propre boîte, pour que l'animation ne tremble pas.
#   python3 exit_door.py <planche.png> <dossier de sortie>
# Porte fermée remplacée (04/12) par la planche « porte barricadée » de Gaël (4 x 4 vignettes, fond déjà transparent) :
#   python3 exit_door.py --closed <planche barricadée.png> <dossier de sortie>   -> exit_closed.png seulement
import sys
from PIL import Image
import numpy as np
from scipy import ndimage

FR = 128
PAD = 0.03

CLOSED_ONLY = sys.argv[1] == '--closed'
if CLOSED_ONLY:
    sys.argv.pop(1)
COLS = 4 if CLOSED_ONLY else 8
if CLOSED_ONLY:
    # fond déjà transparent : on efface seulement le voile très léger autour des portes
    rgba = np.array(Image.open(sys.argv[1]).convert('RGBA'))
    rgba[..., 3] = np.where(rgba[..., 3] < 30, 0, rgba[..., 3])
    H, W = rgba.shape[:2]
    fg = ndimage.binary_fill_holes(rgba[..., 3] > 128)
else:
    src = np.array(Image.open(sys.argv[1]).convert('RGB')).astype(np.int16)
    H, W = src.shape[:2]
    lo, hi = src.min(-1), src.max(-1)
    light = (lo > 200) & (hi - lo < 30)
    lab, _ = ndimage.label(light)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(border))
    fg = ~bg
    fg = ndimage.binary_opening(fg, iterations=2)          # miettes du damier
    fg = ndimage.binary_fill_holes(fg)
    # alpha adouci sur le liseré (1 px) pour un bord propre après réduction
    alpha = ndimage.gaussian_filter(fg.astype(np.float32), 0.7)
    alpha = np.clip((alpha - 0.15) / 0.7, 0, 1)
    rgba = np.dstack([src.astype(np.uint8), (alpha * 255).astype(np.uint8)])

# composantes = portes (on ignore les petites taches)
comp, n = ndimage.label(fg)
boxes = []
for k, sl in enumerate(ndimage.find_objects(comp)):
    ys, xs = sl
    if (ys.stop - ys.start) * (xs.stop - xs.start) > 0.2 * (W / COLS) * (H / 4):
        boxes.append((xs.start, ys.start, xs.stop, ys.stop))
assert len(boxes) == COLS * 4, len(boxes)
side = max(max(b[2] - b[0], b[3] - b[1]) for b in boxes) * (1 + PAD)
def key(b):
    return (int((b[1] + b[3]) / 2 // (H / 4)), int((b[0] + b[2]) / 2 // (W / COLS)))
boxes.sort(key=key)
img = Image.fromarray(rgba, 'RGBA')
for half, name in (((0, 'exit_closed'),) if CLOSED_ONLY else ((0, 'exit_closed'), (1, 'exit_open'))):
    sheet = Image.new('RGBA', (FR * 16, FR))
    frames = [b for b in boxes if key(b)[1] // 4 == half]
    for k, b in enumerate(frames):
        cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
        cell = img.crop((round(cx - side / 2), round(cy - side / 2), round(cx + side / 2), round(cy + side / 2)))
        # réduction en alpha prémultiplié (pas de halo clair sur le bord)
        a = np.array(cell).astype(np.float32) / 255
        a[..., :3] *= a[..., 3:]
        small = np.stack([np.array(Image.fromarray((a[..., i] * 255).astype(np.uint8)).resize((FR, FR), Image.LANCZOS))
                          for i in range(4)], -1).astype(np.float32) / 255
        al = small[..., 3:]
        small[..., :3] = np.where(al > 0, small[..., :3] / np.maximum(al, 1e-4), 0)
        sheet.paste(Image.fromarray((np.clip(small, 0, 1) * 255).astype(np.uint8), 'RGBA'), (k * FR, 0))
    sheet.save(f'{sys.argv[2]}/{name}.png')
print('côté', side)
