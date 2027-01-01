# ORIGINAL: the scope of the two C translation units of packages/xpce/src/rgx (regcomp.c, regexec.c). Their functions are
# `static` in C and carry names as `fill`, `push`, `range`, `next`; a Julia file has no static names, so the engine is a
# module of its own.
#
# S13XPRGX: Henry Spencer's regular expression engine (advanced regular expressions) as xpce uses it. It needs nothing of
# the kernel and nothing else of xpce. The licence of the engine is upstream's file COPYRIGHT next to this one.
#
# Conventions of the port, valid in every file here (each a forced difference, so not repeated per function):
#   * memory: the collector owns every record; a `free...` function keeps what it does to the chains and drops the FREE
#     call; MALLOC and REALLOC do not fail, so their `REG_ESPACE` arms have no Julia form.
#   * a pointer into a vector of characters is that vector and an index into it.
#   * `chr` is a type parameter `C` (`charA` or `charW`) where C compiles the file twice (REG_WIDE).
#   * C's `int`, `size_t` and `long` are `Int`; the types whose width the logic uses (`color`, `chr`, `uchr`) keep theirs.
#   * a macro that returns from its caller (`NOERR()`, `CNOERR()`) is written out as `ISERR(v) && return ...`.
#   * REG_DEBUG is off in xpce's build: FDEBUG and MDEBUG have no Julia form, nor have the `FILE *` arguments that are
#     then always NULL, nor `assert` (regguts.h sets NDEBUG). For the same reason these functions are not here:
#     dumpcolors, fillcheck, dumpchr (regc_color.c), ch (regc_lex.c), dumpnfa, whose body is empty then, dumpstate, dumparcs,
#     dumprarcs, dumparc, dumpcnfa, dumpcstate (regc_nfa.c), dump, dumpst, stdump and stid (regcomp.c).
#   * three functions only free and are not here: cmtreefree (regc_color.c), destroystate (regc_nfa.c), freedfa (rege_dfa.c).
#   * `begin` and `end` are keywords: the names are `begin_` and `end_`.
"""
    rgx

xpce's copy of Henry Spencer's regular expressions (swipl-devel `packages/xpce/src/rgx`), in a module of its own.
"""
module rgx

include("regcustom.jl")     # regcustom.h, regtypes.h — the character types
include("regex.jl")         # regex.h — the interface: flags, error codes, regex_t
include("regguts.jl")       # regguts.h — the internal records
include("regcomp.jl")       # regcomp.c and the regc_*.c it includes, regcompA.c, regcompW.c
include("regexec.jl")       # regexec.c and the rege_dfa.c it includes, regexecA.c, regexecW.c
include("regerror.jl")      # regerror.c, regerrs.h
include("regfree.jl")       # regfree.c
# regfronts.c (the interface for 0-terminated strings) is not in the build of xpce (cmake/XPCESources.cmake, RGX_SRC) and
# not ported: its regcomp and regexec call `re_comp` and `re_exec`, which no file of this directory defines. test.c, a program that
# tries the engine by hand (mkwide, fetch, GETCHR, main), is in no build either. RGX_SRC names
# regcompW.c and regexecW.c only; regcompA.c and regexecA.c, the same sources for `charA`, are here all the same (re_compileA, re_execA).

end
