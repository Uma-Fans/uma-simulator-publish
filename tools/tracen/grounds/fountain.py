"""The three water bearers. All coordinates in metres, modelled from the court studies.

Run in Blender through build.py. This module only adds its collection and
datablocks. The XZ plane facing -Y is the front of a single bearer, rotated
around the axis of the basin when assembled.
"""
import random
from math import atan2, cos, exp, pi, sin, sqrt, tau

import bpy
from mathutils import Euler, Vector
from water import Spray

D = bpy.data
group = D.collections.new("Three Goddesses  •  fountain court")
bpy.context.scene.collection.children.link(group)
rng = random.Random(3926)
base = 1.997
water_level = .207


def anchor(label, parent=None, pos=(0, 0, 0), rz=0):
    ob = D.objects.new(label, None)
    group.objects.link(ob)
    ob.empty_display_type = 'PLAIN_AXES'
    ob.empty_display_size = .15
    ob.parent = parent
    ob.location = pos
    ob.rotation_euler.z = rz
    return ob


origin = anchor("Fountain axis", pos=(0, 87, 0))


def shader(label, rgb, rough=.4, metal=0, transmit=0, glow=0):
    material = D.materials.new('Font  |  ' + label)
    material.diffuse_color = (*rgb, 1)
    material.use_nodes = True
    p = material.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value = (*rgb, 1)
    p.inputs['Metallic'].default_value = metal
    p.inputs['Roughness'].default_value = rough
    if glow:
        p.inputs['Emission Color'].default_value = (*rgb, 1)
        p.inputs['Emission Strength'].default_value = glow
    if transmit:
        p.inputs['Transmission Weight'].default_value = transmit
        p.inputs['IOR'].default_value = 1.333
    return material


def texture(mat, scale, stops, depth, distort=0, stretch=(1, 1, 1)):
    """Continuous three-dimensional veining, with submillimetre surface relief."""
    tree = mat.node_tree
    def node(kind, x, y):
        n = tree.nodes.new('ShaderNode' + kind)
        n.location = (x, y)
        return n

    p = tree.nodes.get('Principled BSDF')
    coord = node('TexCoord', -1180, 100)
    mult = node('VectorMath', -976, 100)
    mult.operation = 'MULTIPLY'
    mult.inputs[1].default_value = stretch
    noise = node('TexNoise', -760, 100)
    noise.inputs['Scale'].default_value = scale
    noise.inputs['Detail'].default_value = 4
    noise.inputs['Roughness'].default_value = .57
    noise.inputs['Distortion'].default_value = distort
    ramp = node('ValToRGB', -480, 140)
    r = ramp.color_ramp
    r.elements.remove(r.elements[1])
    for i, (value, color) in enumerate(stops):
        e = r.elements.new(value) if i else r.elements[0]
        e.position = value
        e.color = (*color, 1)
    bump = node('Bump', -424, -175)
    bump.inputs['Strength'].default_value = .45
    bump.inputs['Distance'].default_value = depth
    link = tree.links.new
    link(coord.outputs['Object'], mult.inputs[0])
    link(mult.outputs[0], noise.inputs[0])
    link(noise.outputs['Fac'], ramp.inputs[0])
    link(ramp.outputs[0], p.inputs['Base Color'])
    link(noise.outputs['Fac'], bump.inputs['Height'])
    link(bump.outputs[0], p.inputs['Normal'])


silver = shader("Silver bronze  /  chase", (.53, .62, .62), .345, .695)
texture(silver, 6.3, [(.19, (.22, .31, .32)), (.48, (.49, .60, .61)),
                      (.78, (.67, .72, .71))], .0009)
hair = shader("Silver bronze  /  washed locks", (.274, .361, .38), .4, .716)
shine = shader("Burnished silver", (.73, .77, .75), .225, .8)
shadow = shader("Recessed silver", (.125, .198, .205), .52, .58)
inner = shader("Amphora  /  interior", (.034, .054, .067), .48, .58)
marble = shader("Rosa valencia  /  wet", (.42, .24, .208), .207)
texture(marble, 3.4, [(.21, (.146, .068, .064)), (.413, (.277, .129, .11)),
                      (.512, (.453, .247, .194)), (.59, (.632, .386, .289)),
                      (.616, (.88, .71, .58)), (.633, (.622, .374, .265)),
                      (.8, (.281, .154, .13))], .0011, .82, (1.32, 1.18, 2.95))
rose = shader("Claret  /  relief", (.308, .159, .141), .3)
blush = shader("Rose travertine", (.645, .417, .313), .269)
texture(blush, 10, [(.21, (.41, .232, .178)), (.77, (.844, .627, .514))], .001)
gold = shader("Pale gilding", (.81, .509, .23), .28, .745)
lime = shader("Honed limestone", (.706, .662, .558), .461)
texture(lime, 19, [(.15, (.552, .479, .373)), (.8, (.838, .824, .771))], .002)
mortar = shader("Wet joints", (.136, .175, .18), .58)
tile = shader("Celadon glaze", (.088, .345, .41), .218)
pool = shader("Pool  /  sky", (.157, .538, .701), .082, .13, .53, .118)
texture(pool, 4.7, [(.15, (.111, .419, .608)), (.81, (.279, .729, .818))], .078, .49)
water = shader("Curtain  /  aerated", (.359, .749, .892), .153, .16, .39, .163)
texture(water, 14, [(.23, (.18, .532, .701)), (.74, (.712, .924, .995))],
        .024, .26, (1.5, 1.5, .09))
spray = shader("Foam  /  highlights", (.696, .906, .985), .158, .14, .21, .265)


