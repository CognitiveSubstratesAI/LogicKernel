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
# `nested_cmp` (pl-rsort.c:71-74, the locked build's two-argument comparison for `qsort`, `return (*sort_r_compar)(a, b, sort_r_ctx)`)
# is written below as a function of the comparison, the context and the two elements: the two file statics `sort_r_ctx` and
# `sort_r_compar` are module-level mutable state, which tools/lint_globals.jl refuses, so the caller holds them (GAP-W1; before it the
# name was declared equivalent to the closure of `sort_r!`, TAIL5). The GNU build is what `sort_r!` follows; its `lt` calls `nested_cmp`.
# test/core_lang/test_tail5b.jl drives both paths on the same inputs and compares the orders.
# The shim `sort_r_arg_swap` and its `sort_r_data` (ONES, class A) are the one piece independent of the C library's sort.
# The callers in this kernel that sort with `sort_r()` upstream (pl-bisim.c, pl-dict.c) call `sort!`/`sortperm` with the
# comparison inline; this function is the C API for a caller that has a three-argument comparison.

# PORT: pl-rsort.c nested_cmp
# DIVERGES: the statics `sort_r_compar` and `sort_r_ctx` (pl-rsort.c:68-69, set by the locked `sort_r` under `L_SORTR` and read here) are the
# first two arguments, and the elements are Julia values, not `const void *`; the comparison's answer is passed on as it is.
# C compiles it only without `HAVE_QSORT_R` and `HAVE_QSORT_S` (pl-rsort.c:67), which Linux has (cmake/Config.cmake:174), so the pin's Linux build
# has no `nested_cmp`; the function is the one place `sort_r!` calls the comparison.
"The comparison `qsort` is given in the build without `qsort_r`: call the stored comparison with the two elements and the stored context last (pl-rsort.c)."
function nested_cmp(compar::F, ctx::A, a, b) where {F, A}
    return compar(a, b, ctx)                                # (*sort_r_compar)(a, b, sort_r_ctx)
end

# PORT: pl-rsort.c sort_r
# DIVERGES: `base`, `nel` and `width` are a vector (its length and its element type), the comparison gets the two ELEMENTS where
# upstream's gets pointers to them, and its result is an `Int` read by sign (`< 0`: `a` first). The sort is Julia's `sort!`
# (stable: one of the orders `qsort_r` may produce for elements that compare equal; glibc's own is a merge sort when memory allows).
"Sort `base` in place by `compar(a, b, arg)`, a negative, zero or positive result for `a` before, equal to or after `b` (pl-rsort.c)."
function sort_r!(base::AbstractVector, compar::F, arg::A)::Nothing where {F, A}
    sort!(base; lt=(a, b) -> nested_cmp(compar, arg, a, b) < 0)  # qsort_r(base, nel, width, compar, arg)
    return nothing
end

# PORT: pl-rsort.c sort_r_data
# DIVERGES: the two fields are type parameters (the context's type and the comparison's), so the call is not a pointer call.
"What the BSD/MS `qsort_r` hands back to its comparison: the caller's context and the caller's comparison (pl-rsort.c `sort_r_data`)."
struct sort_r_data{A, F}
    arg::A                                              # void *arg
    compar::F                                           # int (*compar)(const void *a1, const void *a2, void *aarg)
end

# PORT: pl-rsort.c sort_r_arg_swap
# DIVERGES: the elements and the context are Julia values, not `void*`; the comparison's `int` is an `Int`.
"""
    sort_r_arg_swap(s, aa, bb) -> Int

The comparison a C library's `qsort_r` calls with its context first: call the caller's `compar` with the two elements and the
caller's context last (pl-rsort.c).
"""
function sort_r_arg_swap(s::sort_r_data{A, F}, aa, bb)::Int where {A, F}
    return s.compar(aa, bb, s.arg)                      # (ss->compar)(aa, bb, ss->arg)
end
