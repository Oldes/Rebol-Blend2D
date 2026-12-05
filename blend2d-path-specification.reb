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

move: [
    "Move path pen to absolute position"
    position [pair! "X/Y coordinates"]
]
line: [
    "Add one or more line segments to current path"
    points [pair! + "Absolute endpoint coordinates"]
]
hline: [
    "Add horizontal line to path end X coordinate"
    x [number! "X position (Y stays same)"]
]
vline: [
    "Add vertical line to path end Y coordinate"
    y [number! "Y position (X stays same)"]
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
curve: [
    "Add one or more cubic Bézier segments"
    control1  [pair! "First control point"]
    control2  [pair! "Second control point"]
    end-point [pair! "Endpoint coordinates"]
]
curv: [
    "Add one or more smooth cubic Bézier segments"
    control2  [pair! "Second control point"]
    end-point [pair! "Endpoint coordinates"]
]
qcurve: [
    "Add one or more quadratic Bézier segments"
    control   [pair! "Control point"]
    end-point [pair! "Endpoint coordinates"]
]
qcurv: [
    "Add one or more smooth quadratic Bézier segments"
    end-point [pair! "Endpoint coordinates"]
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
