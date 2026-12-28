//   ____  __   __        ______        __
//  / __ \/ /__/ /__ ___ /_  __/__ ____/ /
// / /_/ / / _  / -_|_-<_ / / / -_) __/ _ \
// \____/_/\_,_/\__/___(@)_/  \__/\__/_// /
//  ~~~ oldes.huhuman at gmail.com ~~~ /_/
//
// Project: Rebol/Blend2D extension
// SPDX-License-Identifier: Apache-2.0
// =============================================================================
// Reading a BLPath back - see blend2d-path-geometry.h for the storage layout
// and for what each function promises.
//

#include <math.h>
#include <string.h>

#include "blend2d-path-geometry.h"

#ifndef B2D_PI
#define B2D_PI 3.14159265358979323846264338327950288
#endif


//== the raw command walk =====================================================

uint32_t b2d_path_cmd_vertices(uint32_t cmd) {
	switch (cmd) {
	case BL_PATH_CMD_MOVE:  return 1;
	case BL_PATH_CMD_LINE:  return 1;
	case BL_PATH_CMD_QUAD:  return 2;
	case BL_PATH_CMD_CONIC: return 2;
	case BL_PATH_CMD_CUBIC: return 3;
	}
	return 0; // CLOSE, and anything we do not know
}

void b2d_path_cmds_init(B2D_PATH_CMDS *it, const BLPathCore *path) {
	const uint8_t *rev = bl_path_get_control_data_rev(path);
	// `cmd` is one PAST the next command, so an empty path needs no pointer
	// before the start of the buffer.
	it->cmd     = rev;
	it->cmd_low = rev - bl_path_get_control_data_size(path);
	it->vertex  = bl_path_get_vertex_data(path);
}

uint32_t b2d_path_cmds_next(B2D_PATH_CMDS *it, BLPoint *v, double *w) {
	uint32_t cmd, n;
	double weight = 1.0;

	if (it->cmd <= it->cmd_low) return 0;

	cmd = it->cmd[-1];
	if (cmd == BL_PATH_CMD_CONIC) {
		// [CONIC, weight, CONIC] - read backwards it is the second sentinel
		// which comes first, and the weight sits right below it. Copied out
		// because the buffer gives no alignment.
		memcpy(&weight, it->cmd - 9, sizeof(weight));
		it->cmd -= 10;
	}
	else {
		it->cmd -= 1;
	}

	n = b2d_path_cmd_vertices(cmd);
	if (v) {
		uint32_t i;
		for (i = 0; i < n; i++) v[i] = it->vertex[i];
	}
	it->vertex += n;
	if (w) *w = weight;
	return cmd;
}


//== segments =================================================================

void b2d_path_segs_init(B2D_PATH_SEGS *it, const BLPathCore *path) {
	b2d_path_cmds_init(&it->cmds, path);
	it->figure_start.x = it->figure_start.y = 0.0;
	it->current = it->figure_start;
	it->has_current = 0;
}

int b2d_path_segs_next(B2D_PATH_SEGS *it, B2D_SEGMENT *seg) {
	BLPoint v[3];
	double  w;
	uint32_t cmd;

	while ((cmd = b2d_path_cmds_next(&it->cmds, v, &w)) != 0) {
		switch (cmd) {
		case BL_PATH_CMD_MOVE:
			it->figure_start = v[0];
			it->current      = v[0];
			it->has_current  = 1;
			continue;

		case BL_PATH_CMD_CLOSE:
			// A close covers the distance back to the start of its figure,
			// unless it is already there.
			if (it->has_current
			 && (it->current.x != it->figure_start.x || it->current.y != it->figure_start.y)) {
				seg->cmd  = BL_PATH_CMD_LINE;
				seg->p[0] = it->current;
				seg->p[1] = it->figure_start;
				seg->w    = 1.0;
				it->current = it->figure_start;
				return 1;
			}
			it->current = it->figure_start;
			continue;

		default:
			// A path always begins with a move, so this cannot be reached
			// before one; if it somehow is, the command only sets the position.
			if (!it->has_current) {
				uint32_t n = b2d_path_cmd_vertices(cmd);
				if (n == 0) continue;
				it->figure_start = it->current = v[n - 1];
				it->has_current  = 1;
				continue;
			}
			seg->cmd  = cmd;
			seg->p[0] = it->current;
			seg->w    = w;
			switch (cmd) {
			case BL_PATH_CMD_LINE:
				seg->p[1] = v[0];
				it->current = v[0];
				break;
			case BL_PATH_CMD_QUAD:
			case BL_PATH_CMD_CONIC:
				seg->p[1] = v[0];
				seg->p[2] = v[1];
				it->current = v[1];
				break;
			case BL_PATH_CMD_CUBIC:
				seg->p[1] = v[0];
				seg->p[2] = v[1];
				seg->p[3] = v[2];
				it->current = v[2];
				break;
			default:
				continue; // a command this build does not know - skipped
			}
			return 1;
		}
	}
	return 0;
}


