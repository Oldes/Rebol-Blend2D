## Rebol/Blend2D `draw` dialect code examples

Using following assets:
```rebol
texture: b2d/image %assets/texture.jpeg
plan:  premultiply load %assets/Plan31.png
fish:  premultiply load %assets/fish.png
gnome: premultiply load %assets/gnome.png
noto:  b2d/font %assets/NotoSans-Regular.ttf  ;; a font handle (the file is read once)
noto-data: read %assets/NotoSans-Regular.ttf   ;; font data
motif: b2d/draw 40x40 [pen off fill linear 255.210.80 230.70.60 0x0 40x0 fill-all fill 40.50.130 triangle 6x6 34x20 6x34 fill 255.255.255 circle 31x8 4]
text: "The quick brown fox jumps over the lazy dog. 123456780"

grid10x10: b2d/draw 20x20 [pen off fill 215.215.215 box 0x0 10x10 box 10x10 20x20]
center:  240x240
points:  #(f64! [100 100  100 380  380 380  380 100])
points2: skip points 2
points-in-block: [
	0x200 2x198.056 4x196.544 6x195.464 8x194.816 10x194.6 12x194.816 14x195.464 16x196.544 18x198.056
	20x200 22x196.073 24x192.628 26x189.667 28x187.188 30x185.191 32x183.677 34x182.646 36x182.098 38x182.032
	40x182.449 42x183.348 44x184.73 46x186.595 48x188.943 50x191.773 52x195.086 54x198.881 56x195.296 58x189.142
	60x183.35 62x177.922 64x172.856 66x168.154 68x163.814 70x159.838 72x156.224 74x152.974 76x150.086 78x147.562
	80x145.4 82x143.602 84x142.166 86x141.094 88x140.384 90x140.038 92x140.054 94x140.434 96x141.176 98x142.282
	100x143.75 102x145.582 104x147.776 106x150.334 108x153.254 110x156.538 112x160.184 114x164.194 116x168.566 118x173.302
	120x178.4 122x183.862 124x189.686 126x195.874 128x196.02 130x185.281 132x174.845 134x164.711 136x154.88 138x145.351
	140x136.125 142x127.201 144x118.58 146x110.261 148x102.245 150x94.531 152x87.12 154x80.011 156x73.205 158x66.701
	160x60.5 162x54.601 164x49.005 166x43.711 168x38.72 170x34.031 172x29.645 174x25.561 176x21.78 178x18.301
	180x15.125 182x12.251 184x9.68 186x7.411 188x5.445 190x3.781 192x2.42 194x1.361 196x0.605 198x0.151
	200x0
]
triangles: [50x50 240x240 50x430 430x50 240x240 430x430]
spline-knots: [40x400 140x180 240x300 340x100 440x240] ;; the `spline` examples
rotate-45-around-center: #(f64! [0.707107 0.707107 -0.707107 0.707107 240.000000 -99.411255])

```
* * * *


### Text 01
```rebol
draw 480x480 [
    pen off fill black
    font %assets/NotoSans-Regular.ttf
    text 1x12  12 :text
    text 1x40  18 :text
    text 1x74  24 :text
    text 1x120 36 :text
    text 1x178 48 :text
    text 1x248 60 :text
    text 1x330 72 :text
    fill red
    text 1x444 104 :text
]
```
![](assets/gen/text-01.png)


### Fill texture
```rebol
draw 480x480 [
    fill :texture
    circle 240x240 200
]
```
![](assets/gen/fill-texture.png)


### Fill radial
```rebol
draw 480x480 [
    fill radial 255.255.255 0 95.175.223 0.5 47.95.223 1 240x240 120x120 215
    circle 240x240 200
]
```
![](assets/gen/fill-radial.png)


### Fill linear
```rebol
draw 480x480 [
    fill linear 255.255.255 0 95.175.223 0.5 47.95.223 1 0x480 0x0
    fill-all
]
```
![](assets/gen/fill-linear.png)


### Fill conic
```rebol
draw 480x480 [
    pen off
    fill conic 255.255.255 0 95.175.223 0.5 255.255.255 1 240x240
    fill-all
    fill conic 255.255.255 0 95.175.223 0.5 255.255.255 1 240x240 3.14 ;; rotated
    circle 240x240 200
    fill conic 255.255.255 0 95.175.223 0.5 255.255.255 1 240x240 0 12 ;; repeated
    circle 240x240 100
]
```
![](assets/gen/fill-conic.png)


### Clip
```rebol
draw 480x480 [
    line-width 10 pen black
    fill :grid10x10	fill-all
    clip 100x100 380x380
    fill :texture
    fill-all
    alpha 50%
    line 0x0 480x480
    clip off
    line 0x480 480x0
]
```
![](assets/gen/clip.png)


### Line join
```rebol
draw 480x480 [
    line-width 20 pen gray
    line-join miter        line 140x20   40x80  140x80
    line-join round        line 300x20  200x80  300x80
    line-join bevel        line 460x20  360x80  460x80

    line-join miter        line 140x120  40x180 140x180
    line-join miter        line 300x140 200x180 300x180
    line-join miter        line 460x150 360x180 460x180

    line-join miter round  line 140x220  40x280 140x280
    line-join miter round  line 300x240 200x280 300x280
    line-join miter round  line 460x250 360x280 460x280

    line-join miter bevel  line 140x320  40x380 140x380
    line-join miter bevel  line 300x340 200x380 300x380
    line-join miter bevel  line 460x350 360x380 460x380

    line-join miter
    line-width 1 pen black
    line 140x20   40x80 140x80
    line 300x20  200x80 300x80
    line 460x20  360x80 460x80

    line 140x120  40x180 140x180
    line 300x140 200x180 300x180
    line 460x150 360x180 460x180

    line 140x220  40x280 140x280
    line 300x240 200x280 300x280
    line 460x250 360x280 460x280

    line 140x320  40x380 140x380
    line 300x340 200x380 300x380
    line 460x350 360x380 460x380
]
```
![](assets/gen/line-join.png)