def interp(nodes, t):
    """Cubic through loft stations. The first column gives distance or height."""
    i = 1
    while i < len(nodes)-1 and t > nodes[i][0]:
        i += 1
    a, b = nodes[i-1:i+1]
    pre = nodes[max(i-2, 0)]
    post = nodes[min(i+1, len(nodes)-1)]
    h = b[0] - a[0]
    u = min(1., max(0., (t - a[0])/h))
    return [(1-u)**2*((1+2*u)*a[k] + u*h*(b[k]-pre[k])/(b[0]-pre[0]))
            + u*u*((3-2*u)*b[k] + (u-1)*h*(post[k]-a[k])/(post[0]-a[0]))
            for k in range(1, len(a))]


def sampled(nodes, per=4):
    nodes = [(i, *v) for i, v in enumerate(nodes)]
    return [interp(nodes, i/per) for i in range((len(nodes)-1)*per+1)]


def angles(n):
    return [tau*i/n for i in range(n)]


def between(a, b, n):
    return [a+(b-a)*i/n for i in range(n+1)]


class Carving:
    """Accumulate joined surfaces per editable part, avoiding tiny separate objects."""
    def __init__(self):
        self.v, self.f, self.materials, self.idx = [], [], [], []

    def put(self, mat, rows, loop=True, closed=False, reverse=False):
        if mat not in self.materials:
            self.materials.append(mat)
        mi = self.materials.index(mat)
        n0, n, m = len(self.v), len(rows[0]), len(rows)
        for row in rows:
            self.v.extend(row)
        for i in range(m if closed else m-1):
            a = n0 + i*n
            b = n0 + ((i+1)%m)*n
            for j in range(n if loop else n-1):
                k = (j+1)%n
                face = (a+j, a+k, b+k, b+j)
                self.f.append(face[::-1] if reverse else face)
                self.idx.append(mi)

    def lathe(self, mat, profile, n=96, origin=(0, 0, 0), axis=(0, 0, 1),
              closed=False, start=0, end=tau):
        q = Vector((0, 0, 1)).rotation_difference(Vector(axis).normalized())
        x, y, z = [q @ Vector(e) for e in [(1,0,0), (0,1,0), (0,0,1)]]
        loop = end - start == tau
        vals = angles(n) if loop else between(start, end, n)
        radial = [x*cos(t)+y*sin(t) for t in vals]
        self.put(mat, [[Vector(origin)+a*r+z*h for a in radial] for r,h in profile],
                 loop=loop, closed=closed)

    def torus(self, mat, radius, z, width, n=96, m=8, origin=(0,0,0), axis=(0,0,1)):
        self.lathe(mat, [(radius+width*cos(t), z+width*sin(t)) for t in angles(m)],
                   n, origin=origin, axis=axis, closed=True)

    def oval(self, mat, center, radii, rotation=(0,0,0), n=20, m=12):
        q = Euler(rotation).to_matrix()
        x, y, z = radii
        p = Vector(center)
        self.put(mat, [[p + q @ Vector((x*cos(t)*cos(a), y*sin(t)*cos(a), z*sin(a)))
                        for t in angles(n)] for a in between(-pi/2+.0001, pi/2-.0001, m)])

    def cord(self, mat, pts, n=10, per=4, guide=(1,0,0)):
        """Parallel transport of round or elliptical sections along a carved line."""
        vals = sampled(pts,per) if per>1 else pts
        centers = [Vector(v[:3]) for v in vals]
        left = Vector(guide)
        rings = []
        for i, p in enumerate(centers):
            tangent = (centers[min(i+1,len(vals)-1)]-centers[max(0,i-1)]).normalized()
            up = tangent.cross(left)
            if up.length < 1e-6:
                up = tangent.orthogonal()
            up.normalize()
            left = up.cross(tangent).normalized()
            a = left * max(.00005,vals[i][3])
            b = up * max(.00005,vals[i][-1])
            rings.append([p + a*cos(t) + b*sin(t) for t in angles(n)])
        if (centers[-1]-centers[0]).length < 1e-6:
            self.put(mat, rings[:-1], closed=True)
        else:
            # End treatments matter on the upper portions seen from the roof.
            for j, j1 in ((0,1),(-1,-2)):
                p = centers[j]
                d = p + (centers[j]-centers[j1]).normalized()*vals[j][3]*.34
                cap = [d+(v-p)*.0004 for v in rings[j]]
                rings.insert(0,cap) if j==0 else rings.append(cap)
            self.put(mat, rings)

    def finish(self, name, parent=origin):
        mesh = D.meshes.new(name)
        mesh.from_pydata(self.v, [], self.f)
        for mat in self.materials:
            mesh.materials.append(mat)
        mesh.polygons.foreach_set('material_index', self.idx)
        mesh.polygons.foreach_set('use_smooth', [True]*len(self.idx))
        mesh.update()
        ob = D.objects.new(name, mesh)
        group.objects.link(ob)
        ob.parent = parent
        return ob


POT = sampled([(.25,.501),(.602,.503),(.823,.563),(.992,.663),
               (1.063,.78),(1.08,.884),(1.035,1.017),(.927,1.171),
               (.803,1.282),(.632,1.368),(.453,1.419),(.427,1.45),
               (.421,1.484)],5)


