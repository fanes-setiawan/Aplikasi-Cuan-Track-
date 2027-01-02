#!/usr/bin/env python3
"""Generate deterministic Cuan Flow — Connected Finance master SVG & PNG assets.

All vector SVGs and supersampled high-resolution PNGs share the exact same
normalized 0..100 parametric geometry as lib/core/widgets/cuan_flow_logo.dart.

Usage:
    python3 tool/generate_brand_assets.py
"""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
BRAND_DIR = ROOT / "assets" / "brand"
LOGO_DIR = ROOT / "assets" / "logo"

# Brand Palette (CUAN FLOW — Connected Finance)
ROSE_PINK = "#E11D62"
DEEP_ROSE = "#BE185D"
BRIGHT_ROSE = "#F472B6"
SOFT_PINK = "#F9A8D4"
EMERALD = "#059669"
DEEP_EMERALD = "#047857"
MINT = "#6EE7B7"
BRIGHT_EMERALD = "#10B981"
WHITE = "#FFFFFF"
DARK_INK = "#0F172A"

# Normalized 0..100 geometry (matches CuanFlowLogoPainter in Dart)
# Optically centered (+2.2 right) so the open-right C balances inside circles/squircles.
CENTER = (52.2, 50.0)
OUTER_R = 33.5
OUTER_STROKE = 10.8
INNER_R = 19.6
INNER_STROKE = 7.8
HUB_CENTER = (54.4, 50.0)
HUB_R = 6.6

# Angles in degrees (0 = +x right, 90 = +y down, clockwise)
# Upper outer arc: from left spine (176 deg) over top (270 deg) to upper-right (322 deg)
UPPER_ARC = (176.0, 322.0)
# Lower outer arc: from lower-right (38 deg) around bottom (90 deg) to left spine (184 deg)
LOWER_ARC = (38.0, 184.0)
# Inner mint connected arc: dynamic upward flow from lower-left (116 deg) to upper-right (304 deg)
INNER_ARC = (116.0, 304.0)


def hex_to_rgba(hex_color: str, alpha: int = 255) -> tuple[int, int, int, int]:
    h = hex_color.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), alpha)


def lerp_color(
    c1: tuple[int, int, int, int], c2: tuple[int, int, int, int], t: float
) -> tuple[int, int, int, int]:
    t = max(0.0, min(1.0, t))
    return tuple(int(round(c1[i] + (c2[i] - c1[i]) * t)) for i in range(4))


def polar(cx: float, cy: float, r: float, deg: float) -> tuple[float, float]:
    rad = math.radians(deg)
    return (cx + r * math.cos(rad), cy + r * math.sin(rad))


def svg_arc_path(cx: float, cy: float, r: float, start_deg: float, end_deg: float) -> str:
    x1, y1 = polar(cx, cy, r, start_deg)
    x2, y2 = polar(cx, cy, r, end_deg)
    sweep = (end_deg - start_deg) % 360.0
    large_arc = 1 if sweep > 180.0 else 0
    return f"M {x1:.3f} {y1:.3f} A {r:.3f} {r:.3f} 0 {large_arc} 1 {x2:.3f} {y2:.3f}"


