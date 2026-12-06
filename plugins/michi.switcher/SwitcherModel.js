// Pure helpers for the switcher, kept out of QML so they are easy to test.

.pragma library

var MINIMIZED_WORKSPACE = "special:minimized"

// Hyprland writes window addresses with and without "0x"; keep one spelling.
function normalizeAddress(address) {
  var value = String(address || "").trim().toLowerCase()
  if (value.indexOf("0x") === 0) value = value.slice(2)
  return /^[0-9a-f]+$/.test(value) ? value : ""
}

// Move an address to the front of the most-recently-used list.
function touch(mru, address) {
  var key = normalizeAddress(address)
  if (!key) return mru
  var next = [key]
  for (var i = 0; i < mru.length; i++) if (mru[i] !== key) next.push(mru[i])
  return next
}

function forget(mru, address) {
  var key = normalizeAddress(address)
  return mru.filter(function(entry) { return entry !== key })
}

// Windows worth switching to: on a regular workspace or minimized, not
// scratchpads or other special workspaces, and not dialogs of another window.
function switchable(workspaceName, hasParent) {
  var name = String(workspaceName || "")
  if (name === MINIMIZED_WORKSPACE) return true
  if (hasParent) return false
  return name.indexOf("special:") !== 0
}

// Sort windows most recently used first; windows the list hasn't seen yet
// keep their order after the known ones, minimized windows go last.
function order(windows, mru) {
  var rank = {}
  for (var i = 0; i < mru.length; i++) rank[mru[i]] = i
  return windows
    .map(function(window, index) { return { window: window, index: index } })
    .sort(function(a, b) {
      if (a.window.minimized !== b.window.minimized) return a.window.minimized ? 1 : -1
      var ra = rank.hasOwnProperty(a.window.key) ? rank[a.window.key] : 1e6 + a.index
      var rb = rank.hasOwnProperty(b.window.key) ? rank[b.window.key] : 1e6 + b.index
      return ra - rb
    })
    .map(function(entry) { return entry.window })
}

// The window a fresh Super+Tab lands on: the previous one, like Cmd+Tab.
function firstIndex(count, reverse) {
  if (count <= 1) return 0
  return reverse ? count - 1 : 1
}

function step(index, count, reverse) {
  if (count <= 0) return 0
  return ((index + (reverse ? -1 : 1)) % count + count) % count
}

// Icon names to try for a window, the way Omarchy's dock does.
function iconCandidates(entryIcon, appId) {
  var icon = String(entryIcon || "").trim()
  var names = icon ? [icon] : []
  var id = String(appId || "").trim()
  if (!id) return names
  names.push(id, id.toLowerCase())
  if (id.indexOf("org.omarchy.") === 0) {
    var suffix = id.slice("org.omarchy.".length)
    if (suffix && suffix !== "omarchy") names.push(suffix)
    names.push("utilities-terminal")
  }
  return names
}
