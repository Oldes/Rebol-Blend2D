//   ____  __   __        ______        __
//  / __ \/ /__/ /__ ___ /_  __/__ ____/ /
// / /_/ / / _  / -_|_-<_ / / / -_) __/ _ \
// \____/_/\_,_/\__/___(@)_/  \__/\__/_// /
//  ~~~ oldes.huhuman at gmail.com ~~~ /_/
//
// Project: Rebol/Blend2D extension
// SPDX-License-Identifier: Apache-2.0
// =============================================================================
// The `font` command and the BLFontFace handle, and the two commands which
// turn a text into geometry: `text-path` and `text-size`.
//

#include "gen-blend2d.h"
#include "blend2d-command.h"

static const REBYTE *ERR_NO_HANDLE = (const REBYTE*)"Blend2D failed to make a font handle!";
static const REBYTE *ERR_BAD_FILE  = (const REBYTE*)"Blend2D failed to load the font!";
static const REBYTE *ERR_NOT_FONT  = (const REBYTE*)"Not a Blend2D font handle!";
static const REBYTE *ERR_BAD_SIZE  = (const REBYTE*)"The font size must be positive!";
static const REBYTE *ERR_BAD_FONT  = (const REBYTE*)"Blend2D failed to prepare the font!";
static const REBYTE *ERR_SHAPE     = (const REBYTE*)"Blend2D failed to shape the text!";
static const REBYTE *ERR_NO_PATH   = (const REBYTE*)"Blend2D failed to make a path handle!";
static const REBYTE *ERR_NO_MEMORY = (const REBYTE*)"Not enough memory for the result!";


// Makes a font face from the data of a binary, from its position. The data
// are copied, so the face does not depend on the binary.
BLResult b2d_font_face_from_binary(BLFontFaceCore *face, REBSER *bin, REBCNT index) {
	BLArrayCore    array;
	BLFontDataCore data;
	BLResult r;

	if (index >= SERIES_TAIL(bin)) return BL_ERROR_INVALID_VALUE;
	bl_array_init(&array, BL_OBJECT_TYPE_ARRAY_UINT8);
	bl_font_data_init(&data);
	r = bl_array_append_data(&array, SERIES_DATA(bin) + index, SERIES_TAIL(bin) - index);
	if (r == BL_SUCCESS) r = bl_font_data_create_from_data_array(&data, &array);
	if (r == BL_SUCCESS) r = bl_font_face_create_from_data(face, &data, 0);
	bl_font_data_reset(&data);
	bl_array_reset(&array);
	return r;
}


COMMAND cmd_blend2d_font(RXIFRM *frm, void *ctx) {
	BLResult r;
	BLFontFaceCore *face;
	REBHOB *hob;
	REBSER *file = NULL;

	// Converted before the handle is made: the conversion allocates a series,
	// and nothing references the fresh handle yet.
	if (RXA_TYPE(frm, 1) != RXT_BINARY) {
		file = b2d_file_arg(&RXA_ARG(frm, 1), RXA_TYPE(frm, 1));
		if (file == NULL) RETURN_ERROR(ERR_BAD_FILE);
	}

	hob = RL_MAKE_HANDLE_CONTEXT(Handle_BLFontFace);
	if (hob == NULL) RETURN_ERROR(ERR_NO_HANDLE);

	face = (BLFontFaceCore*)hob->data;
	bl_font_face_init(face);

	if (file) {
		r = bl_font_face_create_from_file(face, SERIES_TEXT(file), BL_FILE_READ_MMAP_ENABLED | BL_FILE_READ_MMAP_AVOID_SMALL);
	}
	else {
		// the font's data, from its position
		r = b2d_font_face_from_binary(face, (REBSER*)RXA_SERIES(frm, 1), RXA_INDEX(frm, 1));
	}
	if (r != BL_SUCCESS) {
		debug_print("Failed to load font, reason: %i\n", r);
		RETURN_ERROR(ERR_BAD_FILE);
	}
	RETURN_HANDLE(hob);
}


