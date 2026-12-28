Rebol [
	Title:   "Rebol/Blend2D - what a path's points are good for"
	Date:    28-Dec-2026
	Author:  @Oldes
	Purpose: {
		Two paths, drawn once each as a thin line. Everything else in the
		picture - the band, the rays, the darts, the comet and its head -
		is made from `length`, `sample`, `point-at` and `points-of`.

		The rosette is one closed figure, so its length wraps: `sample`
		gives distinct points all the way round and never repeats the
		seam, which is what lets a ring of marchers come out even.
	}
]

b2d: import 'blend2d

size:   1000x1000
centre: 500x500

;; --------------------------------------------------------------------------
;; A five lobed rosette, as a closed spline through knots on a wobbling radius.
knots: make block! 40
repeat i 40 [
	a: to-radians (i - 1) * 9.0
	r: 250 + (68 * sin 5.0 * a)
	x: 500 + (r * cos a)
	y: 500 + (r * sin a)
	append knots as-pair x y
]
rosette: b2d/path compose/only [spline (knots) closed]

;; An open wave for the comet to travel along.
wave: b2d/path [
	move 60x880
	curve 260x980 340x640 500x700
	curve 660x760 740x420 940x520
]

;; --------------------------------------------------------------------------
;; The pieces, each built from one walk of its path.

;; Both edges of a band of varying half-width, as a single closed polygon: the
;; near edge forwards, the far edge backwards, so the two meet at the ends.
ribbon: function [
	"Returns an #(f64!) polygon of a band which follows a path"
	path  [handle!]
	n     [integer!]  "Points along each edge"
	width [function!] "Half-width at a fraction (0 to 1) of the length"
][
	v:   b2d/sample path n
	out: make vector! compose [float64! (n * 4)]
	repeat i n [
		j: i * 3
		a: to-radians v/:j + 90        ;; the normal is the heading, turned
		w: width (i - 1) / (n - 1.0)
		dx: w * cos a
		dy: w * sin a
		out/(i * 2 - 1): v/(j - 2) + dx
		out/(i * 2):     v/(j - 1) + dy
		k: n + n - i + 1
		out/(k * 2 - 1): v/(j - 2) - dx
		out/(k * 2):     v/(j - 1) - dy
	]
	out
]

;; Rays standing off one side of a path, for `line` in its mesh form - a
;; vector of points and a vector of index pairs, one segment each.
rays: function [
	"Returns [points edges] of n rays beside a path"
	path  [handle!]
	n     [integer!]
	inner [number!]   "Where a ray begins, from the path"
	outer [function!] "Where it ends, at a fraction (0 to 1) of the length"
][
	v:   b2d/sample path n
	pts: make vector! compose [float64! (n * 4)]
	edg: make vector! compose [int32!   (n * 2)]
	repeat i n [
		j: i * 3
		a: to-radians v/:j + 90
		o: outer (i - 1) / (n - 1.0)
		k: i * 4
		pts/(k - 3): v/(j - 2) - (inner * cos a)
		pts/(k - 2): v/(j - 1) - (inner * sin a)
		pts/(k - 1): v/(j - 2) - (o * cos a)
		pts/:k:      v/(j - 1) - (o * sin a)
		edg/(i * 2 - 1): i * 2 - 2
		edg/(i * 2):     i * 2 - 1
	]
	reduce [pts edg]
]

;; One shape stamped at every sample, turned to face along the path.
marchers: function [
	"Returns draw commands which stamp a shape along a path"
	path  [handle!]
	n     [integer!]
	stamp [handle!]
][
	v:    b2d/sample path n
	cmds: make block! n * 8
	repeat i n [
		j: i * 3
		append cmds compose [
			reset-matrix
			translate (as-pair v/(j - 2) v/(j - 1))
			rotate (v/:j)
			shape (stamp)
		]
	]
	cmds
]

;; --------------------------------------------------------------------------
;; The shapes.
dart:  b2d/path [move -11x-7 curve -2x-3 -2x3 -11x7 line 13x0 close]
arrow: b2d/path [move -27x-21 qcurve -9x0 -27x21 qcurve 11x11 38x0 qcurve 11x-11 -27x-21 close]

;; --------------------------------------------------------------------------
;; How far along the wave the comet has come, and so where its head is.
reach: 86%

;; The band pulses once per lobe; the rays stand off it and reach out in step.
band: ribbon rosette 320 func [t][7 + (15 * sin t * 10.0 * pi)]
set [ray-pts ray-idx] rays rosette 240 10 func [t][26 + (34 * sin t * 10.0 * pi)]

;; The comet: thin at the tail, swelling, then drawn to a point at the head.
tail: ribbon wave 200 func [t /local q][
	q: t / to-decimal reach
	either q >= 1.0 [0.0][
		1.0 + (24.0 * (q ** 1.5) * square-root max 0.0 1.0 - (q ** 6))
	]
]

;; `point-at` on the wave: where the head is, and which way it leans.
set [tip tip-angle] b2d/point-at wave reach

img: draw size compose [
	;; the night behind everything
	pen off
	fill radial 22.26.48 0.0 6.8.20 1.0 (centre) 620 fill-all

	;; the rays first, so the band lies over them
	fill off
	pen 70.110.170 line-width 1 alpha 0.5
	line (ray-pts) (ray-idx)

	;; the band, lit all the way round
	alpha 1.0 pen off
	fill conic [120.220.255 90.130.255 190.120.240 255.150.170 120.220.255] (centre)
	polygon (band)

	;; the rosette itself, one thin bright line
	fill off
	pen 235.245.255 line-width 1.25 alpha 0.8
	shape (rosette)

	;; every knot of the spline, read back out of the path
	alpha 1.0 pen off fill 255.255.255
	point-size 4.5
	point (b2d/points-of/keys rosette)

	;; the comet's trail, and the rest of the wave it has still to cover
	fill linear 138.74.30 0.0 255.180.90 0.6 255.240.200 1.0 60x880 760x580
	pen off alpha 0.9
	polygon (tail)
	fill off alpha 0.55
	pen 255.222.170 line-width 1.25
	shape (wave)
	alpha 1.0

	;; the darts, marching round the rosette
	fill 10.14.28 pen 150.215.255 line-width 1.5
	(marchers rosette 40 dart)

	;; the comet's head, with the glow around it
	reset-matrix
	pen off
	fill radial 255.192.112.102 0.0 255.192.112.34 0.35 255.192.112.0 1.0 (tip) 135
	fill-all
	translate (tip) rotate (tip-angle)
	fill 255.138.74 pen 255.236.190 line-width 2.5
	shape (arrow)
	reset-matrix
]

;; --------------------------------------------------------------------------
print ["rosette length:" rosette/length]
print ["wave length:   " wave/length]
print ["a dart every:  " rosette/length / 40 "units"]
print ["head at" reach ":" tip "facing" tip-angle "degrees"]
print ["the wave as the dialect which rebuilds it:"]
print [mold/flat b2d/shape-of wave]

save %path-art.png img
print "^/Wrote %path-art.png"
