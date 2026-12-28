//   ____  __   __        ______        __
//  / __ \/ /__/ /__ ___ /_  __/__ ____/ /
// / /_/ / / _  / -_|_-<_ / / / -_) __/ _ \
// \____/_/\_,_/\__/___(@)_/  \__/\__/_// /
//  ~~~ oldes.huhuman at gmail.com ~~~ /_/
//
// Project: Rebol/Blend2D extension
// SPDX-License-Identifier: Apache-2.0
// =============================================================================
// The `path` command, the path dialect and the BLPath handle.
//

#include "gen-blend2d.h"
#include "blend2d-command.h"
#include "blend2d-spline.h"

REBOOL b2d_spline_command(BLPathCore *path, REBSER *cmds, REBCNT *index_io);

static const REBYTE *ERR_NO_HANDLE = (const REBYTE*)"Blend2D failed to make a path handle!";

// A number at `index` (integer!, decimal! or percent!), resolved - used by
// `conic` for its weight. The same helper is a static of
// blend2d-command-draw.c; if a third dialect source needs it, it should move
// to blend2d-command.c instead of being copied again.
static REBOOL number_at(REBSER *ser, REBCNT index, REBDEC *num) {
	RXIARG a;
	REBCNT type = RL_GET_VALUE_RESOLVED(ser, index, &a);
	if (type == RXT_DECIMAL || type == RXT_PERCENT) { *num = a.dec64; return TRUE; }
	if (type == RXT_INTEGER) { *num = (REBDEC)a.int64; return TRUE; }
	return FALSE;
}

// The optional flags of `arc` (see b2d_fetch_keyword)
static const B2D_KEYWORD kw_arc_flag[] = {
	{W_BLEND2D_ARG_SWEEP, 1},
	{W_BLEND2D_ARG_LARGE, 2},
	{0, 0}
};


// The point the -by commands are relative to (see below); 0x0 for the
// absolute ones. bl_path_get_last_vertex gives 0x0 when there is none.
#define CURRENT_POINT(relative) \
	if (relative) bl_path_get_last_vertex(path, &pos); \
	else pos.x = pos.y = 0;

