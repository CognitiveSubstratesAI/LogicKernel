# UPSTREAM: swipl-devel packages/xpce/src/rgx/rege_dfa.c @ 5d3ebfc0075c
# UPSTREAM: swipl-devel packages/xpce/src/rgx/regexec.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c) 1998, 1999 Henry Spencer.  All rights reserved.
#
# S13XPRGX: the DFA of a match, built state set by state set while the string is read, with a cache of the sets seen.
# The whole notice is upstream's file COPYRIGHT in this directory.

# PORT: rege_dfa.c longest
"The longest-preferred matching engine: the endpoint, or NOPTR (rege_dfa.c)."
function longest(
    v::exec_vars, d::dfa, start::Int, stop::Int,
    hitstopp::Union{Nothing, Base.RefValue{Bool}}
)::Int
    realstop = stop == v.stop ? stop : stop + 1
    cm = d.cm

    # initialize
    css = initialize(v, d, start)
    cp = start
    hitstopp === nothing || (hitstopp[] = false)

    # startup
    if cp == v.start
        co = d.cnfa.bos[v.eflags & REG_NOTBOL != 0 ? 1 : 2]
    else
        co = GETCOLOR(cm, GETCHR(v, cp - 1))
    end
    ss = miss(v, d, css, co, cp, start)
    ss === nothing && return NOPTR
    css = ss
    css.lastseen = cp

    # main loop; C has it twice, once with the output of REG_FTRACE
    while cp < realstop
        co = GETCOLOR(cm, GETCHR(v, cp))
        ss = d.outsarea[css.outs + co + 1]
        if ss === nothing
            ss = miss(v, d, css, co, cp + 1, start)
            ss === nothing && break                 # NOTE BREAK OUT
        end
        cp += 1
        ss.lastseen = cp
        css = ss
    end

    # shutdown
    if cp == v.stop && stop == v.stop
        hitstopp === nothing || (hitstopp[] = true)
        co = d.cnfa.eos[v.eflags & REG_NOTEOL != 0 ? 1 : 2]
        ss = miss(v, d, css, co, cp, start)
        if ss !== nothing
            # special case:  match ended at eol?
            ss.flags & POSTSTATE != 0 && return cp
            ss.lastseen = cp                        # to be tidy
        end
    end

    # find last match, if any
    post = d.lastpost
    for i in 1:(d.nssused)
        p = d.ssets[i]
        if p.flags & POSTSTATE != 0 && post != p.lastseen &&
            (post == NOPTR || post < p.lastseen)
            post = p.lastseen
        end
    end
    return post != NOPTR ? post - 1 : NOPTR         # found one
end

# PORT: rege_dfa.c shortest
"The shortest-preferred matching engine: the endpoint, or NOPTR (rege_dfa.c)."
function shortest(
    v::exec_vars,
    d::dfa,
    start::Int,
    min::Int,
    max::Int,
    coldp::Union{Nothing, Base.RefValue{Int}},
    hitstopp::Union{Nothing, Base.RefValue{Bool}}
)::Int
    realmin = min == v.stop ? min : min + 1
    realmax = max == v.stop ? max : max + 1
    cm = d.cm

    # initialize
    css = initialize(v, d, start)
    cp = start
    hitstopp === nothing || (hitstopp[] = false)

    # startup
    if cp == v.start
        co = d.cnfa.bos[v.eflags & REG_NOTBOL != 0 ? 1 : 2]
    else
        co = GETCOLOR(cm, GETCHR(v, cp - 1))
    end
    ss = miss(v, d, css, co, cp, start)
    ss === nothing && return NOPTR
    css = ss
    css.lastseen = cp

    # main loop; C has it twice, once with the output of REG_FTRACE
    while cp < realmax
        co = GETCOLOR(cm, GETCHR(v, cp))
        ss = d.outsarea[css.outs + co + 1]
        if ss === nothing
            ss = miss(v, d, css, co, cp + 1, start)
            ss === nothing && break                 # NOTE BREAK OUT
        end
        cp += 1
        ss.lastseen = cp
        css = ss
        ss.flags & POSTSTATE != 0 && cp >= realmin && break     # NOTE BREAK OUT
    end

    ss === nothing && return NOPTR

    coldp === nothing || (coldp[] = lastcold(v, d)) # report last no-progress state set, if any

    if ss.flags & POSTSTATE != 0 && cp > min
        cp -= 1
    elseif cp == v.stop && max == v.stop
        co = d.cnfa.eos[v.eflags & REG_NOTEOL != 0 ? 1 : 2]
        ss = miss(v, d, css, co, cp, start)
        # match might have ended at eol
        if (ss === nothing || ss.flags & POSTSTATE == 0) && hitstopp !== nothing
            hitstopp[] = true
        end
    end

    (ss === nothing || ss.flags & POSTSTATE == 0) && return NOPTR

    return cp
end

