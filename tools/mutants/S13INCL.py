# ORIGINAL: S13INCL's mutant list — no swipl-devel counterpart.
# tools/mutants/S13INCL.py — the mutation battery of S13INCL (the interval arithmetic of library(inclpr):
# packages/inclpr/inclpr.c, its static-extension entry and its home links). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13incl_swipl.jl"]
H = ["test/test_home_tree.jl"]
TARGETS = T + H
F = "packages/inclpr/inclpr.jl"
L = "src/pl-load.jl"
B = "tools/build_home.jl"

MUTANTS = [
    dict(id="IC-M2 ia_sum/3 leaves its last mode set", file=F, targets=T,
         old='        i3 = ia_sum(i1, i2)\n        return c_to_p(ld, i3, PL__t0 + 2) ? FTRUE : FFALSE\n    finally\n        fesetround(mode)\n',
         new='        i3 = ia_sum(i1, i2)\n        return c_to_p(ld, i3, PL__t0 + 2) ? FTRUE : FFALSE\n    finally\n        mode\n'),
    dict(id="IC-M3 ia_split/4 ends to nearest, not in the mode found", file=F, targets=T,
         old='        i3, i4 = ia_split(i1, factor)\n        return c_to_p(ld, i3, PL__t0 + 2) && c_to_p(ld, i4, PL__t0 + 3) ? FTRUE : FFALSE\n    finally\n        fesetround(mode)\n',
         new='        i3, i4 = ia_split(i1, factor)\n        return c_to_p(ld, i3, PL__t0 + 2) && c_to_p(ld, i4, PL__t0 + 3) ? FTRUE : FFALSE\n    finally\n        fesetround(FE_TONEAREST)\n'),
    dict(id="IC-L1 inclpr is no static extension", file=L, targets=T,
         old='("inclpr", install_inclpr)', new='("no_inclpr", install_inclpr)'),
    dict(id="IC-F1 no call through libm pins an operation", file=F, targets=T,
         old='ia_fp(x::Float64)::Float64 = ccall((:nextafter, LIBM), Float64, (Float64, Float64), x, x)',
         new='ia_fp(x::Float64)::Float64 = x'),
    dict(id="IC-S1 the lower bound of a sum rounds upward", file=F, targets=T,
         old='    fesetround(FE_DOWNWARD)\n    l = ia_add(i1.l, i2.l)\n',
         new='    fesetround(FE_UPWARD)\n    l = ia_add(i1.l, i2.l)\n'),
    dict(id="IC-D1 the difference subtracts like bounds", file=F, targets=T,
         old='l = ia_sub(i1.l, i2.r)\n', new='l = ia_sub(i1.l, i2.l)\n'),
    dict(id="IC-P1 the product of two mixed intervals takes the larger lower bound", file=F, targets=T,
         old='l = ia_fmin(ia_mul(i1.l, i2.r), ia_mul(i1.r, i2.l))',
         new='l = ia_fmax(ia_mul(i1.l, i2.r), ia_mul(i1.r, i2.l))'),
    dict(id="IC-C1 an interval with a negative upper bound is not negative", file=F, targets=T,
         old='if copysign(1.0, x.r) == -1.0\n', new='if x.r < 0\n'),
    dict(id="IC-W1 an even power of a mixed interval starts at +0.0", file=F, targets=T,
         old='l = -0.0\n            fesetround(FE_UPWARD)', new='l = 0.0\n            fesetround(FE_UPWARD)'),
    dict(id="IC-R1 an even root of a positive interval is one interval", file=F, targets=T,
         old='return (2, ia_interval(l2, -root), ia_interval(root, r3))',
         new='return (1, ia_interval(l2, -root), ia_interval(root, r3))'),
    dict(id="IC-V1 [0.0, 0.0] is a valid interval", file=F, targets=T,
         old='x.l == 0 && x.r == 0 && return', new='x.l == 1 && x.r == 0 && return'),
    dict(id="IC-Z1 zero ignores the signs", file=F, targets=T,
         old='d == 0 && return', new='d == 2 && return'),
    dict(id="IC-X1 the lower bound of the excluded zero is +0.0", file=F, targets=T,
         old='return (ia_interval(i1.l, -0.0), ia_interval(0.0, i1.r))',
         new='return (ia_interval(i1.l, 0.0), ia_interval(0.0, i1.r))'),
    dict(id="IC-Q1 a single root unifies nothing", file=F, targets=T,
         old='roots == 1 && return c_to_p', new='roots == 3 && return c_to_p'),
    dict(id="IC-M1 ia_quotient/3 does not restore the rounding mode", file=F, targets=T,
         old='i3 = ia_quotient(i1, i2)\n        return c_to_p(ld, i3, PL__t0 + 2) ? FTRUE : FFALSE\n'
             '    finally\n        fesetround(mode)\n',
         new='i3 = ia_quotient(i1, i2)\n        return c_to_p(ld, i3, PL__t0 + 2) ? FTRUE : FFALSE\n'
             '    finally\n        nothing\n'),
    dict(id="IC-H1 library(inclpr) has no link in the home tree", file=B, targets=T + H,
         old='want[extinclpr] = relpath(inclpr, dirname(extinclpr))', new='nothing'),
]
