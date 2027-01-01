# UPSTREAM: swipl-devel packages/xpce/src/rgx/regfree.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c) 1998, 1999 Henry Spencer.  All rights reserved.
#
# S13XPRGX: the free of a compiled regular expression. The whole notice is upstream's file COPYRIGHT in this directory.
#
# You might think that this could be incorporated into regcomp.jl, and that would be a reasonable idea... except that this
# is a generic function (with a generic name), applicable to all compiled REs regardless of the size of their characters,
# whereas the stuff in regcomp.c gets compiled once per character size.

# PORT: regfree.c regfree as re_free
"Free an RE (generic function, punts to RE-specific function). Ignoring invocation with `nothing` is a convenience (regfree.c)."
function re_free(re::Union{Nothing, regex})::Nothing
    re === nothing && return nothing
    f = re.re_fns
    f === nothing && return nothing                 # never compiled, or freed: C's caller must not do that
    f.free(re)
    return nothing
end
