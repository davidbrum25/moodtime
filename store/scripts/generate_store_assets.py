#!/usr/bin/env python3
"""Generate BRUSAN Arena & Silicio store graphics and framed screenshots for Moodtime.

CLI modes:
  --graphics-only
      Generates:
        store/graphics/icon-512x512.png            (512x512 RGB PNG, Play Store)
        store/graphics/app-icon-1024x1024.png      (1024x1024 RGB PNG, App Store, zero alpha)
        store/graphics/feature-graphic-1024x500.png (1024x500 RGB PNG, Play Store)

  --compose --raw-dir <dir>
      Expects raw PNGs under:
        <dir>/{es,en}/{01-tormenta,02-despejado,03-forecast,04-atmosphere,05-sky-camera,06-sensors,07-widgets,08-cities-alerts}.png
      Optional tablet raw PNGs under:
        <dir>/{es,en}/tablet/<same-name>.png  (falls back cleanly to phone PNG)
      Updates:
        store/graphics/feature-graphic-1024x500.png (embedding real screens if present)
      Generates (all opaque RGB PNGs, zero alpha):
        store/screenshots/android/phone/{es,en}/01..08.png   (1080x1920)
        store/screenshots/android/tablet/{es,en}/01..08.png  (1920x1200)
        store/screenshots/ios/iphone-6.9/{es,en}/01..08.png  (1320x2868)
        store/screenshots/ios/ipad-13/{es,en}/01..08.png     (2064x2752)
"""

from __future__ import annotations

import argparse
import math
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Dict, List, Optional, Tuple

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

# ---------------------------------------------------------------------------
# Paths & BRUSAN Arena & Silicio v1.2 palette
# ---------------------------------------------------------------------------
SCRIPT_DIR = Path(__file__).resolve().parent
STORE_DIR = SCRIPT_DIR.parent
REPO_ROOT = STORE_DIR.parent

SVG_ISOTIPO = REPO_ROOT / "assets" / "branding" / "moodtime_isotipo.svg"
FONTS_DIR = REPO_ROOT / "mobile" / "assets" / "fonts"
PAPER_TEXTURE = REPO_ROOT / "mobile" / "assets" / "textures" / "paper-tooth.png"

FONT_OUTFIT_BLACK = FONTS_DIR / "Outfit-Black.ttf"
FONT_OUTFIT_BOLD = FONTS_DIR / "Outfit-Bold.ttf"
FONT_JAKARTA_REG = FONTS_DIR / "PlusJakartaSans-Regular.ttf"
FONT_JAKARTA_SEMI = FONTS_DIR / "PlusJakartaSans-SemiBold.ttf"

GRAPHICS_DIR = STORE_DIR / "graphics"
SCREENSHOTS_DIR = STORE_DIR / "screenshots"

# Brand tokens (hex & RGB tuples)
CARBON_HEX = "#121110"
CARBON = (18, 17, 16)
SURFACE_DARK = (26, 23, 20)
SURFACE = (36, 32, 27)        # #24201B
SURFACE_ELEV = (46, 41, 35)
ARENA_HEX = "#F4F1EA"
ARENA = (244, 241, 234)       # #F4F1EA
ARENA_MUTED = (200, 193, 181)
ARENA_DIM = (146, 139, 128)
DORADO = (212, 163, 89)       # #D4A359
COBALTO = (37, 137, 189)      # #2589BD
COBALTO_PEAK = (88, 194, 245) # #58C2F5
STORM_DEEP = (15, 39, 54)     # #0F2736
BORDER_SUBTLE = (72, 66, 58)

# Slide metadata: exact 8 screens in order
SLIDE_SPECS: List[Dict[str, object]] = [
    {
        "num": "01",
        "stem": "01-tormenta",
        "accent": COBALTO_PEAK,
        "glow": (27, 92, 127),
        "es": {
            "eyebrow": "01 / 08 · TORMENTA ELÉCTRICA",
            "headline": "El cielo real,\nen diez escenarios",
            "subtitle": "Atmósfera viva, alto contraste y tipografía editorial.",
            "pills": ["10 ESCENARIOS", "SIN ANUNCIOS"],
        },
        "en": {
            "eyebrow": "01 / 08 · THUNDERSTORM",
            "headline": "Live skies across\nten moving stages",
            "subtitle": "Living atmosphere, high contrast, editorial type.",
            "pills": ["10 STAGES", "ZERO ADS"],
        },
    },
    {
        "num": "02",
        "stem": "02-despejado",
        "accent": DORADO,
        "glow": (122, 89, 41),
        "es": {
            "eyebrow": "02 / 08 · DÍA DESPEJADO",
            "headline": "Claridad solar\nal primer vistazo",
            "subtitle": "Paleta Arena & Silicio adaptada a cada hora del día.",
            "pills": ["ARENA & SILICIO", "ALTO CONTRASTE"],
        },
        "en": {
            "eyebrow": "02 / 08 · CLEAR DAY",
            "headline": "Solar clarity\nat a single glance",
            "subtitle": "Arena & Silicio palette tuned to every hour.",
            "pills": ["ARENA & SILICIO", "HIGH CONTRAST"],
        },
    },
    {
        "num": "03",
        "stem": "03-forecast",
        "accent": COBALTO,
        "glow": (24, 80, 112),
        "es": {
            "eyebrow": "03 / 08 · PRONÓSTICO",
            "headline": "7 días y 24 horas\nsin ruido visual",
            "subtitle": "Carrusel interactivo con cambio de escenario por jornada.",
            "pills": ["7 DÍAS", "LÍNEA 24H"],
        },
        "en": {
            "eyebrow": "03 / 08 · FORECAST",
            "headline": "7-day & 24h outlook\nwithout clutter",
            "subtitle": "Interactive carousel switching stage for each day.",
            "pills": ["7 DAYS", "24H TIMELINE"],
        },
    },
    {
        "num": "04",
        "stem": "04-atmosphere",
        "accent": DORADO,
        "glow": (88, 69, 43),
        "es": {
            "eyebrow": "04 / 08 · ATMÓSFERA",
            "headline": "Telemetría completa\ny brief editorial",
            "subtitle": "Sensación térmica, viento, UV, humedad, visibilidad y sol.",
            "pills": ["GRILLA COMPLETA", "°C / °F"],
        },
        "en": {
            "eyebrow": "04 / 08 · ATMOSPHERE",
            "headline": "Full telemetry\n& editorial brief",
            "subtitle": "Feels like, wind, UV, humidity, visibility, and sun.",
            "pills": ["FULL GRID", "°C / °F"],
        },
    },
    {
        "num": "05",
        "stem": "05-sky-camera",
        "accent": DORADO,
        "glow": (31, 90, 122),
        "es": {
            "eyebrow": "05 / 08 · SKY CAMERA",
            "headline": "Fotografiá el cielo\ncon datos reales",
            "subtitle": "3 estilos editoriales en 9:16, 4:5 y 1:1. 100% local.",
            "pills": ["3 ESTILOS", "100% LOCAL"],
        },
        "en": {
            "eyebrow": "05 / 08 · SKY CAMERA",
            "headline": "Frame the sky with\nlive telemetry",
            "subtitle": "3 editorial styles in 9:16, 4:5, and 1:1. On-device.",
            "pills": ["3 STYLES", "ON-DEVICE"],
        },
    },
    {
        "num": "06",
        "stem": "06-sensors",
        "accent": COBALTO_PEAK,
        "glow": (22, 76, 108),
        "es": {
            "eyebrow": "06 / 08 · SENSOR LAB",
            "headline": "Barómetro, brújula\ny paralaje 3D",
            "subtitle": "Tendencia en hPa, altitud estimada y acimut solar vivo.",
            "pills": ["BARÓMETRO", "BRÚJULA VIVA"],
        },
        "en": {
            "eyebrow": "06 / 08 · SENSOR LAB",
            "headline": "Barometer, compass\n& 3D parallax",
            "subtitle": "Live hPa trend, altitude estimate, and solar azimuth.",
            "pills": ["BAROMETER", "LIVE COMPASS"],
        },
    },
    {
        "num": "07",
        "stem": "07-widgets",
        "accent": DORADO,
        "glow": (96, 74, 38),
        "es": {
            "eyebrow": "07 / 08 · WIDGETS Y PÓSTERS",
            "headline": "Tu clima en el inicio\ny listo para compartir",
            "subtitle": "Widgets nativos 0px y pósters editoriales en PNG.",
            "pills": ["WIDGET NATIVO", "PÓSTER PNG"],
        },
        "en": {
            "eyebrow": "07 / 08 · WIDGETS & POSTERS",
            "headline": "Home screen widgets\n& editorial posters",
            "subtitle": "Native 0px widgets and share-ready PNG posters.",
            "pills": ["NATIVE WIDGET", "PNG POSTERS"],
        },
    },
    {
        "num": "08",
        "stem": "08-cities-alerts",
        "accent": COBALTO_PEAK,
        "glow": (40, 74, 96),
        "es": {
            "eyebrow": "08 / 08 · CIUDADES Y ALERTAS",
            "headline": "Favoritos, alertas\ny caché sin señal",
            "subtitle": "Resumen matutino local y modo bilingüe ES / EN.",
            "pills": ["ALERTAS LOCALES", "OFFLINE CACHE"],
        },
        "en": {
            "eyebrow": "08 / 08 · CITIES & ALERTS",
            "headline": "Favorites, alerts\n& offline cache",
            "subtitle": "Local morning brief and full EN / ES switching.",
            "pills": ["LOCAL ALERTS", "OFFLINE CACHE"],
        },
    },
]

