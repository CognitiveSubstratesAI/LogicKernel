# UPSTREAM: swipl-devel packages/xpce/src/rgx/regc_color.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c) 1998, 1999 Henry Spencer.  All rights reserved.
#
# S13XPRGX: the colors of characters: the map from a character to its color, the allocation of colors and of subcolors,
# and the arcs that a set of colors gives. The whole notice is upstream's file COPYRIGHT in this directory.
#
# Note that there are some incestuous relationships between this code and NFA arc maintenance, which perhaps ought to be
# cleaned up sometime.

# PORT: regc_color.c CISERR
"Has the compilation that owns `cm` seen an error (regc_color.c)?"
function CISERR(cm::colormap{C, V})::Bool where {C, V}
    return VISERR(cm.v::V)
end

# PORT: regc_color.c initcm
"Set up a new colormap (regc_color.c)."
function initcm(v::vars{C}, cm::colormap{C, vars{C}})::Nothing where {C}
    cm.magic = CMMAGIC
    cm.v = v

    cm.ncds = NINLINECDS
    cm.cd = colordesc[colordesc() for _ in 1:NINLINECDS]
    cm.max = 0
    cm.free = 0

    cd = cm.cd[WHITE + 1]
    cd.sub = NOSUB
    cd.arcs = nothing
    cd.flags = 0
    cd.nchrs = CHR_MAX(C) - CHR_MIN(C) + 1

    # bottom level is solid white; C fills the levels from the top, which here would point at blocks not yet made
    t = colors(fill(color(WHITE), BYTTAB))
    cm.tree = Union{colors, ptrs}[t]
    cd.block = t
    # upper levels of tree
    for _ in 1:(NBYTS(C) - 1)
        pushfirst!(
            cm.tree, ptrs(fill!(Vector{Union{colors, ptrs}}(undef, BYTTAB), cm.tree[1]))
        )
    end
    return nothing
end

# PORT: regc_color.c freecm
# DIVERGES: C frees the blocks of the tree here (`cmtreefree`) and the vector of the colordescs; the collector does.
"Drop what a colormap holds (regc_color.c)."
function freecm(cm::colormap)::Nothing
    cm.magic = 0
    return nothing
end

# PORT: regc_color.c setcolor
"Set the color of the character `c` in a colormap; the previous color (regc_color.c)."
function setcolor(cm::colormap{C}, c::Int, co::pcolor)::color where {C}
    uc = c % uchr

    (CISERR(cm) || co == COLORLESS) && return COLORLESS

    t = cm.tree[1]
    level = 0
    shift = BYTBITS * (NBYTS(C) - 1)
    while shift > 0
        b = Int((uc >> shift) & BYTMASK)
        lastt = t
        t = tptr(lastt)[b + 1]
        fillt = cm.tree[level + 2]
        bottom = shift <= BYTBITS
        cb = bottom ? cm.cd[tcolor(t)[1] + 1].block : fillt
        if t === fillt || t === cb                  # must allocate a new block
            t = bottom ? colors(copy(tcolor(t))) : ptrs(copy(tptr(t)))
            tptr(lastt)[b + 1] = t
        end
        level += 1
        shift -= BYTBITS
    end

    b = Int(uc & BYTMASK)
    prev = tcolor(t)[b + 1]
    tcolor(t)[b + 1] = co
    return prev
end

# PORT: regc_color.c maxcolor
"Report the largest color number in use (regc_color.c)."
function maxcolor(cm::colormap)::color
    CISERR(cm) && return COLORLESS
    return cm.max
end

# PORT: regc_color.c newcolor
"""
Find a new color (must be subject of setcolor at once); COLORLESS for error. Beware: may relocate the colordescs
(regc_color.c).
"""
function newcolor(cm::colormap)::color
    CISERR(cm) && return COLORLESS

    if cm.free != 0
        co = Int(cm.free)
        cd = cm.cd[co + 1]
        cm.free = cd.sub
    elseif cm.max < cm.ncds - 1
        cm.max += 1
        co = cm.max
        cd = cm.cd[co + 1]
    else
        # oops, must allocate more
        n = cm.ncds * 2
        append!(cm.cd, colordesc[colordesc() for _ in (cm.ncds + 1):n])
        cm.ncds = n
        cm.max += 1
        co = cm.max
        cd = cm.cd[co + 1]
    end

    cd.nchrs = 0
    cd.sub = NOSUB
    cd.arcs = nothing
    cd.flags = 0
    cd.block = nothing

    return co % color
end

