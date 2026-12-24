from PIL import Image, ImageEnhance

from readme_canvas import ACCENT, BLACK, LETTERING, MONO, MUSTARD, PAPER, Canvas

WIDTH = 2460
HEIGHTS = (715, 715, 1335, 1465)
LEFT = 40
PITCH = 610
SLAB_WIDTH = 500
SLAB_HEIGHT = 150
PICTURE_HEIGHT = 290
ROW_TOPS = (440, 1010)
RAIL_X = 2420
FAIL_Y = 1257
RETURN_Y = 1360

NODES = {
    "start": (0, 0, "/jk-loop:start", "You start a round", False, 1, "scene-start"),
    "triage": (0, 1, "jk-loop:triage", "Routes each card", False, 1, "step-triage"),
    "design": (0, 2, "jk-loop:design", "Proposes a spec", False, 2, "step-design"),
    "review": (0, 3, "/jk-loop:design-review", "You approve the design", True, 2, "scene-review"),
    "next": (1, 0, "loop-next", "Starts the next round", False, 4, "scene-next"),
    "work": (1, 1, "jk-loop:work", "Builds, opens the MR", False, 3, "step-work"),
    "verify": (1, 2, "loop-verifier", "PASS or FAIL per criterion", False, 3, "step-verify"),
    "merge": (1, 3, "/jk-loop:merge-approved", "You merge a passed patch", True, 3, "step-merge"),
}

TITLES = [
    "Triage reads your cards",
    "A card without a spec goes to a Designer",
    "A card with an approved spec goes to a Worker",
    "Every session ends by starting the next round",
]


def bounds(key):
    row, column = NODES[key][:2]
    left = LEFT + column * PITCH
    return (left, ROW_TOPS[row], left + SLAB_WIDTH, ROW_TOPS[row] + SLAB_HEIGHT)


def across(source, target):
    left, right = bounds(source), bounds(target)
    y = (left[1] + left[3]) / 2 + 4
    return [(left[2] + 28, y), (right[0] - 18, y)]


def edges():
    triage_x = bounds("triage")[0] + 45
    next_x = bounds("next")[0] + 45
    fail_from = bounds("verify")[0] + 250
    fail_to = bounds("work")[0] + 250
    row_one = ROW_TOPS[0] + SLAB_HEIGHT
    row_two = ROW_TOPS[1] + SLAB_HEIGHT
    review_y = ROW_TOPS[0] + 79
    merge_y = ROW_TOPS[1] + 79
    slab_right = bounds("merge")[2] + 26
    above_one = ROW_TOPS[0] - 45
    above_two = ROW_TOPS[1] - 45
    return [
        (1, across("start", "triage"), None, True),
        (2, across("triage", "design"), ("no spec yet", (LEFT + 2 * PITCH - 55, above_one)), True),
        (2, across("design", "review"), ("package", (LEFT + 3 * PITCH - 55, above_one)), True),
        (3, [(triage_x, row_one + 30), (triage_x, ROW_TOPS[1] - 18)], ("approved spec", (triage_x + 75, row_one + 62)), True),
        (3, across("work", "verify"), ("MR", (LEFT + 2 * PITCH - 55, above_two)), True),
        (3, across("verify", "merge"), ("verdict", (LEFT + 3 * PITCH - 55, above_two)), True),
        (3, [(fail_from, row_two + 28), (fail_from, FAIL_Y), (fail_to, FAIL_Y), (fail_to, row_two + 26)], ("FAIL: fix, verify again", ((fail_from + fail_to) / 2, FAIL_Y)), True),
        (4, [(slab_right, review_y), (RAIL_X, review_y), (RAIL_X, merge_y)], None, False),
        (4, [(slab_right, merge_y), (RAIL_X, merge_y), (RAIL_X, RETURN_Y), (next_x, RETURN_Y), (next_x, row_two + 26)], ("each Designer and Worker calls loop-next when it ends", (WIDTH / 2, RETURN_Y)), True),
        (4, [(next_x, ROW_TOPS[1] - 14), (next_x, row_one + 26)], None, True),
    ]


def draw_tag(canvas, text, center):
    x, y = center
    half = canvas.text_width(text, LETTERING, 38) / 2 + 20
    canvas.slab((x - half, y - 25, x + half, y + 25), BLACK, text, edge=4, texture=False)
    canvas.text((x, y + 14), text, LETTERING, 38, PAPER)


def draw_node(canvas, stage, key, pictures):
    _, _, name, caption, is_gate, node_stage, picture = NODES[key]
    left, top, right, bottom = bounds(key)
    center = (left + right) / 2
    is_new = node_stage == stage
    image = Image.open(pictures / f"{picture}.webp").convert("RGBA")
    if not is_new:
        image = ImageEnhance.Contrast(ImageEnhance.Color(image).enhance(0)).enhance(1.15)
    canvas.picture(image, center, top + 14, PICTURE_HEIGHT)
    canvas.slab((left, top, right, bottom), ACCENT if is_gate else MUSTARD if is_new else PAPER, key, slant=10)
    canvas.text((center, top + 68), name, MONO, 33, PAPER if is_gate else BLACK, outline=5 if is_gate else 0)
    canvas.text((center, top + 126), caption, LETTERING, 43, PAPER if is_gate else BLACK, outline=5 if is_gate else 0)


def draw_legend(canvas, y):
    for x, fill, text in ((LEFT, ACCENT, "Only you"), (LEFT + 250, MUSTARD, "New in this step")):
        width = canvas.text_width(text, LETTERING, 34) + 36
        canvas.slab((x, y - 24, x + width, y + 24), fill, text, edge=5, texture=False)
        canvas.text((x + width / 2, y + 13), text, LETTERING, 34, PAPER if fill == ACCENT else BLACK, outline=4 if fill == ACCENT else 0)


def draw_flow(fonts, stage, pictures, path):
    canvas = Canvas(WIDTH, HEIGHTS[stage - 1], fonts)
    canvas.logo((LEFT, 108), TITLES[stage - 1], 104)
    canvas.logo((WIDTH - 40, 104), f"{stage} / 4", 84, "rs")
    shown = [edge for edge in edges() if edge[0] <= stage]
    for key in NODES:
        if NODES[key][5] <= stage:
            draw_node(canvas, stage, key, pictures)
    for edge_stage, points, _, has_head in shown:
        canvas.arrow(points, ACCENT if edge_stage == stage else PAPER, has_head)
    for _, _, label, _ in shown:
        if label:
            draw_tag(canvas, *label)
    draw_legend(canvas, HEIGHTS[stage - 1] - 40)
    canvas.save(path)
