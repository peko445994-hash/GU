#!/usr/bin/env python3
"""
Painterly Impasto Oil-Painting Texture & 2D Normal Map Generator (v3)
Matches the official visual benchmark (wicked_authentic_hunt_glade.jpg):
- Multi-octave rotated FBM terrain (zero grid artifacts!)
- Directional impasto oil brushwork across sunlit caramel-ochre clearing & deep emerald pine shadows
- Broad, moss-embedded sunken sandstone ruin flagstones (no cartoon outlines)
- Rich organic pine-bough & rocky diorama foreground frame
"""
import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "art")
os.makedirs(OUT_DIR, exist_ok=True)


def clamp(v, lo, hi):
    return lo if v < lo else hi if v > hi else v


def make_rotated_noise(size: int, grid: int, seed: int, angle_deg: float) -> list:
    rng = random.Random(seed)
    pad = grid * 2 + 4
    vals = [[rng.random() for _ in range(pad)] for _ in range(pad)]
    rad = math.radians(angle_deg)
    ca, sa = math.cos(rad), math.sin(rad)
    half = size * 0.5
    out = [[0.0] * size for _ in range(size)]
    for y in range(size):
        dy = (y - half) / size
        for x in range(size):
            dx = (x - half) / size
            rx = (dx * ca - dy * sa + 0.75) * grid
            ry = (dx * sa + dy * ca + 0.75) * grid
            ix = int(math.floor(rx)) % (pad - 1)
            iy = int(math.floor(ry)) % (pad - 1)
            tx = rx - math.floor(rx)
            ty = ry - math.floor(ry)
            tx = tx * tx * (3.0 - 2.0 * tx)
            ty = ty * ty * (3.0 - 2.0 * ty)
            v00 = vals[iy][ix]
            v10 = vals[iy][ix + 1]
            v01 = vals[iy + 1][ix]
            v11 = vals[iy + 1][ix + 1]
            top = v00 + (v10 - v00) * tx
            bot = v01 + (v11 - v01) * tx
            out[y][x] = top + (bot - top) * ty
    return out


def height_to_normal(height_img: Image.Image, strength: float = 2.6) -> Image.Image:
    w, h = height_img.size
    src = height_img.load()
    out = Image.new("RGB", (w, h), (128, 128, 255))
    dst = out.load()
    for y in range(h):
        ym = max(0, y - 1)
        yp = min(h - 1, y + 1)
        for x in range(w):
            xm = max(0, x - 1)
            xp = min(w - 1, x + 1)
            tl = src[xm, ym] / 255.0
            t = src[x, ym] / 255.0
            tr = src[xp, ym] / 255.0
            l = src[xm, y] / 255.0
            r = src[xp, y] / 255.0
            bl = src[xm, yp] / 255.0
            b = src[x, yp] / 255.0
            br = src[xp, yp] / 255.0
            dx = (tr + 2.0 * r + br) - (tl + 2.0 * l + bl)
            dy = (bl + 2.0 * b + br) - (tl + 2.0 * t + tr)
            nx = -dx * strength
            ny = -dy * strength
            nz = 1.0
            inv = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            dst[x, y] = (
                int(clamp((nx * inv * 0.5 + 0.5) * 255.0, 0, 255)),
                int(clamp((ny * inv * 0.5 + 0.5) * 255.0, 0, 255)),
                int(clamp((nz * inv * 0.5 + 0.5) * 255.0, 0, 255)),
            )
    return out


def draw_oil_stroke(draw: ImageDraw.ImageDraw, cx: float, cy: float, length: float, width: float, angle: float, color):
    ca, sa = math.cos(angle), math.sin(angle)
    nx, ny = -sa, ca
    hl, hw = length * 0.5, width * 0.5
    pts = [
        (cx - ca * hl, cy - sa * hl),
        (cx - ca * hl * 0.45 + nx * hw, cy - sa * hl * 0.45 + ny * hw),
        (cx + ca * hl * 0.45 + nx * hw * 0.9, cy + sa * hl * 0.45 + ny * hw * 0.9),
        (cx + ca * hl, cy + sa * hl),
        (cx + ca * hl * 0.45 - nx * hw * 0.9, cy + sa * hl * 0.45 - ny * hw * 0.9),
        (cx - ca * hl * 0.45 - nx * hw, cy - sa * hl * 0.45 - ny * hw),
    ]
    draw.polygon(pts, fill=color)


