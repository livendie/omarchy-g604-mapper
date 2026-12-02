// Tests for Model.js and Geometry.js. Run with:  node tests/test_js.cjs
// QML's `.pragma library` line is dropped so plain Node can load the files.
const fs = require("fs")
const path = require("path")
const vm = require("vm")
const assert = require("assert")
const same = (a, b, m) => assert.strictEqual(JSON.stringify(a), JSON.stringify(b), m)

function load(file) {
  const src = fs.readFileSync(path.join(__dirname, "..", file), "utf8").replace(/^\.pragma library\s*$/m, "")
  const ctx = {}
  vm.createContext(ctx)
  vm.runInContext(src, ctx)
  return ctx
}

const M = load("Model.js")
const t = k => k, f = (k, a) => k + "(" + a + ")"
const copy = M.comboMapping([M.KEY.C, M.KEY.LEFTCTRL])
same(copy.value, [[1, 29], [1, 46], [2, 46], [2, 29]])
same(M.macroCombo(copy.value), [29, 46])
assert.strictEqual(M.mappingLabel(copy, t, f), "Ctrl + C")
assert.strictEqual(M.mappingLabel({ type: 4, value: [[1, 30], [3, 50], [2, 30]] }, t, f), "action.macro(3)")
assert.ok(M.sameMapping({ type: 3, value: 164 }, M.comboMapping([164])))
same(M.fitMapping(M.comboMapping([164]), [0, 1, 2, 3]), { type: 3, value: 164 })
assert.strictEqual(M.categoryOf({ type: 3, value: 164 }), "media")
assert.strictEqual(M.categoryOf({ type: 2, value: M.SPECIAL.dpiUp }), "dpi")
assert.strictEqual(M.categoryOf(M.comboMapping([125, 17])), "keyboard")
same(M.heldModifiers(0x04000000 | 0x02000000), [29, 42])
assert.strictEqual(M.evdevFromScanCode(46 + 8), 46)
assert.strictEqual(M.keyName(30), "A")
assert.ok(!M.supports(M.catalog()[1].actions[0], [0, 1, 2, 3]))
console.log("Model.js ok")

const G = load("Geometry.js")
const g = G.build()
// Proportions from the published size: 130 mm long, about 61 mm at its
// widest, 9 mm at the front and 43.8 mm at the peak, in half millimetres.
let xmin = 1e9, xmax = -1e9
for (const p of g.rings[0].points) { xmin = Math.min(xmin, p[0]); xmax = Math.max(xmax, p[0]) }
assert.ok(xmax - xmin > 112 && xmax - xmin < 132, "widest point near 61 mm, got " + (xmax - xmin) / 2 + " mm")
assert.ok(Math.abs(G.heightAt(0) - 18) < 1 && Math.abs(Math.max(...Array.from({ length: 261 }, (_, y) => G.heightAt(y))) - 88) < 1.5, "front and peak heights")
let peakY = 0
for (let y = 0; y <= 260; y++) if (G.heightAt(y) > G.heightAt(peakY)) peakY = y
assert.ok(peakY > 140 && peakY < 200, "peak sits behind the middle")
assert.ok(G.surfaceZ(G.CX, peakY) > 86 && G.surfaceZ(G.CX + 58, peakY) < 25, "top rolls off to the edges")
assert.ok(G.leftX(130, 60) < G.CX - 40 && G.rightX(130, 60) < G.CX + 50, "left wall steeper than the right")
for (const k of g.keys) {
  assert.ok(k.center[0] < G.CX - 40, "thumb keys sit on the left wall")
  for (const c of k.corners) assert.ok(c[2] <= G.heightAt(c[1]), "keycaps stay below the top edge")
}
assert.strictEqual(g.rings.length, G.LEVELS)
const side = G.camera(90, 0, 1, 0, 0, 1e9)
const top = G.camera(0, 0, 1, 0, 0, 1e9)
assert.ok(G.project(g.keys[0].center, side)[2] > 0, "left wall faces the viewer at 90 degrees")
assert.ok(G.project([G.CX, peakY, G.H], side)[0] > G.project(g.keys[0].center, side)[0], "top shell is to the right from the side")
assert.ok(G.project([G.CX, peakY, G.H], top)[2] > G.project([G.CX, peakY, 0], top)[2], "top is nearer from above")
assert.ok(G.facingTop(top) === 1 && G.facingSide(side) > 0.99)
assert.strictEqual(G.rubber(50, 0, 90), 50)
assert.ok(G.rubber(150, 0, 90) < 120 && G.rubber(-60, 0, 90) > -40, "drag resists past the ends")
console.log("Geometry.js ok")
