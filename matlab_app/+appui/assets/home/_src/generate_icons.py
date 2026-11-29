"""Homeで機能を開くボタンの透過PNGを生成する。生成時のみPillowが必要。"""

from pathlib import Path

from PIL import Image, ImageDraw


SIZE = 24
SUPERSAMPLING = 4
STROKE = 1.65
INK = (40, 77, 125, 255)


def scale(values):
    return tuple(round(value * SUPERSAMPLING) for value in values)


class Icon:
    def __init__(self):
        side = SIZE * SUPERSAMPLING
        self.image = Image.new("RGBA", (side, side))
        self.draw = ImageDraw.Draw(self.image)

    def line(self, *points):
        self.draw.line(
            [scale(point) for point in points],
            fill=INK,
            width=round(STROKE * SUPERSAMPLING),
            joint="curve",
        )
        for x, y in points:
            self.dot(x, y, STROKE / 2)

    def dot(self, x, y, radius):
        self.draw.ellipse(scale((x - radius, y - radius, x + radius, y + radius)), fill=INK)

    def outline(self, bounds, *, circle=False):
        shape = self.draw.ellipse if circle else self.draw.rectangle
        shape(scale(bounds), outline=INK, width=round(STROKE * SUPERSAMPLING))

    def arc(self, start, end):
        self.draw.arc(
            scale((4, 4, 20, 20)), start, end, fill=INK, width=round(STROKE * SUPERSAMPLING)
        )

    def save(self, destination):
        self.image.resize((SIZE, SIZE), Image.Resampling.LANCZOS).save(destination)


def data(icon):
    icon.line((6, 3), (14, 3), (18, 7), (18, 21), (6, 21), (6, 3))
    icon.line((14, 3), (14, 7), (18, 7))
    icon.line((12, 10), (12, 17))
    icon.line((9, 14), (12, 17), (15, 14))


def settings(icon):
    for y, knob in [(5, 9), (12, 16), (19, 11)]:
        icon.line((4, y), (knob - 3, y))
        icon.line((knob + 3, y), (20, y))
        icon.outline((knob - 2.5, y - 2.5, knob + 2.5, y + 2.5), circle=True)


def results(icon):
    icon.line((3.5, 5), (3.5, 20), (21, 20))
    for x, top in [(7, 13), (12, 9), (17, 5)]:
        icon.line((x, 17), (x, top), (x + 2, top), (x + 2, 17))


def wafer_map(icon):
    icon.outline((3.5, 3.5, 20.5, 20.5), circle=True)
    for y, columns in [(8.25, (9, 15)), (12, (6.5, 12, 17.5)), (15.75, (9, 15))]:
        for x in columns:
            icon.dot(x, y, 1)


def target(icon):
    icon.outline((6, 6, 18, 18), circle=True)
    icon.dot(12, 12, 1.2)
    icon.line((12, 3), (12, 8))
    icon.line((12, 16), (12, 21))
    icon.line((3, 12), (8, 12))
    icon.line((16, 12), (21, 12))


def high_order(icon):
    icon.line((4, 16), (4, 4), (16, 4))
    icon.outline((8, 8, 20, 20))
    icon.line((11, 16), (16, 11))
    icon.line((12.5, 11), (16, 11), (16, 14.5))


def mark_layout(icon):
    for x, y, horizontal, vertical in [(4, 4, 1, 1), (20, 4, -1, 1), (4, 20, 1, -1), (20, 20, -1, -1)]:
        icon.line((x + horizontal * 3, y), (x, y), (x, y + vertical * 3))
    for x, y in [(8, 8), (16, 8), (12, 12), (8, 16), (16, 16)]:
        icon.dot(x, y, 1.35)


def rotation(icon):
    icon.arc(203, 335)
    icon.arc(23, 155)
    icon.line((15.25, 8.75), (18.75, 9), (19.5, 5.5))
    icon.line((8.75, 15.25), (5.25, 15), (4.5, 18.5))


def main():
    output = Path(__file__).resolve().parent.parent
    icons = {
        "data": data,
        "settings": settings,
        "results": results,
        "map": wafer_map,
        "target": target,
        "highOrder": high_order,
        "markLayout": mark_layout,
        "rotation": rotation,
    }
    for name, draw_icon in icons.items():
        icon = Icon()
        draw_icon(icon)
        icon.save(output / f"{name}.png")


if __name__ == "__main__":
    main()
