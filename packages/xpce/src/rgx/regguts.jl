# UPSTREAM: swipl-devel packages/xpce/src/rgx/regguts.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c) 1998, 1999 Henry Spencer.  All rights reserved.
#
# S13XPRGX: the internal records of the engine: the color map, the character vector, the NFA under construction, the
# compacted NFA, the tree of subexpressions and the insides of a `regex_t`. The whole notice is upstream's file COPYRIGHT
# in this directory.
#
# A record that points forward to one that is defined later takes that type as a parameter: `arc{S}` with S = `state`, and
# `V` = `vars{C}` (regcomp.jl) in `colormap`, `nfa` and `guts`. A field that C sets before its first use has no value
# until then.

# PORT: regguts.h DUPMAX
const DUPMAX = 255                                  # max value in bounded quantifiers (_POSIX2_RE_DUP_MAX)
# PORT: regguts.h INFINITY
const INFINITY = DUPMAX + 1
# PORT: regguts.h REMAGIC
const REMAGIC = 0xfed7                              # magic number for main struct

# PORT: regguts.h UBITS
const UBITS = 32                                    # bits in an `unsigned`

# PORT: regguts.h BSET
"Set bit `sn` of the bit map that starts at the offset `off` of `uv` (regguts.h)."
function BSET(uv::Vector{UInt32}, off::Int, sn::Int)::Nothing
    uv[off + sn ÷ UBITS + 1] |= one(UInt32) << (sn % UBITS)
    return nothing
end

# PORT: regguts.h ISBSET
"Is bit `sn` of the bit map that starts at the offset `off` of `uv` set (regguts.h)?"
function ISBSET(uv::Vector{UInt32}, off::Int, sn::Int)::Bool
    return uv[off + sn ÷ UBITS + 1] & (one(UInt32) << (sn % UBITS)) != 0
end

# PORT: regguts.h BYTBITS
# We dissect a chr into byts for colormap table indexing.
const BYTBITS = 8                                   # bits in a byt
# PORT: regguts.h BYTTAB
const BYTTAB = 1 << BYTBITS                         # size of table with one entry per byt value
# PORT: regguts.h BYTMASK
const BYTMASK = BYTTAB - 1                          # bit mask for byt

# PORT: regguts.h NBYTS
"The number of byts in a `chr`: the depth of the color tree (regguts.h)."
NBYTS(::Type{C}) where {C} = (CHRBITS(C) + BYTBITS - 1) ÷ BYTBITS

# PORT: regguts.h color
# As soon as possible, we map chrs into equivalence classes -- "colors" -- which are of much more manageable number.
"The color of a character (regguts.h)."
const color = Int16
# PORT: regguts.h pcolor
"A `color`, or what it promotes to (regguts.h)."
const pcolor = Union{color, Int}
# PORT: regguts.h COLORLESS
const COLORLESS = -1                                # impossible color
# PORT: regguts.h WHITE
const WHITE = 0                                     # default color, parent of all others

# A colormap is a tree -- more precisely, a DAG -- indexed at each level by a byt of the chr, to map the chr to a color
# efficiently.  Because lower sections of the tree can be shared, it can exploit the usual sparseness of such a mapping
# table.  The tree is always NBYTS levels deep; areas that are unaltered as yet point to "fill blocks" which are entirely
# WHITE in color.

# PORT: regguts.h colors
"The bottom level of the color tree: the color per byt (regguts.h)."
struct colors
    ccolor::Vector{color}
end
# PORT: regguts.h ptrs
"An upper level of the color tree: the block below per byt (regguts.h)."
struct ptrs
    pptr::Vector{Union{colors, ptrs}}
end
# PORT: regguts.h tree
"A block of the color tree (regguts.h)."
const tree = Union{colors, ptrs}