def write_symbol_svg(path: Path, variant: str) -> None:
    upper_d = svg_arc_path(*CENTER, OUTER_R, *UPPER_ARC)
    lower_d = svg_arc_path(*CENTER, OUTER_R, *LOWER_ARC)
    inner_d = svg_arc_path(*CENTER, INNER_R, *INNER_ARC)

    if variant == "rose":
        defs = f"""  <defs>
    <linearGradient id="upperGrad" x1="15%" y1="50%" x2="88%" y2="12%">
      <stop offset="0%" stop-color="{DEEP_ROSE}" />
      <stop offset="100%" stop-color="{ROSE_PINK}" />
    </linearGradient>
    <linearGradient id="lowerGrad" x1="88%" y1="88%" x2="15%" y2="50%">
      <stop offset="0%" stop-color="{ROSE_PINK}" />
      <stop offset="100%" stop-color="{DEEP_ROSE}" />
    </linearGradient>
    <linearGradient id="innerGrad" x1="25%" y1="75%" x2="82%" y2="20%">
      <stop offset="0%" stop-color="{SOFT_PINK}" />
      <stop offset="100%" stop-color="{BRIGHT_ROSE}" />
    </linearGradient>
    <linearGradient id="hubGrad" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="{ROSE_PINK}" />
      <stop offset="100%" stop-color="{DEEP_ROSE}" />
    </linearGradient>
  </defs>"""
        upper_stroke = "url(#upperGrad)"
        lower_stroke = "url(#lowerGrad)"
        inner_stroke = "url(#innerGrad)"
        hub_fill = "url(#hubGrad)"
        inner_opacity = "1"
    elif variant == "color":
        defs = f"""  <defs>
    <linearGradient id="upperGrad" x1="15%" y1="50%" x2="88%" y2="12%">
      <stop offset="0%" stop-color="{DEEP_EMERALD}" />
      <stop offset="100%" stop-color="{EMERALD}" />
    </linearGradient>
    <linearGradient id="lowerGrad" x1="88%" y1="88%" x2="15%" y2="50%">
      <stop offset="0%" stop-color="{EMERALD}" />
      <stop offset="100%" stop-color="{DEEP_EMERALD}" />
    </linearGradient>
    <linearGradient id="innerGrad" x1="25%" y1="75%" x2="82%" y2="20%">
      <stop offset="0%" stop-color="{MINT}" />
      <stop offset="100%" stop-color="{BRIGHT_EMERALD}" />
    </linearGradient>
    <linearGradient id="hubGrad" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="{EMERALD}" />
      <stop offset="100%" stop-color="{DEEP_EMERALD}" />
    </linearGradient>
  </defs>"""
        upper_stroke = "url(#upperGrad)"
        lower_stroke = "url(#lowerGrad)"
        inner_stroke = "url(#innerGrad)"
        hub_fill = "url(#hubGrad)"
        inner_opacity = "1"
    elif variant == "white":
        defs = ""
        upper_stroke = WHITE
        lower_stroke = WHITE
        inner_stroke = WHITE
        hub_fill = WHITE
        inner_opacity = "0.78"
    else:  # dark
        defs = ""
        upper_stroke = DARK_INK
        lower_stroke = DARK_INK
        inner_stroke = DARK_INK
        hub_fill = DARK_INK
        inner_opacity = "0.68"

    svg = f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" fill="none">
{defs}
  <path d="{lower_d}" stroke="{lower_stroke}" stroke-width="{OUTER_STROKE}" stroke-linecap="round" />
  <path d="{upper_d}" stroke="{upper_stroke}" stroke-width="{OUTER_STROKE}" stroke-linecap="round" />
  <path d="{inner_d}" stroke="{inner_stroke}" stroke-opacity="{inner_opacity}" stroke-width="{INNER_STROKE}" stroke-linecap="round" />
  <circle cx="{HUB_CENTER[0]}" cy="{HUB_CENTER[1]}" r="{HUB_R}" fill="{hub_fill}" />
