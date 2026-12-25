"""Sculpts the six chess pieces and writes assets/models/pieces.bin.

    python3 -m venv .venv && .venv/bin/pip install numpy scipy scikit-image
    .venv/bin/python tool/sculpt_pieces.py

Bodies are turned on a lathe from an outline; the parts that are not round
(the knight's head, the rook's battlements, the crowns) are blended solids.
Units are board squares, y is up and the knight looks along -z.

The file holds pawn, knight, king, queen, rook and bishop, in the order of
ChessPieceType. Each is: uint32 vertex count, uint32 index count, float32
positions, float32 normals, uint32 indices. Everything is little-endian.
"""
import pathlib
import re

import numpy as np
from scipy.ndimage import gaussian_filter1d, map_coordinates
from skimage import measure

ROOT = pathlib.Path(__file__).parent.parent


# ---------------------------------------------------------------- lathe
def spline(points, step=0.004):
    """A smooth curve through [points], sampled evenly."""
    p = np.array(points, float)
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(len(p) - 1):
        a, b, c, d = q[i : i + 4]
        t = np.linspace(0, 1, max(2, int(np.linalg.norm(c - b) / step)), endpoint=False)[:, None]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3))
    return np.vstack(out + [p[-1:]])


def even(points, step):
    points = np.asarray(points, float)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))])
    s = np.linspace(0, d[-1], max(2, int(d[-1] / step)))
    return np.stack([np.interp(s, d, points[:, k]) for k in (0, 1)], -1)


def lathe(outline, soften=0.010, segments=56):
    """Turns an outline of (radius, height) points, bottom to top."""
    step = 0.003
    p = even(outline, step)
    p = np.stack([gaussian_filter1d(p[:, k], soften / step, mode="nearest") for k in (0, 1)], -1)
    tangent = np.gradient(p, axis=0)
    # Keep points where the outline turns, and at least one every 0.05.
    angle = np.unwrap(np.arctan2(tangent[:, 1], tangent[:, 0]))
    keep, last = [0], 0
    for i in range(1, len(p) - 1):
        if abs(angle[i] - angle[last]) > 0.16 or (i - last) * step > 0.05:
            keep.append(i)
            last = i
    keep.append(len(p) - 1)
    p, tangent = p[keep], tangent[keep]
    n = np.stack([tangent[:, 1], -tangent[:, 0]], -1)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    a = np.linspace(0, 2 * np.pi, segments + 1)
    ca, sa = np.cos(a)[None], np.sin(a)[None]
    v = np.stack([p[:, :1] * ca, np.repeat(p[:, 1:], segments + 1, 1), p[:, :1] * sa], -1).reshape(-1, 3)
    m = np.stack([n[:, :1] * ca, np.repeat(n[:, 1:], segments + 1, 1), n[:, :1] * sa], -1).reshape(-1, 3)
    t = []
    w = segments + 1
    for i in range(len(p) - 1):
        for j in range(segments):
            q = i * w + j
            t += [(q, q + w, q + 1), (q + 1, q + w, q + w + 1)]
    return v, m, np.array(t)


# --------------------------------------------------------------- solids
def grid(low, high, step):
    axes = [np.arange(l, h + step, step) for l, h in zip(low, high)]
    return np.stack(np.meshgrid(*axes, indexing="ij"), -1), np.array(low), step