//== segment evaluation =======================================================

BLPoint b2d_segment_point(const B2D_SEGMENT *s, double t) {
	BLPoint r;
	double u = 1.0 - t;

	switch (s->cmd) {
	case BL_PATH_CMD_QUAD: {
		double a = u * u, b = 2.0 * u * t, c = t * t;
		r.x = a * s->p[0].x + b * s->p[1].x + c * s->p[2].x;
		r.y = a * s->p[0].y + b * s->p[1].y + c * s->p[2].y;
		return r;
	}
	case BL_PATH_CMD_CONIC: {
		// A rational quadratic: the middle weight scales both the point and
		// the denominator, so w = 1 is the plain quadratic above.
		double a = u * u, b = 2.0 * u * t * s->w, c = t * t;
		double d = a + b + c;
		if (!(d > 0.0) && !(d < 0.0)) d = 1.0;
		r.x = (a * s->p[0].x + b * s->p[1].x + c * s->p[2].x) / d;
		r.y = (a * s->p[0].y + b * s->p[1].y + c * s->p[2].y) / d;
		return r;
	}
	case BL_PATH_CMD_CUBIC: {
		double a = u * u * u, b = 3.0 * u * u * t, c = 3.0 * u * t * t, d = t * t * t;
		r.x = a * s->p[0].x + b * s->p[1].x + c * s->p[2].x + d * s->p[3].x;
		r.y = a * s->p[0].y + b * s->p[1].y + c * s->p[2].y + d * s->p[3].y;
		return r;
	}
	}
	// LINE
	r.x = s->p[0].x + (s->p[1].x - s->p[0].x) * t;
	r.y = s->p[0].y + (s->p[1].y - s->p[0].y) * t;
	return r;
}

BLPoint b2d_segment_tangent(const B2D_SEGMENT *s, double t) {
	BLPoint r;
	double u = 1.0 - t;

	switch (s->cmd) {
	case BL_PATH_CMD_QUAD:
		r.x = 2.0 * (u * (s->p[1].x - s->p[0].x) + t * (s->p[2].x - s->p[1].x));
		r.y = 2.0 * (u * (s->p[1].y - s->p[0].y) + t * (s->p[2].y - s->p[1].y));
		return r;

	case BL_PATH_CMD_CONIC: {
		// (N/D)' = (N'D - N D') / D^2; the D^2 only scales the vector, and the
		// angle and the direction of the normalised result do not depend on it,
		// but the LENGTH does - and the length is what the arc length
		// integrates - so it is divided out.
		double a = u * u, b = 2.0 * u * t * s->w, c = t * t;
		double d = a + b + c;
		double da = -2.0 * u, db = 2.0 * s->w * (1.0 - 2.0 * t), dc = 2.0 * t;
		double dd = da + db + dc;
		double nx  = a * s->p[0].x + b * s->p[1].x + c * s->p[2].x;
		double ny  = a * s->p[0].y + b * s->p[1].y + c * s->p[2].y;
		double dnx = da * s->p[0].x + db * s->p[1].x + dc * s->p[2].x;
		double dny = da * s->p[0].y + db * s->p[1].y + dc * s->p[2].y;
		if (!(d > 0.0) && !(d < 0.0)) d = 1.0;
		r.x = (dnx * d - nx * dd) / (d * d);
		r.y = (dny * d - ny * dd) / (d * d);
		return r;
	}

	case BL_PATH_CMD_CUBIC: {
		double a = u * u, b = 2.0 * u * t, c = t * t;
		r.x = 3.0 * (a * (s->p[1].x - s->p[0].x)
		           + b * (s->p[2].x - s->p[1].x)
		           + c * (s->p[3].x - s->p[2].x));
		r.y = 3.0 * (a * (s->p[1].y - s->p[0].y)
		           + b * (s->p[2].y - s->p[1].y)
		           + c * (s->p[3].y - s->p[2].y));
		return r;
	}
	}
	// LINE
	r.x = s->p[1].x - s->p[0].x;
	r.y = s->p[1].y - s->p[0].y;
	return r;
}


//== arc length ===============================================================
// Gauss-Legendre on |P'(t)|, which needs no flattening into a polyline - what
// a drawing library does and a measurement should not.
//
// Eight nodes over each quarter of the interval: measured against a 20 million
// step polyline, the S-curve [50x400 150x100 350x700 450x400] comes out to
// 3e-7 of 555 units - a billionth, relative. The same 32 evaluations as one
// 32 node rule, but far more accurate, because the integrand is a square root
// rather than a polynomial and splitting the interval is what tames it (16
// nodes over the whole interval gets that curve wrong by 1.5e-3).