### Line cap
```rebol
draw 480x480 [
    pen 0.0.100
    line-width 20
    line-cap 0 line 20x20 460x20
    line-cap 1 line 20x50 460x50
    line-cap 2 line 20x80 460x80
    line-cap 3 line 20x110 460x110
    line-cap 4 line 20x140 460x140
    line-cap 5 line 20x170 460x170

    pen 0.100.0
    line-cap 5 0 line 20x220 460x220
    line-cap 5 1 line 20x250 460x250
    line-cap 5 2 line 20x280 460x280
    line-cap 5 3 line 20x310 460x310
    line-cap 5 4 line 20x340 460x340
    line-cap 5 5 line 20x370 460x370
]
```
![](assets/gen/line-cap.png)


### Line width
```rebol
draw 480x480 [
    pen 0.0.0
    line-width 1  line 10x0   470x0
    line-width 3  line 10x40  470x40
    line-width 5  line 10x80  470x80
    line-width 7  line 10x120 470x120
    line-width 9  line 10x160 470x160
    line-width 11 line 10x200 470x200
    line-width 13 line 10x240 470x240
    line-width 15 line 10x280 470x280
    line-width 17 line 10x320 470x320
    line-width 19 line 10x360 470x360
    line-width 21 line 10x400 470x400
    line-width 23 line 10x440 470x440
    line-width 25 line 10x480 470x480
]
```
![](assets/gen/line-width.png)


### Polygon
```rebol
draw 480x480 [
    pen 200.60.60 line-width 4
    fill 200.200.200.100
    polygon 10x10 470x10 470x470 10x470
    fill off
    polygon 10x10 240x100 470x10 380x240 470x470 240x380 10x470 100x240
    fill 255.0.0
    polygon 10x10 240x200 470x10 280x240 470x470 240x280 10x470 200x240
]
```
![](assets/gen/polygon.png)


### Polygon translate join
```rebol
draw 480x480 [
    pen red fill-pen orange
    line-width 10 line-join round
    translate 10x0
    polygon 50x100 50x200 150x100 150x200
    translate 130x0 line-join miter
    polygon 50x100 50x200 150x100 150x200
    translate 130x0 line-join bevel
    polygon 50x100 50x200 150x100 150x200
]
```
![](assets/gen/polygon-translate-join.png)


### Polygon translate
```rebol
draw 480x480 [
    line-width 3
    pen red
    reset-matrix
    translate 100x100
    scale 1.5
    polygon 50x5 62x40 95x40 68x60 80x95 50x74 20x95 32x60 5x40 38x40

    reset-matrix
    translate 100x100
    polygon 50x5 62x40 95x40 68x60 80x95 50x74 20x95 32x60 5x40 38x40

    reset-matrix
    translate 100x100
    scale .5
    polygon 50x5 62x40 95x40 68x60 80x95 50x74 20x95 32x60 5x40 38x40

    reset-matrix
    translate 100x100
    scale .2
    polygon 50x5 62x40 95x40 68x60 80x95 50x74 20x95 32x60 5x40 38x40

    reset-matrix
    pen blue
    polygon 50x5 62x40 95x40 68x60 80x95 50x74 20x95 32x60 5x40 38x40
]
```
![](assets/gen/polygon-translate.png)


### Image alpha
```rebol
draw 480x480 [
    alpha 30%
    image :texture 0x0
    alpha 60%
    image :texture 40x40 400x400
    alpha 100%
    image :texture 80x80 320x320
    blend 'clear
    fill black
    circle 240x240 200
]
```
![](assets/gen/image-alpha.png)


### Image scale rotate
```rebol
draw 480x480 [
                        image :plan 00x100
    scale 0.8 rotate 10 image :plan 50x100
    scale 0.8 rotate 10 image :plan 50x100
    scale 0.8 rotate 10 image :plan 50x100
    scale 0.8 rotate 10 image :plan 50x100
]
```
![](assets/gen/image-scale-rotate.png)


### Image blend 1
```rebol
draw 480x480 [
    clear-all
    translate 30x30
    scale 0.5
    blend 'source-copy      image :fish  0x0
    blend 'source-over      image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'source-copy      image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'source-in        image :gnome 0x0

    translate -560x280
    blend 'source-copy      image :fish  0x0
    blend 'source-out       image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'source-atop      image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'destination-over image :gnome 0x0

    translate -560x280
    blend 'source-copy      image :fish  0x0
    blend 'destination-in   image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'destination-out  image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'destination-atop image :gnome 0x0
]
```
![](assets/gen/image-blend-1.png)


### Image blend 2
```rebol
draw 480x480 [
    clear-all
    translate 30x30
    scale 0.5
    blend 'source-copy      image :fish  0x0
    blend 'xor              image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'plus             image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'minus            image :gnome 0x0

    translate -560x280
    blend 'source-copy      image :fish  0x0
    blend 'modulate         image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'multiply         image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'screen           image :gnome 0x0

    translate -560x280
    blend 'source-copy      image :fish  0x0
    blend 'overlay          image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'darken           image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'lighten          image :gnome 0x0
]
```
![](assets/gen/image-blend-2.png)


### Image blend 3
```rebol
draw 480x480 [
    clear-all
    translate 30x30
    scale 0.5
    blend 'source-copy      image :fish  0x0
    blend 'color-dodge      image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'color-burn       image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'linear-burn      image :gnome 0x0

    translate -560x280
    blend 'source-copy      image :fish  0x0
    blend 'linear-light     image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'pin-light        image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'hard-light       image :gnome 0x0

    translate -560x280
    blend 'source-copy      image :fish  0x0
    blend 'soft-light       image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'difference       image :gnome 0x0
    translate 280x0
    blend 'source-copy      image :fish  0x0
    blend 'exclusion        image :gnome 0x0
]
```
![](assets/gen/image-blend-3.png)


