import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

from readme_canvas import add_border

ASSETS = Path(__file__).resolve().parent.parent / "docs" / "assets"
WIDTHS = {"hero": 1600, "cast": 1600, "heading": 1400, "button": 560}
TILE_WIDTH = 640


def key_out_green(image):
    pixels = np.asarray(image.convert("RGB")).astype(float)
    red, green, blue = pixels[..., 0], pixels[..., 1], pixels[..., 2]
    ceiling = np.maximum(red, blue)
    spill = green - ceiling
    ground = Image.fromarray(((spill > 150) * 255).astype("uint8"))
    near_ground = np.asarray(ground.filter(ImageFilter.MaxFilter(9))) > 0
    alpha = np.where(near_ground, 1 - np.clip((spill - 20) / 190, 0, 1), 1)
    clean = pixels / np.maximum(alpha, 0.35)[..., None]
    clean[..., 1] = np.where(near_ground, np.minimum(clean[..., 1], np.maximum(clean[..., 0], clean[..., 2])), green)
    seen_through_glass = np.clip((spill - 50) / 30, 0, 1) * ~near_ground
    clean[..., 2] += (green * 0.97 - blue) * seen_through_glass
    return Image.fromarray(np.dstack([np.clip(clean, 0, 255), alpha * 255]).astype("uint8"))


def place_in_square(image):
    side = max(image.size)
    square = Image.new("RGBA", (side, side))
    square.paste(image, ((side - image.width) // 2, side - image.height))
    return square


def cut(source, folder):
    cutout = key_out_green(Image.open(source))
    box = cutout.getchannel("A").point(lambda value: 255 if value > 140 else 0).getbbox()
    result = add_border(cutout.crop(box), 5)
    kind = source.stem.split("-")[0]
    if kind not in WIDTHS:
        result = place_in_square(result)
    width = WIDTHS.get(kind, TILE_WIDTH)
    result = result.resize((width, round(result.height * width / result.width)), Image.LANCZOS)
    result.save(folder / f"{source.stem}.webp", quality=84, method=6)


def main():
    parser = argparse.ArgumentParser(description="Cut the flat green out of a generated picture and save it as a transparent WebP.")
    parser.add_argument("pictures", type=Path, nargs="+")
    parser.add_argument("--out", type=Path, default=ASSETS)
    args = parser.parse_args()
    for picture in args.pictures:
        cut(picture, args.out)


if __name__ == "__main__":
    main()
