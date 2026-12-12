//   ____  __   __        ______        __
//  / __ \/ /__/ /__ ___ /_  __/__ ____/ /
// / /_/ / / _  / -_|_-<_ / / / -_) __/ _ \
// \____/_/\_,_/\__/___(@)_/  \__/\__/_// /
//  ~~~ oldes.huhuman at gmail.com ~~~ /_/
//
// Project: Rebol/Blend2D extension
// SPDX-License-Identifier: Apache-2.0
// =============================================================================
// Entry points of the Blend2D binding.
//
//   REB_EXT defined ... standalone blend2d-x64.rebx
//   REB_EXT absent .... compiled into the host
//
// One-time setup lives in Blend2d_Init(), called from the generated `_init`
// command when the module body evaluates - not from the entry points, so that
// `Options: [delay]` can postpone it until the module is first imported.
//
// The entry points themselves (RX_Init, RX_Quit, RX_Abi, RX_Call of the
// library build, OS_Init_Ext_Blend2d of the embedded one) are generated into
// gen-blend2d.c. They are declared with `RXIEXT`, which carries API_EXPORT,
// so they stay exported although the library is built with
// -fvisibility=hidden (see the nest file) - Blend2D and asmjit are linked in
// statically and their names must not leak into the process' flat namespace.
//

#include "gen-blend2d.h"
#include "blend2d-command.h"

//==== Globals ===============================================================//
// Symbols of the registered handle types. Declared in the generated header
// (from the spec's `c-header:`), defined here.
REBCNT Handle_BLPath     = 0;
REBCNT Handle_BLFontFace = 0;
REBCNT Handle_BLImage    = 0;

// 0 means synchronous rendering, 1 async on the main thread only, more than
// that uses Blend2D's thread pool. Modified by the `set-threads` command.
uint32_t Blend2D_thread_count = 1;
//============================================================================//


// Shared by all three handle types: none of their fields may be written.
int BL_set_path_readonly(REBHOB *hob, REBCNT word, REBCNT *type, RXIARG *arg) {
	return PE_BAD_SET;
}


// Registers the three handle types the extension hands out. Runs when the
// module body evaluates, so it happens at the same point in both build modes
// - and only on the first import under `delay`.
//
// Returns plain TRUE/FALSE, NOT an RXR_* code: RXR_FALSE is 3, which is
// truthy in C. The generated handler raises an error on FALSE, so the import fails.
int Blend2d_Init(void) {
	REBHSP spec;

	// The free callbacks take the handle's data - the Blend2D core object
	// itself - so HANDLE_REQUIRES_HOB_ON_FREE is deliberately not set.
	CLEARS(&spec);
	spec.size     = sizeof(BLImageCore);
	spec.free     = BLImage_free;
	spec.get_path = BLImage_get_path;
	spec.set_path = BL_set_path_readonly;
	spec.mold     = BLImage_mold;
	Handle_BLImage = RL_REGISTER_HANDLE_SPEC(cb_cast("BLImage"), &spec, sizeof(spec));
	if (!IS_HANDLE_REGISTERED(Handle_BLImage)) return FALSE;

	CLEARS(&spec);
	spec.size     = sizeof(BLPathCore);
	spec.free     = BLPath_free;
	spec.get_path = BLPath_get_path;
	spec.set_path = BL_set_path_readonly;
	spec.mold     = BLPath_mold;
	Handle_BLPath = RL_REGISTER_HANDLE_SPEC(cb_cast("BLPath"), &spec, sizeof(spec));
	if (!IS_HANDLE_REGISTERED(Handle_BLPath)) return FALSE;

	CLEARS(&spec);
	spec.size     = sizeof(BLFontFaceCore);
	spec.free     = BLFontFace_free;
	spec.get_path = BLFontFace_get_path;
	spec.set_path = BL_set_path_readonly;
	spec.mold     = BLFontFace_mold;
	Handle_BLFontFace = RL_REGISTER_HANDLE_SPEC(cb_cast("BLFontFace"), &spec, sizeof(spec));
	if (!IS_HANDLE_REGISTERED(Handle_BLFontFace)) return FALSE;

	// the handle type DO-CODEC accepts; the variable lives in blend2d-codec.c
	Blend2d_codec_word = RL_MAP_WORD((REBYTE*)"codec");
	return TRUE;
}