### Box rotate
```rebol
draw 480x480 [
    fill 200.0.0.100 pen 0.0.0.100 line-width 10
    box 20x20 460x460
    rotate 45 240x240
    box 20x20 460x460
    reset-matrix
    box 100x100 380x380
]
```
![](assets/gen/box-rotate.png)


### Ellipse
```rebol
draw 480x480 [
    line-width 4
    pen 200.60.60
    ellipse 10x10  460x460
    ellipse 10x100 460x280
    ellipse 10x200 460x80
    pen 60.60.200
    ellipse 100x10 280x460
    ellipse 200x10 80x460
]
```
![](assets/gen/ellipse.png)


### Point
```rebol
draw 480x480 [
    line-width 4
    pen  red
    fill orange
    point-size 30
    point 240x240

    line-width 2
    fill 100.0.0.128
    point-size 40
    point [100x100  100x380  380x380  380x100]

    line-width 0
    fill blue
    point-size 20
    point :points ;; multiple points from vector value

    point-size 10
    fill purple
    point 240x350 

    point-size 4
    fill black
    point 230x360 240x360 250x360 240x370 ;; multiple points
]
```
![](assets/gen/point.png)


### Graph
```rebol
draw 480x480 [
    translate 15x20
    scale 2
    ;; axis
    line-width 1 pen black
    line 0x0 0x200 210x200  ;; axis
    ;; graph
    line-width 0.5 pen red
    line  :points-in-block
    fill blue
    point-size 3
    point :points-in-block
]
```
![](assets/gen/graph.png)


### Triangle
```rebol
draw 480x480 [
    line-width 4
    ;; single triangle
    pen  red
    fill orange
    triangle 100x100 100x380 380x380
    ;; two triangles using raw pairs
    pen  off
    fill olive
    triangle 370x100 110x100 240x230  380x110 380x370 250x240

    ;; triangle from a vector value
    fill 200.100.100.100
    triangle :points2

    ;; triangles from a block
    fill 100.200.100.100
    triangle :triangles
]
```
![](assets/gen/triangle.png)


### Arc
```rebol
draw 480x480 [
    pen 200.60.60
    fill 100.200.100.100
    line-width 8 
    arc 240x240 200x200 0 240 'chord
    line-width 6
    arc 240x240 150x150 0 240
    line-width 4
    fill 100.100.200.100
    arc 240x240 100x100 0 240 'pie
]
```
![](assets/gen/arc.png)


### Cubic
```rebol
draw 480x480 [
    pen 200.60.60 line-width 4
    cubic 10x470 100x10 380x470 470x10
    pen 60.60.200 line-width 4.0
    cubic 470x10 10x100 470x380 10x470
]
```
![](assets/gen/cubic.png)


### Shape 1
```rebol
draw 480x480 [
    fill :grid10x10	fill-all
    pen 200.60.60 line-width 10
    shape [
    	move 100x300 arc  380x300 100 150 0 sweep close
    	move 100x330 line 380x330
    ]
]
```
![](assets/gen/shape-1.png)


### Shape 2
```rebol
; preprocessed shape path
my-shape: b2d/path [
    move 100x300 arc  380x300 100 150 0 sweep close
    move 100x330 line 380x330
]
```
```rebol
== #(handle! BLPath 0#f2759110 size: 7)
```

```rebol
draw 480x480 [
    fill :grid10x10	fill-all
    ; drawing shape with some semitransparent fill
    fill 10.10.10.100
    pen 200.60.60 line-width 10
    shape :my-shape
    ; and again with different stroke color and width
    pen 60.60.200 line-width 5
    ; translated a little bit down
    translate 0x50
    shape :my-shape
]
```
![](assets/gen/shape-2.png)


### Shape arc
```rebol
draw 480x480 [
    line-width 10
    line-join  miter-round
    line-cap   2
    pen orange shape [move 100x200 arc 380x200 220 100 0]
    pen green  shape [move 100x200 arc 380x200 220 100 0 large]
    pen blue   shape [move 100x200 arc 380x200 220  50 0 sweep]
    pen red    shape [move 100x200 arc 380x200 220  50 0 sweep large]
    ; complex shape:
    pen black
    shape [
    	move 0x399
    	line 42x357
    	arc 84x315 25 20 -45 sweep
    	line 126x273
    	arc  168x231 25 40 -45 sweep
    	line 210x189
    	arc  252x147 25 60 -45 sweep
    	line 294x105
    	arc  336x63 25 80 -45 sweep
    	line 399x0
    	move 0x0
    ]
]
```
![](assets/gen/shape-arc.png)


### Shape curve
```rebol
draw 480x480 [
    ; A cubic Bézier curve is defined by a start point, an end point, and two control points.
    line-width 2 pen black
    shape [
    	move 0x0   curve 0x480 480x480 480x0
    	move 0x480 curve 0x0   480x0   480x480
    ]
    ; and a shape with multiple curves using just one keyword

    line-width 10
    line-cap   2
    line-join  miter-round
    pen red
    shape [
    	move  100x50
    	curve 100x450 380x450 380x50  300x250 180x250 100x50
    ]
    ; Control points and lines for the red path:
    pen 0.0.0.100
    line-width 2
    line 100x50 100x450
    line 380x50 380x450
    line 100x50 180x250
    line 380x50 300x250
    pen off fill 0.0.200.200
    point-size 16 point 100x50 100x450 380x450 380x50 300x250 180x250
]
```
![](assets/gen/shape-curve.png)


### Shape curv
```rebol
draw 480x480 [
    line-width 10
    line-join  miter-round
    line-cap   2
    pen red
    shape [
    	move 100x100
    	vline 380
    	curv 380x380 380x100
    ]
    ; Control points and lines for the curved path:
    pen 0.0.0.100
    line-width 2
    line 100x380 380x380 380x100
    pen off fill 0.0.200.200
    point-size 16 point 100x380 380x380 380x100
]
```
![](assets/gen/shape-curv.png)