def plinth():
    """The carved porphyry vessel and the narrower fluted abacus."""
    pot = Carving()
    pot.lathe(marble, POT, 120)
    # A carved water leaf follows the taper between each pair of ribs.
    # Share the neck's actual radii so the vein meets both ends of the leaf.
    for i in range(16):
        a = (i+.5)*tau/16
        rows = []
        for z, half, relief in [(1.525,.007,.002), (1.568,.067,.011), (1.636,.12,.017),
                                (1.7,.108,.021), (1.771,.063,.013), (1.827,.006,.002)]:
            radius = .474 + (z-1.508)*(.675-.474)/.367
            row = []
            for t in (-1, -.28, 0, .28, 1):
                r = radius + relief*(1-abs(t)) - .001
                row.append((r*cos(a+t*half),r*sin(a+t*half),z))
            rows.append(row)
        pot.put(rose, rows, loop=False)
    pot.lathe(blush, [(1.051,.943),(1.081,.952),(1.086,.96),(1.085,.971),
                      (1.077,.979),(1.048,.988)],120)
    pot.lathe(gold, [(1.081,.956),(1.088,.96),(1.088,.964),(1.082,.969)],120)
    pot.lathe(rose, [(.422,1.405),(.48,1.431),(.484,1.459),(.457,1.5),
                     (.656,1.858),(.697,1.868),(.705,1.925),(.6,1.96)], 100)
    pot.lathe(blush, [(.431,1.486),(.474,1.508),(.675,1.875),(.692,1.88)], 100)
    for radius,h,w,mat in [(.461,1.415,.014,blush),(.474,1.457,.022,rose),
                           (.469,1.501,.009,gold),(.676,1.851,.014,rose),
                           (.704,1.898,.009,gold),(.712,1.97,.012,blush)]:
        pot.torus(mat, radius, h, w)
    for t in angles(16):
        pot.cord(rose, [(r*cos(t),r*sin(t),h,w) for r,h,w in
                        [(.469,1.502,.012),(.577,1.68,.016),(.672,1.855,.019)]])
    pot.lathe(blush, [(.677,1.9),(.706,1.905),(.734,1.928),(.737,1.951),
                      (.728,1.966),(.704,1.974),(.702,1.989),(.691,base),(.02,base)], 120)
    pot.lathe(shadow, [(.642,1.994),(.641,2.006),(.626,2.021),(.003,2.021)], 100)
    pot.finish("Rosa valencia • ogee, fluted capital and gilt astragals")


def reflecting_pool():
    basin = Carving()
    basin.lathe(mortar, [(4.313,.04),(4.56,.041),(4.56,.187),(4.55,.221),
                         (4.319,.221),(4.296,.16)], 256, closed=True)
    for t in angles(32):
        basin.lathe(lime, [(4.557,.04),(4.574,.055),(4.574,.18),(4.571,.187),
                           (4.557,.193),(4.547,.193),(4.53,.043)],
                    12, closed=True, start=t+.0011, end=t+tau/32-.0011)
        # Rolled nosing and a pair of shallow chases in the limestone.
        # Landings on either side of each groove keep the crown flat.
        basin.lathe(lime, [(4.585,.195),(4.597,.2),(4.6,.209),(4.6,.239),
                           (4.597,.251),(4.588,.26),(4.576,.264),(4.552,.264),
                           (4.547,.261),(4.542,.264),(4.533,.264),(4.528,.261),
                           (4.523,.264),(4.32,.264),(4.303,.26),(4.292,.252),
                           (4.285,.237),(4.285,.21),(4.294,.195)],
                    12, closed=True, start=t+.0004, end=t+tau/32-.0004)
    basin.lathe(tile, [(4.323,.176),(4.301,.215),(4.29,.2),(4.29,.069),
                       (4.24,.054),(.02,.054)],256)
    for r in (2.155, 2.21, 4.05, 4.157):
        # Only the exposed half of each submerged stone inlay clears the tile.
        basin.lathe(lime, [(r+.014*cos(t), .052+.014*sin(t)) for t in between(0,pi,4)],192)
    # Fillet at the submerged corner and a double reveal below the spillway.
    # The sill, spill lip and all 32 throw targets retain their old datums.
    basin.lathe(tile, [(1.84,.04),(1.84,.243),(1.848,.256),(1.862,.262),
                       (1.866,.277),(1.859,.289),(1.844,.297),(1.84,.311),
                       (1.84,.389),(1.846,.408),(1.86,.422),(1.907,.445),
                       (1.921,.458),(1.934,.486),(1.914,.503),(.02,.504)],192)
    basin.lathe(lime, [(1.84,.376),(1.851,.381),(1.857,.387),
                       (1.857,.393),(1.852,.399),(1.842,.402)],192)
    # Light tesserae with a green grout joint on the inward-facing ring.
    for t in angles(64):
        basin.lathe(lime, [(4.296,.163),(4.286,.163),(4.282,.159),
                           (4.282,.141),(4.286,.137),(4.296,.137)],
                    4, start=t+.001, end=t+tau/64-.001)
    basin.finish("Reflecting pool • thirty-two coping stones and celadon lining")
    sheet = Carving()
    flow = Spray()
    def surface(t,r):
        ring = .006*sin(38*r + sin(14*t))*exp(-2*(r-2)**2)
        return water_level+ring+.0022*sin(21*r+5*cos(t*9))+.001*sin(12*t+r*33)
    sheet.put(pool, [[(r*cos(a),r*sin(a),surface(a,r)) for a in angles(256)]
                     for r in between(4.302,1.87,88)])
    sheet.lathe(pool, [(1.964,.508),(1.943,.528),(.135,.528)],192)
    wash = []
    for u in between(0,1,18):
        ring = []
        for a in angles(384):
            radius = 1.935 + .064*sqrt(u) + .004*sin(82*a) + u*.012*sin(53*a-u*3)
            ring.append((radius*cos(a),radius*sin(a),.526-.345*u))
        wash.append(ring)
    sheet.put(water, wash, reverse=True)
    for a in angles(122):
        a += rng.uniform(-.023,.023)
        width = rng.uniform(.002,.012)
        ribbon = []
        for u in between(.02,1,9):
            r = 1.936+.064*sqrt(u)+.004*sin(82*a)+u*.012*sin(53*a-u*3)
            ribbon.append((r*cos(a),r*sin(a),.525-.319*u,width*(1+u*.56)))
        sheet.cord(spray if rng.random()<.36 else water, ribbon, n=6, per=1)
    for i in range(580):
        t,r,s = rng.random()*tau, rng.gauss(2,.042),rng.uniform(.003,.016)
        phase = rng.random()
        dx,dy = cos(t),sin(t)
        flow.bead(sheet, spray, (r*dx,r*dy,.218), (s,s,s*1.4), phase,
                  (r*dx,r*dy,.209), (.045*dx,.045*dy,.292), .306, 5, 3)
    flow.animate(sheet.finish("Pool • circular weir, falling sheet, splash and capillaries"))