//== text as geometry =========================================================
// A `font` handle is a FACE - the shape of the letters, at no particular
// size - so both commands take the size as their own argument, exactly as the
// draw dialect's `text` does when it builds the font it draws with.
//
// The text goes through the same shaping as drawing it would: character to
// glyph mapping, then the font's kerning and its GSUB/GPOS tables. So the
// outlines sit where `text` would have put them, not where a naive glyph by
// glyph walk would.

// Prepares a sized font and the shaped glyph buffer from the first three
// arguments, which all three commands share. Returns NULL, or the
// message of what went wrong; both objects are initialized either way, so the
// caller always resets them.
static const REBYTE* b2d_shape_text(RXIFRM *frm, BLFontCore *font, BLGlyphBufferCore *gb) {
	REBHOB *hob;
	REBSER *str;
	REBCNT  idx;
	double  size;
	BLResult r;

	bl_font_init(font);
	bl_glyph_buffer_init(gb);

	if (RXA_TYPE(frm, 1) != RXT_HANDLE) return ERR_NOT_FONT;
	hob = RXA_HANDLE_CONTEXT(frm, 1);
	if (hob == NULL || hob->sym != Handle_BLFontFace || !IS_USED_HOB(hob)) return ERR_NOT_FONT;

	size = (RXA_TYPE(frm, 2) == RXT_INTEGER) ? (double)RXA_INT64(frm, 2) : RXA_DEC64(frm, 2);
	if (!(size > 0.0)) return ERR_BAD_SIZE;

	if (BL_SUCCESS != bl_font_create_from_face(font, (BLFontFaceCore*)HOB_DATA(hob), (float)size))
		return ERR_BAD_FONT;

	// From the string's position, not its head, and in the units of its
	// series: bytes of a UTF-8 one, 16 bit chars of a wide one.
	str = (REBSER*)RXA_SERIES(frm, 3);
	idx = RXA_INDEX(frm, 3);
	if (idx >= SERIES_TAIL(str)) return NULL;   // nothing to shape

	if (BYTE_SIZE(str)) {
		r = bl_glyph_buffer_set_text(gb, SERIES_DATA(str) + idx,
			SERIES_TAIL(str) - idx, BL_TEXT_ENCODING_UTF8);
	}
	else {
		r = bl_glyph_buffer_set_text(gb, (uint16_t*)SERIES_DATA(str) + idx,
			SERIES_TAIL(str) - idx, BL_TEXT_ENCODING_UTF16);
	}
	if (r == BL_SUCCESS) r = bl_font_shape(font, gb);
	if (r != BL_SUCCESS) return ERR_SHAPE;
	return NULL;
}

// The glyph id and the placement of element `i` of a run. The arrays are
// strided, so they are never indexed directly.
#define GLYPH_ID(run, i) \
	(*(const BLGlyphId*)((const uint8_t*)(run)->glyph_data + (size_t)(i) * (size_t)(run)->glyph_advance))
#define GLYPH_PLACEMENT(run, i) \
	(*(const BLGlyphPlacement*)((const uint8_t*)(run)->placement_data + (size_t)(i) * (size_t)(run)->placement_advance))


