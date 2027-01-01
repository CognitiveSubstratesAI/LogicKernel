# UPSTREAM: swipl-devel packages/xpce/src/rgx/regc_cvec.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c) 1998, 1999 Henry Spencer.  All rights reserved.
#
# S13XPRGX: vectors of characters, ranges and multi-character collating elements. The whole notice is upstream's file
# COPYRIGHT in this directory.

# PORT: regc_cvec.c newcvec
"Allocate a new cvec (regc_cvec.c)."
function newcvec(::Type{C}, nchrs::Int, nranges::Int, nmcces::Int)::cvec{C} where {C}
    chrs = zeros(C, nchrs + nmcces * (MAXMCCE + 1))
    cv = cvec{C}(
        0, nchrs, chrs, 0, nranges, zeros(C, nranges * 2), 0, nmcces, 0, zeros(Int, nmcces)
    )
    return clearcvec(cv)
end

# PORT: regc_cvec.c clearcvec
"Clear a possibly-new cvec. Returns it as convenience (regc_cvec.c)."
function clearcvec(cv::cvec{C})::cvec{C} where {C}
    cv.nchrs = 0
    cv.nmcces = 0
    cv.nmccechrs = 0
    cv.nranges = 0
    fill!(cv.mcces, 0)
    return cv
end

# PORT: regc_cvec.c addchr
"Add a chr to a cvec (regc_cvec.c)."
function addchr(cv::cvec{C}, c::Int)::Nothing where {C}
    cv.chrs[cv.nchrs + 1] = c % C
    cv.nchrs += 1
    return nothing
end

# PORT: regc_cvec.c addrange
"Add a range to a cvec (regc_cvec.c)."
function addrange(cv::cvec{C}, from::Int, to::Int)::Nothing where {C}
    cv.ranges[cv.nranges * 2 + 1] = from % C
    cv.ranges[cv.nranges * 2 + 2] = to % C
    cv.nranges += 1
    return nothing
end

# PORT: regc_cvec.c addmcce
"Add the MCCE `src[startp]` up to, not with, `src[endp]` to a cvec; 0 and 0 are C's two NULLs (regc_cvec.c)."
function addmcce(cv::cvec{C}, src::Vector{C}, startp::Int, endp::Int)::Nothing where {C}
    startp == 0 && endp == 0 && return nothing
    len = endp - startp
    d = cv.chrspace - cv.nmccechrs - len            # the chrs of the MCCEs fill `chrs` from its end
    cv.mcces[cv.nmcces + 1] = d
    cv.nmcces += 1
    for s in startp:(endp - 1)
        cv.chrs[d] = src[s]
        d += 1
    end
    cv.chrs[d] = 0                                  # endmarker
    cv.nmccechrs += len + 1
    return nothing
end

# PORT: regc_cvec.c haschr
"Does a cvec contain this chr (regc_cvec.c)?"
function haschr(cv::cvec, c::Int)::Bool
    for i in 1:(cv.nchrs)
        cv.chrs[i] == c && return true
    end
    for i in 1:(cv.nranges)
        cv.ranges[2i - 1] <= c <= cv.ranges[2i] && return true
    end
    return false
end

# PORT: regc_cvec.c getcvec
"Get a cvec, remembering it as `v.cv` (regc_cvec.c)."
function getcvec(v::vars{C}, nchrs::Int, nranges::Int, nmcces::Int)::cvec{C} where {C}
    cv = v.cv
    if cv !== nothing && nchrs <= cv.chrspace && nranges <= cv.rangespace &&
        nmcces <= cv.mccespace
        return clearcvec(cv)
    end

    cv === nothing || freecvec(cv)
    cv = newcvec(C, nchrs, nranges, nmcces)
    v.cv = cv
    return cv
end

# PORT: regc_cvec.c freecvec
"Free a cvec: nothing to do, the collector does it (regc_cvec.c)."
freecvec(::cvec)::Nothing = nothing