def gown(parent, variation):
    """Wind-blown chiton, peplos and a breast drape with diagonal tension folds."""
    body = Carving()
    line = Carving()
    sway = (.0, -.048, .042)[variation]
    # hem, ankle, forward shin, kneecap, rear leg, hip, waist
    silhouette = [
        (0., .028, -.31, .352, .244),(.051,.047,-.313,.326,.233),
        (.135,.081,-.311,.279,.202),(.276,.096,-.325,.245,.201),
        (.46,.057,-.324,.229,.19),(.61,-.006,-.31,.232,.176),
        (.735,-.028,-.307,.238,.176),(.93,-.023,-.288,.264,.203),
        (1.108,.007,-.282,.274,.206),(1.21,.026,-.284,.246,.174),
        (1.35,.016,-.293,.196,.15),(1.454,-.017,-.31,.167,.127),
        (1.508,-.025,-.312,.168,.126)]
    def skirt(t,h):
        cx,cy,rx,ry = interp(silhouette,h)
        lower = exp(-(h/.48)**2)
        cx += sway*sin(4*h)
        a = t+.51*sin(4.53*h+.19)+.87*h-.2*lower*sin(2*t)
        flutes = (.027*cos(8*a) + .011*sin(15*a+.27)
                  + .004*sin(23*a+2*h))*(.44+1.07*lower)
        # A diagonal cast around the knee and a broad, nearly smooth thigh.
        knee = exp(-((h-.65)/.22)**2 - ((sin(t)-.28)/.39)**2)*max(0,cos(t))
        x = cx+(rx+flutes*(1-.82*knee))*sin(t)
        y = cy-(ry+flutes*(1-.82*knee))*cos(t)-.085*knee
        y += .025*max(0,cos(t))*sin(17*h+3*t)*exp(-((h-.53)/.31)**2)
        return x,y,h
    body.put(silver, [[skirt(a,h) for a in angles(108)] for h in between(.007,1.504,99)])
    # The overfold falls more deeply on one hip.
    def peplos(t,u):
        h = .997+.182*sin(t+.19)-.035*cos(t*3+.8)
        h = h+u*(1.497-h)
        cx,cy,rx,ry = interp(silhouette,h)
        a = t+(1-u)*(.23+.11*cos(t))
        edge = .016*cos(12*a)+.008*sin(21*a+.7)+.009*cos(6*a)
        full = (.116+edge)*(1-u)**1.8+.021+edge*(.76+.19*u)
        return cx+(rx+full)*sin(t),cy-(ry+full)*cos(t),h
    body.put(silver,[[peplos(t,u) for t in angles(116)] for u in between(0,1,37)])
    line.cord(shine,[(*peplos(t,.003),.009) for t in between(0,tau,172)],per=1)
    line.cord(hair,[(*peplos(t,.033),.0032) for t in between(0,tau,164)],per=1,n=6)
    # Bodice has two separate volumes under the fabric, gathering under the bust.
    chest = [
        (1.42,-.011,-.302,.186,.158),(1.491,-.023,-.304,.19,.159),
        (1.576,-.042,-.302,.216,.172),(1.648,-.051,-.299,.236,.187),
        (1.736,-.054,-.296,.257,.156),(1.813,-.052,-.298,.287,.125),
        (1.862,-.048,-.307,.217,.102),(1.901,-.049,-.311,.085,.081)]
    def bodice(t,h):
        cx,cy,rx,ry=interp(chest,h)
        d = max(0,cos(t))
        fold = h*51+6*sin(t+.73)+2.3*cos(2*t)
        ripple = (.016*cos(fold)+.0056*sin(fold*2.0))*(.57+.38*cos(t))
        bosom = .044*exp(-((h-1.635)/.085)**2-((abs(sin(t))-.5)/.38)**2)*d
        return cx+(rx+ripple)*sin(t), cy-(ry+ripple)*cos(t)-bosom, h
    body.put(silver,[[bodice(t,h) for t in angles(96)] for h in between(1.428,1.893,50)])
    body.put(silver,[[(-.056+.085*sin(t),-.318-.088*cos(t),h)
                      for t in angles(44)] for h in (1.86,1.967)])
    for j,(z,w) in enumerate(((1.442,.021),(1.461,.017),(1.471,.008))):
        line.cord([hair,silver,shine][j],
                  [(-.017+.202*sin(t),-.307-.174*cos(t),z+.012*sin(t+.35),w)
                   for t in between(0,tau,80)],per=1)
    # Doubled fabric descends from the clasp, with a loose lifted edge.
    for i in range(3):
        line.cord(silver if i else shine,[
            (-.276,-.322,1.846-i*.018,.005),(-.26,-.387,1.84-i*.035,.024),
            (-.185,-.45-i*.014,1.785-i*.048,.02),
            (-.071,-.485-i*.014,1.747-i*.054,.018),
            (.082,-.458-i*.022,1.735-i*.051,.016),
            (.173,-.392,1.775-i*.04,.01)],per=7)
    for side in (-1,1):
        x = -.052+side*.225
        body.oval(silver,(x,-.304,1.802),(.112,.117,.094))
        line.oval(hair,(x,-.398,1.831),(.052,.025,.047))
        line.torus(shine,.042,0,.006,n=32,origin=(x,-.412,1.831),axis=(0,-1,.12))
        for a in angles(8):
            line.oval(shine,(x+.022*cos(a),-.423,1.831+.022*sin(a)),(.012,.007,.007),
                      rotation=(0,-a,0),n=8,m=4)
        line.oval(silver,(x,-.429,1.831),(.013,.008,.013),n=12,m=6)
    # A falling sash twisting out from the left hip.
    tail = [
        (-.19,-.257,1.247,.027,.014),(-.279,-.294,1.093,.061,.033),
        (-.302,-.334,.934,.079,.046),(-.271,-.431,.733,.069,.047),
        (-.313,-.5,.606,.08,.039),(-.426,-.555,.506,.11,.04),
        (-.552,-.534,.466,.095,.03),(-.664,-.505,.455,.003,.002)]
    if variation==1:
        tail[3:]=[(-.293,-.379,.715,.073,.034),(-.314,-.408,.525,.093,.054),
                  (-.381,-.368,.313,.051,.032),(-.455,-.351,.192,.006,.007)]
    elif variation==2:
        tail[3:]=[(-.291,-.412,.704,.069,.036),(-.28,-.41,.493,.051,.043),
                  (-.239,-.43,.269,.031,.046),(-.315,-.441,.183,.007,.004)]
    line.cord(silver,tail,n=20,per=7,guide=(0,-1,0))
    for k in range(-2,3):
        strand=[]
        for j,(x,y,z,rx,rz) in enumerate(tail):
            sin_tip = j/(len(tail)-1)
            strand.append((x-rz*.81, y+.37*k*rx, z-rz*sin_tip, min(.008,rx/3)))
        line.cord(shine if k%2 else hair,strand,per=6,n=7)
    body.finish("Chiton • spiral pleats, overfold and bodice", parent)
    line.finish("Chiton • shoulder clasps, selvedges and streaming sash", parent)