# Output canvas definitions: (subdir, width, height, orientation, prefer_tablet_raw)
FORMATS = [
    ("android/phone", 1080, 1920, "portrait", False),
    ("android/tablet", 1920, 1200, "landscape", True),
    ("ios/iphone-6.9", 1320, 2868, "portrait", False),
    ("ios/ipad-13", 2064, 2752, "portrait", True),
]


# ---------------------------------------------------------------------------
# Font & typography helpers
# ---------------------------------------------------------------------------
def load_font(path: Path, size: int) -> ImageFont.FreeTypeFont:
    if not path.exists():
        raise FileNotFoundError(f"Missing bundled font: {path}")
    return ImageFont.truetype(str(path), size=size)


def text_size(draw: ImageDraw.ImageDraw, text: str, font: ImageFont.FreeTypeFont) -> Tuple[int, int]:
    bbox = draw.textbbox((0, 0), text, font=font)
    return bbox[2] - bbox[0], bbox[3] - bbox[1]


def draw_tracked_text(
    draw: ImageDraw.ImageDraw,
    xy: Tuple[float, float],
    text: str,
    font: ImageFont.FreeTypeFont,
    fill: Tuple[int, ...],
    tracking: float = 0.0,
) -> float:
    """Draw text with explicit letter spacing (pixels). Returns final x cursor."""
    x, y = xy
    for ch in text:
        draw.text((x, y), ch, font=font, fill=fill)
        adv = font.getlength(ch)
        x += adv + tracking
    return x


def measure_tracked_text(text: str, font: ImageFont.FreeTypeFont, tracking: float = 0.0) -> float:
    if not text:
        return 0.0
    return sum(font.getlength(ch) for ch in text) + tracking * (len(text) - 1)


