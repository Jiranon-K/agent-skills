import math
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

SUPERSAMPLE = 2
BONE = (244, 243, 238)
PAPER = (247, 236, 214)
BLACK = (18, 16, 15)
ACCENT = (209, 88, 48)
MUSTARD = (226, 174, 40)
CLEAR = (0, 0, 0, 0)

LETTERING = "Bangers-Regular.ttf"
MONO = "JetBrainsMono-ExtraBold.ttf"


def add_border(cutout, radius):
    padded = Image.new("RGBA", (cutout.width + radius * 4, cutout.height + radius * 4))
    padded.paste(cutout, (radius * 2, radius * 2))
    solid = padded.getchannel("A").point(lambda value: 255 if value > 140 else 0)
    edge = solid.filter(ImageFilter.GaussianBlur(radius)).point(lambda value: max(0, min(255, (value - 14) * 12)))
    border = Image.new("RGBA", padded.size, BONE + (0,))
    border.putalpha(edge)
    return Image.alpha_composite(border, padded)


def torn_outline(bounds, slant, dice):
    left, top, right, bottom = bounds
    top_edge = [(x, top + slant * (1 - (x - left) / (right - left)) + dice.uniform(-5, 5)) for x in range(int(left), int(right), 26)]
    bottom_edge = [(x, bottom + slant * (1 - (x - left) / (right - left)) + dice.uniform(-5, 5)) for x in range(int(right), int(left), -26)]
    right_edge = [(right + dice.uniform(-2, 12), top + step * (bottom - top) / 5) for step in range(1, 5)]
    left_edge = [(left + dice.uniform(-12, 2), bottom + slant - step * (bottom - top) / 5) for step in range(1, 5)]
    return top_edge + right_edge + bottom_edge + left_edge


class Canvas:
    def __init__(self, width, height, fonts):
        self.fonts = fonts
        self.image = Image.new("RGBA", (width * SUPERSAMPLE, height * SUPERSAMPLE), CLEAR)
        self.draw = ImageDraw.Draw(self.image)

    def font(self, name, size):
        return ImageFont.truetype(str(self.fonts / name), size * SUPERSAMPLE)

    def scaled(self, points):
        return [(x * SUPERSAMPLE, y * SUPERSAMPLE) for x, y in points]

    def text(self, xy, value, name, size, fill, anchor="ms", outline=0):
        self.draw.text(self.scaled([xy])[0], value, font=self.font(name, size), fill=fill, anchor=anchor, stroke_width=outline * SUPERSAMPLE, stroke_fill=BLACK)

    def text_width(self, value, name, size):
        return self.draw.textlength(value, font=self.font(name, size)) / SUPERSAMPLE

    def logo(self, xy, value, size, anchor="ls"):
        x, y = xy
        for step in range(9, 0, -1):
            self.text((x + step, y + step), value, LETTERING, size, BLACK, anchor, outline=7)
        self.text(xy, value, LETTERING, size, PAPER, anchor, outline=7)

    def stroke(self, points, fill, width):
        scaled = self.scaled(points)
        self.draw.line(scaled, fill=fill, width=width * SUPERSAMPLE)
        radius = width * SUPERSAMPLE / 2
        for x, y in scaled:
            self.draw.ellipse([x - radius, y - radius, x + radius, y + radius], fill=fill)

    def polygon(self, points, fill):
        self.draw.polygon(self.scaled(points), fill=fill)

    def slab(self, bounds, fill, seed, edge=8, slant=0, texture=True):
        dice = random.Random(seed)
        outline = torn_outline(bounds, slant, dice)
        self.polygon([(x + 9, y + 11) for x, y in outline], BLACK)
        self.stroke([(x + 9, y + 11) for x, y in outline + outline[:1]], BLACK, edge)
        self.polygon(outline, fill)
        if texture:
            self.print_dots(outline, bounds, tuple(int(channel * 0.8) for channel in fill))
        self.stroke(outline + outline[:1], BLACK, edge)

    def print_dots(self, outline, bounds, fill):
        left, top, right, bottom = bounds
        mask = Image.new("L", self.image.size)
        ImageDraw.Draw(mask).polygon(self.scaled(outline), fill=255)
        dots = Image.new("RGBA", self.image.size, CLEAR)
        pen = ImageDraw.Draw(dots)
        for row, y in enumerate(range(int(top), int(bottom) + 14, 9)):
            for x in range(int(left) - 12 + (row % 2) * 5, int(right) + 14, 10):
                radius = 5 * max(0, (y - top) / (bottom - top) - 0.45) * SUPERSAMPLE
                if radius > 0.6:
                    pen.ellipse([x * SUPERSAMPLE - radius, y * SUPERSAMPLE - radius, x * SUPERSAMPLE + radius, y * SUPERSAMPLE + radius], fill=fill)
        self.image.paste(dots, (0, 0), Image.composite(dots.getchannel("A"), Image.new("L", mask.size), mask))

    def arrow(self, points, fill, has_head=True, width=13):
        (x1, y1), (x2, y2) = points[-2], points[-1]
        angle = math.atan2(y2 - y1, x2 - x1)

        def head(length, half, reach):
            tip = (x2 + reach * math.cos(angle), y2 + reach * math.sin(angle))
            back = (tip[0] - length * math.cos(angle), tip[1] - length * math.sin(angle))
            side = (half * math.sin(angle), -half * math.cos(angle))
            return [tip, (back[0] + side[0], back[1] + side[1]), (back[0] - side[0], back[1] - side[1])]

        shaft = points[:-1] + [(x2 - 24 * math.cos(angle), y2 - 24 * math.sin(angle))] if has_head else points
        self.stroke(shaft, BLACK, width + 12)
        if has_head:
            self.polygon(head(62, 38, 6), BLACK)
        self.stroke(shaft, fill, width)
        if has_head:
            self.polygon(head(41, 24, -6), fill)

    def picture(self, image, center, bottom, height):
        side = height * SUPERSAMPLE
        picture = image.resize((round(image.width * side / image.height), side), Image.LANCZOS)
        self.image.alpha_composite(picture, (round(center * SUPERSAMPLE - picture.width / 2), bottom * SUPERSAMPLE - side))

    def save(self, path):
        framed = add_border(self.image, 6 * SUPERSAMPLE)
        size = (framed.width // SUPERSAMPLE, framed.height // SUPERSAMPLE)
        framed.resize(size, Image.LANCZOS).save(path, quality=84, method=6)
