from PIL import Image, ImageDraw, ImageFont

SUPERSAMPLE = 2
PAPER = (244, 243, 238, 255)
SURFACE = (255, 255, 255, 255)
INK = (31, 30, 27, 255)
MUTED = (111, 107, 98, 255)
RULE = (177, 173, 161, 255)
ACCENT = (193, 95, 60, 255)
CLEAR = (0, 0, 0, 0)

SERIF = "InstrumentSerif-Regular.ttf"
SANS = "InstrumentSans-Regular.ttf"
MONO = "GeistMono-Regular.ttf"
MONO_BOLD = "GeistMono-Bold.ttf"


class Canvas:
    def __init__(self, width, height, fonts, ground=PAPER):
        self.size = (width, height)
        self.fonts = fonts
        self.image = Image.new("RGBA", (width * SUPERSAMPLE, height * SUPERSAMPLE), ground)
        self.draw = ImageDraw.Draw(self.image)

    def font(self, name, size):
        return ImageFont.truetype(str(self.fonts / name), size * SUPERSAMPLE)

    def box(self, points):
        return [value * SUPERSAMPLE for value in points]

    def text(self, xy, value, name, size, fill, anchor="ls"):
        self.draw.text(self.box(xy), value, font=self.font(name, size), fill=fill, anchor=anchor)

    def text_width(self, value, name, size):
        return self.draw.textlength(value, font=self.font(name, size)) / SUPERSAMPLE

    def line(self, points, fill, width):
        self.draw.line(self.box(points), fill=fill, width=width * SUPERSAMPLE, joint="curve")

    def polygon(self, points, fill):
        self.draw.polygon(self.box(points), fill=fill)

    def circle(self, center, radius, fill=None, outline=None, width=1):
        x, y = center
        bounds = self.box([x - radius, y - radius, x + radius, y + radius])
        self.draw.ellipse(bounds, fill=fill, outline=outline, width=width * SUPERSAMPLE)

    def arc(self, center, radius, start, end, fill, width):
        x, y = center
        bounds = self.box([x - radius, y - radius, x + radius, y + radius])
        self.draw.arc(bounds, start, end, fill=fill, width=width * SUPERSAMPLE)

    def panel(self, bounds, fill, outline, radius=18, width=2):
        self.draw.rounded_rectangle(
            self.box(bounds), radius=radius * SUPERSAMPLE, fill=fill, outline=outline, width=width * SUPERSAMPLE
        )

    def save(self, path):
        self.image.resize(self.size, Image.LANCZOS).save(path, optimize=True)