# PORT: regguts.h tcolor
"The colors of a bottom block (regguts.h)."
tcolor(t::tree)::Vector{color} = (t::colors).ccolor
# PORT: regguts.h tptr
"The blocks below an upper block (regguts.h)."
tptr(t::tree)::Vector{Union{colors, ptrs}} = (t::ptrs).pptr

# definitions for NFA internal representation
#
# Having a "from" pointer within each arc may seem redundant, but it saves a lot of hassle.

# PORT: regguts.h ARCFREE
const ARCFREE = '\0'

# PORT: regguts.h arc
"An arc of the NFA; `S` is `state` (regguts.h)."
mutable struct arc{S}
    type::Char                                      # ARCFREE if free
    co::color
    from::S                                         # where it's from (and contained within)
    to::S                                           # where it's to
    outchain::Union{Nothing, arc{S}}                # from's outs chain or free chain
    inchain::Union{Nothing, arc{S}}                 # to's ins chain
    colorchain::Union{Nothing, arc{S}}              # color's arc chain
    function arc{S}() where {S}
        a = new{S}()
        a.type = ARCFREE
        a.co = 0
        a.outchain = nothing
        a.inchain = nothing
        a.colorchain = nothing
        return a
    end
end

# PORT: regguts.h FREESTATE
const FREESTATE = -1

# PORT: regguts.h state
# DIVERGES: no `oas` and `noas`: C keeps the first batch of arcs inside the state to avoid a malloc. The batches
# (`struct arcbatch`) are only the way the arcs are allocated, so they have no record here; see allocarc.
"A state of the NFA (regguts.h)."
mutable struct state
    no::Int                                         # FREESTATE if free
    flag::Char                                      # marks special states
    nins::Int                                       # number of inarcs
    ins::Union{Nothing, arc{state}}                 # chain of inarcs
    nouts::Int                                      # number of outarcs
    outs::Union{Nothing, arc{state}}                # chain of outarcs
    free::Union{Nothing, arc{state}}                # chain of free arcs
    tmp::Union{Nothing, state}                      # temporary for traversal algorithms
    next::Union{Nothing, state}                     # chain for traversing all
    prev::Union{Nothing, state}                     # back chain
    state() =
        new(FREESTATE, '\0', 0, nothing, 0, nothing, nothing, nothing, nothing, nothing)
end

# PORT: regguts.h NOSUB
const NOSUB = COLORLESS                             # no open subcolor
# PORT: regguts.h FREECOL
const FREECOL = 1                                   # currently free
# PORT: regguts.h PSEUDO
const PSEUDO = 2                                    # pseudocolor, no real chars

# PORT: regguts.h colordesc
"The internal per-color structure for the color machinery (regguts.h)."
mutable struct colordesc
    nchrs::uchr                                     # number of chars of this color
    sub::color                                      # open subcolor (if any); free chain ptr
    arcs::Union{Nothing, arc{state}}                # color chain
    flags::Int                                      # FREECOL, PSEUDO
    block::Union{Nothing, colors}                   # block of solid color, if any
    colordesc() = new(0, NOSUB, nothing, 0, nothing)
end

# PORT: regguts.h UNUSEDCOLOR
"Is the color of `cd` free (regguts.h)?"
UNUSEDCOLOR(cd::colordesc)::Bool = cd.flags & FREECOL != 0

# PORT: regguts.h CMMAGIC
const CMMAGIC = 0x876
# PORT: regguts.h NINLINECDS
const NINLINECDS = 10

# PORT: regguts.h colormap
"The color map itself (regguts.h)."
mutable struct colormap{C, V}
    magic::Int                                      # CMMAGIC
    v::Union{Nothing, V}                            # for compile error reporting
    ncds::Int                                       # number of colordescs
    max::Int                                        # highest in use
    free::color                                     # beginning of free chain (if non-0)
    cd::Vector{colordesc}                           # color `co` is at co + 1
    tree::Vector{Union{colors, ptrs}}               # tree top, plus fill blocks
    colormap{C, V}() where {C, V} =
        new{C, V}(0, nothing, 0, 0, 0, colordesc[], Union{colors, ptrs}[])
