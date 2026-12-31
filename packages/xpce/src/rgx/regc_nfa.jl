# UPSTREAM: swipl-devel packages/xpce/src/rgx/regc_nfa.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c) 1998, 1999 Henry Spencer.  All rights reserved.
#
# S13XPRGX: the NFA: its states and arcs, the copies of parts of it, its optimization and its compact form. The whole
# notice is upstream's file COPYRIGHT in this directory.
#
# One or two things that technically ought to be in here are actually in regc_color.jl, thanks to some incestuous
# relationships in the color chains.

# PORT: regc_nfa.c NISERR
"Has the compilation that owns `nfa` seen an error (regc_nfa.c)?"
NISERR(nfa::nfa)::Bool = VISERR(nfa.v)

# PORT: regc_nfa.c newnfa
"Set up an NFA; `nothing` on error (regc_nfa.c)."
function newnfa(
    v::vars{C}, cm::colormap{C, vars{C}}, parent::Union{Nothing, nfa{C, vars{C}}}
)::Union{Nothing, nfa{C, vars{C}}} where {C}
    n = nfa{C, vars{C}}()

    n.states = nothing
    n.slast = nothing
    n.free = nothing
    n.nstates = 0
    n.cm = cm
    n.v = v
    n.bos = color[COLORLESS, COLORLESS]
    n.eos = color[COLORLESS, COLORLESS]
    n.post = newfstate(n, '@')                      # number 0
    n.pre = newfstate(n, '>')                       # number 1
    n.parent = parent

    n.init = newstate(n)                            # may become invalid later
    n.final = newstate(n)
    if ISERR(v)
        freenfa(n)
        return nothing
    end
    rainbow(n, n.cm, PLAIN, COLORLESS, n.pre, n.init)
    newarc(n, '^', 1, n.pre, n.init)
    newarc(n, '^', 0, n.pre, n.init)
    rainbow(n, n.cm, PLAIN, COLORLESS, n.final, n.post)
    newarc(n, '$', 1, n.final, n.post)
    newarc(n, '$', 0, n.final, n.post)

    if ISERR(v)
        freenfa(n)
        return nothing
    end
    return n
end

# PORT: regc_nfa.c freenfa
# DIVERGES: C frees each state and its batches of arcs here (`destroystate`); the collector does.
"Free an entire NFA (regc_nfa.c)."
function freenfa(nfa::nfa)::Nothing
    nfa.states = nothing
    nfa.free = nothing
    nfa.slast = nothing
    nfa.nstates = -1
    return nothing
end

# PORT: regc_nfa.c newstate
"Allocate an NFA state, with zero flag value (regc_nfa.c)."
function newstate(nfa::nfa)::state
    s = nfa.free
    if s !== nothing
        nfa.free = s.next
    else
        s = state()
    end

    s.no = nfa.nstates
    nfa.nstates += 1
    s.flag = '\0'
    nfa.states === nothing && (nfa.states = s)
    s.nins = 0
    s.ins = nothing
    s.nouts = 0
    s.outs = nothing
    s.tmp = nothing
    s.next = nothing
    slast = nfa.slast
    slast === nothing || (slast.next = s)
    s.prev = slast
    nfa.slast = s
    return s
end

# PORT: regc_nfa.c newfstate
"Allocate an NFA state with a specified flag value (regc_nfa.c)."
function newfstate(nfa::nfa, flag::Char)::state
    s = newstate(nfa)
    s.flag = flag
    return s
end

# PORT: regc_nfa.c dropstate
"Delete a state's inarcs and outarcs and free it (regc_nfa.c)."
function dropstate(nfa::nfa, s::state)::Nothing
    a = s.ins
    while a !== nothing
        freearc(nfa, a)
        a = s.ins
    end
    a = s.outs
    while a !== nothing
        freearc(nfa, a)
        a = s.outs
    end
    freestate(nfa, s)
    return nothing
end

