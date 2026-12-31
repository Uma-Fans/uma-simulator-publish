# Generated from campus-venues.json by sbt generateApi.
extends RefCounted

const DATA := {
  "current": 1,
  "layouts": {
    "1": {
      "version": 1,
      "units": "metres",
      "frame": "Godot world XZ, Y up",
      "unitsPerMetre": 1000,
      "sprint": {
        "entrance": {"id": "south.entrance", "x": -56, "y": 0.077, "z": -245.25},
        "marks": [
          {"id": "south.lane.00", "x": -50, "y": 0.052, "z": -245.25},
          {"id": "south.lane.01", "x": -30, "y": 0.052, "z": -245.25},
          {"id": "south.lane.02", "x": -10, "y": 0.052, "z": -245.25},
          {"id": "south.lane.03", "x": 10, "y": 0.052, "z": -245.25},
          {"id": "south.lane.04", "x": 30, "y": 0.052, "z": -245.25},
          {"id": "south.lane.05", "x": 50, "y": 0.052, "z": -245.25}
        ],
        "offsets": [0, -1.05, 0, 1.05, 0, -1.05],
        "hurdles": ["south.lane.02", "south.lane.04"],
        "halfWidth": 2.25,
        "clearance": 0.49,
        "startTolerance": 0.45,
        "endTolerance": 0.22,
        "backstep": 0.65,
        "lanePadding": 0.03,
        "motion": {"speed": 20.0, "minY": -0.05, "maxY": 1.15, "step": 0.05, "radius": 0.85}
      },
      "pool": {
        "entrance": {"id": "pool.entrance", "x": 144, "y": 1.73, "z": -41.5},
        "basin": {"id": "pool.basin", "x": 144, "y": 0, "z": -57},
        "edge": {"id": "pool.edge", "x": 144, "y": 1.661, "z": -44},
        "marks": [
          {"id": "pool.buoy.00", "x": 142.75, "y": 1.535, "z": -47},
          {"id": "pool.buoy.01", "x": 142.75, "y": 1.535, "z": -54},
          {"id": "pool.buoy.02", "x": 142.75, "y": 1.535, "z": -61},
          {"id": "pool.buoy.03", "x": 142.75, "y": 1.535, "z": -67},
          {"id": "pool.buoy.04", "x": 142.75, "y": 1.535, "z": -57},
          {"id": "pool.buoy.05", "x": 142.75, "y": 1.535, "z": -47}
        ],
        "offsets": [0, 0.38, -0.38, 0, 0.38, 0],
        "bounds": {"minX": 137.2, "maxX": 150.8, "minZ": -68.8, "maxZ": -45.2},
        "tolerance": 0.04,
        "motion": {"speed": 3.6, "minY": -0.25, "maxY": 1.25, "step": 0.05, "radius": 0.9}
      },
      "cycle": {
        "marks": [
          {"id": "east.ring.00", "x": 49, "y": 0.08, "z": -42},
          {"id": "east.ring.01", "x": 69, "y": 0.08, "z": -43},
          {"id": "east.ring.02", "x": 78, "y": 0.08, "z": -33},
          {"id": "east.ring.03", "x": 71, "y": 0.08, "z": -15},
          {"id": "east.ring.04", "x": 55, "y": 0.08, "z": -20},
          {"id": "east.ring.05", "x": 55, "y": 0.08, "z": -41}
        ],
        "bounds": {"minX": 32, "maxX": 90, "minZ": -48, "maxZ": -7},
        "tolerance": 0.04,
        "motion": {"speed": 8.25, "minY": -0.34, "maxY": 0.55, "step": 0.34, "radius": 1.9}
      },
      "football": {
        "entrance": {"id": "west.entrance", "x": -149.5, "y": 0.055, "z": -36},
        "goal": {"id": "west.goal", "x": -165.5, "y": 0, "z": -36},
        "ball": {"id": "west.ball", "x": -148.42, "y": 0.135, "z": -56.587},
        "spots": [
          {"id": "west.spot.00", "x": -156.5, "y": 0.136, "z": -36},
          {"id": "west.spot.01", "x": -157.5, "y": 0.136, "z": -39.6},
          {"id": "west.spot.02", "x": -155.5, "y": 0.136, "z": -33.3},
          {"id": "west.spot.03", "x": -157.3, "y": 0.136, "z": -37.9},
          {"id": "west.spot.04", "x": -155.1, "y": 0.136, "z": -35.2}
        ],
        "zones": [-2.38, 0, 2.38, -2.38, 2.38],
        "halfWidth": 3.56,
        "height": 2.37,
        "startTolerance": 0.15,
        "endTolerance": 0.23,
        "motion": {"speed": 12.5, "minY": 0, "maxY": 2.7, "step": 0.05, "radius": 0.82}
      },
      "library": {
        "entrance": {"id": "library.entrance", "x": -31.69, "y": 0.13, "z": -118.9},
        "aisleX": -32,
        "markerToleranceMm": 90,
        "heightTolerance": 0.08,
        "contact": 0.69,
        "reachPadding": 0.06,
        "shelves": [
          {"id": "library.ground.shelf.00", "x": -31.12, "y": 1.11, "z": -123.34},
          {"id": "library.ground.shelf.01", "x": -31.12, "y": 1.11, "z": -124.48},
          {"id": "library.ground.shelf.02", "x": -31.12, "y": 1.11, "z": -125.94},
          {"id": "library.ground.shelf.03", "x": -31.16, "y": 1.11, "z": -128.51},
          {"id": "library.ground.shelf.04", "x": -31.15, "y": 1.11, "z": -129.7},
          {"id": "library.ground.shelf.05", "x": -31.11, "y": 1.11, "z": -131.11}
        ],
        "motion": {"speed": 11, "minY": 0, "maxY": 0.35, "step": 0.05, "radius": 1.31}
      }
    }
  }
}
const CURRENT: Dictionary = DATA.layouts["1"]
