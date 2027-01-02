"""Fit copper heat jackets to the packed Blender frames, retaining their pivots."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parents[1] / 'overelevation/graphics'


def jacket(key):
    body = Image.open(ROOT / f'{key}.png').convert('RGBA')
    alpha = body.getchannel('A')
    copper = ImageOps.colorize(body.convert('L'), '#301921', '#ffedab', '#bc5b31')
    copper.putalpha(alpha)
    shell = Image.blend(body, copper, .76)
    lit = Image.new('RGBA', body.size)
    if key.startswith('tower'):
        top = alpha.getbbox()[1] + 47
        for x in (93, 162):
            tube = [(x+(-5 if x > 128 else 5), 151), (x, 145), (x, top), (128, top)]
            for w, color in [(11, '#302229'), (8, '#85442c'), (5, '#d3804d'), (2, '#ffc77b')]:
                ImageDraw.Draw(shell).line(tube, color, w, joint='curve')
            ImageDraw.Draw(lit).line(tube, '#ff962d', 7, joint='curve')
            ImageDraw.Draw(lit).line(tube, '#fff0a1', 3, joint='curve')
            for y in (top, 141):
                ImageDraw.Draw(shell).rectangle((x-6,y-3,x+6,y+3), '#654a38', '#dbb384')
    else:
        # Reuse the silhouette so rotated and foreshortened braces stay registered.
        lit = ImageOps.colorize(body.convert('L'), '#b22b0c', '#ffffad', '#ff9425')
        lit.putalpha(alpha)
    shell.save(ROOT / f'heated-{key}.png')
    glow = lit.filter(ImageFilter.GaussianBlur(4))
    glow.alpha_composite(lit)
    glow.save(ROOT / f'hot-{key}.png')


def icon(source, name):
    base = Image.open(ROOT / f'{source}.png').convert('RGBA')
    copper = ImageOps.colorize(base.convert('L'), '#291822', '#fff4bd', '#de7134')
    copper.putalpha(base.getchannel('A'))
    img = Image.blend(base, copper, .65)
    k = img.width // 64
    for x in (39, 46, 53):
        points = [(k*(x+dx),k*y) for dx,y in [(0,57),(-2,52),(2,46),(0,40)]]
        for width, color in [(7, '#39212b'), (4, '#fa6d1e'), (2, '#fff59c')]:
            ImageDraw.Draw(img).line(points, color, width*k, joint='curve')
    img.save(ROOT / f'heated-{name}.png')


if __name__ == '__main__':
    for path in sorted(ROOT.glob('frame-*.png')) + sorted(ROOT.glob('tower-*.png')):
        jacket(path.stem)
    for part in ('support', 'ramp'):
        icon(part, part)
    icon('elevation-1', 'platforms')