# PORT: regc_nfa.c freestate
"Free a state, which has no in-arcs or out-arcs (regc_nfa.c)."
function freestate(nfa::nfa, s::state)::Nothing
    s.no = FREESTATE
    s.flag = '\0'
    next = s.next
    prev = s.prev
    if next !== nothing
        next.prev = prev
    else
        nfa.slast = prev
    end
    if prev !== nothing
        prev.next = next
    else
        nfa.states = next
    end
    s.prev = nothing
    s.next = nfa.free                               # don't delete it, put it on the free list
    nfa.free = s
    return nothing
end

# PORT: regc_nfa.c newarc
"Set up a new arc within an NFA (regc_nfa.c)."
function newarc(nfa::nfa, t::Char, co::pcolor, from::state, to::state)::Nothing
    # check for duplicates
    a = from.outs
    while a !== nothing
        a.to === to && a.co == co && a.type == t && return nothing
        a = a.outchain
    end

    a = allocarc(nfa, from)
    NISERR(nfa) && return nothing

    a.type = t
    a.co = co % color
    a.to = to
    a.from = from

    # Put the new arc on the beginning, not the end, of the chains. Not only is this easier, it has the very useful side
    # effect that deleting the most-recently-added arc is the cheapest case rather than the most expensive one.
    a.inchain = to.ins
    to.ins = a
    a.outchain = from.outs
    from.outs = a

    from.nouts += 1
    to.nins += 1

    COLORED(a) && nfa.parent === nothing && colorchain(nfa.cm, a)
    return nothing
end

# PORT: regc_nfa.c allocarc
# DIVERGES: C allocates arcs in batches of ten and hands them out one by one; here each new arc is its own allocation.
# A freed arc is reused first, as in C.
"Allocate a new out-arc within a state (regc_nfa.c)."
function allocarc(nfa::nfa, s::state)::arc{state}
    a = s.free
    a === nothing && return arc{state}()
    s.free = a.outchain
    return a
end

# PORT: regc_nfa.c freearc
"Free an arc (regc_nfa.c)."
function freearc(nfa::nfa, victim::arc{state})::Nothing
    from = victim.from
    to = victim.to

    # take it off color chain if necessary
    COLORED(victim) && nfa.parent === nothing && uncolorchain(nfa.cm, victim)

    # take it off source's out-chain
    a = from.outs
    if a === victim                                 # simple case:  first in chain
        from.outs = victim.outchain
    else
        while a !== nothing && a.outchain !== victim
            a = a.outchain
        end
        (a::arc{state}).outchain = victim.outchain
    end
    from.nouts -= 1

    # take it off target's in-chain
    a = to.ins
    if a === victim                                 # simple case:  first in chain
        to.ins = victim.inchain
    else
        while a !== nothing && a.inchain !== victim
            a = a.inchain
        end
        (a::arc{state}).inchain = victim.inchain
    end
    to.nins -= 1

    # clean up and place on free list; C also clears `from` and `to` ("precautions..."), which have no null here
    victim.type = ARCFREE
    victim.inchain = nothing
    victim.outchain = from.free
    from.free = victim
    return nothing
end

# PORT: regc_nfa.c findarc
"""
Find an arc, if any, from given source with given type and color. If there is more than one such arc, the result is
random (regc_nfa.c).
"""
function findarc(s::state, type::Char, co::pcolor)::Union{Nothing, arc{state}}
    a = s.outs
    while a !== nothing
        a.type == type && a.co == co && return a
        a = a.outchain
    end
    return nothing
end

# PORT: regc_nfa.c cparc
"Allocate a new arc within an NFA, copying details from the old one (regc_nfa.c)."
cparc(nfa::nfa, oa::arc{state}, from::state, to::state)::Nothing =
    newarc(nfa, oa.type, oa.co, from, to)

# PORT: regc_nfa.c moveins
"""
Move all in arcs of a state to another state. You might think this could be done better by just updating the existing
arcs, and you would be right if it weren't for the desire for duplicate suppression, which makes it easier to just make
new ones to exploit the suppression built into newarc (regc_nfa.c).
"""
function moveins(nfa::nfa, old::state, new::state)::Nothing
    a = old.ins
    while a !== nothing
        cparc(nfa, a, a.from, new)
        freearc(nfa, a)
        a = old.ins
    end
    return nothing
