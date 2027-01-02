"""Pack the world renders at 64 px/tile without changing their common pivot."""
from pathlib import Path
import sys
from PIL import Image, ImageFilter

source = Path(sys.argv[1])
dest = Path(__file__).resolve().parents[1] / 'overelevation/graphics'
fixed = ['tower-1','tower-2','tower-3','hub','shoe']
rotated = ['belt','pipe','splitter','socket'] + [
    f'{role}-{slope}' for role in ('frame','pipe','belt') for slope in ('up','down')]
preview = Image.new('RGBA',(5*128,128*(len(rotated)+1)),'#585544')
for row,name in enumerate(rotated+[None]):
    for col,d in enumerate((0,4,8,12) if name else [4]*len(fixed)):
        key = f'{name}-{d}' if name else fixed[col]+'-4'
        frame = Image.open(source / f'{key}.png').convert('RGBA')
        assert frame.size == (512,512)
        left,top,right,bottom = frame.getbbox()
        assert min(left,top,512-right,512-bottom)>4,(key,frame.getbbox())
        frame = frame.resize((256,256), Image.Resampling.LANCZOS)
        sharp = frame.convert('RGB').filter(ImageFilter.UnsharpMask(1,105,4))
        sharp.putalpha(frame.getchannel('A'))
        sharp.save(dest / f'{key}.png', optimize=True)
        preview.alpha_composite(sharp.resize((128,128),Image.Resampling.LANCZOS),(col*128,row*128))
preview.save(source / 'sheet.png')
