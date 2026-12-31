"""Roof collections, material palette and reusable metalwork."""

from itertools import pairwise
from math import cos, pi, sin, tau
from random import Random

import bpy
from craft import Mesh, collection, instance, ivory, mat
from mathutils import Euler, Vector
from teaching.school import roofs

crown = collection("01   /   Lantern and suspended bell", roofs)
edging = collection("02   /   Gutters, rainwater heads and flashing", roofs)
plant = collection("03   /   Roof plant and services", roofs)
east = collection("04   /   Stair pavilion and roof walk", roofs)
terrace = collection("05   /   West reading terrace", roofs)
plants = collection("06   /   Terrace planting", roofs)

weathered = mat("Roof • blue-grey zinc", "7e9ba7", 0.37, 0.62, grain=7, other="b3c4c7", bump=0.001)
brushed = mat("Roof • brushed nickel", "b2c5cd", 0.28, 0.75, grain=121, other="d2d7dc", bump=0.00014)
patina = mat("Roof • weathered copper", "286563", 0.43, 0.54, grain=7, other="5b8874", bump=0.002)
felt = mat("Roof • bituminous edge", "393d43", 0.64, grain=233, other="646763", bump=0.0009)
gabion = mat("Roof • charcoal grate", "2c3441", 0.56, 0.4)
rope = mat("Belfry • twisted hemp", "ad7e45", 0.67, grain=120, other="e3c786", bump=0.0014)
beech = mat("Terrace • honey chestnut", "8a4827", 0.43, grain=9, other="c89051", bump=0.00057)
canvas = mat("Terrace • sunbleached canvas", "fff8e8", 0.68, grain=230, other="e8dcc5", bump=0.0004)
blue = mat("Terrace • pool blue", "276580", 0.51, grain=280, other="308991", bump=0.0004)
lacquer = mat("Terrace • green lacquer", "164d49", 0.33, 0.23)
soil = mat("Garden • potting mix", "462f24", 0.87, grain=86, other="6b4931", bump=0.004)
greens = [
    mat(f"Roof garden • foliage {i + 1}", color, 0.56, grain=34, other=c, bump=0.0009)
    for i, (color, c) in enumerate(
        [("2c6132", "53823c"), ("598339", "94ab4d"), ("246141", "599451"), ("619a56", "b3c655")]
    )
]
petals = [
    mat("Terrace • " + n, c, 0.54) for n, c in [("salvia", "7365b3"), ("geranium", "e86f65"), ("oxeye", "fffaea")]
]
flagstones = [
    mat(f"Roof walk • precast slab {i + 1}", c, 0.54, grain=12, other="dbc9ac", bump=0.0018)
    for i, c in enumerate(("b1a188", "b2a995", "bda78f", "b6aa92"))
]

rng = Random(76253)
stock = {}


def unit(coll, key, name, pos, angle=0, draw=None, bevel=0):
    if key in stock:
        return instance(stock[key], name, pos, angle, coll)
    g = Mesh()
    draw(g)
    stock[key] = g.finish(name, coll, pos, angle, bevel)
    return stock[key]


def letters(coll, text, pos, size, m=ivory, rot=0):
    font = bpy.data.curves.new("Roof lettering", "FONT")
    font.body = text
    font.size = size
    font.align_x = "CENTER"
    font.align_y = "CENTER"
    font.extrude = 0.002
    font.materials.append(m)
    o = bpy.data.objects.new("Roof   /   " + text, font)
    coll.objects.link(o)
    o.location = pos
    o.rotation_euler = (pi / 2, 0, rot)


def bend(g, m, pts, r, sides=10):
    for a, b in pairwise(pts):
        g.rod(m, a, b, r, sides)


def turn_group(g, start, point, rot):
    p = Vector(point)
    matrix = Euler(rot).to_matrix()
    g.v[start:] = [p + matrix @ Vector(pos) for pos in g.v[start:]]


def torus(g, m, x, y, z, r, t, n=32):
    verts = []
    for i in range(n):
        a = tau * i / n
        for j in range(8):
            b = tau * j / 8
            verts.append((x + cos(a) * (r + t * cos(b)), y + sin(a) * (r + t * cos(b)), z + t * sin(b)))
    faces = [
        (8 * i + j, 8 * ((i + 1) % n) + j, 8 * ((i + 1) % n) + (j + 1) % 8, 8 * i + (j + 1) % 8)
        for i in range(n)
        for j in range(8)
    ]
    g.add(m, verts, faces, True)