end

# PORT: regc_nfa.c copyins
"Copy all in arcs of a state to another state (regc_nfa.c)."
function copyins(nfa::nfa, old::state, new::state)::Nothing
    a = old.ins
    while a !== nothing
        cparc(nfa, a, a.from, new)
        a = a.inchain
    end
    return nothing
end

# PORT: regc_nfa.c moveouts
"Move all out arcs of a state to another state (regc_nfa.c)."
function moveouts(nfa::nfa, old::state, new::state)::Nothing
    a = old.outs
    while a !== nothing
        cparc(nfa, a, new, a.to)
        freearc(nfa, a)
        a = old.outs
    end
    return nothing
end

# PORT: regc_nfa.c copyouts
"Copy all out arcs of a state to another state (regc_nfa.c)."
function copyouts(nfa::nfa, old::state, new::state)::Nothing
    a = old.outs
    while a !== nothing
        cparc(nfa, a, new, a.to)
        a = a.outchain
    end
    return nothing
end

# PORT: regc_nfa.c cloneouts
"Copy out arcs of a state to another state pair, modifying type (regc_nfa.c)."
function cloneouts(nfa::nfa, old::state, from::state, to::state, type::Char)::Nothing
    a = old.outs
    while a !== nothing
        newarc(nfa, type, a.co, from, to)
        a = a.outchain
    end
    return nothing
end

# PORT: regc_nfa.c delsub
"""
Delete a sub-NFA, updating subre pointers if necessary. This uses a recursive traversal of the sub-NFA, marking
already-seen states using their tmp pointer (regc_nfa.c).
"""
function delsub(nfa::nfa, lp::state, rp::state)::Nothing
    rp.tmp = rp                                     # mark end

    deltraverse(nfa, lp, lp)

    rp.tmp = nothing                                # unmark end
    lp.tmp = nothing                                # and begin, marked by deltraverse
    return nothing
end

# PORT: regc_nfa.c deltraverse
"""
The recursive heart of delsub. This routine's basic job is to destroy all out-arcs of the state (regc_nfa.c).
"""
function deltraverse(nfa::nfa, leftend::state, s::state)::Nothing
    s.nouts == 0 && return nothing                  # nothing to do
    s.tmp === nothing || return nothing             # already in progress

    s.tmp = s                                       # mark as in progress

    a = s.outs
    while a !== nothing
        to = a.to
        deltraverse(nfa, leftend, to)
        freearc(nfa, a)
        to.nins == 0 && to.tmp === nothing && freestate(nfa, to)
        a = s.outs
    end

    s.tmp = nothing                                 # we're done here
    return nothing
end

# PORT: regc_nfa.c dupnfa
"""
Duplicate a sub-NFA. Another recursive traversal, this time using tmp to point to duplicates as well as mark
already-seen states.  (You knew there was a reason why it's a state pointer, didn't you? :-)) (regc_nfa.c)
"""
function dupnfa(nfa::nfa, start::state, stop::state, from::state, to::state)::Nothing
    if start === stop
        newarc(nfa, EMPTY, 0, from, to)
        return nothing
    end

    stop.tmp = to
    duptraverse(nfa, start, from)
    # done, except for clearing out the tmp pointers

    stop.tmp = nothing
    cleartraverse(nfa, start)
    return nothing
end

# PORT: regc_nfa.c duptraverse
"The recursive heart of dupnfa; `stmp` is the duplicate of `s`, or `nothing` to make one (regc_nfa.c)."
function duptraverse(nfa::nfa, s::state, stmp::Union{Nothing, state})::Nothing
    s.tmp === nothing || return nothing             # already done

    dup = stmp === nothing ? newstate(nfa) : stmp
    s.tmp = dup

    a = s.outs
    while a !== nothing && !NISERR(nfa)
        duptraverse(nfa, a.to, nothing)
        cparc(nfa, a, dup, a.to.tmp::state)
        a = a.outchain
    end
    return nothing
