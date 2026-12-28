//   ____  __   __        ______        __
//  / __ \/ /__/ /__ ___ /_  __/__ ____/ /
// / /_/ / / _  / -_|_-<_ / / / -_) __/ _ \
// \____/_/\_,_/\__/___(@)_/  \__/\__/_// /
//  ~~~ oldes.huhuman at gmail.com ~~~ /_/
//
// Project: Rebol/Blend2D extension
// SPDX-License-Identifier: Apache-2.0
// =============================================================================
// Reading a BLPath back: its commands, its length, and the position and the
// tangent at a distance along it.
//
// Blend2D offers none of this. Its public BLPath API gives the command and the
// vertex arrays, the closest VERTEX, a hit test and the bounding boxes, but no
// evaluate-at-t and no length - so the walk, the segment evaluation and the
// arc length are ours. Nothing here touches the Rebol API; the commands which
// use it are in blend2d-command-points.c.
//
// How a path is stored (Blend2D `dev`, since the control data were split from
// the vertices): the vertices are a plain BLPoint array, the commands one byte
// each in a second buffer which grows BACKWARDS - bl_path_get_control_data_rev
// points PAST its end, so the first command is at [-1] and the walk counts
// down while the vertices count up. A command takes as many vertices as it
// needs, which is not one each:
//
//     command  byte  vertices  control bytes
//     MOVE     0x06  1         1
//     LINE     0x04  1         1
//     QUAD     0x08  2         1
//     CONIC    0x09  2         10  [CONIC, weight (8 bytes), CONIC]
//     CUBIC    0x0C  3         1
//     CLOSE    0x02  0         1
//
// A conic carries its weight inline, with the command byte repeated at both
// ends so that the buffer reads the same in either direction.
//

#ifndef BLEND2D_PATH_GEOMETRY_H
#define BLEND2D_PATH_GEOMETRY_H

#include <stdint.h>
#include "blend2d/blend2d.h"

#ifdef __cplusplus
extern "C" {
#endif

//== the raw command walk =====================================================

// Walks the commands of a path in the order they were appended.
typedef struct {
	const BLPoint *vertex;
	const uint8_t *cmd;      // counts DOWN, from control_data_rev - 1
	const uint8_t *cmd_low;  // one before the last command
} B2D_PATH_CMDS;

void b2d_path_cmds_init(B2D_PATH_CMDS *it, const BLPathCore *path);

// The next command, or 0 at the end (no command is 0). `v` receives its
// vertices - one for MOVE and LINE, two for QUAD and CONIC, three for CUBIC,
// none for CLOSE - and `w` a conic's weight (1.0 otherwise). Both may be NULL.
uint32_t b2d_path_cmds_next(B2D_PATH_CMDS *it, BLPoint *v, double *w);

// How many vertices a command takes.
uint32_t b2d_path_cmd_vertices(uint32_t cmd);


//== segments =================================================================

// One drawn segment of a figure. `cmd` is LINE, QUAD, CONIC or CUBIC - MOVE
// and CLOSE are not segments, although a CLOSE which has a distance to cover
// is yielded as the LINE back to the start of its figure.
typedef struct {
	uint32_t cmd;
	BLPoint  p[4];   // p[0] is the start; LINE ends at p[1], QUAD and CONIC at
	                 // p[2] (control p[1]), CUBIC at p[3] (controls p[1], p[2])
	double   w;      // a conic's weight; 1.0 for the others
} B2D_SEGMENT;

// Walks the segments of a path - the figures run into each other, the gap
// between them having no length.
typedef struct {
	B2D_PATH_CMDS cmds;
	BLPoint figure_start;
	BLPoint current;
	int     has_current;
} B2D_PATH_SEGS;

void b2d_path_segs_init(B2D_PATH_SEGS *it, const BLPathCore *path);
int  b2d_path_segs_next(B2D_PATH_SEGS *it, B2D_SEGMENT *seg);  // 0 at the end

// The point and the (unnormalised) derivative of a segment at `t`, 0 to 1.
BLPoint b2d_segment_point(const B2D_SEGMENT *s, double t);
BLPoint b2d_segment_tangent(const B2D_SEGMENT *s, double t);

// The arc length of the whole segment, or of its start up to `t`.
double b2d_segment_length(const B2D_SEGMENT *s);
double b2d_segment_length_to(const B2D_SEGMENT *s, double t);

// The parameter at which the arc length from the segment's start reaches
// `target`. `length` is the segment's own length (already known to the
// caller); pass 0 to have it measured here.
double b2d_segment_param_at(const B2D_SEGMENT *s, double target, double length);


//== the path as a whole ======================================================

typedef struct {
	double   length;    // of all figures together
	uint32_t figures;   // how many figures (MOVE commands, or an implicit one)
	uint32_t segments;
	int      ends_closed;  // the last command is CLOSE
	int      has_vertex;
	BLPoint  first;     // the path's first point (0x0 when it has none)
} B2D_PATH_INFO;

void b2d_path_measure(const BLPathCore *path, B2D_PATH_INFO *info);

// A path of one closed figure wraps: a distance past its end comes round to
// the start again. Anything else clamps.
#define B2D_PATH_WRAPS(info) ((info)->figures == 1 && (info)->ends_closed)

// The position and the tangent (in DEGREES, for `rotate`) at a distance along
// the path. `at` is a distance when `fraction` is 0, else a fraction of the
// length; it is wrapped or clamped as above. FALSE when the path has no point
// at all; a path of length 0 resolves to its first point, with an angle of 0.
int b2d_path_point_at(const BLPathCore *path, const B2D_PATH_INFO *info,
	double at, int fraction, BLPoint *pos, double *degrees);

// `count` positions and angles, evenly spaced by arc length, as x y angle
// triples - so `out` holds 3 * count doubles. The end is left out for a path
// which wraps (the samples are then `count` distinct points around it) and
// included otherwise, where the first and the last sit on the two ends.
// One walk, whatever the count. FALSE when the path has no point at all.
int b2d_path_sample(const BLPathCore *path, const B2D_PATH_INFO *info,
	uint32_t count, double *out);

#ifdef __cplusplus
}
#endif

#endif // BLEND2D_PATH_GEOMETRY_H
