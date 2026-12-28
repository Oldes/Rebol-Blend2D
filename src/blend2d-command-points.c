//   ____  __   __        ______        __
//  / __ \/ /__/ /__ ___ /_  __/__ ____/ /
// / /_/ / / _  / -_|_-<_ / / / -_) __/ _ \
// \____/_/\_,_/\__/___(@)_/  \__/\__/_// /
//  ~~~ oldes.huhuman at gmail.com ~~~ /_/
//
// Project: Rebol/Blend2D extension
// SPDX-License-Identifier: Apache-2.0
// =============================================================================
// Reading a path back: `points-of`, `shape-of`, `point-at` and `sample`, and
// the `length` of the BLPath handle.
//
// The geometry itself - the walk over the command array, the segment
// evaluation and the arc length - is in blend2d-path-geometry.c, which knows
// nothing about Rebol. Here it is only wrapped:
//
//     points-of  the vertices as they are stored, as an #(f64!) of x y
//     shape-of   the path dialect which rebuilds the path
//     point-at   one position and heading, at a distance or a fraction
//     sample     `count` of them, evenly spaced by arc length
//
// Nothing is cached: `p/length` and every `point-at` walk the path again. A
// walk is a few dozen floating point operations per segment, so a path of a
// hundred segments costs microseconds - and a cache would have to be
// invalidated, which a handle whose data are a bare BLPathCore cannot do.
//

#include "gen-blend2d.h"
#include "blend2d-command.h"
#include "blend2d-path-geometry.h"

static const REBYTE *ERR_NOT_PATH   = (const REBYTE*)"Not a Blend2D path handle!";
static const REBYTE *ERR_EMPTY_PATH = (const REBYTE*)"The path has no points!";
static const REBYTE *ERR_NO_MEMORY  = (const REBYTE*)"Not enough memory for the result!";
static const REBYTE *ERR_BAD_COUNT  = (const REBYTE*)"The number of samples must be positive!";
static const REBYTE *ERR_BAD_VECTOR = (const REBYTE*)"The target of /into must be an #(f64!) vector!";
static const REBYTE *ERR_BAD_AT     = (const REBYTE*)"`at` must be a number (user units) or a percent (a fraction of the length)!";

// Holds the message of an error which names a number (see `sample /into`).
// Read by the interpreter before this command returns, like b2d_error.
static char b2d_points_error[128];


// The BLPath a command argument holds, or NULL when it is not one (a handle
// of another type, or one which was released).
static BLPathCore* b2d_path_arg(RXIFRM *frm, int n) {
	REBHOB *hob;
	if (RXA_TYPE(frm, n) != RXT_HANDLE) return NULL;
	hob = RXA_HANDLE_CONTEXT(frm, n);
	if (hob == NULL || hob->sym != Handle_BLPath || !IS_USED_HOB(hob)) return NULL;
	return (BLPathCore*)HOB_DATA(hob);
}

// The total length of a path - also what the handle's `length` reports.
double b2d_path_total_length(BLPathCore *path) {
	B2D_PATH_INFO info;
	b2d_path_measure(path, &info);
	return info.length;
}


//== points-of ================================================================

COMMAND cmd_blend2d_points_of(RXIFRM *frm, void *ctx) {
	BLPathCore *path = b2d_path_arg(frm, 1);
	REBCNT  count;
	REBDEC *out;

	if (path == NULL) RETURN_ERROR(ERR_NOT_PATH);

	if (RXA_REF(frm, 2)) {
		// /keys - only the points which lie ON the curve: the end of each
		// segment, and the start of each figure. A close adds none, because
		// the point it returns to is the figure's `move`.
		B2D_PATH_CMDS it;
		BLPoint v[3];
		uint32_t cmd, n;

		count = 0;
		b2d_path_cmds_init(&it, path);
		while ((cmd = b2d_path_cmds_next(&it, NULL, NULL)) != 0) {
			if (b2d_path_cmd_vertices(cmd) > 0) count++;
		}
		if (!RL_MAKE_VECTOR(&RXA_ARG(frm, 1), VTSF64, (REBINT)(count * 2), 1))
			RETURN_ERROR(ERR_NO_MEMORY);
		out = (REBDEC*)SERIES_DATA((REBSER*)RXA_ARG(frm, 1).vector.series);

		b2d_path_cmds_init(&it, path);
		while ((cmd = b2d_path_cmds_next(&it, v, NULL)) != 0) {
			n = b2d_path_cmd_vertices(cmd);
			if (n == 0) continue;     // close
			*out++ = v[n - 1].x;      // the last vertex of a command is its end
			*out++ = v[n - 1].y;
		}
	}
	else {
		// every vertex, control points included - the stored array as it is
		const BLPoint *v = bl_path_get_vertex_data(path);
		REBCNT i;

		count = (REBCNT)bl_path_get_vertex_count(path);
		if (!RL_MAKE_VECTOR(&RXA_ARG(frm, 1), VTSF64, (REBINT)(count * 2), 1))
			RETURN_ERROR(ERR_NO_MEMORY);
		out = (REBDEC*)SERIES_DATA((REBSER*)RXA_ARG(frm, 1).vector.series);

		for (i = 0; i < count; i++) {
			*out++ = v[i].x;
			*out++ = v[i].y;
		}
	}

	RXA_TYPE(frm, 1) = RXT_VECTOR;
	return RXR_VALUE;
}