def amphora(parent):
    jar = Carving()
    axis = Vector((-.046,-.964,-.263)).normalized()
    centre = Vector((.222,-.334,2.041))
    def spin(mat, pts):
        jar.lathe(mat, pts, n=60, origin=centre,axis=axis)
    # Amphora lying across her raised shoulder, spout facing outward.
    spin(silver, sampled([(.001,-.263),(.076,-.26),(.099,-.25),(.103,-.226),
                          (.088,-.207),(.111,-.171),(.151,-.118),(.174,-.042),
                          (.17,.044),(.139,.112),(.086,.162),(.076,.202),
                          (.086,.237),(.116,.256),(.115,.285),(.097,.291)],4))
    # Rolled discharge lip and a recessed throat. Keep the bore clear of the
    # animated stream, which starts at the original offset inside the mouth.
    spin(shine,[(.097,.291),(.094,.295),(.09,.296),(.087,.294),(.086,.29)])
    spin(inner,[(.086,.29),(.085,.275),(.076,.246),(.057,.202),(.001,.161)])
    spin(hair,[(.114,.259),(.12,.261),(.121,.266),(.118,.269),(.114,.27)])
    for z,r,w,m in [(-.252,.096,.008,shine),(-.202,.093,.008,hair),
                    (-.112,.151,.007,shine),(.067,.163,.007,hair),
                    (.092,.151,.005,shine),(.187,.078,.008,shine),
                    (.252,.109,.008,hair),(.274,.115,.011,shine)]:
        jar.torus(m,r,z,w,n=56,axis=axis,origin=centre)
    up = axis.cross(Vector((1,0,0))).normalized()
    right = up.cross(axis).normalized()
    def urn_point(a,z,r):
        return centre+axis*z+right*r*cos(a)+up*r*sin(a)
    for a in angles(18):
        # Round-headed rivets set into the silver collar, facing outwards.
        rivet = urn_point(a,.282,.116)
        jar.oval(shine,rivet,(.004,.004,.004),n=7,m=4)
        v=[]
        for z,r,w in [(-.109,.152,.001),(-.065,.173,.004),(.001,.177,.005),
                      (.039,.172,.004),(.068,.162,.001)]:
            v.append((*urn_point(a+.17*sin(14*z),z,r),w))
        jar.cord(shine,v,n=6,per=3)
    jar.cord(silver,[(*urn_point(0,z,r),w) for z,r,w in
                     [(-.094,.142,.027),(-.073,.186,.02),(.024,.223,.018),
                      (.101,.205,.018),(.137,.152,.016),(.153,.079,.021)]],n=12,per=7)
    jar.finish("Amphora • fluted silver and rolled handle", parent)
    return centre+.256*axis-.066*up


