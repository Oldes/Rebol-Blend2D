REBOL [
	Title:   "Rebol Blend2D Extension"
	Name:    blend2d
	Version: 0.22.0.1
	Needs:   3.22.5
	Author:  @Oldes
	License: Apache-2.0
	Url:     https://github.com/Siskin-framework/Rebol-Blend2D
	Options: [delay]
	Exports: [draw premultiply]
	Purpose: {
		2D vector graphics using the Blend2D rendering engine - a `draw`
		dialect writing directly into Rebol images, plus reusable path,
		font and image handles.

		Data only - never evaluated. The C header (gen-blend2d.h) and the
		command table (gen-blend2d.c) are generated from this file by
		make-extension.r3, which also refreshes the reference sections of
		%README.md.
	}
]

;; ---------------------------------------------------------------------------
;; Banner put on top of the generated files.
logo: {//   ____  __   __        ______        __
//  / __ \/ /__/ /__ ___ /_  __/__ ____/ /
// / /_/ / / _  / -_|_-<_ / / / -_) __/ _ \
// \____/_/\_,_/\__/___(@)_/  \__/\__/_// /
//  ~~~ oldes.huhuman at gmail.com ~~~ /_/
//
// Project: Rebol/Blend2D extension
// SPDX-License-Identifier: Apache-2.0
// =============================================================================
// NOTE: auto-generated file, do not modify!}

;; ---------------------------------------------------------------------------
;; C-side configuration
;;
;; NOTE: the Blend2D header is carried by `c-header:` rather than by
;; `c-include:`. The template emits `c-include:` inside the `#ifdef REB_EXT`
;; branch only, while the declarations below need Blend2D's types in BOTH
;; build modes - `$c-header` is emitted after that #ifdef/#else block.
;c-include: []

c-header: {
#include <math.h>   // floor() - used by ROUND_TO_INT
#include <stdio.h>  // snprintf() - used by the `info` command and the molds
#include "blend2d/blend2d.h"

// Symbols of the registered handle types; defined in blend2d.c
extern REBCNT Handle_BLPath;
extern REBCNT Handle_BLFontFace;
extern REBCNT Handle_BLImage;

// Number of threads a rendering context is created with; see `set-threads`.
// Prefixed, because an embedded build links every extension into one binary.
extern uint32_t Blend2D_thread_count;
extern u32 Blend2d_codec_word;
}

;; ---------------------------------------------------------------------------
;; Words resolved at init time through RL_MAP_WORDS.
;;
;; `cmd` holds the words of the `draw` and path dialects, `arg` the words used
;; as their arguments. The generated W_BLEND2D_ARG_* values are only looked up
;; in the keyword tables of the C sources (see b2d_fetch_keyword) - never used
;; as offsets into Blend2D's enumerations - so the order is not significant.
;; A word may be listed only ONCE per list (each becomes an enum value).
;;
;; The path-accessor words of the `handles:` block below are collected into
;; `arg` by the generator - they are appended after the words listed here.
words: [
	cmd: [
		move
		move-by
		line
		line-by
		curve
		curve-by
		curv
		curv-by
		cubic
		cubic-by
		quad
		quad-by
		hline
		hline-by
		vline
		vline-by
		qcurve
		qcurve-by
		qcurv
		qcurv-by
		conic     ; a quadratic whose middle point carries a weight
		conic-by
		arc-by

		polygon
		shape
		box       ; two corners
		rect      ; a corner and a size
		circle
		ellipse
		arc
		image
		text
		fill-all ; fills all context area
		clear
		clear-all
		clear-clip
		point
		point-size
		triangle

		pen
		fill
		line-width
		line-cap
		line-join
		line-pattern ; dashes
		alpha
		blend     ; blend-mode?
		composite ; composite-mode?

		reset-matrix
		invert-matrix
		matrix
		skew
		transform
		rotate
		scale
		translate
		close

		clip

		font
		push
		spline
		;- aliases (for compatibility)
		fill-pen ; alias for `fill`
	]
	arg: [
		;- pattern/gradient modes
		pad              ; BL_EXTEND_MODE_PAD = 0,
		tile             ; BL_EXTEND_MODE_REPEAT = 1,
		flip             ; BL_EXTEND_MODE_REFLECT = 2,
		tile-y           ; BL_EXTEND_MODE_PAD_X_REPEAT_Y = 3,
		flip-y           ; BL_EXTEND_MODE_PAD_X_REFLECT_Y = 4,
		tile-x           ; BL_EXTEND_MODE_REPEAT_X_PAD_Y = 5,
		tile-x-flip-y    ; BL_EXTEND_MODE_REPEAT_X_REFLECT_Y = 6,
		flip-x           ; BL_EXTEND_MODE_REFLECT_X_PAD_Y = 7,
		flip-x-tile-y    ; BL_EXTEND_MODE_REFLECT_X_REPEAT_Y = 8,
		;- gradient types:
		linear
		radial
		conic
		;- gradient spread (`pad` is listed with the extend modes):
		repeat
		reflect
		;- blend modes:
		source-over      ; BL_COMP_OP_SRC_OVER = 0,
		source-copy      ; BL_COMP_OP_SRC_COPY = 1,
		source-in        ; BL_COMP_OP_SRC_IN = 2,
		source-out       ; BL_COMP_OP_SRC_OUT = 3,
		source-atop      ; BL_COMP_OP_SRC_ATOP = 4,
		destination-over ; BL_COMP_OP_DST_OVER = 5,
		destination-copy ; BL_COMP_OP_DST_COPY = 6,
		destination-in   ; BL_COMP_OP_DST_IN = 7,
		destination-out  ; BL_COMP_OP_DST_OUT = 8,
		destination-atop ; BL_COMP_OP_DST_ATOP = 9,
		xor              ; BL_COMP_OP_XOR = 10,
		clear            ; BL_COMP_OP_CLEAR = 11,
		plus             ; BL_COMP_OP_PLUS = 12,
		minus            ; BL_COMP_OP_MINUS = 13,
		modulate         ; BL_COMP_OP_MODULATE = 14,
		multiply         ; BL_COMP_OP_MULTIPLY = 15,
		screen           ; BL_COMP_OP_SCREEN = 16,
		overlay          ; BL_COMP_OP_OVERLAY = 17,
		darken           ; BL_COMP_OP_DARKEN = 18,
		lighten          ; BL_COMP_OP_LIGHTEN = 19,
		color-dodge      ; BL_COMP_OP_COLOR_DODGE = 20,
		color-burn       ; BL_COMP_OP_COLOR_BURN = 21,
		linear-burn      ; BL_COMP_OP_LINEAR_BURN = 22,
		linear-light     ; BL_COMP_OP_LINEAR_LIGHT = 23,
		pin-light        ; BL_COMP_OP_PIN_LIGHT = 24,
		hard-light       ; BL_COMP_OP_HARD_LIGHT = 25,
		soft-light       ; BL_COMP_OP_SOFT_LIGHT = 26,
		difference       ; BL_COMP_OP_DIFFERENCE = 27,
		exclusion        ; BL_COMP_OP_EXCLUSION = 28,
		;- line-join:
		miter
		bevel
		round        ; also a line-cap
		miter-round  ; the same as `miter round`
		miter-revert ; the same as `miter bevel`
		;- line-cap (`round` is listed with line-join):
		butt
		square
		round-in
		triangle     ; also a command name
		triangle-in
		;- arc types:
		open
		pie
		closed ; same as pie
		chord
		sweep
		large
		vectorial    ; text drawn like a shape
		offset       ; the dash offset of line-pattern
		;- image codecs
		png
		jpeg
		bmp
		qoi
		;------------------------------
		;	stroke-alignment
		;	center
		;	inner
		;	outer
	]
]

;; ---------------------------------------------------------------------------
;; Handle types registered by this extension.
;;
;; The keys below are documentation names; on the C side the types keep the
;; names they were always registered under - BLImage, BLPath and BLFontFace
;; (RL_REGISTER_HANDLE_SPEC in blend2d.c), which is what MOLD and
;; `system/catalog/handles` show.
;;
;; Each field row is:
;;
;;     NAME  GET-types  SET-types  "description"
;;
;; where `none` in the SET column marks a read-only field. All fields are
;; read-only here, so the handles register a get_path accessor only.
;;
;; The generator collects these field names into `words/arg`, so the
;; W_BLEND2D_ARG_* values used by the accessors are generated from this block.
handles: [
	image: [
		"Blend2D image (BLImage)"
		;NAME     GET       SET   DESCRIPTION
		size      pair!     none  "Image size in pixels"
		width     integer!  none  "Image width in pixels"
		height    integer!  none  "Image height in pixels"
		format    integer!  none  "Pixel format (BLFormat value; 1 is PRGB32)"
		stride    integer!  none  "Number of bytes between two consecutive rows"
	]
	path: [
		"Blend2D path (BLPath)"
		;NAME     GET       SET   DESCRIPTION
		size      integer!  none  "Number of vertices"
		capacity  integer!  none  "Bytes of vertex and control data which fit without reallocating"
		length    decimal!  none  "Arc length of all figures together, measured on each read"
	]
	font-face: [
		"Blend2D font face (BLFontFace)"
		;NAME         GET       SET   DESCRIPTION
		glyphs        integer!  none  "Number of glyphs the face provides"
		face-type     integer!  none  "Face type (BLFontFaceType value)"
		outline-type  integer!  none  "Outline type (BLFontOutlineType value)"
		revision      integer!  none  "Face revision"
		face-index    integer!  none  "Index of the face in a font collection"
		face-flags    integer!  none  "Face flags (BLFontFaceFlags bit set)"
		diag-flags    integer!  none  "Diagnostic flags (BLFontFaceDiagFlags bit set)"
	]
]

;; ---------------------------------------------------------------------------
;; Commands.
;; The `_init` command is injected as the first one by the generator.
;; The order fixes the command indexes, so new commands are APPENDED.
commands: [
	draw: [
		{Draws scalable vector graphics to an image}
		image    [image! pair!] "Target image, or a size of a new one"
		commands [block!]       "The draw dialect"
	]
	path: [
		{Prepares path object}
		commands [block!] "Path dialect: move, line, curve, curv, qcurve, qcurv, conic, arc, hline, vline, close"
	]
	font: [
		{Prepares font handle}
		file [file! string! binary!] "Font location or name, or its data"
	]
	image: [
		{Prepares Blend2D's native image}
		from [pair! image! file!] "Size of a new image, an image to wrap, or a file to load"
	]
	info: [
		{Returns info about Blend2D library}
		/of handle [handle!] "Blend2D object"
	]
	set-threads: [
		{Sets number of threads to be used}
		count [integer!] {0 means synchronous rendering; 1 is for async on main thread only else thread pool is used}
	]
	codec-handle: [
		{Returns a codec dispatcher as a `codec` handle, for use as `entry`}
		format [word!] "png, jpeg, bmp or qoi"
	]
	encode: [
		{Encodes an image into a binary}
		format [word!]          "png, bmp or qoi (Blend2D has no JPEG encoder)"
		image  [image! handle!] "A Rebol image or a Blend2D image handle"
	]
	decode: [
		{Decodes an image from a binary; the format is recognized from the data}
		data [binary!]
	]
	codecs: [
		{Returns the words of the image formats this build can handle}
	]
	premultiply: [
		{Multiplies the colour channels of an image by its alpha, in place}
		image [image!] "Modified"
		/back "Undoes the premultiplication instead"
	]
	log-level: [
		"Returns how the dialects report invalid commands (see `set-log-level`)"
	]
	set-log-level: [
		"Sets how the dialects report invalid commands. Returns the previous level."
		level [integer!] "0 = silent (skipped), 1 = warning (printed and skipped), 2 = error (thrown), 3 = debug (as 2, and every command is traced)"
	]
	points-of: [
		{Returns the vertices of a path as an #(f64!) vector of x/y pairs}
		path [handle!] "Path made by `path`"
		/keys "Only the points which lie on the curve, without the control points"
	]
	shape-of: [
		{Returns the path dialect which rebuilds a path}
		path [handle!] "Path made by `path`"
	]
	point-at: [
		{Returns [position heading] at a distance along a path; the heading is in degrees}
		path [handle!] "Path made by `path`"
		at [number! percent!] "Distance in user units, or a fraction of the length"
	]
	sample: [
		{Returns positions and headings along a path, evenly spaced by arc length, as x/y/angle triples}
		path  [handle!]  "Path made by `path`"
		count [integer!] "How many"
		/into "Fills an existing vector from its index instead of making one"
		 target [vector!] "#(f64!) with room for three values per sample"
	]
	text-path: [
		{Returns the outlines of a text as a path, with the baseline origin at 0x0}
		font [handle!] "Font face made by `font`"
		size [number!] "Font size"
		text [string!] "The text, from its position"
		/glyphs "A block of [path! pair!] couples instead: each glyph at its own origin, with its place on the baseline"
	]
	text-advance: [
		{Returns how far the baseline advances over a text, as a pair}
		font [handle!] "Font face made by `font`"
		size [number!] "Font size"
		text [string!] "The text, from its position"
	]
	size-text: [
		{Returns the size one line of a text needs: its advance, by the font's line height}
		font [handle!] "Font face made by `font`"
		size [number!] "Font size"
		text [string!] "The text, from its position"
	]
	;; A scratch pad for quick native experiments - not part of the module's
	;; interface. Enable it here AND in the nest file (which leaves
	;; %blend2d-command-draw-test.c out of the build) at the same time; the
	;; command must stay LAST, so that enabling it cannot move the indices of
	;; the commands above.
	;draw-test: [
	;	{Draws a hardcoded gradient into an image (used for quick native experiments)}
	;	image [image! pair!] "Target image, or a size of a new one"
	;]
]

;; ---------------------------------------------------------------------------
;; Registration.
;;
;; `register-codec` builds the same object shape that base-defs.reb builds for
;; the internal codecs at boot, and appends the suffixes to
;; system/catalog/file-types. That boot loop only runs once, so a codec
;; registered from the C side later would stay a bare handle in system/codecs
;; and DECODE would not recognise it - the object has to be made here.
;;
;; A format the host already provides is left alone: importing this module for
;; `draw` must not replace the interpreter's own codec.
mezzanine: [
	foreach [name title suffixes] [
		png  "Portable Network Graphics"        [%.png]
		jpeg "Joint Photographic Experts Group" [%.jpg %.jpeg %.jfif]
		bmp  "Device independent bitmap"        [%.bmp]
		qoi  "Quite OK Image"                   [%.qoi]
	][
		unless object? select system/codecs name [
			register-codec compose/only [
				name:     (to lit-word! name)
				type:     'image
				title:    (title)
				suffixes: (suffixes)
				entry:    (codec-handle name)
			]
		]
	]
	protect/hide 'codec-handle
]