// Evaluates the path dialect of `cmds` (starting at `index`) into `path`.
// A bad command is skipped and the evaluation resumes at the next word which
// names one - unless the log level says to stop, then FALSE is returned.
REBOOL b2d_init_path_from_block(BLPathCore *path, REBSER *cmds, REBCNT index, const char *dialect) {
	REBCNT cmd = 0, type, cmd_pos = 0;
	REBOOL sweepFlag, largeFlag, rel;
	REBINT kw, flags;
	BLPoint pos;
	REBDEC doubles[DOUBLE_BUFFER_SIZE];
	RXIARG arg[ARG_BUFFER_SIZE];

	while (index < SERIES_TAIL(cmds)) {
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
		if (b2d_log_level >= B2D_LOG_DEBUG) b2d_trace_command(dialect, cmds, cmd_pos - 1);
		debug_print("path cmd index: %u cmd: %u\n", index, cmd);
		switch (cmd) {

		// The -by commands are relative to the current point - the end of the
		// previous segment, or the start of the subpath after `close`, or 0x0
		// in an empty path. A segment's control points are relative to the
		// same point as its end.
		case W_BLEND2D_CMD_MOVE:
		case W_BLEND2D_CMD_MOVE_BY:
			RESOLVE_PAIR_ARG(0, 0);
			CURRENT_POINT(cmd == W_BLEND2D_CMD_MOVE_BY);
			bl_path_move_to(path, pos.x + doubles[0], pos.y + doubles[1]);
			break;

		case W_BLEND2D_CMD_LINE:
		case W_BLEND2D_CMD_LINE_BY:
			rel = (cmd == W_BLEND2D_CMD_LINE_BY);
			RESOLVE_PAIR_ARG(0, 0);
			CURRENT_POINT(rel);
			bl_path_line_to(path, pos.x + doubles[0], pos.y + doubles[1]);
			while (RXT_PAIR == RL_GET_VALUE(cmds, index, &arg[0])) {
				index++;
				CURRENT_POINT(rel);
				bl_path_line_to(path, pos.x + ARG_X(0), pos.y + ARG_Y(0));
			}
			break;

		case W_BLEND2D_CMD_ARC:
		case W_BLEND2D_CMD_ARC_BY:
			RESOLVE_PAIR_ARG(0, 3);   // arc's end point
			RESOLVE_NUMBER_ARG(1, 0); // radius of the circle along x axis
			RESOLVE_NUMBER_ARG(2, 1); // radius of the circle along y axis
			RESOLVE_NUMBER_ARG(3, 2); // rotation angle of the underlying ellipse in degrees

			TO_RADIANS(doubles[2]);
			// the optional flags, in any order
			flags = 0;
			while (b2d_fetch_keyword(cmds, &index, kw_arc_flag, &kw)) flags |= kw;
			sweepFlag = (flags & 1) != 0;
			largeFlag = (flags & 2) != 0;

			CURRENT_POINT(cmd == W_BLEND2D_CMD_ARC_BY);
			bl_path_elliptic_arc_to(path, doubles[0], doubles[1], doubles[2], largeFlag, sweepFlag, pos.x + doubles[3], pos.y + doubles[4]);
			break;

		case W_BLEND2D_CMD_CURVE:
		case W_BLEND2D_CMD_CURVE_BY:
			// A cubic Bezier curve is defined by a start point, an end point
			// and two control points.
			rel = (cmd == W_BLEND2D_CMD_CURVE_BY);
			while (
				RXT_PAIR == RL_GET_VALUE(cmds, index,     &arg[0]) &&
				RXT_PAIR == RL_GET_VALUE(cmds, index + 1, &arg[1]) &&
				RXT_PAIR == RL_GET_VALUE(cmds, index + 2, &arg[2])
			) {
				index += 3;
				CURRENT_POINT(rel);
				bl_path_cubic_to(path,
					pos.x + ARG_X(0), pos.y + ARG_Y(0),
					pos.x + ARG_X(1), pos.y + ARG_Y(1),
					pos.x + ARG_X(2), pos.y + ARG_Y(2));
			}
			break;

		case W_BLEND2D_CMD_SPLINE:
			// continues from the current vertex when the path has one
			if (!b2d_spline_command(path, cmds, &index)) goto error;
			break;

		case W_BLEND2D_CMD_CURV:
		case W_BLEND2D_CMD_CURV_BY:
			rel = (cmd == W_BLEND2D_CMD_CURV_BY);
			while (
				RXT_PAIR == RL_GET_VALUE(cmds, index,     &arg[0]) &&
				RXT_PAIR == RL_GET_VALUE(cmds, index + 1, &arg[1])
			) {
				index += 2;
				CURRENT_POINT(rel);
				bl_path_smooth_cubic_to(path,
					pos.x + ARG_X(0), pos.y + ARG_Y(0),
					pos.x + ARG_X(1), pos.y + ARG_Y(1));
			}
			break;

		case W_BLEND2D_CMD_QCURVE:
		case W_BLEND2D_CMD_QCURVE_BY:
			// A quadratic Bezier curve is defined by a start point, an end
			// point and one control point.
			rel = (cmd == W_BLEND2D_CMD_QCURVE_BY);
			while (
				RXT_PAIR == RL_GET_VALUE(cmds, index,     &arg[0]) &&
				RXT_PAIR == RL_GET_VALUE(cmds, index + 1, &arg[1])
			) {
				index += 2;
				CURRENT_POINT(rel);
				bl_path_quad_to(path,
					pos.x + ARG_X(0), pos.y + ARG_Y(0),
					pos.x + ARG_X(1), pos.y + ARG_Y(1));
			}
			break;

		case W_BLEND2D_CMD_CONIC:
		case W_BLEND2D_CMD_CONIC_BY:
			// A conic is a quadratic whose middle point carries a weight - a
			// rational quadratic, and Blend2D's own primitive for arcs since
			// the `dev` branch: a weight of 1 is exactly `qcurve`, below 1
			// pulls the curve towards the chord and above 1 towards the
			// control point, and cos(angle / 2) draws a true circular arc of
			// that angle. It is also what `shape-of` emits, so a path which
			// holds conics round-trips through this dialect.
			rel = (cmd == W_BLEND2D_CMD_CONIC_BY);
			while (
				RXT_PAIR == RL_GET_VALUE(cmds, index,     &arg[0]) &&
				RXT_PAIR == RL_GET_VALUE(cmds, index + 1, &arg[1]) &&
				number_at(cmds, index + 2, &doubles[0])
			) {
				index += 3;
				CURRENT_POINT(rel);
				bl_path_conic_to(path,
					pos.x + ARG_X(0), pos.y + ARG_Y(0),
					pos.x + ARG_X(1), pos.y + ARG_Y(1),
					doubles[0]);
			}
			break;

		case W_BLEND2D_CMD_QCURV:
		case W_BLEND2D_CMD_QCURV_BY:
			rel = (cmd == W_BLEND2D_CMD_QCURV_BY);
			while (RXT_PAIR == RL_GET_VALUE(cmds, index, &arg[0])) {
				index += 1;
				CURRENT_POINT(rel);
				bl_path_smooth_quad_to(path, pos.x + ARG_X(0), pos.y + ARG_Y(0));
			}
			break;

		case W_BLEND2D_CMD_HLINE:
		case W_BLEND2D_CMD_HLINE_BY:
			RESOLVE_NUMBER_ARG(0, 0);
			bl_path_get_last_vertex(path, &pos);
			if (cmd == W_BLEND2D_CMD_HLINE_BY) doubles[0] += pos.x;
			bl_path_line_to(path, doubles[0], pos.y);
			break;

		case W_BLEND2D_CMD_VLINE:
		case W_BLEND2D_CMD_VLINE_BY:
			RESOLVE_NUMBER_ARG(0, 0);
			bl_path_get_last_vertex(path, &pos);
			if (cmd == W_BLEND2D_CMD_VLINE_BY) doubles[0] += pos.y;
			bl_path_line_to(path, pos.x, doubles[0]);
			break;

		case W_BLEND2D_CMD_CLOSE:
			bl_path_close(path);
			break;

		default:
			debug_print("unknown path command.. index: %u\n", index);
			cmd = 0; // a word of the other dialect
			goto error;
		} // switch end
		continue;

	error:
		// A bad command does not stop the evaluation; the remaining ones may
		// still be processed.
		debug_print("path command error at index... %u\n", cmd_pos);
		if (b2d_report_error(dialect, cmds, cmd_pos, index, cmd != 0)) return FALSE;
		index = cmd_pos;
		while (index < SERIES_TAIL(cmds)) {
			if (fetch_word(cmds, index++, Blend2d_cmd_words, &cmd)) {
				goto process_cmd;
			}
		}
		return TRUE;
	} // while end
	return TRUE;
}