### Shape qcurve
```rebol
draw 480x480 [
    line-width 10
    line-join  miter-round
    line-cap   2
    pen red
    shape [
    	move 100x50	qcurve 240x430 380x50
    ]
    pen orange line-width 3
    shape [
    	move 0x240 line 240x240 qcurve 480x240 480x0
    ]
    ; Control points and lines for the red path:
    pen 0.0.0.100
    line-width 2
    line 100x50 240x430 380x50
    pen off fill 0.0.200.200
    point-size 16 point 100x50 240x430 380x50
]
```
![](assets/gen/shape-qcurve.png)


### Shape qcurv
```rebol
draw 480x480 [
    line-width 10
    line-join  miter-round
    line-cap   2
    pen red
    shape [
    	move     0x240
    	qcurve 120x450 240x240
    	qcurv  480x240
    ]
    pen blue line-width 5
    shape [
    	move 0x240
    	qcurve 60x-80 120x240
    	qcurv 240x240 360x240 480x240
    ]
    ; Control points:
    pen off fill 0.0.200.200
    point-size 16 point 0x240 240x240 480x240
]
```
![](assets/gen/shape-qcurv.png)


### Shape hline vline
```rebol
draw 480x480 [
    line-width 10
    line-join  miter-round
    line-cap   2
    pen red
    shape [
    	move 100x100 hline 380
    	move 100x150 hline 280
    	move 100x200 hline 180
    ]
    pen blue
    shape [
    	move 380x100 vline 380
    	move 280x150 vline 280
    	move 180x200 vline 180
    ]
]
```
![](assets/gen/shape-hline-vline.png)


### Triangle block
```rebol
draw 480x480 [
    ;; triangles from a block of pairs
    pen off
    fill 100.200.100.100
    triangle :triangles
]
```
![](assets/gen/triangle-block.png)


### Shape qcurv relative
```rebol
draw 480x480 [
    fill off
    line-width 10
    pen red
    shape [
    	move        0x240
    	qcurve-by 120x210 240x0
    	qcurv-by  240x0
    ]
    pen blue line-width 5
    shape [
    	move    0x240
    	qcurve-by 30x-80 60x0
    	qcurv-by 60x0 60x0 60x0
    	qcurve-by 15x-200 30x0
    	qcurv-by 30x0 30x0 30x0 30x0 30x0 30x0 30x0
    ]
    ; Control points:
    pen off fill 0.0.200.200
    point-size 16 point 0x240 240x240 480x240
]
```
![](assets/gen/shape-qcurv-relative.png)


### Quad
```rebol
draw 480x480 [
    ;; quadratic Bézier splines: control end, control end...
    line-width 8 line-join 'round line-cap 'round
    pen red    quad 40x200 120x40 200x200 280x360 360x200
    ;; the same shape, each segment relative to its start
    pen blue   quad-by 40x300 80x-160 160x0 80x160 160x0
    ;; control points
    pen 0.0.0.100 line-width 2
    line 40x200 120x40 200x200 280x360 360x200
    pen off fill 0.0.200.200
    point-size 14 point 40x200 120x40 200x200 280x360 360x200
]
```
![](assets/gen/quad.png)


### Cubic by
```rebol
draw 480x480 [
    ;; cubic Bézier spline, each segment relative to its start
    line-width 8 line-join 'round line-cap 'round
    pen red cubic-by 40x240 40x-200 160x-200 200x0  40x200 160x200 200x0
    pen 0.0.0.100 line-width 2
    line 40x240 80x40 200x40 240x240
    line 240x240 280x440 400x440 440x240
    pen off fill 0.0.200.200
    point-size 14 point 40x240 80x40 200x40 240x240 280x440 400x440 440x240
]
```
![](assets/gen/cubic-by.png)


### Shape pentagram
```rebol
; preprocessed shape path
pentagram: [
    move 0x-150        ;; top point
    line-by 88x271     ;; to bottom-right
    line-by -231x-167  ;; to left
    line-by 286x0      ;; to right
    line-by -231x167   ;; to bottom-left
    line-by 88x-271    ;; back to top
]
```
```rebol
== [
    move 0x-150
    line-by 88x271
    line-by -231x-167
    line-by 286x0
    line-by -231x167
    line-by 88x-271
]
```

```rebol
draw 480x480 [
    translate 240x240
    pen green fill off line-width 6
    shape :pentagram
    scale 120%
    pen red
    shape :pentagram
]
```
![](assets/gen/shape-pentagram.png)


### Push
```rebol
draw 480x480 [
    fill 200.0.0.128
    point-size 480
    point 240x0
    line-width 5
    box 10x10 470x470
    push [
    	line-width 2
    	box 200x200 280x280 10
    	fill green line-width 10
    	skew 30x0 240x240
    	rotate 45 240x240
    	box 200x200 280x280 10
    ]
    box 100x100 200x200 20
]
```
![](assets/gen/push.png)


### Rotate
```rebol
draw 480x480 [
    translate 100x100
    fill blue  box 30x30 130x130
    rotate 25 [fill gray box 30x30 130x130]          ;; only the block is rotated
    fill blue  box 150x30 250x130
    rotate 25 200x80 [fill gray box 150x30 250x130]  ;; around the box's center
]
```
![](assets/gen/rotate.png)


### Block variables
```rebol
; blocks of commands, reused
petal: [ellipse -18x-110 36x96]
flower: [
    pen 120.40.80 line-width 3
    fill 255.130.170
    rotate   0 petal  rotate  30 petal  rotate  60 petal  rotate  90 petal
    rotate 120 petal  rotate 150 petal  rotate 180 petal  rotate 210 petal
    rotate 240 petal  rotate 270 petal  rotate 300 petal  rotate 330 petal
    fill 255.210.80 circle 0x0 34   ;; (the matrix is not rotated here)
]
```
```rebol
== [
    pen 120.40.80 line-width 3
    fill 255.130.170
    rotate 0 petal rotate 30 petal rotate 60 petal rotate 90 petal
    rotate 120 petal rotate 150 petal rotate 180 petal rotate 210 petal
    rotate 240 petal rotate 270 petal rotate 300 petal rotate 330 petal
    fill 255.210.80 circle 0x0 34
]
```