#define B2D_GL_NODES 8
#define B2D_GL_PARTS 4

static const double b2d_gl_t[B2D_GL_NODES] = {
	0.019855071751231912, 0.10166676129318664, 0.23723379504183550,
	0.40828267875217511,  0.59171732124782483, 0.76276620495816450,
	0.89833323870681336,  0.98014492824876809
};
static const double b2d_gl_w[B2D_GL_NODES] = {
	0.050614268145188532, 0.11119051722668721, 0.15685332293894344,
	0.18134189168918083,  0.18134189168918083, 0.15685332293894344,
	0.11119051722668721,  0.050614268145188532
};

static double b2d_speed(const B2D_SEGMENT *s, double t) {
	BLPoint d = b2d_segment_tangent(s, t);
	return sqrt(d.x * d.x + d.y * d.y);
}

double b2d_segment_length_to(const B2D_SEGMENT *s, double t) {
	double sum = 0.0, h;
	int i, k;

	if (!(t > 0.0)) return 0.0;
	if (t > 1.0) t = 1.0;

	if (s->cmd == BL_PATH_CMD_LINE) {
		// constant speed - no quadrature needed, and exact
		double dx = s->p[1].x - s->p[0].x;
		double dy = s->p[1].y - s->p[0].y;
		return sqrt(dx * dx + dy * dy) * t;
	}
	h = t / (double)B2D_GL_PARTS;
	for (k = 0; k < B2D_GL_PARTS; k++) {
		double a = (double)k * h;
		for (i = 0; i < B2D_GL_NODES; i++) {
			sum += b2d_gl_w[i] * b2d_speed(s, a + b2d_gl_t[i] * h);
		}
	}
	return sum * h;
}

double b2d_segment_length(const B2D_SEGMENT *s) {
	return b2d_segment_length_to(s, 1.0);
}

double b2d_segment_param_at(const B2D_SEGMENT *s, double target, double length) {
	double lo = 0.0, hi = 1.0, t;
	int i;

	if (length <= 0.0) length = b2d_segment_length(s);
	if (!(length > 0.0)) return 0.0;
	if (target <= 0.0)   return 0.0;
	if (target >= length) return 1.0;

	// A line is parameterised by arc length already.
	if (s->cmd == BL_PATH_CMD_LINE) return target / length;

	// Newton on the arc length, bracketed - the speed may vanish at a cusp,
	// where Newton has no step to take and the bracket has to carry it.
	t = target / length;
	for (i = 0; i < 24; i++) {
		double f = b2d_segment_length_to(s, t) - target;
		double d;
		if (f > 0.0) hi = t; else lo = t;
		if (fabs(f) <= 1e-12 * length) break;
		d = b2d_speed(s, t);
		if (d > 1e-12) {
			t -= f / d;
			if (!(t > lo) || !(t < hi)) t = 0.5 * (lo + hi);
		}
		else {
			t = 0.5 * (lo + hi);
		}
	}
	return t;
}


//== the path as a whole ======================================================

// The tangent as an angle in degrees. At a cusp the derivative vanishes, so
// the direction is taken from a step to either side instead.
static double b2d_segment_degrees(const B2D_SEGMENT *s, double t) {
	BLPoint d = b2d_segment_tangent(s, t);

	if (fabs(d.x) < 1e-12 && fabs(d.y) < 1e-12) {
		double e = 1e-6;
		BLPoint a = b2d_segment_point(s, t > e ? t - e : 0.0);
		BLPoint b = b2d_segment_point(s, t < 1.0 - e ? t + e : 1.0);
		d.x = b.x - a.x;
		d.y = b.y - a.y;
		if (fabs(d.x) < 1e-15 && fabs(d.y) < 1e-15) return 0.0;
	}
	return atan2(d.y, d.x) * (180.0 / B2D_PI);
}

void b2d_path_measure(const BLPathCore *path, B2D_PATH_INFO *info) {
	B2D_PATH_CMDS cmds;
	B2D_PATH_SEGS segs;
	B2D_SEGMENT   seg;
	BLPoint v[3];
	uint32_t cmd, last = 0;

	memset(info, 0, sizeof(*info));

	// the figures and how the path ends, from the commands...
	b2d_path_cmds_init(&cmds, path);
	while ((cmd = b2d_path_cmds_next(&cmds, v, NULL)) != 0) {
		if (!info->has_vertex && b2d_path_cmd_vertices(cmd) > 0) {
			info->has_vertex = 1;
			info->first = v[0];
		}
		if (cmd == BL_PATH_CMD_MOVE) info->figures++;
		else if (info->figures == 0)  info->figures = 1; // a path without a move
		last = cmd;
	}
	info->ends_closed = (last == BL_PATH_CMD_CLOSE);

	// ...and the length from the segments
	b2d_path_segs_init(&segs, path);
	while (b2d_path_segs_next(&segs, &seg)) {
		info->segments++;
		info->length += b2d_segment_length(&seg);
	}
}

