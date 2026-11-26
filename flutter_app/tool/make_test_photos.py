"""Writes two synthetic JPEG test photos for the end-to-end tests (no real user data):

  exif.jpg  - with an EXIF GPS position (31.5204 N, 74.3587 E), like a phone photo
  plain.jpg - without any metadata, like a browser camera capture

Run with the AI service's Python (it has Pillow):  python -I make_test_photos.py <out-dir>
"""
import sys
from fractions import Fraction

from PIL import Image, ImageDraw


def dms(value):
    deg = int(value)
    minutes_full = (value - deg) * 60
    minutes = int(minutes_full)
    seconds = round((minutes_full - minutes) * 60, 4)
    return (Fraction(deg), Fraction(minutes), Fraction(seconds).limit_denominator(10000))


def road(size=(1280, 960)):
    img = Image.new('RGB', size, (96, 96, 100))
    d = ImageDraw.Draw(img)
    for x in range(0, size[0], 160):
        d.rectangle([x + 40, size[1] // 2 - 8, x + 120, size[1] // 2 + 8], fill=(240, 240, 240))
    d.ellipse([500, 600, 820, 760], fill=(40, 38, 36))
    return img


out = sys.argv[1]
img = road()
exif = Image.Exif()
gps = exif.get_ifd(0x8825)
gps[1] = 'N'
gps[2] = dms(31.5204)
gps[3] = 'E'
gps[4] = dms(74.3587)
img.save(f'{out}/exif.jpg', 'JPEG', quality=88, exif=exif.tobytes())
road((1024, 768)).save(f'{out}/plain.jpg', 'JPEG', quality=88)
print('test photos written')
