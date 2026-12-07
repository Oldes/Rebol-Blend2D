//   ____  __   __        ______        __
//  / __ \/ /__/ /__ ___ /_  __/__ ____/ /
// / /_/ / / _  / -_|_-<_ / / / -_) __/ _ \
// \____/_/\_,_/\__/___(@)_/  \__/\__/_// /
//  ~~~ oldes.huhuman at gmail.com ~~~ /_/
//
// Project: Rebol/Blend2D extension
// SPDX-License-Identifier: Apache-2.0
// =============================================================================
// The `draw` command - evaluates the drawing dialect into a Rebol image.
//

#include "gen-blend2d.h"
#include "blend2d-command.h"
#include "blend2d-spline.h"

REBOOL b2d_spline_command(BLPathCore *path, REBSER *cmds, REBCNT *index_io);

static const REBYTE *ERR_TARGET  = (const REBYTE*)"Blend2D failed to attach the target image!";
static const REBYTE *ERR_CONTEXT = (const REBYTE*)"Blend2D failed to initialize a rendering context!";
static const REBYTE *ERR_DRAW    = (const REBYTE*)"Blend2D draw failed!";


//== keyword arguments ========================================================
// Each table lists the keywords valid at one position (see b2d_fetch_keyword).

// Beyond the edges of an image fill or pen
static const B2D_KEYWORD kw_extend[] = {
	{W_BLEND2D_ARG_PAD,           BL_EXTEND_MODE_PAD},
	{W_BLEND2D_ARG_TILE,          BL_EXTEND_MODE_REPEAT},
	{W_BLEND2D_ARG_FLIP,          BL_EXTEND_MODE_REFLECT},
	{W_BLEND2D_ARG_TILE_Y,        BL_EXTEND_MODE_PAD_X_REPEAT_Y},
	{W_BLEND2D_ARG_FLIP_Y,        BL_EXTEND_MODE_PAD_X_REFLECT_Y},
	{W_BLEND2D_ARG_TILE_X,        BL_EXTEND_MODE_REPEAT_X_PAD_Y},
	{W_BLEND2D_ARG_TILE_X_FLIP_Y, BL_EXTEND_MODE_REPEAT_X_REFLECT_Y},
	{W_BLEND2D_ARG_FLIP_X,        BL_EXTEND_MODE_REFLECT_X_PAD_Y},
	{W_BLEND2D_ARG_FLIP_X_TILE_Y, BL_EXTEND_MODE_REFLECT_X_REPEAT_Y},
	{0, 0}
};
static const B2D_KEYWORD kw_gradient[] = {
	{W_BLEND2D_ARG_LINEAR,  BL_GRADIENT_TYPE_LINEAR},
	{W_BLEND2D_ARG_RADIAL,  BL_GRADIENT_TYPE_RADIAL},
	{W_BLEND2D_ARG_CONIC,   BL_GRADIENT_TYPE_CONIC},
	{0, 0}
};
// What is beyond the ends of a gradient
static const B2D_KEYWORD kw_spread[] = {
	{W_BLEND2D_ARG_PAD,     BL_EXTEND_MODE_PAD},
	{W_BLEND2D_ARG_REPEAT,  BL_EXTEND_MODE_REPEAT},
	{W_BLEND2D_ARG_REFLECT, BL_EXTEND_MODE_REFLECT},
	{0, 0}
};
static const B2D_KEYWORD kw_line_join[] = {
	{W_BLEND2D_ARG_MITER,        BL_STROKE_JOIN_MITER_CLIP},
	{W_BLEND2D_ARG_BEVEL,        BL_STROKE_JOIN_BEVEL},
	{W_BLEND2D_ARG_ROUND,        BL_STROKE_JOIN_ROUND},
	{W_BLEND2D_ARG_MITER_ROUND,  BL_STROKE_JOIN_MITER_ROUND}, // as in AGG
	{W_BLEND2D_ARG_MITER_REVERT, BL_STROKE_JOIN_MITER_BEVEL}, // as in AGG
	{0, 0}
};
static const B2D_KEYWORD kw_line_cap[] = {
	{W_BLEND2D_ARG_BUTT,        BL_STROKE_CAP_BUTT},
	{W_BLEND2D_ARG_SQUARE,      BL_STROKE_CAP_SQUARE},
	{W_BLEND2D_ARG_ROUND,       BL_STROKE_CAP_ROUND},
	{W_BLEND2D_ARG_ROUND_IN,    BL_STROKE_CAP_ROUND_REV},
	{W_BLEND2D_ARG_TRIANGLE,    BL_STROKE_CAP_TRIANGLE},
	{W_BLEND2D_ARG_TRIANGLE_IN, BL_STROKE_CAP_TRIANGLE_REV},
	{0, 0}
};
static const B2D_KEYWORD kw_miter_fallback[] = {
	{W_BLEND2D_ARG_BEVEL, BL_STROKE_JOIN_MITER_BEVEL},
	{W_BLEND2D_ARG_ROUND, BL_STROKE_JOIN_MITER_ROUND},
	{0, 0}
};
static const B2D_KEYWORD kw_blend[] = {
	{W_BLEND2D_ARG_SOURCE_OVER,      BL_COMP_OP_SRC_OVER},
	{W_BLEND2D_ARG_SOURCE_COPY,      BL_COMP_OP_SRC_COPY},
	{W_BLEND2D_ARG_SOURCE_IN,        BL_COMP_OP_SRC_IN},
	{W_BLEND2D_ARG_SOURCE_OUT,       BL_COMP_OP_SRC_OUT},
	{W_BLEND2D_ARG_SOURCE_ATOP,      BL_COMP_OP_SRC_ATOP},
	{W_BLEND2D_ARG_DESTINATION_OVER, BL_COMP_OP_DST_OVER},
	{W_BLEND2D_ARG_DESTINATION_COPY, BL_COMP_OP_DST_COPY},
	{W_BLEND2D_ARG_DESTINATION_IN,   BL_COMP_OP_DST_IN},
	{W_BLEND2D_ARG_DESTINATION_OUT,  BL_COMP_OP_DST_OUT},
	{W_BLEND2D_ARG_DESTINATION_ATOP, BL_COMP_OP_DST_ATOP},
	{W_BLEND2D_ARG_XOR,              BL_COMP_OP_XOR},
	{W_BLEND2D_ARG_CLEAR,            BL_COMP_OP_CLEAR},
	{W_BLEND2D_ARG_PLUS,             BL_COMP_OP_PLUS},
	{W_BLEND2D_ARG_MINUS,            BL_COMP_OP_MINUS},
	{W_BLEND2D_ARG_MODULATE,         BL_COMP_OP_MODULATE},
	{W_BLEND2D_ARG_MULTIPLY,         BL_COMP_OP_MULTIPLY},
	{W_BLEND2D_ARG_SCREEN,           BL_COMP_OP_SCREEN},
	{W_BLEND2D_ARG_OVERLAY,          BL_COMP_OP_OVERLAY},
	{W_BLEND2D_ARG_DARKEN,           BL_COMP_OP_DARKEN},
	{W_BLEND2D_ARG_LIGHTEN,          BL_COMP_OP_LIGHTEN},
	{W_BLEND2D_ARG_COLOR_DODGE,      BL_COMP_OP_COLOR_DODGE},
	{W_BLEND2D_ARG_COLOR_BURN,       BL_COMP_OP_COLOR_BURN},
	{W_BLEND2D_ARG_LINEAR_BURN,      BL_COMP_OP_LINEAR_BURN},
	{W_BLEND2D_ARG_LINEAR_LIGHT,     BL_COMP_OP_LINEAR_LIGHT},
	{W_BLEND2D_ARG_PIN_LIGHT,        BL_COMP_OP_PIN_LIGHT},
	{W_BLEND2D_ARG_HARD_LIGHT,       BL_COMP_OP_HARD_LIGHT},
	{W_BLEND2D_ARG_SOFT_LIGHT,       BL_COMP_OP_SOFT_LIGHT},
	{W_BLEND2D_ARG_DIFFERENCE,       BL_COMP_OP_DIFFERENCE},
	{W_BLEND2D_ARG_EXCLUSION,        BL_COMP_OP_EXCLUSION},
	{0, 0}
};
static const B2D_KEYWORD kw_text[] = {
	{W_BLEND2D_ARG_VECTORIAL, 1},
	{0, 0}
};
static const B2D_KEYWORD kw_dash_offset[] = {
	{W_BLEND2D_ARG_OFFSET, 1},
	{0, 0}
};
static const B2D_KEYWORD kw_arc[] = {
	{W_BLEND2D_ARG_OPEN,   BL_GEOMETRY_TYPE_ARC_D},
	{W_BLEND2D_ARG_PIE,    BL_GEOMETRY_TYPE_PIE_D},
	{W_BLEND2D_ARG_CLOSED, BL_GEOMETRY_TYPE_PIE_D},
	{W_BLEND2D_ARG_CHORD,  BL_GEOMETRY_TYPE_CHORD_D},
	{0, 0}
};