COMMAND cmd_blend2d_text_path(RXIFRM *frm, void *ctx) {
	BLFontCore font;
	BLGlyphBufferCore gb;
	const BLGlyphRun *run;
	const REBYTE *err;
	REBHOB *hob;

	err = b2d_shape_text(frm, &font, &gb);
	if (err) goto failed;

	run = bl_glyph_buffer_get_glyph_run(&gb);

	if (!RXA_REF(frm, 4)) {
		// The whole text as one path, the baseline origin at 0x0 - so the
		// caller decides where it goes with `translate`, and `shape`,
		// `points-of`, `sample` and `length` all take it as it is.
		BLPathCore *path;

		hob = RL_MAKE_HANDLE_CONTEXT(Handle_BLPath);
		if (hob == NULL) { err = ERR_NO_PATH; goto failed; }
		path = (BLPathCore*)HOB_DATA(hob);
		bl_path_init(path);
		if (run->size) bl_font_get_glyph_run_outlines(&font, run, NULL, path, NULL, NULL);

		bl_glyph_buffer_reset(&gb);
		bl_font_reset(&font);
		RETURN_HANDLE(hob);
	}
	else {
		// /glyphs - one path for each glyph, at ITS OWN origin, paired with
		// where that origin sits on the baseline. That is the split which is
		// useful: a glyph can then be turned and moved on its own (onto a
		// curve, say) while its position in the word is still known.
		REBSER *blk;
		RXIARG  val;
		BLFontMatrix m;
		double ox = 0.0, oy = 0.0;
		REBCNT i, n = (REBCNT)run->size;
		int placed = (run->placement_data != NULL
			&& run->placement_type == BL_GLYPH_PLACEMENT_TYPE_ADVANCE_OFFSET);

		bl_font_get_matrix(&font, &m);

		blk = (REBSER*)RL_MAKE_BLOCK(n * 2);
		if (blk == NULL) { err = ERR_NO_MEMORY; goto failed; }

		// A handle which is not referenced yet can be collected by a recycle
		// which one of the next allocations triggers, so the block is held
		// while it is filled and each handle is stored into it at once.
		RL_PROTECT_GC(blk, 1);
		memset(&val, 0, sizeof(val));

		for (i = 0; i < n; i++) {
			BLPathCore *path;
			double px = 0.0, py = 0.0;

			hob = RL_MAKE_HANDLE_CONTEXT(Handle_BLPath);
			if (hob == NULL) { RL_PROTECT_GC(blk, 0); err = ERR_NO_PATH; goto failed; }
			path = (BLPathCore*)HOB_DATA(hob);
			bl_path_init(path);
			// no user transform: the font matrix alone, so the glyph comes
			// out at its own origin, already scaled to the size
			bl_font_get_glyph_outlines(&font, GLYPH_ID(run, i), NULL, path, NULL, NULL);

			val.handle.ptr   = hob;
			val.handle.type  = hob->sym;
			val.handle.flags = hob->flags;
			RL_SET_VALUE(blk, i * 2, val, RXT_HANDLE);
			memset(&val, 0, sizeof(val));

			if (placed) {
				const BLGlyphPlacement *p = &GLYPH_PLACEMENT(run, i);
				px = (double)p->placement.x;
				py = (double)p->placement.y;
			}
			val.pair.x = (float)(ox + px * m.m00 + py * m.m10);
			val.pair.y = (float)(oy + px * m.m01 + py * m.m11);
			RL_SET_VALUE(blk, i * 2 + 1, val, RXT_PAIR);
			memset(&val, 0, sizeof(val));

			if (placed) {
				const BLGlyphPlacement *p = &GLYPH_PLACEMENT(run, i);
				double ax = (double)p->advance.x;
				double ay = (double)p->advance.y;
				ox += ax * m.m00 + ay * m.m10;
				oy += ax * m.m01 + ay * m.m11;
			}
		}
		RL_PROTECT_GC(blk, 0);

		bl_glyph_buffer_reset(&gb);
		bl_font_reset(&font);

		RXA_SERIES(frm, 1) = blk;
		RXA_INDEX(frm, 1)  = 0;
		RXA_TYPE(frm, 1)   = RXT_BLOCK;
		return RXR_VALUE;
	}

failed:
	bl_glyph_buffer_reset(&gb);
	bl_font_reset(&font);
	RETURN_ERROR(err);
}


// Shapes the text and fills `metrics`; shared by the two below.
static const REBYTE* b2d_text_metrics(RXIFRM *frm, BLFontCore *font, BLTextMetrics *metrics) {
	BLGlyphBufferCore gb;
	const REBYTE *err = b2d_shape_text(frm, font, &gb);

	memset(metrics, 0, sizeof(*metrics));
	if (err == NULL && bl_glyph_buffer_get_size(&gb)) {
		bl_font_get_text_metrics(font, &gb, metrics);
	}
	bl_glyph_buffer_reset(&gb);
	return err;   // the caller resets the font
}


