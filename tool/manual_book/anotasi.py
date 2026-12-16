#!/usr/bin/env python3
"""
Skrip anotasi gambar Manual Book PharmaPOS (versi Python + Pillow).
Di lingkungan yang tidak memiliki Python/Pillow, gunakan alternatif bawaan Flutter:
  cd mobile && flutter test tool/anotasi_manual_test.dart
"""
import json
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
JSON_PATH = ROOT / "docs" / "manual" / "gambar" / "langkah.json"
RAW_DIR = ROOT / "docs" / "manual" / "gambar" / "mentah"
OUT_DIR = ROOT / "docs" / "manual" / "gambar" / "anotasi"


def muat_font(ukuran: int):
    kandidat = [
        "C:/Windows/Fonts/segoeuib.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    ]
    for p in kandidat:
        if Path(p).exists():
            return ImageFont.truetype(p, ukuran)
    return ImageFont.load_default()


def parse_rect(raw, rasio, max_w, max_h):
    if not raw:
        return None
    if isinstance(raw, dict):
        rx, ry = raw.get("left", 0), raw.get("top", 0)
        rw, rh = raw.get("width", 0), raw.get("height", 0)
    elif isinstance(raw, list) and len(raw) == 4:
        rx, ry, rw, rh = raw
    else:
        return None
    x = max(4, min(int(rx * rasio), max_w - 12))
    y = max(4, min(int(ry * rasio), max_h - 12))
    w = max(16, min(int(rw * rasio), max_w - x - 4))
    h = max(16, min(int(rh * rasio), max_h - y - 4))
    return (x, y, x + w, y + h)


def proses():
    data = json.loads(JSON_PATH.read_text(encoding="utf-8"))
    rasio = float(data.get("rasio_px", 2.0))
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    font_nomor = muat_font(26)

    jumlah = 0
    for item in data.get("langkah", []):
        img_id = item["id"]
        src = RAW_DIR / f"{img_id}.png"
        if not src.exists():
            continue

        base = Image.open(src).convert("RGBA")
        w, h = base.size
        sorotan = item.get("sorotan", [])
        rects = [r for s in sorotan if (r := parse_rect(s.get("rect"), rasio, w, h))]

        if item.get("gelapkan_luar") and rects:
            overlay = Image.new("RGBA", (w, h), (0, 0, 0, 62))
            odraw = ImageDraw.Draw(overlay)
            for (x1, y1, x2, y2) in rects:
                odraw.rounded_rectangle([x1 - 6, y1 - 6, x2 + 6, y2 + 6], radius=18, fill=(0, 0, 0, 0))
            base = Image.alpha_composite(base, overlay)

        draw = ImageDraw.Draw(base)
        for s in sorotan:
            r = parse_rect(s.get("rect"), rasio, w, h)
            if not r:
                continue
            x1, y1, x2, y2 = r
            box = [x1 - 6, y1 - 6, x2 + 6, y2 + 6]
            draw.rounded_rectangle(box, radius=18, outline=(255, 255, 255, 230), width=9)
            draw.rounded_rectangle(box, radius=18, outline=(234, 88, 12, 255), width=5)

            if s.get("nomor") is not None:
                cx = max(34, min(x1 + 2, w - 34))
                cy = max(34, min(y1 - 10, h - 34))
                draw.ellipse([cx - 24, cy - 24, cx + 24, cy + 24], fill=(220, 38, 38, 255), outline=(255, 255, 255, 255), width=4)
                draw.text((cx, cy), str(s["nomor"]), fill=(255, 255, 255, 255), font=font_nomor, anchor="mm")

        base.convert("RGB").save(OUT_DIR / f"{img_id}.png", "PNG")
        jumlah += 1

    print(f"Anotasi Pillow selesai: {jumlah} gambar di {OUT_DIR}")


if __name__ == "__main__":
    proses()
