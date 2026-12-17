"""Generate crisp PNG app icons for Taraz Android & Web PWA using Python stdlib only."""
import math
import os
import struct
import zlib


def write_png(path: str, width: int, height: int, rgba_bytes: bytes) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)
        raw.extend(rgba_bytes[y * stride : (y + 1) * stride])

    def chunk(tag: bytes, data: bytes) -> bytes:
        return (
            struct.pack("!I", len(data))
            + tag
            + data
            + struct.pack("!I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    ihdr = struct.pack("!IIBBBBB", width, height, 8, 6, 0, 0, 0)
    compressed = zlib.compress(bytes(raw), 9)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", compressed) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def blend(dst: tuple[int, int, int, int], src: tuple[int, int, int, int]) -> tuple[int, int, int, int]:
    sr, sg, sb, sa = src[0] / 255.0, src[1] / 255.0, src[2] / 255.0, src[3] / 255.0
    dr, dg, db, da = dst[0] / 255.0, dst[1] / 255.0, dst[2] / 255.0, dst[3] / 255.0
    oa = sa + da * (1.0 - sa)
    if oa <= 1e-6:
        return (0, 0, 0, 0)
    r = (sr * sa + dr * da * (1.0 - sa)) / oa
    g = (sg * sa + dg * da * (1.0 - sa)) / oa
    b = (sb * sa + db * da * (1.0 - sa)) / oa
    return (int(round(r * 255)), int(round(g * 255)), int(round(b * 255)), int(round(oa * 255)))


def sd_rounded_box(px: float, py: float, bx: float, by: float, r: float) -> float:
    dx = abs(px) - bx + r
    dy = abs(py) - by + r
    return math.hypot(max(dx, 0.0), max(dy, 0.0)) + min(max(dx, dy), 0.0) - r


def sd_segment(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> float:
    pax, pay = px - ax, py - ay
    bax, bay = bx - ax, by - ay
    denom = bax * bax + bay * bay
    h = max(0.0, min(1.0, (pax * bax + pay * bay) / denom)) if denom > 1e-9 else 0.0
    return math.hypot(pax - bax * h, pay - bay * h)


def render_icon(size: int, maskable: bool = False) -> bytes:
    buf = bytearray(size * size * 4)
    aa = 1.25 / size
    pad = 0.0 if maskable else 0.06
    half_box = 0.5 - pad
    corner = 0.0 if maskable else 0.22
    scale = 0.78 if maskable else 1.0

    for y in range(size):
        ny = (y + 0.5) / size - 0.5
        for x in range(size):
            nx = (x + 0.5) / size - 0.5
            # Background rounded square with deep cobalt gradient (#1E73D8 -> #0B3D80)
            d_bg = sd_rounded_box(nx, ny, half_box, half_box, corner)
            bg_alpha = max(0.0, min(1.0, 0.5 - d_bg / aa))
            if bg_alpha <= 0.0:
                continue

            t_grad = max(0.0, min(1.0, 0.5 + 0.65 * nx + 0.75 * ny))
            r = int(lerp(40, 11, t_grad))
            g = int(lerp(128, 61, t_grad))
            b = int(lerp(228, 128, t_grad))

            # Subtle inner highlight glow near top-left
            glow = math.exp(-((nx + 0.22) ** 2 + (ny + 0.28) ** 2) * 6.5) * 0.24
            r = min(255, int(r + glow * 130))
            g = min(255, int(g + glow * 165))
            b = min(255, int(b + glow * 255))

            col = (r, g, b, int(round(bg_alpha * 255)))

            # Map symbol coordinates
            sx = nx / scale
            sy = ny / scale

            # Geometric Balance Scale (Taraz emblem):
            # 1) Vertical pillar + base in crisp white
            stroke = 0.036
            d_pillar = sd_segment(sx, sy, 0.0, -0.22, 0.0, 0.24) - stroke
            d_base = sd_segment(sx, sy, -0.15, 0.24, 0.15, 0.24) - stroke
            # Top ring / finial
            d_top = abs(math.hypot(sx, sy + 0.24) - 0.032) - 0.022
            # Tilted/balanced beam in warm gold (#F6C95E)
            d_beam = sd_segment(sx, sy, -0.25, -0.14, 0.25, -0.14) - 0.032
            # Left & right pans (arcs / bowls) in crisp white & gold accent
            d_l_cord1 = sd_segment(sx, sy, -0.24, -0.14, -0.32, 0.05) - 0.014
            d_l_cord2 = sd_segment(sx, sy, -0.24, -0.14, -0.16, 0.05) - 0.014
            d_r_cord1 = sd_segment(sx, sy, 0.24, -0.14, 0.16, 0.05) - 0.014
            d_r_cord2 = sd_segment(sx, sy, 0.24, -0.14, 0.32, 0.05) - 0.014

            d_l_pan = sd_segment(sx, sy, -0.33, 0.06, -0.15, 0.06) - 0.032
            d_r_pan = sd_segment(sx, sy, 0.15, 0.06, 0.33, 0.06) - 0.032

            d_white = min(d_pillar, d_base, d_l_cord1, d_l_cord2, d_r_cord1, d_r_cord2, d_l_pan, d_r_pan)
            d_gold = min(d_beam, d_top)

            w_alpha = max(0.0, min(1.0, 0.5 - d_white / (aa / scale)))
            g_alpha = max(0.0, min(1.0, 0.5 - d_gold / (aa / scale)))

            if w_alpha > 0.0:
                col = blend(col, (255, 255, 255, int(round(w_alpha * 255))))
            if g_alpha > 0.0:
                col = blend(col, (246, 201, 94, int(round(g_alpha * 255))))

            idx = (y * size + x) * 4
            buf[idx : idx + 4] = bytes(col)
    return bytes(buf)


def main() -> None:
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    targets = [
        (os.path.join(root, "web", "icons", "Icon-192.png"), 192, False),
        (os.path.join(root, "web", "icons", "Icon-512.png"), 512, False),
        (os.path.join(root, "web", "icons", "Icon-maskable-192.png"), 192, True),
        (os.path.join(root, "web", "icons", "Icon-maskable-512.png"), 512, True),
        (os.path.join(root, "web", "favicon.png"), 64, False),
        (os.path.join(root, "android", "app", "src", "main", "res", "mipmap-mdpi", "ic_launcher.png"), 48, False),
        (os.path.join(root, "android", "app", "src", "main", "res", "mipmap-hdpi", "ic_launcher.png"), 72, False),
        (os.path.join(root, "android", "app", "src", "main", "res", "mipmap-xhdpi", "ic_launcher.png"), 96, False),
        (os.path.join(root, "android", "app", "src", "main", "res", "mipmap-xxhdpi", "ic_launcher.png"), 144, False),
        (os.path.join(root, "android", "app", "src", "main", "res", "mipmap-xxxhdpi", "ic_launcher.png"), 192, False),
    ]
    for path, size, maskable in targets:
        data = render_icon(size, maskable=maskable)
        write_png(path, size, size, data)
        print(f"Generated {os.path.relpath(path, root)} ({size}x{size}, maskable={maskable})")


if __name__ == "__main__":
    main()
