"""Retarget the CMU recordings listed in art/credits.md.

Place each subject's ASF and its AMC takes in one folder, then run
python3 art/tools/locomotion.py /path/to/recordings from the project root.
"""

from pathlib import Path
import math
import sys


def add(a, b):
    return tuple(i + j for i, j in zip(a, b))


def sub(a, b):
    return tuple(i - j for i, j in zip(a, b))


def mul(a, t):
    return tuple(i * t for i in a)


def dot(a, b):
    return sum(i * j for i, j in zip(a, b))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def direction(v):
    return mul(v, 1 / max(1e-8, math.sqrt(dot(v, v))))


def transpose(m):
    return tuple(zip(*m))


def move(m, v):
    return tuple(dot(a, v) for a in m)


def compose(a, b):
    return tuple(tuple(dot(row, col) for col in transpose(b)) for row in a)


def xyz(degrees):
    x, y, z = map(math.radians, degrees)
    sx, sy, sz = map(math.sin, (x, y, z))
    cx, cy, cz = map(math.cos, (x, y, z))
    return (
        (cy * cz, cz * sx * sy - cx * sz, sx * sz + cx * cz * sy),
        (cy * sz, cx * cz + sx * sy * sz, cx * sy * sz - cz * sx),
        (-sy, cy * sx, cx * cy),
    )


def yxz(m):
    return tuple(
        map(
            math.degrees,
            (
                math.asin(max(-1, min(1, -m[1][2]))),
                math.atan2(m[0][2], m[2][2]),
                math.atan2(m[1][0], m[1][1]),
            ),
        )
    )


def recording(directory, subject, clip):
    rig = {}
    link = {}
    current = {}
    hierarchy = False
    for line in (directory / (subject + ".asf")).read_text().splitlines():
        bits = line.split()
        if not bits or bits[0].startswith("#"):
            continue
        key = bits[0]
        if key == ":hierarchy":
            hierarchy = True
        elif key == "begin":
            current = {"dof": []}
        elif key == "end":
            if not hierarchy:
                rig[current["name"][0]] = current
        elif hierarchy:
            for child in bits[1:]:
                link[child] = key
        else:
            current[key] = bits[1:]
    frames = []
    for line in (directory / (subject + "_" + clip + ".amc")).read_text().splitlines():
        bits = line.split()
        if not bits or bits[0][0] in "#:":
            continue
        if bits[0].isdigit():
            frames.append({})
        else:
            frames[-1][bits[0]] = [float(v) for v in bits[1:]]
    keys = ("rx", "ry", "rz")
    matrices = {key: xyz(map(float, node["axis"][:3])) for key, node in rig.items()}
    offsets = {
        key: mul(map(float, node["direction"]), float(node["length"][0]))
        for key, node in rig.items()
    }
    world = []
    for frame in frames:
        positions = {"root": frame["root"][:3]}
        turns = {"root": xyz(frame["root"][3:])}
        for key, parent in link.items():
            angles = dict(zip(rig[key]["dof"], frame.get(key, ())))
            axis = matrices[key]
            rot = compose(axis, compose(xyz(angles.get(x, 0.0) for x in keys), transpose(axis)))
            turns[key] = compose(turns[parent], rot)
            positions[key] = add(positions[parent], move(turns[key], offsets[key]))
        # Source faces +Z, while the village hierarchy looks down -Z.
        world.append({k: mul((-x, y, -z), 0.0254 / 0.45) for k, (x, y, z) in positions.items()})
    return world


def pose(p):
    across = direction(sub(p["rclavicle"], p["lclavicle"]))
    spine = direction(sub(p["thorax"], mul(add(p["lhipjoint"], p["rhipjoint"]), 0.5)))
    back = direction(cross(across, spine))
    body = (across, cross(back, across), back)
    result = list(yxz(transpose(body)))
    for hand in "lr":
        upper = direction(move(body, sub(p[hand + "humerus"], p[hand + "clavicle"])))
        fore = direction(move(body, sub(p[hand + "radius"], p[hand + "humerus"])))
        flex = math.degrees(math.acos(max(-1, min(1, dot(upper, fore)))))
        normal = direction(cross(upper, fore))
        arm = transpose((normal, mul(upper, -1.0), cross(upper, normal)))
        result.extend([*yxz(arm), flex])
    return result


SAMPLES = 24


