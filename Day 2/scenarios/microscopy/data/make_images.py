# Makes the synthetic microscopy images in input/ and one damaged image in broken/.
# You do not need to run it: the images are already here. To make them again:
#   python3 make_images.py   (needs numpy and Pillow)
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).parent
SIZE = 128
rng = np.random.default_rng(42)  # fixed seed: the same images every time


def make_image(cells):
    """A dark background with `cells` round bright spots of random size and brightness."""
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    img = np.full((SIZE, SIZE), 20.0)
    for _ in range(cells):
        cy, cx = rng.uniform(6, SIZE - 6, size=2)
        radius = rng.uniform(2.5, 5)
        brightness = rng.uniform(140, 230)
        img = np.maximum(img, brightness * np.exp(-((y - cy) ** 2 + (x - cx) ** 2) / (2 * radius**2)))
    img += rng.normal(0, 3, img.shape)  # a little camera noise
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))


(HERE / "input").mkdir(exist_ok=True)
(HERE / "broken").mkdir(exist_ok=True)
for name, cells in [("cells1", 12), ("cells2", 25), ("cells3", 40)]:
    make_image(cells).save(HERE / "input" / f"{name}.png")

# A damaged file: only the first half of a valid PNG, as after a failed upload.
make_image(20).save(HERE / "broken" / "cells4.png")
damaged = (HERE / "broken" / "cells4.png").read_bytes()
(HERE / "broken" / "cells4.png").write_bytes(damaged[: len(damaged) // 2])