// Brings `at` into the path: a fraction is scaled by the length first, then
// both forms wrap when the path is a single closed figure and clamp otherwise.
static double b2d_path_distance(const B2D_PATH_INFO *info, double at, int fraction) {
	double len = info->length;

	if (fraction) at *= len;
	if (!(len > 0.0)) return 0.0;

	if (B2D_PATH_WRAPS(info)) {
		at = fmod(at, len);
		if (at < 0.0) at += len;
		return at;
	}
	if (at < 0.0)  return 0.0;
	if (at > len)  return len;
	return at;
}

int b2d_path_point_at(const BLPathCore *path, const B2D_PATH_INFO *info,
	double at, int fraction, BLPoint *pos, double *degrees)
{
	B2D_PATH_SEGS segs;
	B2D_SEGMENT   seg;
	double target, run = 0.0;
	B2D_SEGMENT   last;
	int have_last = 0;

	if (!info->has_vertex) return 0;

	*pos = info->first;
	*degrees = 0.0;
	if (!(info->length > 0.0)) return 1; // every distance is the one point

	target = b2d_path_distance(info, at, fraction);

	b2d_path_segs_init(&segs, path);
	while (b2d_path_segs_next(&segs, &seg)) {
		double len = b2d_segment_length(&seg);
		if (len > 0.0) {
			if (target <= run + len) {
				double t = b2d_segment_param_at(&seg, target - run, len);
				*pos     = b2d_segment_point(&seg, t);
				*degrees = b2d_segment_degrees(&seg, t);
				return 1;
			}
			run += len;
			last = seg;
			have_last = 1;
		}
	}
	// Rounding can leave the target a hair past the last segment.
	if (have_last) {
		*pos     = b2d_segment_point(&last, 1.0);
		*degrees = b2d_segment_degrees(&last, 1.0);
	}
	return 1;
}

int b2d_path_sample(const BLPathCore *path, const B2D_PATH_INFO *info,
	uint32_t count, double *out)
{
	B2D_PATH_SEGS segs;
	B2D_SEGMENT   seg;
	B2D_SEGMENT   last;
	int    have_last = 0;
	double run = 0.0, step;
	uint32_t i = 0;

	if (!info->has_vertex || count == 0) return 0;

	// Evenly by arc length: a path which wraps has no end to put a sample on,
	// so the step divides the whole length and the last sample stops one step
	// short of the start again; otherwise both ends get one.
	if (!(info->length > 0.0)) step = 0.0;
	else if (B2D_PATH_WRAPS(info)) step = info->length / (double)count;
	else step = (count > 1) ? info->length / (double)(count - 1) : 0.0;

	if (!(info->length > 0.0)) {
		for (i = 0; i < count; i++) {
			out[i * 3    ] = info->first.x;
			out[i * 3 + 1] = info->first.y;
			out[i * 3 + 2] = 0.0;
		}
		return 1;
	}

	// One walk: the targets rise, so each segment serves all of them which
	// fall inside it before the walk moves on.
	b2d_path_segs_init(&segs, path);
	while (i < count && b2d_path_segs_next(&segs, &seg)) {
		double len = b2d_segment_length(&seg);
		if (!(len > 0.0)) continue;
		while (i < count) {
			double target = (double)i * step;
			double t;
			if (target > run + len) break;
			t = b2d_segment_param_at(&seg, target - run, len);
			{
				BLPoint p = b2d_segment_point(&seg, t);
				out[i * 3    ] = p.x;
				out[i * 3 + 1] = p.y;
				out[i * 3 + 2] = b2d_segment_degrees(&seg, t);
			}
			i++;
		}
		run += len;
		last = seg;
		have_last = 1;
	}
	// Whatever rounding left over sits at the very end.
	while (i < count) {
		if (have_last) {
			BLPoint p = b2d_segment_point(&last, 1.0);
			out[i * 3    ] = p.x;
			out[i * 3 + 1] = p.y;
			out[i * 3 + 2] = b2d_segment_degrees(&last, 1.0);
		}
		else {
			out[i * 3    ] = info->first.x;
			out[i * 3 + 1] = info->first.y;
			out[i * 3 + 2] = 0.0;
		}
		i++;
	}
	return 1;
}