```rebol
draw 480x480 [
    ;; blocks of commands kept in variables (see the code above), and the
    ;; transformations and clip which apply only to the block after them
    fill 250.245.235 fill-all
    translate 240x200 flower                ;; only the flower is moved
    translate 90x400 [scale 0.4 flower]
    translate 390x400 [scale 0.4 rotate 15 flower]
    clip 190x320 240x480 [translate 240x400 [scale 0.4 flower]]   ;; its left half
]
```
![](assets/gen/block-variables.png)


### Skew
```rebol
draw 480x480 [
    fill 200.0.0.100
    box 140x140 340x340
    skew 20 240x240     ;; x only
    fill 0.0.200.100
    box 140x140 340x340
    reset-matrix
    skew 0x20 240x240   ;; y only
    fill 0.200.0.100
    box 140x140 340x340
]
```
![](assets/gen/skew.png)


### Transform
```rebol
draw 480x480 [
    line-width 3
    pen red
    fill off
    transform 30 1 1 240x240
    box -100x-100 100x100
    push [
    	reset-matrix
    	pen green
    	box 140x140 340x340
    	transform 240x240 60 1 1 0x0
    	pen blue
    	box 140x140 340x340
    ]
    box -50x-50 50x50
    rotate -30 240x240
    fill gold
    box -20x-20 20x20
]
```
![](assets/gen/transform.png)


### Matrix
```rebol
draw 480x480 [
    line-width 3
    pen red
    push [
    	matrix :rotate-45-around-center
    	fill 100.200.200.50
    	box 40x40 440x440
    ]
    fill off
    matrix [0.866025 0.5 -0.5 0.866025 240 240]
    box -100x-100 100x100
    push [
    	reset-matrix
    	pen green
    	box 140x140 340x340
    	matrix [0.5 0.866025 -0.866025 0.5 327.846097 -87.846097]
    	pen blue
    	box 140x140 340x340
    ]
    box -50x-50 50x50
    rotate -30 240x240
    fill gold
    box -20x-20 20x20
]
```
![](assets/gen/matrix.png)


### Invert matrix
```rebol
draw 480x480 [
    line-width 5 fill none     ;; thick outline only (no fill) for clear edges
    pen red                    ;; the original box
    rect 190x190 100x100       ;; top-left 190x190, size 100x100
    translate 100x100          ;; moves the following drawing right and down
    pen orange
    rect 190x190 100x100       ;; drawn at 290x290
    invert-matrix              ;; replaces the matrix with its inverse (a -100x-100 translation)
    pen blue
    rect 190x190 100x100       ;; drawn at 90x90
]
```
![](assets/gen/invert-matrix.png)


### Rectangle
```rebol
draw 480x480 [
    fill 100.200.200.100
    rect 100x100 200x200       ;; top-left and size
    rect 100x100 300x300
    fill 200.200.100.100 pen red
    box  100x100 200x200       ;; top-left and bottom-right
]
```
![](assets/gen/rectangle.png)


### Blend clear
```rebol
draw 480x480 [
    scale 50%          ;; the scale does not change fill-all
    fill :texture      ;; an image as the fill
    fill-all           ;; fills the whole target
    reset-matrix
    fill gray
    blend 'clear       ;; a transparent hole...
    circle 240x240 200 ;; ...in the shape of a circle
]
```
![](assets/gen/blend-clear.png)


### Image
```rebol
draw 480x480 [
    image :gnome 0x0
    image :gnome 250x0 50%
    image :gnome 250x125 50x50
]
```
![](assets/gen/image.png)


### Image fill
```rebol
draw 480x480 [
    alpha 30%
    image :texture 0x0
    alpha 100%
    fill :texture
    pen red line-width 4
    scale 50%
    circle 240x240 200
]
```
![](assets/gen/image-fill.png)


### Fill image extend
```rebol
draw 480x480 [
    ;; the motif starts at the origin, so it is moved into the middle of each box
    pen 0.0.0 line-width 1
    font :noto
    reset-matrix translate 50x35   fill :motif 'pad           box -40x-30 100x92  fill 0.0.0 text -40x112 15 "pad"
    reset-matrix translate 210x35  fill :motif 'tile          box -40x-30 100x92  fill 0.0.0 text -40x112 15 "tile"
    reset-matrix translate 370x35  fill :motif 'flip          box -40x-30 100x92  fill 0.0.0 text -40x112 15 "flip"
    reset-matrix translate 50x190  fill :motif 'tile-x        box -40x-30 100x92  fill 0.0.0 text -40x112 15 "tile-x"
    reset-matrix translate 210x190 fill :motif 'tile-y        box -40x-30 100x92  fill 0.0.0 text -40x112 15 "tile-y"
    reset-matrix translate 370x190 fill :motif 'tile-x-flip-y box -40x-30 100x92  fill 0.0.0 text -40x112 15 "tile-x-flip-y"
    reset-matrix translate 50x345  fill :motif 'flip-x        box -40x-30 100x92  fill 0.0.0 text -40x112 15 "flip-x"
    reset-matrix translate 210x345 fill :motif 'flip-y        box -40x-30 100x92  fill 0.0.0 text -40x112 15 "flip-y"
    reset-matrix translate 370x345 fill :motif 'flip-x-tile-y box -40x-30 100x92  fill 0.0.0 text -40x112 15 "flip-x-tile-y"
]
```
![](assets/gen/fill-image-extend.png)


### Clear
```rebol
draw 480x480 [
    ;; transparent rectangles cut out of the drawing
    fill :motif fill-all
    clear 40x40 200x200
    rotate 30 340x140
    clear 280x80 400x200
    reset-matrix
    clip 40x280 440x440
    clear 0x320 480x400
]
```
![](assets/gen/clear.png)