//== shape-of =================================================================

// Writes the path dialect of `path` into `blk`, or only counts the values it
// needs when `blk` is NULL. Consecutive segments of one kind share their
// command word - which is how the dialect reads them back - while `move` and
// `close` always get their own.
static REBCNT b2d_shape_of(BLPathCore *path, REBSER *blk) {
	B2D_PATH_CMDS it;
	BLPoint  v[3];
	double   w;
	uint32_t cmd, prev = 0, n, i;
	REBCNT   len = 0;
	RXIARG   val;

	memset(&val, 0, sizeof(val));

#define EMIT(type, setup) do { \
		if (blk) { setup; RL_SET_VALUE(blk, len, val, (type)); } \
		len++; \
	} while (0)
#define EMIT_WORD(w_) EMIT(RXT_WORD,    val.int32a = (i32)Blend2d_cmd_words[(w_)])
#define EMIT_PAIR(p)  EMIT(RXT_PAIR,    val.pair.x = (float)(p).x; val.pair.y = (float)(p).y)
#define EMIT_DEC(d)   EMIT(RXT_DECIMAL, val.dec64  = (d))

	b2d_path_cmds_init(&it, path);
	while ((cmd = b2d_path_cmds_next(&it, v, &w)) != 0) {
		if (cmd != prev || cmd == BL_PATH_CMD_MOVE || cmd == BL_PATH_CMD_CLOSE) {
			switch (cmd) {
			case BL_PATH_CMD_MOVE:  EMIT_WORD(W_BLEND2D_CMD_MOVE);   break;
			case BL_PATH_CMD_LINE:  EMIT_WORD(W_BLEND2D_CMD_LINE);   break;
			case BL_PATH_CMD_QUAD:  EMIT_WORD(W_BLEND2D_CMD_QCURVE); break;
			case BL_PATH_CMD_CONIC: EMIT_WORD(W_BLEND2D_CMD_CONIC);  break;
			case BL_PATH_CMD_CUBIC: EMIT_WORD(W_BLEND2D_CMD_CURVE);  break;
			case BL_PATH_CMD_CLOSE: EMIT_WORD(W_BLEND2D_CMD_CLOSE);  break;
			default: continue; // a command this build does not know
			}
			prev = cmd;
		}
		n = b2d_path_cmd_vertices(cmd);
		for (i = 0; i < n; i++) EMIT_PAIR(v[i]);
		// a conic's weight belongs to the segment, after its points
		if (cmd == BL_PATH_CMD_CONIC) EMIT_DEC(w);
	}
	return len;

#undef EMIT_DEC
#undef EMIT_PAIR
#undef EMIT_WORD
#undef EMIT
}

COMMAND cmd_blend2d_shape_of(RXIFRM *frm, void *ctx) {
	BLPathCore *path = b2d_path_arg(frm, 1);
	REBSER *blk;
	REBCNT  len;

	if (path == NULL) RETURN_ERROR(ERR_NOT_PATH);

	// Counted first, so the block is made at its final size: nothing refers
	// to it until it is returned, and a reallocation while filling it would
	// be a collection waiting to happen.
	len = b2d_shape_of(path, NULL);
	blk = (REBSER*)RL_MAKE_BLOCK(len);
	if (blk == NULL) RETURN_ERROR(ERR_NO_MEMORY);
	b2d_shape_of(path, blk);

	RXA_SERIES(frm, 1) = blk;
	RXA_INDEX(frm, 1)  = 0;
	RXA_TYPE(frm, 1)   = RXT_BLOCK;
	return RXR_VALUE;
}


//== point-at =================================================================

