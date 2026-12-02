.pragma library

// A wireframe model of the Logitech G604's shell for the rotating schematic.
//
// Units are half millimetres: x runs left to right across the top view, y
// front (0) to back (260 = 130 mm), z is height above the desk (88 = 44 mm).
//
// The tables below were measured from the G604-only photos in TechPowerUp's
// review (Shape & Dimensions page, and the underside on the Feet page): each
// photo's silhouette was cut out against its white background, traced row by
// row or column by column, and scaled to the measured 129.6 mm length and
// 43.8 mm height. The side photos give the height profile (the left and right
// shots agree to about 1 mm), the underside gives the footprint, the front
// photo places the wheel line, and the back photo gives the cross-section's
// character. Only the measured numbers are kept; no image is included.
//
// The shell is lofted from cross-sections along its length: a steep left wall
// with a flat top edge, a raised thumb ledge standing out from it mid-length,
// and a right side that overhangs a narrower base and rolls into the top.

var LENGTH = 260
var H = 88
// The body's long axis; the crown runs beside it (see CROWN).
var AXIS_X = 100
// The camera turns about this x.
var MODEL_X = 88
var LEVELS = 9

// Crown height along the body (average of the left and right side photos).
var HEIGHT = [[0, 32.5], [10, 39.8], [20, 46.7], [30, 52.8], [40, 59.0], [50, 65.9], [60, 71.8], [70, 75.7], [80, 77.4], [90, 79.6], [100, 82.8], [110, 85.4], [120, 86.9], [130, 87.2], [140, 87.4], [150, 87.2], [160, 86.7], [170, 85.7], [180, 84.2], [190, 82.0], [200, 79.1], [210, 75.4], [220, 70.8], [230, 65.0], [240, 57.5], [250, 46.7], [260, 33.1]]

// Left wall half width from the crown (footprint minus the thumb ledge).
var WALL_L = [[0, 10.2], [10, 25.8], [20, 37.6], [30, 47.9], [40, 54.7], [50, 57.8], [60, 59.8], [70, 61.6], [80, 66.8], [90, 65.4], [100, 63.6], [110, 61.5], [120, 59.3], [130, 57.0], [140, 54.7], [150, 52.4], [160, 50.4], [170, 48.6], [180, 47.1], [190, 46.1], [200, 45.5], [210, 40.7], [220, 36.3], [230, 30.9], [240, 24.6], [250, 15.3], [260, -8.4]]

// How far the thumb ledge stands out beyond the left wall.
var LEDGE_L = [[0, 0], [10, 0], [20, 0], [30, 0], [40, 0], [50, 0], [60, 0], [70, 0], [80, 0], [90, 10.8], [100, 23.8], [110, 32.3], [120, 35.6], [130, 36.1], [140, 35.4], [150, 34.0], [160, 31.3], [170, 23.3], [180, 12.6], [190, 5.0], [200, 0], [210, 0], [220, 0], [230, 0], [240, 0], [250, 0], [260, 0]]

// Right half width from the crown, at the side's widest point.
var WIDTH_R = [[0, -0.8], [10, 24.2], [20, 37.1], [30, 43.4], [40, 46.5], [50, 48.1], [60, 49.3], [70, 51.4], [80, 53.9], [90, 56.8], [100, 60.1], [110, 63.6], [120, 66.9], [130, 69.9], [140, 73.0], [150, 75.1], [160, 76.4], [170, 77.0], [180, 76.5], [190, 74.4], [200, 71.5], [210, 67.8], [220, 63.1], [230, 57.4], [240, 50.5], [250, 40.7], [260, 16.7]]

// Crown offset from the body axis (+ right): on the wheel line at the front, drifting toward the thumb side at the back.
var CROWN = [[0, 3.2], [10, 3.2], [20, 3.2], [30, 3.2], [40, 3.2], [50, 3.2], [60, 3.2], [70, 3.1], [80, 2.6], [90, 1.7], [100, 0.4], [110, -1.2], [120, -2.9], [130, -4.7], [140, -6.5], [150, -8.2], [160, -9.8], [170, -11.1], [180, -12.0], [190, -12.5], [200, -12.6], [210, -12.6], [220, -12.6], [230, -12.6], [240, -12.6], [250, -12.6], [260, -12.6]]

// Right side extent through its height, as a fraction of its widest (back photo;
// the base raised to where the underside shows the feet).
var PROFILE_R = [[0.0, 0.76], [0.05, 0.84], [0.1, 0.88], [0.15, 0.902], [0.2, 0.924], [0.25, 0.919], [0.3, 0.919], [0.35, 0.941], [0.4, 0.973], [0.45, 0.985], [0.5, 0.974], [0.55, 0.949], [0.6, 0.923], [0.65, 0.895], [0.7, 0.869], [0.75, 0.84], [0.8, 0.798], [0.85, 0.726], [0.9, 0.602], [0.95, 0.37], [1.0, 0.0]]

