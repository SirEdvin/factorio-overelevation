"""Pack Blender renders: python3 art/pack.py DIR (requires Pillow)."""
from pathlib import Path
import sys
from PIL import Image, ImageFilter

source = Path(sys.argv[1])
dest = Path(__file__).resolve().parents[1] / 'overelevation/graphics'
dest.mkdir(exist_ok=True)
for name in ['support', 'ramp', 'elevation-1', 'elevation-2', 'elevation-3']:
    image = Image.open(source / f'{name}.png').convert('RGBA')
    box = image.getbbox()
    assert min(box[:2]) > 3 and max(box[2:]) < image.width-3, (name, box)
    size = 256 if name.startswith('elevation') else 64
    image = image.crop(box)
    image.thumbnail((int(size*.9),)*2, Image.Resampling.LANCZOS)
    sharp = image.convert('RGB').filter(ImageFilter.UnsharpMask(1, 120, 3))
    sharp.putalpha(image.getchannel('A'))
    x, y = (size-image.width)//2, (size-image.height)//2
    canvas = Image.new('RGBA', (size, size))
    canvas.paste((0, 0, 0, 200), (x+size//64, y+size//64, x+size//64+image.width,
                 y+size//64+image.height), image.getchannel('A'))
    canvas = canvas.filter(ImageFilter.GaussianBlur(size/128))
    canvas.alpha_composite(sharp, (x, y))
    assert min(canvas.getbbox()[:2]) > 0 and max(canvas.getbbox()[2:]) < size
    canvas.save(dest / f'{name}.png')