COMMAND cmd_blend2d_point_at(RXIFRM *frm, void *ctx) {
	BLPathCore *path = b2d_path_arg(frm, 1);
	B2D_PATH_INFO info;
	BLPoint pos;
	double  at, degrees;
	int     fraction;
	REBSER *blk;
	RXIARG  val;

	if (path == NULL) RETURN_ERROR(ERR_NOT_PATH);

	// A percent is a fraction of the length, a plain number a distance in
	// user units. (A percent is a decimal which only knows how to mold
	// itself, so the value is read the same way.)
	switch (RXA_TYPE(frm, 2)) {
	case RXT_INTEGER: at = (double)RXA_INT64(frm, 2); fraction = 0; break;
	case RXT_DECIMAL: at = RXA_DEC64(frm, 2);         fraction = 0; break;
	case RXT_PERCENT: at = RXA_DEC64(frm, 2);         fraction = 1; break;
	default:
		RETURN_ERROR(ERR_BAD_AT);
	}

	b2d_path_measure(path, &info);
	if (!b2d_path_point_at(path, &info, at, fraction, &pos, &degrees))
		RETURN_ERROR(ERR_EMPTY_PATH);

	blk = (REBSER*)RL_MAKE_BLOCK(2);
	if (blk == NULL) RETURN_ERROR(ERR_NO_MEMORY);

	memset(&val, 0, sizeof(val));
	val.pair.x = (float)pos.x;
	val.pair.y = (float)pos.y;
	RL_SET_VALUE(blk, 0, val, RXT_PAIR);
	val.dec64 = degrees;
	RL_SET_VALUE(blk, 1, val, RXT_DECIMAL);

	RXA_SERIES(frm, 1) = blk;
	RXA_INDEX(frm, 1)  = 0;
	RXA_TYPE(frm, 1)   = RXT_BLOCK;
	return RXR_VALUE;
}


//== sample ===================================================================

COMMAND cmd_blend2d_sample(RXIFRM *frm, void *ctx) {
	BLPathCore *path = b2d_path_arg(frm, 1);
	B2D_PATH_INFO info;
	REBI64  count = RXA_INT64(frm, 2);
	REBDEC *out;
	REBCNT  values;

	if (path == NULL) RETURN_ERROR(ERR_NOT_PATH);
	if (count <= 0 || count > 0x1000000) RETURN_ERROR(ERR_BAD_COUNT);
	values = (REBCNT)count * 3;

	b2d_path_measure(path, &info);
	if (!info.has_vertex) RETURN_ERROR(ERR_EMPTY_PATH);

	if (RXA_REF(frm, 3)) {
		// /into - filled from the vector's own index, and handed back as it
		// was given, so a loop may prepare one vector and refill it.
		REBSER *ser   = (REBSER*)RXA_VECTOR_SERIES(frm, 4);
		REBCNT  idx   = RXA_VECTOR_INDEX(frm, 4);
		REBCNT  vinfo = RXA_VECTOR_INFO(frm, 4);
		REBCNT  room;

		if (ser == NULL || !RXI_VECTOR_FLOAT(vinfo) || RXI_VECTOR_BITS(vinfo) != 64)
			RETURN_ERROR(ERR_BAD_VECTOR);

		room = (idx < SERIES_TAIL(ser)) ? SERIES_TAIL(ser) - idx : 0;
		if (room < values) {
			// /into is the deliberate form, so a target which cannot hold the
			// samples is a mistake worth naming rather than a silent short fill.
			snprintf(b2d_points_error, sizeof(b2d_points_error),
				"%u samples need %u values in the target, which has room for %u!",
				(unsigned)count, (unsigned)values, (unsigned)room);
			RETURN_ERROR((const REBYTE*)b2d_points_error);
		}
		out = (REBDEC*)SERIES_DATA(ser) + idx;
		b2d_path_sample(path, &info, (uint32_t)count, out);

		RXA_ARG(frm, 1)  = RXA_ARG(frm, 4);
		RXA_TYPE(frm, 1) = RXT_VECTOR;
		return RXR_VALUE;
	}

	if (!RL_MAKE_VECTOR(&RXA_ARG(frm, 1), VTSF64, (REBINT)values, 1))
		RETURN_ERROR(ERR_NO_MEMORY);
	out = (REBDEC*)SERIES_DATA((REBSER*)RXA_ARG(frm, 1).vector.series);
	b2d_path_sample(path, &info, (uint32_t)count, out);

	RXA_TYPE(frm, 1) = RXT_VECTOR;
	return RXR_VALUE;
}
