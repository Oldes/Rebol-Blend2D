//   ____  __   __        ______        __
//  / __ \/ /__/ /__ ___ /_  __/__ ____/ /
// / /_/ / / _  / -_|_-<_ / / / -_) __/ _ \
// \____/_/\_,_/\__/___(@)_/  \__/\__/_// /
//  ~~~ oldes.huhuman at gmail.com ~~~ /_/
//
// Project: Rebol/Blend2D extension
// SPDX-License-Identifier: Apache-2.0
// =============================================================================
// Helpers shared by the dialect evaluators.
//

#include "gen-blend2d.h"
#include "blend2d-command.h"


// A Rebol image! as a Blend2D pixel format: four bytes per pixel at the
// C_R/C_G/C_B/C_A offsets, with straight (not premultiplied) alpha.
// BL_FORMAT_FLAG_LE is what turns the shifts into byte offsets on a
// big endian host as well.
void b2d_rebol_pixel_format(BLFormatInfo *fi) {
	memset(fi, 0, sizeof(BLFormatInfo));
	fi->depth   = 32;
	fi->flags   = (BLFormatFlags)(BL_FORMAT_FLAG_RGBA | BL_FORMAT_FLAG_LE);
	fi->r_size  = 8;
	fi->g_size  = 8;
	fi->b_size  = 8;
	fi->a_size  = 8;
	fi->r_shift = (uint8_t)(C_R * 8);
	fi->g_shift = (uint8_t)(C_G * 8);
	fi->b_shift = (uint8_t)(C_B * 8);
	fi->a_shift = (uint8_t)(C_A * 8);
}

// TRUE when the value at `index` is a word of the given list; `cmd` then holds
// its 1-based position (the W_BLEND2D_* value).
REBOOL fetch_word(REBSER *cmds, REBCNT index, u32 *words, REBCNT *cmd) {
	RXIARG arg;
	REBCNT type = RL_GET_VALUE(cmds, index, &arg);
	return (RXT_WORD == type && (cmd[0] = RL_FIND_WORD(words, arg.int32a)) != 0);
}


static REBOOL b2d_find_keyword(u32 sym, const B2D_KEYWORD *table, REBINT *value) {
	REBCNT word = RL_FIND_WORD(Blend2d_arg_words, sym);
	if (word == 0) return FALSE;
	for (; table->word != 0; table++) {
		if (table->word == word) {
			*value = table->value;
			return TRUE;
		}
	}
	return FALSE;
}

// A keyword is a word or a lit-word, recognized BEFORE it would be
// evaluated - so a native (`round`) or a variable (`linear`) named the same
// does not hide it. Failing that, a word or a get-word whose value is a
// keyword is taken as that keyword. A get-word is never a keyword by its own
// name - it is always its value, which is how a variable named like a keyword
// is reached. Only a keyword of the given table is consumed.
REBOOL b2d_fetch_keyword(REBSER *cmds, REBCNT *index, const B2D_KEYWORD *table, REBINT *value) {
	RXIARG arg;
	REBCNT type = RL_GET_VALUE(cmds, *index, &arg);

	if (type != RXT_WORD && type != RXT_LIT_WORD && type != RXT_GET_WORD) return FALSE;
	if (type == RXT_GET_WORD || !b2d_find_keyword((u32)arg.int32a, table, value)) {
		if (type == RXT_LIT_WORD) return FALSE;
		type = RL_GET_VALUE_RESOLVED(cmds, *index, &arg);
		if (type != RXT_WORD && type != RXT_LIT_WORD) return FALSE;
		if (!b2d_find_keyword((u32)arg.int32a, table, value)) return FALSE;
	}
	(*index)++;
	return TRUE;
}


// A file! is converted to an OS local path, a string! is taken as it is (all
// Rebol strings are UTF-8 encoded now); anything else gives NULL. The result
// is a fresh, null terminated series which nothing references yet, so it must
// be used before any other RL_ call which may allocate.
REBSER* b2d_file_arg(RXIARG *arg, REBCNT type) {
	REBSER *src;
	switch (type) {
	case RXT_FILE:
		return RL_TO_LOCAL_PATH(arg, FALSE, TRUE);
	case RXT_STRING:
		src = (REBSER*)arg->series;
		return RL_ENCODE_UTF8_STRING(SERIES_DATA(src), SERIES_TAIL(src), SERIES_WIDE(src) > 1, FALSE);
	}
	return NULL;
}


// The values of an #(f64!) vector argument from its position: their count,
// and `data` pointing at the first one. 0 when the vector is of another type,
// or its position is at or past its tail - a vector shortened after the
// position was taken - so the position is never subtracted blindly.
REBCNT b2d_vector_f64(RXIARG *arg, REBDEC **data) {
	REBSER *ser = (REBSER*)arg->vector.series;
	REBCNT  ind = arg->vector.index;
	if (!RXI_VECTOR_FLOAT(arg->vector.info) || RXI_VECTOR_BITS(arg->vector.info) != 64) return 0;
	if (ser == NULL || ind >= SERIES_TAIL(ser)) return 0;
	*data = (REBDEC*)SERIES_DATA(ser) + ind;
	return SERIES_TAIL(ser) - ind;
}


//== log level ================================================================

int  b2d_log_level = B2D_LOG_SILENT;
char b2d_error[256];

#define MOLD_LIMIT 40 // characters of one molded value

// Appends the molded values from..to (exclusive) of a block to b2d_error.
static void append_values(REBSER *cmds, REBCNT from, REBCNT to) {
	RXIARG val;
	REBCNT i, type, len;
	REBSER *str = (REBSER*)RL_MAKE_STRING(MOLD_LIMIT + 8, FALSE);
	if (str == NULL) return;
	for (i = from; i < to && i < SERIES_TAIL(cmds); i++) {
		type = RL_GET_VALUE(cmds, i, &val);
		if (RL_FORM_VALUE(str, val, type, MOLD_LIMIT, RXF_MOLD) < 0) break;
		len = (REBCNT)strlen(b2d_error);
		if (len + 2 >= sizeof(b2d_error)) break;
		snprintf(b2d_error + len, sizeof(b2d_error) - len, "%s%s",
			(i > from ? " " : ""), SERIES_TEXT(str));
	}
}

REBOOL b2d_report_error(const char *dialect, REBSER *cmds, REBCNT cmd_pos, REBCNT index, REBOOL known) {
	REBCNT from;
	if (b2d_log_level == B2D_LOG_SILENT) return FALSE;
	// cmd_pos is past the command (or the value which is not one)
	from = cmd_pos > 0 ? cmd_pos - 1 : 0;
	if (index < cmd_pos) index = cmd_pos;
	snprintf(b2d_error, sizeof(b2d_error), "%s: %s at %u: ", dialect,
		known ? "invalid arguments" : "not a command", (unsigned)(from + 1));
	append_values(cmds, from, known ? index : cmd_pos);
	if (b2d_log_level == B2D_LOG_WARNING) {
		RL_PRINT((const REBYTE*)"** Blend2D warning: %s\n", b2d_error);
		return FALSE;
	}
	return TRUE;
}

void b2d_trace_command(const char *dialect, REBSER *cmds, REBCNT pos) {
	snprintf(b2d_error, sizeof(b2d_error), "%s %u: ", dialect, (unsigned)(pos + 1));
	append_values(cmds, pos, pos + 1);
	RL_PRINT((const REBYTE*)"-- %s\n", b2d_error);
}
