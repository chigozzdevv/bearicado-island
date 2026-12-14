"""Fit the Bearicado quadruped rig to Mint's CC0 Grizzly Bear, without external libraries.

python3 art/tools/grizzly.py path/to/downloaded-grizzly.glb game/assets/wildlife/grizzly.glb
Source and license: https://mint.gg/free-3d-models/grizzly-bear
"""
import bisect
import heapq
import json
import math
import random
from pathlib import Path
import struct
import sys

import muzzle


def ramp(low, high, value):
    t = min(1, max(0, (value - low) / (high - low)))
    return t * t * (3 - 2 * t)


def world(v):
    x, y, z = v
    return -1.14 * x, 1.23 * (y + .766282), -1.52 * z


def leg_mask(points, triangles):
    """Measure distance along the hide so lifting one paw cannot drag the belly."""
    vertices = [tuple(round(c, 5) for c in point) for point in points]
    adjacency = {v: {} for v in vertices}
    for a, b, c in triangles:
        for i, j in ((a, b), (b, c), (c, a)):
            u, v = vertices[i], vertices[j]
            length = math.dist(u, v)
            adjacency[u][v] = adjacency[v][u] = length

    # Below both elbows, each leg is a separate connected surface.
    distances = {v: (0. if v[1] < .32 else math.inf) for v in adjacency}
    queue = [(0., v) for v in distances if distances[v] == 0.]
    heapq.heapify(queue)
    while queue:
        d, v = heapq.heappop(queue)
        if d > distances[v] or d >= .92:
            continue
        for neighbor, length in adjacency[v].items():
            candidate = d + length
            if candidate < distances[neighbor]:
                distances[neighbor] = candidate
                heapq.heappush(queue, (candidate, neighbor))

    mask = {}
    for (x, y, z), d in distances.items():
        flank = ramp(.06, .46, abs(x))
        reach = .48 + .44 * flank
        mass = 1 - ramp(.04, reach, d)
        center = 1 - ramp(.05, .305, abs(x))
        mask[x, y, z] = mass * (1 - center * ramp(.30, .51, y))
    # Blend over connected edges at UV splits and beneath the shoulders.
    band = {v: [(w, 1 / max(.003, length)) for w, length in neighbors.items() if w != v]
            for v, neighbors in adjacency.items() if .04 < distances[v] < .91 and neighbors}
    for _ in range(12):
        blends = {}
        for v, edges in band.items():
            total = sum(w for _, w in edges)
            if total:
                mean = sum(mask[u] * w for u, w in edges) / total
                blends[v] = mask[v] * .33 + mean * .67
        mask.update(blends)
    return [mask[v] for v in vertices]


def surface(p):
    """Bind the brow, bare nose and nail tips to the original hide."""
    x, y, z = p
    if y < .165:
        # The toes curve toward the outer edge. Preserve hair at their roots.
        offset = abs(x) - (.407 if z < 0 else .265)
        tip = -z - (.558 if z < 0 else -.707) + 4.65 * offset * offset
        nail = ramp(.001, .026, tip) * (1-ramp(.071, .105, y))
        wear = ramp(.014, .085, y)
        blend = ramp(.104, .16, y)
        return (.075+.162*wear+.763*blend, .050+.135*wear+.815*blend,
                .032+.094*wear, 1.-.94*nail)
    coat = 1.-ramp(.82, 1.195, -z)
    if -z>1.317:
        # Green is zero at the nose. Blue follows the leather and the nostrils.
        nose = ramp(1.37, 1.425, -z) * ramp(1.052, 1.111, y)
        return coat, 0., nose, 1.
    if z<-.82:
        along = .25 + 1.95*(x-.076) + 1.56*(y-1.338)
        across = .374 - 2.89*(x-.076) + 3.61*(y-1.338)
        return coat, max(.02, min(1., along)), max(0., min(1., across)), 1.
    return coat, 1., 0., 1.


