Rebol [
    title: "Blend2D Draw dialect"
    version: 0.21.4
]

;; An invalid command (an unknown word, or arguments which do not fit) is
;; skipped, and the evaluation goes on at the next word which names a command -
;; see `set-log-level` for a warning or an error instead.

;; A keyword argument (written here as 'word) is a word or a lit-word: `pie`
;; and `'pie` are the same. It is recognized before it would be evaluated, so
;; a native or a variable named the same does not hide it. A word whose value
;; is a keyword is also taken as that keyword; a get-word is always just its
;; value (so a keyword when its value is one, even when it is named like a
;; keyword itself). Where noted, an integer (the value of the Blend2D enumeration) is
;; taken as well. A word which is not a keyword valid at that position makes
;; the command skipped, or is left for what follows when the keyword is
;; optional.

;; Between the commands there may be blocks and set-words (as in Red): a block
;; is drawn as if its commands were written in its place (the state is not
;; isolated, unlike in `push`), and a set-word only marks a position in the block, so it is
;; skipped. The block may be kept in a variable: a word (which is not a command
;; name) or a get-word whose value is a block is the same.

;; Shapes are stroked by default (black, 1 wide); nothing is filled until a
;; fill is set.

;- State Attributes (setup before drawing) -------------------------------------
fill:
fill-pen: [
    "Set fill color, pattern or gradient, or turn the filling off, for subsequent shapes (no fill by default)"
    color [
        tuple!  "RGBA color value"
        logic!  "true=enabled again, with the last one (black at first), false=disabled"
        none!   "Disabled"
        [
            "Image pattern, from the origin of the current coordinates"
            image  [
                image!  "With premultiplied alpha (see `premultiply`)"
                handle! "Image made by `image`"
            ]
            extend [
                "What is beyond the image's edges; also an integer (BLExtendMode)"
                'pad           "Beyond the edges are the edge pixels"
                'tile          "Repeated (default)"
                'flip          "Mirrored"
                'tile-y        "Repeated vertically, the edge pixels horizontally"
                'flip-y        "Mirrored vertically, the edge pixels horizontally"
                'tile-x        "Repeated horizontally, the edge pixels vertically"
                'tile-x-flip-y "Repeated horizontally, mirrored vertically"
                'flip-x        "Mirrored horizontally, the edge pixels vertically"
                'flip-x-tile-y "Mirrored horizontally, repeated vertically"
                optional
            ]
        ]
        [
            "Gradient"
            type   ['linear 'radial 'conic "Gradient type"]
            spread ['pad 'repeat 'reflect "Beyond the ends (default 'pad; 'repeat for 'conic)" optional]
            colors [
                block!   "Evenly spaced [color1 color2 ...], or [color1 offset1 color2 offset2 ...] with offsets 0.0-1.0"
                tuple! + "The same colors (and offsets) inline, without a block, like in Red"
                optional
            ]
            start  [pair!   "Start point ('linear), center ('radial, 'conic)"]
            end    [pair!   "End point ('linear only)"]
            focal  [pair!   "Focal point, where the first color is ('radial only; default the center)" optional]
            radius [number! "Radius ('radial only)"]
            angle  [number! "Start angle in radians ('conic only; default 0)" optional]
            repeat [number! "How many times the colors go around ('conic only; default 1)" optional]
        ]
    ]
]

pen: [
    "Set stroke color, pattern or gradient, or turn the stroking off, for subsequent shapes (black by default)"
    color [
        tuple!  "RGBA color value"
        logic!  "true=enabled again, with the last one (black at first), false=disabled"
        none!   "Disabled"
        [
            "Image pattern, from the origin of the current coordinates"
            image  [
                image!  "With premultiplied alpha (see `premultiply`)"
                handle! "Image made by `image`"
            ]
            extend [
                'pad 'tile 'flip 'tile-y 'flip-y 'tile-x 'tile-x-flip-y 'flip-x 'flip-x-tile-y
                "As in `fill`; 'tile by default"
                optional
            ]
        ]
        [
            "Gradient"
            type   ['linear 'radial 'conic "Gradient type"]
            spread ['pad 'repeat 'reflect "Beyond the ends (default 'pad; 'repeat for 'conic)" optional]
            colors [
                block!   "Evenly spaced [color1 color2 ...], or [color1 offset1 color2 offset2 ...] with offsets 0.0-1.0"
                tuple! + "The same colors (and offsets) inline, without a block, like in Red"
                optional
            ]
            start  [pair!   "Start point ('linear), center ('radial, 'conic)"]
            end    [pair!   "End point ('linear only)"]
            focal  [pair!   "Focal point, where the first color is ('radial only; default the center)" optional]
            radius [number! "Radius ('radial only)"]
            angle  [number! "Start angle in radians ('conic only; default 0)" optional]
            repeat [number! "How many times the colors go around ('conic only; default 1)" optional]
        ]
    ]
]

line-width: [
    "Set line width for subsequent stroking"
    width [number! "Line thickness in user units (1 by default; 0 draws no stroke, but does not turn the pen off)"]
]

line-join: [
    "Set line join style for subsequent stroking"
    mode [
        'miter        "Sharp corners, clipped beyond the miter limit"
        'miter 'bevel "Sharp corners, beveled beyond the miter limit"
        'miter 'round "Sharp corners, rounded beyond the miter limit"
        'bevel        "Bevel (cut-off corners)"
        'round        "Round corners"
        'miter-round  "The same as 'miter 'round (as in AGG)"
        'miter-revert "The same as 'miter 'bevel (as in AGG)"
        integer!      "0 = miter, 1 = bevel, 2 = round"
    ]
]

line-pattern: [
    "Set the dashes of subsequent stroking (solid by default); like the other stroke settings, restored by `push`"
    lengths [
        number! + "Dash, gap, dash, gap... lengths in user units; an odd count is repeated (at most 64, not negative, not all 0)"
        block!    "The same lengths in a block"
        vector!   "#(f64!) lengths"
        none!     "A solid line again (so does off, or an empty block)"
    ]
    offset [
        "How far into the pattern the line starts: the number after `offset` (0 by default)"
        'offset number!
        optional
    ]
]
line-cap: [
    "Set line cap style for the ends of lines"
    cap [
        'butt         "Flat end perpendicular to line direction"
        'square       "Square extension beyond endpoint"
        'round        "Circular semicircle at endpoint"
        'round-in     "Inner circular semicircle"
        'triangle     "Triangle pointing away from endpoint"
        'triangle-in  "Inner triangle"
        integer!      "Raw numeric cap enum value (BLStrokeCap)"
    ]
    end-cap [
        "The cap of the end, when it is different (the first one is then the start's); `triangle` followed by a pair is the command, not a cap"
        'butt 'square 'round 'round-in 'triangle 'triangle-in integer!
        optional
    ]
]

alpha: [
    "Set master alpha for subsequent drawing operations"
    value [number! "Alpha multiplier (0.0=transparent, 1.0=opaque)"]
]

point-size: [
    "Set point size for subsequent point drawing operations"
    size [
        number! "Diameter (2 by default)"
        pair!   "Width/height"
    ]
]

blend:
composite: [
    "Set Porter-Duff/SVG compositing mode for subsequent drawing"
    mode [
        "Also an integer (BLCompOp)"
        'source-over      "Source over destination (SrcOver)"
        'source-copy      "Source only (Src)"
        'source-in        "Source clipped by destination (SrcIn)"
        'source-out       "Source where dest is transparent (SrcOut)"
        'source-atop      "Source clipped to dest, dest behind (SrcAtop)"
        'destination-over "Destination over source (DstOver)"
        'destination-copy "Destination only (Dst)"
        'destination-in   "Destination clipped by source (DstIn)"
        'destination-out  "Destination where source is transparent (DstOut)"
        'destination-atop "Dest clipped to source, source behind (DstAtop)"
        'xor              "Exclusive OR (Src XOR Dst)"
        'clear            "No output (dest cleared)"
        'plus             "Addition (S + D)"
        'minus            "Subtraction (D - S)"
        'modulate         "Multiplication including the alpha (S * D)"
        'multiply         "Multiply source * destination"
        'screen           "Screen blend (1 - (1-S)*(1-D))"
        'overlay          "Overlay (brighter/darker regions)"
        'darken           "Darker of source/destination"
        'lighten          "Lighter of source/destination"
        'color-dodge      "Color dodge"
        'color-burn       "Color burn"
        'linear-burn      "Linear burn (S + D - 1)"
        'linear-light     "Linear light (D + 2S - 1)"
        'pin-light        "Pin light (darker of D and 2S, or lighter of D and 2S - 1)"
        'hard-light       "Hard light"
        'soft-light       "Soft light"
        'difference       "Absolute difference"
        'exclusion        "Exclusion blend"
        none!             "Back to the default 'source-over (so does off)"
    ]
]


;- Basic Shapes ----------------------------------------------------------------
line: [
    "Draw open polyline from sequence of points (stroke only; nothing when the pen is off)"
    coords [
        "Flexible coordinate input supporting multiple points"
        pair! +   "Sequential pairs: moveTo first, lineTo rest"
        block!    "Block of pair coordinates"
        [
            "Segments of a mesh"
            points [vector! "#(f64!) x/y coordinates (2 values per point)"]
            edges  [vector! "#(i32!) pairs of point indexes, a segment each (one starting where the previous one ended continues it)"]
        ]
    ]
]

polygon: [
    "Draw closed polygon from sequence of points"
    coords [
        "Flexible coordinate input supporting multiple points"
        pair! +   "Individual pair coordinates (fewer than 3 are only stroked)"
        vector!   "#(f64!) x/y coordinates (2 values per point)"
        block!    "Block of pair coordinates"
    ]
]

triangle: [
    "Draw one or more triangles from vertex coordinates"
    coords [
        "Flexible triangle vertex input (groups of 3 points)"
        pair! 3 + "Sequential triplets: triangle(p0,p1,p2) repeated"
        vector!   "#(f64!) flattened x1 y1 x2 y2 x3 y3 ... (6 values per triangle)"
        block!    "Block of 3-pair triplets"
    ]
]

point: [
    "Draw one or more points (circles of the point size) at specified coordinates"
    coords [
        "Flexible coordinate input supporting multiple points"
        pair! +   "One or more individual pair coordinates"
        vector!   "#(f64!) x/y coordinates (2 values per point)"
        block!    "Block of pair coordinates"
    ]
]

box: [
    "Draw rectangle (optionally rounded)"
    top-left     [pair!  "Top-left corner"]
    bottom-right [pair!  "Bottom-right corner (the corners may be given in any order)"]
    radius-x     [number! "Horizontal corner radius" optional]
    radius-y     [number! "Vertical corner radius (defaults to radius-x)" optional]
]

rect: [
    "Draw rectangle (optionally rounded)"
    top-left     [pair!  "Top-left corner"]
    size         [pair!  "Width/height"]
    radius-x     [number! "Horizontal corner radius" optional]
    radius-y     [number! "Vertical corner radius (defaults to radius-x)" optional]
]

circle: [
    "Draw circle, or ellipse with an elliptical radius"
    center   [pair!   "Center (x,y)"]
    radius-x [number! "Horizontal radius"]
    radius-y [number! "Vertical radius (defaults to radius-x)" optional]
]

ellipse: [
    "Draw ellipse defined by top-left corner and size"
    top-left [pair!  "Top-left bounding box corner"]
    size     [pair!  "Width/height of ellipse bounding box"]
]

arc: [
    "Draw elliptical arc (pie/chord capable)"
    center [pair!   "Center point of the ellipse"]
    radius [pair!   "Elliptical radius"]
    begin  [number! "Starting angle in degrees"]
    sweep  [number! "Sweep angle in degrees"]
    type   [
        'open   "Open arc (the default; a fill closes it by a chord)"
        'pie    "Pie slice (radial lines to center)"
        'closed "Same as 'pie"
        'chord  "Chord (connects arc ends)"
        optional
    ]
]

spline: [
    "Draw a smooth curve (an interpolating spline) through the points; two points give a straight line"
    segments [integer! "Number of segments per span in Rebol 2 (ignored)" optional]
    closed   ['closed  "Closed, back to the first point (as in Rebol 2)" optional]
    points   [
        pair! +   "Individual pair coordinates"
        block!    "Block of pair coordinates"
        vector!   "#(f64!) x/y coordinates (2 values per point)"
    ]
    closed   ['closed  "Closed, back to the first point (as in Red)" optional]
]

;- Curves ----------------------------------------------------------------------
cubic: [
    "Draw cubic Bézier spline (moveTo + cubicCurveTo segments)"
    start [pair! "Initial position (moveTo)"]
    segments [
        "Sets of 3 pairs per cubic segment: control1 control2 end"
        pair! 3 + "Sequential cubic Bézier segments"
    ]
]

cubic-by: [
    "Draw cubic Bézier spline, the segments relative to their start"
    start [pair! "Initial position (moveTo)"]
    segments [
        "Sets of 3 pairs per cubic segment: control1 control2 end, relative to the segment's start"
        pair! 3 + "Sequential cubic Bézier segments"
    ]
]
quad: [
    "Draw quadratic Bézier spline (moveTo + quadricCurveTo segments)"
    start [pair! "Initial position (moveTo)"]
    segments [
        "Sets of 2 pairs per quadratic segment: control end"
        pair! 2 + "Sequential quadratic Bézier segments"
    ]
]
quad-by: [
    "Draw quadratic Bézier spline, the segments relative to their start"
    start [pair! "Initial position (moveTo)"]
    segments [
        "Sets of 2 pairs per quadratic segment: control end, relative to the segment's start"
        pair! 2 + "Sequential quadratic Bézier segments"
    ]
]

;- Transformations -------------------------------------------------------------
;; Each transformation works in the current coordinates (the ones the following
;; commands are drawn in), like in SVG or Canvas.

translate: [
    "Translate coordinate system by offset vector"
    offset [pair! "Translation vector (dx, dy)"]
    commands [block! "Drawn with it, and only them (as in Red): in an isolated state, like in `push`; also from a word (not a command name) or a get-word" optional]
]
scale: [
    "Scale coordinate system"
    factors [
        number! "Uniform scaling (sx=sy)"
        pair!   "Non-uniform scaling (sx, sy)"
    ]
    commands [block! "Drawn with it, and only them (as in Red): in an isolated state, like in `push`; also from a word (not a command name) or a get-word" optional]
]
rotate: [
    "Apply rotation transformation"
    angle  [number! "Rotation angle in degrees"]
    center [pair!   "Rotation center/pivot, in the current coordinates" optional]
    commands [block! "Drawn with it, and only them (as in Red): in an isolated state, like in `push`; also from a word (not a command name) or a get-word" optional]
]
skew: [
    "Apply skew/shear transformation"
    angles [
        pair!   "Skew angles sx,sy in degrees"
        number! "Skew angle sx in degrees (sy is 0)"
    ]
    pivot [pair! "Optional pivot point for skew, in the current coordinates" optional]
    commands [block! "Drawn with it, and only them (as in Red): in an isolated state, like in `push`; also from a word (not a command name) or a get-word" optional]
]
transform: [
    "Apply affine transformation relative to optional center"
    "(moves the center to the origin, scales, rotates, and moves it back plus the offset)"
    center    [pair!   "Rotation/scale pivot point, in the current coordinates" optional]
    rotate    [number! "Angle in degrees"]
    scale-x   [number! "X scale factor"]
    scale-y   [number! "Y scale factor"]
    translate [pair!   "Translation offset"]
    commands [block! "Drawn with it, and only them (as in Red): in an isolated state, like in `push`; also from a word (not a command name) or a get-word" optional]
]
matrix: [
    "Set full 2D affine transformation matrix"
    matrix [
        vector! "At least 6 float64 values: [sx shy shx sy tx ty] (uses first 6)"
        block!  "6 numbers: [sx shy shx sy tx ty]"
    ]
]
invert-matrix: [
    "Invert current transformation matrix (invalid when it cannot be inverted)"
]
reset-matrix: [
    "Reset transformation matrix to identity"
]

;- Clipping and Clearing -------------------------------------------------------
clip: [
    "Set rectangular clipping region"
    top-left [
        pair!  "Top-left clip corner"
        none!  "The whole image again - inside `push`, the clip area it started with (so does off; no bottom-right follows)"
    ]
    bottom-right [pair! "Bottom-right clip corner"]
    commands [block! "Drawn with it, and only them (as in Red): in an isolated state, like in `push`; also from a word (not a command name) or a get-word" optional]
]
clear: [
    "Make a rectangle transparent"
    top-left     [pair! "Top-left corner"]
    bottom-right [pair! "Bottom-right corner"]
]
clear-all: [
    "Clear entire surface to transparent black"
]
clear-clip: [
    "Replace the pixels of the clip area with a color, without blending; the matrix, alpha, blend mode and fill are not used"
    color [tuple! "RGBA color (default transparent)" optional]
]
fill-all: [
    "Fill the whole image (within the clip area) with the current fill - also when the filling is off"
]

;- Scoping ---------------------------------------------------------------------
push: [
    "Push state, execute block, then pop state (scoping group); the font is not restored"
    block [block! "Drawing commands executed in isolated state"]
]

;- Text ------------------------------------------------------------------------
font: [
    "Load a font for the following texts; invalid when it cannot be loaded (and then there is no font)"
    source [
        file!   "Font file"
        string! "Font file as a local path"
        binary! "Font data, from its position"
        handle! "Font loaded by `font` (the file is not read again)"
    ]
]
text: [
    "Draw text at position with optional size, filled with the current fill (black at first, also when the filling is off) and not stroked; invalid without a font (see `font`)"
    mode [
        'vectorial "Drawn like a shape instead: filled when the fill is on, stroked when the pen is on"
        optional
    ]
    position [pair!   "X/Y coordinates of the baseline's start"]
    size     [number! "Font size (in points on Windows, else in pixels)" optional]
    content  [string! "Text to render, from its position"]
]

;- Paths -----------------------------------------------------------------------
shape: [
    "Draw a path"
    path-data [
        block!  "Path commands: move line curve close etc."
        handle! "Path made by `path`"
    ]
]

;- Image -----------------------------------------------------------------------
image: [
    "Draw an image at its size, or scaled, through the current matrix"
    img [
        image!  "Source image, with premultiplied alpha (see `premultiply`)"
        handle! "Image made by `image`"
        file!   "Image file, decoded for this draw (an error when it cannot be)"
        pair!   "An empty image of that size"
    ]
    position [pair! "Top-left destination position"]
    scale [
        optional
        percent! "Relative scale factor"
        pair!    "Absolute destination image size"
    ]
]
