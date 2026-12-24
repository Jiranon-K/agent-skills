from PIL import Image

from readme_canvas import BUTTER, CORAL, MONO, PLUM, ROUNDED, SKY, WHITE, Canvas

WIDTH = 2460
HEIGHT = 1370
LEFT = 30
PITCH = 610
CARD_WIDTH = 500
CARD_HEIGHT = 150
PICTURE_HEIGHT = 380
ROW_TOPS = (380, 980)
RAIL_X = 2420
FAIL_Y = 1208
RETURN_Y = 1310

NODES = {
    "start": (0, 0, "/jk-loop:start", "You start", True, "scene-start"),
    "triage": (0, 1, "jk-loop:triage", "Sorts the cards", False, "step-triage"),
    "design": (0, 2, "jk-loop:design", "Writes a spec", False, "step-design"),
    "review": (0, 3, "/jk-loop:design-review", "You approve", True, "scene-review"),
    "next": (1, 0, "loop-next", "Next round", False, "scene-next"),
    "work": (1, 1, "jk-loop:work", "Builds it", False, "step-work"),
    "verify": (1, 2, "loop-verifier", "Tests it", False, "step-verify"),
    "merge": (1, 3, "/jk-loop:merge-approved", "You merge", True, "step-merge"),
}


def bounds(key):
    row, column = NODES[key][:2]
    left = LEFT + column * PITCH
    return (left, ROW_TOPS[row], left + CARD_WIDTH, ROW_TOPS[row] + CARD_HEIGHT)


def across(source, target):
    left, right = bounds(source), bounds(target)
    y = (left[1] + left[3]) / 2 + 5
    return [(left[2] + 24, y), (right[0] - 24, y)]


def edges():
    triage_x = bounds("triage")[0] + 50
    next_x = bounds("next")[0] + 50
    fail_from = bounds("verify")[0] + 250
    fail_to = bounds("work")[0] + 250
    row_one = ROW_TOPS[0] + CARD_HEIGHT
    row_two = ROW_TOPS[1] + CARD_HEIGHT
    review_y = ROW_TOPS[0] + 80
    merge_y = ROW_TOPS[1] + 80
    card_right = bounds("merge")[2] + 20
    return [
        (across("start", "triage"), SKY, True),
        (across("triage", "design"), SKY, True),
        (across("design", "review"), SKY, True),
        ([(triage_x, row_one + 34), (triage_x, ROW_TOPS[1] - 26)], SKY, True),
        (across("work", "verify"), SKY, True),
        (across("verify", "merge"), SKY, True),
        ([(fail_from, row_two + 32), (fail_from, FAIL_Y), (fail_to, FAIL_Y), (fail_to, row_two + 36)], CORAL, True),
        ([(card_right, review_y), (RAIL_X, review_y), (RAIL_X, merge_y)], BUTTER, False),
        ([(card_right, merge_y), (RAIL_X, merge_y), (RAIL_X, RETURN_Y), (next_x, RETURN_Y), (next_x, row_two + 36)], BUTTER, True),
        ([(next_x, ROW_TOPS[1] - 22), (next_x, row_one + 36)], BUTTER, True),
    ]


def tags():
    gap = LEFT + 2 * PITCH - 55
    return [
        ("no spec", (gap, ROW_TOPS[0] - 50), SKY),
        ("spec", (gap + PITCH, ROW_TOPS[0] - 50), SKY),
        ("spec approved", (LEFT + PITCH + 125, ROW_TOPS[0] + CARD_HEIGHT + 62), SKY),
        ("MR", (gap, ROW_TOPS[1] - 50), SKY),
        ("PASS", (gap + PITCH, ROW_TOPS[1] - 50), SKY),
        ("FAIL: fix it", (LEFT + 1.5 * PITCH + 250, FAIL_Y), CORAL),
        ("every session starts the next round", (WIDTH / 2, RETURN_Y), BUTTER),
    ]


def draw_tag(canvas, text, center, fill):
    x, y = center
    half = canvas.text_width(text, ROUNDED, 34) / 2 + 26
    canvas.card((x - half, y - 29, x + half, y + 29), fill, radius=29, lift=5, width=5)
    canvas.text((x, y + 13), text, ROUNDED, 34)


def draw_node(canvas, key, pictures):
    _, _, name, caption, is_yours, picture = NODES[key]
    left, top, right, bottom = bounds(key)
    center = (left + right) / 2
    image = Image.open(pictures / f"{picture}.webp").convert("RGBA")
    canvas.picture(image, center, top + 12, PICTURE_HEIGHT)
    canvas.card((left, top, right, bottom), CORAL if is_yours else WHITE)
    canvas.text((center, top + 66), caption, ROUNDED, 52)
    canvas.text((center, top + 118), name, MONO, 31, PLUM)


def draw_flow(fonts, pictures, path):
    canvas = Canvas(WIDTH, HEIGHT, fonts)
    for key in NODES:
        draw_node(canvas, key, pictures)
    for points, fill, has_head in edges():
        canvas.arrow(points, fill, has_head)
    for tag in tags():
        draw_tag(canvas, *tag)
    canvas.save(path)