COMMAND cmd_blend2d_path(RXIFRM *frm, void *ctx) {
	BLPathCore *path;
	REBHOB *hob = RL_MAKE_HANDLE_CONTEXT(Handle_BLPath);

	if (hob == NULL) RETURN_ERROR(ERR_NO_HANDLE);

	path = (BLPathCore*)hob->data;
	debug_print("New path handle: %u data: %p\n", hob->sym, (void*)hob->data);
	bl_path_init(path);

	if (!b2d_init_path_from_block(path, RXA_SERIES(frm, 1), RXA_INDEX(frm, 1), "path")) {
		// the handle is not referenced, so the GC releases it
		RETURN_ERROR(b2d_error);
	}

	RETURN_HANDLE(hob);
}


//== handle callbacks =========================================================

int BLPath_free(void *data) {
	debug_print("releasing path: %p\n", data);
	if (data) bl_path_destroy((BLPathCore*)data);
	return 0;
}

int BLPath_get_path(REBHOB *hob, REBCNT word, REBCNT *type, RXIARG *arg) {
	BLPathCore *path = (BLPathCore*)hob->data;

	switch (RL_FIND_WORD(Blend2d_arg_words, word)) {
	case W_BLEND2D_ARG_SIZE:
		*type = RXT_INTEGER;
		arg->int64 = (i64)bl_path_get_vertex_count(path);
		break;
	case W_BLEND2D_ARG_CAPACITY:
		*type = RXT_INTEGER;
		arg->int64 = (i64)bl_path_get_byte_capacity(path);
		break;
	case W_BLEND2D_ARG_LENGTH:
		// Measured on every read: a path can be read back but not changed
		// through its handle, so there is nothing to invalidate a cache with,
		// and a walk is a few dozen operations per segment.
		*type = RXT_DECIMAL;
		arg->dec64 = b2d_path_total_length(path);
		break;
	default:
		return PE_BAD_SELECT;
	}
	return PE_USE;
}

int BLPath_mold(REBHOB *hob, REBSER *str) {
	int len = 0;

	if (!str || !hob || !hob->data) return 0;
	SERIES_TAIL(str) = 0;
	APPEND_STRING(str, "0#%lx size: %i",
		(unsigned long)(uintptr_t)hob->data,
		(int)bl_path_get_vertex_count((BLPathCore*)hob->data));
	return len;
}
