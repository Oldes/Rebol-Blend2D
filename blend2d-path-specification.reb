Rebol [
    title: "Blend2D Path dialect"
    version: 0.21.4
]

;; Used by the `path` command and the draw dialect's `shape`.

;; An invalid command (an unknown word, or arguments which do not fit) is
;; skipped, and the evaluation goes on at the next word which names a command -
;; see `set-log-level` for a warning or an error instead.

;; A /flag is optional, like a function refinement: any of them, in any order.
;; In the block it is written as a word or a lit-word (`sweep` or `'sweep`), or
;; as a word or a get-word whose value is one; a native or a variable named the
;; same does not hide it.

;; The smooth curves (curv, qcurv) take their first control point from the
;; previous curve, reflected; with no curve before, it is the current point.

;; The -by commands are relative to the current point: the end of the previous
;; segment (after `close`, the start of the subpath; in an empty path, 0x0).
;; All points of a segment, its control points too, are relative to the same
;; point - the segment's start.

;; A path keeps what it was given, resolved: `hline` and `vline` become line
;; segments, the smooth and relative forms become explicit points, and an `arc`
;; becomes conic segments, which is how Blend2D itself stores arcs. `shape-of`
;; reads a path back as this dialect, so only `move`, `line`, `curve`,
;; `qcurve`, `conic` and `close` ever come out of it.

move: [
    "Move path pen to absolute position"
    position [pair! "X/Y coordinates"]
]
move-by: [
    "Move path pen by relative offset"
    offset [pair! "Delta (dx, dy)"]
]
line: [
    "Add one or more line segments to current path"
    points [pair! + "Absolute endpoint coordinates"]
]
line-by: [
    "Add one or more relative line segments to current path"
    deltas [pair! + "Relative deltas from current position"]
]
hline: [
    "Add horizontal line to path end X coordinate"
    x [number! "X position (Y stays same)"]
]
hline-by: [
    "Add horizontal line by relative delta X"
    dx [number! "Delta X (Y stays same)"]
]
vline: [
    "Add vertical line to path end Y coordinate"
    y [number! "Y position (X stays same)"]
]
vline-by: [
    "Add vertical line by relative delta Y"
    dy [number! "Delta Y (X stays same)"]
]
arc: [
    "Add elliptical arc to path"
    end-point [pair! "Arc endpoint coordinates"]
    rx [number! "X-axis radius"]
    ry [number! "Y-axis radius"]
    rotation [number! "Ellipse rotation angle in degrees"]
    /sweep "Use positive sweep direction"
    /large "Use large-arc (>180°) instead of small-arc"
]
arc-by: [
    "Add elliptical arc with relative endpoint"
    end-delta [pair! "Relative arc endpoint delta"]
    rx [number! "X-axis radius"]
    ry [number! "Y-axis radius"]
    rotation [number! "Ellipse rotation angle in degrees"]
    /sweep "Use positive sweep direction"
    /large "Use large-arc (>180°) instead of small-arc"
]
curve: [
    "Add one or more cubic Bézier segments"
    control1  [pair! "First control point"]
    control2  [pair! "Second control point"]
    end-point [pair! "Endpoint coordinates"]
]
curve-by: [
    "Add one or more relative cubic Bézier segments"
    control1  [pair! "Relative first control point"]
    control2  [pair! "Relative second control point"]
    end-delta [pair! "Relative endpoint delta"]
]
curv: [
    "Add one or more smooth cubic Bézier segments"
    control2  [pair! "Second control point"]
    end-point [pair! "Endpoint coordinates"]
]
curv-by: [
    "Add one or more relative smooth cubic Bézier segments"
    control2  [pair! "Relative second control point"]
    end-delta [pair! "Relative endpoint delta"]
]
qcurve: [
    "Add one or more quadratic Bézier segments"
    control   [pair! "Control point"]
    end-point [pair! "Endpoint coordinates"]
]
qcurve-by: [
    "Add one or more relative quadratic Bézier segments"
    control   [pair! "Relative control point"]
    end-delta [pair! "Relative endpoint delta"]
]
qcurv: [
    "Add one or more smooth quadratic Bézier segments"
    end-point [pair! "Endpoint coordinates"]
]
qcurv-by: [
    "Add one or more relative smooth quadratic Bézier segments"
    end-delta [pair! "Relative endpoint delta"]
]
conic: [
    "Add one or more conic segments - a quadratic Bézier whose control point carries a weight"
    control   [pair!   "Control point"]
    end-point [pair!   "Endpoint coordinates"]
    weight    [number! "1 is the plain quadratic of `qcurve`, less flattens the curve towards the chord, more pulls it towards the control point; the cosine of half an angle draws a true circular arc of that angle"]
]
conic-by: [
    "Add one or more relative conic segments"
    control   [pair!   "Relative control point"]
    end-delta [pair!   "Relative endpoint delta"]
    weight    [number! "As in `conic`"]
]
spline: [
    "Add a smooth curve (an interpolating spline) through the points, from the current point when there is one"
    segments [integer! "Number of segments per span in Rebol 2 (ignored)" optional]
    closed   ['closed  "Closed, back to the first point (as in Rebol 2)" optional]
    points   [
        pair! +   "Individual pair coordinates"
        block!    "Block of pair coordinates"
        vector!   "#(f64!) x/y coordinates (2 values per point)"
    ]
    closed   ['closed  "Closed, back to the first point (as in Red)" optional]
]
close: [
    "Close current path subpath"
]