end

# PORT: regguts.h GETCOLOR
"The color of the character `c` (regguts.h)."
GETCOLOR(cm::colormap{charA}, c::Int)::color = tcolor(cm.tree[1])[(c & BYTMASK) + 1]
function GETCOLOR(cm::colormap{charW}, c::Int)::color
    t = tptr(cm.tree[1])[((c >> (3 * BYTBITS)) & BYTMASK) + 1]
    t = tptr(t)[((c >> (2 * BYTBITS)) & BYTMASK) + 1]
    t = tptr(t)[((c >> BYTBITS) & BYTMASK) + 1]
    return tcolor(t)[(c & BYTMASK) + 1]
end

# Interface definitions for locale-interface functions in regc_locale.jl.
# Multi-character collating elements (MCCEs) cause most of the trouble.

# PORT: regguts.h cvec
"A vector of characters, of ranges of characters and of MCCEs (regguts.h)."
mutable struct cvec{C}
    nchrs::Int                                      # number of chrs
    chrspace::Int                                   # number of chrs possible
    chrs::Vector{C}                                 # vector of chrs; the chrs of the MCCEs are at its end
    nranges::Int                                    # number of ranges (chr pairs)
    rangespace::Int                                 # number of ranges possible
    ranges::Vector{C}                               # vector of chr pairs
    nmcces::Int                                     # number of MCCEs
    mccespace::Int                                  # number of MCCEs possible
    nmccechrs::Int                                  # number of chrs used for MCCEs
    mcces::Vector{Int}                              # where each 0-terminated MCCE starts in `chrs`; 0 for none
end

# PORT: regguts.h MAXMCCE
# caution:  this value cannot be changed easily
const MAXMCCE = 2                                   # length of longest MCCE

# PORT: regguts.h nfa
"An NFA under construction (regguts.h)."
mutable struct nfa{C, V}
    pre::state                                      # pre-initial state
    init::state                                     # initial state
    final::state                                    # final state
    post::state                                     # post-final state
    nstates::Int                                    # for numbering states
    states::Union{Nothing, state}                   # state-chain header
    slast::Union{Nothing, state}                    # tail of the chain
    free::Union{Nothing, state}                     # free list
    cm::colormap{C, V}                              # the color map
    bos::Vector{color}                              # colors, if any, assigned to BOS and BOL
    eos::Vector{color}                              # colors, if any, assigned to EOS and EOL
    v::V                                            # simplifies compile error reporting
    parent::Union{Nothing, nfa{C, V}}               # parent NFA, if any
    nfa{C, V}() where {C, V} = new{C, V}()
end

# definitions for compacted NFA

# PORT: regguts.h carc
"An arc of a compacted NFA (regguts.h)."
struct carc
    co::color                                       # COLORLESS is list terminator
    to::Int                                         # state number
end

# PORT: regguts.h HASLACONS
const HASLACONS = 1                                 # uses lookahead constraints

# PORT: regguts.h cnfa
"A compacted NFA (regguts.h)."
mutable struct cnfa
    nstates::Int                                    # number of states
    ncolors::Int                                    # number of colors
    flags::Int                                      # HASLACONS
    pre::Int                                        # setup state number
    post::Int                                       # teardown state number
    bos::Vector{color}                              # colors, if any, assigned to BOS and BOL
    eos::Vector{color}                              # colors, if any, assigned to EOS and EOL
    states::Vector{Int}                             # where the outarc list of each state starts in `arcs`
    arcs::Vector{carc}                              # the area for the lists
    cnfa() = new(0, 0, 0, 0, 0, color[0, 0], color[0, 0], Int[], carc[])
end

# PORT: regguts.h ZAPCNFA
"Make `cnfa` the empty one (regguts.h)."
function ZAPCNFA(cnfa::cnfa)::Nothing
    cnfa.nstates = 0
    return nothing
end