end

# PORT: regc_nfa.c cleartraverse
"Recursive cleanup for algorithms that leave tmp ptrs set (regc_nfa.c)."
function cleartraverse(nfa::nfa, s::state)::Nothing
    s.tmp === nothing && return nothing
    s.tmp = nothing

    a = s.outs
    while a !== nothing
        cleartraverse(nfa, a.to)
        a = a.outchain
    end
    return nothing
end

# PORT: regc_nfa.c specialcolors
"Fill in special colors for an NFA (regc_nfa.c)."
function specialcolors(nfa::nfa)::Nothing
    # false colors for BOS, BOL, EOS, EOL
    parent = nfa.parent
    if parent === nothing
        nfa.bos[1] = pseudocolor(nfa.cm)
        nfa.bos[2] = pseudocolor(nfa.cm)
        nfa.eos[1] = pseudocolor(nfa.cm)
        nfa.eos[2] = pseudocolor(nfa.cm)
    else
        nfa.bos[1] = parent.bos[1]
        nfa.bos[2] = parent.bos[2]
        nfa.eos[1] = parent.eos[1]
        nfa.eos[2] = parent.eos[2]
    end
    return nothing
end

# PORT: regc_nfa.c optimize
"Optimize an NFA; the re_info bits (regc_nfa.c)."
function optimize(nfa::nfa)::Int
    cleanup(nfa)                                    # may simplify situation
    fixempties(nfa)                                 # get rid of EMPTY arcs
    pullback(nfa)                                   # pull back constraints backward
    pushfwd(nfa)                                    # push fwd constraints forward
    cleanup(nfa)                                    # final tidying
    return analyze(nfa)                             # and analysis
end

# PORT: regc_nfa.c pullback
"Pull back constraints backward to (with luck) eliminate them (regc_nfa.c)."
function pullback(nfa::nfa)::Nothing
    # find and pull until there are no more
    while true
        progress = false
        s = nfa.states
        while s !== nothing && !NISERR(nfa)
            nexts = s.next
            a = s.outs
            while a !== nothing && !NISERR(nfa)
                nexta = a.outchain
                if a.type == '^' || a.type == BEHIND
                    pull(nfa, a) && (progress = true)
                end
                a = nexta
            end
            s = nexts
        end
        (progress && !NISERR(nfa)) || break
    end
    NISERR(nfa) && return nothing

    a = nfa.pre.outs
    while a !== nothing
        nexta = a.outchain
        if a.type == '^'
            newarc(nfa, PLAIN, nfa.bos[a.co + 1], a.from, a.to)
            freearc(nfa, a)
        end
        a = nexta
    end
    return nothing
end

# PORT: regc_nfa.c pull
"""
Pull a back constraint backward past its source state; could it be done? A significant property of this function is that
it deletes at most one state -- the constraint's from state -- and only if the constraint was that state's last outarc
(regc_nfa.c).
"""
function pull(nfa::nfa, con::arc{state})::Bool
    from = con.from
    to = con.to

    if from === to                                  # circular constraint is pointless
        freearc(nfa, con)
        return true
    end
    from.flag == '\0' || return false               # can't pull back beyond start
    if from.nins == 0                               # unreachable
        freearc(nfa, con)
        return true
    end

    # first, clone from state if necessary to avoid other outarcs
    if from.nouts > 1
        s = newstate(nfa)
        NISERR(nfa) && return false
        copyins(nfa, from, s)                       # duplicate inarcs
        cparc(nfa, con, s, to)                      # move constraint arc
        freearc(nfa, con)
        from = s
        con = from.outs::arc{state}
    end

    # propagate the constraint into the from state's inarcs
    a = from.ins
    while a !== nothing
        nexta = a.inchain
        what = combine(con, a)
        if what == INCOMPATIBLE                     # destroy the arc
            freearc(nfa, a)
        elseif what == SATISFIED                    # no action needed
        elseif what == COMPATIBLE                   # swap the two arcs, more or less
            s = newstate(nfa)
            NISERR(nfa) && return false
            cparc(nfa, a, s, to)                    # anticipate move
            cparc(nfa, con, a.from, s)
            NISERR(nfa) && return false
            freearc(nfa, a)
        end
        a = nexta
    end

    # remaining inarcs, if any, incorporate the constraint
    moveins(nfa, from, to)
    dropstate(nfa, from)                            # will free the constraint
    return true