# PORT: rege_dfa.c lastcold
"Determine the last point at which no progress had been made (rege_dfa.c)."
function lastcold(v::exec_vars, d::dfa)::Int
    nopr = d.lastnopr
    nopr == NOPTR && (nopr = v.start)
    for i in 1:(d.nssused)
        ss = d.ssets[i]
        ss.flags & NOPROGRESS != 0 && nopr < ss.lastseen && (nopr = ss.lastseen)
    end
    return nopr
end

# PORT: rege_dfa.c newdfa
"Set up a fresh DFA (rege_dfa.c)."
function newdfa(v::exec_vars, cnfa::cnfa, cm::colormap{C, V})::dfa{C, V} where {C, V}
    nss = cnfa.nstates * 2
    wordsper = (cnfa.nstates + UBITS - 1) ÷ UBITS
    nssets = v.eflags & REG_SMALL != 0 ? 7 : nss
    nareas = max(nss, nssets)

    return dfa{C, V}(
        nssets,
        0,
        cnfa.nstates,
        cnfa.ncolors,
        wordsper,
        sset[],
        zeros(UInt32, (nareas + WORK) * wordsper),
        nareas * wordsper,
        Union{Nothing, sset}[nothing for _ in 1:(nareas * cnfa.ncolors)],
        fill(arcp{sset}(nothing, WHITE), nareas * cnfa.ncolors),
        cnfa,
        cm,
        NOPTR,
        NOPTR,
        1
    )
end

# PORT: rege_dfa.c hash
"""
Construct a hash code for the bitvector of `n` words at the offset `off` of `uv`. There are probably better ways, but
they're more expensive (rege_dfa.c).
"""
function hash(uv::Vector{UInt32}, off::Int, n::Int)::UInt32
    h = zero(UInt32)
    for i in 1:n
        h ⊻= uv[off + i]
    end
    return h
end

# PORT: regexec.c HIT
"Is `ss` the state set whose bitvector is the work area of `d`, with the hash `h` (regexec.c)?"
function HIT(d::dfa, h::UInt32, ss::sset)::Bool
    ss.hash == h || return false
    for i in 1:(d.wordsper)
        d.statesarea[d.work + i] == d.statesarea[ss.states + i] || return false
    end
    return true
end

# PORT: rege_dfa.c initialize
"Hand-craft a cache entry for startup, otherwise get ready (rege_dfa.c)."
function initialize(v::exec_vars, d::dfa, start::Int)::sset
    # is previous one still there?
    if d.nssused > 0 && d.ssets[1].flags & STARTER != 0
        ss = d.ssets[1]
    else                                            # no, must (re)build it
        ss = getvacant(v, d, start, start)
        for i in 1:(d.wordsper)
            d.statesarea[ss.states + i] = 0
        end
        BSET(d.statesarea, ss.states, d.cnfa.pre)
        ss.hash = hash(d.statesarea, ss.states, d.wordsper)
        ss.flags = STARTER | LOCKED | NOPROGRESS
        # lastseen dealt with below
    end

    for i in 1:(d.nssused)
        d.ssets[i].lastseen = NOPTR
    end
    ss.lastseen = start                             # maybe untrue, but harmless
    d.lastpost = NOPTR
    d.lastnopr = NOPTR
    return ss
end

# PORT: rege_dfa.c miss
"Handle a cache miss: the state set after `css` on the color `co`, or `nothing` for the empty set (rege_dfa.c)."
function miss(
    v::exec_vars, d::dfa, css::sset, co::pcolor, cp::Int, start::Int
)::Union{Nothing, sset}
    cnfa = d.cnfa
    area = d.statesarea

    # for convenience, we can be called even if it might not be a miss
    known = d.outsarea[css.outs + co + 1]
    known !== nothing && return known

    # first, what set of states would we end up in?
    for i in 1:(d.wordsper)
        area[d.work + i] = 0
    end
    ispost = false
    noprogress = true
    gotstate = false
    for i in 0:(d.nstates - 1)
        ISBSET(area, css.states, i) || continue
        c = cnfa.states[i + 1] + 1
        while true
            ca = cnfa.arcs[c]
            ca.co == COLORLESS && break
            if ca.co == co
                BSET(area, d.work, ca.to)
                gotstate = true
                ca.to == cnfa.post && (ispost = true)
                cnfa.arcs[cnfa.states[ca.to + 1]].co == 0 && (noprogress = false)
            end
            c += 1
        end
    end
    dolacons = gotstate && cnfa.flags & HASLACONS != 0
    sawlacons = false
    while dolacons                                  # transitive closure
        dolacons = false
        for i in 0:(d.nstates - 1)
            ISBSET(area, d.work, i) || continue
            c = cnfa.states[i + 1]
            while true
                c += 1
                ca = cnfa.arcs[c]
                ca.co == COLORLESS && break
                ca.co <= cnfa.ncolors && continue   # NOTE CONTINUE
                sawlacons = true
                ISBSET(area, d.work, ca.to) && continue         # NOTE CONTINUE
                lacon(v, cnfa, cp, ca.co) || continue           # NOTE CONTINUE
                BSET(area, d.work, ca.to)
                dolacons = true
                ca.to == cnfa.post && (ispost = true)
                cnfa.arcs[cnfa.states[ca.to + 1]].co == 0 && (noprogress = false)
            end
        end
    end
    gotstate || return nothing
    h = hash(area, d.work, d.wordsper)

    # next, is that in the cache?
    p = nothing
    for i in 1:(d.nssused)
        if HIT(d, h, d.ssets[i])
            p = d.ssets[i]
            break                                   # NOTE BREAK OUT
        end
    end
    if p === nothing                                # nope, need a new cache entry
        p = getvacant(v, d, cp, start)
        for i in 1:(d.wordsper)
            area[p.states + i] = area[d.work + i]
        end
        p.hash = h
        p.flags = ispost ? POSTSTATE : 0
        noprogress && (p.flags |= NOPROGRESS)
        # lastseen to be dealt with by caller
    end

    if !sawlacons                                   # lookahead conds. always cache miss
        d.outsarea[css.outs + co + 1] = p
        d.incarea[css.inchain + co + 1] = p.ins
        p.ins = arcp{sset}(css, co % color)
    end

    return p