</svg>
"""
    path.write_text(svg, encoding="utf-8")


def write_wordmark_svg(path: Path, dark_mode: bool) -> None:
    upper_d = svg_arc_path(*CENTER, OUTER_R, *UPPER_ARC)
    lower_d = svg_arc_path(*CENTER, OUTER_R, *LOWER_ARC)
    inner_d = svg_arc_path(*CENTER, INNER_R, *INNER_ARC)
    cuan_color = WHITE if dark_mode else DARK_INK
    track_color = MINT if dark_mode else ROSE_PINK
    outer_deep = BRIGHT_EMERALD if dark_mode else DEEP_ROSE
    outer_bright = EMERALD if dark_mode else ROSE_PINK
    inner_start = MINT if dark_mode else SOFT_PINK
    inner_end = BRIGHT_EMERALD if dark_mode else BRIGHT_ROSE

    svg = f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 380 100" fill="none">
  <defs>
    <linearGradient id="upperGrad" x1="15%" y1="50%" x2="88%" y2="12%">
      <stop offset="0%" stop-color="{outer_deep}" />
      <stop offset="100%" stop-color="{outer_bright}" />
    </linearGradient>
    <linearGradient id="lowerGrad" x1="88%" y1="88%" x2="15%" y2="50%">
      <stop offset="0%" stop-color="{outer_bright}" />
      <stop offset="100%" stop-color="{outer_deep}" />
    </linearGradient>
    <linearGradient id="innerGrad" x1="25%" y1="75%" x2="82%" y2="20%">
      <stop offset="0%" stop-color="{inner_start}" />
      <stop offset="100%" stop-color="{inner_end}" />
    </linearGradient>
    <linearGradient id="hubGrad" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="{outer_bright}" />
      <stop offset="100%" stop-color="{outer_deep}" />
    </linearGradient>
  </defs>
  <g transform="translate(8, 10) scale(0.8)">
    <path d="{lower_d}" stroke="url(#lowerGrad)" stroke-width="{OUTER_STROKE}" stroke-linecap="round" />
    <path d="{upper_d}" stroke="url(#upperGrad)" stroke-width="{OUTER_STROKE}" stroke-linecap="round" />
    <path d="{inner_d}" stroke="url(#innerGrad)" stroke-width="{INNER_STROKE}" stroke-linecap="round" />
    <circle cx="{HUB_CENTER[0]}" cy="{HUB_CENTER[1]}" r="{HUB_R}" fill="url(#hubGrad)" />
  </g>
  <text x="106" y="61" font-family="Inter, -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif" font-size="32" font-weight="700" letter-spacing="2.4">
    <tspan fill="{cuan_color}">CUAN </tspan><tspan fill="{track_color}">TRACK</tspan>
  </text>
</svg>
"""
    path.write_text(svg, encoding="utf-8")


def draw_gradient_arc(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    radius: float,
    stroke_px: float,
    start_deg: float,
    end_deg: float,
    c_start: tuple[int, int, int, int],
    c_end: tuple[int, int, int, int],
    steps: int = 360,
) -> None:
    r_cap = stroke_px / 2.0
    for i in range(steps + 1):
        t = i / steps
        deg = start_deg + (end_deg - start_deg) * t
        x, y = polar(cx, cy, radius, deg)
        color = lerp_color(c_start, c_end, t)
        draw.ellipse((x - r_cap, y - r_cap, x + r_cap, y + r_cap), fill=color)