def arms(parent):
    arms = Carving()
    arms.cord(silver,[(.149,-.291,1.817,.075),(.204,-.333,1.749,.094),
                      (.225,-.387,1.655,.086),(.239,-.458,1.593,.063),
                      (.266,-.506,1.626,.07),(.307,-.532,1.71,.065),
                      (.344,-.517,1.844,.046),(.363,-.475,1.933,.043),
                      (.364,-.456,1.974,.028)],n=32,per=7)
    arms.cord(silver,[(-.272,-.297,1.824,.068),(-.303,-.325,1.754,.089),
                      (-.33,-.377,1.667,.083),(-.349,-.409,1.597,.062),
                      (-.365,-.44,1.636,.07),(-.368,-.433,1.727,.068),
                      (-.345,-.372,1.864,.048),(-.33,-.311,1.944,.043),
                      (-.33,-.281,1.986,.038)],n=32,per=7)
    for d in (-1,1):
        wrist=(.349,-.5,1.871) if d==1 else (-.346,-.367,1.875)
        axis=(.23,.31,.9) if d==1 else (.14,.52,.84)
        arms.lathe(hair,[(.046,-.017),(.054,-.013),(.055,.01),(.051,.013),(.046,.016)],
                   32,origin=wrist,axis=axis)
        for z in (-.014,.013):
            arms.torus(shine,.053,z,.0038,32,origin=wrist,axis=axis)
    # Individual digits wrap around the round belly and foot of neighbouring urns.
    arms.oval(silver,(.364,-.467,1.968),(.04,.062,.085),(-.48,.07,-.17))
    arms.oval(silver,(-.329,-.277,1.984),(.059,.039,.089),(-.58,.04,-.13))
    for j in range(4):
        k=j-1.5
        z=2.069+.014*sin(j*1.3)-.009*abs(k)
        arms.cord(silver,[(.371,-.444+.023*k,1.978,.017),
                          (.37,-.427+.024*k,2.025,.014),
                          (.362,-.405+.023*k,z-.018,.012),
                          (.345,-.38+.022*k,z,.011),
                          (.335,-.373+.022*k,z,.004)],n=10)
        arms.cord(silver,[(-.33+.024*k,-.264,1.982,.014),
                          (-.329+.025*k,-.262,2.017,.017),
                          (-.329+.025*k,-.252,2.055,.014),
                          (-.318+.025*k,-.231,z+.023,.0123),
                          (-.311+.025*k,-.205,z+.04,.011),
                          (-.31+.025*k,-.193,z+.041,.005)],n=10)
    arms.cord(silver,[(.35,-.47,1.938,.023),(.327,-.49,1.969,.02),
                      (.306,-.502,1.994,.016),(.3,-.488,2.022,.012),
                      (.297,-.482,2.022,.006)],n=13)
    arms.cord(silver,[(-.309,-.281,1.963,.023),(-.28,-.276,1.987,.021),
                      (-.262,-.257,2.02,.017),(-.265,-.234,2.05,.009)],n=13)
    arms.finish("Water bearer • arms, fillet bracelets and hands",parent)


