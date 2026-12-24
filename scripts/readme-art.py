import argparse
from pathlib import Path

from readme_flow import draw_flow

ASSETS = Path(__file__).resolve().parent.parent / "docs" / "assets"


def main():
    parser = argparse.ArgumentParser(description="Draw the four flow diagrams of the README.")
    parser.add_argument("--fonts", type=Path, required=True, help="folder with Bangers-Regular.ttf and JetBrainsMono-ExtraBold.ttf")
    parser.add_argument("--out", type=Path, default=ASSETS)
    args = parser.parse_args()
    for stage in range(1, 5):
        draw_flow(args.fonts, stage, ASSETS, args.out / f"flow-{stage}.webp")


if __name__ == "__main__":
    main()