def cone(q, a, b, ra, rb, flat=1.0):
    """A capsule from a to b with a radius at each end, flattened sideways."""
    a, b = np.array(a, float), np.array(b, float)
    q = q * np.array([flat, 1, 1])
    ab = b - a
    t = np.clip(((q - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(q - (a + t[..., None] * ab), axis=-1) - (ra + (rb - ra) * t)


def box(q, centre, half, r):
    d = np.abs(q - np.array(centre)) - (np.array(half) - r)
    return np.linalg.norm(np.maximum(d, 0), axis=-1) + np.minimum(d.max(-1), 0) - r


def join(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def cut(a, b, k):
    return -join(-a, b, k)


def solid(f, low, step):
    v, t, _, _ = measure.marching_cubes(f, 0)
    n = np.stack([map_coordinates(g, v.T, order=1) for g in np.gradient(f)], -1)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    v = v * step + low
    face = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if np.einsum("ij,ij->i", face, n[t[:, 0]]).mean() < 0:
        t = t[:, ::-1]
    return v, n, t


def merge(*parts):
    v, n, t, k = [], [], [], 0
    for a, b, c in parts:
        v.append(a), n.append(b), t.append(c + k)
        k += len(a)
    return np.vstack(v), np.vstack(n), np.vstack(t)


# --------------------------------------------------------------- pieces
def foot(r):
    """The base every piece shares, for a piece of radius r."""
    return [(0, 0), (r - 0.02, 0), (r, 0.02), (r, 0.075), (r - 0.035, 0.105)]


def pawn():
    a = np.radians(np.linspace(-52, 90, 30))
    ball = np.stack([0.168 * np.cos(a), 0.655 + 0.168 * np.sin(a)], -1)
    stem = spline([(0.262, 0.105), (0.205, 0.165), (0.135, 0.285), (0.103, 0.425)])
    collar = [(0.103, 0.425), (0.180, 0.462), (0.186, 0.480), (0.176, 0.498), (0.104, 0.520)]
    return lathe(np.vstack([foot(0.300), stem, collar, ball]))


def rook():
    """The body is the face from branding/icon.svg: a friend on every side."""
    icon = (ROOT / "branding/icon.svg").read_text()
    path = re.search(r' d="M512,238 (.*?)L308,744', icon).group(1)
    points, here = [], None
    for command, body in re.findall(r"([LC])([^LC]*)", path):
        p = [np.array([float(k) for k in pair.split(",")]) for pair in body.split()]
        if command == "L":
            points.append(p[0])
        else:
            for t in np.linspace(0, 1, 14)[1:]:
                points.append((1 - t) ** 3 * here + 3 * (1 - t) ** 2 * t * p[0] + 3 * (1 - t) * t**2 * p[1] + t**3 * p[2])
        here = p[-1]
    face = np.array([q for q in points if q[1] >= 378])
    scale = 0.56 / (737 - 378)
    outline = np.stack([0.035 + (512 - face[:, 0]) * scale * 1.12, 0.175 + (737 - face[:, 1]) * scale * 0.93], -1)[::-1]
    outline = np.vstack([spline([(0.310, 0.105), (0.235, 0.135), tuple(outline[0])]), outline[1:]])
    crown = [(0.285, 0.760), (0.290, 0.785), (0.290, 0.800), (0.0, 0.800)]
    body = lathe(np.vstack([foot(0.345), outline, crown]), soften=0.006)
    q, low, step = grid((-0.33, 0.76, -0.33), (0.33, 0.99, 0.33), 0.0115)
    r = np.hypot(q[..., 0], q[..., 2])
    d = np.stack([np.abs(r - 0.232) - 0.040, np.abs(q[..., 1] - 0.865) - 0.080], -1)
    ring = np.linalg.norm(np.maximum(d, 0), axis=-1) + np.minimum(d.max(-1), 0) - 0.018
    turn = np.arctan2(q[..., 2], q[..., 0])
    across = np.abs((turn + np.pi / 5) % (2 * np.pi / 5) - np.pi / 5) * r
    slot = np.maximum(across - 0.048, 0.868 - q[..., 1])
    return merge(body, solid(cut(ring, slot, 0.022), low, step))


def bishop():
    stem = spline([(0.290, 0.105), (0.225, 0.170), (0.145, 0.330), (0.108, 0.590)])
    collar = [(0.108, 0.590), (0.196, 0.632), (0.204, 0.652), (0.192, 0.674), (0.118, 0.700)]
    q, low, step = grid((-0.24, 0.66, -0.24), (0.24, 1.22, 0.24), 0.0115)
    head = join(cone(q, (0, 0.835, 0), (0, 0.985, 0), 0.172, 0.085), cone(q, (0, 0.66, 0), (0, 0.72, 0), 0.10, 0.12), 0.04)
    # The cut in the mitre leans to one side.
    along = np.array([0.0, np.cos(0.62), np.sin(0.62)])
    across = np.array([0.0, -np.sin(0.62), np.cos(0.62)])
    p = q - np.array([0, 0.945, -0.120])
    slot = np.maximum(np.abs(p @ across) - 0.017, -(p @ along) - 0.075)
    head = cut(head, slot, 0.012)
    head = join(head, cone(q, (0, 1.105, 0), (0, 1.107, 0), 0.052, 0.052), 0.018)
    return merge(lathe(np.vstack([foot(0.325), stem, collar, [(0, 0.71)]])), solid(head, low, step))


def queen():
    stem = spline([(0.325, 0.105), (0.250, 0.180), (0.160, 0.400), (0.118, 0.790)])
    collar = [(0.118, 0.790), (0.215, 0.838), (0.224, 0.860), (0.212, 0.884), (0.128, 0.912)]
    cup = spline([(0.128, 0.912), (0.150, 1.000), (0.215, 1.120)])
    body = lathe(np.vstack([foot(0.360), stem, collar, cup, [(0.198, 1.128), (0.0, 1.118)]]))
    q, low, step = grid((-0.30, 1.03, -0.30), (0.30, 1.38, 0.30), 0.0115)
    crown = cone(q, (0, 1.10, 0), (0, 1.17, 0), 0.150, 0.085)
    crown = join(crown, cone(q, (0, 1.262, 0), (0, 1.264, 0), 0.062, 0.062), 0.03)
    for i in range(8):
        a = i * np.pi / 4 + np.pi / 8
        c, s = np.cos(a), np.sin(a)
        crown = join(crown, cone(q, (0.160 * c, 1.085, 0.160 * s), (0.206 * c, 1.165, 0.206 * s), 0.068, 0.047), 0.016)
    return merge(body, solid(crown, low, step))


def king():
    stem = spline([(0.335, 0.105), (0.262, 0.185), (0.172, 0.430), (0.130, 0.870)])
    collar = [(0.130, 0.870), (0.228, 0.920), (0.238, 0.944), (0.224, 0.970), (0.142, 1.000)]
    cup = spline([(0.142, 1.000), (0.165, 1.080), (0.222, 1.205)])
    dome = spline([(0.222, 1.205), (0.214, 1.240), (0.130, 1.292), (0.050, 1.312), (0, 1.314)])
    body = lathe(np.vstack([foot(0.372), stem, collar, cup, dome]))
    q, low, step = grid((-0.17, 1.27, -0.09), (0.17, 1.62, 0.09), 0.0105)
    cross = join(box(q, (0, 1.425, 0), (0.040, 0.158, 0.038), 0.020), box(q, (0, 1.455, 0), (0.122, 0.038, 0.038), 0.020), 0.018)
    return merge(body, solid(cross, low, step))


def knight():
    base = lathe(np.vstack([foot(0.325), spline([(0.290, 0.105), (0.262, 0.150), (0.232, 0.205)]), [(0, 0.215)]]))
    q, low, step = grid((-0.28, 0.14, -0.56), (0.28, 1.36, 0.46), 0.0155)
    f = cone(q, (0, 0.24, 0.03), (0, 0.50, 0.12), 0.235, 0.215, 1.12)
    f = join(f, cone(q, (0, 0.50, 0.12), (0, 0.84, 0.13), 0.215, 0.170, 1.30), 0.10)
    f = join(f, cone(q, (0, 0.84, 0.13), (0, 1.03, 0.02), 0.170, 0.135, 1.30), 0.08)
    # Skull, cheek and muzzle.
    f = join(f, cone(q, (0, 1.02, 0.00), (0, 0.80, -0.28), 0.145, 0.108, 1.16), 0.05)
    f = join(f, cone(q, (0, 0.905, -0.045), (0, 0.885, -0.075), 0.135, 0.120, 1.12), 0.04)
    f = join(f, cone(q, (0, 0.785, -0.300), (0, 0.760, -0.325), 0.116, 0.108, 1.10), 0.035)
    # A clipped mane down the back of the neck.
    crest = [(1.15, 0.02), (1.08, 0.17), (0.92, 0.275), (0.72, 0.325), (0.50, 0.330), (0.34, 0.285)]
    for (ya, za), (yb, zb) in zip(crest, crest[1:]):
        f = join(f, cone(q, (0, ya, za), (0, yb, zb), 0.052, 0.052, 1.15), 0.028)
    for s in (-1, 1):
        f = join(f, cone(q, (0.066 * s, 1.09, 0.015), (0.090 * s, 1.235, 0.000), 0.056, 0.020), 0.025)
    # Eyes, nostrils and mouth pressed into the clay.
    for s in (-1, 1):
        f = cut(f, cone(q, (0.142 * s, 0.985, -0.105), (0.142 * s, 0.980, -0.112), 0.034, 0.034), 0.016)
        f = cut(f, cone(q, (0.088 * s, 0.800, -0.385), (0.088 * s, 0.790, -0.392), 0.022, 0.022), 0.014)
    f = cut(f, cone(q, (-0.2, 0.706, -0.400), (0.2, 0.706, -0.400), 0.013, 0.013), 0.012)
    return merge(base, solid(f, low, step))


out = b""
for make in (pawn, knight, king, queen, rook, bishop):
    v, n, t = make()
    print(f"{make.__name__:7}{len(v):6} vertices{len(t):7} triangles, {v[:, 1].max():.2f} tall")
    out += np.array([len(v), t.size], "<u4").tobytes() + v.astype("<f4").tobytes() + n.astype("<f4").tobytes() + t.astype("<u4").tobytes()
path = ROOT / "assets/models/pieces.bin"
path.parent.mkdir(parents=True, exist_ok=True)
path.write_bytes(out)
print(len(out) // 1024, "KB")