def portrait(parent, variation):
    """A continuous facial surface, its chased eyelids, lips, brow and tiara."""
    skull = anchor("Portrait", parent, (-.066,-.344,2.047))
    skull.rotation_euler = Euler(((.14,.108,.18)[variation],
                                 (-.064,.072,-.012)[variation],
                                 (-.103,.034,.041)[variation]))
    head = Carving()
    detail = Carving()
    # z, centre-line offset, half width, distance to brow plane
    head_shape = [(-.155,-.082,.007,.019),(-.151,-.073,.029,.039),
                  (-.136,-.05,.051,.066),(-.109,-.017,.081,.097),
                  (-.081,-.006,.106,.11),(-.052,.000,.119,.116),
                  (-.017,.003,.123,.122),(.017,.005,.122,.127),
                  (.054,.006,.124,.126),(.079,.009,.124,.117),
                  (.114,.015,.108,.102),(.139,.016,.084,.079),
                  (.154,.017,.05,.047),(.163,.016,.002,.002)]

    def face(x,z,forward=True):
        cy,rx,ry = interp(head_shape,z)
        sine = min(abs(x)/rx,1)
        if not forward:
            return cy+ry*sqrt(1-sine*sine)
        # Slightly flattened maxilla, cheeks and forehead. All offsets in metres.
        y = cy-ry*sqrt(max(0,1-sine**2.65))
        def relief(a,b,w,h):
            return exp(-((abs(x)-a)/w)**2-((z-b)/h)**2)
        y += .0115*relief(.051,-.001,.036,.02)
        y -= .0073*relief(.049,.022,.03,.018)
        y -= .010*relief(.072,-.038,.031,.027)
        y -= .007*relief(.002,-.132,.025,.017)
        y -= .009*relief(.004,-.083,.042,.031)
        # Continuous glabella, bridge, tip and alae, plus hollow under the tip.
        y -= .0186*relief(0,-.013,.014,.047)
        y -= .01*relief(0,-.03,.012,.033)
        y -= .025*relief(0,-.046,.016,.014)
        y -= .014*relief(.0155,-.052,.0095,.009)
        y += .006*relief(.0104,-.059,.006,.004)
        y -= .002*relief(.005,-.07,.003,.013)
        y += .002*relief(.00,-.106,.022,.007)
        return y

    profile=[]
    for z in between(-.155,.163,104):
        _,rx,_=interp(head_shape,z)
        profile.append([(rx*sin(a),face(rx*sin(a),z,cos(a)>=0),z) for a in angles(132)])
    head.put(silver,profile)
    head.finish("Portrait • face and neck", skull)
    # A soft line above the eyelid and open lower rim catch opposite reflections.
    for side in (-1,1):
        upper, lower, brow, crease = [], [], [], []
        for s in between(0,1,32):
            x=side*(.024+.053*s)
            lz=-.008+.004*s-.004*sin(pi*s)
            uz=lz+(.0017,.0063,.0028)[variation]*sin(pi*s)
            p=sin(pi*s)**.55
            upper.append((x,face(x,uz)-.004*p,uz,.0004+.0015*p))
            lower.append((x,face(x,lz)-.0033*p,lz,.0004+.0013*p))
            crease.append((x,face(x,uz+.012)-.0006,uz+.012,.00025+.00045*p))
            bx=side*(.019+.065*s)
            bz=.018+.008*sin(s*pi*.94)-.001*s
            brow.append((bx,face(bx,bz)-.001,bz,.0003+(.003-.002*s)*p))
        detail.cord(shadow,upper,n=7,per=1)
        detail.cord(shine,lower,n=7,per=1)
        detail.cord(shadow,crease,n=6,per=1)
        detail.cord(hair,brow,n=8,per=1)
        lid, opening = [], []
        for t in between(0,1,6):
            ring, pupil=[], []
            for p1,p2,p3 in zip(lower,upper,crease):
                x=p1[0]
                z=(1-t)*p2[2]+t*p3[2]
                y=(1-t)*p2[1]+t*p3[1]
                y-=.003*sin(pi*t)*sin((abs(x)-.024)/.053*pi)
                ring.append((x,y,z))
                pupil.append((x,(1-t)*p1[1]+t*p2[1],(1-t)*p1[2]+t*p2[2]))
            lid.append(ring)
            opening.append(pupil)
        detail.put(silver,lid,loop=False,reverse=side<0)
        detail.put(hair,opening,loop=False,reverse=side<0)
        x=side*.0121
        detail.oval(shadow,(x,face(x,-.0565),-.0565),(.0043,.0018,.0019),
                    rotation=(.18,side*-.22,0),n=14,m=7)
    lips = []
    join = []
    for t in between(-1,1,10):
        row = []
        for s in between(-1,1,40):
            x=s*.032
            z0=-.089+.004*s*s
            z=z0+.01*t*(1-abs(s)**2)**1.2
            if t>0:
                z-=.0035*exp(-(s/.185)**2)*t
            y=face(x,z)-(.0052+.0047*sin(abs(t)*pi)-.005*t*t)*(1-s*s)**.72
            row.append((x,y,z))
            if t==0:
                join.append((x,y-.0006,z,.0002+.0009*(1-s*s)))
        lips.append(row)
    detail.put(silver,lips,loop=False)
    detail.cord(hair,join,n=6,per=1)
    detail.finish("Portrait • eyes and smile", skull)
    mane = Carving()
    cap=[]
    for k in between(0,1,38):
        row=[]
        for a in angles(80):
            line = -.042+.152*cos(a)-.023*sin(a*2)**2
            theta = atan2(line, .135)
            theta = (1-k)*theta+k*1.57
            h = sin(theta)
            r = cos(theta)
            amp = 1+.055*cos(a*15-.6*h)
            row.append((.144*r*sin(a)*amp,.017-.148*r*cos(a)*amp,.183*h))
        cap.append(row)
    mane.put(hair,cap)
    # A swept forelock picks up the central part and carries it to the crest.
    mane.oval(hair,(0,.012,.138),(.108,.126,.046))
    mane.oval(hair,(0,-.066,.122),(.071,.058,.048))
    # Folded, upright ears in the shape of a slender leaf with a recessed concha.
    for s in (-1,1):
        ear_shape = [(0,.04,.02),(.33,.036,.019),(.62,.027,.014),(.85,.014,.007),(1,.001,.001)]
        front,back=[],[]
        for u in between(0,1,19):
            width,depth = interp(ear_shape,u)
            center = Vector((s*(.089+.047*u),-.004+.021*u,.117+.146*u))
            front_row,back_row = [],[]
            for v in between(-1,1,17):
                x=v*width
                arch = sqrt(max(0,1-v*v))
                y=depth*(arch-.89*exp(-(v/.5)**2)*sin(pi*u))
                front_row.append(center+Vector((x,-y+s*.46*x,-s*.29*x)))
                back_row.append(center+Vector((x,arch*depth+s*.46*x,-s*.29*x)))
            front.append(front_row)
            back.append(back_row)
        mane.put(silver,front,loop=False)
        mane.put(hair,back,loop=False,reverse=True)
        for i in (2,-3):
            mane.cord(shine,[(*row[i],.0037*(1-j/21)) for j,row in enumerate(front)],per=1)
    # Frame the face with independently swept locks. Carved ridges follow the curls.
    for s in (-1,1):
        for j in range(4):
            xoff=.018*j
            yoff=.035*j
            angle = (.7, 1.1, -.6)[variation]
            curl = .043*sin(j*1.8+angle)
            tip = -.192-.028*j-.028*variation
            locks=[(s*.005,-.058+yoff*.27,.144,.019),
                   (s*.022,-.075+yoff*.35,.161,.035),
                   (s*.067,-.103+yoff,.119+.009*j,.042),
                   (s*(.116+.009*j),-.074+yoff,.063,.036),
                   (s*(.131+.008*j),-.052+yoff,-.01,.026),
                   (s*(.117+.008*j),-.043+yoff,-.084,.03),
                   (s*(.145+.011*j),-.017+yoff,-.137,.037),
                   (s*(.142+xoff+curl),-.026+yoff,tip,.026),
                   (s*(.126+xoff+curl),-.038+yoff,tip-.05,.013),
                   (s*(.103+xoff+curl),-.044+yoff,tip-.072,.001)]
            mane.cord(silver if j==0 else hair,locks,n=15,per=5)
            for k in (-1,0,1):
                strand=[(x+s*r*.418*k,y-r*(.986-.096*k*k),z+.003,.095*r)
                        for x,y,z,r in locks]
                mane.cord(shine if j==0 and k==1 else hair,strand,n=6,per=5)
        # A slim braided accent is distinct on each of the three profiles.
        for phase in angles(3):
            cord=[]
            for u in between(0,1,34):
                a=u*23+phase
                x=s*(.026+.131*sin(1.5*u)+.005*cos(a))
                y=-.115+.141*u*u+.0046*sin(a)
                z=.147-.126*u*u+.006*cos(a)
                cord.append((x,y,z,.0045))
            mane.cord(shine if variation==2 else hair,cord,n=6,per=1)
    # A pair of gilded stalks of laurel meet above the forehead.
    for s in (-1,1):
        points=[]
        for a in between(.03,1.4,16):
            x = .152*s*sin(a)
            y = -.131*cos(a)
            z = .066+.059*sin(a)
            points.append((x,y,z,.0031))
        mane.cord(shine,points,n=7,per=1)
        for k in range(6):
            x,y,z,_=points[1+2*k]
            mane.oval(shine,(x,y,z+.008),(.006,.0045,.015),
                      rotation=(.17,s*.46,s*k*.116),n=10,m=5)
    mane.oval(gold,(0,-.13,.07),(.009,.008,.011),n=12,m=7)
    mane.finish("Portrait • waved hair, ears and laurel",skull)


