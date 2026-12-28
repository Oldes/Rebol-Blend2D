Rebol [
	Title:   "Rebol/Blend2D extension CI test"
	Needs:   3.22.5
	Purpose: {
		Exercises the extension's whole surface - every command, the draw
		dialect, and the path accessors of the BLImage, BLPath and
		BLFontFace handles, because those are resolved through the
		generated word enum where a wrong index is silent: the call still
		succeeds, it just reads the wrong field.

		The drawing checks read the pixels back out of the target image.
		Only fully opaque fills are compared by value; anything which is
		antialiased is checked by which channel dominates, so the suite
		does not depend on Blend2D's exact rasterization.

		Nothing here needs a display or writes a file. A system font is
		looked up for the text tests and they are skipped when none is
		found.

		Usage:
			r3 ci-test.r3            ;; full run
			r3 ci-test.r3 --quick    ;; skips the recycle loop

		Exits with 1 if any assertion failed, so it can gate CI.
	}
]

print ["Running test on Rebol build:" mold to-block system/build]
system/options/quiet: false
system/options/log/rebol: 4

;; make sure that we load a fresh extension - the module directory may hold a
;; previously installed copy, which would import cleanly and quietly make
;; every test below meaningless.
try [system/modules/blend2d: none]

if CI?: any [
	"true" = get-env "CI"
	"true" = get-env "GITHUB_ACTIONS"
	"true" = get-env "TRAVIS"
	"true" = get-env "CIRCLECI"
	"true" = get-env "GITLAB_CI"
][
	;; configure modules location for the CI test
	system/options/modules: dirize to-rebol-file any [
		get-env 'REBOL_MODULES_DIR
		what-dir
	]
]

;; Honour an explicit directory outside CI as well, so a local run can be
;; pointed at the build output without pretending to be a CI runner.
if all [not CI?  modules-dir: get-env 'REBOL_MODULES_DIR][
	system/options/modules: dirize to-rebol-file modules-dir
]

;; NOTE: only `draw` is exported; everything else is reached through the
;; module. The words below are bound here so the tests read like the docs.
b2d: import 'blend2d

print as-yellow "Content of the module..."
? b2d

;;=============================================================================
;; Minimal self-contained harness
;;=============================================================================

test-count: 0
fail-count: 0
skip-count: 0
failed: copy []

group: func ["Starts a named group of tests" name [string!]][
	print ajoin [lf as-yellow "== " as-yellow name]
]

;; NOTE: plain `func` with explicit locals - `function` would collect the
;; counter set-words as locals and the totals would never move.
;;
;; A test block must EVALUATE to true; anything else counts as a failure and
;; is printed as the detail, so a check can hand back a string saying what
;; went wrong. Never use `return` inside one - it would return from
;; `--test--` itself and the result would never be counted.
--test--: func [
	"Passes when the code block evaluates to true"
	name [string!]
	code [block!]
	/local result
][
	test-count: test-count + 1
	result: try code
	case [
		error? :result [
			fail-count: fail-count + 1
			append failed name
			print [as-red "[FAIL]" name]
			print [as-red "      " mold/flat :result]
		]
		:result = true [
			print [as-green "[ ok ]" name]
		]
		true [
			fail-count: fail-count + 1
			append failed name
			print [as-red "[FAIL]" name "=>" mold/flat/part :result 60]
		]
	]
	:result
]

--skip--: func ["Counts a test which cannot run here" name [string!]][
	skip-count: skip-count + 1
	print [as-purple "[skip]" name]
]

--rejects--: func [
	"Checks that the code is refused with an error"
	label [string!]
	code  [block!]
][
	--test-- ajoin [label " is refused"] compose/only [error? try (code)]
]

;; Compares a result with what it should be and hands back the actual value
;; when they differ, so the failure line shows it.
is?: func ["Compares a value with the expected one" value expected][
	any [value == expected  ajoin ["got " mold/flat value]]
]

summary: does [
	print ajoin [lf as-yellow "-----------------------------------------------------------------------------"]
	print [
		"tests:" test-count
		as-green ajoin ["passed: " test-count - fail-count - skip-count]
		either fail-count > 0 [as-red ajoin ["failed: " fail-count]][ajoin ["failed: " fail-count]]
		as-purple ajoin ["skipped: " skip-count]
	]
	if fail-count > 0 [
		print as-red ajoin ["^/Failed tests:^/  " mold/flat failed]
	]
	print ""
	quit/return either fail-count > 0 [1][0]
]

;;=============================================================================
;; Options and fixtures
;;=============================================================================

args: system/options/args
quick?: did find args "--quick" ;; skips the recycle loop

;; The commands which are not exported.
image:       :b2d/image
path:        :b2d/path
font:        :b2d/font
info:        :b2d/info
set-threads: :b2d/set-threads

;; Pixel accessors. X and Y are ZERO based, like the coordinates of the draw
;; dialect itself; the image index is one based.
;; A fetched pixel is always a four byte tuple (see Set_Tuple_Pixel in the
;; interpreter), so the alpha is always there.
px: func ["Returns the RGB of one pixel" img [image!] x [integer!] y [integer!] /local t][
	t: img/(1 + x + (y * img/width))
	t/4: none ;; removes alpha
	t
]
pa: func ["Returns the alpha of one pixel" img [image!] x [integer!] y [integer!]][
	img/(1 + x + (y * img/width))/4
]

;; Colors which come out of a gradient are sampled at the pixel's center, so
;; even the pixel over the first stop is already a step into the gradient.
near?: func [
	"Compares two colors, allowing for a small difference in each channel"
	color [tuple!] expected [tuple!]
	/within diff [integer!]
	/local n
][
	n: 0
	repeat i 3 [n: max n absolute color/:i - expected/:i]
	any [
		n <= any [diff 6]
		ajoin ["got " mold color " instead of " mold expected]
	]
]

;; A 4x4 fully opaque green image, used as a pattern and as a blit source.
src: draw 4x4 [fill 0.255.0 fill-all]

;; The first system font which can be found; the text tests need one.
font-file: to-real-file %test/assets/NotoSans-Regular.ttf

unless font-file [
	foreach dir either system/platform = 'Windows [
		%/C/Windows/Fonts/
		%/D/Windows/Fonts/
	][
		%/usr/share/fonts/truetype/dejavu/
		%/usr/share/fonts/truetype/liberation/
		%/usr/share/fonts/truetype/freefont/
		%/usr/share/fonts/TTF/
		%/usr/share/fonts/
		%/usr/share/fonts/noto/
		%/Library/Fonts/
		%/System/Library/Fonts/
	][
		if block? files: attempt [read dir][
			foreach file files [
				if all [
					not font-file
					find [%.ttf %.otf %.ttc] suffix? file
				][
					font-file: dir/:file
				]
			]
		]
	]
]
print ["Font used for the text tests:" mold font-file]

;;=============================================================================
group "Module surface"
;;=============================================================================

--test-- "module imported"                           [module? b2d]
--test-- "draw is exported into the user context"    [command? :draw]
--test-- "draw is also reachable through the module" [same? :draw :b2d/draw]

foreach name [draw path font image info set-threads log-level set-log-level][
	--test-- ajoin ["command " name] compose [command? get in b2d name]
]

