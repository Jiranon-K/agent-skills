import argparse
import math
from pathlib import Path

from readme_canvas import (
    ACCENT,
    ACCENT_DEEP,
    CLEAR,
    INK,
    MONO,
    MONO_BOLD,
    MUTED,
    PAPER,
    RULE,
    SANS,
    SERIF,
    SERIF_ITALIC,
    SURFACE,
    Canvas,
    repo_stats,
)
from readme_flow import draw_flow

STATIONS = [
    ("TRIAGE", False),
    ("DESIGN", False),
    ("YOU: REVIEW", True),
    ("BUILD", False),
    ("VERDICT", False),
    ("YOU: MERGE", True),
]
HEADINGS = {
    "install": "Install",
    "loop": "How the Loop works",
    "gates": "What keeps it safe",
    "inside": "What is inside",
    "faq": "Questions",
}
BAND_WHITE = (255, 255, 255, 255)
BAND_SOFT = (248, 226, 214, 255)


def on_circle(center, radius, degrees):
    angle = math.radians(degrees)
    return (center[0] + radius * math.cos(angle), center[1] + radius * math.sin(angle))


def draw_rings(canvas, center):
    for index, radius in enumerate((100, 145, 190)):
        canvas.circle(center, radius, outline=RULE, width=1)
        count = 40 * (index + 2)
        for step in range(count):
            if (step * 7 + index) % 5 == 0:
                continue
            canvas.circle(on_circle(center, radius, step * 360 / count), 2, fill=RULE)
    for degrees in range(0, 360, 3):
        outer = 282 if degrees % 15 == 0 else 272
        canvas.line([*on_circle(center, 262, degrees), *on_circle(center, outer, degrees)], RULE, 1)


def draw_orbit(canvas, center):
    canvas.arc(center, 235, -90, 210, ACCENT, 5)
    for degrees in range(214, 270, 6):
        canvas.circle(on_circle(center, 235, degrees), 2, fill=RULE)
    for index, (label, is_gate) in enumerate(STATIONS):
        degrees = -90 + index * 60
        draw_station(canvas, on_circle(center, 235, degrees), is_gate)
        draw_station_label(canvas, on_circle(center, 318, degrees), degrees, label, is_gate)
    canvas.text(center, "loop", SERIF_ITALIC, 64, INK, "mm")


def draw_station(canvas, point, is_gate):
    if is_gate:
        canvas.circle(point, 22, fill=PAPER, outline=ACCENT, width=2)
        canvas.circle(point, 12, fill=ACCENT)
        return
    canvas.circle(point, 11, fill=SURFACE, outline=INK, width=3)


def draw_station_label(canvas, point, degrees, label, is_gate):
    horizontal = math.cos(math.radians(degrees))
    anchor = "lm" if horizontal > 0.3 else "rm" if horizontal < -0.3 else "mm"
    canvas.text(point, label, MONO, 22, ACCENT if is_gate else INK, anchor)


def draw_hero(fonts, path):
    canvas = Canvas(2400, 1100, fonts)
    draw_rings(canvas, (1830, 400))
    draw_orbit(canvas, (1830, 400))
    canvas.text((100, 150), "CLAUDE CODE SETUP  ·  ONE REPO  ·  ONE INSTALL SCRIPT", MONO, 24, MUTED)
    canvas.text((96, 290), "Agents design and build.", SERIF, 84, INK)
    canvas.text((96, 392), "You approve the design.", SERIF, 84, ACCENT)
    canvas.text((96, 494), "You merge the patch.", SERIF, 84, ACCENT)
    canvas.polygon([0, 640, 2400, 830, 2400, 1100, 0, 1100], ACCENT)
    canvas.text((88, 880), "agent-skills", SERIF, 220, BAND_WHITE)
    canvas.text((100, 1002), "Skills, agents, rules, and the Loop that takes", SANS, 38, BAND_SOFT)
    canvas.text((100, 1054), "a ticket to a verified merge request.", SANS, 38, BAND_SOFT)
    for index, (number, label) in enumerate(repo_stats()):
        left = 1500 + index * 220
        canvas.text((left, 1000), number, SERIF, 96, BAND_WHITE)
        canvas.text((left + 2, 1042), label.upper(), MONO, 21, BAND_SOFT)
    canvas.save(path)


def draw_icon(canvas, kind, center):
    x, y = center
    if kind == "install":
        canvas.line([x, y - 52, x, y + 14], INK, 7)
        canvas.polygon([x, y + 30, x - 22, y + 4, x + 22, y + 4], INK)
        canvas.line([x - 46, y + 8, x - 46, y + 46, x + 46, y + 46, x + 46, y + 8], INK, 7)
    if kind == "loop":
        canvas.arc(center, 44, -60, 250, INK, 7)
        canvas.circle(on_circle(center, 44, -90), 13, fill=ACCENT)
        canvas.circle(on_circle(center, 44, 90), 9, fill=INK)
    if kind == "gates":
        canvas.arc((x, y - 14), 28, 180, 360, INK, 8)
        canvas.line([x - 28, y - 14, x - 28, y + 2], INK, 8)
        canvas.line([x + 28, y - 14, x + 28, y + 2], INK, 8)
        canvas.panel((x - 46, y, x + 46, y + 60), ACCENT, ACCENT, radius=10)
        canvas.circle((x, y + 26), 8, fill=SURFACE)
    if kind == "inside":
        for offset in (-34, 0, 34):
            canvas.panel((x - 48, y + offset - 13, x + 48, y + offset + 13), SURFACE, INK, radius=8, width=6)
    if kind == "faq":
        canvas.text((x, y + 6), "?", SERIF, 150, INK, "mm")


def draw_heading(fonts, kind, title, path):
    canvas = Canvas(1600, 264, fonts, CLEAR)
    canvas.polygon([0, 48, 1600, 0, 1600, 216, 0, 264], ACCENT)
    canvas.polygon([0, 252, 1600, 204, 1600, 216, 0, 264], ACCENT_DEEP)
    canvas.text((88, 186), title, SERIF, 124, BAND_WHITE)
    canvas.circle((1440, 128), 100, fill=SURFACE, outline=ACCENT_DEEP, width=6)
    draw_icon(canvas, kind, (1440, 128))
    canvas.save(path)


def draw_button(fonts, label, primary, path):
    canvas = Canvas(560, 128, fonts, CLEAR)
    fill = ACCENT if primary else SURFACE
    canvas.panel((6, 6, 554, 122), fill, ACCENT, radius=58, width=4)
    canvas.text((280, 76), label, MONO_BOLD, 32, BAND_WHITE if primary else ACCENT, "ms")
    canvas.save(path)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--fonts", type=Path, required=True)
    parser.add_argument("--out", type=Path, default=Path(__file__).resolve().parent.parent / "docs" / "assets")
    args = parser.parse_args()
    draw_hero(args.fonts, args.out / "hero.png")
    for kind, title in HEADINGS.items():
        draw_heading(args.fonts, kind, title, args.out / f"heading-{kind}.png")
    draw_button(args.fonts, "INSTALL", True, args.out / "button-install.png")
    draw_button(args.fonts, "SEE THE LOOP", False, args.out / "button-loop.png")
    for stage in range(1, 5):
        draw_flow(args.fonts, stage, args.out / f"flow-{stage}.png")


if __name__ == "__main__":
    main()