// Left wall extent through its height, as a fraction of WALL_L (back photo):
// feet near the edge at the base, near-vertical, and a sharp edge into a flat
// top.
var PROFILE_L = [[0, 0.82], [0.05, 0.9], [0.1, 0.96], [0.15, 1], [0.85, 1], [0.9, 0.98],
                 [0.95, 0.9], [0.98, 0.7], [1, 0.3]]
// The thumb wing rises from the desk (it has its own foot, per the underside
// photo) to a rest about 38% of the way up, then meets the wall.
var PROFILE_LEDGE = [[0, 0.8], [0.08, 0.92], [0.18, 1], [0.34, 1], [0.4, 0.75], [0.45, 0.35],
                     [0.5, 0.1], [0.55, 0], [1, 0]]

// Positions measured on the side photos, as fractions of the length.
var WHEEL = [0.15, 0.31]
var TOGGLE = [0.33, 0.45]
var BUTTON_SEAM = 0.44
var COVER_SEAM = 0.81
var DPI_UP = [0.19, 0.30]
var DPI_DOWN = [0.30, 0.43]

// Hotspots on the top shell, filled in by build(): "crown" places x from the
// crown line, "left" from the left edge, "rightFrac" across the right side.
var TOP_NODES = [
  { index: 0, left: 0.5, t: 0.2 },
  { index: 1, rightFrac: 0.45, t: 0.2 },
  { index: 2, crown: 0, t: 0.23 },
  { index: 11, crown: -15, t: 0.23 },
  { index: 12, crown: 15, t: 0.23 },
  { index: 10, edge: 7, t: 0.245 },
  { index: 9, edge: 7, t: 0.365 }
]

// Thumb keys on the left wall (left side photo): columns at 30–71% of the
// length, rows centred 27 mm and 32.8 mm up. The upper row (G9 G8 G7)
// runs front to back.
var SIDE_KEYS = [
  { index: 8, t: 0.365, z: 65.5 }, { index: 7, t: 0.50, z: 65.5 }, { index: 6, t: 0.64, z: 65.5 },
  { index: 5, t: 0.365, z: 54 }, { index: 4, t: 0.50, z: 54 }, { index: 3, t: 0.64, z: 54 }
]
var KEY_LENGTH = 31
var KEY_HEIGHT = 11

// Smooth interpolation through control points (Catmull–Rom, clamped ends).
function curve(points, t) {
  var n = points.length
  if (t <= points[0][0]) return points[0][1]
  if (t >= points[n - 1][0]) return points[n - 1][1]
  var i = 0
  while (i < n - 2 && t > points[i + 1][0]) i++
  var p0 = points[Math.max(0, i - 1)], p1 = points[i], p2 = points[i + 1], p3 = points[Math.min(n - 1, i + 2)]
  var span = p2[0] - p1[0]
  var u = (t - p1[0]) / span
  var m1 = (p2[1] - p0[1]) / Math.max(1e-6, p2[0] - p0[0]) * span
  var m2 = (p3[1] - p1[1]) / Math.max(1e-6, p3[0] - p1[0]) * span
  var u2 = u * u, u3 = u2 * u
  return (2 * u3 - 3 * u2 + 1) * p1[1] + (u3 - 2 * u2 + u) * m1 + (-2 * u3 + 3 * u2) * p2[1] + (u3 - u2) * m2
}

function heightAt(y) { return Math.max(0, curve(HEIGHT, y)) }
function crownX(y) { return AXIS_X + curve(CROWN, y) }
function wallL(y) { return Math.max(0, curve(WALL_L, y)) }
function ledgeL(y) { return Math.max(0, curve(LEDGE_L, y)) }
function widthR(y) { return Math.max(0, curve(WIDTH_R, y)) }
function fraction(table, s) { return Math.max(0, Math.min(1, curve(table, Math.max(0, Math.min(1, s))))) }

// The shell's left and right edges at length y and height z.
function leftX(y, z) {
  var s = z / Math.max(1e-6, heightAt(y))
  return crownX(y) - wallL(y) * fraction(PROFILE_L, s) - ledgeL(y) * fraction(PROFILE_LEDGE, s)
}
function rightX(y, z) {
  var s = z / Math.max(1e-6, heightAt(y))
  return crownX(y) + widthR(y) * fraction(PROFILE_R, s)
}

