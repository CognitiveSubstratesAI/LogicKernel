# UPSTREAM: swipl-devel src/pl-rsort.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-rsort.h @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2017, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# allow-new-artifact: a port of the pin's src/pl-rsort.c (the 4,000-byte file read in full at 18168e62), the reentrant `sort_r()` the dict, bisimulation and index code of upstream call; SMALLGAP3
#
# REENTRANT SORTING (pl-rsort.c): `sort_r()` is `qsort_r()` of glibc with the comparison's context argument. The file has
# three builds: GNU `qsort_r` (a direct mapping: the build this port follows, `HAVE_QSORT_R` and `QSORT_R_GNU` on Linux),
# BSD `qsort_r` and MS `qsort_s` (the same sort with another argument order: `sort_r_arg_swap`), and, when none exists, a
# version that serialises on the lock `L_SORTR` and passes the context through two file-level variables (`sort_r_ctx`,
# `sort_r_compar`) and `nested_cmp`. The last three belong to builds outside Linux; here the context
# is an ordinary argument of a Julia closure, so a variable and a lock are unneeded.
# The callers in this kernel that sort with `sort_r()` upstream (pl-bisim.c, pl-dict.c) call `sort!`/`sortperm` with the
# comparison inline; this function is the C API for a caller that has a three-argument comparison.

# PORT: pl-rsort.c sort_r
# DIVERGES: `base`, `nel` and `width` are a vector (its length and its element type), the comparison gets the two ELEMENTS where
# upstream's gets pointers to them, and its result is an `Int` read by sign (`< 0`: `a` first). The sort is Julia's `sort!`
# (stable: one of the orders `qsort_r` may produce for elements that compare equal; glibc's own is a merge sort when memory allows).
"Sort `base` in place by `compar(a, b, arg)`, a negative, zero or positive result for `a` before, equal to or after `b` (pl-rsort.c)."
function sort_r!(base::AbstractVector, compar::F, arg::A)::Nothing where {F, A}
    sort!(base; lt = (a, b) -> compar(a, b, arg) < 0)       # qsort_r(base, nel, width, compar, arg)
    return nothing
end
