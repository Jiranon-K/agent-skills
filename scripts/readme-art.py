import argparse
from pathlib import Path

from readme_flow import draw_flow

ASSETS = Path(__file__).resolve().parent.parent / "docs" / "assets"


def main():
    parser = argparse.ArgumentParser(description="Draw the flow diagram of the README.")
    parser.add_argument("--fonts", type=Path, required=True, help="folder with MPLUSRounded1c-Black.ttf and JetBrainsMono-ExtraBold.ttf")
    parser.add_argument("--out", type=Path, default=ASSETS)
    args = parser.parse_args()
    draw_flow(args.fonts, ASSETS, args.out / "flow.webp")


if __name__ == "__main__":
    main()