// Height of the top surface above (x, y): the highest z whose cross-section
// still reaches x.
function surfaceZ(x, y) {
  var h = heightAt(y)
  var c = crownX(y)
  for (var i = 100; i >= 0; i--) {
    var z = h * i / 100
    if (x >= c ? rightX(y, z) >= x : leftX(y, z) <= x) return z
  }
  return 0
}

function drape(points, lift) {
  var out = []
  for (var i = 0; i < points.length; i++)
    out.push([points[i][0], points[i][1], surfaceZ(points[i][0], points[i][1]) + (lift || 0)])
  return out
}

// A capsule following the crown line, `half` units either side of it.
function crownCapsule(t0, t1, half, offset, steps) {
  var y0 = t0 * LENGTH, y1 = t1 * LENGTH
  var pts = []
  for (var i = 0; i <= steps; i++) { var a = Math.PI + Math.PI * i / steps; pts.push([crownX(y0 + half) + offset + half * Math.cos(a), y0 + half + half * Math.sin(a)]) }
  for (var j = 0; j <= steps; j++) { var b = Math.PI * j / steps; pts.push([crownX(y1 - half) + offset + half * Math.cos(b), y1 - half + half * Math.sin(b)]) }
  return pts
}

function crownLine(t0, t1, steps) {
  var pts = []
  for (var i = 0; i <= steps; i++) { var y = (t0 + (t1 - t0) * i / steps) * LENGTH; pts.push([crownX(y), y]) }
  return pts
}

// A seam across the top at fraction t, bowed `bow` units (+ toward the back).
function seam(t, bow, steps) {
  var y0 = t * LENGTH, pts = []
  var xl = leftX(y0, heightAt(y0) * 0.93) + 2, xr = rightX(y0, heightAt(y0) * 0.6) - 2
  for (var i = 0; i <= steps; i++) {
    var x = xl + (xr - xl) * i / steps
    var u = 2 * (x - xl) / Math.max(1, xr - xl) - 1
    pts.push([x, y0 + bow * (1 - u * u)])
  }
  return pts
}

// A key on the top-left edge, from the edge `inset` units in, `depth` deep.
function edgeKey(t0, t1, inset, depth) {
  var pts = [], steps = 6
  function edge(y) { return leftX(y, heightAt(y) * 0.93) }
  for (var i = 0; i <= steps; i++) { var y = (t0 + (t1 - t0) * i / steps) * LENGTH; pts.push([edge(y) + inset, y]) }
  for (var j = steps; j >= 0; j--) { var y2 = (t0 + (t1 - t0) * j / steps) * LENGTH; pts.push([edge(y2) + inset + depth, y2]) }
  return pts
}

// The y range where the shell is taller than z (it rises to one plateau).
function spanAbove(z) {
  var first = -1, last = -1
  for (var y = 0; y <= LENGTH; y += 1) {
    if (heightAt(y) > z) { if (first < 0) first = y; last = y }
  }
  return first < 0 ? null : [first, last]
}

