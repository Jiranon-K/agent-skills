import argparse
from pathlib import Path

from readme_canvas import ACCENT, CLEAR, MONO_BOLD, SURFACE, Canvas
from readme_flow import draw_flow

LABEL_ON_ACCENT = (255, 255, 255, 255)


def draw_button(fonts, label, primary, path):
    canvas = Canvas(560, 128, fonts, CLEAR)
    fill = ACCENT if primary else SURFACE
    canvas.panel((6, 6, 554, 122), fill, ACCENT, radius=58, width=4)
    canvas.text((280, 76), label, MONO_BOLD, 32, LABEL_ON_ACCENT if primary else ACCENT, "ms")
    canvas.save(path)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--fonts", type=Path, required=True)
    parser.add_argument("--out", type=Path, default=Path(__file__).resolve().parent.parent / "docs" / "assets")
    args = parser.parse_args()
    draw_button(args.fonts, "INSTALL", True, args.out / "button-install.png")
    draw_button(args.fonts, "SEE THE LOOP", False, args.out / "button-loop.png")
    for stage in range(1, 5):
        draw_flow(args.fonts, stage, args.out / f"flow-{stage}.png")


if __name__ == "__main__":
    main()