;; `draw-test` is a scratch pad for native experiments and is commented out in
;; the specification - a build which exposes it was made with it enabled.
--test-- "draw-test is not part of the module" [none? in b2d 'draw-test]

;; `_init` is generated, called once when the module body evaluates and then
;; protected/hidden - it must not be reachable from the outside. (The old
;; hand-written extension called this command `init-words`.)
--test-- "_init is hidden"    [none? in b2d '_init]
--test-- "init-words is gone" [none? in b2d 'init-words]

--test-- "every command documents itself" [
	missing: copy []
	foreach name [draw path font image info set-threads][
		spec: spec-of get in b2d name
		unless all [string? first spec  not empty? first spec][append missing name]
	]
	any [empty? missing  reform ["no description:" mold missing]]
]

;; The handle accessors came with the conversion to the new ABI - their
;; absence means an older library was imported from somewhere else.
--test-- "the imported module is the freshly built one" [
	i: image 2x2
	either 2 = attempt [i/width][true][
		"stale extension loaded - the BLImage handle has no /width accessor"
	]
]

;;=============================================================================
group "draw: the target image"
;;=============================================================================

--test-- "a pair! makes a new image"        [image? img: draw 8x8 [fill 255.0.0 fill-all]]
--test-- "the new image has the size given" [is? img/size 8x8]
--test-- "the new image is filled"          [is? (px img 0 0) 255.0.0]
--test-- "the fill is fully opaque"         [is? (pa img 0 0) 255]

--test-- "an image! is drawn into in place" [
	im: make image! 8x8
	draw im [fill 0.0.255 fill-all]
	is? (px im 0 0) 0.0.255
]
--test-- "the image which was drawn into is the one returned" [
	im: make image! 4x4
	out: draw im [fill 255.0.0 fill-all]
	all [image? out  (px out 0 0) == 255.0.0  (px im 0 0) == 255.0.0]
]

--rejects-- "draw with a string as the target" [draw "nope" []]
--rejects-- "draw with a string as commands"   [draw 8x8 "nope"]
--rejects-- "draw with a zero size"            [draw 0x0 []]

;;=============================================================================
group "draw: geometry"
;;=============================================================================

--test-- "box" [
	d: draw 8x8 [clear-all fill 255.0.0 box 0x0 4x4]
	all [
		(px d 1 1) == 255.0.0
		0 == pa d 7 7
	]
]
--test-- "round box"  [image? draw 8x8 [fill 255.0.0 box 0x0 8x8 2]]
;; NOTE: `box` used to take a corner and a size, like `rect` does now.
--test-- "box takes two corners" [
	d: draw 16x16 [clear-all pen off fill 255.0.0 box 2x8 6x14]
	all [(px d 4 11) == 255.0.0  0 == pa d 4 4  0 == pa d 10 11]
]
--test-- "box corners in any order" [
	(draw 16x16 [pen off fill 255.0.0 box 6x14 2x8]) == draw 16x16 [pen off fill 255.0.0 box 2x8 6x14]
]
--test-- "rect takes a corner and a size" [
	d: draw 16x16 [clear-all pen off fill 255.0.0 rect 2x8 4x6]
	all [(px d 4 11) == 255.0.0  0 == pa d 7 11  0 == pa d 4 15]
]
--test-- "rect is box" [
	all [
		(draw 16x16 [fill 255.0.0 rect 2x8 4x6]) == draw 16x16 [fill 255.0.0 box 2x8 6x14]
		(draw 16x16 [fill 255.0.0 rect 2x2 12x12 3]) == draw 16x16 [fill 255.0.0 box 2x2 14x14 3]
		(draw 16x16 [fill 255.0.0 rect 2x2 12x12 3 5]) == draw 16x16 [fill 255.0.0 box 2x2 14x14 3 5]
	]
]
--test-- "rectangle is not a command" [
	;; skipped with its arguments
	d: draw 16x16 [clear-all pen off fill 255.0.0 rectangle 2x8 4x6]
	0 == pa d 4 11
]
--test-- "a box's radius makes it round" [
	(draw 16x16 [fill 255.0.0 box 2x2 14x14]) <> draw 16x16 [fill 255.0.0 box 2x2 14x14 4]
]
--test-- "circle"     [
	d: draw 8x8 [clear-all fill 255.0.0 circle 4x4 3]
	all [(px d 4 4) == 255.0.0  0 == pa d 0 0]
]
--test-- "ellipse"    [
	d: draw 8x8 [clear-all pen off fill 255.0.0 ellipse 0x0 8x8]
	all [(px d 4 4) == 255.0.0  0 == pa d 0 0]
]
--test-- "triangle"   [
	d: draw 16x16 [clear-all fill 255.0.0 triangle 0x0 16x0 16x16]
	all [(px d 12 4) == 255.0.0  0 == pa d 2 12]
]
--test-- "polygon"    [
	d: draw 16x16 [clear-all fill 255.0.0 polygon 0x0 16x0 16x16]
	all [(px d 12 4) == 255.0.0  0 == pa d 2 12]
]
--test-- "polygon points as pairs, a block or a vector" [
	a: draw 16x16 [pen off fill 255.0.0 polygon 2x2 14x2 8x14]
	b: draw 16x16 [pen off fill 255.0.0 polygon [2x2 14x2 8x14]]
	c: draw 16x16 [pen off fill 255.0.0 polygon #(f64! [2 2 14 2 8 14])]
	all [a == b  a == c  (px a 8 6) == 255.0.0]
]
--test-- "a polygon vector given at a position" [
	a: draw 16x16 [pen off fill 255.0.0 polygon 2x2 14x2 8x14]
	b: draw 16x16 compose [pen off fill 255.0.0 polygon (at #(f64! [99 99 2 2 14 2 8 14]) 3)]
	a == b
]
--test-- "a polygon of two points is stroked" [
	d: draw 16x16 [clear-all fill 255.0.0 line-width 2 polygon 2x8 14x8]
	all [0 < pa d 8 8  (px d 8 8) == 0.0.0  0 == pa d 8 4]
]
--test-- "triangle vertices as pairs, a block or a vector" [
	a: draw 16x16 [pen off fill 255.0.0 triangle 2x2 14x2 8x14]
	b: draw 16x16 [pen off fill 255.0.0 triangle [2x2 14x2 8x14]]
	c: draw 16x16 [pen off fill 255.0.0 triangle #(f64! [2 2 14 2 8 14])]
	all [a == b  a == c  (px a 8 6) == 255.0.0]
]
--test-- "several triangles from a block" [
	a: draw 16x16 [pen off fill 255.0.0 triangle 0x0 8x0 0x8  16x16 8x16 16x8]
	b: draw 16x16 [pen off fill 255.0.0 triangle [0x0 8x0 0x8  16x16 8x16 16x8]]
	a == b
]
--test-- "point and point-size" [
	d: draw 16x16 [clear-all fill 255.0.0 point-size 8 point 8x8]
	all [(px d 8 8) == 255.0.0  0 == pa d 0 0]
]
;; NOTE: a pair used to be refused.
dot: func [size] [draw 16x16 compose [clear-all pen off fill 255.0.0 point-size (size) point 8x8]]
--test-- "point-size is the diameter" [
	d: dot 8   ;; 4 to 12
	all [(px d 5 8) == 255.0.0  (px d 10 8) == 255.0.0  0 == pa d 2 8  0 == pa d 13 8]
]
--test-- "point-size as a pair is the width and height" [
	d: dot 8x4 ;; 4 to 12, 6 to 10
	all [(px d 5 8) == 255.0.0  (px d 8 7) == 255.0.0  0 == pa d 8 4  0 == pa d 8 11]
]
--test-- "several points at once" [
	d: draw 16x16 [clear-all fill 255.0.0 point-size 4 point 4x4 12x12]
	all [(px d 4 4) == 255.0.0  (px d 12 12) == 255.0.0]
]
--test-- "points from a block"   [
	d: draw 16x16 [clear-all fill 255.0.0 point-size 4 point [4x4 12x12]]
	all [(px d 4 4) == 255.0.0  (px d 12 12) == 255.0.0]
]
--test-- "arc"        [image? draw 16x16 [pen  255.0.0 arc 8x8 6x6 0 90]]
--test-- "pie"        [image? draw 16x16 [fill 255.0.0 arc 8x8 6x6 0 90 pie]]
--test-- "chord"      [image? draw 16x16 [fill 255.0.0 arc 8x8 6x6 0 90 chord]]
--test-- "cubic"      [image? draw 16x16 [pen 255.0.0 cubic 0x0 4x12 12x4 16x16]]

;; Bezier splines from a start point: cubic (control1 control2 end) or quad
;; (control end) segments; with -by, relative to each segment's start.
curves: func [spec] [draw 20x20 compose [clear-all pen 255.0.0 line-width 2 (spec)]]
--test-- "cubic is the path's curve" [
	(curves [cubic 2x18 2x2 18x2 18x18]) == curves [shape [move 2x18 curve 2x2 18x2 18x18]]
]
--test-- "quad is the path's qcurve" [
	a: curves [quad 2x18 10x2 18x18]
	all [
		a == curves [shape [move 2x18 qcurve 10x2 18x18]]
		a <> curves [cubic 2x18 10x2 10x2 18x18]   ;; (not the same curve)
	]
]
--test-- "quad with several segments" [
	(curves [quad 2x10 6x2 10x10 14x18 18x10])
	== curves [shape [move 2x10 qcurve 6x2 10x10 14x18 18x10]]
]
--test-- "cubic-by is relative to each segment's start" [
	(curves [cubic-by 2x18 0x-16 16x-16 16x0]) == curves [cubic 2x18 2x2 18x2 18x18]
]
--test-- "cubic-by with several segments" [
	(curves [cubic-by 2x10 0x-8 8x-8 8x0  0x8 8x8 8x0])
	== curves [cubic 2x10 2x2 10x2 10x10 10x18 18x18 18x10]
]
--test-- "quad-by is relative to each segment's start" [
	(curves [quad-by 2x10 4x-8 8x0 4x8 8x0]) == curves [quad 2x10 6x2 10x10 14x18 18x10]
]
--test-- "quad-by is filled" [
	d: draw 20x20 [clear-all pen off fill 255.0.0 quad-by 2x18 8x-16 16x0]
	all [(px d 10 14) == 255.0.0  0 == pa d 10 2]
]
--test-- "a stroked line" [
	d: draw 16x16 [clear-all pen 255.0.0 line-width 3 line 0x8 16x8]
	all [0 < pa d 8 8  0 == pa d 8 0]
]
--test-- "a line from a block" [
	d: draw 16x16 [clear-all pen 255.0.0 line-width 3 line [0x8 16x8]]
	0 < pa d 8 8
]
--test-- "line-width 0 draws no stroke" [
	d: draw 16x16 [clear-all pen 255.0.0 line-width 0 line 0x8 16x8]
	0 == pa d 8 8
]
;; NOTE: nothing used to be stroked until a pen or a line width was set, and
;; `line-width` turned the pen on (0 turned it off).
--test-- "shapes are stroked by default" [
	d: draw 16x16 [clear-all box 2x2 10x10]
	all [0 < pa d 2 8  0 == pa d 8 8  (px d 2 8) == 0.0.0]
]
--test-- "nothing is filled by default" [
	0 == pa draw 16x16 [clear-all pen off box 2x2 10x10] 8 8
]
--test-- "line-width does not turn the pen on" [
	d: draw 16x16 [clear-all pen off line-width 3 line 0x8 16x8]
	0 == pa d 8 8
]
--test-- "the pen stays on after line-width 0" [
	d: draw 16x16 [clear-all pen 255.0.0 line-width 0 line-width 3 line 0x8 16x8]
	is? (px d 8 8) 255.0.0
]
--test-- "a line takes its points also when nothing is stroked" [
	b2d/set-log-level 2
	r: try [draw 16x16 [pen off line 0x8 16x8 line [0x4 4x4]]]
	b2d/set-log-level 0
	image? r
]
--test-- "line-join and line-cap are accepted" [
	image? draw 16x16 [pen 255.0.0 line-width 4 line-join round line-cap 1 line 2x2 14x14]
]

;;=============================================================================
group "draw: styles"
;;=============================================================================

--test-- "fill off" [
	d: draw 8x8 [clear-all fill 255.0.0 fill false box 0x0 8x8]
	0 == pa d 4 4
]
;; NOTE: `true` (or `on`) used to change nothing, and `none` was not taken.
--test-- "fill on fills with the last color" [
	d: draw 16x16 [clear-all pen off fill 255.0.0 fill off fill on box 2x2 12x12]
	is? (px d 8 8) 255.0.0
]
--test-- "fill on uses black before any color" [
	d: draw 8x8 [clear-all pen off fill on box 0x0 8x8]
	all [(px d 4 4) == 0.0.0  255 == pa d 4 4]
]
--test-- "fill none" [
	d: draw 8x8 [clear-all pen off fill 255.0.0 fill none box 0x0 8x8]
	0 == pa d 4 4
]
--test-- "pen on strokes with the last pen" [
	d: draw 8x8 [clear-all pen 255.0.0 pen off pen on line-width 4 line 0x4 8x4]
	is? (px d 4 4) 255.0.0
]
--test-- "pen none" [
	d: draw 8x8 [clear-all pen 255.0.0 line-width 4 pen none line 0x4 8x4]
	0 == pa d 4 4
]
--test-- "pen off" [
	d: draw 8x8 [clear-all pen 255.0.0 line-width 2 pen false line 0x4 8x4]
	0 == pa d 4 4
]
--test-- "a linear gradient runs from the first stop to the last" [
	d: draw 16x16 [fill linear 255.0.0 0.0 0.0.255 1.0 0x0 15x0 fill-all]
	l: px d 0 0
	r: px d 15 0
	any [
		all [l/1 > l/3  r/3 > r/1]
		reform ["left" mold l "right" mold r]
	]
]
;; NOTE: the focal radius was read from what the previous commands left in a
;; scratch buffer (`box` with two radii writes there), so the same gradient
;; could come out differently.
--test-- "a radial gradient does not depend on the commands before it" [
	a: draw 16x16 [pen off fill radial 255.0.0 0 0.0.255 1 8x8 8x8 8 fill-all]
	b: draw 16x16 [pen off box 0x0 1x1 5 99 fill radial 255.0.0 0 0.0.255 1 8x8 8x8 8 fill-all]
	a == b
]
--test-- "a radial gradient is accepted"  [image? draw 16x16 [fill radial  255.0.0 0.0 0.0.255 1.0 8x8 8x8 8 fill-all]]
--test-- "a conic gradient is accepted" [image? draw 16x16 [fill conic 255.0.0 0.0 0.0.255 1.0 8x8 fill-all]]
;; NOTE: the type used to be called `conical`.
--test-- "conical is not a gradient type" [
	d: draw 4x4 [fill 0.255.0 fill conical 255.0.0 0 0.0.255 1 2x2 fill-all]
	is? (px d 1 1) 0.255.0
]

lin: func [spec] [draw 16x4 compose [fill linear (spec) 0x0 16x0 fill-all]]
--test-- "gradient colors in a block, evenly spaced" [
	(lin [[255.0.0 0.0.255]]) == lin [255.0.0 0 0.0.255 1]
]
--test-- "gradient colors inline, evenly spaced" [
	(lin [255.0.0 0.0.255]) == lin [[255.0.0 0.0.255]]
]
--test-- "gradient colors in a block, with offsets" [
	(lin [[255.0.0 0 0.0.255 0.5]]) == lin [255.0.0 0 0.0.255 0.5]
]
--test-- "three colors run through the middle one" [
	d: draw 32x4 [fill linear [255.0.0 0.255.0 0.0.255] 0x0 32x0 fill-all]
	l: px d 1 2  m: px d 16 2  r: px d 30 2
	any [
		all [l/1 > l/2  m/2 > m/1  m/2 > m/3  r/3 > r/2]
		reform ["left" mold l "middle" mold m "right" mold r]
	]
]
--test-- "gradient colors from words" [
	c1: 255.0.0  c2: 0.0.255
	(lin [[c1 c2]]) == lin [[255.0.0 0.0.255]]
]
--test-- "pad is the default spread" [
	(draw 16x4 [fill linear [255.0.0 0.0.255] 4x0 12x0 fill-all])
	== draw 16x4 [fill linear pad [255.0.0 0.0.255] 4x0 12x0 fill-all]
]
--test-- "repeat and reflect spread" [
	p: draw 16x4 [fill linear pad     [255.0.0 0.0.255] 0x0 4x0 fill-all]
	r: draw 16x4 [fill linear repeat  [255.0.0 0.0.255] 0x0 4x0 fill-all]
	f: draw 16x4 [fill linear reflect [255.0.0 0.0.255] 0x0 4x0 fill-all]
	all [p <> r  p <> f  r <> f  (first px r 9 2) > (first px r 7 2)]
]
bw: [255.255.255 0.0.0]
--test-- "a radial gradient without a focal point is centered" [
	(draw 16x16 compose/only [fill radial (bw) 8x8 8 fill-all])
	== draw 16x16 compose/only [fill radial (bw) 8x8 8x8 8 fill-all]
]
--test-- "the focal point is where the gradient starts" [
	d: draw 16x16 compose/only [fill radial (bw) 8x8 4x8 8 fill-all]
	l: px d 4 8  r: px d 12 8
	any [all [l/1 > 230  r/1 < (l/1 - 60)]  reform ["at the focus" mold l "opposite" mold r]]
]
--test-- "a gradient's arguments which do not fit are skipped" [
	d: draw 4x4 [fill 0.255.0 fill linear [255.0.0 0.0.255] 0x0 fill-all]
	is? (px d 1 1) 0.255.0
]

--test-- "a pen gradient" [
	d: draw 16x8 [clear-all pen linear 255.0.0 0.0.255 0x0 16x0 line-width 8 line 0x4 16x4]
	l: px d 1 4  r: px d 14 4
	any [all [l/1 > l/3  r/3 > r/1]  reform ["left" mold l "right" mold r]]
]
--test-- "a pen gradient is the same as a filled one" [
	a: draw 16x8 [pen linear [255.0.0 0.0.255] 0x0 16x0 line-width 8 line 0x4 16x4]
	b: draw 16x8 [pen off fill linear [255.0.0 0.0.255] 0x0 16x0 box 0x0 16x8]
	(px a 4 4) == (px b 4 4)
]
--test-- "a pen gradient type as a lit-word" [
	(draw 16x8 [pen linear [255.0.0 0.0.255] 0x0 16x0 line-width 8 line 0x4 16x4])
	== draw 16x8 [pen 'linear [255.0.0 0.0.255] 0x0 16x0 line-width 8 line 0x4 16x4]
]
--test-- "a conic pen gradient" [
	d: draw 16x16 [pen conic [255.0.0 0.0.255] 8x8 line-width 4 box 2x2 12x12]
	(px d 3 8) <> (px d 13 8)
]

--test-- "an image! is used as a fill pattern" [
	d: draw 8x8 [clear-all fill src tile fill-all]
	is? (px d 0 0) 0.255.0
]
--test-- "an image handle is used as a fill pattern" [
	pat: image src
	d: draw 8x8 [clear-all fill pat tile fill-all]
	is? (px d 0 0) 0.255.0
]
;; NOTE: a pattern pen used to set the FILL style, so nothing was stroked with
;; it - the line came out in the default (black) stroke style.
--test-- "an image! is used as a stroke pattern" [
	d: draw 16x16 [clear-all pen src line-width 5 line 0x8 16x8]
	t: px d 8 8
	any [t/2 > t/1  reform ["stroke pattern ignored, got" mold t]]
]

--test-- "alpha makes the fill translucent" [
	d: draw 8x8 [clear-all alpha 0.5 fill 255.0.0 fill-all]
	a: pa d 0 0
	any [all [a > 50  a < 210]  reform ["alpha" a]]
]
--test-- "blend accepts a mode word"       [image? draw 8x8 [blend multiply fill 128.128.128 fill-all]]
--test-- "blend none restores the default" [image? draw 8x8 [blend multiply blend none fill 255.0.0 fill-all]]


;;=============================================================================
group "draw: line-pattern"
;;=============================================================================

;; a 2 wide line across the image; the pixels of row 3 are inside it
dashed: func [pattern [block!]] [
	draw 32x8 compose [clear-all line-width 2 (pattern) line 0x4 32x4]
]
;; the alpha of the pixels inside the first dash, the first gap and the next dash
runs: func [img] [reduce [pa img 1 3  pa img 5 3  pa img 9 3]]

--test-- "a line is solid by default" [[255 255 255] == runs dashed []]
--test-- "line-pattern dashes a line" [[255 0 255] == runs dashed [line-pattern 4 4]]
--test-- "the lengths in a block" [
	(dashed [line-pattern 4 4]) == dashed [line-pattern [4 4]]
]
--test-- "the lengths in a vector" [
	(dashed [line-pattern 4 4]) == dashed [line-pattern #(f64! [4 4])]
]
--test-- "the lengths from variables" [
	dash: 4  lengths: [4 4]  vec: #(f64! [4 4])
	all [
		(dashed [line-pattern 4 4]) == dashed [line-pattern dash 4]
		(dashed [line-pattern 4 4]) == dashed [line-pattern lengths]
		(dashed [line-pattern 4 4]) == dashed [line-pattern vec]
	]
]
--test-- "decimal lengths" [(dashed [line-pattern 4 4]) == dashed [line-pattern 4.0 4.0]]
--test-- "an odd count of lengths is repeated" [[255 0 255] == runs dashed [line-pattern 4]]
--test-- "the offset shifts the pattern" [[0 255 0] == runs dashed [line-pattern 4 4 offset 4]]
--test-- "the offset as a lit-word" [
	(dashed [line-pattern 4 4 offset 4]) == dashed [line-pattern 4 4 'offset 4]
]
--test-- "the offset after a block" [
	(dashed [line-pattern 4 4 offset 4]) == dashed [line-pattern [4 4] offset 4]
]
--test-- "a new pattern starts with the offset 0" [
	[255 0 255] == runs dashed [line-pattern 4 4 offset 4 line-pattern 4 4]
]
--test-- "none, off, false and an empty block make it solid again" [
	all [
		[255 255 255] == runs dashed [line-pattern 4 4 line-pattern none]
		[255 255 255] == runs dashed [line-pattern 4 4 line-pattern off]
		[255 255 255] == runs dashed [line-pattern 4 4 line-pattern false]
		[255 255 255] == runs dashed [line-pattern 4 4 line-pattern []]
	]
]
--test-- "push restores the pattern" [
	[255 255 255] == runs dashed [push [line-pattern 4 4]]
]
--test-- "a scoped block restores the pattern" [
	[255 255 255] == runs dashed [translate 0x0 [line-pattern 4 4]]
]
--test-- "the command after the lengths is still evaluated" [
	d: draw 32x8 [clear-all line-pattern 4 4 pen off fill 255.0.0 box 0x0 2x2]
	is? (px d 0 0) 255.0.0
]
--test-- "shapes are dashed too" [
	d: draw 32x32 [clear-all line-width 2 line-pattern 4 4 box 4x4 28x28]
	;; the top edge (wherever the pattern starts) has both dashes and gaps
	alphas: collect [repeat x 20 [keep pa d 5 + x 4]]
	all [find alphas 255  find alphas 0  true]
]
--test-- "invalid lengths are skipped" [
	all [
		[255 255 255] == runs dashed [line-pattern -1 4]
		[255 255 255] == runs dashed [line-pattern 0 0]
		[255 255 255] == runs dashed [line-pattern [4 "x"]]
		[255 255 255] == runs dashed [line-pattern #(f32! [4 4])]
		[255 255 255] == runs dashed [line-pattern "4 4"]
		[255 255 255] == runs dashed [line-pattern 4 4 offset "x"]
	]
]
--test-- "at most 64 lengths" [
	all [
		(dashed [line-pattern 4 4]) == dashed compose [line-pattern (append/dup copy [] 4 64)]
		[255 255 255] == runs dashed compose [line-pattern (append/dup copy [] 4 65)]
	]
]

;;=============================================================================
group "draw: keyword arguments"
;;=============================================================================
;; A keyword argument is a word or a lit-word, recognized before it would be
;; evaluated, so a native (`round`) or a variable (`linear`) named the same
;; does not hide it. A word whose value is a keyword works too, and a
;; get-word always means the value.
;; NOTE: a gradient type used to be recognized only as a word which had no
;; value, the arc types only as words, and any word of the `line-join` range
;; was taken (`pie` meant `round`).

grad: func [type] [draw 16x4 compose [fill (type) 255.0.0 0 0.0.255 1 0x0 16x0 fill-all]]
--test-- "a gradient type as a lit-word" [(grad 'linear) == grad to lit-word! 'linear]
--test-- "a gradient type from a variable" [
	kind: 'linear
	(draw 16x4 [fill kind 255.0.0 0 0.0.255 1 0x0 16x0 fill-all]) == grad 'linear
]
--test-- "a variable named like a keyword does not hide it" [
	use [linear] [
		linear: 0.255.0
		d: draw 16x4 [fill linear 255.0.0 0 0.0.255 1 0x0 16x0 fill-all]
	]
	t: px d 1 2
	any [all [t/1 > t/3  t/2 < 50]  reform ["got" mold t]]
]
--test-- "a get-word is always the value" [
	use [linear] [
		linear: 0.255.0
		d: draw 4x4 [fill :linear fill-all]
	]
	is? (px d 2 2) 0.255.0
]

--test-- "a get-word holding a keyword is that keyword" [
	kind: 'linear
	(draw 16x4 [fill :kind 255.0.0 0 0.0.255 1 0x0 16x0 fill-all]) == grad 'linear
]
--test-- "a get-word reaches a variable named like a keyword" [
	use [linear] [
		linear: 'radial
		a: draw 16x16 [fill :linear 255.0.0 0 0.0.255 1 8x8 8x8 8 fill-all]
	]
	a == draw 16x16 [fill radial 255.0.0 0 0.0.255 1 8x8 8x8 8 fill-all]
]
--test-- "an optional keyword from a get-word" [
	kind: 'pie
	b: draw 16x16 [clear-all fill 255.0.0 arc 8x8 7x7 0 90 :kind]
	kind: 0x0
	c: draw 16x16 [clear-all fill 255.0.0 arc 8x8 7x7 0 90 :kind]
	all [
		b == draw 16x16 [clear-all fill 255.0.0 arc 8x8 7x7 0 90 pie]
		c == draw 16x16 [clear-all fill 255.0.0 arc 8x8 7x7 0 90]
	]
]

q: make image! [2x2 0.0.0]  q/1: 255.0.0  q/2: 0.255.0  q/3: 0.0.255  q/4: 255.255.255
quad-fill: func [mode] [draw 8x8 compose [fill q (mode) fill-all]]
--test-- "an image fill's extend mode as a word" [
	d: quad-fill 'flip
	all [(px d 2 0) == 0.255.0  (px d 3 0) == 255.0.0]
]
--test-- "an image fill's extend mode as a lit-word" [(quad-fill 'flip) == quad-fill to lit-word! 'flip]
--test-- "an image fill's extend mode from a variable" [
	m: 'flip
	(draw 8x8 [fill q m fill-all]) == quad-fill 'flip
]
--test-- "an image fill's extend mode as an integer" [(quad-fill 2) == quad-fill 'flip]
--test-- "an image fill is repeated by default" [(quad-fill []) == quad-fill 'tile]

;; A right angle drawn 8 wide: the outer corner pixel (13, 3) is covered by a
;; miter join only.
join-at: func [join] [px draw 16x16 compose [pen 0.0.0 line-width 8 line-join (join) line 2x6 10x6 10x14] 13 3]
--test-- "line-join miter"  [is? join-at 'miter 0.0.0]
--test-- "line-join bevel"  [is? join-at 'bevel 255.255.255]
--test-- "line-join round is the join, not the native" [(join-at 'round) <> (join-at 'miter)]
--test-- "line-join as a lit-word" [is? join-at to lit-word! 'bevel 255.255.255]
--test-- "line-join as an integer" [(join-at 1) == join-at 'bevel]
--test-- "a word which is not a line-join is skipped" [
	;; skipped, so the default (miter) join stays
	;; NOTE: `pie` used to be taken as `round`.
	(join-at 'pie) == join-at 'miter
]
sharp: func [join] [draw 40x16 compose [pen 0.0.0 line-width 6 line-join (join) line 2x4 30x8 2x12]]
--test-- "line-join miter-round and miter-revert (as in AGG)" [
	all [
		(sharp 'miter-round)  == sharp [miter round]
		(sharp 'miter-revert) == sharp [miter bevel]
	]
]
--test-- "line-join miter with lit-words" [
	all [
		(sharp [miter round]) == sharp ['miter 'round]
		(sharp [miter bevel]) == sharp ['miter 'bevel]
	]
]
--test-- "the miter variants differ" [
	all [
		(sharp 'miter) <> sharp [miter bevel]
		(sharp 'miter) <> sharp [miter round]
		(sharp [miter bevel]) <> sharp [miter round]
	]
]
--test-- "line-join miter alone is still followed by a command" [
	d: draw 8x8 [line-join miter fill 255.0.0 fill-all]
	is? (px d 4 4) 255.0.0
]

;; The end of a 4 wide line from 4x4 to 8x4: the pixel (9, 4) is covered by
;; a square cap, partly by a round one, not by a butt one.
;; NOTE: the caps used to be taken only as integers.
cap-at: func [cap] [pa draw 16x8 compose [clear-all line-width 4 line-cap (cap) line 4x4 8x4] 9 4]
--test-- "line-cap butt"   [is? cap-at 'butt 0]
--test-- "line-cap square" [is? cap-at 'square 255]
--test-- "line-cap round"  [a: cap-at 'round  all [a > 0  a < 255]]
--test-- "line-cap as a lit-word"  [is? cap-at to lit-word! 'square 255]
--test-- "line-cap as an integer"  [is? cap-at 1 255]
--test-- "line-cap from a variable" [
	cap: 'square
	is? (pa draw 16x8 [clear-all line-width 4 line-cap cap line 4x4 8x4] 9 4) 255
]
--test-- "a line-join is not a line-cap" [
	;; skipped, so the default (butt) cap stays
	(cap-at 'miter) == cap-at 'butt
]
--test-- "different caps at the start and the end" [
	d: draw 16x8 [clear-all line-width 4 line-cap butt square line 4x4 8x4]
	all [0 == pa d 2 4  255 == pa d 9 4]
]
--test-- "line-cap followed by the triangle command" [
	d: draw 16x16 [clear-all pen off fill 255.0.0 line-cap round triangle 0x0 16x0 0x16]
	is? (px d 3 3) 255.0.0
]
--test-- "line-cap with triangle as the end cap" [
	a: draw 16x8 [clear-all line-width 4 line-cap butt triangle line 4x4 8x4]
	b: draw 16x8 [clear-all line-width 4 line-cap butt line 4x4 8x4]
	a <> b
]

grey: [fill 128.128.128 fill-all]
--test-- "blend with a word" [
	is? (px draw 4x4 compose [(grey) blend multiply (grey)] 2 2) 64.64.64
]
--test-- "blend with a lit-word" [
	is? (px draw 4x4 compose [(grey) blend 'multiply (grey)] 2 2) 64.64.64
]
--test-- "blend from a variable" [
	m: 'multiply
	is? (px draw 4x4 compose [(grey) blend m (grey)] 2 2) 64.64.64
]
--test-- "blend as an integer" [
	is? (px draw 4x4 compose [(grey) blend 15 (grey)] 2 2) 64.64.64
]
--test-- "blend with a word which is not a mode is skipped" [
	;; skipped, so multiply stays
	is? (px draw 4x4 compose [(grey) blend multiply blend round (grey)] 2 2) 64.64.64
]

pie-at: func [type] [draw 16x16 compose [clear-all fill 255.0.0 arc 8x8 7x7 0 90 (type)]]
--test-- "arc pie is not the plain arc" [(pie-at 'pie) <> pie-at []]
--test-- "arc type as a lit-word" [(pie-at 'pie) == pie-at to lit-word! 'pie]
--test-- "arc type from a variable" [
	kind: 'pie
	(draw 16x16 [clear-all fill 255.0.0 arc 8x8 7x7 0 90 kind]) == pie-at 'pie
]
--test-- "arc closed is the same as pie" [(pie-at 'closed) == pie-at 'pie]
--test-- "arc open is the same as no type" [(pie-at 'open) == pie-at []]
--test-- "an arc followed by another command draws both" [
	d: draw 16x16 [clear-all fill 255.0.0 arc 8x8 7x7 0 90 box 0x0 2x2]
	0 < pa d 1 1
]

;;=============================================================================
group "draw: splines"
;;=============================================================================
;; The spline interpolates its knots, so a spline through three collinear
;; points is a straight line through all of them.

;; NOTE: the last knot is at x = 16 and the default cap is a butt one, so the
;; stroke ends exactly on the left edge of pixel column 16 and covers none of
;; it - the last column which gets any coverage is 15.
--test-- "a spline passes through its knots" [
	d: draw 17x17 [clear-all pen 255.0.0 line-width 3 spline 0x8 8x8 16x8]
	all [0 < pa d 0 8  0 < pa d 8 8  0 < pa d 15 8  0 == pa d 8 0]
]
--test-- "a stroke reaches the last knot with a square cap" [
	d: draw 17x17 [clear-all pen 255.0.0 line-width 3 line-cap 1 spline 0x8 8x8 16x8]
	0 < pa d 16 8
]
--test-- "a spline is filled like a polygon" [
	d: draw 17x17 [clear-all fill 255.0.0 spline 2x8 8x2 14x8 8x14]
	(px d 8 8) == 255.0.0
]
--test-- "closed is accepted after the points (Red)" [
	d: draw 17x17 [clear-all fill 255.0.0 spline 2x8 8x2 14x8 8x14 closed]
	(px d 8 8) == 255.0.0
]
--test-- "closed is accepted before the points (Rebol2)" [
	d: draw 17x17 [clear-all fill 255.0.0 spline closed 2x8 8x2 14x8 8x14]
	(px d 8 8) == 255.0.0
]
--test-- "closed as a lit-word" [
	a: draw 17x17 [clear-all fill 255.0.0 spline 2x8 8x2 14x8 8x14 closed]
	b: draw 17x17 [clear-all fill 255.0.0 spline 2x8 8x2 14x8 8x14 'closed]
	a == b
]
--test-- "the Rebol2 segment count is accepted and ignored" [
	a: draw 17x17 [clear-all fill 255.0.0 spline 2x8 8x2 14x8 8x14 closed]
	b: draw 17x17 [clear-all fill 255.0.0 spline 10 closed 2x8 8x2 14x8 8x14]
	(px a 8 8) == (px b 8 8)
]
--test-- "points from a block"  [
	d: draw 17x17 [clear-all pen 255.0.0 line-width 3 spline [0x8 8x8 16x8]]
	0 < pa d 8 8
]
--test-- "points from an #(f64!) vector" [
	v: #(f64! [0.0 8.0 8.0 8.0 16.0 8.0])
	d: draw 17x17 [clear-all pen 255.0.0 line-width 3 spline v]
	0 < pa d 8 8
]
--test-- "two knots give a straight line" [
	d: draw 17x17 [clear-all pen 255.0.0 line-width 3 spline 0x8 16x8]
	all [0 < pa d 8 8  0 == pa d 8 0]
]
--test-- "a single knot draws nothing" [
	d: draw 17x17 [clear-all pen 255.0.0 line-width 3 spline 8x8]
	0 == pa d 8 8
]
--test-- "repeated knots are dropped, not drawn twice" [
	a: draw 17x17 [clear-all pen 255.0.0 line-width 3 spline 0x8 8x8 16x8]
	b: draw 17x17 [clear-all pen 255.0.0 line-width 3 spline 0x8 8x8 8x8 16x8]
	(px a 8 8) == (px b 8 8)
]
--test-- "a spline is also a path command" [
	p: path [spline 0x8 8x0 16x8]
	all [handle? p  3 <= p/size]
]
--test-- "a spline continues the path it is appended to" [
	;; the current position becomes the first knot, so no new subpath starts
	a: path [move 0x8 spline 8x0 16x8]
	b: path [spline 0x8 8x0 16x8]
	a/size == b/size
]
;; A dialect command which cannot be understood is skipped, not an error, so
;; these check the recovery rather than a refusal.
--test-- "a spline without any point is skipped" [
	d: draw 8x8 [clear-all spline fill 255.0.0 fill-all]
	is? (px d 0 0) 255.0.0
]
--test-- "a spline with a 32bit vector is skipped" [
	v: #(i32! [0 8 8 8])
	d: draw 8x8 [clear-all spline v fill 255.0.0 fill-all]
	is? (px d 0 0) 255.0.0
]

;;=============================================================================
group "draw: blocks and set-words between commands"
;;=============================================================================
;; As in Red: a block is drawn as if its commands were in its place (the state
;; is not isolated), and a set-word is skipped.

--test-- "a block between commands" [
	(draw 16x16 [[fill 255.0.0 box 0x0 8x8] box 8x8 8x8])
	== draw 16x16 [fill 255.0.0 box 0x0 8x8 box 8x8 8x8]
]
--test-- "a block does not isolate the state" [
	d: draw 16x16 [[fill 255.0.0] box 4x4 12x12]
	is? (px d 8 8) 255.0.0
]
--test-- "nested and empty blocks" [
	(draw 16x16 [[] [[fill 255.0.0] [] [box 0x0 8x8]]])
	== draw 16x16 [fill 255.0.0 box 0x0 8x8]
]
--test-- "a block of commands from compose" [
	cmds: [fill 255.0.0 box 0x0 8x8]
	(draw 16x16 compose/only [(cmds) box 8x8 4x4]) == draw 16x16 [fill 255.0.0 box 0x0 8x8 box 8x8 4x4]
]
--test-- "a block of commands from a variable" [
	sq: [box 0x0 4x4]
	all [
		(draw 16x16 [fill 255.0.0 sq translate 8x8 sq])
		== draw 16x16 [fill 255.0.0 box 0x0 4x4 translate 8x8 box 0x0 4x4]
		(draw 16x16 [fill 255.0.0 :sq]) == draw 16x16 [fill 255.0.0 box 0x0 4x4]
	]
]
--test-- "a variable which is not a block is not a command" [
	n: 42
	(draw 16x16 [fill 255.0.0 n box 0x0 4x4]) == draw 16x16 [fill 255.0.0 box 0x0 4x4]
]
--test-- "set-words are skipped" [
	(draw 16x16 [start: fill 255.0.0 here: box 0x0 8x8 end:])
	== draw 16x16 [fill 255.0.0 box 0x0 8x8]
]
--test-- "a block argument is still taken by its command" [
	(draw 16x16 [fill 255.0.0 shape [move 0x0 line 8x0 8x8 close]])
	== draw 16x16 [fill 255.0.0 polygon 0x0 8x0 8x8]
]
--test-- "a block which contains itself is stopped" [
	loop-blk: [fill 255.0.0 fill-all loop-blk]
	d: draw 8x8 loop-blk
	is? (px d 4 4) 255.0.0
]

;;=============================================================================
group "draw: push"
;;=============================================================================
;; Each test changes one part of the state inside `push` and then draws with
;; it outside - the drawing must use the state from before the `push`.

--test-- "push restores the fill" [
	d: draw 16x16 [clear-all pen off fill 255.0.0 push [fill 0.255.0] box 0x0 16x16]
	is? (px d 8 8) 255.0.0
]
--test-- "push restores a disabled fill" [
	d: draw 16x16 [clear-all pen off fill off push [fill 0.255.0] box 0x0 16x16]
	0 == pa d 8 8
]
--test-- "push restores the pen" [
	d: draw 16x16 [clear-all pen 255.0.0 line-width 4 push [pen 0.255.0] line 0x8 16x8]
	is? (px d 8 8) 255.0.0
]
--test-- "push restores a disabled pen" [
	d: draw 16x16 [clear-all pen off line-width 4 push [pen 0.255.0] line 0x8 16x8]
	0 == pa d 8 8
]
--test-- "push restores the line width" [
	d: draw 16x16 [clear-all pen 255.0.0 line-width 2 push [line-width 12] line 0x8 16x8]
	0 == pa d 8 2
]
--test-- "push restores the matrix" [
	d: draw 16x16 [clear-all pen off fill 255.0.0 push [translate 8x8] box 0x0 4x4]
	all [(px d 2 2) == 255.0.0  0 == pa d 10 10]
]
--test-- "push restores the clip" [
	d: draw 16x16 [clear-all pen off fill 255.0.0 push [clip 0x0 4x4] box 0x0 16x16]
	is? (px d 12 12) 255.0.0
]
--test-- "push restores the alpha" [
	d: draw 16x16 [clear-all pen off fill 255.0.0 push [alpha 0.2] box 0x0 16x16]
	255 == pa d 8 8
]
--test-- "push restores the blend mode" [
	d: draw 16x16 [clear-all pen off fill 255.0.0 push [blend clear] box 0x0 16x16]
	all [(px d 8 8) == 255.0.0  255 == pa d 8 8]
]
--test-- "push restores the point size" [
	d: draw 16x16 [clear-all pen off fill 255.0.0 point-size 2 push [point-size 12] point 8x8]
	0 == pa d 8 3
]
--test-- "push restores a fill gradient" [
	d: draw 16x16 [
		clear-all pen off fill linear [255.0.0 0.0.255] 0x0 16x0
		push [fill linear [0.255.0 0.255.0] 0x0 16x0]
		box 0x0 16x16
	]
	l: px d 1 8  r: px d 14 8
	any [
		all [l/2 < 50  r/2 < 50  l/1 > r/1  r/3 > l/3]
		reform ["left" mold l "right" mold r]
	]
]
--test-- "push restores an image fill" [
	red-img: make image! [4x4 255.0.0]
	d: draw 16x16 [clear-all pen off fill red-img push [fill src] box 0x0 16x16]
	is? (px d 2 2) 255.0.0
]
--test-- "push nests" [
	d: draw 16x16 [
		clear-all pen off fill 255.0.0
		push [fill 0.255.0 push [fill 0.0.255] box 0x0 8x16]
		box 8x0 16x16
	]
	all [(px d 4 8) == 0.255.0  (px d 12 8) == 255.0.0]
]
--test-- "the state set inside push is used inside it" [
	d: draw 16x16 [clear-all pen off fill 255.0.0 push [fill 0.255.0 box 0x0 16x16]]
	is? (px d 8 8) 0.255.0
]
--test-- "clip none in a push ends with it" [
	d: draw 8x8 [clear-all clip 0x0 4x4 push [clip none] pen off fill 255.0.0 fill-all]
	all [255 == pa d 1 1  0 == pa d 6 6]
]
--test-- "push takes a block from a variable" [
	b: [fill 0.255.0 box 0x0 16x16]
	d: draw 16x16 [clear-all pen off fill 255.0.0 push b]
	is? (px d 8 8) 0.255.0
]
--test-- "push without a block is skipped" [
	d: draw 8x8 [clear-all push 1x1 fill 255.0.0 fill-all]
	is? (px d 4 4) 255.0.0
]

;;=============================================================================
group "draw: clear-clip"
;;=============================================================================
;; `raw` reads a whole pixel (alpha included) as it is stored - premultiplied.
raw: func ["Returns a pixel as stored" img [image!] x [integer!] y [integer!]][
	img/(1 + x + (y * img/width))
]
red-bg: [pen off fill 255.0.0 fill-all clip 0x0 4x4]
--test-- "clear-clip uses the color as given" [
	d: draw 4x4 [clear-clip 75.150.225]
	is? (raw d 2 2) 75.150.225.255
]
--test-- "clear-clip clears only the clip area" [
	d: draw 8x8 compose [(red-bg) clear-clip]
	all [0 == pa d 1 1  (raw d 6 6) == 255.0.0.255]
]
--test-- "clear-clip with a translucent color replaces the clip area with it" [
	d: draw 8x8 compose [(red-bg) clear-clip 0.0.255.128]
	t: raw d 1 1
	all [true == near?/within t 0.0.128 1  t/4 == 128  (raw d 6 6) == 255.0.0.255]
]
--test-- "clear-clip and the matrix" [
	;; the clip area is in device coordinates
	d: draw 8x8 compose [(red-bg) translate 4x4 scale 2 clear-clip]
	all [0 == pa d 1 1  255 == pa d 6 6]
]
--test-- "clear-clip does not use the alpha and blend mode" [
	a: draw 4x4 [clear-all alpha 50% blend multiply clear-clip 255.0.0]
	b: draw 4x4 [clear-all clear-clip 255.0.0]
	a == b
]
--test-- "clear-clip keeps the state" [
	;; the fill and the alpha are still used after it
	d: draw 8x8 [clear-all pen off fill 0.0.255 alpha 50% clear-clip box 0x0 4x4]
	t: raw d 2 2
	all [t/1 == 0  t/3 > 100  t/4 > 100  t/4 < 160  0 == pa d 6 6]
]
--test-- "clear-clip from a variable" [
	c: 0.255.0
	is? (raw draw 4x4 [clear-clip c] 2 2) 0.255.0.255
]

;;=============================================================================
group "draw: skew, transform, matrix and invert-matrix"
;;=============================================================================

;; `transform center angle scale-x scale-y offset` moves the center to the
;; origin, scales, rotates, and moves it back plus the offset - all in the
;; current coordinates, like the single commands.
--test-- "transform without an earlier matrix" [
	d: draw 16x16 [clear-all transform 0x0 0 1 1 4x4 pen off fill 255.0.0 box 0x0 4x4]
	all [(px d 6 6) == 255.0.0  0 == pa d 2 2]
]
--test-- "transform scales in the current coordinates" [
	;; the box 0x0..2x2 scaled by 2 is 0x0..4x4, which the translate moves to 8x8..12x12
	d: draw 16x16 [clear-all translate 8x8 transform 0x0 0 2 2 0x0 pen off fill 255.0.0 box 0x0 2x2]
	all [(px d 10 10) == 255.0.0  0 == pa d 2 2  0 == pa d 14 14]
]
--test-- "transform is the same as its single steps" [
	a: draw 32x32 [
		translate 2x3
		transform 4x4 90 2 1 3x2
		pen off fill 255.0.0 box 0x0 4x2
	]
	b: draw 32x32 [
		translate 2x3
		translate 7x6 rotate 90 scale 2x1 translate -4x-4  ;; offset + center, ..., -center
		pen off fill 255.0.0 box 0x0 4x2
	]
	a == b
]
--test-- "transform's center is optional" [
	a: draw 16x16 [translate 8x8 transform 90 2 1 0x0 pen off fill 255.0.0 box 0x0 2x2]
	b: draw 16x16 [translate 8x8 transform 0x0 90 2 1 0x0 pen off fill 255.0.0 box 0x0 2x2]
	a == b
]
--test-- "transform with a block" [
	(draw 16x16 [clear-all transform 30 1 1 4x4 [pen off fill 255.0.0 box 0x0 2x2] box 8x8 10x10])
	== draw 16x16 [clear-all push [transform 30 1 1 4x4 pen off fill 255.0.0 box 0x0 2x2] box 8x8 10x10]
]

;; NOTE: the translations below have a y part - an x shear and a translation
;; along x alone commute, so they could not show the difference.
--test-- "skew around the origin is skew without a pivot" [
	a: draw 32x16 [translate 8x4 skew 30x0 pen off fill 255.0.0 box 0x0 4x8]
	b: draw 32x16 [translate 8x4 skew 30x0 0x0 pen off fill 255.0.0 box 0x0 4x8]
	a == b
]
--test-- "skew around a pivot after a translate" [
	;; (x, y) -> (x + y - 8, y), then moved by 8x4: at the local y = 6 (the
	;; screen y = 10) the box spans the screen x = 6..10
	d: draw 32x16 [clear-all translate 8x4 skew 45x0 0x8 pen off fill 255.0.0 box 0x0 4x8]
	all [(px d 7 10) == 255.0.0  0 == pa d 12 10]
]
--test-- "skew with a number is the x angle" [
	a: draw 32x16 [pen off fill 255.0.0 skew 45 box 0x0 4x16]
	b: draw 32x16 [pen off fill 255.0.0 skew 45x0 box 0x0 4x16]
	a == b
]
--test-- "skew x is in degrees" [
	;; (x, y) -> (x + y, y): at y = 12 the box spans x = 12..16
	d: draw 32x16 [clear-all pen off fill 255.0.0 skew 45x0 box 0x0 4x16]
	all [(px d 13 12) == 255.0.0  0 == pa d 2 12  0 == pa d 18 12]
]
--test-- "skew y is in degrees" [
	;; (x, y) -> (x, y + x): at x = 12 the box spans y = 12..16
	d: draw 16x32 [clear-all pen off fill 255.0.0 skew 0x45 box 0x0 16x4]
	all [(px d 12 13) == 255.0.0  0 == pa d 12 2  0 == pa d 12 18]
]
--test-- "skew with a block" [
	(draw 16x16 [clear-all skew 20 [pen off fill 255.0.0 box 0x0 8x8] box 10x10 12x12])
	== draw 16x16 [clear-all push [skew 20 pen off fill 255.0.0 box 0x0 8x8] box 10x10 12x12]
]

--test-- "matrix from a block" [
	(draw 16x16 [clear-all matrix [1 0 0 1 4 4] pen off fill 255.0.0 box 0x0 4x4])
	== draw 16x16 [clear-all translate 4x4 pen off fill 255.0.0 box 0x0 4x4]
]
--test-- "matrix from a vector" [
	(draw 16x16 [clear-all matrix #(f64! [2 0 0 2 0 0]) pen off fill 255.0.0 box 0x0 4x4])
	== draw 16x16 [clear-all scale 2 pen off fill 255.0.0 box 0x0 4x4]
]
--test-- "matrix replaces the matrix" [
	(draw 16x16 [clear-all scale 3 matrix [1 0 0 1 4 4] pen off fill 255.0.0 box 0x0 4x4])
	== draw 16x16 [clear-all translate 4x4 pen off fill 255.0.0 box 0x0 4x4]
]
--test-- "a matrix of fewer than 6 values is skipped" [
	(draw 16x16 [clear-all matrix [1 0 0 1 4] pen off fill 255.0.0 box 0x0 4x4])
	== draw 16x16 [clear-all pen off fill 255.0.0 box 0x0 4x4]
]
--test-- "invert-matrix" [
	;; the inverse of a translation by 4x4 is one by -4x-4
	(draw 16x16 [clear-all translate 4x4 invert-matrix pen off fill 255.0.0 box 4x4 12x12])
	== draw 16x16 [clear-all pen off fill 255.0.0 box 0x0 8x8]
]
--test-- "invert-matrix of a matrix which cannot be inverted is skipped" [
	(draw 16x16 [clear-all scale 0 invert-matrix reset-matrix pen off fill 255.0.0 box 0x0 4x4])
	== draw 16x16 [clear-all pen off fill 255.0.0 box 0x0 4x4]
]

;;=============================================================================
group "draw: scoped transformations and clip"
;;=============================================================================
;; As in Red, a transformation or a clip may be followed by a block: only the
;; commands in it are drawn with it, in an isolated state (like in `push`).
;; NOTE: the block used to be drawn in place, so the change stayed.

dot-at: [pen off fill 255.0.0 box 0x0 2x2]
--test-- "translate with a block" [
	(draw 16x16 compose/deep [clear-all translate 8x8 [(dot-at)] (dot-at)])
	== draw 16x16 compose/deep [clear-all push [translate 8x8 (dot-at)] (dot-at)]
]
--test-- "the matrix is restored after the block" [
	d: draw 16x16 compose/deep [clear-all translate 8x8 [] (dot-at)]
	all [(px d 1 1) == 255.0.0  0 == pa d 9 9]
]
--test-- "the state is isolated in the block" [
	d: draw 16x16 [clear-all translate 4x4 [pen off fill 255.0.0] box 8x8 12x12]
	0 == pa d 10 10   ;; no fill after the block
]
--test-- "scale and rotate with a block" [
	all [
		(draw 16x16 compose/deep [clear-all scale 2 [(dot-at)]])       == draw 16x16 compose/deep [clear-all push [scale 2 (dot-at)]]
		(draw 16x16 compose/deep [clear-all scale 2x3 [(dot-at)]])     == draw 16x16 compose/deep [clear-all push [scale 2x3 (dot-at)]]
		(draw 16x16 compose/deep [clear-all rotate 90 8x8 [(dot-at)]]) == draw 16x16 compose/deep [clear-all push [rotate 90 8x8 (dot-at)]]
		(draw 16x16 compose/deep [clear-all rotate 45 [(dot-at)]])     == draw 16x16 compose/deep [clear-all push [rotate 45 (dot-at)]]
	]
]
--test-- "clip with a block" [
	d: draw 16x16 [clear-all clip 0x0 8x16 [pen off fill 255.0.0 fill-all] pen off fill 0.0.255 box 0x0 16x16]
	all [(px d 4 8) == 0.0.255  (px d 12 8) == 0.0.255]
]
--test-- "clip with a block is limited to it" [
	d: draw 16x16 [clear-all clip 0x0 8x16 [pen off fill 255.0.0 fill-all] pen off fill 0.0.255 box 0x0 16x2]
	all [(px d 4 8) == 255.0.0  0 == pa d 12 8  (px d 12 1) == 0.0.255]
]
--test-- "nested scoped blocks" [
	(draw 16x16 compose/deep [clear-all translate 4x0 [translate 0x4 [(dot-at)] (dot-at)] (dot-at)])
	== draw 16x16 compose/deep [clear-all push [translate 4x0 push [translate 0x4 (dot-at)] (dot-at)] (dot-at)]
]
--test-- "a scope from a variable" [
	b: [box 0x0 2x2]
	a: draw 16x16 [clear-all pen off fill 255.0.0 translate 8x8 b box 0x0 2x2]
	all [
		a == draw 16x16 [clear-all pen off fill 255.0.0 translate 8x8 :b box 0x0 2x2]
		a == draw 16x16 [clear-all pen off fill 255.0.0 translate 8x8 [box 0x0 2x2] box 0x0 2x2]
		(px a 9 9) == 255.0.0  (px a 1 1) == 255.0.0
	]
]
--test-- "a command after a transformation is not its scope" [
	;; (`box` is a command name, so it is not taken as a variable)
	d: draw 16x16 [clear-all pen off fill 255.0.0 translate 8x8 box 0x0 2x2]
	all [(px d 9 9) == 255.0.0  0 == pa d 1 1]
]

;;=============================================================================
group "draw: vector arguments"
;;=============================================================================
;; NOTE: the position of a vector used to be subtracted from its tail
;; unchecked, so one positioned past the tail (a vector cleared after the
;; position was taken) was read far past its end. Such an argument, and one
;; with not even one point, is skipped and the evaluation continues.
empty-v: make vector! [f64! 0]
one-v:   #(f64! [1.0])
stale-v: at v: #(f64! [0.0 0.0 8.0 8.0 0.0 8.0 8.0 0.0 1.0 1.0 0.0 0.0]) 3
clear v

foreach [label vec] reduce ["an empty vector" empty-v  "a single number" one-v  "a position past the tail" stale-v][
	foreach cmd [line polygon point triangle spline][
		;; NOTE: only the dialect is composed - a `compose/deep` of the whole
		;; test would evaluate the `(px d 4 4)` paren before the draw.
		blk: compose [(cmd) (vec) pen off fill 255.0.0 box 0x0 8x8]
		--test-- ajoin [mold cmd " with " label " is skipped"] [
			d: draw 8x8 blk
			is? (px d 4 4) 255.0.0
		]
	]
]
--test-- "a line mesh: a vector of points and one of edges" [
	d: draw 16x16 [clear-all pen 255.0.0 line-width 4 line #(f64! [0 8 16 8]) #(i32! [0 1])]
	is? (px d 8 8) 255.0.0
]
--test-- "a line mesh with edges positioned past the tail is skipped" [
	e: at w: #(i32! [0 1 0 1]) 3
	clear w
	d: draw 16x16 compose [clear-all pen 255.0.0 line-width 4 line #(f64! [0 8 16 8]) (e) fill 0.0.255 fill-all]
	is? (px d 8 8) 0.0.255
]
--test-- "points from a vector at a position" [
	d: draw 16x16 compose [clear-all pen off fill 255.0.0 point-size 4 point (at #(f64! [99 99 4 4]) 3)]
	all [(px d 4 4) == 255.0.0  0 == pa d 0 0]
]

;;=============================================================================
group "draw: clipping, clearing and the matrix"
;;=============================================================================

--test-- "clear-all makes the image transparent" [
	d: draw 8x8 [fill 255.0.0 fill-all clear-all]
	0 == pa d 0 0
]
--test-- "clear takes a corner and a corner" [
	d: draw 8x8 [fill 255.0.0 fill-all clear 0x0 4x4]
	all [0 == pa d 0 0  255 == pa d 7 7]
]
--test-- "clip limits the drawing" [
	d: draw 8x8 [clear-all clip 0x0 4x4 fill 255.0.0 fill-all]
	all [(px d 0 0) == 255.0.0  0 == pa d 7 7]
]
--test-- "clip none restores the whole area" [
	d: draw 8x8 [clear-all clip 0x0 4x4 clip none fill 255.0.0 fill-all]
	255 == pa d 7 7
]
--test-- "translate moves the drawing" [
	d: draw 8x8 [clear-all pen off translate 4x4 fill 255.0.0 box 0x0 2x2]
	all [(px d 4 4) == 255.0.0  0 == pa d 0 0]
]
--test-- "reset-matrix puts it back" [
	d: draw 8x8 [clear-all pen off translate 4x4 reset-matrix fill 255.0.0 box 0x0 2x2]
	(px d 0 0) == 255.0.0
]
--test-- "scale is accepted as a number and as a pair" [
	all [
		image? draw 8x8 [scale 2 fill 255.0.0 box 0x0 2x2]
		image? draw 8x8 [scale 2x2 fill 255.0.0 box 0x0 2x2]
	]
]
--test-- "rotate is accepted with and without a center" [
	all [
		image? draw 8x8 [rotate 45 fill 255.0.0 box 0x0 2x2]
		image? draw 8x8 [rotate 45 4x4 fill 255.0.0 box 0x0 2x2]
	]
]
;; NOTE: the transforms used to be applied after the current matrix - in
;; device pixels - so a block drawn under a scale fell apart.
;; Each transform works in the current coordinates - the ones the following
;; commands are drawn in - like in SVG, Canvas or PostScript. So a block keeps
;; its shape under any transform set before it.
--test-- "translate after scale is in the scaled units" [
	d: draw 16x16 [clear-all scale 2 translate 4x0 pen off fill 255.0.0 box 0x0 2x2]
	all [(px d 9 1) == 255.0.0  0 == pa d 5 1]
]
--test-- "scale after translate keeps the translation" [
	d: draw 16x16 [clear-all translate 4x0 scale 2 pen off fill 255.0.0 box 0x0 2x2]
	all [(px d 5 1) == 255.0.0  (px d 7 3) == 255.0.0  0 == pa d 9 1]
]
--test-- "a rotate pivot is in the current coordinates" [
	;; 0x0..2x2 turned around (2, 2) is 2x2..4x4, scaled to 4x4..8x8
	d: draw 16x16 [clear-all scale 2 rotate 180 2x2 pen off fill 255.0.0 box 0x0 2x2]
	all [(px d 6 6) == 255.0.0  0 == pa d 1 1]
]

;;=============================================================================
group "draw: images"
;;=============================================================================

--test-- "an image! is blitted" [
	d: draw 8x8 [clear-all image src 0x0]
	all [(px d 0 0) == 0.255.0  0 == pa d 7 7]
]
--test-- "an image handle is blitted" [
	hnd: image src
	d: draw 8x8 [clear-all image hnd 0x0]
	(px d 0 0) == 0.255.0
]
--test-- "a pair! makes an empty image to blit" [image? draw 8x8 [image 4x4 0x0]]
--test-- "a scaled blit fills the given rectangle" [
	d: draw 8x8 [clear-all image src 0x0 8x8]
	all [(px d 0 0) == 0.255.0  (px d 7 7) == 0.255.0]
]
--test-- "a percent scales the image by its own size" [
	d: draw 8x8 [clear-all image src 0x0 200%]
	all [(px d 0 0) == 0.255.0  (px d 7 7) == 0.255.0]
]
--test-- "a percent below 100% shrinks the image" [
	d: draw 8x8 [clear-all image src 0x0 50%]
	all [(px d 0 0) == 0.255.0  0 == pa d 3 3]
]
--test-- "a percent scale from a variable" [
	s: 200%
	d: draw 8x8 [clear-all image src 0x0 s]
	(px d 7 7) == 0.255.0
]
--test-- "a command after a percent scale is still evaluated" [
	d: draw 8x8 [clear-all image src 0x0 50% pen off fill 255.0.0 box 6x6 8x8]
	is? (px d 7 7) 255.0.0
]
;; NOTE: the size of a scaled blit used to be counted twice, so the command
;; which followed it was swallowed.
--test-- "a command after a scaled blit is still evaluated" [
	d: draw 8x8 [clear-all image src 0x0 8x8 pen off fill 255.0.0 box 0x0 2x2]
	is? (px d 0 0) 255.0.0
]
--test-- "a released image handle does not stop the evaluation" [
	dead: image 4x4
	release dead
	d: draw 8x8 [clear-all image dead 0x0 fill 255.0.0 fill-all]
	is? (px d 0 0) 255.0.0
]

;;=============================================================================
group "draw: error recovery"
;;=============================================================================

;; A command which cannot be understood is skipped; the evaluation resumes at
;; the next word which names one.
--test-- "an unknown command is skipped" [
	d: draw 8x8 [nonsense 1 2 fill 255.0.0 fill-all]
	is? (px d 0 0) 255.0.0
]
--test-- "a wrong argument is skipped" [
	d: draw 8x8 ["not a pair" fill 255.0.0 fill-all]
	is? (px d 0 0) 255.0.0
]
--test-- "values before the first command are skipped" [
	d: draw 8x8 [1 "two" 3x3 fill 255.0.0 fill-all]
	is? (px d 0 0) 255.0.0
]
--test-- "a value between commands is skipped" [
	d: draw 8x8 [fill 255.0.0 "x" fill-all]
	is? (px d 0 0) 255.0.0
]
;; NOTE: when the very first value was not a command, the evaluation used to
;; restart from the head of the series instead of the position it was given at.
--test-- "draw starts where the block is positioned" [
	blk: [fill 255.0.0 box 0x0 8x8  99  pen off fill 0.255.0 box 0x0 2x2]
	im: make image! 8x8
	draw im find blk 99
	all [(px im 1 1) == 0.255.0  (px im 5 5) == 255.255.255]
]
--test-- "shape starts where the block is positioned" [
	blk: [move 0x0 line 16x0 16x16 0x16 close  99  move 0x0 line 4x0 4x4 0x4 close]
	d: draw 16x16 compose/only [clear-all fill 255.0.0 shape (find blk 99)]
	all [(px d 2 2) == 255.0.0  0 == pa d 10 10]
]
--test-- "path starts where the block is positioned" [
	blk: [move 0x0 line 16x0 16x16 0x16 close  99  move 0x0 line 4x4]
	q: path find blk 99
	is? q/size 2
]
--test-- "values before the first path command are skipped" [
	d: draw 16x16 [clear-all fill 255.0.0 shape [1 "two" move 0x0 line 4x0 4x4 0x4 close]]
	all [(px d 2 2) == 255.0.0  0 == pa d 10 10]
]
--test-- "an empty dialect leaves the image alone" [
	im: make image! 4x4
	draw im []
	is? (px im 0 0) 255.255.255
]

;;=============================================================================
group "The BLImage handle"
;;=============================================================================

i: image 4x4

--test-- "image returns a handle"        [handle? i]
--test-- "image/size"                    [is? i/size 4x4]
--test-- "image/width"                   [is? i/width 4]
--test-- "image/height"                  [is? i/height 4]
--test-- "image/format is PRGB32"        [is? i/format 1]
--test-- "image/stride is four bytes per pixel" [is? i/stride 16]
--test-- "the handle molds through the extension's callback" [
	did all [find mold i "0#"  find mold i "4x4"]
]
--test-- "an image! is wrapped by the handle" [
	hnd: image src
	is? hnd/size 4x4
]
--test-- "a Rebol image and its handle share the pixels" [
	im: draw 4x4 [fill 255.0.0 fill-all]
	hnd: image im
	draw 8x8 [image hnd 0x0] ;; the handle is only read here
	is? (px im 0 0) 255.0.0
]

--rejects-- "image/nonsense"        [i/nonsense]
--rejects-- "image/width write"     [i/width: 8]
--rejects-- "image with a string"   [image "4x4"]
--rejects-- "image of a missing file" [image %no-such-image-here.png]

;;=============================================================================
group "The BLPath handle"
;;=============================================================================

p: path [move 0x0 line 16x0 line 16x16 close]

--test-- "path returns a handle"   [handle? p]
--test-- "path/size counts the vertices" [3 <= p/size]
--test-- "path/capacity is in bytes, a vertex takes 16" [p/capacity >= (16 * p/size)]
--test-- "the handle molds through the extension's callback" [did find mold p "0#"]

--test-- "a path handle is drawn by shape" [
	d: draw 16x16 [clear-all fill 255.0.0 shape p]
	all [(px d 12 4) == 255.0.0  0 == pa d 2 12]
]
--test-- "shape also takes the dialect inline" [
	d: draw 16x16 [clear-all fill 255.0.0 shape [move 0x0 line 16x0 line 16x16 close]]
	(px d 12 4) == 255.0.0
]
--test-- "the path dialect knows curves and arcs" [
	handle? path [
		move 0x0
		line 4x0
		hline 8 vline 8
		curve 10x0 12x8 16x8
		curv 14x10 16x16
		qcurve 8x16 4x12
		qcurv 0x8
		arc 8x8 4 4 0
		close
	]
]
stroke: func [path] [draw 16x16 compose/only [clear-all pen 0.0.0 line-width 2 shape (path)]]
--test-- "the arc's flags change it" [
	a: stroke [move 2x8 arc 14x8 8 8 0]
	all [a <> stroke [move 2x8 arc 14x8 8 8 0 sweep]  a <> stroke [move 2x8 arc 14x8 8 8 0 large]]
]
;; NOTE: the flags used to be taken only as words, and only in this order.
--test-- "the arc's flags in any order" [
	(stroke [move 2x8 arc 14x8 8 8 0 sweep large]) == stroke [move 2x8 arc 14x8 8 8 0 large sweep]
]
--test-- "the arc's flags as lit-words" [
	(stroke [move 2x8 arc 14x8 8 8 0 sweep large]) == stroke [move 2x8 arc 14x8 8 8 0 'large 'sweep]
]
--test-- "move-by in an empty path is relative to 0x0" [
	(stroke [move 2x2 line 14x14]) == stroke [move-by 2x2 line 14x14]
]
--test-- "line-by takes each point relative to the previous one" [
	(stroke [move 2x2 line 14x2 14x14]) == stroke [move 2x2 line-by 12x0 0x12]
]
--test-- "hline-by and vline-by" [
	(stroke [move 2x2 hline 14 vline 14]) == stroke [move 2x2 hline-by 12 vline-by 12]
]
--test-- "arc-by" [
	(stroke [move 2x8 arc 14x8 6 6 0 sweep]) == stroke [move 2x8 arc-by 12x0 6 6 0 sweep]
]
--test-- "curve-by: the control points are relative to the segment's start" [
	(stroke [move 2x8 curve 2x2 8x2 8x8 8x14 14x14 14x8])
	== stroke [move 2x8 curve-by 0x-6 6x-6 6x0 0x6 6x6 6x0]
]
--test-- "curv-by" [
	(stroke [move 2x8 curve 2x2 8x2 8x8 curv 14x14 14x8])
	== stroke [move 2x8 curve 2x2 8x2 8x8 curv-by 6x6 6x0]
]
--test-- "qcurve-by" [
	(stroke [move 2x8 qcurve 5x2 8x8 11x14 14x8])
	== stroke [move 2x8 qcurve-by 3x-6 6x0 3x6 6x0]
]
--test-- "qcurv-by" [
	(stroke [move 2x8 qcurve 5x2 8x8 qcurv 14x8])
	== stroke [move 2x8 qcurve 5x2 8x8 qcurv-by 6x0]
]
--test-- "after close, -by is relative to the start of the subpath" [
	(stroke [move 2x2 line 8x2 8x8 close move 6x6 line 12x6])
	== stroke [move 2x2 line 8x2 8x8 close move-by 4x4 line-by 6x0]
]
--test-- "a -by command takes its arguments from variables" [
	d: 12x0
	(stroke [move 2x2 line 14x2]) == stroke [move 2x2 line-by d]
]
--test-- "an unknown path command is skipped" [
	q: path [nonsense 1 move 0x0 line 4x4]
	2 <= q/size
]

--rejects-- "path/nonsense"      [p/nonsense]
--rejects-- "path/size write"    [p/size: 10]
--rejects-- "path with a string" [path "move 0x0"]

;;=============================================================================
group "The BLFontFace handle"
;;=============================================================================

either font-file [
	f: font font-file

	--test-- "font returns a handle"      [handle? f]
	--test-- "font/glyphs"                [0 < f/glyphs]
	--test-- "font/face-type"             [integer? f/face-type]
	--test-- "font/outline-type"          [integer? f/outline-type]
	--test-- "font/revision"              [integer? f/revision]
	--test-- "font/face-index"            [integer? f/face-index]
	--test-- "font/face-flags"            [integer? f/face-flags]
	--test-- "font/diag-flags"            [integer? f/diag-flags]
	--test-- "the handle molds through the extension's callback" [did find mold f "0#"]

	--test-- "text drawn with a font handle marks the image" [
		d: draw 64x32 [clear-all fill 255.255.255 font f text 2x24 20 "R"]
		found: catch [
			repeat y 32 [repeat x 64 [if 0 < pa d (x - 1) (y - 1) [throw true]]]
		]
		any [found "nothing was drawn"]
	]
	--test-- "text drawn with a font file marks the image" [
		d: draw 64x32 compose [clear-all fill 255.255.255 font (font-file) text 2x24 20 "R"]
		found: catch [
			repeat y 32 [repeat x 64 [if 0 < pa d (x - 1) (y - 1) [throw true]]]
		]
		any [found "nothing was drawn"]
	]
	;; A text is filled with the current fill (black at first, and even when
	;; the filling is off) and never stroked.
	tx: func [code] [draw 60x40 compose [clear-all (code) font f text 5x32 30 "H"]]
	ink: func ["Number of covered pixels" img [image!] /local n] [
		n: 0 foreach p img [if p/4 > 128 [n: n + 1]] n
	]
	--test-- "a text is black by default" [
		(tx []) == (tx [pen off fill 0.0.0])
	]
	--test-- "a text is not stroked" [
		(tx [pen 255.0.0 line-width 3 fill 0.0.0]) == (tx [pen off fill 0.0.0])
	]
	--test-- "a text is filled when the filling is off" [
		(tx [fill 255.0.0 fill off]) == (tx [fill 255.0.0])
	]
	;; `text vectorial` draws the glyphs like any shape: filled when the fill
	;; is on, stroked when the pen is on (as in Rebol 2 draw).
	txv: func [code /lit] [
		draw 60x40 compose [clear-all (code) font f text (either lit [to lit-word! 'vectorial]['vectorial]) 5x32 30 "H"]
	]
	--test-- "text vectorial is stroked by the pen" [
		d: txv [pen 255.0.0 line-width 3 fill 0.0.0]
		found: false  foreach p d [if all [p/1 > 200  p/4 > 200] [found: true break]]
		found
	]
	--test-- "text vectorial is not filled when the filling is off" [
		;; only the outline: less ink than the filled text
		(ink txv [pen 0.0.0 line-width 1 fill off]) < (ink tx [pen off fill 0.0.0])
	]
	--test-- "text vectorial without a pen is the plain text" [
		(txv [pen off fill 0.0.0]) == (tx [pen off fill 0.0.0])
	]
	--test-- "text vectorial as a lit-word" [
		(txv/lit [pen 255.0.0 line-width 3 fill 0.0.0]) == (txv [pen 255.0.0 line-width 3 fill 0.0.0])
	]
	;; A font can be given as its data, as in AGG.
	ref: draw 60x40 [clear-all font f text 5x32 30 "Hg"]
	--test-- "a font as data in draw" [
		ref == draw 60x40 compose [clear-all font (read font-file) text 5x32 30 "Hg"]
	]
	--test-- "the data from its position" [
		ref == draw 60x40 compose [clear-all font (next join #{00} read font-file) text 5x32 30 "Hg"]
	]
	--test-- "a font handle from the data" [
		h2: font read font-file
		all [handle? h2  ref == draw 60x40 compose [clear-all font (h2) text 5x32 30 "Hg"]]
	]
	--test-- "a font handle from the data has the same info" [
		all [h2/glyphs == f/glyphs  h2/face-type == f/face-type]
	]
	--test-- "data which is not a font is skipped" [
		d: draw 40x40 [clear-all font #{00010203} fill 255.0.0 fill-all]
		is? (px d 2 2) 255.0.0
	]
	--rejects-- "font of data which is not a font" [font #{00010203}]
	--test-- "a font handle survives being used twice" [
		image? draw 64x32 [fill 255.255.255 font f text 2x12 10 "A" text 2x28 10 "B"]
	]
	;; NOTE: the text used to be drawn from the head of its string.
	--test-- "a text at its position" [
		a: draw 64x32 [clear-all fill 0.0.0 font f text 2x24 20 "AB"]
		b: draw 64x32 compose [clear-all fill 0.0.0 font f text 2x24 20 (next "XAB")]
		a == b
	]
	--test-- "a text at its position after a non-ASCII character" [
		a: draw 64x32 [clear-all fill 0.0.0 font f text 2x24 20 "AB"]
		b: draw 64x32 compose [clear-all fill 0.0.0 font f text 2x24 20 (next "čAB")]
		a == b
	]
	--test-- "a text at its tail draws nothing" [
		d: draw 64x32 compose [clear-all fill 0.0.0 font f text 2x24 20 (tail "AB")]
		d == draw 64x32 [clear-all]
	]

	--test-- "no font after a font which failed" [
		d: draw 64x32 compose [clear-all fill 0.0.0 font f font %no-such-font.ttf text 2x24 20 "R"]
		d == draw 64x32 [clear-all]
	]
	--rejects-- "font/nonsense"        [f/nonsense]
	--rejects-- "font/glyphs write"    [f/glyphs: 10]
][
	--skip-- "the BLFontFace handle (no system font found)"
]

--rejects-- "font of a missing file" [font %no-such-font-here.ttf]

;;=============================================================================
group "info"
;;=============================================================================

--test-- "info returns a string"        [string? txt: info]
--test-- "info reports the version"     [did find txt "Version:"]
--test-- "info reports the system"      [did find txt "System: ["]
--test-- "info reports the resources"   [did find txt "Resource: ["]
--test-- "info reports the thread count" [did find txt "Threads:"]

--test-- "info/of an image handle"  [did find info/of i "width:"]
--test-- "info/of a path handle"    [did find info/of p "size:"]
either font-file [
	--test-- "info/of a font handle" [did find info/of f "glyphCount:"]
][
	--skip-- "info/of a font handle (no system font found)"
]

--rejects-- "info/of a released handle" [
	dead: path [move 0x0]
	release dead
	info/of dead
]

;;=============================================================================
group "set-threads"
;;=============================================================================

--test-- "set-threads returns the count it set" [is? set-threads 2 2]
--test-- "a negative count means none"          [is? set-threads -1 0]
--test-- "the count is capped"                  [
	n: set-threads 1000000
	any [all [integer? n  n < 1000000]  reform ["got" mold n]]
]
--test-- "drawing gives the same result whatever the thread count" [
	set-threads 0
	a: draw 32x32 [clear-all fill 255.0.0 circle 16x16 12]
	set-threads 4
	b: draw 32x32 [clear-all fill 255.0.0 circle 16x16 12]
	all [
		(px a 16 16) == (px b 16 16)
		(px a  5  5) == (px b  5  5)
		(pa a  5  5) == (pa b  5  5)
	]
]
set-threads 1

--rejects-- "set-threads with a string" [set-threads "2"]

;;=============================================================================
group "Repeated use and recycling"
;;=============================================================================

;; Handles and images are referenced only by the words they were stored in, so
;; a recycle between the calls collects everything else - a handle which keeps
;; a pointer into a collected series would show up here.
either quick? [
	--skip-- "200 draws with a recycle between them (--quick)"
][
	--test-- "200 draws with a recycle between them" [
		loop 200 [
			draw 16x16 [
				clear-all
				fill 255.0.0 box 0x0 8x8
				fill src tile circle 12x12 3
				pen 0.0.255 line-width 2 line 0x0 16x16
				shape p
			]
			recycle
		]
		d: draw 16x16 [clear-all fill 255.0.0 box 0x0 8x8]
		is? (px d 1 1) 255.0.0
	]
	--test-- "200 handles with a recycle between them" [
		loop 200 [
			image 8x8
			path [move 0x0 line 8x8]
			recycle
		]
		all [4 == i/width  3 <= p/size]
	]
]


;;=============================================================================
group "log level"
;;=============================================================================
;; An invalid command is skipped by default. A higher log level prints it
;; (1) or throws an error (2, and 3, which also traces every command) - for
;; debugging. The level is shared by all draws.

thrown: func [code [block!] /local e] [all [error? e: try code  form e]]

--test-- "the level is silent by default" [0 == b2d/log-level]
--test-- "set-log-level returns the previous level" [
	all [0 == b2d/set-log-level 2  2 == b2d/log-level  2 == b2d/set-log-level 0]
]
--test-- "a level is kept in its range" [
	b2d/set-log-level 10
	r: b2d/log-level
	b2d/set-log-level -1
	all [r == 3  0 == b2d/log-level]
]
--test-- "silent: an invalid command is skipped" [
	d: draw 8x8 [fill 255.0.0 fill-all blend round fill 0.0.255 fill-all]
	is? (px d 2 2) 0.0.255
]
b2d/set-log-level 1
--test-- "warning: an invalid command is skipped" [
	d: draw 8x8 [fill 255.0.0 fill-all blend round fill 0.0.255 fill-all]
	is? (px d 2 2) 0.0.255
]
b2d/set-log-level 2
--test-- "error: invalid arguments are an error" [
	m: thrown [draw 8x8 [box 1x1 foo fill 255.0.0]]
	all [string? m  find m "draw"  find m "box 1x1 foo"  true]
]
--test-- "error: a value which is not a command" [
	m: thrown [draw 8x8 [10x10 box 1x1 2x2]]
	all [string? m  find m "10x10"  true]
]
--test-- "error: an unknown word" [
	m: thrown [draw 8x8 [boxx 1x1 2x2]]
	all [string? m  find m "boxx"  true]
]
--test-- "error: a path command in draw" [
	m: thrown [draw 8x8 [move 1x1]]
	all [string? m  find m "move"  true]
]
--test-- "error: inside shape" [
	m: thrown [draw 8x8 [shape [move 1x1 line foo]]]
	all [string? m  find m "shape"  find m "line foo"  true]
]
--test-- "error: in the path command" [
	m: thrown [b2d/path [move 1x1 line foo]]
	all [string? m  find m "path"  find m "line foo"  true]
]
--test-- "error: a text without a font" [
	m: thrown [draw 40x40 [fill 0.0.0 text 5x30 24 "A"]]
	all [string? m  find m "text"  true]
]
--test-- "error: a font which cannot be loaded" [
	m: thrown [draw 40x40 [font %no-such-font.ttf]]
	all [string? m  find m "font"  true]
]
--test-- "error: inside push" [
	m: thrown [draw 8x8 [push [blend round] box 1x1 2x2]]
	all [string? m  find m "blend round"  true]
]
--test-- "error: inside a block between commands" [
	m: thrown [draw 8x8 [fill 255.0.0 [box foo]]]
	all [string? m  find m "box foo"  true]
]
--test-- "error: a valid draw is no error" [
	image? draw 8x8 [fill 255.0.0 box 1x1 4x4 shape [move 1x1 line 2x2 close]]
]
--test-- "error: a draw after the error works" [
	try [draw 8x8 [box foo]]
	image? draw 8x8 [box 1x1 2x2]
]
b2d/set-log-level 0
--test-- "silent: a text without a font is skipped" [
	d: draw 40x40 [text 5x30 24 "A" fill 255.0.0 fill-all]
	is? (px d 2 2) 255.0.0
]

;;=============================================================================
group "Image codecs"
;;=============================================================================

sample: draw 4x4 [clear-all pen off fill 255.0.0 box 0x0 2x2 fill 0.255.0 box 2x2 4x4]

--test-- "codecs lists the four formats" [
	did all [block? c: b2d/codecs  4 = length? c  find c 'png  find c 'qoi]
]

--test-- "PNG encode makes a PNG"  [#{89504E470D0A1A0A} = copy/part b2d/encode 'png sample 8]
--test-- "BMP encode makes a BMP"  [#{424D} = copy/part b2d/encode 'bmp sample 2]
--test-- "QOI encode makes a QOI"  [#{716F6966} = copy/part b2d/encode 'qoi sample 4]

;; An opaque image is handed to the encoders as XRGB32, so nothing is
;; premultiplied and the round trip is exact.
--test-- "an opaque image survives a PNG round trip" [sample == b2d/decode b2d/encode 'png sample]
--test-- "an opaque image survives a QOI round trip" [sample == b2d/decode b2d/encode 'qoi sample]
--test-- "an opaque image survives a BMP round trip" [sample == b2d/decode b2d/encode 'bmp sample]

;; NOTE: `(expr)/size` is not a path - a paren at the head of one is evaluated
;; on its own and the rest stays a refinement, so the result has to be named.
--test-- "decode recognizes the format from the data" [
	a: b2d/decode b2d/encode 'png sample
	b: b2d/decode b2d/encode 'qoi sample
	all [4x4 = a/size  4x4 = b/size]
]
--test-- "the decoded image starts at its head" [
	a: b2d/decode b2d/encode 'png sample
	all [1 = index? a  16 = length? a]
]

;; Blend2D 0.21.3 advertises BL_IMAGE_CODEC_FEATURE_WRITE for JPEG, but its
;; create_encoder returns BL_ERROR_IMAGE_ENCODER_NOT_PROVIDED.
--rejects-- "encoding a JPEG"          [b2d/encode 'jpeg sample]
--rejects-- "an unknown format word"   [b2d/encode 'webp sample]
--rejects-- "decoding a foreign binary"[b2d/decode #{DEADBEEF}]
--rejects-- "decoding an empty binary" [b2d/decode #{}]

;; The module registers only the formats the host did not already have, so the
;; codec of a given name may be the interpreter's own - what matters is that
;; the format is known at all.
--test-- "the formats are in system/codecs" [
	all [object? select system/codecs 'png  object? select system/codecs 'qoi]
]
--test-- "ENCODING? recognizes an encoded image" [
	'png = encoding? b2d/encode 'png sample
]
--test-- "the suffixes are in the file types catalog" [
	did all [find system/catalog/file-types %.png  find system/catalog/file-types %.qoi]
]

;; Every encode hands DO-CODEC a buffer allocated with RL_ALLOC, which the
;; interpreter frees with Free_Mem; a mismatch shows up here (on a DEBUG build
;; as the accounting assertion in Dispose_Core).
either quick? [
	--skip-- "200 round trips with a recycle between them (--quick)"
][
	--test-- "200 round trips with a recycle between them" [
		loop 200 [
			img: decode 'qoi encode 'qoi sample
			recycle
		]
		img == sample
	]
]


;;=============================================================================
group "Premultiply"
;;=============================================================================

--test-- "premultiply scales the colour by the alpha" [
	i: make image! 1x1  i/1: 255.255.255.128
	b2d/premultiply i
	is? i/1 128.128.128.128
]
--test-- "/back undoes it"  [
	i: make image! 1x1  i/1: 128.128.128.128
	b2d/premultiply/back i
	is? i/1 255.255.255.128
]
--test-- "an opaque pixel is left alone" [
	i: make image! 1x1  i/1: 10.20.30
	b2d/premultiply i
	is? i/1 10.20.30.255
]


;;=============================================================================
group "Reading a path back"
;;=============================================================================

;; Lengths are measured by quadrature, so they are compared with a tolerance -
;; a generous one, because what is being checked is the geometry, not the last
;; bit of a double.
about?: func [
	"Compares two numbers, allowing for a rounding error"
	a [number!] b [number!]
	/within eps [number!]
][
	eps: any [eps 1e-6]
	any [
		eps >= absolute a - b
		ajoin ["got " a " instead of " b]
	]
]

square:  path [move 0x0 line 10x0 10x10 0x10 close]
strip:   path [move 0x0 line 30x0]
halfpi:  path [move 0x100 arc 200x100 100 100 0 sweep]   ;; a semicircle, r = 100
bare:    path []

;;--- length ------------------------------------------------------------------

--test-- "a closed square is its perimeter" [about? square/length 40.0]
--test-- "an open polyline is its length"   [about? strip/length 30.0]
--test-- "an arc is measured, not flattened" [
	;; Blend2D builds arcs from conics, so this also checks that a rational
	;; quadratic is evaluated as one.
	about?/within halfpi/length pi * 100.0 1e-5
]
--test-- "an empty path has no length" [is? bare/length 0.0]
--test-- "a path of one point has no length" [
	;; NOTE: a paren at the head of a path is evaluated on its own and the
	;; rest stays a refinement, so the handle has to be named first.
	dot: path [move 5x5]
	is? dot/length 0.0
]
--test-- "the gap between two figures has no length" [
	two: path [move 0x0 line 10x0 move 100x0 line 110x0]
	about? two/length 20.0
]
--rejects-- "path/length written" [square/length: 1]

;;--- points-of ---------------------------------------------------------------

--test-- "points-of gives two values per vertex" [
	v: b2d/points-of square
	all [vector? v  (length? v) == (2 * square/size)]
]
--test-- "points-of gives the coordinates as they were given" [
	is? mold/flat b2d/points-of path [move 1x2 line 3x4] "#(float64! [1.0 2.0 3.0 4.0])"
]
--test-- "points-of keeps the control points" [
	;; a cubic is three vertices: two controls and the end
	is? (length? b2d/points-of path [move 0x0 curve 1x1 2x2 3x3]) 8
]
--test-- "points-of/keys drops them" [
	is? mold/flat b2d/points-of/keys path [move 0x0 curve 1x1 2x2 3x3]
		"#(float64! [0.0 0.0 3.0 3.0])"
]
--test-- "points-of of an empty path is an empty vector" [
	all [vector? v: b2d/points-of bare  0 == length? v]
]
--test-- "the result feeds the dialect back" [
	d: draw 16x16 compose [clear-all pen off fill 255.0.0 point-size 4 point (b2d/points-of/keys path [move 4x4 line 12x12])]
	all [(px d 4 4) == 255.0.0  (px d 12 12) == 255.0.0  0 == pa d 4 12]
]

;;--- shape-of ----------------------------------------------------------------

--test-- "shape-of returns the dialect which rebuilds the path" [
	is? mold/flat b2d/shape-of square "[move 0x0 line 10x0 10x10 0x10 close]"
]
--test-- "consecutive segments of one kind share their command word" [
	is? mold/flat b2d/shape-of path [move 0x0 curve 1x1 2x2 3x3 4x4 5x5 6x6]
		"[move 0x0 curve 1x1 2x2 3x3 4x4 5x5 6x6]"
]
--test-- "every figure keeps its own move" [
	is? mold/flat b2d/shape-of path [move 0x0 line 1x1 move 5x5 line 6x6]
		"[move 0x0 line 1x1 move 5x5 line 6x6]"
]
--test-- "the smooth and relative forms come out resolved" [
	is? mold/flat b2d/shape-of path [move 0x0 line-by 4x0 hline 10 vline 10]
		"[move 0x0 line 4x0 10x0 10x10]"
]
--test-- "a quadratic comes out as qcurve" [
	is? mold/flat b2d/shape-of path [move 0x0 qcurve 5x5 10x0] "[move 0x0 qcurve 5x5 10x0]"
]
--test-- "shape-of round-trips through path" [
	a: path [move 0x0 line 10x0 curve 12x4 12x8 10x12 qcurve 4x14 0x12 close]
	b: path b2d/shape-of a
	all [(b2d/points-of a) == b2d/points-of b  (mold b2d/shape-of a) == mold b2d/shape-of b]
]
--test-- "an arc round-trips as conics" [
	s: b2d/shape-of halfpi
	again: path s
	all [
		find s 'conic
		about?/within again/length halfpi/length 1e-6
	]
]
--test-- "shape-of of an empty path is an empty block" [
	all [block? s: b2d/shape-of bare  empty? s]
]

;;--- the conic path command ---------------------------------------------------

--test-- "a conic of weight 1 is a qcurve" [
	(b2d/points-of path [move 0x0 conic 50x50 100x0 1.0])
	== b2d/points-of path [move 0x0 qcurve 50x50 100x0]
]
--test-- "but it is stored as a conic" [
	is? mold/flat b2d/shape-of path [move 0x0 conic 50x50 100x0 1.0]
		"[move 0x0 conic 50x50 100x0 1.0]"
]
--test-- "the weight changes the curve" [
	flat:  path [move 0x0 conic 50x50 100x0 0.3]
	round: path [move 0x0 conic 50x50 100x0 2.0]
	flat/length < round/length
]
--test-- "several conics share one command word" [
	is? mold/flat b2d/shape-of path [move 0x0 conic 1x1 2x0 0.5 3x1 4x0 0.5]
		"[move 0x0 conic 1x1 2x0 0.5 3x1 4x0 0.5]"
]
--test-- "conic-by is relative to the segment's start" [
	(b2d/points-of path [move 10x10 conic 15x15 20x10 0.5])
	== b2d/points-of path [move 10x10 conic-by 5x5 10x0 0.5]
]
--test-- "a conic without its weight is skipped" [
	;; the conic takes nothing, `line` is still evaluated
	p: path [move 0x0 conic 50x50 100x0 line 7x7]
	is? p/size 2
]
--test-- "cos of half the angle draws a true circular arc" [
	;; a quarter circle of radius 100, as Blend2D itself builds one
	q: path compose [move 100x0 conic 100x100 0x100 (cos pi / 4)]
	about?/within q/length pi * 50.0 1e-6
]

;;--- point-at ----------------------------------------------------------------

--test-- "point-at returns a position and a heading" [
	all [
		block? r: b2d/point-at square 0
		2 == length? r
		pair? r/1
		decimal? r/2
	]
]
--test-- "a distance is in user units" [
	set [p a] b2d/point-at square 15
	all [p == 10x5  (about? a 90.0)]
]
--test-- "a percent is a fraction of the length" [
	set [p a] b2d/point-at square 50%
	p == 10x10
]
--test-- "the heading at the start points along the first segment" [
	set [p a] b2d/point-at square 0
	all [p == 0x0  about? a 0.0]
]
--test-- "a closed figure wraps" [
	all [
		(first b2d/point-at square 45) == 5x0
		(first b2d/point-at square -5) == 0x5
		(first b2d/point-at square 125%) == 10x0
	]
]
--test-- "anything else clamps" [
	all [
		(first b2d/point-at strip 100) == 30x0
		(first b2d/point-at strip -100) == 0x0
		(first b2d/point-at strip 500%) == 30x0
	]
]
--test-- "two figures are one run, with no length between them" [
	two: path [move 0x0 line 10x0 move 100x0 line 110x0]
	all [
		(first b2d/point-at two 5) == 5x0
		(first b2d/point-at two 15) == 105x0
		(first b2d/point-at two 100) == 110x0   ;; clamped, not wrapped
	]
]
--test-- "a path of one point resolves every distance to it" [
	set [p a] b2d/point-at path [move 5x5] 42
	all [p == 5x5  a == 0.0]
]
--test-- "the midpoint of an arc is on it" [
	;; whichever way the sweep goes, the far point is a radius from the centre
	set [p a] b2d/point-at halfpi 50%
	all [about?/within p/x 100.0 0.01  about?/within absolute p/y - 100.0 100.0 0.01]
]
--rejects-- "point-at of an empty path" [b2d/point-at bare 0]
--rejects-- "point-at with a string"    [b2d/point-at square "x"]

;;--- sample ------------------------------------------------------------------

--test-- "sample returns three values per point" [
	v: b2d/sample square 4
	all [vector? v  12 == length? v]
]
--test-- "a closed figure is sampled without repeating the seam" [
	v: b2d/sample square 4
	all [
		v/1 == 0.0  v/2 == 0.0
		about? v/4 10.0   about? v/5 0.0
		about? v/7 10.0   about? v/8 10.0
		about? v/10 0.0   about? v/11 10.0
	]
]
--test-- "an open path gets both of its ends" [
	v: b2d/sample strip 4
	all [about? v/1 0.0  about? v/4 10.0  about? v/7 20.0  about? v/10 30.0]
]
--test-- "one sample is the start" [
	v: b2d/sample strip 1
	all [3 == length? v  about? v/1 0.0]
]
--test-- "the headings are those of point-at" [
	v: b2d/sample square 4
	set [p a] b2d/point-at square 10
	about? v/6 a
]
--test-- "sample/into fills a vector and hands it back" [
	v: make vector! [float64! 12]
	same? v b2d/sample/into square 4 v
]
--test-- "sample/into fills from the vector's index" [
	v: make vector! [float64! 15]
	b2d/sample/into square 4 at v 4
	all [v/1 == 0.0  v/2 == 0.0  v/3 == 0.0  about? v/7 10.0]
]
--test-- "sample/into gives the same points as sample" [
	v: make vector! [float64! 12]
	b2d/sample/into square 4 v
	v == b2d/sample square 4
]
--rejects-- "sample/into a target with no room"  [b2d/sample/into square 4 make vector! [float64! 11]]
--rejects-- "sample/into a vector of the wrong type" [b2d/sample/into square 4 make vector! [int32! 12]]
--rejects-- "sample of an empty path" [b2d/sample bare 4]
--rejects-- "sample of no points"     [b2d/sample square 0]
--rejects-- "sample of a negative count" [b2d/sample square -1]

;;--- what is not a path -------------------------------------------------------

foreach name [points-of shape-of] [
	--rejects-- ajoin [name " of an image handle"] compose [(to path! reduce ['b2d name]) image 4x4]
	--rejects-- ajoin [name " of a released path"] compose [
		dead: path [move 0x0 line 1x1]
		release dead
		(to path! reduce ['b2d name]) dead
	]
]
--rejects-- "point-at of an image handle" [b2d/point-at image 4x4 0]
--rejects-- "sample of an image handle"   [b2d/sample image 4x4 2]


summary