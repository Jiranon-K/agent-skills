import math

from readme_canvas import (
    ACCENT,
    INK,
    MONO,
    MONO_BOLD,
    MUTED,
    RULE,
    SANS,
    SERIF,
    SURFACE,
    Canvas,
)

WIDTH = 2400
HEIGHT = 900
BOX_WIDTH = 440
BOX_HEIGHT = 120
ROW_TOPS = (210, 520)
RETURN_Y = 790
RETURN_X = 120
RIGHT_RAIL = 2350

NODES = {
    "start": (0, 0, "/jk-loop:start", "You start a round", False, 1),
    "triage": (0, 1, "jk-loop:triage", "Routes each card", False, 1),
    "design": (0, 2, "jk-loop:design", "Proposes a spec", False, 2),
    "review": (0, 3, "/jk-loop:design-review", "You approve the design", True, 2),
    "next": (1, 0, "loop-next", "Starts the next round", False, 4),
    "work": (1, 1, "jk-loop:work", "Builds, opens the MR", False, 3),
    "verify": (1, 2, "loop-verifier", "PASS or FAIL per criterion", False, 3),
    "merge": (1, 3, "/jk-loop:merge-approved", "You merge a passed patch", True, 3),
}

TITLES = [
    "Triage reads your cards",
    "A card without a spec goes to a Designer",
    "A card with an approved spec goes to a Worker",
    "Every session ends by starting the next round",
]


def bounds(key):
    row, column = NODES[key][:2]
    left = 80 + column * 600
    top = ROW_TOPS[row]
    return (left, top, left + BOX_WIDTH, top + BOX_HEIGHT)


def middle_y(key):
    box = bounds(key)
    return (box[1] + box[3]) / 2


def across(source, target):
    return [(bounds(source)[2] + 12, middle_y(source)), (bounds(target)[0] - 10, middle_y(target))]


def edges():
    triage_x = bounds("triage")[0] + 40
    verify_x = (bounds("verify")[0] + bounds("verify")[2]) / 2
    work_x = bounds("work")[2] - 60
    row_two_top = ROW_TOPS[1]
    return [
        (1, across("start", "triage"), None, True),
        (2, across("triage", "design"), ("no spec yet", "above"), True),
        (2, across("design", "review"), ("package", "above"), True),
        (3, [(triage_x, bounds("triage")[3] + 4), (triage_x, row_two_top - 10)], ("approved spec", "right"), True),
        (3, across("work", "verify"), ("MR", "above"), True),
        (3, across("verify", "merge"), ("verdict", "above"), True),
        (3, [(verify_x, row_two_top - 4), (verify_x, row_two_top - 50), (work_x, row_two_top - 50), (work_x, row_two_top - 10)], ("FAIL: fix, verify again", "loop"), True),
        (4, [(bounds("review")[2] + 8, middle_y("review")), (RIGHT_RAIL, middle_y("review")), (RIGHT_RAIL, RETURN_Y)], None, False),
        (4, [(bounds("merge")[2] + 8, middle_y("merge")), (RIGHT_RAIL, middle_y("merge"))], None, False),
        (4, [(RIGHT_RAIL, RETURN_Y), (RETURN_X, RETURN_Y), (RETURN_X, bounds("next")[3] + 10)], ("each Designer and Worker calls loop-next when it ends", "bar"), True),
        (4, [(RETURN_X, bounds("next")[1] - 4), (RETURN_X, bounds("start")[3] + 10)], None, True),
    ]


def arrow_head(canvas, points, fill):
    (x1, y1), (x2, y2) = points[-2], points[-1]
    angle = math.atan2(y2 - y1, x2 - x1)
    back = (x2 - 18 * math.cos(angle), y2 - 18 * math.sin(angle))
    side = (10 * math.sin(angle), -10 * math.cos(angle))
    canvas.polygon([x2, y2, back[0] + side[0], back[1] + side[1], back[0] - side[0], back[1] - side[1]], fill)


def draw_edge(canvas, stage, edge):
    edge_stage, points, label, has_head = edge
    if edge_stage > stage:
        return
    fill = ACCENT if edge_stage == stage else INK
    canvas.line([value for point in points for value in point], fill, 3 if edge_stage == stage else 2)
    if has_head:
        arrow_head(canvas, points, fill)
    if label:
        draw_edge_label(canvas, points, label, fill)


def draw_edge_label(canvas, points, label, fill):
    text, place = label
    if place == "above":
        canvas.text(((points[0][0] + points[-1][0]) / 2, points[0][1] - 16), text, MONO, 20, MUTED, "ms")
    if place == "right":
        canvas.text((points[0][0] + 16, (points[0][1] + points[-1][1]) / 2 + 8), text, MONO, 20, MUTED, "ls")
    if place == "loop":
        canvas.text(((points[1][0] + points[2][0]) / 2, points[1][1] - 14), text, MONO, 20, fill, "ms")
    if place == "bar":
        canvas.text(((points[0][0] + points[1][0]) / 2, points[0][1] - 14), text, MONO, 20, fill, "ms")


def draw_node(canvas, stage, key):
    _, _, name, caption, is_gate, node_stage = NODES[key]
    if node_stage > stage:
        return
    left, top, right, bottom = bounds(key)
    center = (left + right) / 2
    is_new = node_stage == stage
    outline = ACCENT if is_gate or is_new else RULE
    canvas.panel((left, top, right, bottom), ACCENT if is_gate else SURFACE, outline, width=5 if is_new and not is_gate else 2)
    canvas.text((center, top + 70), name, MONO_BOLD, 28, SURFACE if is_gate else INK, "ms")
    canvas.text((center, bottom + 46), caption, SANS, 27, ACCENT if is_gate else MUTED, "ms")


def draw_legend(canvas):
    canvas.circle((92, 858), 12, fill=ACCENT)
    canvas.text((116, 867), "Only you", SANS, 25, MUTED)
    canvas.panel((300, 846, 324, 870), SURFACE, ACCENT, radius=5, width=4)
    canvas.text((338, 867), "New in this step", SANS, 25, MUTED)


def draw_flow(fonts, stage, path):
    canvas = Canvas(WIDTH, HEIGHT, fonts)
    canvas.text((80, 110), TITLES[stage - 1], SERIF, 64, INK)
    canvas.text((WIDTH - 80, 104), f"STEP {stage} OF 4", MONO, 24, MUTED, "rs")
    for edge in edges():
        draw_edge(canvas, stage, edge)
    for key in NODES:
        draw_node(canvas, stage, key)
    draw_legend(canvas)
    canvas.save(path)