def render_symbol_png(
    output_path: Path,
    size: int,
    scale_ratio: float = 0.88,
    background_hex: str | None = None,
    variant: str = "color",
    supersample: int = 4,
) -> None:
    """Render ultra-crisp supersampled PNG from exact parametric geometry."""
    hi = size * supersample
    if background_hex is not None:
        img = Image.new("RGBA", (hi, hi), hex_to_rgba(background_hex, 255))
    else:
        img = Image.new("RGBA", (hi, hi), (0, 0, 0, 0))

    draw = ImageDraw.Draw(img, "RGBA")

    # Map normalized 0..100 box into centered box of size (hi * scale_ratio)
    box = hi * scale_ratio
    offset = (hi - box) / 2.0
    u = box / 100.0

    cx = offset + CENTER[0] * u
    cy = offset + CENTER[1] * u

    if variant == "rose":
        lower_c0, lower_c1 = hex_to_rgba(ROSE_PINK), hex_to_rgba(DEEP_ROSE)
        upper_c0, upper_c1 = hex_to_rgba(DEEP_ROSE), hex_to_rgba(ROSE_PINK)
        inner_c0, inner_c1 = hex_to_rgba(SOFT_PINK), hex_to_rgba(BRIGHT_ROSE)
        hub_c = hex_to_rgba(ROSE_PINK)
    elif variant == "color":
        lower_c0, lower_c1 = hex_to_rgba(EMERALD), hex_to_rgba(DEEP_EMERALD)
        upper_c0, upper_c1 = hex_to_rgba(DEEP_EMERALD), hex_to_rgba(EMERALD)
        inner_c0, inner_c1 = hex_to_rgba(MINT), hex_to_rgba(BRIGHT_EMERALD)
        hub_c = hex_to_rgba(EMERALD)
    elif variant == "white":
        lower_c0 = lower_c1 = upper_c0 = upper_c1 = hex_to_rgba(WHITE)
        inner_c0 = inner_c1 = hex_to_rgba(WHITE, 200)
        hub_c = hex_to_rgba(WHITE)
    else:
        lower_c0 = lower_c1 = upper_c0 = upper_c1 = hex_to_rgba(DARK_INK)
        inner_c0 = inner_c1 = hex_to_rgba(DARK_INK, 175)
        hub_c = hex_to_rgba(DARK_INK)

    # 1. Lower outer arc
    draw_gradient_arc(
        draw,
        cx,
        cy,
        OUTER_R * u,
        OUTER_STROKE * u,
        LOWER_ARC[0],
        LOWER_ARC[1],
        lower_c0,
        lower_c1,
    )
    # 2. Upper outer arc
    draw_gradient_arc(
        draw,
        cx,
        cy,
        OUTER_R * u,
        OUTER_STROKE * u,
        UPPER_ARC[0],
        UPPER_ARC[1],
        upper_c0,
        upper_c1,
    )
    # 3. Inner mint connected flow arc
    draw_gradient_arc(
        draw,
        cx,
        cy,
        INNER_R * u,
        INNER_STROKE * u,
        INNER_ARC[0],
        INNER_ARC[1],
        inner_c0,
        inner_c1,
    )
    # 4. Control Hub node (crisp solid orb for razor-sharp legibility at 48px)
    hx = offset + HUB_CENTER[0] * u
    hy = offset + HUB_CENTER[1] * u
    hr = HUB_R * u
    draw.ellipse((hx - hr, hy - hr, hx + hr, hy + hr), fill=hub_c)

    out = img.resize((size, size), Image.Resampling.LANCZOS)
    if background_hex is not None:
        # iOS App Store icons must not contain alpha channel
        out = out.convert("RGB")
    out.save(output_path, format="PNG", optimize=True)