def draw_pill(
    target: Image.Image,
    xy: Tuple[int, int],
    label: str,
    font: ImageFont.FreeTypeFont,
    border_color: Tuple[int, int, int],
    text_color: Tuple[int, int, int],
    fill_rgba: Optional[Tuple[int, int, int, int]] = None,
    pad_x: int = 24,
    pad_y: int = 12,
    border_width: int = 2,
    tracking: float = 1.6,
) -> Tuple[int, int, int, int]:
    """Draw a BRUSAN 9999px capsule pill via true alpha compositing. Returns bbox (x0, y0, x1, y1)."""
    tw = measure_tracked_text(label, font, tracking=tracking)
    ascent, _descent = font.getmetrics()
    cap_h = int(round(ascent * 0.72))
    w = int(round(tw + pad_x * 2))
    h = int(round(cap_h + pad_y * 2))
    x0, y0 = xy
    x1, y1 = x0 + w, y0 + h
    radius = h // 2

    # Composite pill on a small local RGBA layer so translucent fill blends cleanly over glows
    layer = Image.new("RGBA", (w + 6, h + 6), (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    ld.rounded_rectangle(
        (3, 3, w + 2, h + 2),
        radius=radius,
        fill=fill_rgba if fill_rgba is not None else (0, 0, 0, 0),
        outline=(*border_color, 255),
        width=border_width,
    )
    bbox = ld.textbbox((0, 0), label, font=font)
    actual_h = bbox[3] - bbox[1]
    ty = 3 + (h - actual_h) / 2 - bbox[1]
    tx = 3 + (w - tw) / 2
    draw_tracked_text(ld, (tx, ty), label, font, (*text_color, 255), tracking=tracking)
    target.alpha_composite(layer, (x0 - 3, y0 - 3))
    return (x0, y0, x1, y1)


# ---------------------------------------------------------------------------
# SVG rasterization via Playwright (fallback: headless Google Chrome)
# ---------------------------------------------------------------------------
def _build_isotipo_html(svg_text: str, size: int, bg_css: str, scale_frac: float) -> str:
    colored_svg = svg_text.replace("currentColor", ARENA_HEX)
    inner_px = int(round(size * scale_frac))
    return f"""<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8" />
<style>
  html, body {{
    margin: 0;
    padding: 0;
    width: {size}px;
    height: {size}px;
    background: {bg_css};
    display: flex;
    align-items: center;
    justify-content: center;
    overflow: hidden;
  }}
  svg {{
    width: {inner_px}px;
    height: {inner_px}px;
    display: block;
  }}
</style>
</head>
<body>{colored_svg}</body>
</html>
"""


def render_isotipo_png(
    size: int = 1024,
    bg_hex: Optional[str] = CARBON_HEX,
    scale_frac: float = 0.70,
) -> Image.Image:
    """Rasterize moodtime_isotipo.svg crisply at `size`x`size` using Playwright or Chrome."""
    svg_text = SVG_ISOTIPO.read_text(encoding="utf-8")
    bg_css = bg_hex if bg_hex else "transparent"
    omit_bg = bg_hex is None
    html = _build_isotipo_html(svg_text, size, bg_css, scale_frac)

    with tempfile.TemporaryDirectory() as tmp:
        out_path = Path(tmp) / "iso.png"
        html_path = Path(tmp) / "iso.html"
        html_path.write_text(html, encoding="utf-8")

        # Try Playwright first for pixel-exact transparent or opaque PNG
        rendered = False
        try:
            from playwright.sync_api import sync_playwright

            with sync_playwright() as p:
                browser = p.chromium.launch()
                page = browser.new_page(viewport={"width": size, "height": size}, device_scale_factor=1)
                page.goto(html_path.as_uri(), wait_until="load")
                page.screenshot(path=str(out_path), omit_background=omit_bg)
                browser.close()
                rendered = out_path.exists()
        except Exception as exc:
            print(f"[warn] Playwright SVG rasterization unavailable ({exc}); trying Chrome headless.", file=sys.stderr)

        if not rendered:
            chrome = shutil.which("google-chrome") or shutil.which("chromium") or shutil.which("chromium-browser")
            if not chrome:
                raise RuntimeError("Neither Playwright nor Chromium/Chrome is available to rasterize SVG.")
            cmd = [
                chrome,
                "--headless=new",
                "--disable-gpu",
                "--no-sandbox",
                f"--window-size={size},{size}",
                f"--screenshot={out_path}",
            ]
            if omit_bg:
                cmd.append("--default-background-color=00000000")
            cmd.append(html_path.as_uri())
            subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

        img = Image.open(out_path)
        img.load()
        if bg_hex is None:
            return img.convert("RGBA")
        # Guarantee exact solid base color without any rounding drift
        base = Image.new("RGB", img.size, CARBON if bg_hex.lower() == CARBON_HEX.lower() else _hex_to_rgb(bg_hex))
        if img.mode == "RGBA":
            base.paste(img, mask=img.split()[-1])
            return base
        return img.convert("RGB")


def _hex_to_rgb(h: str) -> Tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


# ---------------------------------------------------------------------------
# Background textures & lighting (Arena & Silicio)
# ---------------------------------------------------------------------------
_RADIAL_BASE: Optional[Image.Image] = None
_GRAIN_CACHE: Dict[Tuple[int, int], Image.Image] = {}


def make_radial_glow(
    size: Tuple[int, int],
    center: Tuple[float, float],
    radius: float,
    color: Tuple[int, int, int],
    peak_alpha: float = 0.24,
) -> Image.Image:
    """Create a smooth radial glow RGBA overlay in C via Pillow's radial_gradient."""
    global _RADIAL_BASE
    w, h = size
    if _RADIAL_BASE is None:
        # Inverted radial mask (255 at center -> 0 at edge) with smooth quadratic falloff
        base = Image.radial_gradient("L")
        lut = [
            int(round(255 * ((1.0 - i / 255.0) ** 2.6)))
            for i in range(256)
        ]
        _RADIAL_BASE = base.point(lut)

    d = max(2, int(round(radius * 2)))
    scaled = _RADIAL_BASE.resize((d, d), Image.BILINEAR)
    if peak_alpha < 1.0:
        scaled = scaled.point([int(round(v * peak_alpha)) for v in range(256)])

    alpha = Image.new("L", (w, h), 0)
    ox = int(round(center[0] - radius))
    oy = int(round(center[1] - radius))
    alpha.paste(scaled, (ox, oy))

    overlay = Image.new("RGBA", (w, h), (*color, 0))
    overlay.putalpha(alpha)
    return overlay


def apply_paper_grain(canvas_rgba: Image.Image, opacity: float = 0.035) -> Image.Image:
    """Subtle tactile grain from mobile/assets/textures/paper-tooth.png (cached per canvas size)."""
    if not PAPER_TEXTURE.exists():
        return canvas_rgba
    w, h = canvas_rgba.size
    grain_rgb = _GRAIN_CACHE.get((w, h))
    if grain_rgb is None:
        tile = Image.open(PAPER_TEXTURE).convert("L")
        tw, th = tile.size
        grain = Image.new("L", (w, h))
        for y in range(0, h, th):
            for x in range(0, w, tw):
                grain.paste(tile, (x, y))
        grain_rgb = Image.merge("RGB", (grain, grain, grain))
        _GRAIN_CACHE[(w, h)] = grain_rgb

    base_rgb = canvas_rgba.convert("RGB")
    blended = ImageChops.add(base_rgb, grain_rgb, scale=1.0, offset=-128)
    mixed = Image.blend(base_rgb, blended, opacity)
    if canvas_rgba.mode == "RGBA":
        out = mixed.convert("RGBA")
        out.putalpha(canvas_rgba.split()[-1])
        return out
    return mixed.convert("RGBA")


def build_editorial_bg(
    w: int,
    h: int,
    glows: List[Tuple[Tuple[float, float], float, Tuple[int, int, int], float]],
    grid_alpha: int = 12,
    grid_step: int = 96,
) -> Image.Image:
    """Create Carbón #121110 canvas with subtle glows, architectural hairline grid, and paper tooth."""
    canvas = Image.new("RGBA", (w, h), (*CARBON, 255))
    for center, radius, color, alpha in glows:
        canvas.alpha_composite(make_radial_glow((w, h), center, radius, color, alpha))

    # Whisper-subtle architectural coordinate grid
    if grid_alpha > 0 and grid_step > 0:
        grid = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        gd = ImageDraw.Draw(grid)
        for x in range(0, w, grid_step):
            gd.line([(x, 0), (x, h)], fill=(*ARENA, grid_alpha), width=1)
        for y in range(0, h, grid_step):
            gd.line([(0, y), (w, y)], fill=(*ARENA, grid_alpha), width=1)
        canvas.alpha_composite(grid)

    return apply_paper_grain(canvas, opacity=0.045)


# ---------------------------------------------------------------------------
# Architectural weather mini-emblems (drawn cleanly for graphics-only banner)
# ---------------------------------------------------------------------------
def draw_stage_emblem(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    r: float,
    kind: str,
    color: Tuple[int, int, int],
    bg_color: Tuple[int, int, int] = (22, 21, 20),
) -> None:
    stroke = max(2, int(round(r * 0.14)))
    if kind == "dawn":
        draw.line([(cx - r, cy + r * 0.35), (cx + r, cy + r * 0.35)], fill=color, width=stroke)
        draw.pieslice((cx - r * 0.58, cy - r * 0.25, cx + r * 0.58, cy + r * 0.91), start=180, end=360, outline=color, width=stroke)
        draw.line([(cx, cy - r * 0.72), (cx, cy - r * 0.44)], fill=color, width=stroke)
    elif kind == "clear":
        draw.ellipse((cx - r * 0.44, cy - r * 0.44, cx + r * 0.44, cy + r * 0.44), outline=color, width=stroke)
        for deg in range(0, 360, 45):
            rad = math.radians(deg)
            x0 = cx + math.cos(rad) * r * 0.68
            y0 = cy + math.sin(rad) * r * 0.68
            x1 = cx + math.cos(rad) * r * 0.96
            y1 = cy + math.sin(rad) * r * 0.96
            draw.line([(x0, y0), (x1, y1)], fill=color, width=stroke)
    elif kind == "rain":
        draw.arc((cx - r * 0.8, cy - r * 0.7, cx + r * 0.3, cy + r * 0.2), start=170, end=350, fill=color, width=stroke)
        draw.line([(cx - r * 0.75, cy - r * 0.05), (cx + r * 0.75, cy - r * 0.05)], fill=color, width=stroke)
        for dx in (-0.42, 0.0, 0.42):
            draw.line([(cx + r * dx, cy + r * 0.22), (cx + r * (dx - 0.18), cy + r * 0.76)], fill=color, width=stroke)
    elif kind == "storm":
        pts = [
            (cx + r * 0.15, cy - r * 0.82),
            (cx - r * 0.42, cy + r * 0.06),
            (cx + r * 0.04, cy + r * 0.06),
            (cx - r * 0.22, cy + r * 0.84),
            (cx + r * 0.44, cy - r * 0.12),
            (cx - r * 0.02, cy - r * 0.12),
        ]
        draw.polygon(pts, fill=color)
    elif kind == "snow":
        for deg in (0, 60, 120):
            rad = math.radians(deg)
            dx, dy = math.cos(rad) * r * 0.82, math.sin(rad) * r * 0.82
            draw.line([(cx - dx, cy - dy), (cx + dx, cy + dy)], fill=color, width=stroke)
        draw.ellipse((cx - r * 0.18, cy - r * 0.18, cx + r * 0.18, cy + r * 0.18), fill=color)
    elif kind == "night":
        mr = r * 0.74
        draw.ellipse((cx - mr, cy - mr, cx + mr, cy + mr), fill=color)
        # Cut out inner circle shifted upper-right to form a crisp architectural crescent
        draw.ellipse(
            (cx - mr * 0.46, cy - mr * 1.12, cx + mr * 1.24, cy + mr * 0.58),
            fill=(*bg_color, 255),
        )
        # Small subtle star dot in the crescent opening
        sr = r * 0.15
        sx, sy = cx + r * 0.52, cy - r * 0.46
        draw.ellipse((sx - sr, sy - sr, sx + sr, sy + sr), fill=DORADO)


# ---------------------------------------------------------------------------
# Store Icons
# ---------------------------------------------------------------------------
def generate_icons() -> List[Path]:
    GRAPHICS_DIR.mkdir(parents=True, exist_ok=True)
    # Render crisp 1024x1024 opaque RGB master with exact 0.70 safe scale (~moodtime_favicon.svg ratio)
    master = render_isotipo_png(size=1024, bg_hex=CARBON_HEX, scale_frac=0.703)
    master_rgb = master.convert("RGB")

    icon_1024 = GRAPHICS_DIR / "app-icon-1024x1024.png"
    master_rgb.save(icon_1024, format="PNG", optimize=True)

    icon_512 = GRAPHICS_DIR / "icon-512x512.png"
    master_rgb.resize((512, 512), Image.LANCZOS).convert("RGB").save(icon_512, format="PNG", optimize=True)

    return [icon_512, icon_1024]


# ---------------------------------------------------------------------------
# Feature Graphic (1024x500 RGB, rendered at 2x = 2048x1000 for razor edges)
# ---------------------------------------------------------------------------
def _find_banner_screens(raw_dir: Path) -> List[Path]:
    """Pick up to 2-3 compelling raw phone screenshots to showcase in feature graphic."""
    candidates = [
        "01-tormenta.png",
        "02-despejado.png",
        "05-sky-camera.png",
    ]
    found: List[Path] = []
    for lang in ("en", "es"):
        picked: List[Path] = []
        for name in candidates:
            p = raw_dir / lang / name
            if p.exists():
                picked.append(p)
        if picked:
            found = picked
            break
    return found


def generate_feature_graphic(raw_dir: Optional[Path] = None) -> Path:
    GRAPHICS_DIR.mkdir(parents=True, exist_ok=True)
    W, H = 2048, 1000  # 2x supersample -> downscaled to 1024x500 RGB

    canvas = build_editorial_bg(
        W,
        H,
        glows=[
            ((340, 140), 760, DORADO, 0.14),
            ((1560, 740), 920, COBALTO, 0.18),
            ((1120, 220), 620, DORADO, 0.09),
        ],
        grid_alpha=9,
        grid_step=128,
    )
    draw = ImageDraw.Draw(canvas, "RGBA")

    # Subtle top Dorado hairline rule across left side
    draw.rectangle((0, 0, W, 6), fill=(*DORADO, 255))

    # --- LEFT EDITORIAL COLUMN ---
    left_x = 96
    f_eyebrow = load_font(FONT_JAKARTA_SEMI, 28)
    f_title = load_font(FONT_OUTFIT_BLACK, 168)
    f_sub = load_font(FONT_JAKARTA_REG, 40)
    f_pill = load_font(FONT_JAKARTA_SEMI, 23)
    f_foot = load_font(FONT_JAKARTA_SEMI, 22)

    # Eyebrow bullet + text
    eyebrow_y = 148
    draw.rectangle((left_x, eyebrow_y + 7, left_x + 20, eyebrow_y + 27), fill=(*DORADO, 255))
    draw_tracked_text(
        draw,
        (left_x + 36, eyebrow_y),
        "BRUSAN · ARENA & SILICIO · V1.0",
        f_eyebrow,
        (*DORADO, 255),
        tracking=2.4,
    )

    # Massive wordmark
    draw.text((left_x - 6, 206), "Moodtime", font=f_title, fill=(*ARENA, 255))

    # Subtitle
    draw.text((left_x + 2, 412), "10 Stages · Live Sensors · Sky Camera", font=f_sub, fill=(*ARENA_MUTED, 255))

    # Three 9999px capsule pills
    px = left_x
    py = 508
    b1 = draw_pill(
        canvas, (px, py), "10 STAGES", f_pill, DORADO, DORADO,
        fill_rgba=(*DORADO, 28), pad_x=34, pad_y=16, border_width=3, tracking=2.0,
    )
    b2 = draw_pill(
        canvas, (b1[2] + 22, py), "SKY CAMERA", f_pill, COBALTO_PEAK, COBALTO_PEAK,
        fill_rgba=(*COBALTO, 34), pad_x=34, pad_y=16, border_width=3, tracking=2.0,
    )
    draw_pill(
        canvas, (b2[2] + 22, py), "ZERO ADS", f_pill, ARENA, ARENA,
        fill_rgba=(*ARENA, 20), pad_x=34, pad_y=16, border_width=3, tracking=2.0,
    )

    # 6 mini 0px stage swatch tiles (echoing Moodbrusan's icon row!)
    tile_specs = [
        ("dawn", (36, 32, 27), DORADO, DORADO),
        ("clear", (48, 38, 22), DORADO, (244, 210, 140)),
        ("rain", (20, 44, 58), COBALTO, COBALTO_PEAK),
        ("storm", (15, 39, 54), COBALTO_PEAK, ARENA),
        ("snow", (47, 58, 68), ARENA, ARENA),
        ("night", (22, 21, 20), BORDER_SUBTLE, ARENA_MUTED),
    ]
    tile_sz = 104
    tile_gap = 20
    ty = 626
    for i, (kind, bg, bar_c, emb_c) in enumerate(tile_specs):
        tx = left_x + i * (tile_sz + tile_gap)
        sh_tile = Image.new("RGBA", (tile_sz + 8, tile_sz + 8), (0, 0, 0, 0))
        ImageDraw.Draw(sh_tile).rectangle((4, 5, tile_sz + 4, tile_sz + 5), fill=(0, 0, 0, 95))
        canvas.alpha_composite(sh_tile, (tx - 1, ty - 1))
        draw.rectangle((tx, ty, tx + tile_sz, ty + tile_sz), fill=(*bg, 255), outline=(*BORDER_SUBTLE, 255), width=2)
        draw.rectangle((tx, ty, tx + tile_sz, ty + 5), fill=(*bar_c, 255))
        draw_stage_emblem(draw, tx + tile_sz / 2, ty + tile_sz / 2 + 2, 26, kind, emb_c, bg_color=bg)

    # Bottom footer metadata line with small crisp isotipo
    iso_small = render_isotipo_png(size=96, bg_hex=None, scale_frac=0.88).resize((38, 38), Image.LANCZOS)
    foot_y = 812
    canvas.alpha_composite(iso_small, (left_x, foot_y - 4))
    draw_tracked_text(
        draw,
        (left_x + 54, foot_y),
        "BILINGUAL ES / EN · BAROMETER & COMPASS · ANDROID & IOS",
        f_foot,
        (*ARENA_DIM, 255),
        tracking=1.8,
    )

    # --- RIGHT SHOWCASE PANEL (strict 0px frame, Arena hairline border) ---
    panel_x0, panel_y0, panel_x1, panel_y1 = 1018, 48, 1996, 952
    pw, ph = panel_x1 - panel_x0, panel_y1 - panel_y0

    # Deep drop shadow behind panel
    shadow_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow_layer)
    sd.rectangle((panel_x0 - 8, panel_y0 + 10, panel_x1 + 8, panel_y1 + 18), fill=(0, 0, 0, 150))
    shadow_layer = shadow_layer.filter(ImageFilter.GaussianBlur(24))
    canvas.alpha_composite(shadow_layer)

    panel = Image.new("RGBA", (pw, ph), (20, 19, 18, 255))
    panel.alpha_composite(make_radial_glow((pw, ph), (pw * 0.25, ph * 0.18), 520, DORADO, 0.22))
    panel.alpha_composite(make_radial_glow((pw, ph), (pw * 0.80, ph * 0.72), 560, COBALTO, 0.25))
    panel = apply_paper_grain(panel, opacity=0.05)

    real_screens = _find_banner_screens(raw_dir) if raw_dir else []
    if real_screens:
        _render_banner_real_screens(panel, real_screens)
    else:
        _render_banner_editorial_cards(panel)

    # Crisp 0px outer Arena border on showcase panel
    pd = ImageDraw.Draw(panel, "RGBA")
    pd.rectangle((0, 0, pw - 1, ph - 1), outline=(*ARENA, 230), width=3)

    canvas.alpha_composite(panel, (panel_x0, panel_y0))

    # Downsample 2x -> 1024x500 strictly opaque RGB
    final_rgb = canvas.resize((1024, 500), Image.LANCZOS).convert("RGB")
    out_path = GRAPHICS_DIR / "feature-graphic-1024x500.png"
    final_rgb.save(out_path, format="PNG", optimize=True)
    return out_path


def _render_banner_real_screens(panel: Image.Image, screens: List[Path]) -> None:
    """Composite 2-3 real captured mobile screenshots crisply inside the 0px right showcase panel."""
    pw, ph = panel.size
    count = min(len(screens), 3)
    target_screens = screens[:count]

    if count == 1:
        slots = [(int(pw * 0.26), 54, int(pw * 0.48), ph - 108, ARENA)]
    elif count == 2:
        slots = [
            (72, 74, int(pw * 0.40), ph - 148, COBALTO_PEAK),
            (pw - 72 - int(pw * 0.40), 112, int(pw * 0.40), ph - 148, DORADO),
        ]
    else:
        slots = [
            (48, 128, 286, 650, COBALTO_PEAK),
            (346, 56, 304, 700, DORADO),
            (658, 168, 272, 620, ARENA),
        ]

    for path, (sx, sy, sw, sh, accent) in zip(target_screens, slots):
        src = Image.open(path).convert("RGB")
        fitted = _cover_crop(src, sw, sh)
        sh_layer = Image.new("RGBA", panel.size, (0, 0, 0, 0))
        ImageDraw.Draw(sh_layer).rectangle((sx + 6, sy + 12, sx + sw + 10, sy + sh + 16), fill=(0, 0, 0, 175))
        sh_layer = sh_layer.filter(ImageFilter.GaussianBlur(18))
        panel.alpha_composite(sh_layer)
        panel.paste(fitted.convert("RGBA"), (sx, sy))
        pd = ImageDraw.Draw(panel, "RGBA")
        pd.rectangle((sx, sy, sx + sw, sy + sh), outline=(*ARENA, 180), width=3)
        pd.rectangle((sx, sy, sx + sw, sy + 6), fill=(*accent, 255))


def _render_banner_editorial_cards(panel: Image.Image) -> None:
    """Render 3 stacked BRUSAN Arena & Silicio preview cards when no raw screenshots exist yet."""
    pw, ph = panel.size
    pd = ImageDraw.Draw(panel, "RGBA")

    f_tag = load_font(FONT_JAKARTA_SEMI, 22)
    f_big_num = load_font(FONT_OUTFIT_BLACK, 136)
    f_med_num = load_font(FONT_OUTFIT_BLACK, 92)
    f_city = load_font(FONT_OUTFIT_BOLD, 34)
    f_body = load_font(FONT_JAKARTA_REG, 22)
    f_chip = load_font(FONT_JAKARTA_SEMI, 19)
    f_metric_val = load_font(FONT_OUTFIT_BOLD, 30)
    f_metric_lbl = load_font(FONT_JAKARTA_SEMI, 17)

    pad = 42
    cw = pw - pad * 2

    # --- Card 1: Clear Day Stage Preview ---
    c1_y, c1_h = 46, 336
    pd.rectangle((pad + 4, c1_y + 8, pad + cw + 4, c1_y + c1_h + 8), fill=(0, 0, 0, 120))
    c1 = Image.new("RGBA", (cw, c1_h), (*CARBON, 255))
    c1.alpha_composite(make_radial_glow((cw, c1_h), (cw * 0.80, c1_h * 0.35), 340, DORADO, 0.25))
    d1 = ImageDraw.Draw(c1, "RGBA")
    d1.rectangle((0, 0, cw - 1, c1_h - 1), outline=(*ARENA, 210), width=2)
    d1.rectangle((0, 0, cw, 6), fill=(*DORADO, 255))
    d1.line([(int(cw * 0.50), 38), (int(cw * 0.50), c1_h - 94)], fill=(*BORDER_SUBTLE, 180), width=2)
    draw_tracked_text(d1, (38, 34), "MOODTIME · STAGE 02", f_tag, (*DORADO, 255), tracking=2.0)
    num_bbox = d1.textbbox((34, 72), "24°", font=f_big_num)
    d1.text((34, 72), "24°", font=f_big_num, fill=(*ARENA, 255))
    d1.text((num_bbox[2] + 8, 96), "C", font=f_city, fill=(*DORADO, 255))
    rx = int(cw * 0.54)
    draw_tracked_text(d1, (rx, 34), "GUALEGUAYCHÚ · AR", f_tag, (*DORADO, 255), tracking=1.6)
    d1.text((rx, 92), "Clear Day", font=f_city, fill=(*ARENA, 255))
    d1.text((rx, 148), "Feels 25° · UV 6 · NE 14 km/h", font=f_body, fill=(*ARENA_MUTED, 255))
    # Sun emblem positioned comfortably above subtitle baseline & right of "Clear Day"
    draw_stage_emblem(d1, cw - 72, 102, 26, "clear", DORADO)
    d1.line([(38, c1_h - 80), (cw - 38, c1_h - 80)], fill=(*BORDER_SUBTLE, 160), width=2)
    d1.text((38, c1_h - 54), "07:12  Sunrise  ·  19:54  Sunset", font=f_chip, fill=(*ARENA_DIM, 255))
    pb1 = draw_pill(c1, (cw - 306, c1_h - 65), "↗ 1014 hPa", f_chip, DORADO, DORADO, fill_rgba=(*DORADO, 28), pad_x=20, pad_y=9, border_width=2, tracking=1.2)
    draw_pill(c1, (pb1[2] + 14, c1_h - 65), "LIVE", f_chip, COBALTO_PEAK, COBALTO_PEAK, fill_rgba=(*COBALTO, 34), pad_x=18, pad_y=9, border_width=2, tracking=1.5)
    panel.alpha_composite(c1, (pad, c1_y))

    # --- Card 2: Thunderstorm Stage Card ---
    c2_y, c2_h = c1_y + c1_h + 28, 252
    pd.rectangle((pad + 4, c2_y + 8, pad + cw + 4, c2_y + c2_h + 8), fill=(0, 0, 0, 120))
    c2 = Image.new("RGBA", (cw, c2_h), (*STORM_DEEP, 255))
    c2.alpha_composite(make_radial_glow((cw, c2_h), (cw * 0.16, c2_h * 0.5), 320, COBALTO_PEAK, 0.22))
    rain_layer = Image.new("RGBA", (cw, c2_h), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rain_layer)
    for rx_i in range(0, cw + 140, 44):
        rd.line([(rx_i, 0), (rx_i - 56, c2_h)], fill=(*COBALTO_PEAK, 32), width=2)
    c2.alpha_composite(rain_layer)
    d2 = ImageDraw.Draw(c2, "RGBA")
    d2.rectangle((0, 0, cw - 1, c2_h - 1), outline=(*ARENA, 195), width=2)
    d2.rectangle((0, 0, cw, 6), fill=(*COBALTO_PEAK, 255))
    d2.rectangle((34, 42, 196, 204), fill=(*CARBON, 235), outline=(*COBALTO_PEAK, 190), width=2)
    draw_stage_emblem(d2, 115, 123, 46, "storm", COBALTO_PEAK)
    draw_tracked_text(d2, (230, 46), "STAGE 07 · ACTIVE FRONT", f_chip, (*COBALTO_PEAK, 255), tracking=1.8)
    d2.text((228, 82), "Thunderstorm", font=f_city, fill=(*ARENA, 255))
    d2.text((230, 134), "Gusts 48 km/h · 90% rain · Alert Ready", font=f_body, fill=(*ARENA_MUTED, 255))
    d2.text((cw - 216, 66), "16°", font=f_med_num, fill=(*ARENA, 255))
    d2.rectangle((0, c2_h - 6, int(cw * 0.68), c2_h), fill=(*COBALTO, 255))
    panel.alpha_composite(c2, (pad, c2_y))

    # --- Card 3: 4-Tile Hardware / Sky Camera / Widget Strip ---
    c3_y, c3_h = c2_y + c2_h + 28, 174
    pd.rectangle((pad + 4, c3_y + 8, pad + cw + 4, c3_y + c3_h + 8), fill=(0, 0, 0, 120))
    c3 = Image.new("RGBA", (cw, c3_h), (*CARBON, 255))
    d3 = ImageDraw.Draw(c3, "RGBA")
    d3.rectangle((0, 0, cw - 1, c3_h - 1), outline=(*ARENA, 195), width=2)
    d3.rectangle((0, c3_h - 6, cw, c3_h), fill=(*DORADO, 255))

    metrics = [
        ("SKY CAMERA", "9:16", "3 overlays · local", DORADO),
        ("BAROMETER", "1014", "hPa · rising +1.2", COBALTO_PEAK),
        ("COMPASS", "215°", "SW wind & sun", ARENA),
        ("WIDGETS", "0px", "Android & iOS", DORADO),
    ]
    col_w = (cw - 48) / 4
    for i, (lbl, val, sub, col) in enumerate(metrics):
        cx0 = int(24 + i * col_w)
        if i > 0:
            d3.line([(cx0, 28), (cx0, c3_h - 30)], fill=(*BORDER_SUBTLE, 180), width=2)
        tx = cx0 + 22
        draw_tracked_text(d3, (tx, 26), lbl, f_metric_lbl, (*col, 255), tracking=1.4)
        d3.text((tx, 58), val, font=f_metric_val, fill=(*ARENA, 255))
        d3.text((tx, 108), sub, font=load_font(FONT_JAKARTA_REG, 19), fill=(*ARENA_DIM, 255))
    panel.alpha_composite(c3, (pad, c3_y))


# ---------------------------------------------------------------------------
# Image fitting helpers
# ---------------------------------------------------------------------------
def _cover_crop(img: Image.Image, target_w: int, target_h: int) -> Image.Image:
    """Resize and center-crop `img` to fill (target_w, target_h) exactly."""
    sw, sh = img.size
    scale = max(target_w / sw, target_h / sh)
    nw, nh = int(round(sw * scale)), int(round(sh * scale))
    resized = img.resize((nw, nh), Image.LANCZOS)
    x0 = (nw - target_w) // 2
    y0 = (nh - target_h) // 2
    return resized.crop((x0, y0, x0 + target_w, y0 + target_h))


def _fit_contain(img: Image.Image, max_w: int, max_h: int) -> Image.Image:
    """Scale `img` proportionally to fit completely inside (max_w, max_h)."""
    sw, sh = img.size
    scale = min(max_w / sw, max_h / sh)
    nw, nh = max(1, int(round(sw * scale))), max(1, int(round(sh * scale)))
    return img.resize((nw, nh), Image.LANCZOS)


def _paste_framed_screenshot(
    canvas: Image.Image,
    raw_img: Image.Image,
    box: Tuple[int, int, int, int],
    accent: Tuple[int, int, int],
    bezel: int = 10,
) -> Tuple[int, int, int, int]:
    """Place a raw screenshot centered in `box` with crisp 0px bezel, accent top bar, and soft shadow."""
    bx0, by0, bx1, by1 = box
    inner_max_w = (bx1 - bx0) - bezel * 2
    inner_max_h = (by1 - by0) - bezel * 2
    fitted = _fit_contain(raw_img.convert("RGB"), inner_max_w, inner_max_h)
    fw, fh = fitted.size

    # Outer architectural frame coordinates centered horizontally & vertically in box
    fx0 = bx0 + ((bx1 - bx0) - (fw + bezel * 2)) // 2
    fy0 = by0 + ((by1 - by0) - (fh + bezel * 2)) // 2
    fx1 = fx0 + fw + bezel * 2
    fy1 = fy0 + fh + bezel * 2

    # Soft directional shadow behind 0px hardware frame
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rectangle((fx0 - 8, fy0 + 18, fx1 + 8, fy1 + 32), fill=(0, 0, 0, 170))
    shadow = shadow.filter(ImageFilter.GaussianBlur(max(12, bezel * 2)))
    canvas.alpha_composite(shadow)

    # Metallic dark bezel body
    draw = ImageDraw.Draw(canvas, "RGBA")
    draw.rectangle((fx0, fy0, fx1, fy1), fill=(22, 20, 18, 255), outline=(*ARENA, 185), width=2)
    draw.rectangle((fx0, fy0, fx1, fy0 + max(4, bezel // 2)), fill=(*accent, 255))

    # Crisp inner screenshot
    canvas.paste(fitted.convert("RGBA"), (fx0 + bezel, fy0 + bezel))
    # Inner hairline for clean separation even on dark #121110 screens
    draw.rectangle((fx0 + bezel - 1, fy0 + bezel - 1, fx0 + bezel + fw, fy0 + bezel + fh), outline=(*BORDER_SUBTLE, 200), width=1)
    return (fx0, fy0, fx1, fy1)


def _fit_headline_lines(
    draw: ImageDraw.ImageDraw,
    text: str,
    font_path: Path,
    max_width: int,
    start_size: int,
    min_size: int = 36,
) -> Tuple[ImageFont.FreeTypeFont, List[str]]:
    """Shrink font slightly only if needed so explicit lines never overflow `max_width`."""
    lines = text.split("\n")
    size = start_size
    while size >= min_size:
        font = load_font(font_path, size)
        if all(text_size(draw, ln, font)[0] <= max_width for ln in lines):
            return font, lines
        size -= 2
    return load_font(font_path, min_size), lines


def _fit_single_line_font(
    draw: ImageDraw.ImageDraw,
    text: str,
    font_path: Path,
    max_width: int,
    start_size: int,
    min_size: int = 18,
) -> ImageFont.FreeTypeFont:
    size = start_size
    while size >= min_size:
        font = load_font(font_path, size)
        if text_size(draw, text, font)[0] <= max_width:
            return font
        size -= 1
    return load_font(font_path, min_size)


# ---------------------------------------------------------------------------
# Screenshot Compositor
# ---------------------------------------------------------------------------
def compose_screenshot(
    raw_path: Path,
    spec: Dict[str, object],
    lang: str,
    width: int,
    height: int,
    orientation: str,
    iso_badge: Image.Image,
) -> Image.Image:
    accent: Tuple[int, int, int] = spec["accent"]  # type: ignore[assignment]
    glow: Tuple[int, int, int] = spec["glow"]      # type: ignore[assignment]
    copy: Dict[str, object] = spec[lang]           # type: ignore[assignment]
    eyebrow = str(copy["eyebrow"])
    headline = str(copy["headline"])
    subtitle = str(copy["subtitle"])
    pills: List[str] = list(copy["pills"])         # type: ignore[arg-type]

    raw_img = Image.open(raw_path).convert("RGB")

    if orientation == "portrait":
        canvas = build_editorial_bg(
            width,
            height,
            glows=[
                ((width * 0.50, height * 0.14), width * 0.65, glow, 0.28),
                ((width * 0.50, height * 0.66), width * 0.85, accent, 0.14),
            ],
            grid_alpha=9,
            grid_step=max(84, width // 12),
        )
        draw = ImageDraw.Draw(canvas, "RGBA")
        # Full-bleed top accent bar
        bar_h = max(6, int(round(height * 0.004)))
        draw.rectangle((0, 0, width, bar_h), fill=(*accent, 255))

        margin_x = int(round(width * 0.085))
        content_w = width - margin_x * 2

        # Header vertical metrics scaled cleanly to canvas size
        is_tablet = width >= 1800
        eyebrow_y = int(round(height * (0.048 if not is_tablet else 0.042)))
        f_eyebrow = load_font(FONT_JAKARTA_SEMI, max(20, int(round(width * (0.023 if not is_tablet else 0.016)))))
        sq = max(12, int(round(f_eyebrow.size * 0.68)))
        draw.rectangle((margin_x, eyebrow_y + 4, margin_x + sq, eyebrow_y + 4 + sq), fill=(*accent, 255))
        draw_tracked_text(
            draw,
            (margin_x + sq + int(sq * 0.85), eyebrow_y),
            eyebrow,
            f_eyebrow,
            (*accent, 255),
            tracking=2.0,
        )

        # Headline (Outfit Black, tight leading)
        hl_start = int(round(width * (0.082 if not is_tablet else 0.056)))
        f_hl, hl_lines = _fit_headline_lines(draw, headline, FONT_OUTFIT_BLACK, content_w, hl_start)
        y_cursor = eyebrow_y + int(round(f_eyebrow.size * 2.1))
        line_step = int(round(f_hl.size * 1.04))
        for ln in hl_lines:
            draw.text((margin_x - 3, y_cursor), ln, font=f_hl, fill=(*ARENA, 255))
            y_cursor += line_step

        # Subtitle (single crisp line)
        y_cursor += int(round(f_hl.size * 0.24))
        sub_start = int(round(width * (0.032 if not is_tablet else 0.021)))
        f_sub = _fit_single_line_font(draw, subtitle, FONT_JAKARTA_REG, content_w, sub_start)
        draw.text((margin_x, y_cursor), subtitle, font=f_sub, fill=(*ARENA_MUTED, 255))
        y_cursor += int(round(f_sub.size * 1.85))

        # Subtle hairline separator + pill tags right on iPad / tall iPhone
        draw.line([(margin_x, y_cursor), (width - margin_x, y_cursor)], fill=(*BORDER_SUBTLE, 180), width=2)
        frame_top = y_cursor + int(round(height * 0.028))

        # Footer brand strip
        footer_h = int(round(height * 0.052))
        frame_bottom = height - footer_h
        bezel = max(10, int(round(width * 0.011)))
        _paste_framed_screenshot(
            canvas,
            raw_img,
            (margin_x, frame_top, width - margin_x, frame_bottom),
            accent=accent,
            bezel=bezel,
        )

        # Tiny Moodtime footer signature
        foot_f = load_font(FONT_JAKARTA_SEMI, max(18, int(round(width * (0.019 if not is_tablet else 0.013)))))
        mark_sz = max(24, int(round(foot_f.size * 1.35)))
        mark = iso_badge.resize((mark_sz, mark_sz), Image.LANCZOS)
        fy = height - int(round(footer_h * 0.68))
        canvas.alpha_composite(mark, (margin_x, fy))
        draw_tracked_text(
            draw,
            (margin_x + mark_sz + 14, fy + int(mark_sz * 0.12)),
            "MOODTIME · BRUSAN",
            foot_f,
            (*ARENA_DIM, 255),
            tracking=2.0,
        )
        # Right pill badge in footer
        pill_f = load_font(FONT_JAKARTA_SEMI, max(16, int(round(foot_f.size * 0.88))))
        pill_label = pills[0]
        pw_est = measure_tracked_text(pill_label, pill_f, tracking=1.6) + 38
        draw_pill(
            canvas,
            (int(width - margin_x - pw_est), fy - 4),
            pill_label,
            pill_f,
            accent,
            accent,
            fill_rgba=(*accent, 28),
            pad_x=18,
            pad_y=7,
            border_width=2,
            tracking=1.6,
        )
        return canvas.convert("RGB")

    # --- LANDSCAPE (android/tablet 1920x1200) ---
    canvas = build_editorial_bg(
        width,
        height,
        glows=[
            ((width * 0.22, height * 0.25), width * 0.42, glow, 0.25),
            ((width * 0.72, height * 0.56), width * 0.48, accent, 0.16),
        ],
        grid_alpha=10,
        grid_step=96,
    )
    draw = ImageDraw.Draw(canvas, "RGBA")
    draw.rectangle((0, 0, width, 6), fill=(*accent, 255))

    margin_x = 92
    left_col_w = int(round(width * 0.39))
    right_x0 = margin_x + left_col_w + 56
    right_x1 = width - margin_x

    # Vertically balanced left editorial column
    f_eyebrow = load_font(FONT_JAKARTA_SEMI, 23)
    eyebrow_y = 290
    draw.rectangle((margin_x, eyebrow_y + 5, margin_x + 16, eyebrow_y + 21), fill=(*accent, 255))
    draw_tracked_text(draw, (margin_x + 30, eyebrow_y), eyebrow, f_eyebrow, (*accent, 255), tracking=2.0)

    f_hl, hl_lines = _fit_headline_lines(draw, headline, FONT_OUTFIT_BLACK, left_col_w, 84)
    yc = eyebrow_y + 62
    for ln in hl_lines:
        draw.text((margin_x - 3, yc), ln, font=f_hl, fill=(*ARENA, 255))
        yc += int(round(f_hl.size * 1.06))

    yc += 22
    f_sub = _fit_single_line_font(draw, subtitle, FONT_JAKARTA_REG, left_col_w, 29, min_size=20)
    # Wrap subtitle gently onto 2 lines if narrow left column makes it too small
    if text_size(draw, subtitle, load_font(FONT_JAKARTA_REG, 27))[0] > left_col_w:
        f_sub = load_font(FONT_JAKARTA_REG, 27)
        words = subtitle.split()
        ln1, ln2 = [], []
        for wd in words:
            cand = " ".join(ln1 + [wd])
            if not ln2 and text_size(draw, cand, f_sub)[0] <= left_col_w:
                ln1.append(wd)
            else:
                ln2.append(wd)
        draw.text((margin_x, yc), " ".join(ln1), font=f_sub, fill=(*ARENA_MUTED, 255))
        yc += int(round(f_sub.size * 1.42))
        if ln2:
            draw.text((margin_x, yc), " ".join(ln2), font=f_sub, fill=(*ARENA_MUTED, 255))
            yc += int(round(f_sub.size * 1.42))
    else:
        draw.text((margin_x, yc), subtitle, font=f_sub, fill=(*ARENA_MUTED, 255))
        yc += int(round(f_sub.size * 1.6))

    # Two capsule pills
    yc += 26
    f_pill = load_font(FONT_JAKARTA_SEMI, 20)
    pb = draw_pill(
        canvas, (margin_x, yc), pills[0], f_pill, accent, accent,
        fill_rgba=(*accent, 28), pad_x=24, pad_y=12, border_width=2, tracking=1.6,
    )
    if len(pills) > 1:
        draw_pill(
            canvas, (pb[2] + 16, yc), pills[1], f_pill, ARENA, ARENA,
            fill_rgba=(*ARENA, 20), pad_x=24, pad_y=12, border_width=2, tracking=1.6,
        )

    # Bottom footer inside left column
    mark = iso_badge.resize((34, 34), Image.LANCZOS)
    canvas.alpha_composite(mark, (margin_x, height - 104))
    draw_tracked_text(
        draw,
        (margin_x + 48, height - 98),
        "MOODTIME · BRUSAN · ARENA & SILICIO",
        load_font(FONT_JAKARTA_SEMI, 18),
        (*ARENA_DIM, 255),
        tracking=1.8,
    )

    # Right framed showcase
    _paste_framed_screenshot(
        canvas,
        raw_img,
        (right_x0, 76, right_x1, height - 76),
        accent=accent,
        bezel=14,
    )
    return canvas.convert("RGB")


def compose_all(raw_dir: Path) -> List[Path]:
    outputs: List[Path] = []
    # Also refresh feature graphic using real captured screens when available
    fg = generate_feature_graphic(raw_dir=raw_dir)
    outputs.append(fg)

    iso_badge = render_isotipo_png(size=128, bg_hex=None, scale_frac=0.88)

    missing: List[str] = []
    for lang in ("es", "en"):
        for spec in SLIDE_SPECS:
            stem = str(spec["stem"])
            num = str(spec["num"])
            phone_raw = raw_dir / lang / f"{stem}.png"
            tablet_raw = raw_dir / lang / "tablet" / f"{stem}.png"
            if not phone_raw.exists() and not tablet_raw.exists():
                missing.append(f"{lang}/{stem}.png")
                continue

            for subdir, w, h, orientation, prefer_tablet in FORMATS:
                src = tablet_raw if (prefer_tablet and tablet_raw.exists()) else phone_raw
                if not src.exists():
                    src = tablet_raw
                out_dir = SCREENSHOTS_DIR / subdir / lang
                out_dir.mkdir(parents=True, exist_ok=True)
                out_file = out_dir / f"{num}.png"
                composed = compose_screenshot(src, spec, lang, w, h, orientation, iso_badge)
                composed.convert("RGB").save(out_file, format="PNG", compress_level=4)
                outputs.append(out_file)

    if missing:
        print(f"[warn] Skipped missing raw screenshots ({len(missing)}): {', '.join(missing)}", file=sys.stderr)
    return outputs


# ---------------------------------------------------------------------------
# Verification helper
# ---------------------------------------------------------------------------
def verify_image(path: Path, expected_size: Tuple[int, int], require_rgb: bool = True) -> None:
    with Image.open(path) as im:
        if im.size != expected_size:
            raise AssertionError(f"{path}: expected size {expected_size}, got {im.size}")
        if require_rgb and im.mode != "RGB":
            raise AssertionError(f"{path}: expected RGB mode (no alpha), got {im.mode}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Moodtime store graphics and framed screenshots.")
    parser.add_argument("--graphics-only", action="store_true", help="Generate store icons and feature graphic only.")
    parser.add_argument("--compose", action="store_true", help="Compose framed store screenshots from raw captures.")
    parser.add_argument("--raw-dir", type=Path, default=None, help="Directory with {es,en}/01-tormenta.png ... raw PNGs.")
    args = parser.parse_args()

    if not args.graphics_only and not args.compose:
        parser.error("Specify --graphics-only and/or --compose --raw-dir <dir>.")
    if args.compose and not args.raw_dir:
        parser.error("--compose requires --raw-dir <dir>.")

    generated: List[Path] = []
    if args.graphics_only:
        generated.extend(generate_icons())
        generated.append(generate_feature_graphic(raw_dir=None))
        verify_image(GRAPHICS_DIR / "icon-512x512.png", (512, 512), require_rgb=True)
        verify_image(GRAPHICS_DIR / "app-icon-1024x1024.png", (1024, 1024), require_rgb=True)
        verify_image(GRAPHICS_DIR / "feature-graphic-1024x500.png", (1024, 500), require_rgb=True)

    if args.compose:
        if not args.raw_dir.exists():
            print(f"[error] --raw-dir does not exist: {args.raw_dir}", file=sys.stderr)
            return 1
        # Keep icons present if compose is invoked alone
        if not (GRAPHICS_DIR / "icon-512x512.png").exists() or not (GRAPHICS_DIR / "app-icon-1024x1024.png").exists():
            generated.extend(generate_icons())
        generated.extend(compose_all(args.raw_dir))
        verify_image(GRAPHICS_DIR / "feature-graphic-1024x500.png", (1024, 500), require_rgb=True)

    for p in generated:
        with Image.open(p) as im:
            print(f"OK  {p.relative_to(REPO_ROOT)}  ({im.size[0]}x{im.size[1]}, {im.mode}, {p.stat().st_size:,} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