def paint_velvety_glade():
    S = 256
    n1 = make_rotated_noise(S, 5, 101, 23.0)
    n2 = make_rotated_noise(S, 11, 202, 67.0)
    n3 = make_rotated_noise(S, 23, 303, 129.0)
    n4 = make_rotated_noise(S, 41, 404, 17.0)

    base = Image.new("RGB", (S, S))
    hbase = Image.new("L", (S, S))
    bpx = base.load()
    hpx = hbase.load()

    half = S * 0.5
    for y in range(S):
        for x in range(S):
            dx = (x - half) / half
            dy = (y - half) / half
            d = math.sqrt(dx * dx + dy * dy)
            fbm = n1[y][x] * 0.46 + n2[y][x] * 0.28 + n3[y][x] * 0.17 + n4[y][x] * 0.09
            edge = clamp((d + (fbm - 0.5) * 0.34) / 0.96, 0.0, 1.0)

            # Warm Caravaggio caramel-ochre clearing -> umber moss -> velvety deep pine shadow
            if edge < 0.48:
                u = edge / 0.48
                r = 172 * (1 - u) + 118 * u + (fbm - 0.5) * 32
                g = 132 * (1 - u) + 94 * u + (fbm - 0.5) * 26
                b = 78 * (1 - u) + 56 * u + (fbm - 0.5) * 18
            else:
                u = (edge - 0.48) / 0.52
                r = 118 * (1 - u) + 26 * u + (fbm - 0.5) * 24
                g = 94 * (1 - u) + 42 * u + (fbm - 0.5) * 28
                b = 56 * (1 - u) + 28 * u + (fbm - 0.5) * 18

            # Organic feathered olive-moss patches (no hard edges!)
            moss_raw = (n2[y][x] * 0.65 + n3[y][x] * 0.35) - 0.54
            moss = clamp(moss_raw * 2.2, 0.0, 1.0) * (0.28 + edge * 0.72)
            moss = moss * moss * (3.0 - 2.0 * moss)
            r = r * (1 - moss * 0.78) + 64 * (moss * 0.78)
            g = g * (1 - moss * 0.78) + 86 * (moss * 0.78)
            b = b * (1 - moss * 0.78) + 44 * (moss * 0.78)

            bpx[x, y] = (int(clamp(r, 0, 255)), int(clamp(g, 0, 255)), int(clamp(b, 0, 255)))
            hpx[x, y] = int(clamp(100 + (fbm - 0.5) * 56 + moss * 20, 30, 225))

    W = 1024
    albedo = base.resize((W, W), Image.Resampling.BICUBIC).convert("RGBA")
    height = hbase.resize((W, W), Image.Resampling.BICUBIC)

    rng = random.Random(777)
    cx, cy = W // 2, W // 2

    # 1. Broad, sunken, moss-embedded ancient weathered sandstone slabs (subtle, painterly!)
    stone_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    sd = ImageDraw.Draw(stone_layer)
    hd = ImageDraw.Draw(height)
    placed = []
    for i in range(42):
        # Cluster loosely along an old diagonal hunter trail & partial weathered perimeter slabs
        if i < 24:
            t = rng.uniform(-0.82, 0.82)
            sx = cx + t * 340 + rng.uniform(-95, 95)
            sy = cy + t * 115 + rng.uniform(-110, 110)
        else:
            ang = rng.uniform(0, math.tau)
            rad_ring = rng.uniform(255, 365)
            sx = cx + math.cos(ang) * rad_ring
            sy = cy + math.sin(ang) * rad_ring
        if math.hypot(sx - cx, sy - cy) > 395:
            continue
        rw = rng.uniform(34, 58)
        rh = rng.uniform(26, 44)
        if any(math.hypot(sx - px, sy - py) < (max(rw, rh) + pr) * 0.92 for px, py, pr in placed):
            continue
        placed.append((sx, sy, max(rw, rh)))

        rot = rng.uniform(-0.35, 0.35)
        ca, sa = math.cos(rot), math.sin(rot)
        pts = []
        for k in range(6):
            a = (k / 6.0) * math.tau + rng.uniform(-0.18, 0.18)
            lx = math.cos(a) * rw * rng.uniform(0.82, 1.08)
            ly = math.sin(a) * rh * rng.uniform(0.82, 1.08)
            pts.append((sx + lx * ca - ly * sa, sy + lx * sa + ly * ca))

        # Soft warm earth shadow recess (no harsh cartoon outline)
        rim = [(sx + (x - sx) * 1.12 + 3, sy + (y - sy) * 1.12 + 4) for (x, y) in pts]
        sd.polygon(rim, fill=(62, 54, 38, 72))
        hd.polygon(rim, fill=76)

        # Warm weathered sandstone closely harmonized with clearing ochre
        tone = rng.choice([(148, 134, 102, 145), (138, 126, 94, 135), (158, 142, 108, 150)])
        sd.polygon(pts, fill=tone)
        hd.polygon(pts, fill=168)

        # Sunlit top-left impasto highlight facet
        hi_pts = [(sx + (x - sx) * 0.66 - 4, sy + (y - sy) * 0.66 - 3) for (x, y) in pts]
        sd.polygon(hi_pts, fill=(min(255, tone[0] + 22), min(255, tone[1] + 18), min(255, tone[2] + 12), 115))
        hd.polygon(hi_pts, fill=198)

    stone_layer = stone_layer.filter(ImageFilter.GaussianBlur(radius=3.5))
    albedo = Image.alpha_composite(albedo, stone_layer)

    # 2. Painterly Impasto Oil Brushstrokes (unifies dirt, stones, and moss with hand-painted direction!)
    brush_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    bd = ImageDraw.Draw(brush_layer)
    for _ in range(1100):
        px = rng.uniform(24, W - 24)
        py = rng.uniform(24, W - 24)
        dist = math.hypot(px - cx, py - cy) / (W * 0.5)
        ang = -0.35 + rng.uniform(-0.38, 0.38)
        length = rng.uniform(28, 78)
        width = rng.uniform(7, 19)
        if dist < 0.52:
            col = rng.choice([
                (186, 144, 88, 34),
                (162, 124, 74, 32),
                (136, 106, 62, 30),
                (112, 118, 66, 26),
            ])
        elif dist < 0.80:
            col = rng.choice([
                (118, 100, 58, 34),
                (82, 98, 52, 36),
                (64, 80, 44, 34),
                (96, 82, 50, 30),
            ])
        else:
            col = rng.choice([
                (38, 56, 36, 44),
                (28, 42, 28, 46),
                (52, 68, 40, 38),
                (22, 32, 24, 48),
            ])
        draw_oil_stroke(bd, px, py, length, width, ang, col)
        hd_v = 135 if dist < 0.6 else 112
        draw_oil_stroke(hd, px, py, length * 0.8, width * 0.7, ang, hd_v)

    # Subtle weathered ancient clearing circle (hinted, not drawn like a diagram)
    for k in range(36):
        a = (k / 36.0) * math.tau + rng.uniform(-0.04, 0.04)
        rx = cx + math.cos(a) * 348
        ry = cy + math.sin(a) * 348
        draw_oil_stroke(bd, rx, ry, 48, 11, a + math.pi * 0.5, (92, 78, 52, 42))

    # Dappled wild grass blades & pine needle tufts around clearing border
    for _ in range(360):
        ang = rng.uniform(0, math.tau)
        rad = rng.uniform(240, 485)
        gx = cx + math.cos(ang) * rad
        gy = cy + math.sin(ang) * rad
        col = rng.choice([(78, 102, 50, 62), (106, 118, 58, 52), (52, 72, 40, 68)])
        draw_oil_stroke(bd, gx, gy, rng.uniform(14, 28), rng.uniform(4, 8), rng.uniform(-1.2, 1.2), col)

    brush_layer = brush_layer.filter(ImageFilter.GaussianBlur(radius=1.4))
    albedo = Image.alpha_composite(albedo, brush_layer).convert("RGB")

    height = height.filter(ImageFilter.GaussianBlur(radius=3.0))
    normal = height_to_normal(height, strength=2.2)

    albedo.save(os.path.join(OUT_DIR, "glade_ground_albedo.png"))
    normal.save(os.path.join(OUT_DIR, "glade_ground_normal.png"))
    print("Generated v3 painterly glade_ground_albedo.png & glade_ground_normal.png")


