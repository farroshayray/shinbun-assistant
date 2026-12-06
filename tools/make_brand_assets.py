"""Buat semua aset branding dari mydesign/shinbun_logo.jpg.

Jalankan ulang bila logo diganti:  python tools/make_brand_assets.py
Hasil: icon peluncur Android (biasa, bulat, adaptif, monokrom), gambar
splash, dan logo untuk dipakai di dalam aplikasi (assets/branding/).
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / 'mydesign' / 'shinbun_logo.jpg'
RES = ROOT / 'android' / 'app' / 'src' / 'main' / 'res'
ASSETS = ROOT / 'assets' / 'branding'

CREAM = np.array([249.0, 249.0, 244.0])  # latar kartu logo
NAVY = np.array([33.0, 52.0, 86.0])
GOLD = np.array([205.0, 153.0, 89.0])
ORANGE = np.array([199.0, 119.0, 78.0])
KEYS = [NAVY, GOLD, ORANGE]
CREAM_HEX = '#F9F9F4'

DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}


def extract_mark() -> Image.Image:
    """Pisahkan gambar logo dari latar krem → RGBA transparan, dipotong pas."""
    im = np.asarray(Image.open(SRC).convert('RGB')).astype(float)
    diff = im - CREAM
    # Pilih warna kunci yang arahnya paling dekat, lalu "lepas campur" latar.
    best_a = np.zeros(im.shape[:2])
    for k in KEYS:
        kd = k - CREAM
        proj = (diff @ kd) / (kd @ kd)  # 0 = latar, 1 = warna penuh
        best_a = np.maximum(best_a, proj)
    a = np.clip(best_a, 0, 1)
    a[a < 0.08] = 0  # buang derau JPEG
    a = np.clip((a - 0.08) / 0.85, 0, 1)
    safe = np.maximum(a, 1e-3)[..., None]
    rgb = np.clip(CREAM + diff / safe, 0, 255)
    out = np.dstack([rgb, a * 255]).astype(np.uint8)
    # Hanya isi kartu (buang tepi/bayangan kartu).
    out[:, :, 3][:, :460] = 0
    out[:, :, 3][:, 1600:] = 0
    out[:, :, 3][:460, :] = 0
    out[:, :, 3][1600:, :] = 0
    img = Image.fromarray(out, 'RGBA')
    l, t, r, b = img.getbbox()
    # Kotak persegi berpusat di tengah gambar.
    cx, cy = (l + r) / 2, (t + b) / 2
    half = max(r - l, b - t) / 2
    return img.crop((int(cx - half), int(cy - half), int(cx + half), int(cy + half)))


def mark_radius(mark: Image.Image) -> float:
    """Jarak terjauh piksel logo dari pusat, relatif terhadap setengah lebar."""
    a = np.asarray(mark)[:, :, 3] > 40
    ys, xs = np.where(a)
    c = (mark.width - 1) / 2
    return float(np.sqrt((xs - c) ** 2 + (ys - c) ** 2).max() / (mark.width / 2))


def place(mark: Image.Image, canvas: int, size: float, bg=None) -> Image.Image:
    """Letakkan logo selebar [size] px di tengah kanvas [canvas] px."""
    out = Image.new('RGBA', (canvas, canvas), bg or (0, 0, 0, 0))
    m = mark.resize((round(size), round(size)), Image.LANCZOS)
    off = (canvas - m.width) // 2
    out.alpha_composite(m, (off, off))
    return out


def rounded_tile(mark, size, radius_ratio=0.22, mark_ratio=0.7, circle=False):
    tile = Image.new('RGBA', (size * 4, size * 4), (0, 0, 0, 0))
    d = ImageDraw.Draw(tile)
    fill = tuple(int(v) for v in CREAM) + (255,)
    if circle:
        d.ellipse((0, 0, size * 4 - 1, size * 4 - 1), fill=fill)
    else:
        d.rounded_rectangle(
            (0, 0, size * 4 - 1, size * 4 - 1),
            radius=int(size * 4 * radius_ratio),
            fill=fill,
        )
    tile.alpha_composite(place(mark, size * 4, size * 4 * mark_ratio))
    return tile.resize((size, size), Image.LANCZOS)


def monochrome(img: Image.Image) -> Image.Image:
    a = np.asarray(img)[:, :, 3]
    out = np.zeros((*a.shape, 4), np.uint8)
    out[..., :3] = 255
    out[..., 3] = a
    return Image.fromarray(out, 'RGBA')


def main():
    mark = extract_mark()
    r = mark_radius(mark)
    ASSETS.mkdir(parents=True, exist_ok=True)
    mark.resize((1024, 1024), Image.LANCZOS).save(ASSETS / 'logo_mark.png')
    rounded_tile(mark, 512).save(ASSETS / 'logo_tile.png')
    print(f'jarak terjauh logo dari pusat: {r:.3f} × setengah lebar')

    # Ikon adaptif: kanvas 108dp, yang terlihat = 72dp di tengah (masker
    # lingkaran/squircle). Logo sebesar mungkin, ujung terjauhnya (titik emas)
    # tetap di dalam lingkaran Ø72dp.
    fg_dp = min(72 / 2 * 0.98 * 2 / r, 72)
    for name, k in DENSITIES.items():
        d = RES / f'mipmap-{name}'
        d.mkdir(parents=True, exist_ok=True)
        fg = place(mark, round(108 * k), fg_dp * k)
        fg.save(d / 'ic_launcher_foreground.png')
        monochrome(fg).save(d / 'ic_launcher_monochrome.png')
        rounded_tile(mark, round(48 * k)).save(d / 'ic_launcher.png')
        rounded_tile(mark, round(48 * k), circle=True, mark_ratio=0.68).save(
            d / 'ic_launcher_round.png'
        )
        # Splash Android < 12: logo 144dp di tengah layar krem.
        d2 = RES / f'drawable-{name}'
        d2.mkdir(parents=True, exist_ok=True)
        place(mark, round(144 * k), 144 * k).save(d2 / 'splash_logo.png')
        # Mode gelap: logo di atas lencana krem bulat.
        rounded_tile(mark, round(144 * k), circle=True, mark_ratio=0.66).save(
            d2 / 'splash_badge.png'
        )

    any_dpi = RES / 'mipmap-anydpi-v26'
    any_dpi.mkdir(exist_ok=True)
    xml = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background" />\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
        '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />\n'
        '</adaptive-icon>\n'
    )
    (any_dpi / 'ic_launcher.xml').write_text(xml, encoding='utf-8')
    (any_dpi / 'ic_launcher_round.xml').write_text(xml, encoding='utf-8')
    print('fg logo (dp):', round(fg_dp, 1))


if __name__ == '__main__':
    main()
