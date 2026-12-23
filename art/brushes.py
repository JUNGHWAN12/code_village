"""Brush strokes for the lawn and tufts of grass for the feet of the toys. No 3D here, only noise and bristles."""
import numpy as np
from PIL import Image

SCREEN = 84.0       # stroke sizes are pixels of a screen with 84 px cells
STROKE_SCALE = 2    # strokes are painted at twice that size
ROWS = 24
MARGIN = 4

# name: (length from, to), (width from, to), how ragged the end is
BRUSHES = {
    "brush_big": ((60, 116), (15, 25), 0.30),
    "brush_mid": ((38, 66), (10, 16), 0.30),
    "brush_small": ((14, 26), (4, 7), 0.50),
    "brush_sand": ((18, 34), (7, 10), 0.30),
    "brush_wet": ((24, 44), (7, 11), 0.30),
}
TUFT_GREENS = ["#7FA85B", "#8DB568", "#98BC70", "#759E50", "#A6C67E"]
TUFT_WIDTHS = [0.22, 0.32, 0.44, 0.58]      # in cells


def stroke(length, width, dry, rng):
    """Opacity of one brush stroke lying along x: a round start, bristle streaks, a ragged dry end."""
    w, h = max(8, int(length)), max(5, int(width))
    y = np.linspace(-1, 1, h)
    x = np.arange(w)[None, :]
    bristles = max(5, h // 3)
    at = np.linspace(-1, 1, bristles)
    hair = np.interp(y, at, rng.random(bristles))[:, None]
    end = w * (1 - dry * np.interp(y, at, rng.random(bristles)))[:, None]
    head = (h / 2) * (1 - np.sqrt(np.clip(1 - y ** 2, 0, 1)))[:, None] + np.interp(y, at, rng.random(bristles) * 5)[:, None]
    body = np.clip((1 - np.abs(y) ** 6) * 2.2, 0, 1)[:, None]
    along = 1 - 0.35 * np.clip(x / w, 0, 1) * (1 - hair)
    return body * (0.66 + 0.34 * hair) * along * np.clip((x - head) / 2, 0, 1) * np.clip((end - x) / 6, 0, 1)


def brush_sheet(name):
    """White strokes, one per row. The game colours and turns them. Returns picture and info."""
    lengths, widths, dry = BRUSHES[name]
    rng = np.random.default_rng(list(BRUSHES).index(name) + 7)
    k = STROKE_SCALE
    w, row = lengths[1] * k + 2 * MARGIN, widths[1] * k + 2 * MARGIN
    alpha = np.zeros((row * ROWS, w), np.float32)
    for i in range(ROWS):
        s = stroke(rng.uniform(*lengths) * k, rng.uniform(*widths) * k, dry, rng)
        x, y = (w - s.shape[1]) // 2, row * i + (row - s.shape[0]) // 2
        alpha[y:y + s.shape[0], x:x + s.shape[1]] = s
    px = np.full((*alpha.shape, 4), 255, np.uint8)
    px[..., 3] = (alpha * 255 + 0.5).astype(np.uint8)
    # foot: the middle of the first stroke; every next row is h / rows further down
    return Image.fromarray(px, "RGBA"), {"foot": [w / 2, row / 2], "cell": SCREEN * k, "rows": ROWS}


def tuft(i, cell):
    """A few painted blades of grass. The foot is the middle of the ground line."""
    rng = np.random.default_rng(40 + i)
    k = cell / SCREEN
    width = TUFT_WIDTHS[i] * cell
    im = Image.new("RGBA", (int(width + 16 * k), int(26 * k)), (0, 0, 0, 0))
    ground = im.height - 5 * k
    for x in np.arange(0, width, 2.6 * k):
        if rng.random() < 0.22:
            continue
        blade = stroke(rng.uniform(9, 17) * k, rng.uniform(3.0, 4.6) * k, 0.45, rng)
        blade = Image.fromarray((blade * 255).astype(np.uint8)).rotate(90 + rng.normal(0, 16), Image.BICUBIC, expand=True)
        c = TUFT_GREENS[rng.integers(len(TUFT_GREENS))]
        c = np.array([int(c[j:j + 2], 16) for j in (1, 3, 5)]) + rng.normal(0, 4)
        layer = Image.new("RGBA", blade.size, (*(int(v) for v in c), 0))
        layer.putalpha(blade)
        left = 8 * k + x + rng.normal(0, 1.5) * k - blade.width / 2
        bottom = ground + rng.uniform(-1.5, 2.5) * k
        im.alpha_composite(layer, (int(np.clip(left, 1, im.width - blade.width - 1)), int(max(1, bottom - blade.height))))
    return im, {"foot": [im.width / 2, ground], "cell": cell}