end

# PORT: regc_nfa.c pushfwd
"Push forward constraints forward to (with luck) eliminate them (regc_nfa.c)."
function pushfwd(nfa::nfa)::Nothing
    # find and push until there are no more
    while true
        progress = false
        s = nfa.states
        while s !== nothing && !NISERR(nfa)
            nexts = s.next
            a = s.ins
            while a !== nothing && !NISERR(nfa)
                nexta = a.inchain
                if a.type == '$' || a.type == AHEAD
                    push(nfa, a) && (progress = true)
                end
                a = nexta
            end
            s = nexts
        end
        (progress && !NISERR(nfa)) || break
    end
    NISERR(nfa) && return nothing

    a = nfa.post.ins
    while a !== nothing
        nexta = a.inchain
        if a.type == '$'
            newarc(nfa, PLAIN, nfa.eos[a.co + 1], a.from, a.to)
            freearc(nfa, a)
        end
        a = nexta
    end
    return nothing
end

# PORT: regc_nfa.c push
"""
Push a forward constraint forward past its destination state; could it be done? A significant property of this function
is that it deletes at most one state -- the constraint's to state -- and only if the constraint was that state's last
inarc (regc_nfa.c).
"""
function push(nfa::nfa, con::arc{state})::Bool
    from = con.from
    to = con.to

    if to === from                                  # circular constraint is pointless
        freearc(nfa, con)
        return true
    end
    to.flag == '\0' || return false                 # can't push forward beyond end
    if to.nouts == 0                                # dead end
        freearc(nfa, con)
        return true
    end

    # first, clone to state if necessary to avoid other inarcs
    if to.nins > 1
        s = newstate(nfa)
        NISERR(nfa) && return false
        copyouts(nfa, to, s)                        # duplicate outarcs
        cparc(nfa, con, from, s)                    # move constraint
        freearc(nfa, con)
        to = s
        con = to.ins::arc{state}
    end

    # propagate the constraint into the to state's outarcs
    a = to.outs
    while a !== nothing
        nexta = a.outchain
        what = combine(con, a)
        if what == INCOMPATIBLE                     # destroy the arc
            freearc(nfa, a)
        elseif what == SATISFIED                    # no action needed
        elseif what == COMPATIBLE                   # swap the two arcs, more or less
            s = newstate(nfa)
            NISERR(nfa) && return false
            cparc(nfa, con, s, a.to)                # anticipate move
            cparc(nfa, a, from, s)
            NISERR(nfa) && return false
            freearc(nfa, a)
        end
        a = nexta
    end

    # remaining outarcs, if any, incorporate the constraint
    moveouts(nfa, to, from)
    dropstate(nfa, to)                              # will free the constraint
    return true
end

# PORT: regc_nfa.c INCOMPATIBLE
# What `combine` answers, one constant per #define.
const INCOMPATIBLE = 1                              # destroys arc
const SATISFIED = 2                                 # constraint satisfied
const COMPATIBLE = 3                                # compatible but not satisfied yet