def encode(src, dest):
    data = src.read_bytes()
    size = struct.unpack_from('<I', data, 12)[0]
    scene = json.loads(data[20:20 + size])
    blob = bytearray(data[28 + size:])

    def read_vectors(attribute):
        idx = scene['meshes'][0]['primitives'][0]['attributes'][attribute]
        acc = scene['accessors'][idx]
        view = scene['bufferViews'][acc['bufferView']]
        off = view.get('byteOffset', 0) + acc.get('byteOffset', 0)
        return acc, off, [struct.unpack_from('<3f', blob, off + 12*i) for i in range(acc['count'])]

    def accessor(values, format_code, component, shape):
        while len(blob) % 4:
            blob.append(0)
        offset = len(blob)
        for entry in values:
            blob.extend(struct.pack(format_code, *entry))
        views = scene['bufferViews']
        views.append(dict(buffer=0, byteOffset=offset, byteLength=len(blob)-offset))
        access = scene['accessors']
        access.append(dict(bufferView=len(views)-1, componentType=component, count=len(values), type=shape))
        return len(access)-1

    pos_acc, offset, points = read_vectors('POSITION')
    fitted = [world(v) for v in points]
    for i, v in enumerate(fitted):
        struct.pack_into('<3f', blob, offset + i*12, *v)
    pos_acc['min'] = list(map(min, zip(*fitted)))
    pos_acc['max'] = list(map(max, zip(*fitted)))
    _, offset, normals = read_vectors('NORMAL')
    for i, (x,y,z) in enumerate(normals):
        transformed = (-x/1.14, y/1.23, -z/1.52)
        length = math.hypot(*transformed)
        struct.pack_into('<3f', blob, offset + i*12, *(v/length for v in transformed))

    bones = {}
    joint_nodes = []
    bind = []
    origins = {}

    def bone(name, parent, point):
        absolute = world(point)
        origins[name] = absolute
        parent_pos = origins.get(parent, (0,0,0))
        entry = dict(name=name, translation=[v-p for v,p in zip(absolute, parent_pos)])
        node_id = len(scene['nodes'])
        scene['nodes'].append(entry)
        if parent:
            scene['nodes'][joint_nodes[bones[parent]]].setdefault('children', []).append(node_id)
        else:
            scene['scenes'][0]['nodes'].append(node_id)
        bones[name] = len(joint_nodes)
        joint_nodes.append(node_id)
        x,y,z = absolute
        bind.append((1,0,0,0, 0,1,0,0, 0,0,1,0, -x,-y,-z,1))

    bone('Pelvis', None, (0,.02,-.48))
    bone('Spine', 'Pelvis', (0,.10,-.15))
    bone('Chest','Spine',(0,.17,.15))
    bone('Neck','Chest',(0,.25,.38))
    bone('Head','Neck',(0,.27,.56))
    bone('Jaw', 'Head', (0., 1.107/1.23-.766282, 1.11/1.52))
    for side, sign in (('L',1),('R',-1)):
        bone('Ear'+side,'Head',(.202*sign,.537,.619))
    for fore in (True,False):
        for side,sign in (('L',1),('R',-1)):
            prefix = ('Fore' if fore else 'Hind') + side
            if fore:
                joints = [(.34,.24,.25),(.35,-.22,.065),(.36,-.63,.16)]
            else:
                joints = [(.25,.12,-.62),(.255,-.25,-.44),(.25,-.64,-.66)]
            parent = 'Chest' if fore else 'Pelvis'
            for label,(x,y,z) in zip(('Upper','Lower','Paw'),joints):
                name = prefix + label
                bone(name, parent, (sign*x,y,z))
                parent = name

    def read_entries(index, layout):
        acc = scene['accessors'][index]
        view = scene['bufferViews'][acc['bufferView']]
        start = view.get('byteOffset',0) + acc.get('byteOffset',0)
        return [struct.unpack_from(layout,blob,start+i*struct.calcsize(layout)) for i in range(acc['count'])]

    indices = [i for (i,) in read_entries(3,'<I')]
    tris = list(zip(indices[::3],indices[1::3],indices[2::3]))
    leg_weights = leg_mask(fitted, tris)

    def influences(x, y, z, leg):
        # Axial joints overlap at the ribs; the limbs blend through their own girdles.
        spine = ramp(-.58,-.19,z)
        chest = ramp(-.25,.12,z)
        neck = ramp(.22,.48,z)
        head = ramp(.43,.62,z)
        weights = {'Pelvis':1-spine,'Spine':spine*(1-chest),'Chest':chest*(1-neck),
                   'Neck':neck*(1-head),'Head':head}
        fore = ramp(-.42,-.07,z)
        weights = {k:w*(1-leg) for k,w in weights.items()}
        for branch,mass in (('Fore', fore),('Hind',1-fore)):
            knee = -.22 if branch=='Fore' else -.25
            lower = (1-ramp(knee-.21,knee+.14,y)) * ramp(.12, .87, leg)
            paw = 1-ramp(-.68,-.575,y)
            for side,across in (('L',ramp(-.045,.045,x)),('R',1-ramp(-.045,.045,x))):
                q = leg*mass*across
                prefix = branch+side
                weights[prefix+'Upper'] = q*(1-lower)
                weights[prefix+'Lower'] = q*lower*(1-paw)
                weights[prefix+'Paw'] = q*lower*paw
        ear = ramp(.137,.213,abs(x))*ramp(.527,.603,y)*ramp(.54,.603,z)*(1-ramp(.655,.69,z))
        if ear > 0.:
            weights = {k:w*(1-ear) for k,w in weights.items()}
            weights['EarL' if x > 0. else 'EarR'] = ear
        chosen = sorted(((w,bones[k]) for k,w in weights.items()),reverse=True)[:4]
        total = sum(w for w,_ in chosen)
        return [j for _,j in chosen], [w/total for w,_ in chosen]

    joints, weights = zip(*(influences(*p, leg) for p, leg in zip(points, leg_weights)))
    attr = scene['meshes'][0]['primitives'][0]['attributes']
    # Keep the undercoat's comb direction attached to the skin during animation.
    flow = [(z*1.22+y*.28+abs(x)*.62,-y-.14*z+abs(x)*.63) for x,y,z in fitted]
    density = [surface(p) for p in fitted]
    # Short, curved guard-hair cards follow the surface and share its skinning.
    # Positions are area-sampled; the second UV set picks up the local coat colour.
    def unit(v):
        length = math.hypot(*v) or 1
        return tuple(k/length for k in v)

    def cross(a,b):
        return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])

    def sub(a,b):
        return tuple(q-r for q,r in zip(a,b))

    strand_normal = read_vectors('NORMAL')[2]
    uv = read_entries(attr['TEXCOORD_0'],'<2f')
    # Export the fitted surfaces once. The engine supplies the coat textures.
    scene['accessors'].clear()
    scene['bufferViews'].clear()
    scene['materials'] = [dict(name='Winter coat')]
    for key in ('textures', 'images', 'samplers'):
        scene.pop(key, None)
    blob.clear()
    shape, normal, texture, nap, shade, ids, ws, polygons = muzzle.fit(
        fitted, strand_normal, uv, tris, flow, density, joints, weights, bones['Head'], bones['Jaw'])
    attr['POSITION'] = accessor(shape, '<3f', 5126, 'VEC3')
    scene['accessors'][attr['POSITION']].update(min=list(map(min, zip(*shape))), max=list(map(max, zip(*shape))))
    attr['NORMAL'] = accessor(normal, '<3f', 5126, 'VEC3')
    attr['TEXCOORD_0'] = accessor(texture, '<2f', 5126, 'VEC2')
    attr['TEXCOORD_1'] = accessor(nap, '<2f', 5126, 'VEC2')
    attr['COLOR_0'] = accessor(shade, '<4f', 5126, 'VEC4')
    attr['JOINTS_0'] = accessor(ids, '<4B', 5121, 'VEC4')
    attr['WEIGHTS_0'] = accessor(ws, '<4f', 5126, 'VEC4')
    scene['meshes'][0]['primitives'][0]['indices'] = accessor(
        [(i,) for face in polygons for i in face], '<H', 5123, 'SCALAR')
    area = []
    cumulative = 0.0
    for a,b,c in tris:
        cumulative += math.hypot(*cross(sub(fitted[b],fitted[a]),sub(fitted[c],fitted[a])))
        area.append(cumulative)
    rng = random.Random(12853)
    vertices, surface_normals, texcoords, coat_uv, hair_joints, hair_weights, triangles = [],[],[],[],[],[],[]
    for _ in range(3100):
        tri = tris[bisect.bisect_left(area,rng.random()*cumulative)]
        u,v = rng.random(),rng.random()
        if u+v>1:
            u,v=1-u,1-v
        bary = (u,v,1-u-v)

        def sample(array):
            return tuple(sum(weight*array[index][axis] for weight,index in zip(bary,tri))
                         for axis in range(len(array[tri[0]])))

        x,y,z = sample(points)
        if y<-.61 or z>.63 or (z>.40 and (y>.41 or abs(x)<.23)):
            continue
        center = sample(fitted)
        normal = unit(sample(strand_normal))
        n = normal
        grain = (x*.42,-.89+max(n[1],0)*.13,.37+max(n[1],0)*.68)
        dot = sum(a*b for a,b in zip(grain,n))
        along = unit(tuple(a-dot*b for a,b in zip(grain,n)))
        across = unit(cross(n,along))
        mantle = ramp(-.45,.1,y)*(1-ramp(.35,.6,z))
        length = rng.uniform(.043,.085)*(1+.55*mantle)
        width = length*rng.uniform(.19,.36)
        lift = length*rng.uniform(.22,.44)
        coords = sample(uv)
        # Interpolate the same joints as the underlying triangle, including at seams.
        masses = {}
        for index, fraction in zip(tri, bary):
            for joint, weight in zip(joints[index], weights[index]):
                masses[joint] = masses.get(joint, 0.) + fraction * weight
        js = sorted(masses, key=masses.get, reverse=True)[:4]
        total = sum(masses[joint] for joint in js)
        ws = [masses[joint]/total for joint in js]
        base = len(vertices)
        for t,side in ((0,-1),(0,1),(.56,-1),(.56,1),(1,-1),(1,1)):
            lateral = side*width*(1-.32*t)
            rise = -.006 + lift*math.sin(t*1.9)
            vertices.append(tuple(center[i]+across[i]*lateral+along[i]*t*length+n[i]*rise for i in range(3)))
            surface_normals.append(n)
            texcoords.append(((side+1)*.5,t))
            coat_uv.append(coords)
            hair_joints.append(js)
            hair_weights.append(ws)
        triangles.extend((base+i,) for i in (0,1,2,2,1,3,2,3,4,4,3,5))
    hair_pos = accessor(vertices,'<3f',5126,'VEC3')
    scene['accessors'][hair_pos].update(min=list(map(min,zip(*vertices))),max=list(map(max,zip(*vertices))))
    attrs = {'POSITION':hair_pos, 'NORMAL':accessor(surface_normals,'<3f',5126,'VEC3'),
             'TEXCOORD_0':accessor(texcoords,'<2f',5126,'VEC2'), 'TEXCOORD_1':accessor(coat_uv,'<2f',5126,'VEC2'),
             'JOINTS_0':accessor(hair_joints,'<4B',5121,'VEC4'), 'WEIGHTS_0':accessor(hair_weights,'<4f',5126,'VEC4')}
    scene['materials'].append(dict(name='Guard hair', doubleSided=True))
    scene['meshes'].append(dict(name='GuardHair',primitives=[dict(attributes=attrs,indices=accessor(triangles,'<H',5123,'SCALAR'),material=1,mode=4)]))
    scene['scenes'][0]['nodes'].append(len(scene['nodes']))
    scene['nodes'].append(dict(mesh=1,skin=0,name='GuardHair'))
    scene['nodes'][0].update(name='Grizzly',skin=0)
    scene['skins'] = [dict(name='GrizzlyRig', joints=joint_nodes, skeleton=joint_nodes[0],
                           inverseBindMatrices=accessor(bind,'<16f',5126,'MAT4'))]
    scene['asset']['copyright'] = 'Grizzly Bear by Mint (CC0 1.0). Rig and adaptation by Bearicado Island.'
    scene['buffers'][0]['byteLength'] = len(blob)
    document = json.dumps(scene,separators=(',',':')).encode()
    document += b' ' * (-len(document)%4)
    blob.extend(b'\0' * (-len(blob)%4))
    dest.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(document)+len(blob))
                     + struct.pack('<I4s',len(document),b'JSON') + document
                     + struct.pack('<I4s',len(blob),b'BIN\0') + blob)


if __name__ == '__main__':
    encode(Path(sys.argv[1]), Path(sys.argv[2]))
