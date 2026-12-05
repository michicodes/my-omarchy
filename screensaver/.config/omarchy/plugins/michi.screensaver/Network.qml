import QtQuick
import qs.Commons

// The particles.js setup from michi.codes (drift, links within 150px, a click
// pushes new particles), made to run on its own: particles flash in, in small
// bursts at random spots, and slowly burn off, so the screen stays about as
// full as it starts. A third of them are Rosa, and each sits at a depth, so
// close ones are bigger, brighter and glow.
//
// wallpaper: false is the screensaver (any input leaves); true is the desktop
// background (a click adds a burst).
Item {
  id: root

  signal dismissed()

  property bool wallpaper: false
  property bool running: true

  readonly property color teal: Color.accent
  readonly property color rosa: "#F74F9E"
  readonly property real rosaShare: 1 / 3
  readonly property real density: 140        // per 800x800 (the site has 30)
  readonly property real linkDistance: 150
  readonly property real speed: 2            // particles.js: move.speed / 2 per 60 Hz frame
  readonly property real lifeMin: 25         // seconds
  readonly property real lifeMax: 50
  readonly property real flash: .5           // the burst: in fast, brighter and bigger for a moment
  readonly property real burnOff: 18         // the slow fade at the end
  readonly property int burstMin: 2
  readonly property int burstMax: 5
  readonly property real frameRate: wallpaper ? 30 : 60

  property var particles: []
  property int target: 0                     // how many the screen holds
  property real clock: 0                     // seconds since shown
  property real nextBurst: 0
  property real sincePaint: 1
  property bool leaving: false
  property bool holdOnLeave: false           // leave without fading: something covers it next

  focus: !wallpaper
  opacity: 0
  Component.onCompleted: { opacity = 1; if (!wallpaper) forceActiveFocus() }
  Behavior on opacity { NumberAnimation { duration: Style.duration(root.leaving ? 120 : 600); easing.type: Easing.OutCubic } }

  function leave() {
    if (leaving || wallpaper) return
    leaving = true
    if (holdOnLeave) { dismissed(); return }
    opacity = 0
    leaveTimer.start()
  }
  Timer { id: leaveTimer; interval: Style.duration(120) + 1; onTriggered: root.dismissed() }

  Keys.onPressed: function(event) { event.accepted = true; root.leave() }

  function random(min, max) { return min + Math.random() * (max - min) }

  function particle(x, y, kick) {
    var z = Math.pow(Math.random(), 1.4)     // 0 far away, 1 close up
    var vx = (Math.random() - .5) * Math.random()
    var vy = (Math.random() - .5) * Math.random()
    return {
      x: x, y: y, vx: vx * kick, vy: vy * kick, z: z,
      r: (1 + Math.random() * 2) * (.6 + .9 * z),
      rosa: Math.random() < rosaShare,
      born: clock, life: random(lifeMin, lifeMax),
      a: 0, s: 1                             // this frame's brightness and size factors
    }
  }

  // Brightness and size over a life: a quick flash in (overshooting, then
  // settling), steady, then burning off slowly while shrinking a little.
  function envelope(p) {
    var age = clock - p.born, left = p.life - age
    if (age < flash) {
      var t = age / flash
      p.a = Math.min(1, t * 3) * (1 + .8 * (1 - t))
      p.s = 1 + .7 * (1 - t)
    } else if (left < burnOff) {
      var u = Math.max(0, left / burnOff)
      p.a = Math.pow(u, 1.6)
      p.s = .55 + .45 * u
    } else {
      p.a = 1; p.s = 1
    }
  }

  function seed() {
    target = Math.round(width * height / 1000 * density / 800)
    var list = []
    for (var i = 0; i < target; i++) {
      var p = particle(Math.random() * width, Math.random() * height, 1)
      p.born = -Math.random() * (p.life - flash)  // already mid-life, so they don't all go at once
      list.push(p)
    }
    particles = list
  }

  function burst(x, y, count) {
    for (var i = 0; i < count && particles.length < target * 1.3; i++)
      particles.push(particle(x + random(-12, 12), y + random(-12, 12), 1.8))
  }

  // Bursts often enough to replace what burns off: target / average life
  // particles a second, in bursts of burstMin..burstMax.
  function autoBurst() {
    burst(Math.random() * width, Math.random() * height, Math.round(random(burstMin, burstMax)))
    var perSecond = target / ((lifeMin + lifeMax) / 2)
    nextBurst = clock + random(.7, 1.3) * ((burstMin + burstMax) / 2) / perSecond
  }

  // frames: how many 60 Hz frames have passed, so the drift is the site's on any refresh rate
  function step(frames, seconds) {
    var w = width, h = height
    if (particles.length === 0 && w > 0 && h > 0) seed()
    clock += seconds
    if (clock >= nextBurst) autoBurst()
    var alive = []
    for (var i = 0; i < particles.length; i++) {
      var p = particles[i]
      if (clock - p.born > p.life) continue
      var s = speed * frames * (.6 + .6 * p.z)          // parallax: close ones drift faster
      p.x += p.vx * s; p.y += p.vy * s
      if (p.x - p.r > w) p.x = -p.r
      else if (p.x + p.r < 0) p.x = w + p.r
      if (p.y - p.r > h) p.y = -p.r
      else if (p.y + p.r < 0) p.y = h + p.r
      envelope(p)
      alive.push(p)
    }
    particles = alive
  }

  Rectangle { anchors.fill: parent; color: "black" }    // pitch black for OLED

  Canvas {
    id: canvas
    anchors.fill: parent
    renderStrategy: Canvas.Cooperative

    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      ctx.clearRect(0, 0, width, height)
      var list = root.particles, n = list.length, L = root.linkDistance, d2max = L * L

      // Links: only particles in the same or a neighbouring grid cell can be
      // close enough, which keeps this cheap with hundreds of particles.
      var cols = Math.ceil(width / L) + 1, grid = {}
      for (var g = 0; g < n; g++) {
        var key = Math.floor(list[g].x / L) + Math.floor(list[g].y / L) * cols
        if (grid[key]) grid[key].push(g); else grid[key] = [g]
      }
      // Drawing calls are what costs: links and dots are sorted into a few
      // brightness steps per colour and each step is drawn as one path.
      var steps = 10, links = [[], []], dots = [[], []], glows = [[], []]
      for (var q = 0; q < steps; q++) { links[0].push([]); links[1].push([]); dots[0].push([]); dots[1].push([]); glows[0].push([]); glows[1].push([]) }
      function bin(v, max) { return Math.max(0, Math.min(steps - 1, Math.floor(v / max * steps))) }
      for (var i = 0; i < n; i++) {
        var a = list[i]
        if (a.a <= 0) continue
        var cx = Math.floor(a.x / L), cy = Math.floor(a.y / L)
        for (var oy = -1; oy <= 1; oy++) for (var ox = -1; ox <= 1; ox++) {
          var cell = grid[(cx + ox) + (cy + oy) * cols]
          if (!cell) continue
          for (var c = 0; c < cell.length; c++) {
            var j = cell[c]
            if (j <= i) continue
            var b = list[j], dx = a.x - b.x, dy = a.y - b.y, d2 = dx * dx + dy * dy
            if (d2 > d2max) continue
            var alpha = (.4 - .4 * Math.sqrt(d2) / L) * (.55 + .7 * (a.z + b.z) / 2) * Math.min(a.a, b.a, 1)
            if (alpha <= .01) continue
            links[a.rosa && b.rosa ? 1 : 0][bin(alpha, .5)].push(a.x, a.y, b.x, b.y)
          }
        }
      }
      for (var k = 0; k < n; k++) {
        var p = list[k], v = p.a, r = p.r * p.s, hue = p.rosa ? 1 : 0
        if (v <= 0) continue
        if (p.z > .6 || p.s > 1.05)             // close up, or flashing in: a soft glow
          glows[hue][bin(Math.min(.5, (.12 + .25 * Math.max(0, p.z - .6)) * v), .5)].push(p.x, p.y, r * 3.2)
        dots[hue][bin(Math.min(1, (.35 + .6 * p.z) * v), 1)].push(p.x, p.y, r)
      }
      var colours = [root.teal, root.rosa]
      ctx.lineWidth = 1
      for (var h = 0; h < 2; h++) {
        var cc = colours[h]
        for (var st = 0; st < steps; st++) {
          var ls = links[h][st]
          if (ls.length) {
            ctx.strokeStyle = Qt.rgba(cc.r, cc.g, cc.b, (st + .5) / steps * .5)
            ctx.beginPath()
            for (var m = 0; m < ls.length; m += 4) { ctx.moveTo(ls[m], ls[m + 1]); ctx.lineTo(ls[m + 2], ls[m + 3]) }
            ctx.stroke()
          }
        }
        for (var sg = 0; sg < steps; sg++) {
          var gs = glows[h][sg]
          if (gs.length) {
            ctx.fillStyle = Qt.rgba(cc.r, cc.g, cc.b, (sg + .5) / steps * .5)
            ctx.beginPath()
            for (var e = 0; e < gs.length; e += 3) { ctx.moveTo(gs[e] + gs[e + 2], gs[e + 1]); ctx.arc(gs[e], gs[e + 1], gs[e + 2], 0, 2 * Math.PI) }
            ctx.fill()
          }
        }
        for (var sd = 0; sd < steps; sd++) {
          var ds = dots[h][sd]
          if (ds.length) {
            ctx.fillStyle = Qt.rgba(cc.r, cc.g, cc.b, (sd + .5) / steps)
            ctx.beginPath()
            for (var f = 0; f < ds.length; f += 3) { ctx.moveTo(ds[f] + ds[f + 2], ds[f + 1]); ctx.arc(ds[f], ds[f + 1], ds[f + 2], 0, 2 * Math.PI) }
            ctx.fill()
          }
        }
      }
    }
  }

  FrameAnimation {
    running: root.visible && root.running
    onTriggered: {
      root.sincePaint += frameTime
      if (root.sincePaint < 1 / root.frameRate - .002) return
      var seconds = Math.min(.1, root.sincePaint)
      root.sincePaint = 0
      root.step(seconds * 60, seconds)
      canvas.requestPaint()
    }
  }

  // Screensaver: any input leaves (a key, a click, the mouse moving more than a nudge).
  MouseArea {
    anchors.fill: parent
    enabled: !root.wallpaper
    acceptedButtons: Qt.AllButtons
    hoverEnabled: true
    cursorShape: Qt.BlankCursor
    property point start: Qt.point(-1, -1)
    onPressed: root.leave()
    onWheel: root.leave()
    onPositionChanged: function(mouse) {
      if (start.x < 0) { start = Qt.point(mouse.x, mouse.y); return }
      if (Math.abs(mouse.x - start.x) + Math.abs(mouse.y - start.y) > 24) root.leave()
    }
  }

  // Wallpaper: a click on the desktop bursts, like a click on michi.codes.
  MouseArea {
    anchors.fill: parent
    enabled: root.wallpaper
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onPressed: function(mouse) { root.burst(mouse.x, mouse.y, 6) }
  }
}
