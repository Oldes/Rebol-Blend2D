//   ____  __   __        ______        __
//  / __ \/ /__/ /__ ___ /_  __/__ ____/ /
// / /_/ / / _  / -_|_-<_ / / / -_) __/ _ \
// \____/_/\_,_/\__/___(@)_/  \__/\__/_// /
//  ~~~ oldes.huhuman at gmail.com ~~~ /_/
//
// Project: Rebol/Blend2D extension
// SPDX-License-Identifier: Apache-2.0
// =============================================================================
// The `log-level` and `set-log-level` commands: how the dialects report
// invalid commands.
//

#include "gen-blend2d.h"
#include "blend2d-command.h"

COMMAND cmd_blend2d_log_level(RXIFRM *frm, void *ctx) {
	RXA_INT64(frm, 1) = b2d_log_level;
	RXA_TYPE(frm, 1)  = RXT_INTEGER;
	return RXR_VALUE;
}

COMMAND cmd_blend2d_set_log_level(RXIFRM *frm, void *ctx) {
	REBI64 level = RXA_INT64(frm, 1);
	RXA_INT64(frm, 1) = b2d_log_level;
	if (level < B2D_LOG_SILENT) level = B2D_LOG_SILENT;
	if (level > B2D_LOG_DEBUG)  level = B2D_LOG_DEBUG;
	b2d_log_level = (int)level;
	return RXR_VALUE;
}
