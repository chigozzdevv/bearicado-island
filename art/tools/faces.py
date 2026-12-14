"""Bake the twelve villagers' fitted MakeHuman CC0 meshes. Python 3, no add-ons.

Run from any directory. The three source GLBs stay intact. Their shared facial
UV landmarks line up even where the neck cuts use different vertex indices.
Distances in the fit table are in mm, centred at the base of the skull.
"""
import json
from math import exp, sqrt, tanh
from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parents[2] / "game/characters/faces"
BASES = ("runner", "keeper", "scout")
# Skin, bone mixture in BASES order, jaw width, chin length, cheek volume,
# nose projection, nose width, eye separation, orbital tilt, brow height,
# lip width, lip corner rise, natural asymmetry.
PEOPLE = {
    "mara":   ("runner", (.86, .02, .12), -3,  2,  1,  2, -1,  1,  1, -1, -1,  1, -1),
    "iven":   ("keeper", (.03, .93, .04),  4,  1, -2,  4,  1, -1, -1,  1,  0, -1,  2),
    "tova":   ("scout",  (.16, .10, .74), -2, -1,  1,  2,  1, -1,  2, -2,  2,  1,  1),
    "runa":   ("scout",  (.36, .27, .37),  4, -4,  3, -3,  2,  1,  0,  1,  2,  2, -2),
    "edda":   ("runner", (.49, .39, .12),  3,  4, -3,  4, -1, -2, -2,  2, -2, -2,  2),
    "liv":    ("scout",  (.06, .52, .42), -4,  3, -1,  4, -2, -1, -1, -1, -1,  0, -2),
    "nils":   ("keeper", (.23, .50, .27),  5, -2,  3, -1,  2,  2,  0, -2,  2,  1, -1),
    "signe":  ("runner", (.41, .05, .54), -4,  3,  1,  3, -2,  1,  2,  0,  0,  1,  1),
    "kari":   ("scout",  (.53, .02, .45),  3,  1, -2, -1,  0,  2, -2,  2, -2, -2,  2),
    "astrid": ("runner", (.65, .03, .32),  5, -3,  3, -3,  1, -1, -1,  1,  3, -1, -1),
    "oskar":  ("keeper", (.34, .48, .18), -3,  5,  2, -2,  3,  1,  2, -1, -3,  0, -2),
    "soren":  ("keeper", (.05, .67, .28),  2, -4, -2,  3, -2, -2, -1,  2,  2,  1,  1),
}


class Model:
    def __init__(self, name):
        data = (ROOT / (name + ".glb")).read_bytes()
        size = struct.unpack_from("<I", data, 12)[0]
        self.doc = json.loads(data[20:20 + size])
        self.blob = bytearray(data[28 + size:])

    def read(self, idx):
        view = self.doc['bufferViews'][idx]
        start = view['byteOffset']
        fmt = "<fff" if idx not in (2, 3) else ("<ff" if idx == 2 else "<HHH")
        return list(struct.iter_unpack(fmt, self.blob[start:start + view['byteLength']]))

    def write(self, idx, triples):
        view = self.doc['bufferViews'][idx]
        start = view['byteOffset']
        assert len(triples) * 12 == view['byteLength']
        for i, xyz in enumerate(triples):
            struct.pack_into("<fff", self.blob, start + i * 12, *xyz)
        accessor = self.doc['accessors'][idx]
        for operation in (min, max):
            accessor[operation.__name__] = [operation(v) for v in zip(*triples)]

    def animate(self, weights):
        """UV2 stores a hinge mask and local visibility in bind space."""
        index = len(self.doc['accessors'])
        offset = len(self.blob)
        packed = b''.join(struct.pack('<ff', *pair) for pair in weights)
        self.blob.extend(packed)
        self.doc['buffers'][0]['byteLength'] = len(self.blob)
        self.doc['meshes'][0]['primitives'][0]['attributes']['TEXCOORD_1'] = index
        self.doc['accessors'].append({'bufferView': len(self.doc['bufferViews']),
                                      'count': len(weights), 'componentType': 5126, 'type': 'VEC2'})
        self.doc['bufferViews'].append({'buffer': 0, 'target': 34962,
                                         'byteOffset': offset, 'byteLength': len(packed)})

    def save(self, name):
        self.doc['nodes'][0]['name'] = name.title() + 'Rig'
        raw = json.dumps(self.doc, separators=(',', ':')).encode()
        raw += b' ' * (-len(raw) % 4)
        head = struct.pack('<4sIIII', b'glTF', 2, 28 + len(raw) + len(self.blob), len(raw), 0x4e4f534a)
        (ROOT / (name + '.glb')).write_bytes(head + raw + struct.pack("<II", len(self.blob), 0x004e4942) + self.blob)


def region(x, y, u, v, width, height):
    return exp(-((x-u) / width)**2 - ((y-v) / height)**2)


def sculpt(p, params):
    jaw, length, cheek, bridge, nose, spacing, tilt, brow, mouth, smile, lean = params
    x, y, z = (item * 1000 for item in p)
    a = abs(x)
    side = tanh(x / 12)
    front = .5 + .5 * tanh((-z - 43) / 14)
    lower = region(a, y, 53, 31, 33, 37)
    apple = region(a, y, 47, 75, 30, 25)
    tip = region(a, y, 0, 72, 17, 23)
    orbit = region(a, y, 33, 105, 31, 25)
    lips = region(a, y, 19, 36, 17, 13)
    chin = region(a, y, 0, 12, 47, 27)
    dx = side * (jaw * lower + cheek * apple * .62 + front * (
        spacing * orbit + nose * tip * 1.57 + mouth * lips))
    dx += lean * front * (tip - chin * .58)
    dy = front * (-length * chin + tilt * orbit * (a - 33) / 17 +
                  brow * region(a, y, 28, 123, 34, 10) +
                  (smile + lean * side * .49) * lips + side * orbit * lean * .38)
    dz = front * (-bridge * tip - cheek * apple - .38 * length * chin)
    return ((x + dx) / 1000, (y + dy) / 1000, (z + dz) / 1000)