COMMAND cmd_blend2d_text_advance(RXIFRM *frm, void *ctx) {
	BLFontCore font;
	BLTextMetrics metrics;
	const REBYTE *err = b2d_text_metrics(frm, &font, &metrics);

	bl_font_reset(&font);
	if (err) RETURN_ERROR(err);

	// Where the pen ends up - what the NEXT text would start from, and what
	// placing a text along a path needs. Not the ink's bounding box: the side
	// bearings and any trailing space are outside the ink but inside this.
	// The y is the VERTICAL advance, which horizontal text does not have -
	// for the height of a line, see `size-text`.
	RXA_ARG(frm, 1).pair.x = (float)metrics.advance.x;
	RXA_ARG(frm, 1).pair.y = (float)metrics.advance.y;
	RXA_TYPE(frm, 1) = RXT_PAIR;
	return RXR_VALUE;
}


COMMAND cmd_blend2d_size_text(RXIFRM *frm, void *ctx) {
	BLFontCore font;
	BLTextMetrics metrics;
	BLFontMetrics fm;
	const REBYTE *err = b2d_text_metrics(frm, &font, &metrics);

	memset(&fm, 0, sizeof(fm));
	if (err == NULL) bl_font_get_metrics(&font, &fm);
	bl_font_reset(&font);
	if (err) RETURN_ERROR(err);

	// The box ONE line of this text needs, as Rebol 2 reports it: as wide as
	// the baseline advances, as tall as the font's own line height. The height
	// therefore does not depend on which letters are in the text - "ooo" and
	// "Agj" measure the same, which is what laying lines out wants. Like the
	// `text` command, this measures one line and does not break on newlines.
	RXA_ARG(frm, 1).pair.x = (float)metrics.advance.x;
	RXA_ARG(frm, 1).pair.y = fm.ascent + fm.descent + fm.line_gap;
	RXA_TYPE(frm, 1) = RXT_PAIR;
	return RXR_VALUE;
}


//== handle callbacks =========================================================

int BLFontFace_free(void *data) {
	debug_print("releasing font face: %p\n", data);
	if (data) bl_font_face_destroy((BLFontFaceCore*)data);
	return 0;
}

int BLFontFace_get_path(REBHOB *hob, REBCNT word, REBCNT *type, RXIARG *arg) {
	BLFontFaceInfo info;
	bl_font_face_get_face_info((BLFontFaceCore*)hob->data, &info);

	*type = RXT_INTEGER;
	switch (RL_FIND_WORD(Blend2d_arg_words, word)) {
	case W_BLEND2D_ARG_GLYPHS:       arg->int64 = (i64)info.glyph_count;  break;
	case W_BLEND2D_ARG_FACE_TYPE:    arg->int64 = (i64)info.face_type;    break;
	case W_BLEND2D_ARG_OUTLINE_TYPE: arg->int64 = (i64)info.outline_type; break;
	case W_BLEND2D_ARG_REVISION:     arg->int64 = (i64)info.revision;    break;
	case W_BLEND2D_ARG_FACE_INDEX:   arg->int64 = (i64)info.face_index;   break;
	case W_BLEND2D_ARG_FACE_FLAGS:   arg->int64 = (i64)info.face_flags;   break;
	case W_BLEND2D_ARG_DIAG_FLAGS:   arg->int64 = (i64)info.diag_flags;   break;
	default:
		return PE_BAD_SELECT;
	}
	return PE_USE;
}

int BLFontFace_mold(REBHOB *hob, REBSER *str) {
	BLFontFaceInfo info;
	int len = 0;

	if (!str || !hob || !hob->data) return 0;
	SERIES_TAIL(str) = 0;
	bl_font_face_get_face_info((BLFontFaceCore*)hob->data, &info);

	APPEND_STRING(str, "0#%lx glyphs: %i",
		(unsigned long)(uintptr_t)hob->data, (int)info.glyph_count);
	return len;
}