// Everything the schematic draws, in 3D design units.
function build() {
  var rings = []
  for (var k = 0; k < LEVELS; k++) {
    var z = H * 0.97 * k / (LEVELS - 1)
    var span = spanAbove(z)
    if (!span) continue
    var stations = 44
    var right = [], left = []
    for (var s = 0; s <= stations; s++) {
      var y = span[0] + (span[1] - span[0]) * s / stations
      right.push([rightX(y, z), y, z])
      left.push([leftX(y, z), y, z])
    }
    left.reverse()
    rings.push({ level: k, z: z, points: right.concat(left) })
  }

  // Cross-section ribs, from the left base over the crown to the right base.
  var ribs = []
  var ribTs = [0.03, 0.1, 0.19, 0.28, 0.37, 0.46, 0.55, 0.64, 0.73, 0.82, 0.9, 0.96]
  for (var r = 0; r < ribTs.length; r++) {
    var ry = ribTs[r] * LENGTH, h = heightAt(ry)
    var rib = [], steps = 16
    for (var a = 0; a <= steps; a++) { var za = h * a / steps; rib.push([leftX(ry, za), ry, za]) }
    for (var b = steps - 1; b >= 0; b--) { var zb = h * b / steps; rib.push([rightX(ry, zb), ry, zb]) }
    ribs.push(rib)
  }
  var crown = []
  for (var cy = 0; cy <= LENGTH; cy += 8) crown.push([crownX(cy), cy, heightAt(cy) + 0.5])
  ribs.push(crown)

  var features = [
    { id: "wheel", index: 2, closed: true, points: drape(crownCapsule(WHEEL[0], WHEEL[1], 8, 0, 6), 0.8) },
    { id: "toggle", index: -1, closed: true, points: drape(crownCapsule(TOGGLE[0], TOGGLE[1], 6, 0, 4), 0.8) },
    { id: "dpiUp", index: 10, closed: true, points: drape(edgeKey(DPI_UP[0], DPI_UP[1], 2, 11), 0.8) },
    { id: "dpiDown", index: 9, closed: true, points: drape(edgeKey(DPI_DOWN[0], DPI_DOWN[1], 2, 11), 0.8) },
    { id: "splitFront", index: -1, closed: false, points: drape(crownLine(0.005, WHEEL[0], 6), 0.6) },
    { id: "buttons", index: -1, closed: false, points: drape(seam(BUTTON_SEAM, 5, 18), 0.6) },
    { id: "cover", index: -1, closed: false, points: drape(seam(COVER_SEAM, -12, 18), 0.6) }
  ]

  var nodes = []
  for (var n = 0; n < TOP_NODES.length; n++) {
    var tn = TOP_NODES[n]
    var ny = tn.t * LENGTH
    var top = heightAt(ny)
    var nx
    if (tn.edge !== undefined) nx = leftX(ny, top * 0.93) + tn.edge
    else if (tn.left !== undefined) nx = crownX(ny) - (crownX(ny) - leftX(ny, top * 0.93)) * tn.left
    else if (tn.rightFrac !== undefined) nx = crownX(ny) + widthR(ny) * tn.rightFrac
    else nx = crownX(ny) + tn.crown
    nodes.push({ index: tn.index, point: [nx, ny, surfaceZ(nx, ny) + 1.2] })
  }

  var keys = []
  for (var q = 0; q < SIDE_KEYS.length; q++) {
    var key = SIDE_KEYS[q]
    var yc = key.t * LENGTH
    var y0 = yc - KEY_LENGTH / 2, y1 = yc + KEY_LENGTH / 2
    var z1 = Math.min(key.z + KEY_HEIGHT / 2, Math.min(heightAt(y0), heightAt(y1)) - 4)
    var z0 = z1 - KEY_HEIGHT
    var corners = [
      [leftX(y0, z0) - 1.5, y0, z0], [leftX(y1, z0) - 1.5, y1, z0],
      [leftX(y1, z1) - 1.5, y1, z1], [leftX(y0, z1) - 1.5, y0, z1]
    ]
    var cx = 0, cz = 0
    for (var c = 0; c < 4; c++) { cx += corners[c][0] / 4; cz += corners[c][2] / 4 }
    keys.push({ index: key.index, corners: corners, center: [cx, yc, cz] })
  }
  return { rings: rings, meridians: ribs, features: features, nodes: nodes, keys: keys }
}

// A camera turned `yaw` degrees about the shell's long axis (0 = top view,
// 90 = left side) and tilted `pitch` degrees toward the viewer, centred on
// (pivotX, pivotY) in pixels at `unit` pixels per design unit.
function camera(yaw, pitch, unit, pivotX, pivotY, distance) {
  var a = yaw * Math.PI / 180, b = pitch * Math.PI / 180
  return { cy: Math.cos(a), sy: Math.sin(a), cp: Math.cos(b), sp: Math.sin(b),
           unit: unit, px: pivotX, py: pivotY, dist: Math.max(1, distance) }
}

// [screen x, screen y, depth toward the viewer in pixels].
function project(p, cam) {
  var X = (p[0] - MODEL_X) * cam.unit
  var Y = (p[1] - LENGTH / 2) * cam.unit
  var Z = (p[2] - H / 2) * cam.unit
  var x1 = X * cam.cy + Z * cam.sy
  var z1 = -X * cam.sy + Z * cam.cy
  var y2 = Y * cam.cp - z1 * cam.sp
  var z2 = Y * cam.sp + z1 * cam.cp
  var s = cam.dist / Math.max(1, cam.dist - z2)
  return [cam.px + x1 * s, cam.py + y2 * s, z2]
}

function projectAll(points, cam) {
  var out = []
  for (var i = 0; i < points.length; i++) out.push(project(points[i], cam))
  return out
}

// How squarely the top shell (0) or the left wall (1) faces the viewer, 0..1.
function facingTop(cam) { return Math.max(0, cam.cy * cam.cp) }
function facingSide(cam) { return Math.max(0, cam.sy * cam.cp) }

// Resistance past the ends of a drag range.
function rubber(value, low, high) {
  if (value < low) return low - (low - value) / (1 + (low - value) / 40)
  if (value > high) return high + (value - high) / (1 + (value - high) / 40)
  return value
}