# PORT: regguts.h NULLCNFA
"Is `cnfa` the empty one (regguts.h)?"
NULLCNFA(cnfa::cnfa)::Bool = cnfa.nstates == 0

# PORT: regguts.h LONGER
# The bits of `flags` in a subexpression, one constant per #define.
const LONGER = 1                                    # prefers longer match
const SHORTER = 2                                   # prefers shorter match
const MIXED = 4                                     # mixed preference below
const CAP = 8                                       # capturing parens below
const BACKR = 16                                    # back reference below
const INUSE = 64                                    # in use in final tree
const LOCAL = 3                                     # bits which may not propagate up

# PORT: regguts.h LMIX
"LONGER -> MIXED (regguts.h)."
LMIX(f::Int)::Int = f << 2
# PORT: regguts.h SMIX
"SHORTER -> MIXED (regguts.h)."
SMIX(f::Int)::Int = f << 1
# PORT: regguts.h UP
"The flags `f` of a child as its parent has them (regguts.h)."
UP(f::Int)::Int = (f & ~LOCAL) | (LMIX(f) & SMIX(f) & MIXED)
# PORT: regguts.h MESSY
"Does a subexpression with the flags `f` need more than its DFA (regguts.h)?"
MESSY(f::Int)::Bool = f & (MIXED | CAP | BACKR) != 0
# PORT: regguts.h PREF
"The preference in `f` (regguts.h)."
PREF(f::Int)::Int = f & LOCAL
# PORT: regguts.h PREF2
"The preference of `f1`, or that of `f2` if it has none (regguts.h)."
PREF2(f1::Int, f2::Int)::Int = PREF(f1) != 0 ? PREF(f1) : PREF(f2)
# PORT: regguts.h COMBINE
"The flags of a node whose children have the flags `f1` and `f2` (regguts.h)."
COMBINE(f1::Int, f2::Int)::Int = UP(f1 | f2) | PREF2(f1, f2)

# PORT: regguts.h subre
"A node of the tree of subexpressions (regguts.h)."
mutable struct subre
    op::Char                                        # '|', '.' (concat), 'b' (backref), '(', '='
    flags::Int                                      # LONGER and following
    retry::Int                                      # index into retry memory
    subno::Int                                      # subexpression number (for 'b' and '(')
    min::Int                                        # min repetitions, for backref only
    max::Int                                        # max repetitions, for backref only
    left::Union{Nothing, subre}                     # left child, if any (also freelist chain)
    right::Union{Nothing, subre}                    # right child, if any
    begin_::Union{Nothing, state}                   # outarcs from here...
    end_::Union{Nothing, state}                     # ...ending in inarcs here
    cnfa::cnfa                                      # compacted NFA, if any
    chain::Union{Nothing, subre}                    # for bookkeeping and error cleanup
    subre() = new('\0', 0, 0, 0, 0, 0, nothing, nothing, nothing, nothing, cnfa(), nothing)
end

# PORT: regguts.h fns
"The table of functions for generic manipulation that `re_fns` holds (regguts.h)."
struct fns{F}
    free::F
end

# PORT: regguts.h GUTSMAGIC
const GUTSMAGIC = 0xfed9

# PORT: regguts.h guts
"The insides of a `regex_t` (regguts.h)."
mutable struct guts{C, V}
    magic::Int                                      # GUTSMAGIC
    cflags::Int                                     # copy of compile flags
    info::Int                                       # copy of re_info
    nsub::Int                                       # copy of re_nsub
    tree::Union{Nothing, subre}
    search::cnfa                                    # for fast preliminary search
    ntree::Int
    cmap::colormap{C, V}
    icase::Bool                                     # ignore case in backref match
    lacons::Vector{subre}                           # lookahead-constraint vector
    nlacons::Int                                    # size of lacons
    guts{C, V}() where {C, V} =
        new{C, V}(0, 0, 0, 0, nothing, cnfa(), 0, colormap{C, V}(), false, subre[], 0)
end
