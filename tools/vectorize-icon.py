"""Trace a monochrome transparent icon into matching SVG and WPF vector paths."""
import argparse
from collections import defaultdict
from pathlib import Path
from xml.sax.saxutils import escape

from PIL import Image


def simplify(points, tolerance=1.0):
    if len(points) < 3:
        return points
    ax, ay = points[0]
    bx, by = points[-1]
    dx, dy = bx - ax, by - ay
    denominator = dx * dx + dy * dy
    farthest, distance = 0, 0
    for i, (x, y) in enumerate(points[1:-1], 1):
        t = max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / denominator)) if denominator else 0
        value = (x - ax - t * dx) ** 2 + (y - ay - t * dy) ** 2
        if value > distance:
            farthest, distance = i, value
    if distance <= tolerance * tolerance:
        return [points[0], points[-1]]
    return simplify(points[:farthest + 1], tolerance)[:-1] + simplify(points[farthest:], tolerance)


def trace(image):
    width, height = image.size
    alpha = image.getchannel('A')
    channel = alpha if alpha.getextrema()[0] < 255 else image.convert('L').point(lambda v: 255 if v < 128 else 0)
    pixels = channel.load()
    filled = {(x, y) for y in range(height) for x in range(width) if pixels[x, y] >= 128}
    edges = defaultdict(list)
    for x, y in sorted(filled, key=lambda p: (p[1], p[0])):
        if (x, y - 1) not in filled:
            edges[(x, y)].append((x + 1, y))
        if (x + 1, y) not in filled:
            edges[(x + 1, y)].append((x + 1, y + 1))
        if (x, y + 1) not in filled:
            edges[(x + 1, y + 1)].append((x, y + 1))
        if (x - 1, y) not in filled:
            edges[(x, y + 1)].append((x, y))
    loops = []
    while edges:
        start = next(iter(edges))
        point = start
        loop = [start]
        while True:
            destinations = edges[point]
            point_next = destinations.pop()
            if not destinations:
                del edges[point]
            point = point_next
            loop.append(point)
            if point == start:
                break
        if len(loop) < 5:
            continue
        split = max(range(1, len(loop) - 1), key=lambda i: (loop[i][0] - start[0]) ** 2 + (loop[i][1] - start[1]) ** 2)
        polygon = simplify(loop[:split + 1])[:-1] + simplify(loop[split:])[:-1]
        loops.append('M ' + ' L '.join(f'{x} {y}' for x, y in polygon) + ' Z')
    if not loops:
        raise ValueError('No visible icon contour found')
    return ' '.join(loops), len(loops)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('image', type=Path)
    parser.add_argument('output', type=Path, help='Output basename without extension')
    args = parser.parse_args()
    with Image.open(args.image) as source:
        image = source.convert('RGBA')
    geometry, loops = trace(image)
    width, height = image.size
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.with_suffix('.svg').write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 {width} {height}">\n'
        f'  <title>{escape(args.output.name)}</title>\n'
        f'  <path fill="#000000" fill-rule="evenodd" d="{geometry}"/>\n</svg>\n', encoding='utf-8')
    args.output.with_suffix('.xaml').write_text(
        '<DrawingImage xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation">\n'
        '  <DrawingImage.Drawing><DrawingGroup>\n'
        f'    <GeometryDrawing Brush="Transparent" Geometry="M 0 0 H {width} V {height} H 0 Z"/>\n'
        f'    <GeometryDrawing Brush="Black" Geometry="F0 {geometry}"/>\n'
        '  </DrawingGroup></DrawingImage.Drawing>\n</DrawingImage>\n', encoding='utf-8')
    print(f'{args.output.name}: {width}x{height}, {loops} closed contours; SVG + WPF vector written')


if __name__ == '__main__':
    main()