# PORT: regc_nfa.c combine
"The constraint `con` lands on the arc `a`: what happens (regc_nfa.c)?"
function combine(con::arc{state}, a::arc{state})::Int
    ct = con.type
    at = a.type
    if at == PLAIN
        # newlines are handled separately
        (ct == '^' || ct == '$') && return INCOMPATIBLE
        # color constraints meet colors
        if ct == AHEAD || ct == BEHIND
            return con.co == a.co ? SATISFIED : INCOMPATIBLE
        end
    elseif ct == at && (ct == '^' || ct == '$' || ct == AHEAD || ct == BEHIND)
        # collision, similar constraints; the same color is true duplication
        return con.co == a.co ? SATISFIED : INCOMPATIBLE
    elseif (ct == '^' && at == BEHIND) ||
        (ct == BEHIND && at == '^') ||
        (ct == '$' && at == AHEAD) ||
        (ct == AHEAD && at == '$')
        # collision, dissimilar constraints
        return INCOMPATIBLE
    elseif ct == '^' || ct == BEHIND
        # constraints passing each other
        (at == '$' || at == AHEAD || at == LACON) && return COMPATIBLE
    elseif ct == '$' || ct == AHEAD
        (at == '^' || at == BEHIND || at == LACON) && return COMPATIBLE
    end
    return INCOMPATIBLE                             # not reached
end

# PORT: regc_nfa.c fixempties
"Get rid of EMPTY arcs (regc_nfa.c)."
function fixempties(nfa::nfa)::Nothing
    # find and eliminate empties until there are no more
    while true
        progress = false
        s = nfa.states
        while s !== nothing && !NISERR(nfa)
            nexts = s.next
            a = s.outs
            while a !== nothing && !NISERR(nfa)
                nexta = a.outchain
                a.type == EMPTY && unempty(nfa, a) && (progress = true)
                a = nexta
            end
            s = nexts
        end
        (progress && !NISERR(nfa)) || break
    end
    return nothing
end

# PORT: regc_nfa.c unempty
"""
Optimize out an EMPTY arc, if possible; could it be done? Actually, as it stands this function always succeeds, but the
return value is kept with an eye on possible future changes (regc_nfa.c).
"""
function unempty(nfa::nfa, a::arc{state})::Bool
    from = a.from
    to = a.to

    if from === to                                  # vacuous loop
        freearc(nfa, a)
        return true
    end

    # decide which end to work on
    usefrom = true                                  # default:  attack from
    if from.nouts > to.nins
        usefrom = false
    elseif from.nouts == to.nins
        # decide on secondary issue:  move/copy fewest arcs
        from.nins > to.nouts && (usefrom = false)
    end

    freearc(nfa, a)
    if usefrom
        if from.nouts == 0
            # was the state's only outarc
            moveins(nfa, from, to)
            freestate(nfa, from)
        else
            copyins(nfa, from, to)
        end
    else
        if to.nins == 0
            # was the state's only inarc
            moveouts(nfa, to, from)
            freestate(nfa, to)
        else
            copyouts(nfa, to, from)
        end
    end
    return true
end

# PORT: regc_nfa.c cleanup
"Clean up the NFA after optimizations (regc_nfa.c)."
function cleanup(nfa::nfa)::Nothing
    # clear out unreachable or dead-end states
    # use pre to mark reachable, then post to mark can-reach-post
    markreachable(nfa, nfa.pre, nothing, nfa.pre)
    markcanreach(nfa, nfa.post, nfa.pre, nfa.post)
    s = nfa.states
    while s !== nothing
        nexts = s.next
        s.tmp !== nfa.post && s.flag == '\0' && dropstate(nfa, s)
        s = nexts
    end
    cleartraverse(nfa, nfa.pre)
    # the nins==0 (final unreachable) case will be caught later

    # renumber surviving states
    n = 0
    s = nfa.states
    while s !== nothing
        s.no = n
        n += 1
        s = s.next
    end
    nfa.nstates = n
    return nothing
end

# PORT: regc_nfa.c markreachable
"Recursive marking of reachable states (regc_nfa.c)."
function markreachable(
    nfa::nfa, s::state, okay::Union{Nothing, state}, mark::state
)::Nothing
    s.tmp === okay || return nothing
    s.tmp = mark

    a = s.outs
    while a !== nothing
        markreachable(nfa, a.to, okay, mark)
        a = a.outchain
    end
    return nothing