def minus(a, b):
    return tuple(u-v for u,v in zip(a,b))


def normals(points, triangles, old):
    # Share vertex normals across UV seams. Keep the original winding.
    normals = {p: [0., 0., 0.] for p in points}
    for i,j,k in triangles:
        x,y,z = minus(points[j], points[i])
        u,v,w = minus(points[k], points[i])
        for vertex in (i,j,k):
            target = normals[points[vertex]]
            target[0] += y*w-z*v
            target[1] += z*u-x*w
            target[2] += x*v-y*u
    result = []
    for point, initial in zip(points, old):
        n = normals[point]
        length = sqrt(sum(x*x for x in n))
        if sum(x*y for x,y in zip(n, initial)) < 0:
            length *= -1
        result.append(tuple(x / length for x in n) if length else initial)
    return result


def ramp(low, high, value):
    w = min(1., max(0., (value - low) / (high - low)))
    return w*w*(3 - 2*w)


def expression(points, uv, faces, directions):
    # Approximate nearby skin folds with area-weighted discs. Restrict the
    # neighbourhood to the face so a scarf can move without a baked outline.
    pitch = .017
    grid, weights, seams = {}, [], {}
    for i, j, k in faces:
        x, y, z = minus(points[j], points[i])
        u, v, w = minus(points[k], points[i])
        ax, ay, az = y*w-z*v, z*u-x*w, x*v-y*u
        area = sqrt(ax*ax+ay*ay+az*az)
        if area < 1e-10:
            continue
        a, b, c = (origin + (edge+other)/3 for origin, edge, other in
                   zip(points[i], (x, y, z), (u, v, w)))
        if c > -.02 or b > .16:
            continue
        sign = -1. if sum(t*n for t, n in zip((ax, ay, az), directions[i])) < 0 else 1.
        cell = int(a//pitch), int(b//pitch), int(c//pitch)
        grid.setdefault(cell, []).append((a, b, c, ax*sign, ay*sign, az*sign, area*.159155))

    # Inner and outer lip loops are adjacent in space but separate on the
    # MakeHuman atlas. At UV seams both sides must get the same displacement.
    center = (points[474][1] + points[523][1])*.5
    for p, (u, v) in zip(points, uv):
        if .89 < u < .94 and abs(v - .510) < .032:
            seams[p] = ramp(.910, .914, u)

    for p, (nx, ny, nz) in zip(points, directions):
        x, y, z = p
        jaw = (1-ramp(center-.018, center+.016, y)) * ramp(.004, .076, -z)
        mask = (1-ramp(.008,.028,abs(x))) * (1-ramp(.008,.023,abs(y-center))) * ramp(.042,.077,-z)
        lip = seams.get(p, 1-ramp(center-.001,center+.001,y))
        jaw += (lip-jaw)*mask
        if z > -.035 or y > .14 or y < -.006:
            weights.append((jaw, 1.))
            continue
        shade = 0.
        ix, iy, iz = int(x//pitch), int(y//pitch), int(z//pitch)
        for i in range(ix-1, ix+2):
            for j in range(iy-1, iy+2):
                for k in range(iz-1, iz+2):
                    for a, b, c, dx, dy, dz, size in grid.get((i, j, k), ()):
                        u, v, w = a-x, b-y, c-z
                        front = u*nx + v*ny + w*nz
                        if front <= 0.:
                            continue
                        facing = -(u*dx + v*dy + w*dz)
                        if facing <= 0.:
                            continue
                        d2 = u*u + v*v + w*w
                        if d2 < pitch*pitch:
                            shade += .159155*front*facing*(1.-d2/(pitch*pitch))**2 / ((d2+size)*(d2+size))
        weights.append((jaw, max(.24, exp(-1.36*shade))))
    return weights


def bake():
    data = [Model(key) for key in BASES]
    lookups = [dict(zip(src.read(2), zip(src.read(0), src.read(4)))) for src in data]
    for name, (surface, weights, *fit) in PEOPLE.items():
        target = Model(surface)

        def blend(values):
            return tuple(sum(a*b for a,b in zip(axis,weights)) for axis in zip(*values))

        points, blink = [], []
        for uv, old, delta in zip(target.read(2), target.read(0), target.read(4)):
            matches = [lut.get(uv, (old, delta)) for lut in lookups]
            # Ease out at the unmatched edge of the neckline.
            weight = min(1., max(0., (old[1] + .044) / .044))
            origin = blend([p for p,_ in matches])
            origin = tuple(x + (y-x) * weight for x,y in zip(old, origin))
            change = blend([offset for _,offset in matches])
            opened = sculpt(origin, fit)
            closed = sculpt(tuple(x+y for x,y in zip(origin, change)), fit)
            points.append(opened)
            blink.append(minus(closed, opened))
        target.write(0, points)
        triangles = target.read(3)
        directions = normals(points, triangles, target.read(1))
        target.write(1, directions)
        target.animate(expression(points, target.read(2), triangles, directions))
        target.write(4, blink)
        for index in (5, 9):
            # These two fitted accessories have identical index order on all three rigs.
            target.write(index, [sculpt(blend(group), fit) for group in zip(*(m.read(index) for m in data))])
        target.save(name)


if __name__ == "__main__":
    bake()