// The optional extend mode after an image fill or pen: a keyword, or an
// integer (BLExtendMode). Repeated when there is none.
static REBCNT b2d_extend_mode(REBSER *cmds, REBCNT *index) {
	RXIARG arg;
	REBINT kw;
	if (b2d_fetch_keyword(cmds, index, kw_extend, &kw)) return (REBCNT)kw;
	if (RXT_INTEGER == RL_GET_VALUE(cmds, *index, &arg)
		&& arg.int64 >= 0 && arg.int64 <= BL_EXTEND_MODE_MAX_VALUE) {
		(*index)++;
		return (REBCNT)arg.int64;
	}
	return BL_EXTEND_MODE_REPEAT;
}


// A line cap at *index: a keyword or an integer (BLStrokeCap). A word which
// is also a command name (`triangle`) followed by a pair is that command, so
// it is left for it.
static REBOOL line_cap(REBSER *cmds, REBCNT *index, REBINT *cap) {
	RXIARG arg;
	REBCNT start = *index, cmd;
	if (b2d_fetch_keyword(cmds, index, kw_line_cap, cap)) {
		if (fetch_word(cmds, start, Blend2d_cmd_words, &cmd)
		 && RXT_PAIR == RL_GET_VALUE(cmds, *index, &arg)) {
			*index = start;
			return FALSE;
		}
		return TRUE;
	}
	if (RXT_INTEGER == RL_GET_VALUE_RESOLVED(cmds, *index, &arg)
	 && arg.int64 >= 0 && arg.int64 <= BL_STROKE_CAP_MAX_VALUE) {
		*cap = (REBINT)arg.int64;
		(*index)++;
		return TRUE;
	}
	return FALSE;
}


// Adds the points at *index to `path` as a polyline: pairs inline, a block of
// pairs or an #(f64!) vector of x y values. FALSE when there is not even one
// point (nothing is consumed then).
static REBOOL points_to_path(BLPathCore *path, REBSER *cmds, REBCNT *index) {
	RXIARG a;
	REBCNT type = RL_GET_VALUE_RESOLVED(cmds, *index, &a);

	if (type == RXT_PAIR) {
		bl_path_move_to(path, a.pair.x, a.pair.y);
		(*index)++;
		while (RXT_PAIR == RL_GET_VALUE(cmds, *index, &a)) {
			bl_path_line_to(path, a.pair.x, a.pair.y);
			(*index)++;
		}
		return TRUE;
	}
	if (type == RXT_BLOCK) {
		REBSER *blk = (REBSER*)a.series;
		REBCNT  ind = a.index;
		if (RXT_PAIR != RL_GET_VALUE(blk, ind, &a)) return FALSE;
		bl_path_move_to(path, a.pair.x, a.pair.y);
		while (RXT_PAIR == RL_GET_VALUE(blk, ++ind, &a)) {
			bl_path_line_to(path, a.pair.x, a.pair.y);
		}
		(*index)++;
		return TRUE;
	}
	if (type == RXT_VECTOR) {
		REBDEC *data;
		REBCNT  num = b2d_vector_f64(&a, &data) >> 1; // 2 values per point
		if (num == 0) return FALSE;
		bl_path_move_to(path, data[0], data[1]);
		while (--num > 0) {
			data += 2;
			bl_path_line_to(path, data[0], data[1]);
		}
		(*index)++;
		return TRUE;
	}
	return FALSE;
}


//== gradients ================================================================

// A number at `index` (integer!, decimal! or percent!), resolved.
static REBOOL number_at(REBSER *ser, REBCNT index, REBDEC *num) {
	RXIARG a;
	REBCNT type = RL_GET_VALUE_RESOLVED(ser, index, &a);
	if (type == RXT_DECIMAL || type == RXT_PERCENT) { *num = a.dec64; return TRUE; }
	if (type == RXT_INTEGER) { *num = (REBDEC)a.int64; return TRUE; }
	return FALSE;
}

static REBOOL pair_at(REBSER *ser, REBCNT index, REBDEC *xy) {
	RXIARG a;
	if (RXT_PAIR != RL_GET_VALUE_RESOLVED(ser, index, &a)) return FALSE;
	xy[0] = a.pair.x;
	xy[1] = a.pair.y;
	return TRUE;
}

// The lengths of `line-pattern` (dash, gap, dash, gap...): numbers inline, a
// block of numbers or an f64 vector. Returns how many there are (0 for an
// empty block or vector), or -1 when they are not valid: more than
// MAX_DASHES, a negative one, or all of them 0.
#define MAX_DASHES 64
static REBINT dash_array(REBSER *cmds, REBCNT *index, float *dashes) {
	RXIARG a;
	REBDEC d, sum = 0, *data;
	REBCNT i, len, n = 0;
	REBCNT type = RL_GET_VALUE_RESOLVED(cmds, *index, &a);

	if (type == RXT_BLOCK) {
		REBSER *blk = (REBSER*)a.series;
		for (i = a.index; i < SERIES_TAIL(blk); i++) {
			if (n == MAX_DASHES || !number_at(blk, i, &d)) return -1;
			dashes[n++] = (float)d;
		}
		(*index)++;
	}
	else if (type == RXT_VECTOR) {
		if (!RXI_VECTOR_FLOAT(a.vector.info) || RXI_VECTOR_BITS(a.vector.info) != 64) return -1;
		len = b2d_vector_f64(&a, &data);
		if (len > MAX_DASHES) return -1;
		for (i = 0; i < len; i++) dashes[n++] = (float)data[i];
		(*index)++;
	}
	else if (type == RXT_INTEGER || type == RXT_DECIMAL) {
		// the first one may come from a variable, the rest are inline
		do {
			if (n == MAX_DASHES) return -1;
			dashes[n++] = (float)(type == RXT_INTEGER ? (REBDEC)a.int64 : a.dec64);
			(*index)++;
			type = RL_GET_VALUE(cmds, *index, &a);
		} while (type == RXT_INTEGER || type == RXT_DECIMAL);
	}
	else return -1;

	for (i = 0; i < n; i++) {
		if (!(dashes[i] >= 0) || dashes[i] > 1e30f) return -1; // also NaN
		sum += dashes[i];
	}
	if (n > 0 && sum == 0) return -1;
	// NOTE: Blend2D dev strokes a single length solid (it dashes only with 2
	// or more), although an odd count is otherwise repeated; so it is doubled.
	if (n == 1) dashes[n++] = dashes[0];
	return (REBINT)n;
}


// Adds the color stops at `index` of `ser` to the gradient: a run of colors
// evenly spaced (color1 color2 ...), or colors each followed by its offset
// (color1 offset1 color2 offset2 ...; a missing last offset is 1.0). A single
// color fades to transparent white. Returns the index past the stops.
static REBCNT gradient_stops(BLGradientCore *g, REBSER *ser, REBCNT index) {
	RXIARG a;
	REBCNT n = 0, i, count = 0;
	REBDEC offset;
	uint32_t color;

	while (RXT_TUPLE == RL_GET_VALUE_RESOLVED(ser, index + n, &a)) n++;
	if (n == 0) return index;
	if (n > 1) {
		for (i = 0; i < n; i++) {
			RL_GET_VALUE_RESOLVED(ser, index + i, &a);
			bl_gradient_add_stop_rgba32(g, (double)i / (double)(n - 1), TUPLE_TO_COLOR(a));
		}
		return index + n;
	}
	while (RXT_TUPLE == RL_GET_VALUE_RESOLVED(ser, index, &a)) {
		color = TUPLE_TO_COLOR(a);
		index++;
		if (number_at(ser, index, &offset)) {
			index++;
			if (offset < 0.0) offset = 0.0;
			if (offset > 1.0) offset = 1.0;
			bl_gradient_add_stop_rgba32(g, offset, color);
			count++;
		}
		else {
			bl_gradient_add_stop_rgba32(g, 1.0, color);
			count++;
			break;
		}
	}
	if (count == 1) bl_gradient_add_stop_rgba32(g, 1.0, 0x00FFFFFFu);
	return index;
}