def sample(data, t):
    # A short raised-cosine window avoids preserving single-frame marker jitter.
    center = round(t)
    keys = range(max(0, center - 2), min(len(data), center + 3))
    weights = [1 + math.cos(math.pi * (k - t) / 3) for k in keys]
    total = sum(weights)
    parts = [data[k] for k in keys]
    return {
        key: tuple(
            sum(f[key][axis] * w for f, w in zip(parts, weights)) / total for axis in range(3)
        )
        for key in parts[0]
    }


def channels(frame, mirror):
    x, y = frame["root"][:2]
    pitch, yaw, roll, lx, ly, lz, lf, rx, ry, rz, rf = pose(frame)
    if mirror:
        return [-x, y, pitch, -yaw, -roll, rx, -ry, -rz, rf, lx, -ly, -lz, lf]
    return [x, y, pitch, yaw, roll, lx, ly, lz, lf, rx, ry, rz, rf]


def centre(values, gain, bias, amplitude=False):
    middle = sum(values) / len(values)
    if amplitude:
        gain /= max(0.0001, max(abs(x - middle) for x in values))
    return [(x - middle) * gain + bias for x in values]


def seam(values, drift=False):
    # Discard travel, blending sensor drift across the two ends of the loop.
    error = values[-1] - values[0]
    for i, value in enumerate(values[:-1]):
        t = i / SAMPLES
        if not drift:
            t = min(1.0, abs(t - 0.5) * 3.0)
            t = 0.5 + math.copysign(0.5 * t * t * (3 - 2 * t), i - SAMPLES / 2)
        yield value - error * t


def stride(directory, subject, take, begin, end, mirror, settings):
    lateral, rise, lean, reach, shoulder, elbow = settings
    data = recording(directory, subject, take)
    raw = [
        channels(sample(data, begin + (end - begin) * k / SAMPLES), mirror)
        for k in range(SAMPLES + 1)
    ]
    tracks = [list(seam(row, index == 0)) for index, row in enumerate(zip(*raw))]
    # Limit hip travel to the boot reach and clear the thick parka at the sides.
    tracks[0] = centre(tracks[0], lateral, 0, True)
    tracks[1] = centre(tracks[1], rise, 0, True)
    tracks[2] = centre(tracks[2], 0.94, lean)
    tracks[3] = centre(tracks[3], 0.94, 0)
    tracks[4] = centre(tracks[4], 0.81, 0)
    for start, side in ((5, -1), (9, 1)):
        tracks[start] = centre(tracks[start], reach, shoulder)
        tracks[start + 1] = centre(tracks[start + 1], 0.64, side * (8 if elbow > 50 else -5))
        tracks[start + 2] = [
            side * max(6, min(18, side * v))
            for v in centre(tracks[start + 2], 0.66, side * (11 if elbow > 50 else 7))
        ]
        tracks[start + 3] = centre(tracks[start + 3], 0.88, elbow)
    rows = list(zip(*tracks))
    return rows + [rows[0]]


def settling(directory):
    data = recording(directory, "16", "08")
    start = 92
    stop = 168
    raw = [channels(sample(data, start + (stop - start) * k / 12), False) for k in range(13)]
    # Only the change of posture is transferred. The planted foot stays in IK.
    for row in raw:
        yield (
            1000 * (row[0] - raw[-1][0]),
            1000 * (row[1] - raw[-1][1]),
            row[2] - raw[-1][2],
            row[3] - raw[-1][3],
            row[4] - raw[-1][4],
            row[8] - raw[-1][8],
            row[12] - raw[-1][12],
        )


def write_track(output, name, rows):
    output.write("\nconst " + name + " := [\n")
    for row in rows:
        output.write("\t[" + ", ".join(str(round(v, 2) + 0.0) for v in row) + "],\n")
    output.write("]\n")


def generate(directory):
    target = Path("game/characters/visuals/gaits.gd")
    with target.open("w") as f:
        f.write(
            "extends RefCounted\n## CMU motion captured at 120 Hz, retargeted with art/tools/locomotion.py.\n"
        )
        f.write("## Hip offset in mm, torso angles and both arms in degrees.\n")
        write_track(
            f, "WALK", stride(directory, "16", "15", 133, 271, False, (24, 15, -3, 1.58, -3, 23))
        )
        write_track(
            f, "JOG", stride(directory, "16", "35", 3, 101, False, (16, 32, -9, 1.17, -17, 84))
        )
        write_track(
            f, "RUN", stride(directory, "09", "02", 34, 124, True, (13, 39, -12, 1.33, -16, 87))
        )
        write_track(f, "STOP", settling(directory))


if __name__ == "__main__":
    generate(Path(sys.argv[1]))
