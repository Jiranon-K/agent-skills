import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ASSETS = Path(__file__).resolve().parent.parent / "docs" / "assets"
BONE = (244, 243, 238)
WIDTHS = {"hero": 1600, "cast": 1600, "heading": 1500, "step": 800}


def key_out_green(image):
    pixels = np.asarray(image.convert("RGB")).astype(float)
    red, green, blue = pixels[..., 0], pixels[..., 1], pixels[..., 2]
    ceiling = np.maximum(red, blue)
    spill = green - ceiling
    alpha = 1 - np.clip((spill - 20) / 190, 0, 1)
    clean = pixels.copy()
    clean[..., 1] = np.minimum(green, ceiling + 4)
    clean = np.clip(clean / np.maximum(alpha, 0.35)[..., None], 0, 255)
    clean = np.where((alpha > 0.98)[..., None], np.dstack([red, np.minimum(green, ceiling + 20), blue]), clean)
    clean[..., 1] = np.minimum(clean[..., 1], np.maximum(clean[..., 0], clean[..., 2]))
    return Image.fromarray(np.dstack([clean, alpha * 255]).astype("uint8"))


def add_border(cutout, radius):
    padded = Image.new("RGBA", (cutout.width + radius * 4, cutout.height + radius * 4))
    padded.paste(cutout, (radius * 2, radius * 2))
    solid = padded.getchannel("A").point(lambda value: 255 if value > 140 else 0)
    edge = solid.filter(ImageFilter.GaussianBlur(radius)).point(lambda value: max(0, min(255, (value - 14) * 12)))
    border = Image.new("RGBA", padded.size, BONE + (0,))
    border.putalpha(edge)
    return Image.alpha_composite(border, padded)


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
    if kind == "step":
        result = place_in_square(result)
    width = WIDTHS[kind]
    result = result.resize((width, round(result.height * width / result.width)), Image.LANCZOS)
    result.save(folder / f"{source.stem}.webp", quality=80, method=6)


def main():
    parser = argparse.ArgumentParser(description="Cut the flat green out of a generated picture and save it as a transparent WebP.")
    parser.add_argument("pictures", type=Path, nargs="+")
    parser.add_argument("--out", type=Path, default=ASSETS)
    args = parser.parse_args()
    for picture in args.pictures:
        cut(picture, args.out)


if __name__ == "__main__":
    main()