// The rest of `fill <type> ...` or `pen <type> ...` (when `stroke` is set):
//   [spread] [colors | block!] start (end | [focal] radius | [angle [repeat]])
// Sets the fill or stroke style; FALSE when the arguments do not fit.
static REBOOL b2d_gradient(BLContextCore *ctx, REBSER *cmds, REBCNT *index_io, REBCNT kind, REBOOL stroke) {
	BLGradientCore g;
	RXIARG a;
	REBCNT index = *index_io;
	REBINT spread;
	REBOOL ok = FALSE;
	// The values not given below must be zero: a radial gradient's focal
	// radius (r1) is never given in the dialect.
	// NOTE: the values used to be taken from a scratch buffer as the previous
	// commands left it, so r1 was whatever they wrote there.
	REBDEC v[6] = { 0, 0, 0, 0, 0, 0 };

	// conic goes around repeatedly unless told otherwise, the others are padded
	if (!b2d_fetch_keyword(cmds, &index, kw_spread, &spread)) {
		spread = (kind == BL_GRADIENT_TYPE_CONIC) ? BL_EXTEND_MODE_REPEAT : BL_EXTEND_MODE_PAD;
	}
	bl_gradient_init(&g);
	if (BL_SUCCESS != bl_gradient_create(&g, (BLGradientType)kind, v, (BLExtendMode)spread, NULL, 0, NULL)) goto done;

	// the colors: in a block, or inline (as in Red)
	if (RXT_BLOCK == RL_GET_VALUE_RESOLVED(cmds, index, &a)) {
		gradient_stops(&g, (REBSER*)a.series, a.index);
		index++;
	}
	else {
		index = gradient_stops(&g, cmds, index);
	}

	if (!pair_at(cmds, index, v)) goto done; // start or center
	index++;
	switch (kind) {
	case BL_GRADIENT_TYPE_LINEAR:
		if (!pair_at(cmds, index, v + 2)) goto done; // end
		index++;
		break;
	case BL_GRADIENT_TYPE_RADIAL:
		if (pair_at(cmds, index, v + 2)) index++;     // focal point
		else { v[2] = v[0]; v[3] = v[1]; }            // ...or the center
		if (!number_at(cmds, index, v + 4)) goto done; // radius
		index++;
		break;
	default: // conic
		v[3] = 1.0;
		if (number_at(cmds, index, v + 2)) {          // start angle
			index++;
			if (number_at(cmds, index, v + 3)) index++; // repeat count
		}
	}
	bl_gradient_set_values(&g, 0, v, kind == BL_GRADIENT_TYPE_RADIAL ? 5 : 4);
	if (stroke) bl_context_set_stroke_style(ctx, &g);
	else        bl_context_set_fill_style(ctx, &g);
	ok = TRUE;

done:
	bl_gradient_reset(&g);
	*index_io = index;
	return ok;
}


// How deep blocks between the commands (and `push`) may be nested.
#define MAX_BLOCK_DEPTH 64

// Where to return to after a nested block. For `push`, also the state to
// restore - the part of it which is not Blend2D's own (bl_context_save keeps
// that: the matrix, clip, styles, alpha, blend mode and stroke options).
typedef struct {
	REBSER *series;
	REBCNT  index;
	REBOOL  push;
	REBOOL  has_fill;
	REBOOL  has_stroke;
	REBDEC  stroke_width;
	REBDEC  point_rx;
	REBDEC  point_ry;
} B2D_NESTED;

// Stores where to return to (and, for a `push` or a scope, the state to
// restore) before a nested block is entered. Expects the locals of
// cmd_blend2d_draw.
#define SAVE_NESTED(is_push) \
	nested[depth].series       = cmds; \
	nested[depth].index        = index; \
	nested[depth].push         = (is_push); \
	nested[depth].has_fill     = has_fill; \
	nested[depth].has_stroke   = has_stroke; \
	nested[depth].stroke_width = stroke_width; \
	nested[depth].point_rx     = point[2]; \
	nested[depth].point_ry     = point[3];

// A transformation or a clip may be followed by a block (as in Red, also from
// a variable): then only the commands in it are drawn with it, in an isolated
// state like in `push`. SCOPE_OPEN goes after the arguments are taken and
// before the change is applied - so the state saved is the one before it -
// SCOPE_ENTER after it is applied.
#define SCOPE_BLOCK arg[ARG_BUFFER_SIZE - 1]
#define SCOPE_OPEN \
	scoped = fetch_block(cmds, index, &SCOPE_BLOCK); \
	if (scoped) { \
		if (depth >= MAX_BLOCK_DEPTH) goto error; \
		if (BL_SUCCESS != bl_context_save(&ctx, NULL)) goto error; \
		index++; \
		SAVE_NESTED(TRUE) \
	}
#define SCOPE_ENTER \
	if (scoped) { \
		depth++; \
		cmds  = (REBSER*)SCOPE_BLOCK.series; \
		index = SCOPE_BLOCK.index; \
	}

// A block of commands at the position: a block, or a word (which is not a
// command) or a get-word whose value is a block - so a block of commands may
// be kept in a variable and reused.
static REBOOL fetch_block(REBSER *cmds, REBCNT index, RXIARG *blk) {
	REBCNT type = RL_GET_VALUE(cmds, index, blk);
	if (type == RXT_BLOCK) return TRUE;
	if (type == RXT_GET_WORD || (type == RXT_WORD && !RL_FIND_WORD(Blend2d_cmd_words, blk->int32a))) {
		return RXT_BLOCK == RL_GET_VALUE_RESOLVED(cmds, index, blk);
	}
	return FALSE;
}


// The first argument is either an image! to draw into, or a pair! - the size
// of a new image. Either way the frame's first slot is left holding the image
// which the command returns.
REBSER* b2d_target_image(RXIFRM *frm, REBINT *width, REBINT *height) {
	REBSER *reb_img;
	REBINT w, h;

	if (RXA_TYPE(frm, 1) == RXT_PAIR) {
		REBXYF size = RXA_PAIR(frm, 1);
		w = ROUND_TO_INT(size.x);
		h = ROUND_TO_INT(size.y);
		if (w <= 0 || h <= 0) return NULL;
		reb_img = (REBSER*)RL_MAKE_IMAGE(w, h);
	}
	else {
		w = RXA_IMAGE_WIDTH(frm, 1);
		h = RXA_IMAGE_HEIGHT(frm, 1);
		reb_img = (REBSER*)RXA_ARG(frm, 1).image;
	}
	if (reb_img == NULL || w <= 0 || h <= 0) return NULL;

	RXA_TYPE(frm, 1) = RXT_IMAGE;
	RXA_ARG(frm, 1).image  = reb_img;
	RXA_ARG(frm, 1).width  = w;
	RXA_ARG(frm, 1).height = h;
	RXA_ARG(frm, 1).image_index = 0;

	*width  = w;
	*height = h;
	return reb_img;
}


