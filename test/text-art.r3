Rebol [
	Title:   "Rebol/Blend2D - letters are paths too"
	Date:    28-Dec-2026
	Author:  @Oldes
	Purpose: {
		`text-path` turns a text into outlines, and from there it is an
		ordinary path: `sample` traces the letterforms with beads evenly
		spaced along every contour, and `point-at` sets a second line on a
		curve, one glyph at a time, each turned to the heading it sits on.

		Nothing here draws text with the `text` command.
	}
]

b2d: import 'blend2d

size: 1000x580

;; the font the repository ships with, wherever the script is run from
font-file: none
foreach dir [%assets/ %test/assets/ %../assets/][
	if exists? file: join dir %NotoSans-Regular.ttf [font-file: file break]
]
unless font-file [
	print "No font found - run this from the repository root, or beside its assets."
	quit/return 1
]
noto: b2d/font font-file

;; --------------------------------------------------------------------------
;; The x/y pairs of a `sample` result, without its angles - what `point` takes.
positions: function [
	"Returns the x/y pairs of x/y/angle triples"
	v [vector!]
][
	n:   (length? v) / 3
	out: make vector! compose [float64! (n * 2)]
	repeat i n [
		out/(i * 2 - 1): v/(i * 3 - 2)
		out/(i * 2):     v/(i * 3 - 1)
	]
	out
]

;; --------------------------------------------------------------------------
;; The word, as outlines. `text-size` gives how far the baseline advances
;; over it, which is what centring needs - the ink's bounding box is not it.
label:     "Rebol"
word-size: 210
word-path: b2d/text-path noto word-size label
advance:   b2d/text-advance noto word-size label
origin:    as-pair (size/x - advance/x) / 2 300

;; One bead every eleven units along the outlines - and because `sample` runs
;; the whole path as one, that spacing holds across every letter and every
;; counter, not per contour.
beads: positions b2d/sample word-path to-integer word-path/length / 11

;; --------------------------------------------------------------------------
;; A second line, set along a curve: each glyph at its own origin, moved to
;; where its place on the baseline falls on the path, and turned to match.
track:     b2d/path [move 70x450 curve 300x565 700x565 930x450]
caption:   "every point along the way"
line-size: 44
;; NOTE: a paren at the head of a path is evaluated on its own and the rest
;; stays a refinement, so the advance has to be named before it is read.
line-adv:  b2d/text-advance noto line-size caption
start:     (track/length - line-adv/x) / 2

on-track: make block! 200
foreach [glyph spot] b2d/text-path/glyphs noto line-size caption [
	set [pos angle] b2d/point-at track start + spot/x
	append on-track compose [
		reset-matrix
		translate (pos)
		rotate (angle)
		shape (glyph)
	]
]

;; --------------------------------------------------------------------------
img: draw size compose [
	pen off
	fill radial 24.32.60 0.0 5.7.15 1.0 500x240 620
	fill-all

	;; the word: a faint body, then the beads which trace it
	translate (origin)
	fill 72.120.208.60
	shape :word-path
	fill linear [96.224.255 112.144.255 200.120.240 255.150.160] 0x0 (as-pair advance/x 0)
	point-size 8.4
	point (beads)
	reset-matrix

	;; the curve, and the line of glyphs riding on it
	fill off pen 255.255.255.48 line-width 1.5
	shape :track
	pen off fill 255.232.192
	(on-track)
	reset-matrix
]

;; --------------------------------------------------------------------------
print ["word advance: " advance "- outlines" word-path/length "units long"]
print ["beads:        " (length? beads) / 2]
print ["track:        " track/length "units, the line starts at" start]
o: first b2d/text-path/glyphs noto 24 "o"
print ["an `o` at 24: " o/size "vertices," o/length "units round its two contours"]

save %text-art.png img
print "^/Wrote %text-art.png"
