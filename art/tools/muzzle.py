"""Split the lip line and skin the palate, lower jaw and teeth with the coat."""

from math import cos, sin, hypot, tau


def fit(snout, normals, uv, faces, flow, colors, joints, weights, head, jaw):
    pos = list(snout)
    norms = list(normals)
    coords = list(uv)
    bones = list(joints)
    mass = list(weights)
    faces_out = []
    border = {}
    dark = (0.105, 0.044, 0.050, 0)
    lip = (0.18, 0.083, 0.068, 0)

    def cut(p):
        return p[1] - (1.107 + (p[2] + 1.11) * .505)

    def vertex(p, n, tex, fiber, shade, lower):
        pos.append(p)
        norms.append(n)
        coords.append(tex)
        flow.append(fiber)
        colors.append(shade)
        # Keep the corner of the mouth attached to the cheek.
        blend = min(1., max(0., (-p[2] - 1.085) / .084)) if lower else 0.
        blend *= blend * (3 - 2*blend)
        bones.append((head, jaw, 0, 0))
        mass.append((1-blend, blend, 0, 0))
        return len(pos) - 1

    def inside(p, normal, shade, lower):
        return vertex(p, normal, (p[0] + .5, p[2] + 1.52), (0., 0.), shade, lower)

    def split(a, b, lower):
        a, b = min(a, b), max(a, b)
        key = (a, b, lower)
        if key in border:
            return border[key]
        da, db = cut(pos[a]), cut(pos[b])
        t = da / (da - db) if a != b else 0.

        def interp(src):
            return tuple(x + t*(y-x) for x, y in zip(src[a], src[b]))

        n = interp(norms)
        normal = tuple(k / max(hypot(*n), 1e-6) for k in n)
        index = vertex(interp(pos), normal, interp(coords), interp(flow), interp(colors), lower)
        border[key] = index
        return index

    def triangle(a, b, c, normal):
        u, v = [[pos[idx][i] - pos[a][i] for i in range(3)] for idx in (b, c)]
        cross = [u[i-2]*v[i-1] - u[i-1]*v[i-2] for i in range(3)]
        dot = sum(x*y for x,y in zip(cross, normal))
        if abs(dot) > 1e-10:
            faces_out.append((a,b,c) if dot > 0 else (a,c,b))

    def seal(a, b, lower):
        n = (0, .892, -.451) if lower else (0, -.892, .451)
        pairs = []
        for v in (a, b):
            x, y, z = pos[v]
            boundary = (x, y, z)
            inset = (x*.89, y + (-.003 if lower else .003), z+.003)
            pairs.append([inside(boundary, n, lip, lower), inside(inset, n, dark, lower),
                          inside((0., inset[1], inset[2]), n, dark, lower)])
        if lower and min(-pos[a][2], -pos[b][2]) < 1.167:
            # Stretch a short fold of cheek between the two lip corners.
            outer = []
            for v in (a, b):
                x, y, z = pos[v]
                p = (x*.87, y+.003, z+.003)
                outer.append(inside(p, n, dark, False))
            across = (1 if pos[a][0] > 0 else -1, 0, 0)
            triangle(outer[0], outer[1], pairs[0][1], across)
            triangle(pairs[0][1], outer[1], pairs[1][1], across)
        start, end = pairs
        for i in range(2):
            triangle(start[i], end[i], start[i+1], n)
            triangle(start[i+1], end[i], end[i+1], n)

    for face in faces:
        if all(pos[v][2] > -1.085 for v in face) or all(cut(pos[v]) > 0 for v in face):
            faces_out.append(face)
            continue
        for lower in (True, False):
            outline = []
            rim = []
            for i, a in enumerate(face):
                b = face[(i+1) % 3]
                if (cut(pos[a]) <= 0) == lower:
                    outline.append(split(a, a, lower) if lower else a)
                if (cut(pos[a]) <= 0) != (cut(pos[b]) <= 0):
                    tip = split(a, b, lower)
                    outline.append(tip)
                    rim.append(tip)
            if len(rim) == 2:
                seal(*rim, lower)
            for i in range(2, len(outline)):
                faces_out.append((outline[0], outline[i-1], outline[i]))

    def tooth(x, depth, width, length, lower):
        origin = 1.107 - (depth - 1.11)*.505
        arc = []
        for t in (0., .26, .64, .89, 1.):
            radius = width * (1.-.98*t**1.5)
            layer = []
            for i in range(8):
                angle = tau*i/8
                side = sin(angle)
                p = (x + radius*cos(angle), origin + (t-.18)*length*(1 if lower else -1),
                     -depth + radius*side + .22*t*t*length)
                n = (cos(angle)*.96, .28 if lower else -.28, side*.96)
                layer.append(inside(p, n, (.57+.31*t, .46+.35*t, .315+.37*t, 0), lower))
                if arc:
                    j = (i-1) % 8
                    if i != 0:
                        triangle(arc[j], layer[j], arc[i], n)
                        triangle(arc[i], layer[j], layer[i], n)
            if arc:
                triangle(arc[-1], layer[-1], arc[0], (1,0,0))
                triangle(arc[0], layer[-1], layer[0], (1,0,0))
            arc = layer

    for side in (-1, 1):
        tooth(side*.042, 1.258, .011, .044, False)
        tooth(side*.030, 1.275, .008, .030, True)
        for i in range(3):
            tooth(side*(.006+i*.012), 1.288-i*.003, .0057, .015, False)
            tooth(side*.051, 1.182+.021*i, .009, .013, True)

    tongue = []
    for i in range(9):
        depth = 1.106 + .018*i
        row = []
        for j in range(9):
            u = (j-4)*.25
            x = .044*u*(1-.38*(i/8)**5)
            ridge = .013*(1-u*u) - .003*(1-abs(u))**5
            y = 1.107 - (depth-1.11)*.505 + ridge - .008*(i/8)**4
            row.append(inside((x,y,-depth),(0,.892,-.451),(.15+i*.023,.068+i*.009,.077+i*.009,0),True))
            if i and j:
                triangle(tongue[j-1], row[j-1], tongue[j], (0,1,0))
                triangle(tongue[j], row[j-1], row[j], (0,1,0))
        tongue = row

    return pos, norms, coords, flow, colors, bones, mass, faces_out