COMMAND cmd_blend2d_draw(RXIFRM *frm, void *reb_ctx) {
	BLResult r;
	BLImageCore img_target, img_pattern, img;
	BLImageCore *current_img = NULL;
	BLPatternCore pattern;
	BLPathCore path;
	BLFontCore font;
	BLFontFaceCore font_face;
	BLFontFaceCore *font_face_ext = NULL;

	BLContextCore ctx;
	BLContextCreateInfo cci;
	BLRect  rect;
	BLRectI rectI;
	BLPoint pt;
	BLPoint origin = { 0, 0 };

	REBINT  w, h;
	REBSER *reb_img;
	REBSER *cmds;
	REBCNT  index, cmd_pos = 0, cmd = 0, type, mode, i;
	REBCNT  err = BL_SUCCESS;
	REBI64  cap;
	// Shapes are stroked by default (black, 1 wide - Blend2D's defaults), like
	// in AGG; nothing is filled until a fill is set.
	// NOTE: nothing used to be stroked until a pen or a line width was set.
	REBOOL  has_fill = FALSE, has_stroke = TRUE;
	REBDEC  stroke_width = 1.0; // 0 draws no stroke, but the pen stays on
	REBOOL  has_font = FALSE; // a font was loaded
	REBOOL  stopped  = FALSE; // an invalid command stopped the evaluation (see the log level)
	// the positions to return to after the blocks between the commands
	B2D_NESTED nested[MAX_BLOCK_DEPTH];
	REBCNT  depth = 0;
	REBOOL  scoped; // a transformation or a clip is followed by a block
	REBINT  kw; // a keyword's value
	REBDEC  sz, width;
	REBDEC  font_size = 10.0;
	REBDEC  point[4] = { 0, 0, 1.0, 1.0 }; // an ellipse: center and radii (the default point is 2px)

	REBDEC doubles[DOUBLE_BUFFER_SIZE];
	RXIARG arg[ARG_BUFFER_SIZE];

	bl_path_init(&path);
	bl_image_init(&img_target);
	bl_image_init(&img_pattern);
	bl_image_init(&img);
	bl_font_init(&font);
	bl_font_face_init(&font_face);

	reb_img = b2d_target_image(frm, &w, &h);
	if (reb_img == NULL) RETURN_ERROR(ERR_TARGET);

	r = bl_image_create_from_data(&img_target, w, h, BL_FORMAT_PRGB32,
		SERIES_DATA(reb_img), (intptr_t)w * 4, BL_DATA_ACCESS_MODE_RW, NULL, NULL);
	if (r != BL_SUCCESS) RETURN_ERROR(ERR_TARGET);

	memset(&cci, 0, sizeof(cci));
	cci.thread_count = Blend2D_thread_count;

	r = bl_context_init_as(&ctx, &img_target, &cci);
	if (r != BL_SUCCESS) {
		bl_image_reset(&img_target);
		RETURN_ERROR(ERR_CONTEXT);
	}

	cmds  = RXA_SERIES(frm, 2);
	index = RXA_INDEX(frm, 2);

	for (;;) {
		if (index >= SERIES_TAIL(cmds)) {
			// the end of a block between the commands: back to the one it was in
			if (depth == 0) break;
			depth--;
			cmds  = nested[depth].series;
			index = nested[depth].index;
			if (nested[depth].push) {
				bl_context_restore(&ctx, NULL);
				has_fill     = nested[depth].has_fill;
				has_stroke   = nested[depth].has_stroke;
				stroke_width = nested[depth].stroke_width;
				point[2]     = nested[depth].point_rx;
				point[3]     = nested[depth].point_ry;
			}
			continue;
		}
		// Between the commands (as in Red): a block (also from a variable) is
		// drawn as if its commands were here - the state is not isolated -
		// and a set-word only marks a position in the block, so it is skipped.
		type = RL_GET_VALUE(cmds, index, &arg[0]);
		if (type == RXT_SET_WORD) { index++; continue; }
		if (fetch_block(cmds, index, &arg[0])) {
			index++;
			if (depth >= MAX_BLOCK_DEPTH) {
				// too deep (or a block which contains itself)
				cmd = 0;
				cmd_pos = index;
				goto error;
			}
			SAVE_NESTED(FALSE)
			depth++;
			cmds  = (REBSER*)arg[0].series;
			index = arg[0].index;
			continue;
		}
		if (!fetch_word(cmds, index++, Blend2d_cmd_words, &cmd)) {
			trace("expected word as a command!");
			// resume right after the value which is not a command
			// NOTE: the position used to stay 0 when the very first value was
			// not a command, so the evaluation restarted from the series' head
			// instead of the position the block was given at.
			cmd = 0;
			cmd_pos = index;
			goto error;
		}
	process_cmd: // reached from the error loop, which skips values until it finds a command

		cmd_pos = index; // used to report the error position
		if (b2d_log_level >= B2D_LOG_DEBUG) b2d_trace_command("draw", cmds, cmd_pos - 1);
		debug_print("cmd index: %u cmd: %u\n", index, cmd);
		switch (cmd) {

		case W_BLEND2D_CMD_FILL:
		case W_BLEND2D_CMD_FILL_PEN:

			if (b2d_fetch_keyword(cmds, &index, kw_gradient, &kw)) {
				if (!b2d_gradient(&ctx, cmds, &index, (REBCNT)kw, FALSE)) goto error;
				has_fill = TRUE;
				break;
			}

			RESOLVE_ARG(0)
			if (RXT_TUPLE == type) {
				bl_context_set_fill_style_rgba32(&ctx, TUPLE_TO_COLOR(arg[0]));
				has_fill = TRUE;
			}
			else if (type == RXT_LOGIC || type == RXT_NONE) {
				// on: with the last fill (black at first); off or none: no fill
				// NOTE: true used to change nothing, and none was not taken.
				has_fill = (type == RXT_LOGIC && arg[0].int32a);
			}
			else if (type == RXT_HANDLE) {
				if (!VAL_IS_HANDLE(arg[0], Handle_BLImage)) goto error;
				current_img = (BLImageCore*)arg[0].handle.hob->data;
				goto pattern_mode;
			}
			else if (type == RXT_IMAGE) {
				bl_image_reset(&img_pattern);
				r = bl_image_create_from_data(&img_pattern, arg[0].width, arg[0].height, BL_FORMAT_PRGB32,
					SERIES_DATA((REBSER*)arg[0].image), (intptr_t)arg[0].width * 4, BL_DATA_ACCESS_MODE_RO, NULL, NULL);
				if (r != BL_SUCCESS) goto error;
				current_img = &img_pattern;
			pattern_mode:
				mode = b2d_extend_mode(cmds, &index);
				bl_pattern_init_as(&pattern, current_img, NULL, mode, NULL);
				bl_context_set_fill_style(&ctx, &pattern);
				has_fill = TRUE;
				bl_pattern_reset(&pattern);
			}
			else goto error;
			break;


		case W_BLEND2D_CMD_PEN:

			if (b2d_fetch_keyword(cmds, &index, kw_gradient, &kw)) {
				if (!b2d_gradient(&ctx, cmds, &index, (REBCNT)kw, TRUE)) goto error;
				has_stroke = TRUE;
				break;
			}
			RESOLVE_ARG(0)
			if (RXT_TUPLE == type) {
				bl_context_set_stroke_style_rgba32(&ctx, TUPLE_TO_COLOR(arg[0]));
				has_stroke = TRUE;
			}
			else if (type == RXT_LOGIC || type == RXT_NONE) {
				// on: with the last pen (black at first); off or none: no stroke
				// NOTE: true used to change nothing, and none was not taken.
				has_stroke = (type == RXT_LOGIC && arg[0].int32a);
			}
			else if (type == RXT_HANDLE) {
				if (!VAL_IS_HANDLE(arg[0], Handle_BLImage)) goto error;
				current_img = (BLImageCore*)arg[0].handle.hob->data;
				goto stroke_pattern_mode;
			}
			else if (type == RXT_IMAGE) {
				// NOTE: reset first - the previous pattern image, if any, is
				// still held here (the old code initialized it a second time).
				bl_image_reset(&img_pattern);
				r = bl_image_create_from_data(&img_pattern, arg[0].width, arg[0].height, BL_FORMAT_PRGB32,
					SERIES_DATA((REBSER*)arg[0].image), (intptr_t)arg[0].width * 4, BL_DATA_ACCESS_MODE_RO, NULL, NULL);
				if (r != BL_SUCCESS) {
					trace("failed to init pattern image!");
					goto error;
				}
				current_img = &img_pattern;
			stroke_pattern_mode:
				mode = b2d_extend_mode(cmds, &index);
				bl_pattern_init_as(&pattern, current_img, NULL, mode, NULL);
				// NOTE: this used to set the FILL style, so a pattern pen
				// silently replaced the fill and never stroked anything.
				bl_context_set_stroke_style(&ctx, &pattern);
				has_stroke = TRUE;
				bl_pattern_reset(&pattern);
			}
			else goto error;
			break;


		case W_BLEND2D_CMD_LINE:
			// The arguments are taken also when nothing is stroked.
			// NOTE: they used to be left in the block, where they were then
			// skipped as values which are not commands.
			{
				bl_path_reset(&path);
				RESOLVE_ARG(0)
				if (RXT_PAIR == type) {
					bl_path_move_to(&path, (double)arg[0].pair.x, (double)arg[0].pair.y);
					type = RL_GET_VALUE(cmds, index, &arg[0]);
					while (RXT_PAIR == type) {
						bl_path_line_to(&path, (double)arg[0].pair.x, (double)arg[0].pair.y);
						type = RL_GET_VALUE(cmds, ++index, &arg[0]);
					}
				}
				else if (RXT_BLOCK == type) {
					REBSER *blk = (REBSER*)arg[0].series;
					REBCNT  n   = arg[0].index;
					type = RL_GET_VALUE(blk, n, &arg[0]);
					if (RXT_PAIR != type) goto error;
					bl_path_move_to(&path, (double)arg[0].pair.x, (double)arg[0].pair.y);
					type = RL_GET_VALUE(blk, ++n, &arg[0]);
					while (RXT_PAIR == type) {
						bl_path_line_to(&path, (double)arg[0].pair.x, (double)arg[0].pair.y);
						type = RL_GET_VALUE(blk, ++n, &arg[0]);
					}
				}
				else if (RXT_VECTOR == type) {
					// a vector of 64bit decimal coordinates, followed by a
					// vector of 32bit integer point indexes (edges)
					REBDEC *points = NULL;
					REBINT *edges;
					REBINT  cnt_points, cnt_edges, prev = 0;
					REBSER *ser_edges;
					REBCNT  info, ind;

					cnt_points = (REBINT)b2d_vector_f64(&arg[0], &points);
					if (cnt_points < 2) goto error; // not even one point

					RESOLVE_ARG(0);
					if (RXT_VECTOR != type) goto error;
					ser_edges = (REBSER*)arg[0].vector.series;
					info      = arg[0].vector.info;
					ind       = arg[0].vector.index;
					if (RXI_VECTOR_FLOAT(info) || RXI_VECTOR_BITS(info) != 32 || !RXI_VECTOR_SIGNED(info)) goto error;
					// the position may be past the tail as well
					if (ind >= SERIES_TAIL(ser_edges)) goto error;
					edges     = (REBINT*)SERIES_DATA(ser_edges) + ind;
					cnt_edges = (REBINT)(SERIES_TAIL(ser_edges) - ind);

					for (i = 0; (REBINT)i + 1 < cnt_edges; i += 2) {
						REBINT p1 = edges[i]     * 2;
						REBINT p2 = edges[i + 1] * 2;
						if (p1 >= 0 && p1 + 1 < cnt_points && p2 >= 0 && p2 + 1 < cnt_points) {
							if (i == 0 || prev != p1) {
								bl_path_move_to(&path, points[p1], points[p1 + 1]);
								bl_path_line_to(&path, points[p2], points[p2 + 1]);
							}
							else {
								bl_path_line_to(&path, points[p1], points[p1 + 1]);
								bl_path_line_to(&path, points[p2], points[p2 + 1]);
							}
							prev = p2;
						}
					}
				}
				else goto error;
				if (has_stroke && stroke_width > 0) bl_context_stroke_path_d(&ctx, &origin, &path);
				bl_path_reset(&path);
			}
			break;


		case W_BLEND2D_CMD_LINE_WIDTH:

			// Only the width: it does not turn the pen on or off.
			// NOTE: 0 used to turn the pen off, and any other width on again.
			RESOLVE_NUMBER_ARG(0, 0)
			width = doubles[0];
			if (width < 0) goto error;
			stroke_width = width;
			if (width > 0) bl_context_set_stroke_width(&ctx, (float)width);
			break;


		case W_BLEND2D_CMD_LINE_JOIN:
			if (b2d_fetch_keyword(cmds, &index, kw_line_join, &kw)) {
				// `miter bevel` and `miter round`: what a miter beyond the
				// limit becomes; a plain miter is clipped at the limit
				if (kw == BL_STROKE_JOIN_MITER_CLIP) b2d_fetch_keyword(cmds, &index, kw_miter_fallback, &kw);
			}
			else {
				RESOLVE_INT_ARG(0);
				switch (arg[0].int64) {
				case 0:  kw = BL_STROKE_JOIN_MITER_CLIP; break;
				case 1:  kw = BL_STROKE_JOIN_BEVEL;      break;
				case 2:  kw = BL_STROKE_JOIN_ROUND;      break;
				default: goto error;
				}
			}
			bl_context_set_stroke_join(&ctx, (BLStrokeJoin)kw);
			break;


		case W_BLEND2D_CMD_LINE_PATTERN: {
			// Dashes for the subsequent stroking; none, off or an empty block
			// for a solid line again. The offset is 0 unless it is given.
			float dashes[MAX_DASHES];
			REBINT dash_count;
			REBDEC dash_offset = 0;

			type = RL_GET_VALUE_RESOLVED(cmds, index, &arg[0]);
			if (type == RXT_NONE || (type == RXT_LOGIC && !arg[0].int32a)) {
				index++;
				dash_count = 0;
			}
			else {
				dash_count = dash_array(cmds, &index, dashes);
				if (dash_count < 0) goto error;
				if (b2d_fetch_keyword(cmds, &index, kw_dash_offset, &kw)) {
					RESOLVE_NUMBER_ARG(0, 0)
					dash_offset = doubles[0];
					if (dash_offset != dash_offset || dash_offset > 1e30 || dash_offset < -1e30) goto error;
				}
			}
			// NOTE: not bl_context_reset_stroke_dash_array - in Blend2D dev it
			// does nothing while there is a dash array (`has_dash_array` is
			// inverted), so an empty array is set instead.
			bl_context_set_stroke_dash_array_data(&ctx, dashes, (size_t)dash_count);
			bl_context_set_stroke_dash_offset(&ctx, (float)dash_offset);
			break;
		}


		case W_BLEND2D_CMD_LINE_CAP:
			// NOTE: the caps used to be taken only as integers.
			if (!line_cap(cmds, &index, &kw)) goto error;
			cap = kw;
			// the optional cap of the end, when it is different
			if (line_cap(cmds, &index, &kw)) {
				bl_context_set_stroke_cap(&ctx, BL_STROKE_CAP_POSITION_START, (BLStrokeCap)cap);
				bl_context_set_stroke_cap(&ctx, BL_STROKE_CAP_POSITION_END,   (BLStrokeCap)kw);
			}
			else {
				bl_context_set_stroke_caps(&ctx, (BLStrokeCap)cap);
			}
			break;


		// Bezier splines from the start point: cubic segments (3 pairs:
		// control1 control2 end) or quadratic ones (2 pairs: control end);
		// with -by, each segment relative to its start (the previous end).
		// NOTE: only `cubic` used to be there.
		case W_BLEND2D_CMD_CUBIC:
		case W_BLEND2D_CMD_CUBIC_BY:
		case W_BLEND2D_CMD_QUAD:
		case W_BLEND2D_CMD_QUAD_BY:
			bl_path_reset(&path);
			RESOLVE_PAIR_ARG(0, 0) // start
			bl_path_move_to(&path, doubles[0], doubles[1]);
			pt.x = doubles[0];
			pt.y = doubles[1];
			if (cmd == W_BLEND2D_CMD_CUBIC || cmd == W_BLEND2D_CMD_CUBIC_BY) {
				while (FETCH_3_PAIRS(cmds, index, arg[1], arg[2], arg[3])) {
					if (cmd == W_BLEND2D_CMD_CUBIC) pt.x = pt.y = 0; // absolute
					bl_path_cubic_to(&path,
						pt.x + arg[1].pair.x, pt.y + arg[1].pair.y,
						pt.x + arg[2].pair.x, pt.y + arg[2].pair.y,
						pt.x + arg[3].pair.x, pt.y + arg[3].pair.y);
					bl_path_get_last_vertex(&path, &pt);
					index += 3;
				}
			}
			else {
				while (FETCH_2_PAIRS(cmds, index, arg[1], arg[2])) {
					if (cmd == W_BLEND2D_CMD_QUAD) pt.x = pt.y = 0; // absolute
					bl_path_quad_to(&path,
						pt.x + arg[1].pair.x, pt.y + arg[1].pair.y,
						pt.x + arg[2].pair.x, pt.y + arg[2].pair.y);
					bl_path_get_last_vertex(&path, &pt);
					index += 2;
				}
			}
			DRAW_GEOMETRY(ctx, BL_GEOMETRY_TYPE_PATH_D, &path)
			bl_path_reset(&path);
			break;


		case W_BLEND2D_CMD_POLYGON:
			// NOTE: the points used to be taken only as pairs.
			bl_path_reset(&path);
			if (!points_to_path(&path, cmds, &index)) goto error;
			bl_path_close(&path);
			DRAW_GEOMETRY(ctx, BL_GEOMETRY_TYPE_PATH_D, &path)
			bl_path_reset(&path);
			break;


		case W_BLEND2D_CMD_SPLINE:
			if (!b2d_spline_command(&path, cmds, &index)) goto error;
			DRAW_GEOMETRY(ctx, BL_GEOMETRY_TYPE_PATH_D, &path)
			bl_path_reset(&path);
			break;


		case W_BLEND2D_CMD_BOX:
		case W_BLEND2D_CMD_RECT:

			RESOLVE_PAIR_ARG(0, 0) // top-left
			RESOLVE_PAIR_ARG(1, 2) // box: the other corner, rect: the size
			// Blend2D's RECTD is x, y, w, h.
			// NOTE: `box` used to take a size, like `rect` does now.
			if (cmd == W_BLEND2D_CMD_BOX) {
				doubles[2] -= doubles[0];
				doubles[3] -= doubles[1];
			}
			// the corners may be given in any order
			if (doubles[2] < 0) { doubles[0] += doubles[2]; doubles[2] = -doubles[2]; }
			if (doubles[3] < 0) { doubles[1] += doubles[3]; doubles[3] = -doubles[3]; }
			RESOLVE_NUMBER_ARG_OPTIONAL(2, 4) // corner radius
			if (type) {
				mode = BL_GEOMETRY_TYPE_ROUND_RECT_D;
				doubles[5] = doubles[4];
				RESOLVE_NUMBER_ARG_OPTIONAL(3, 5) // vertical corner radius
			}
			else {
				mode = BL_GEOMETRY_TYPE_RECT_D;
			}
			DRAW_GEOMETRY(ctx, mode, doubles);
			break;


		case W_BLEND2D_CMD_CIRCLE:

			RESOLVE_PAIR_ARG(0, 0)   // center
			RESOLVE_NUMBER_ARG(1, 2) // radius or radius-x
			RESOLVE_NUMBER_ARG_OPTIONAL(2, 3)  // radius-y
			if (type) {
				DRAW_GEOMETRY(ctx, BL_GEOMETRY_TYPE_ELLIPSE_D, doubles);
			}
			else {
				DRAW_GEOMETRY(ctx, BL_GEOMETRY_TYPE_CIRCLE_D, doubles);
			}
			break;


		case W_BLEND2D_CMD_ELLIPSE:

			RESOLVE_PAIR_ARG(0, 0) // top-left
			RESOLVE_PAIR_ARG(1, 2) // size
			doubles[2] *= 0.5;
			doubles[3] *= 0.5;
			doubles[0] += doubles[2];
			doubles[1] += doubles[3];
			DRAW_GEOMETRY(ctx, BL_GEOMETRY_TYPE_ELLIPSE_D, doubles);
			break;


		case W_BLEND2D_CMD_POINT:

			RESOLVE_ARG(0); // center
			if (type == RXT_PAIR) {
				// one or more pairs are allowed...
				while (type == RXT_PAIR) {
					point[0] = arg[0].pair.x;
					point[1] = arg[0].pair.y;
					DRAW_GEOMETRY(ctx, BL_GEOMETRY_TYPE_ELLIPSE_D, point);
					RESOLVE_ARG(0);
				}
				index--; // the last resolved value is not a pair anymore
			}
			else if (type == RXT_VECTOR) {
				REBDEC *data;
				REBCNT  num = b2d_vector_f64(&arg[0], &data) >> 1; // 2 values per point
				// NOTE: the position used to be subtracted from the tail
				// unchecked, so a vector shortened after it was taken was read
				// past its end for about 2 billion points.
				if (num == 0) goto error; // not even one point

				while (num-- > 0) {
					point[0] = data[0];
					point[1] = data[1];
					data += 2;
					DRAW_GEOMETRY(ctx, BL_GEOMETRY_TYPE_ELLIPSE_D, point);
				}
			}
			else if (RXT_BLOCK == type) {
				REBSER *blk = (REBSER*)arg[0].series;
				REBCNT  ind = arg[0].index;
				type = RL_GET_VALUE(blk, ind, &arg[0]);
				if (RXT_PAIR != type) goto error;
				while (RXT_PAIR == type) {
					point[0] = (double)arg[0].pair.x;
					point[1] = (double)arg[0].pair.y;
					DRAW_GEOMETRY(ctx, BL_GEOMETRY_TYPE_ELLIPSE_D, point);
					type = RL_GET_VALUE(blk, ++ind, &arg[0]);
				}
			}
			else goto error;
			break;


		case W_BLEND2D_CMD_POINT_SIZE:
			// a diameter, or the width and height
			// NOTE: a pair used to be refused.
			RESOLVE_NUMBER_OR_PAIR_ARG(1, 0);
			point[2] = doubles[0] * 0.5;
			point[3] = doubles[1] * 0.5;
			break;


		case W_BLEND2D_CMD_TRIANGLE:
			RESOLVE_ARG(0);
			if (RXT_PAIR == type) {
				index--;
				while (FETCH_3_PAIRS(cmds, index, arg[0], arg[1], arg[2])) {
					doubles[0] = arg[0].pair.x;
					doubles[1] = arg[0].pair.y;
					doubles[2] = arg[1].pair.x;
					doubles[3] = arg[1].pair.y;
					doubles[4] = arg[2].pair.x;
					doubles[5] = arg[2].pair.y;
					DRAW_GEOMETRY(ctx, BL_GEOMETRY_TYPE_TRIANGLE_D, doubles);
					index += 3;
				}
			}
			else if (RXT_VECTOR == type) {
				REBDEC *data;
				REBCNT  num = b2d_vector_f64(&arg[0], &data) / 6; // 6 values per triangle (3 points)
				if (num == 0) goto error; // not even one triangle

				while (num-- > 0) {
					DRAW_GEOMETRY(ctx, BL_GEOMETRY_TYPE_TRIANGLE_D, data);
					data += 6;
				}
			}
			else if (RXT_BLOCK == type) {
				// NOTE: a block of triplets used to be refused.
				REBSER *blk = (REBSER*)arg[0].series;
				REBCNT  ind = arg[0].index;
				while (FETCH_3_PAIRS(blk, ind, arg[0], arg[1], arg[2])) {
					doubles[0] = arg[0].pair.x;
					doubles[1] = arg[0].pair.y;
					doubles[2] = arg[1].pair.x;
					doubles[3] = arg[1].pair.y;
					doubles[4] = arg[2].pair.x;
					doubles[5] = arg[2].pair.y;
					DRAW_GEOMETRY(ctx, BL_GEOMETRY_TYPE_TRIANGLE_D, doubles);
					ind += 3;
				}
			}
			else goto error;
			break;


		case W_BLEND2D_CMD_ARC:

			RESOLVE_PAIR_ARG(0, 0)    // center
			RESOLVE_PAIR_ARG(1, 2)    // radius
			RESOLVE_NUMBER_ARG(2, 4); // begin
			RESOLVE_NUMBER_ARG(3, 5); // sweep

			TO_RADIANS(doubles[4]);
			TO_RADIANS(doubles[5]);

			// arc, pie or chord?
			// Only a word which IS a type is consumed - any other word belongs
			// to what follows.
			type = b2d_fetch_keyword(cmds, &index, kw_arc, &kw) ? (REBCNT)kw : BL_GEOMETRY_TYPE_ARC_D;
			DRAW_GEOMETRY(ctx, type, doubles);
			break;


		case W_BLEND2D_CMD_IMAGE: {
			// image area (could be used for a texture atlas)
			BLImageData imgData;
			REBOOL scaledImage = FALSE;

			rectI.x = 0;
			rectI.y = 0;

			type = RL_GET_VALUE_RESOLVED(cmds, index++, &arg[0]);
			if (type == RXT_HANDLE) {
				if (!VAL_IS_HANDLE(arg[0], Handle_BLImage)) goto error;
				current_img = (BLImageCore*)arg[0].handle.hob->data;
			}
			else {
				r = b2d_init_image_from_arg(&img, &arg[0], type);
				if (r != BL_SUCCESS) { err = r; goto end_ctx; }
				current_img = &img;
			}

			bl_image_get_data(current_img, &imgData);
			rectI.w = imgData.size.w;
			rectI.h = imgData.size.h;

			RESOLVE_PAIR_ARG(1, 0) // top-left
			pt.x = doubles[0];
			pt.y = doubles[1];

			// size of the destination rectangle (optional): a pair is the
			// size itself, a percent scales the image's own size
			RESOLVE_ARG(2)
			if (type == RXT_PAIR) {
				scaledImage = TRUE;
				rect.w = arg[2].pair.x;
				rect.h = arg[2].pair.y;
			}
			else if (type == RXT_PERCENT) {
				scaledImage = TRUE;
				rect.w = rectI.w * arg[2].dec64;
				rect.h = rectI.h * arg[2].dec64;
			}
			else index--;
			rect.x = pt.x;
			rect.y = pt.y;
			debug_print("blitImage size: %i %i at: %f %f\n", rectI.w, rectI.h, pt.x, pt.y);
			if (scaledImage) {
				bl_context_blit_scaled_image_d(&ctx, &rect, current_img, &rectI);
			}
			else {
				bl_context_blit_image_d(&ctx, &pt, current_img, &rectI);
			}
			break;
		}


		case W_BLEND2D_CMD_FONT:
			// No font after a font which failed - not the one loaded before it.
			bl_font_reset(&font);
			has_font = FALSE;
			type = RL_GET_VALUE_RESOLVED(cmds, index++, &arg[0]);
			if (type == RXT_HANDLE) {
				if (!VAL_IS_HANDLE(arg[0], Handle_BLFontFace)) {
					trace("Invalid font handle type!");
					font_face_ext = NULL;
					goto error;
				}
				font_face_ext = (BLFontFaceCore*)arg[0].handle.hob->data;
				debug_print("Font handle: %p\n", (void*)font_face_ext);
				if (BL_SUCCESS != bl_font_create_from_face(&font, font_face_ext, (float)font_size)) goto error;
			}
			else if (type == RXT_BINARY) {
				// the font's data, from its position
				font_face_ext = NULL;
				bl_font_face_reset(&font_face);
				if (BL_SUCCESS != b2d_font_face_from_binary(&font_face, (REBSER*)arg[0].series, arg[0].index)) goto error;
				if (BL_SUCCESS != bl_font_create_from_face(&font, &font_face, (float)font_size)) goto error;
			}
			else if (type == RXT_FILE || type == RXT_STRING) {
				REBSER *file = b2d_file_arg(&arg[0], type);
				font_face_ext = NULL;
				if (file == NULL) goto error;
				bl_font_face_reset(&font_face);
				r = bl_font_face_create_from_file(&font_face, SERIES_TEXT(file), BL_FILE_READ_MMAP_ENABLED | BL_FILE_READ_MMAP_AVOID_SMALL);
				if (BL_SUCCESS != r) {
					debug_print("Failed to load font! (%s) %i\n", SERIES_TEXT(file), r);
					goto error;
				}
				if (BL_SUCCESS != bl_font_create_from_face(&font, &font_face, (float)font_size)) goto error;
			}
			else goto error;
			has_font = TRUE;
			break;


		case W_BLEND2D_CMD_TEXT: {
			REBSER *str;
			REBOOL  vectorial;
			const char     *utf8  = NULL;
			const uint16_t *utf16 = NULL;
			size_t  len;

			// `vectorial`: drawn like a shape (as in Rebol 2) - filled when the
			// fill is on, stroked when the pen is on
			vectorial = b2d_fetch_keyword(cmds, &index, kw_text, &kw);
			RESOLVE_PAIR_ARG(0, 0) // position
			pt.x = doubles[0];
			pt.y = doubles[1];

			// size (optional):
			sz = 0.0;
			RESOLVE_NUMBER_ARG_OPTIONAL(1, 3);
			if (type) {
				sz = doubles[3];
#ifdef TO_WINDOWS
				sz = (sz * 96.0) / 72.0;
#endif
			}
			if (sz != font_size && sz > 0.0) {
				font_size = sz;
				if (has_font) {
					bl_font_reset(&font);
					bl_font_create_from_face(&font, (font_face_ext == NULL ? &font_face : font_face_ext), (float)font_size);
				}
				debug_print("font_size: %f\n", font_size);
			}

			RESOLVE_STRING_ARG(3) // text
			if (!has_font) goto error; // no font loaded

			// From the string's position, not its head. The index counts the
			// units of the series: bytes of a UTF-8 one (see GET_UTF8_CHAR),
			// 16 bit chars of a wide one.
			// NOTE: the text used to be drawn from the head of its series.
			str = (REBSER*)arg[3].series;
			i   = arg[3].index;
			if (i >= SERIES_TAIL(str)) break; // nothing to draw
			len = SERIES_TAIL(str) - i;
			if (BYTE_SIZE(str)) utf8  = SERIES_TEXT(str) + i; // all Rebol strings are UTF-8 encoded now
			else                utf16 = (uint16_t*)SERIES_DATA(str) + i;

			// The plain text is filled with the current fill - also when the
			// filling is off - and never stroked.
			if (!vectorial || has_fill) {
				if (utf8) bl_context_fill_utf8_text_d (&ctx, &pt, &font, utf8,  len);
				else      bl_context_fill_utf16_text_d(&ctx, &pt, &font, utf16, len);
			}
			if (vectorial && has_stroke && stroke_width > 0) {
				if (utf8) bl_context_stroke_utf8_text_d (&ctx, &pt, &font, utf8,  len);
				else      bl_context_stroke_utf16_text_d(&ctx, &pt, &font, utf16, len);
			}
			break;
		}


		// The transforms work in the current coordinates (like in SVG, Canvas
		// or the AGG extension), so a block keeps its shape under any transform
		// set before it. NOTE: they used to be the POST_* ops - in device pixels.
		case W_BLEND2D_CMD_SCALE:
			RESOLVE_NUMBER_OR_PAIR_ARG(0, 0);
			SCOPE_OPEN
			bl_context_apply_transform_op(&ctx, BL_TRANSFORM_OP_SCALE, doubles);
			SCOPE_ENTER
			break;


		case W_BLEND2D_CMD_ROTATE:
			RESOLVE_NUMBER_ARG(0, 0);
			TO_RADIANS(doubles[0]);
			RESOLVE_PAIR_ARG_OPTIONAL(1, 1);
			mode = type ? BL_TRANSFORM_OP_ROTATE_PT : BL_TRANSFORM_OP_ROTATE;
			SCOPE_OPEN
			bl_context_apply_transform_op(&ctx, mode, doubles);
			SCOPE_ENTER
			break;


		case W_BLEND2D_CMD_TRANSLATE:
			RESOLVE_PAIR_ARG(0, 0);
			SCOPE_OPEN
			bl_context_apply_transform_op(&ctx, BL_TRANSFORM_OP_TRANSLATE, doubles);
			SCOPE_ENTER
			break;


		case W_BLEND2D_CMD_RESET_MATRIX:
			bl_context_apply_transform_op(&ctx, BL_TRANSFORM_OP_RESET, NULL);
			break;


		case W_BLEND2D_CMD_SKEW: {
			// the angles in degrees; a number is the x angle only
			REBOOL pivot;
			RESOLVE_NUMBER_OR_PAIR_ARG(0, 0);
			if (type != RXT_PAIR) doubles[1] = 0;
			TO_RADIANS(doubles[0]);
			TO_RADIANS(doubles[1]);
			RESOLVE_PAIR_ARG_OPTIONAL(1, 2); // pivot, in the current coordinates
			pivot = (type == RXT_PAIR);
			SCOPE_OPEN
			if (pivot) {
				// the pivot to the origin, skew, and back (each step is in the
				// current coordinates, so they are applied in reverse order)
				bl_context_apply_transform_op(&ctx, BL_TRANSFORM_OP_TRANSLATE, doubles + 2);
				bl_context_apply_transform_op(&ctx, BL_TRANSFORM_OP_SKEW, doubles);
				doubles[2] = -doubles[2];
				doubles[3] = -doubles[3];
				bl_context_apply_transform_op(&ctx, BL_TRANSFORM_OP_TRANSLATE, doubles + 2);
			}
			else {
				bl_context_apply_transform_op(&ctx, BL_TRANSFORM_OP_SKEW, doubles);
			}
			SCOPE_ENTER
			break;
		}


		case W_BLEND2D_CMD_TRANSFORM: {
			// [center] angle scale-x scale-y offset: moves the center to the
			// origin, scales, rotates, and moves it back plus the offset
			REBDEC c[2] = { 0, 0 }, v[2];
			RESOLVE_ARG(0)
			if (type == RXT_PAIR) {
				c[0] = arg[0].pair.x;
				c[1] = arg[0].pair.y;
			}
			else index--;
			RESOLVE_NUMBER_ARG(1, 0) // angle in degrees
			TO_RADIANS(doubles[0]);
			RESOLVE_NUMBER_ARG(2, 1) // scale-x
			RESOLVE_NUMBER_ARG(3, 2) // scale-y
			RESOLVE_PAIR_ARG(4, 3)   // offset (doubles 3 and 4)
			SCOPE_OPEN
			v[0] = doubles[3] + c[0];
			v[1] = doubles[4] + c[1];
			bl_context_apply_transform_op(&ctx, BL_TRANSFORM_OP_TRANSLATE, v);
			bl_context_apply_transform_op(&ctx, BL_TRANSFORM_OP_ROTATE, doubles);
			bl_context_apply_transform_op(&ctx, BL_TRANSFORM_OP_SCALE, doubles + 1);
			v[0] = -c[0];
			v[1] = -c[1];
			bl_context_apply_transform_op(&ctx, BL_TRANSFORM_OP_TRANSLATE, v);
			SCOPE_ENTER
			break;
		}


		case W_BLEND2D_CMD_MATRIX: {
			// [sx shy shx sy tx ty] - Blend2D's BLMatrix2D order
			REBDEC m[6], *data;
			RESOLVE_ARG(0)
			if (type == RXT_VECTOR) {
				if (b2d_vector_f64(&arg[0], &data) < 6) goto error;
				memcpy(m, data, sizeof(m));
			}
			else if (type == RXT_BLOCK) {
				for (i = 0; i < 6; i++) {
					if (!number_at((REBSER*)arg[0].series, arg[0].index + i, m + i)) goto error;
				}
			}
			else goto error;
			bl_context_apply_transform_op(&ctx, BL_TRANSFORM_OP_ASSIGN, m);
			break;
		}


		case W_BLEND2D_CMD_INVERT_MATRIX: {
			BLMatrix2D m;
			bl_context_get_user_transform(&ctx, &m);
			if (BL_SUCCESS != bl_matrix2d_invert(&m, &m)) goto error; // not invertible
			bl_context_apply_transform_op(&ctx, BL_TRANSFORM_OP_ASSIGN, &m);
			break;
		}


		case W_BLEND2D_CMD_ALPHA:
			RESOLVE_NUMBER_ARG(0, 0);
			bl_context_set_global_alpha(&ctx, doubles[0]);
			break;


		case W_BLEND2D_CMD_BLEND:
		case W_BLEND2D_CMD_COMPOSITE:
			if (b2d_fetch_keyword(cmds, &index, kw_blend, &kw)) {
				bl_context_set_comp_op(&ctx, (BLCompOp)kw);
				break;
			}
			RESOLVE_ARG(0)
			if (type == RXT_INTEGER && arg[0].int64 >= 0 && arg[0].int64 <= BL_COMP_OP_MAX_VALUE) {
				bl_context_set_comp_op(&ctx, (BLCompOp)arg[0].int64);
			}
			else if (RXT_NONE == type || (RXT_LOGIC == type && !arg[0].int32a)) { // blend none or blend off
				bl_context_set_comp_op(&ctx, BL_COMP_OP_SRC_OVER);
			}
			else goto error;
			break;


		case W_BLEND2D_CMD_PUSH:
			// The block is drawn in an isolated state: whatever it sets is
			// restored when it ends.
			RESOLVE_ARG(0)
			if (type != RXT_BLOCK) goto error;
			if (depth >= MAX_BLOCK_DEPTH) goto error;
			if (BL_SUCCESS != bl_context_save(&ctx, NULL)) goto error;
			SAVE_NESTED(TRUE)
			depth++;
			cmds  = (REBSER*)arg[0].series;
			index = arg[0].index;
			break;


		case W_BLEND2D_CMD_CLEAR_CLIP:
			// The pixels of the clip area are replaced with the color (or made
			// transparent) - nothing is blended, and the matrix, alpha, blend
			// mode and fill are not used (nor changed).
			type = RL_GET_VALUE_RESOLVED(cmds, index, &arg[0]);
			if (type == RXT_TUPLE) index++;
			bl_context_save(&ctx, NULL);
			bl_context_set_comp_op(&ctx, BL_COMP_OP_SRC_COPY);
			bl_context_set_global_alpha(&ctx, 1.0);
			bl_context_set_fill_style_rgba32(&ctx, type == RXT_TUPLE ? TUPLE_TO_COLOR(arg[0]) : 0x00000000u);
			bl_context_fill_all(&ctx);
			bl_context_restore(&ctx, NULL);
			break;


		case W_BLEND2D_CMD_FILL_ALL:
			bl_context_fill_all(&ctx);
			break;


		case W_BLEND2D_CMD_CLEAR_ALL:
			bl_context_clear_all(&ctx);
			break;


		case W_BLEND2D_CMD_CLEAR:
			RESOLVE_PAIR_ARG(0, 0);
			RESOLVE_PAIR_ARG(1, 2);
			rect.x = doubles[0];
			rect.y = doubles[1];
			rect.w = doubles[2] - doubles[0];
			rect.h = doubles[3] - doubles[1];
			bl_context_clear_rect_d(&ctx, &rect);
			break;


		case W_BLEND2D_CMD_CLIP:
			type = RL_GET_VALUE_RESOLVED(cmds, index, &arg[0]);
			if (RXT_NONE == type || (RXT_LOGIC == type && !arg[0].int32a)) {
				bl_context_restore_clipping(&ctx);
				index++;
			}
			else {
				RESOLVE_PAIR_ARG(0, 0);
				RESOLVE_PAIR_ARG(1, 2);
				rect.x = doubles[0];
				rect.y = doubles[1];
				rect.w = doubles[2] - doubles[0];
				rect.h = doubles[3] - doubles[1];
				SCOPE_OPEN
				bl_context_clip_to_rect_d(&ctx, &rect);
				SCOPE_ENTER
			}
			break;


		case W_BLEND2D_CMD_SHAPE:
			type = RL_GET_VALUE_RESOLVED(cmds, index++, &arg[0]);
			if (type == RXT_HANDLE) {
				if (!VAL_IS_HANDLE(arg[0], Handle_BLPath)) goto error;
				DRAW_GEOMETRY(ctx, BL_GEOMETRY_TYPE_PATH_D, (BLPathCore*)arg[0].handle.hob->data);
			}
			else if (type == RXT_BLOCK) {
				if (!b2d_init_path_from_block(&path, (REBSER*)arg[0].series, arg[0].index, "shape")) {
					stopped = TRUE; // the message is the shape's
					goto end_ctx;
				}
				DRAW_GEOMETRY(ctx, BL_GEOMETRY_TYPE_PATH_D, &path);
				bl_path_reset(&path);
			}
			else goto error;
			break;


		default:
			debug_print("unknown command.. index: %u\n", index);
			cmd = 0; // a word of the other dialect
			goto error;
		} // switch end
		continue;

	error:
		// A bad command does not stop the evaluation; the remaining commands
		// may still be processed - unless the log level says to stop.
		debug_print("CMD error at index... %u\n", cmd_pos);
		if (b2d_report_error("draw", cmds, cmd_pos, index, cmd != 0)) {
			stopped = TRUE;
			goto end_ctx;
		}
		index = cmd_pos;
		// find the next valid command name
		while (index < SERIES_TAIL(cmds)) {
			if (fetch_word(cmds, index++, Blend2d_cmd_words, &cmd)) {
				goto process_cmd;
			}
		}
	} // while end

end_ctx:
	trace("Cleaning...");
	bl_context_end(&ctx);
	bl_context_reset(&ctx);
	bl_image_reset(&img_target);
	bl_image_reset(&img_pattern);
	bl_image_reset(&img);
	bl_font_reset(&font);
	bl_font_face_reset(&font_face);
	bl_path_reset(&path);

	if (stopped) RETURN_ERROR(b2d_error);
	if (err == BL_SUCCESS) return RXR_VALUE;

	debug_print("error: %u\n", err);
	RETURN_ERROR(ERR_DRAW);
}