def jets(parent, mouth, variant):
    """A narrowing ballistic fall breaks into fine beads against the curved stone."""
    drops = Carving()
    flow = Spray()
    def pour(u):
        # After leaving the lip, the vertical speed increases under gravity.
        # Let all three jets meet the convex shoulder at the same elevation.
        x = mouth.x*(1-.86*u)
        y = mouth.y-(.877+mouth.y)*u
        z = mouth.z-.266*u-(mouth.z+base-1.211-.266)*u*u
        return Vector((x,y,z))

    def stream_width(u):
        # The thinning stream broadens again as it entrains air.
        return .059/sqrt(1+5.2*u)+.014*u**2+.0026*sin(30*u)

    end = pour(1)
    # Extend the water under the amphora lip so its opening reads in close-up.
    surface = [[mouth+Vector((.048*cos(a),.074,.063+.045*sin(a))) for a in angles(26)]]
    for u in between(0,1,100):
        point = pour(u)
        radius = stream_width(u)
        row=[]
        tan = (pour(u+.003)-pour(u-.003)).normalized()
        across = tan.cross(Vector((1,0,0))).normalized()
        left = across.cross(tan)
        for a in angles(26):
            r = radius*(1+.085*sin(5*a+30*u)+.106*sin(8*a+9*u))
            row.append(point+r*(cos(a)*left+sin(a)*across))
        surface.append(row)
    drops.put(water,surface)
    for i in range(10):
        tangent = rng.random()*tau
        fil=[]
        for t in between(.027+rng.random()*.5,1,41):
            angle = tangent+.4*sin(t*20+i)
            offset = stream_width(t)+.009*(t**4)
            v = pour(t) + Vector((cos(angle),sin(angle),0))*offset
            fil.append((*v,.0026+.0022*sin(29*t+i)))
        drops.cord(spray if i<3 else water,fil,n=5,per=1)
    for _ in range(94):
        t=1-rng.random()**2*.675
        r=rng.uniform(.04,.079)
        a=rng.uniform(0,tau)
        point=pour(t)+Vector((r*cos(a),r*sin(a),0))
        size=rng.uniform(.002,.008)
        start = pour(0)+Vector((r*cos(a),r*sin(a),0))
        flow.bead(drops,water,point,(size,size,size*rng.uniform(1.3,4.)),t,
                  start,(-.86*mouth.x,-(.877+mouth.y),-.266),mouth.z+base-1.211-.266,5,4)
    # A fan of spray ricochets from the stone. Droplets share a parabolic
    # trajectory, with the heaviest ones falling from the lower tangent.
    for k in range(277):
        a=rng.uniform(-1.37,1.37)
        t=rng.random()**1.7
        length=rng.uniform(.1,.405)
        rise=rng.uniform(-.075,.674)
        h=rise*t-.757*t*t
        p=end+Vector((length*t*sin(a),-.044-length*t*cos(a),h))
        p.x+=rng.gauss(0,.041)
        size=rng.uniform(.002,.019)*(1-.71*t)
        shift=p.x-end.x-length*t*sin(a)
        flow.bead(drops,water if k%3==0 else spray,p,(size,size,1.41*size),t,
                  end+Vector((shift,-.044,0)),(length*sin(a),-length*cos(a),rise),.757,6,4)
    for i in range(9):
        angle=rng.uniform(-1.18,1.18)
        h=rng.uniform(.01,.242)
        ribbon=[]
        for t in between(.13,.79,9):
            p=end+Vector((.236*t*sin(angle),-.217*t*cos(angle),h*t-.281*t*t))
            ribbon.append((*p,.009*(1-t)))
        drops.cord(water,ribbon,n=6,per=1)
    # The water clings to the vase down to its widest radius, then breaks up.
    for i in range(19):
        direction=atan2(end.y,end.x)+rng.gauss(0,.058)
        line=[]
        width=rng.uniform(.003,.012)
        for r,h in reversed(POT):
            if .86<h<1.224:
                t=direction+.047*sin(6*h+variant+i*1.1)*(1.21-h)
                r+=.004+rng.uniform(-.003,.003)
                line.append((r*cos(t),r*sin(t),h-base,width))
        drops.cord(water,line,n=7,per=1)
        source=Vector(line[-1][:3])
        for j in range(5):
            h=rng.uniform(.535,.87)
            p=source+Vector((rng.uniform(-.011,.011),rng.uniform(-.016,0),h-base-source.z))
            flow.bead(drops,water,p,(width*.78,width*.78,width*rng.uniform(1,3)),(.87-h)/.335,
                      (p.x,p.y,.868-base),(0,-.016,-.027),.323,5,4)
        if i%3==0:
            drops.torus(spray,.023+.022*(i%4),.527-base,.0017,
                        n=23,m=5,origin=(source.x,source.y,0))
    flow.animate(drops.finish("Water • gravity jet, mist and rivulets",parent),(mouth,base,variant))


plinth()
reflecting_pool()
for i in range(3):
    statue = anchor(f"Bearer 0{i+1}",origin,(0,0,base),tau*i/3)
    gown(statue,i)
    arms(statue)
    portrait(statue,i)
    mouth = amphora(statue)
    jets(statue,mouth,i)

# Optional macro lens for the campus camera sheet.
STUDIES = [
    ("silver", "Silver  /  Water bearer", (.73,83.8,3.75), (.02,86.68,3.85),46)
]