### Blend modes
```rebol
draw 480x480 [
    ;; a gray ramp blended onto colors
    pen off
    fill linear 255.40.40 255.220.40 40.200.90 40.120.255 0x0 480x0
    fill-all
    font :noto
    translate 0x5
    fill linear 0.0.0 255.255.255 0x0 0x120
    blend 'plus         circle 80x60 55
    blend 'minus        circle 240x60 55
    blend 'modulate     circle 400x60 55
    translate 0x160
    fill linear 0.0.0 255.255.255 0x0 0x120
    blend 'linear-burn  circle 80x60 55
    blend 'linear-light circle 240x60 55
    blend 'pin-light    circle 400x60 55
    translate 0x160
    fill linear 0.0.0 255.255.255 0x0 0x120
    blend 'multiply     circle 80x60 55
    blend 'screen       circle 240x60 55
    blend 'overlay      circle 400x60 55
    blend none
    reset-matrix
    fill 0.0.0
    text 54x148 16 "plus"         text 214x148 16 "minus"        text 362x148 16 "modulate"
    text 36x308 16 "linear-burn"  text 194x308 16 "linear-light" text 362x308 16 "pin-light"
    text 46x468 16 "multiply"     text 214x468 16 "screen"       text 370x468 16 "overlay"
]
```
![](assets/gen/blend-modes.png)


### Text vectorial
```rebol
draw 480x480 [
    ;; text drawn like a shape: gradient fill, and a stroke
    fill :grid10x10 fill-all
    font :noto
    line-join 'round
    fill linear 255.230.90 0 255.110.40 0.6 190.20.90 1 0x90 0x220
    pen 60.10.50 line-width 8
    text vectorial 40x220 170 "B2D"
    fill off
    pen 30.90.200 line-width 3
    text vectorial 40x420 170 "Text"
]
```
![](assets/gen/text-vectorial.png)


### Text rotated
```rebol
draw 480x480 [
    ;; the font handle - the file is not read again
    fill 20.24.40 fill-all
    font :noto
    translate 240x240
              fill 255.90.90     text 40x10 30 "Rebol/B2D"
    rotate 30 fill 255.160.70    text 40x10 30 "Rebol/B2D"
    rotate 30 fill 255.230.90    text 40x10 30 "Rebol/B2D"
    rotate 30 fill 170.230.90    text 40x10 30 "Rebol/B2D"
    rotate 30 fill 90.220.140    text 40x10 30 "Rebol/B2D"
    rotate 30 fill 80.210.220    text 40x10 30 "Rebol/B2D"
    rotate 30 fill 90.160.255    text 40x10 30 "Rebol/B2D"
    rotate 30 fill 130.110.255   text 40x10 30 "Rebol/B2D"
    rotate 30 fill 190.100.240   text 40x10 30 "Rebol/B2D"
    rotate 30 fill 240.100.200   text 40x10 30 "Rebol/B2D"
    rotate 30 fill 255.100.140   text 40x10 30 "Rebol/B2D"
    rotate 30 fill 255.255.255   text 40x10 30 "Rebol/B2D"
]
```
![](assets/gen/text-rotated.png)


### Text shadow
```rebol
draw 480x480 [
    ;; the font directly from its data
    fill radial 255.255.255 0 200.215.235 1 240x240 340
    fill-all
    font :noto-data
    fill 0.0.40.60    text 36x276 110 "Shadow"
    fill linear 90.170.255 0 20.60.160 1 0x170 0x270
    text 30x270 110 "Shadow"
    fill 0.0.40.60    text 66x416 60 "from binary!"
    fill 20.60.160    text 62x412 60 "from binary!"
]
```
![](assets/gen/text-shadow.png)


### Fill spread
```rebol
draw 480x480 [
    ;; what is beyond the gradient's ends
    pen 0.0.0 line-width 2
    fill linear 'pad     255.255.255 47.95.223 180x0 300x0  box 20x20  460x100
    fill linear 'repeat  255.255.255 47.95.223 180x0 300x0  box 20x120 460x200
    fill linear 'reflect 255.255.255 47.95.223 180x0 300x0  box 20x220 460x300
    fill radial 'reflect 255.230.90 190.20.90 240x390 30
    box 20x320 460x460
]
```
![](assets/gen/fill-spread.png)


### Pen gradient
```rebol
draw 480x480 [
    ;; gradients work for the pen too
    fill :grid10x10 fill-all
    line-width 36 line-cap 'round
    pen linear 255.60.60 255.200.40 60.200.110 40.120.255 160.60.240 50x0 430x0
    shape [move 50x200 curve 150x-60 330x340 430x80]
    line-width 24
    pen radial 255.255.255 30.60.160 130x350 90x310 90
    circle 130x350 80
    pen conic 255.60.60 255.200.40 60.200.110 40.120.255 160.60.240 255.60.60 350x350
    circle 350x350 80
]
```
![](assets/gen/pen-gradient.png)


### Blend reset
```rebol
draw 480x480 [
    fill 255.255.255 fill-all
    pen off
    blend 'multiply
    fill 255.90.90   circle 190x190 130
    fill 90.200.255  circle 290x190 130
    fill 255.230.80  circle 240x290 130
    blend none       ;; back to the default (source-over)
    fill off pen 40.40.40 line-width 4
    circle 190x190 130
    circle 290x190 130
    circle 240x290 130
]
```
![](assets/gen/blend-reset.png)


### Line pattern
```rebol
draw 480x480 [
    line-width 6 pen 60.60.200
    line-pattern 30 10           line 20x40  460x40
    line-pattern 30 10 5 10      line 20x80  460x80
    line-pattern 30 10 offset 20 line 20x120 460x120
    line-cap 'round
    line-pattern 0 16            line 20x160 460x160  ;; dots
    line-cap 'butt
    pen 200.60.60 fill 200.200.200.100
    line-pattern [20 8]          circle 130x320 100
    line-pattern none            circle 350x320 100   ;; solid again
]
```
![](assets/gen/line-pattern.png)