end

# PORT: regc_nfa.c markcanreach
"Recursive marking of states which can reach here (regc_nfa.c)."
function markcanreach(nfa::nfa, s::state, okay::state, mark::state)::Nothing
    s.tmp === okay || return nothing
    s.tmp = mark

    a = s.ins
    while a !== nothing
        markcanreach(nfa, a.from, okay, mark)
        a = a.inchain
    end
    return nothing
end

# PORT: regc_nfa.c analyze
"Ascertain potentially-useful facts about an optimized NFA; re_info bits to be ORed in (regc_nfa.c)."
function analyze(nfa::nfa)::Int
    nfa.pre.outs === nothing && return REG_UIMPOSSIBLE
    a = nfa.pre.outs
    while a !== nothing
        aa = a.to.outs
        while aa !== nothing
            aa.to === nfa.post && return REG_UEMPTYMATCH
            aa = aa.outchain
        end
        a = a.outchain
    end
    return 0
end

# PORT: regc_nfa.c compact
"Compact an NFA (regc_nfa.c)."
function compact(nfa::nfa, cnfa::cnfa)::Nothing
    nstates = 0
    narcs = 0
    s = nfa.states
    while s !== nothing
        nstates += 1
        narcs += 1 + s.nouts + 1
        # 1 as a fake for flags, nouts for arcs, 1 as endmarker
        s = s.next
    end

    cnfa.states = zeros(Int, nstates)
    cnfa.arcs = fill(carc(0, 0), narcs)
    cnfa.nstates = nstates
    cnfa.pre = nfa.pre.no
    cnfa.post = nfa.post.no
    cnfa.bos[1] = nfa.bos[1]
    cnfa.bos[2] = nfa.bos[2]
    cnfa.eos[1] = nfa.eos[1]
    cnfa.eos[2] = nfa.eos[2]
    cnfa.ncolors = maxcolor(nfa.cm) + 1
    cnfa.flags = 0

    ca = 1
    s = nfa.states
    while s !== nothing
        cnfa.states[s.no + 1] = ca
        cnfa.arcs[ca] = carc(0, 0)                  # clear and skip flags "arc"
        ca += 1
        first = ca
        a = s.outs
        while a !== nothing
            if a.type == PLAIN
                cnfa.arcs[ca] = carc(a.co, a.to.no)
                ca += 1
            elseif a.type == LACON
                cnfa.arcs[ca] = carc((cnfa.ncolors + a.co) % color, a.to.no)
                ca += 1
                cnfa.flags |= HASLACONS
            end
            a = a.outchain
        end
        carcsort(cnfa.arcs, first, ca - 1)
        cnfa.arcs[ca] = carc(COLORLESS, 0)
        ca += 1
        s = s.next
    end

    # mark no-progress states
    a = nfa.pre.outs
    while a !== nothing
        cnfa.arcs[cnfa.states[a.to.no + 1]] = carc(1, 0)
        a = a.outchain
    end
    cnfa.arcs[cnfa.states[nfa.pre.no + 1]] = carc(1, 0)
    return nothing
end

# PORT: regc_nfa.c carcsort
"""
Sort the compacted-NFA arcs from `first` to `last` by color. Really dumb algorithm, but if the list is long enough for
that to matter, you're in real trouble anyway (regc_nfa.c).
"""
function carcsort(arcs::Vector{carc}, first::Int, last::Int)::Nothing
    last - first <= 1 && return nothing

    for p in first:last
        for q in p:last
            pa = arcs[p]
            qa = arcs[q]
            if pa.co > qa.co || (pa.co == qa.co && pa.to > qa.to)
                arcs[p] = qa
                arcs[q] = pa
            end
        end
    end
    return nothing
end

# PORT: regc_nfa.c freecnfa
"Free a compacted NFA (regc_nfa.c)."
function freecnfa(cnfa::cnfa)::Nothing
    cnfa.nstates = 0
    cnfa.states = Int[]
    cnfa.arcs = carc[]
    return nothing
end