def main() -> None:
    BRAND_DIR.mkdir(parents=True, exist_ok=True)
    LOGO_DIR.mkdir(parents=True, exist_ok=True)

    # Master SVGs (Rose Pink matching default Light theme)
    write_symbol_svg(BRAND_DIR / "cuan_flow_symbol_color.svg", "rose")
    write_symbol_svg(BRAND_DIR / "cuan_flow_symbol_white.svg", "white")
    write_symbol_svg(BRAND_DIR / "cuan_flow_symbol_dark.svg", "dark")
    write_wordmark_svg(BRAND_DIR / "cuan_flow_wordmark_light.svg", dark_mode=False)
    write_wordmark_svg(BRAND_DIR / "cuan_flow_wordmark_dark.svg", dark_mode=True)

    # Also keep legacy assets/logo/logo_app.svg synced to master
    write_symbol_svg(LOGO_DIR / "logo_app.svg", "rose")

    # Master Transparent High-Res PNGs
    render_symbol_png(
        BRAND_DIR / "cuan_flow_symbol_color.png",
        size=1024,
        scale_ratio=0.92,
        background_hex=None,
        variant="rose",
    )
    render_symbol_png(
        BRAND_DIR / "cuan_flow_symbol_white.png",
        size=1024,
        scale_ratio=0.92,
        background_hex=None,
        variant="white",
    )
    render_symbol_png(
        BRAND_DIR / "cuan_flow_symbol_dark.png",
        size=1024,
        scale_ratio=0.92,
        background_hex=None,
        variant="dark",
    )

    # Android Adaptive Icon Foreground (flutter_launcher_icons wraps this in a
    # 16% <inset>, leaving the 68% safe zone; 0.86 fills ~58.5% of 108dp cleanly)
    render_symbol_png(
        BRAND_DIR / "cuan_flow_launcher_foreground.png",
        size=1024,
        scale_ratio=0.86,
        background_hex=None,
        variant="rose",
    )

    # Android 13+ Adaptive Monochrome Foreground
    render_symbol_png(
        BRAND_DIR / "cuan_flow_launcher_monochrome.png",
        size=1024,
        scale_ratio=0.86,
        background_hex=None,
        variant="dark",
    )

    # iOS App Icon (1024x1024 opaque #FFFFFF background, 76% clean breathing room)
    render_symbol_png(
        BRAND_DIR / "cuan_flow_ios_icon.png",
        size=1024,
        scale_ratio=0.76,
        background_hex=WHITE,
        variant="rose",
    )

    # Android 12+ Native Splash icon (1152x1152 transparent with centered 52% mark)
    render_symbol_png(
        BRAND_DIR / "cuan_flow_splash_android12.png",
        size=1152,
        scale_ratio=0.52,
        background_hex=None,
        variant="rose",
    )

    # Seamless Connected Motion seed dot for Light Native Splash (Rose Pink
    # matching Rose Pink Light theme so handoff into Flutter has zero color jump)
    seed_hi = 1152 * 2
    seed_img = Image.new("RGBA", (seed_hi, seed_hi), (0, 0, 0, 0))
    seed_draw = ImageDraw.Draw(seed_img, "RGBA")
    sc = seed_hi / 2.0
    r_halo = seed_hi * 0.085
    r_dot = seed_hi * 0.042
    seed_draw.ellipse(
        (sc - r_halo, sc - r_halo, sc + r_halo, sc + r_halo),
        fill=hex_to_rgba(SOFT_PINK, 78),
    )
    seed_draw.ellipse(
        (sc - r_dot, sc - r_dot, sc + r_dot, sc + r_dot),
        fill=hex_to_rgba(ROSE_PINK, 255),
    )
    seed_img.resize((1152, 1152), Image.Resampling.LANCZOS).save(
        BRAND_DIR / "cuan_flow_splash_seed.png", format="PNG", optimize=True
    )
    seed_img.resize((512, 512), Image.Resampling.LANCZOS).save(
        BRAND_DIR / "cuan_flow_splash_seed_512.png", format="PNG", optimize=True
    )

    # Dark-mode seed dot (Bright Mint orb matching #111315 dark splash canvas)
    dark_seed_img = Image.new("RGBA", (seed_hi, seed_hi), (0, 0, 0, 0))
    dark_seed_draw = ImageDraw.Draw(dark_seed_img, "RGBA")
    dark_seed_draw.ellipse(
        (sc - r_halo, sc - r_halo, sc + r_halo, sc + r_halo),
        fill=hex_to_rgba(MINT, 78),
    )
    dark_seed_draw.ellipse(
        (sc - r_dot, sc - r_dot, sc + r_dot, sc + r_dot),
        fill=hex_to_rgba(MINT, 255),
    )
    dark_seed_img.resize((1152, 1152), Image.Resampling.LANCZOS).save(
        BRAND_DIR / "cuan_flow_splash_seed_dark.png", format="PNG", optimize=True
    )
    dark_seed_img.resize((512, 512), Image.Resampling.LANCZOS).save(
        BRAND_DIR / "cuan_flow_splash_seed_dark_512.png", format="PNG", optimize=True
    )

    # Native Splash centered mark (512x512 transparent for Android pre-12 & iOS)
    render_symbol_png(
        BRAND_DIR / "cuan_flow_splash_mark.png",
        size=512,
        scale_ratio=0.80,
        background_hex=None,
        variant="rose",
    )

    # Sync legacy assets/logo/logo_app.png (used by snackbar & PDF report watermark)
    render_symbol_png(
        LOGO_DIR / "logo_app.png",
        size=512,
        scale_ratio=0.90,
        background_hex=None,
        variant="rose",
    )

    print("Generated all Cuan Flow brand SVG and PNG assets successfully.")


if __name__ == "__main__":
    main()