end

# PORT: rege_dfa.c lacon
"Lookahead-constraint checker for miss(): is the constraint satisfied (rege_dfa.c)?"
function lacon(v::exec_vars, pcnfa::cnfa, cp::Int, co::pcolor)::Bool
    n = co - pcnfa.ncolors
    sub = v.g.lacons[n + 1]
    d = newdfa(v, sub.cnfa, v.g.cmap)
    end_ = longest(v, d, cp, v.stop, nothing)
    return sub.subno != 0 ? end_ != NOPTR : end_ == NOPTR
end

# PORT: rege_dfa.c getvacant
"""
Get a vacant state set. This routine clears out the inarcs and outarcs, but does not otherwise clear the innards of the
state set -- that's up to the caller (rege_dfa.c).
"""
function getvacant(v::exec_vars, d::dfa, cp::Int, start::Int)::sset
    none = arcp{sset}(nothing, WHITE)
    ss = pickss(v, d, cp, start)

    # clear out its inarcs, including self-referential ones
    ap = ss.ins
    p = ap.ss
    while p !== nothing
        co = ap.co
        d.outsarea[p.outs + co + 1] = nothing
        ap = d.incarea[p.inchain + co + 1]
        d.incarea[p.inchain + co + 1] = none        # paranoia
        p = ap.ss
    end
    ss.ins = none

    # take it off the inarc chains of the ssets reached by its outarcs
    for i in 0:(d.ncolors - 1)
        p = d.outsarea[ss.outs + i + 1]
        p === nothing && continue                   # NOTE CONTINUE
        if p.ins.ss === ss && p.ins.co == i
            p.ins = d.incarea[ss.inchain + i + 1]
        else
            lastap = none
            ap = p.ins
            q = ap.ss
            while q !== nothing && !(q === ss && ap.co == i)
                lastap = ap
                ap = d.incarea[q.inchain + ap.co + 1]
                q = ap.ss
            end
            d.incarea[(lastap.ss::sset).inchain + lastap.co + 1] = d.incarea[ss.inchain + i + 1]
        end
        d.outsarea[ss.outs + i + 1] = nothing
        d.incarea[ss.inchain + i + 1] = none
    end

    # if ss was a success state, may need to remember location
    if ss.flags & POSTSTATE != 0 &&
        ss.lastseen != d.lastpost &&
        (d.lastpost == NOPTR || d.lastpost < ss.lastseen)
        d.lastpost = ss.lastseen
    end

    # likewise for a no-progress state
    if ss.flags & NOPROGRESS != 0 &&
        ss.lastseen != d.lastnopr &&
        (d.lastnopr == NOPTR || d.lastnopr < ss.lastseen)
        d.lastnopr = ss.lastseen
    end

    return ss
end

# PORT: rege_dfa.c pickss
"Pick the next stateset to be used (rege_dfa.c)."
function pickss(v::exec_vars, d::dfa, cp::Int, start::Int)::sset
    # shortcut for cases where cache isn't full
    if d.nssused < d.nssets
        i = d.nssused
        d.nssused += 1
        # set up innards; the areas are clear from newdfa
        ss = sset(i * d.wordsper, i * d.ncolors, i * d.ncolors)
        push!(d.ssets, ss)
        return ss
    end

    # look for oldest, or old enough anyway
    if cp - start > d.nssets * 2 ÷ 3                # oldest 33% are expendable
        ancient = cp - d.nssets * 2 ÷ 3
    else
        ancient = start
    end
    search = d.search
    for i in Iterators.flatten((search:(d.nssets), 1:(search - 1)))
        ss = d.ssets[i]
        if (ss.lastseen == NOPTR || ss.lastseen < ancient) && ss.flags & LOCKED == 0
            d.search = i + 1
            return ss
        end
    end

    # nobody's old enough?!? -- something's really wrong
    ERR(v, REG_ASSERT)
    return d.ssets[1]
end
