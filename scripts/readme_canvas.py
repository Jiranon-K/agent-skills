import math

from PIL import Image, ImageDraw, ImageFilter, ImageFont

SUPERSAMPLE = 2
WHITE = (255, 255, 255)
PLUM = (74, 52, 64)
SKY = (140, 200, 232)
CORAL = (240, 138, 112)
BUTTER = (247, 215, 116)
CLEAR = (0, 0, 0, 0)

ROUNDED = "MPLUSRounded1c-Black.ttf"
MONO = "JetBrainsMono-ExtraBold.ttf"


def add_border(cutout, radius):
    padded = Image.new("RGBA", (cutout.width + radius * 4, cutout.height + radius * 4))
    padded.paste(cutout, (radius * 2, radius * 2))
    solid = padded.getchannel("A").point(lambda value: 255 if value > 140 else 0)
    edge = solid.filter(ImageFilter.GaussianBlur(radius)).point(lambda value: max(0, min(255, (value - 14) * 12)))
    border = Image.new("RGBA", padded.size, WHITE + (0,))
    border.putalpha(edge)
    return Image.alpha_composite(border, padded)


class Canvas:
    def __init__(self, width, height, fonts):
        self.fonts = fonts
        self.image = Image.new("RGBA", (width * SUPERSAMPLE, height * SUPERSAMPLE), CLEAR)
        self.draw = ImageDraw.Draw(self.image)

    def font(self, name, size):
        return ImageFont.truetype(str(self.fonts / name), size * SUPERSAMPLE)

    def scaled(self, points):
        return [(x * SUPERSAMPLE, y * SUPERSAMPLE) for x, y in points]

    def text(self, xy, value, name, size, fill=PLUM):
        self.draw.text(self.scaled([xy])[0], value, font=self.font(name, size), fill=fill, anchor="ms")

    def text_width(self, value, name, size):
        return self.draw.textlength(value, font=self.font(name, size)) / SUPERSAMPLE

    def card(self, bounds, fill, radius=30, lift=10, width=6):
        left, top, right, bottom = [value * SUPERSAMPLE for value in bounds]
        drop = lift * SUPERSAMPLE
        self.draw.rounded_rectangle((left, top + drop, right, bottom + drop), radius * SUPERSAMPLE, fill=PLUM)
        self.draw.rounded_rectangle((left, top, right, bottom), radius * SUPERSAMPLE, fill=fill, outline=PLUM, width=width * SUPERSAMPLE)

    def stroke(self, points, fill, width):
        scaled = self.scaled(points)
        self.draw.line(scaled, fill=fill, width=width * SUPERSAMPLE)
        radius = width * SUPERSAMPLE / 2
        for x, y in scaled:
            self.draw.ellipse([x - radius, y - radius, x + radius, y + radius], fill=fill)

    def arrow(self, points, fill, has_head=True, width=12):
        (x1, y1), (x2, y2) = points[-2], points[-1]
        angle = math.atan2(y2 - y1, x2 - x1)
        wings = [(x2 + 26 * math.cos(angle + turn), y2 + 26 * math.sin(angle + turn)) for turn in (2.4, -2.4)]
        for color, thickness in ((PLUM, width + 12), (fill, width)):
            self.stroke(points, color, thickness)
            if has_head:
                self.stroke([wings[0], (x2, y2), wings[1]], color, thickness)

    def picture(self, image, center, bottom, height):
        side = height * SUPERSAMPLE
        picture = image.resize((round(image.width * side / image.height), side), Image.LANCZOS)
        self.image.alpha_composite(picture, (round(center * SUPERSAMPLE - picture.width / 2), bottom * SUPERSAMPLE - side))

    def save(self, path):
        framed = add_border(self.image, 6 * SUPERSAMPLE)
        size = (framed.width // SUPERSAMPLE, framed.height // SUPERSAMPLE)
        framed.resize(size, Image.LANCZOS).save(path, quality=86, method=6)