### Spline
```rebol
draw 480x480 [
    ;; unlike `cubic`, whose points steer the curve from outside, a
    ;; spline is interpolating - it passes through every knot
    pen 0.0.0.100 line-width 1
    line :spline-knots  ;; the chords between the knots
    pen 200.60.60 line-width 6 line-cap 2
    spline :spline-knots  ;; the curve through them
    pen off fill 0.0.200.200
    point-size 16
    point :spline-knots  ;; and the knots themselves
]
```
![](assets/gen/spline.png)


### Spline closed
```rebol
draw 480x480 [
    ;; the same four knots as a polygon and as a closed spline
    line-width 4
    pen 200.60.60 fill 200.200.200.100
    polygon 240x60 400x240 240x420 80x240
    pen 60.60.200 fill off
    spline 240x60 400x240 240x420 80x240 closed
]
```
![](assets/gen/spline-closed.png)


### Img pattern pad
```rebol
draw 480x480 [
    scale 50%
    fill :texture 'pad
    fill-all
]
```
![](assets/gen/img-pattern-pad.png)


### Img pattern tile
```rebol
draw 480x480 [
    scale 31%
    fill :texture 'tile
    fill-all
]
```
![](assets/gen/img-pattern-tile.png)


### Img pattern flip
```rebol
draw 480x480 [
    scale 31%
    fill :texture 'flip
    fill-all
]
```
![](assets/gen/img-pattern-flip.png)


### Img pattern tile y
```rebol
draw 480x480 [
    scale 31%
    fill :texture 'tile-y
    fill-all
]
```
![](assets/gen/img-pattern-tile-y.png)


### Img pattern flip y
```rebol
draw 480x480 [
    scale 31%
    fill :texture 'flip-y
    fill-all
]
```
![](assets/gen/img-pattern-flip-y.png)


### Img pattern tile x
```rebol
draw 480x480 [
    scale 31%
    fill :texture 'tile-x
    fill-all
]
```
![](assets/gen/img-pattern-tile-x.png)


### Img pattern tile x flip y
```rebol
draw 480x480 [
    scale 31%
    fill :texture 'tile-x-flip-y
    fill-all
]
```
![](assets/gen/img-pattern-tile-x-flip-y.png)


### Img pattern flip x
```rebol
draw 480x480 [
    scale 31%
    fill :texture 'flip-x
    fill-all
]
```
![](assets/gen/img-pattern-flip-x.png)


### Img pattern flip x tile y
```rebol
draw 480x480 [
    scale 31%
    fill :texture 'flip-x-tile-y
    fill-all
]
```
![](assets/gen/img-pattern-flip-x-tile-y.png)


### Conic
```rebol
draw 480x480 [
    ;; a conic is a quadratic Bézier whose control point carries a weight:
    ;; 1 is the plain `qcurve`, less flattens the curve towards the chord,
    ;; more pulls it towards the control point
    fill off line-width 6 line-cap 'round
    pen 200.60.60  shape [move 40x300 conic 240x20 440x300 0.25]
    pen 235.140.50 shape [move 40x300 conic 240x20 440x300 0.5]
    pen 240.200.60 shape [move 40x300 conic 240x20 440x300 1.0]  ;; = qcurve
    pen 120.200.90 shape [move 40x300 conic 240x20 440x300 2.0]
    pen 60.120.220 shape [move 40x300 conic 240x20 440x300 4.0]
    ;; the chord and the control point they share
    pen 0.0.0.100 line-width 2
    line 40x300 240x20 440x300
    pen off fill 0.0.200.200
    point-size 16 point 40x300 240x20 440x300
    ;; the cosine of half the angle draws a true circular arc of that
    ;; angle - here four quarters, over a plain `circle` of the same size
    pen 200.205.215 line-width 14 fill off
    circle 240x400 60
    pen 40.40.40 line-width 3
    shape [
    	move 300x400
    	conic 300x460 240x460 0.7071068
    	conic 180x460 180x400 0.7071068
    	conic 180x340 240x340 0.7071068
    	conic 300x340 300x400 0.7071068
    	close
    ]
]
```
![](assets/gen/conic.png)