def paint_diorama_foreground():
    """Organic painterly foreground diorama frame: craggy mossy corner boulders & pine boughs."""
    W, H = 1920, 1080
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random(2026)

    # Bottom-left & bottom-right mossy craggy rock ledges (sculpted dark silhouette)
    bl_rock = [
        (0, H), (0, H - 230), (140, H - 175), (290, H - 125),
        (430, H - 72), (580, H - 20), (650, H),
    ]
    br_rock = [
        (W, H), (W, H - 245), (W - 155, H - 185), (W - 310, H - 130),
        (W - 460, H - 70), (W - 600, H - 18), (W - 670, H),
    ]
    d.polygon(bl_rock, fill=(14, 18, 14, 245))
    d.polygon(br_rock, fill=(14, 18, 14, 245))

    # Warm dappled moonlight/sunlight rim facets on upper rock edges
    d.polygon([(0, H - 230), (140, H - 175), (290, H - 125), (245, H - 105), (90, H - 148), (0, H - 190)], fill=(36, 44, 30, 210))
    d.polygon([(W, H - 245), (W - 155, H - 185), (W - 310, H - 130), (W - 260, H - 108), (W - 105, H - 155), (W, H - 205)], fill=(34, 42, 28, 210))

    # Gnarled gnarled pine trunks tucked tightly on far edges (keeping center 88% wide open!)
    d.polygon([(0, 0), (105, 0), (88, H - 180), (0, H - 150)], fill=(18, 15, 12, 242))
    d.polygon([(W, 0), (W - 108, 0), (W - 90, H - 185), (W, H - 155)], fill=(18, 15, 12, 242))
    # Subtle warm bark rim strokes
    for y in range(40, H - 210, 52):
        draw_oil_stroke(d, 86, y, 54, 12, 1.54, (48, 38, 26, 130))
        draw_oil_stroke(d, W - 88, y, 54, 12, 1.60, (44, 35, 24, 120))

    # Expressive painterly pine boughs & fern fronds along top corners & bottom ledges (feathered strokes, NOT circles!)
    bough_anchors = [
        (95, 55, 0.25, 240), (185, 25, 0.15, 220), (320, 12, 0.08, 170),
        (W - 95, 55, math.pi - 0.25, 240), (W - 185, 25, math.pi - 0.15, 220), (W - 320, 12, math.pi - 0.08, 170),
    ]
    for ax, ay, base_ang, reach in bough_anchors:
        for i in range(48):
            u = i / 48.0
            bx = ax + math.cos(base_ang) * reach * u + rng.uniform(-42, 42)
            by = ay + math.sin(base_ang) * reach * u + rng.uniform(-24, 52)
            col = rng.choice([
                (20, 32, 22, 225), (28, 44, 28, 215), (38, 56, 34, 195), (50, 68, 38, 155)
            ])
            draw_oil_stroke(d, bx, by, rng.uniform(55, 118), rng.uniform(16, 30), base_ang + rng.uniform(-0.65, 0.65), col)

    # Bottom corner ferns & mossy tufts
    for side in (-1, 1):
        for _ in range(46):
            bx = rng.uniform(20, 520) if side < 0 else rng.uniform(W - 520, W - 20)
            t = (bx / 520.0) if side < 0 else ((W - bx) / 520.0)
            by = H - (1.0 - t) * 195 + rng.uniform(-26, 26)
            col = rng.choice([(24, 38, 24, 220), (38, 54, 32, 200), (54, 72, 38, 175)])
            draw_oil_stroke(d, bx, by, rng.uniform(42, 92), rng.uniform(14, 24), rng.uniform(-0.8, 0.8), col)

    img = img.filter(ImageFilter.GaussianBlur(radius=2.2))
    img.save(os.path.join(OUT_DIR, "foreground_frame.png"))
    print("Generated v3 organic painterly foreground_frame.png")


if __name__ == "__main__":
    paint_velvety_glade()
    paint_diorama_foreground()