# PORT: regc_color.c freecolor
"Free a color (must have no arcs or subcolor) (regc_color.c)."
function freecolor(cm::colormap, co::pcolor)::Nothing
    cd = cm.cd[co + 1]

    co == WHITE && return nothing

    cd.flags = FREECOL
    cd.block = nothing                              # just paranoia

    if co == cm.max
        while cm.max > WHITE && UNUSEDCOLOR(cm.cd[cm.max + 1])
            cm.max -= 1
        end
        while cm.free > cm.max
            cm.free = cm.cd[cm.free + 1].sub
        end
        if cm.free > 0
            pco = cm.free                           # for freelist scan
            nco = cm.cd[pco + 1].sub
            while nco > 0
                if nco > cm.max
                    # take this one out of freelist
                    nco = cm.cd[nco + 1].sub
                    cm.cd[pco + 1].sub = nco
                else
                    pco = nco
                    nco = cm.cd[pco + 1].sub
                end
            end
        end
    else
        cd.sub = cm.free
        cm.free = co
    end
    return nothing
end

# PORT: regc_color.c pseudocolor
"Allocate a false color, to be managed by other means (regc_color.c)."
function pseudocolor(cm::colormap)::color
    co = newcolor(cm)
    CISERR(cm) && return COLORLESS
    cm.cd[co + 1].nchrs = 1
    cm.cd[co + 1].flags = PSEUDO
    return co
end

# PORT: regc_color.c subcolor
"Allocate a new subcolor (if necessary) to this chr (regc_color.c)."
function subcolor(cm::colormap, c::Int)::color
    co = GETCOLOR(cm, c)                            # current color of c
    sco = newsub(cm, co)                       # new subcolor
    CISERR(cm) && return COLORLESS

    co == sco && return co                          # already in an open subcolor: rest is redundant
    cm.cd[co + 1].nchrs -= one(uchr)
    cm.cd[sco + 1].nchrs += one(uchr)
    setcolor(cm, c, sco)
    return sco
end

# PORT: regc_color.c newsub
"Allocate a new subcolor (if necessary) for a color (regc_color.c)."
function newsub(cm::colormap, co::pcolor)::color
    sco = cm.cd[co + 1].sub                         # new subcolor
    if sco == NOSUB                                 # color has no open subcolor
        cm.cd[co + 1].nchrs == 1 && return co       # optimization
        sco = newcolor(cm)                          # must create subcolor
        sco == COLORLESS && return COLORLESS
        cm.cd[co + 1].sub = sco
        cm.cd[sco + 1].sub = sco                    # open subcolor points to self
    end
    return sco
end

# PORT: regc_color.c subrange
"Allocate new subcolors to this range of chrs, fill in arcs (regc_color.c)."
function subrange(v::vars, from::Int, to::Int, lp::state, rp::state)::Nothing
    # first, align "from" on a tree-block boundary
    i = ((from + BYTTAB - 1) & ~BYTMASK) - from
    while from <= to && i > 0
        newarc(v.nfa, PLAIN, subcolor(v.cm, from), lp, rp)
        i -= 1
        from += 1
    end
    from > to && return nothing                     # didn't reach a boundary

    # deal with whole blocks
    while to - from >= BYTTAB
        subblock(v, from, lp, rp)
        from += BYTTAB
    end

    # clean up any remaining partial table
    while from <= to
        newarc(v.nfa, PLAIN, subcolor(v.cm, from), lp, rp)
        from += 1
    end
    return nothing
end

# PORT: regc_color.c subblock
"Allocate new subcolors for one tree block of chrs, fill in arcs (regc_color.c)."
function subblock(v::vars{C}, start::Int, lp::state, rp::state)::Nothing where {C}
    uc = start % uchr
    cm = v.cm
    b = Int(uc & BYTMASK)

    # find its color block, making new pointer blocks as needed
    t = cm.tree[1]
    lastt = t
    fillt = nothing
    level = 0
    shift = BYTBITS * (NBYTS(C) - 1)
    while shift > 0
        b = Int((uc >> shift) & BYTMASK)
        lastt = t
        t = tptr(lastt)[b + 1]
        fillt = cm.tree[level + 2]
        if t === fillt && shift > BYTBITS           # need new ptr block
            t = ptrs(copy(tptr(t)))
            tptr(lastt)[b + 1] = t
        end
        level += 1
        shift -= BYTBITS
    end

    # special cases:  fill block or solid block
    tc = tcolor(t)
    co = tc[1]
    cb = cm.cd[co + 1].block
    if t === fillt || t === cb
        # either way, we want a subcolor solid block
        sco = newsub(cm, co)
        solid = cm.cd[sco + 1].block
        if solid === nothing                        # must set it up
            solid = colors(fill(sco, BYTTAB))
            cm.cd[sco + 1].block = solid
        end
        # find loop must have run at least once
        tptr(lastt)[b + 1] = solid
        newarc(v.nfa, PLAIN, sco, lp, rp)
        cm.cd[co + 1].nchrs -= BYTTAB % uchr
        cm.cd[sco + 1].nchrs += BYTTAB % uchr
        return nothing
    end

    # general case, a mixed block to be altered
    i = 0
    while i < BYTTAB
        co = tc[i + 1]
        sco = newsub(cm, co)
        newarc(v.nfa, PLAIN, sco, lp, rp)
        previ = i
        while true
            tc[i + 1] = sco
            i += 1
            (i < BYTTAB && tc[i + 1] == co) || break
        end
        ndone = (i - previ) % uchr
        cm.cd[co + 1].nchrs -= ndone
        cm.cd[sco + 1].nchrs += ndone
    end
    return nothing