### Path points
```rebol
;; a spline through five knots, kept as a path
knot-path: b2d/path [spline 40x400 140x180 240x300 340x100 440x240]
;; every vertex it holds, and only those which lie on the curve
all-points: b2d/points-of knot-path
key-points: b2d/points-of/keys knot-path
;; measured on each read - nothing is cached
length-text: reform ["length:" round/to knot-path/length 0.01]
;; and the dialect which rebuilds the path: the spline was solved into
;; cubics when it was added, so that is what comes back out
b2d/shape-of knot-path
```
```rebol
== [move 40x400 curve 41.56652x389.3632 43.12754x378.7255 44.75518x368.0978 46.38282x357.4702 48.07668x346.8523 49.92706x336.2611 51.77744x325.67 53.7835x315.1049 56.06263x304.5977 58.34176x294.0905 60.89232x283.6392 63.87679x273.3102 66.86125x262.9812 70.2764x252.7689 74.36518x242.8252 76.40958x237.8533 78.62392x232.9502 81.05107x228.1536 83.47823x223.3569 86.11806x218.6656 89.02515x214.1437 91.93224x209.6218 95.10677x205.2668 98.61562x201.1941 102.1245x197.1214 105.9698x193.3255 110.2164x190.0293 112.3397x188.3811 114.5633x186.86 116.8892x185.5128 119.2151x184.1656 121.6441x182.992 124.1645x182.058 126.6849x181.124 129.2983x180.4303 131.9607x180.061 133.2919x179.8763 134.6346x179.7731 135.9785x179.7607 137.3224x179.7482 138.6672x179.8272 140x180 141.6653x180.2159 143.3106x180.5804 144.916x181.0729 146.5213x181.5655 148.0871x182.1839 149.6069x182.8982 152.6463x184.3269 155.5001x186.1321 158.1838x188.1512 160.8676x190.1703 163.3841x192.4067 165.7659x194.7744 168.1478x197.1422 170.3952x199.6432 172.5375x202.2298 174.6797x204.8163 176.7165x207.4893 178.6717x210.22 180.6269x212.9506 182.5003x215.7395 184.3113x218.5678 187.9333x224.2245 191.3069x230.0372 194.5583x235.9148 197.8096x241.7924 200.9359x247.7381 204.0595x253.6846 205.6213x256.6578 207.1826x259.6313 208.7626x262.5949 210.3427x265.5585 211.9411x268.5125 213.5844x271.4415 215.2276x274.3705 216.9148x277.2755 218.688x280.1277 220.4612x282.9799 222.3179x285.7829 224.3386x288.4655 225.3489x289.8067 226.401x291.1172 227.5136x292.3751 228.6262x293.6328 229.7988x294.8399 231.062x295.9462 231.6937x296.4994 232.3482x297.0269 233.031x297.5155 233.7138x298.0041 234.425x298.4544 235.1698x298.842 235.9147x299.2296 236.6942x299.5556 237.5056x299.7711 237.9114x299.8788 238.325x299.9583 238.7428x299.9998 239.1605x300.0413 239.5825x300.0439 240x300 240.2978x299.9687 240.5929x299.9138 240.8827x299.8386 241.1726x299.7635 241.4571x299.6684 241.7352x299.5576 242.2915x299.336 242.822x299.0526 243.3275x298.7316 244.3385x298.0896 245.2511x297.3017 246.0948x296.4518 246.9385x295.6018 247.7137x294.6855 248.4413x293.7343 249.1689x292.7831 249.8487x291.7958 250.4937x290.7867 251.7837x288.7686 252.9369x286.6653 254.0099x284.5239 255.083x282.3825 256.0743x280.2008 257.0128x277.9971 258.8896x273.5896 260.5585x269.096 262.1288x264.5703 263.6991x260.0446 265.1665x255.4837 266.5833x250.9076 268x246.3314 269.3649x241.7394 270.7092x237.1415 272.0536x232.5436 273.377x227.9396 274.702x223.3361 277.3522x214.1291 280.0091x204.9235 282.8198x195.7642 285.6304x186.6049 288.5902x177.4892 291.866x168.4858 293.5039x163.9841 295.2215x159.511 297.0477x155.0824 298.874x150.6537 300.8085x146.269 302.8914x141.9552 304.9744x137.6413 307.205x133.397 309.643x129.2734 312.0809x125.1497 314.725x121.1429 317.669x117.3639 319.141x115.4744 320.6887x113.643 322.3284x111.897 323.968x110.1511 325.6999x108.4897 327.5424x106.9592 329.3848x105.4287 331.3389x104.0279 333.4165x102.8361 335.4941x101.6442 337.6996x100.6671 340x100 341.8553x99.46198 343.7681x99.1244 345.6947x98.98336 347.6213x98.84232 349.5608x98.89517 351.4803x99.11326 353.3997x99.33134 355.2994x99.71394 357.1608x100.2306 359.0222x100.7473 360.8457x101.3979 362.6224x102.1562 366.1759x103.6728 369.5399x105.6157 372.7036x107.8336 375.8672x110.0514 378.8328x112.5459 381.6187x115.2228 384.4045x117.8998 387.0114x120.7605 389.4642x123.7457 391.917x126.7309 394.2159x129.8412 396.3853x133.0382 400.7242x139.4322 404.548x146.1663 408.0219x153.0686 411.4957x159.9709 414.6188x167.0462 417.5173x174.2091 420.4157x181.3721 423.0889x188.6247 425.6349x195.9204 428.1811x203.216 430.5996x210.5556 432.9699x217.9102 435.3401x225.2649 437.6618x232.6351 440x240]
```

```rebol
draw 480x480 [
    ;; `points-of` gives every vertex a path holds, control points
    ;; included; `/keys` only the ones which lie on the curve
    fill :grid10x10 fill-all
    pen 200.60.60 line-width 3 line-cap 2
    shape :knot-path
    pen off
    fill 0.0.200.120
    point-size 5 point :all-points
    fill 0.0.200.230
    point-size 10 point :key-points
    ;; `length` is the arc length of all the path's figures
    font :noto
    fill 60.60.60
    text 20x40 26 :length-text
]
```
![](assets/gen/path-points.png)


### Path sample
```rebol
;; one open curve, and the dart to stamp along it
track: b2d/path [move 40x400 curve 140x80 340x440 440x120]
dart:  b2d/path [move -12x-8 curve -2x-3 -2x3 -12x8 line 15x0 close]
;; twelve positions and headings, evenly spaced by arc length
marks: b2d/sample track 12
stamps: make block! 100
repeat i 12 [
    j: i * 3
    append stamps compose [
        reset-matrix
        translate (as-pair marks/(j - 2) marks/(j - 1))
        rotate (marks/:j)
        shape :dart
    ]
]
;; `point-at` for a single place: half way along by arc length
set [mid-point mid-angle] b2d/point-at track 50%
reduce [mid-point mid-angle]
```
```rebol
== [240x260 7.59464336859144]
```

```rebol
draw 480x480 [
    ;; `sample` walks the path once and gives `count` positions and
    ;; headings, evenly spaced by arc length - so the darts are the same
    ;; distance apart along the curve and each one faces the way it goes
    fill 250.248.244 fill-all
    pen 200.194.186 line-width 4 line-cap 2
    shape :track
    fill 40.60.100 pen 255.255.255 line-width 2
    stamps
    ;; `point-at` resolves a single position - here the half way mark
    reset-matrix
    translate :mid-point
    rotate :mid-angle
    pen off fill 230.60.60
    box -3x-40 3x-8
    circle 0x0 13
    fill 255.255.255
    circle 0x0 5
]
```
![](assets/gen/path-sample.png)

* * * *
This file was generated using [examples.r3](examples.r3) script.