end

# PORT: regc_color.c okcolors
"Promote subcolors to full colors (regc_color.c)."
function okcolors(nfa::nfa, cm::colormap)::Nothing
    for co in 0:(cm.max)                            # the end is computed once, before the loop
        cd = cm.cd[co + 1]
        sco = cd.sub
        if UNUSEDCOLOR(cd) || sco == NOSUB
            # has no subcolor, no further action
        elseif sco == co
            # is subcolor, let parent deal with it
        elseif cd.nchrs == 0
            # parent empty, its arcs change color to subcolor
            cd.sub = NOSUB
            scd = cm.cd[sco + 1]
            scd.sub = NOSUB
            a = cd.arcs
            while a !== nothing
                # uncolorchain(cm, a);
                cd.arcs = a.colorchain
                a.co = sco
                # colorchain(cm, a);
                a.colorchain = scd.arcs
                scd.arcs = a
                a = cd.arcs
            end
            freecolor(cm, co)
        else
            # parent's arcs must gain parallel subcolor arcs
            cd.sub = NOSUB
            scd = cm.cd[sco + 1]
            scd.sub = NOSUB
            a = cd.arcs
            while a !== nothing
                newarc(nfa, a.type, sco, a.from, a.to)
                a = a.colorchain
            end
        end
    end
    return nothing
end

# PORT: regc_color.c colorchain
"Add this arc to the color chain of its color (regc_color.c)."
function colorchain(cm::colormap, a::arc{state})::Nothing
    cd = cm.cd[a.co + 1]
    a.colorchain = cd.arcs
    cd.arcs = a
    return nothing
end

# PORT: regc_color.c uncolorchain
"Delete this arc from the color chain of its color (regc_color.c)."
function uncolorchain(cm::colormap, a::arc{state})::Nothing
    cd = cm.cd[a.co + 1]
    aa = cd.arcs
    if aa === a                                     # easy case
        cd.arcs = a.colorchain
    else
        while aa !== nothing && aa.colorchain !== a
            aa = aa.colorchain
        end
        (aa::arc{state}).colorchain = a.colorchain
    end
    a.colorchain = nothing                          # paranoia
    return nothing
end

# PORT: regc_color.c singleton
"Is this character in its own color (regc_color.c)?"
function singleton(cm::colormap, c::Int)::Bool
    co = GETCOLOR(cm, c)                            # color of c
    return cm.cd[co + 1].nchrs == 1 && cm.cd[co + 1].sub == NOSUB
end

# PORT: regc_color.c rainbow
"Add arcs of all full colors (but one) between specified states (regc_color.c)."
function rainbow(
    nfa::nfa, cm::colormap, type::Char, but::pcolor, from::state, to::state
)::Nothing
    for co in 0:(cm.max)
        CISERR(cm) && break
        cd = cm.cd[co + 1]
        if !UNUSEDCOLOR(cd) && cd.sub != co && co != but && cd.flags & PSEUDO == 0
            newarc(nfa, type, co, from, to)
        end
    end
    return nothing
end

# PORT: regc_color.c colorcomplement
"""
Add arcs of complementary colors. The calling sequence ought to be reconciled with cloneouts() (regc_color.c).
"""
function colorcomplement(
    nfa::nfa, cm::colormap, type::Char, of::state, from::state, to::state
)::Nothing
    for co in 0:(cm.max)
        CISERR(cm) && break
        cd = cm.cd[co + 1]
        if !UNUSEDCOLOR(cd) && cd.flags & PSEUDO == 0
            findarc(of, PLAIN, co) === nothing && newarc(nfa, type, co, from, to)
        end
    end
    return nothing
end
