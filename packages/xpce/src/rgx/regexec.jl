# UPSTREAM: swipl-devel packages/xpce/src/rgx/regexec.c @ 5d3ebfc0075c
# UPSTREAM: swipl-devel packages/xpce/src/rgx/regexecA.c @ 5d3ebfc0075c
# UPSTREAM: swipl-devel packages/xpce/src/rgx/regexecW.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c) 1998, 1999 Henry Spencer.  All rights reserved.
#
# S13XPRGX: the match of a compiled regular expression: where it matches, by the DFA of rege_dfa.jl, and then where its
# subexpressions do, by a walk over the tree. The whole notice is upstream's file COPYRIGHT in this directory.
#
# A `chr *` of C is an Int here: the offset, from 0, of a character in `v.string`, or, with a `fetch` function, whatever
# number that function takes. NOPTR is C's NULL. An `int *` or `chr **` that a caller may leave out is a Ref or nothing.

# ORIGINAL (a definition of this file): C's NULL for a `chr *`; less than every pointer, as a NULL is.
const NOPTR = typemin(Int)

# lazy-DFA representation

# PORT: regexec.c arcp
"A \"pointer\" to an outarc; `S` is `sset` (regexec.c)."
struct arcp{S}
    ss::Union{Nothing, S}
    co::color
end

# PORT: regexec.c STARTER
# The flags of a state set, one constant per #define.
const STARTER = 1                                   # the initial state set
const POSTSTATE = 2                                 # includes the goal state
const LOCKED = 4                                    # locked in cache
const NOPROGRESS = 8                                # zero-progress state set

# PORT: regexec.c sset
"A state set; `states`, `outs` and `inchain` are offsets into the areas of the DFA (regexec.c)."
mutable struct sset
    states::Int                                     # bitvector, in statesarea
    hash::UInt32                                    # hash of bitvector
    flags::Int                                      # STARTER and following
    ins::arcp{sset}                                 # chain of inarcs pointing here
    lastseen::Int                                   # last entered on arrival here
    outs::Int                                       # outarc vector indexed by color, in outsarea
    inchain::Int                                    # chain-pointer vector for outarcs, in incarea
    sset(states::Int, outs::Int, inchain::Int) =
        new(states, 0, 0, arcp{sset}(nothing, WHITE), NOPTR, outs, inchain)
end

# PORT: regexec.c dfa
# DIVERGES: no `struct smalldfa`: C keeps the areas of a small DFA in the local variables of `exec` to avoid a malloc;
# here every DFA has areas of its own, and `cptsmalloced` and `mallocarea` have nothing to say.
"A lazy DFA: a cache of state sets (regexec.c)."
mutable struct dfa{C, V}
    nssets::Int                                     # size of cache
    nssused::Int                                    # how many entries occupied yet
    nstates::Int                                    # number of states
    ncolors::Int                                    # length of outarc and inchain vectors
    wordsper::Int                                   # length of state-set bitvectors
    ssets::Vector{sset}                             # state-set cache: the entries occupied yet
    statesarea::Vector{UInt32}                      # bitvector storage
    work::Int                                       # offset of the work area within statesarea
    outsarea::Vector{Union{Nothing, sset}}          # outarc-vector storage
    incarea::Vector{arcp{sset}}                     # inchain storage
    cnfa::cnfa
    cm::colormap{C, V}
    lastpost::Int                                   # location of last cache-flushed success
    lastnopr::Int                                   # location of last cache-flushed NOPROGRESS
    search::Int                                     # replacement-search-pointer memory: an index into ssets
end

# PORT: regexec.c WORK
const WORK = 1                                      # number of work bitvectors needed

# PORT: regexec.c vars as exec_vars
"Internal variables of a match, bundled for easy passing around (regexec.c)."
mutable struct exec_vars{C, F, D}
    re::regex
    string::Vector{C}                               # the characters, if there is no `fetch`
    fetch::F                                        # fetch characters indirectly; or nothing
    closure::D                                      # context for indirect fetching
    g::guts{C, vars{C}}
    eflags::Int                                     # copies of arguments
    nmatch::Int
    pmatch::Vector{regmatch_t}                      # subexpression `n` is at n + 1
    details::Union{Nothing, rm_detail_t}
    start::Int                                      # start of string
    stop::Int                                       # just past end of string
    err::Int                                        # error code if any (0 none)
    mem::Vector{Int}                                # memory vector for backtracking; `retry` is at retry + 1
end

# PORT: regexec.c GETCHR
# DIVERGES: the arm without a fetch function reads the same character as the arm with one; xpce always passes one.
"The character at `p` (regexec.c)."
GETCHR(v::exec_vars{C, Nothing}, p::Int) where {C} = Int(v.string[p + 1])
GETCHR(v::exec_vars{C}, p::Int) where {C} = Int(v.fetch(p, v.closure) % C)

# PORT: regexec.c VISERR
"Have we seen an error yet (regexec.c)?"
VISERR(vv::exec_vars)::Bool = vv.err != 0
# PORT: regexec.c ISERR
ISERR(v::exec_vars)::Bool = VISERR(v)
# PORT: regexec.c VERR
function VERR(vv::exec_vars, e::Int)::Nothing
    vv.err == 0 && (vv.err = e)
    return nothing
end
# PORT: regexec.c ERR
"Record an error (regexec.c)."
ERR(v::exec_vars, e::Int)::Nothing = VERR(v, e)
# PORT: regexec.c OFF
OFF(v::exec_vars, p::Int)::Int = p - v.start

# PORT: regexec.c exec
"""
Match a regular expression against the `len` characters of `string` from the offset `start`, or, with a function `fetch`,
against the characters `fetch(p, closure)` for `p` from `start` on. The first `nmatch` entries of `pmatch` get where the
expression and its subexpressions match, relative to `start` (regexec.c).
"""
function exec(
    re::regex,
    string::Vector{C},
    start::Int,
    len::Int,
    fetch::F,
    closure::D,
    details::Union{Nothing, rm_detail_t},
    nmatch::Int,
    pmatch::Vector{regmatch_t},
    flags::Int
)::Int where {C, F, D}
    # sanity checks
    re.re_magic != REMAGIC && return REG_INVARG
    re.re_csize != sizeof(C) && return REG_MIXED

    # setup
    g = re.re_guts::guts{C, vars{C}}
    g.cflags & REG_EXPECT != 0 && details === nothing && return REG_INVARG
    g.info & REG_UIMPOSSIBLE != 0 && return REG_NOMATCH
    backref = g.info & REG_UBACKREF != 0
    g.cflags & REG_NOSUB == 0 || (nmatch = 0)       # override client
    # with back references: need work area, and retry memory
    v = exec_vars{C, F, D}(
        re,
        string,
        fetch,
        closure,
        g,
        flags,
        backref ? g.nsub + 1 : nmatch,
        backref ? fill(regmatch_t(-1, -1), g.nsub + 1) : pmatch,
        details,
        start,
        start + len,
        0,
        zeros(Int, backref ? g.ntree : 0)
    )

    # do it
    tree = g.tree::subre
    st = backref ? cfind(v, tree.cnfa, g.cmap) : find(v, tree.cnfa, g.cmap)

    # copy (portion of) match vector over if necessary
    if st == REG_OKAY && v.pmatch !== pmatch && nmatch > 0
        zapsubs(pmatch, nmatch)
        n = min(nmatch, v.nmatch)
        copyto!(pmatch, 1, v.pmatch, 1, n)
    end

    return st
end

# PORT: regexec.c exec as re_execA
"`exec` for a string of 8-bit characters (regexecA.c)."
function re_execA(
    re::regex, string::Vector{charA}, start::Int, len::Int, fetch::F, closure::D,
    details::Union{Nothing, rm_detail_t}, nmatch::Int, pmatch::Vector{regmatch_t},
    flags::Int
)::Int where {F, D}
    return exec(re, string, start, len, fetch, closure, details, nmatch, pmatch, flags)
end

# PORT: regexec.c exec as re_execW
"`exec` for a string of wide characters (regexecW.c)."
function re_execW(
    re::regex, string::Vector{charW}, start::Int, len::Int, fetch::F, closure::D,
    details::Union{Nothing, rm_detail_t}, nmatch::Int, pmatch::Vector{regmatch_t},
    flags::Int
)::Int where {F, D}
    return exec(re, string, start, len, fetch, closure, details, nmatch, pmatch, flags)
end

# ORIGINAL: the lines that `find` (twice) and `cfind` have for REG_EXPECT.
"Report where a longer string could still give a match: from `cold`, or from the end if that is NOPTR."
function _expect(v::exec_vars, cold::Int)::Nothing
    if v.g.cflags & REG_EXPECT != 0
        so = cold != NOPTR ? OFF(v, cold) : OFF(v, v.stop)
        (v.details::rm_detail_t).rm_extend = regmatch_t(so, OFF(v, v.stop))     # the end is unknown
    end
    return nothing
end

# PORT: regexec.c find
"Find a match for the main NFA (no-complications case) (regexec.c)."
function find(v::exec_vars, cnfa::cnfa, cm::colormap)::Int
    shorter = (v.g.tree::subre).flags & SHORTER != 0

    # first, a shot with the search RE
    s = newdfa(v, v.g.search, cm)
    coldp = Ref(NOPTR)
    close = shortest(v, s, v.start, v.start, v.stop, coldp, nothing)
    ISERR(v) && return v.err
    cold = coldp[]
    _expect(v, cold)
    close == NOPTR && return REG_NOMATCH            # not found
    v.nmatch == 0 && return REG_OKAY                # found, don't need exact location

    # find starting point and match
    open = cold                                     # open and close of range of possible starts
    cold = NOPTR
    d = newdfa(v, cnfa, cm)
    hitend = Ref(false)
    end_ = NOPTR
    begin_ = open
    while begin_ <= close
        if shorter
            end_ = shortest(v, d, begin_, begin_, v.stop, nothing, hitend)
        else
            end_ = longest(v, d, begin_, v.stop, hitend)
        end
        ISERR(v) && return v.err
        hitend[] && cold == NOPTR && (cold = begin_)
        end_ != NOPTR && break                      # NOTE BREAK OUT
        begin_ += 1
    end

    # and pin down details
    v.pmatch[1] = regmatch_t(OFF(v, begin_), OFF(v, end_))
    _expect(v, cold)
    v.nmatch == 1 && return REG_OKAY                # no need for submatches

    # submatches
    zapsubs(v.pmatch, v.nmatch)
    return dissect(v, v.g.tree::subre, begin_, end_)
end

# PORT: regexec.c cfind
"Find a match for the main NFA (with complications) (regexec.c)."
function cfind(v::exec_vars, cnfa::cnfa, cm::colormap)::Int
    coldp = Ref(NOPTR)

    s = newdfa(v, v.g.search, cm)
    d = newdfa(v, cnfa, cm)

    ret = cfindloop(v, d, s, coldp)

    ISERR(v) && return v.err
    _expect(v, coldp[])
    return ret
end

# PORT: regexec.c cfindloop
"The heart of cfind (regexec.c)."
function cfindloop(v::exec_vars, d::dfa, s::dfa, coldp::Base.RefValue{Int})::Int
    tree = v.g.tree::subre
    shorter = tree.flags & SHORTER != 0

    cold = Ref(NOPTR)
    hitend = Ref(false)
    close = v.start
    while true
        close = shortest(v, s, close, close, v.stop, cold, nothing)
        close == NOPTR && break                     # NOTE BREAK
        open = cold[]                               # open and close of range of possible starts
        cold[] = NOPTR
        for begin_ in open:close
            estart = begin_
            estop = v.stop
            while true
                if shorter
                    end_ = shortest(v, d, begin_, estart, estop, nothing, hitend)
                else
                    end_ = longest(v, d, begin_, estop, hitend)
                end
                hitend[] && cold[] == NOPTR && (cold[] = begin_)
                end_ == NOPTR && break              # NOTE BREAK OUT
                zapsubs(v.pmatch, v.nmatch)
                zapmem(v, tree)
                er = cdissect(v, tree, begin_, end_)
                if er == REG_OKAY
                    v.nmatch > 0 && (v.pmatch[1] = regmatch_t(OFF(v, begin_), OFF(v, end_)))
                    coldp[] = cold[]
                    return REG_OKAY
                end
                if er != REG_NOMATCH
                    ERR(v, er)
                    return er
                end
                if (shorter ? end_ == estop : end_ == begin_)
                    # no point in trying again
                    coldp[] = cold[]
                    return REG_NOMATCH
                end
                # go around and try again
                if shorter
                    estart = end_ + 1
                else
                    estop = end_ - 1
                end
            end
        end
        close < v.stop || break
    end

    coldp[] = cold[]
    return REG_NOMATCH
end

# PORT: regexec.c zapsubs
"Initialize the subexpression matches to \"no match\" (regexec.c)."
function zapsubs(p::Vector{regmatch_t}, n::Int)::Nothing
    for i in (n - 1):-1:1
        p[i + 1] = regmatch_t(-1, -1)
    end
    return nothing
end

# PORT: regexec.c zapmem
"Initialize the retry memory of a subtree to zeros (regexec.c)."
function zapmem(v::exec_vars, t::subre)::Nothing
    v.mem[t.retry + 1] = 0
    t.op == '(' && (v.pmatch[t.subno + 1] = regmatch_t(-1, -1))

    left = t.left
    left === nothing || zapmem(v, left)
    right = t.right
    right === nothing || zapmem(v, right)
    return nothing
end

# PORT: regexec.c subset
"Set any subexpression relevant to a successful subre (regexec.c)."
function subset(v::exec_vars, sub::subre, begin_::Int, end_::Int)::Nothing
    n = sub.subno
    n >= v.nmatch && return nothing

    v.pmatch[n + 1] = regmatch_t(OFF(v, begin_), OFF(v, end_))
    return nothing
end

# PORT: regexec.c dissect
"Determine subexpression matches (uncomplicated case); a regexec return code (regexec.c)."
function dissect(v::exec_vars, t::subre, begin_::Int, end_::Int)::Int
    if t.op == '='                                  # terminal node
        return REG_OKAY                             # no action, parent did the work
    elseif t.op == '|'                              # alternation
        return altdissect(v, t, begin_, end_)
    elseif t.op == 'b'                              # back ref -- shouldn't be calling us!
        return REG_ASSERT
    elseif t.op == '.'                              # concatenation
        return condissect(v, t, begin_, end_)
    elseif t.op == '('                              # capturing
        subset(v, t, begin_, end_)
        return dissect(v, t.left::subre, begin_, end_)
    end
    return REG_ASSERT
end

# PORT: regexec.c condissect
"Determine concatenation subexpression matches (uncomplicated); a regexec return code (regexec.c)."
function condissect(v::exec_vars, t::subre, begin_::Int, end_::Int)::Int
    left = t.left::subre
    right = t.right::subre
    shorter = left.flags & SHORTER != 0
    stop = shorter ? end_ : begin_

    d = newdfa(v, left.cnfa, v.g.cmap)
    d2 = newdfa(v, right.cnfa, v.g.cmap)
    ISERR(v) && return v.err                        # of an earlier search: newdfa itself does not fail

    # pick a tentative midpoint
    if shorter
        mid = shortest(v, d, begin_, begin_, end_, nothing, nothing)
    else
        mid = longest(v, d, begin_, end_, nothing)
    end
    mid == NOPTR && return REG_ASSERT

    # iterate until satisfaction or failure
    while longest(v, d2, mid, end_, nothing) != end_
        # that midpoint didn't work, find a new one
        mid == stop && return REG_ASSERT            # all possibilities exhausted!
        if shorter
            mid = shortest(v, d, begin_, mid + 1, end_, nothing, nothing)
        else
            mid = longest(v, d, begin_, mid - 1, nothing)
        end
        mid == NOPTR && return REG_ASSERT           # failed to find a new one!
    end

    # satisfaction
    i = dissect(v, left, begin_, mid)
    i != REG_OKAY && return i
    return dissect(v, right, mid, end_)
end

# PORT: regexec.c altdissect
"Determine alternative subexpression matches (uncomplicated); a regexec return code (regexec.c)."
function altdissect(v::exec_vars, t::subre, begin_::Int, end_::Int)::Int
    alt = t
    while alt !== nothing
        left = alt.left::subre
        d = newdfa(v, left.cnfa, v.g.cmap)
        ISERR(v) && return v.err
        longest(v, d, begin_, end_, nothing) == end_ &&
            return dissect(v, left, begin_, end_)
        alt = alt.right
    end
    return REG_ASSERT                               # none of them matched?!?
end

# PORT: regexec.c cdissect
"""
Determine subexpression matches (with complications); a regexec return code. The retry memory stores the offset of the
trial midpoint from begin, plus 1 so that 0 uniquely means "clean slate" (regexec.c).
"""
function cdissect(v::exec_vars, t::subre, begin_::Int, end_::Int)::Int
    if t.op == '='                                  # terminal node
        return REG_OKAY                             # no action, parent did the work
    elseif t.op == '|'                              # alternation
        return caltdissect(v, t, begin_, end_)
    elseif t.op == 'b'                              # back ref
        return cbrdissect(v, t, begin_, end_)
    elseif t.op == '.'                              # concatenation
        return ccondissect(v, t, begin_, end_)
    elseif t.op == '('                              # capturing
        er = cdissect(v, t.left::subre, begin_, end_)
        er == REG_OKAY && subset(v, t, begin_, end_)
        return er
    end
    return REG_ASSERT
end

# PORT: regexec.c ccondissect
"""
Concatenation subexpression matches (with complications); a regexec return code. The retry memory stores the offset of
the trial midpoint from begin, plus 1 so that 0 uniquely means "clean slate" (regexec.c).
"""
function ccondissect(v::exec_vars, t::subre, begin_::Int, end_::Int)::Int
    left = t.left::subre
    right = t.right::subre

    left.flags & SHORTER != 0 && return crevdissect(v, t, begin_, end_)     # reverse scan

    d = newdfa(v, left.cnfa, v.g.cmap)
    d2 = newdfa(v, right.cnfa, v.g.cmap)
    ISERR(v) && return v.err                        # of an earlier search: newdfa itself does not fail

    # pick a tentative midpoint
    if v.mem[t.retry + 1] == 0
        mid = longest(v, d, begin_, end_, nothing)
        mid == NOPTR && return REG_NOMATCH
        v.mem[t.retry + 1] = (mid - begin_) + 1
    else
        mid = begin_ + (v.mem[t.retry + 1] - 1)
    end

    # iterate until satisfaction or failure
    while true
        # try this midpoint on for size
        er = cdissect(v, left, begin_, mid)
        if er == REG_OKAY && longest(v, d2, mid, end_, nothing) == end_
            er = cdissect(v, right, mid, end_)
            er == REG_OKAY && break                 # NOTE BREAK OUT
        end
        er != REG_OKAY && er != REG_NOMATCH && return er

        # that midpoint didn't work, find a new one
        mid == begin_ && return REG_NOMATCH         # all possibilities exhausted
        mid = longest(v, d, begin_, mid - 1, nothing)
        mid == NOPTR && return REG_NOMATCH          # failed to find a new one
        v.mem[t.retry + 1] = (mid - begin_) + 1
        zapmem(v, left)
        zapmem(v, right)
    end

    # satisfaction
    return REG_OKAY
end

# PORT: regexec.c crevdissect
"""
Determine backref shortest-first subexpression matches; a regexec return code. The retry memory stores the offset of the
trial midpoint from begin, plus 1 so that 0 uniquely means "clean slate" (regexec.c).
"""
function crevdissect(v::exec_vars, t::subre, begin_::Int, end_::Int)::Int
    left = t.left::subre
    right = t.right::subre

    # concatenation -- need to split the substring between parts
    d = newdfa(v, left.cnfa, v.g.cmap)
    d2 = newdfa(v, right.cnfa, v.g.cmap)
    ISERR(v) && return v.err                        # of an earlier search: newdfa itself does not fail

    # pick a tentative midpoint
    if v.mem[t.retry + 1] == 0
        mid = shortest(v, d, begin_, begin_, end_, nothing, nothing)
        mid == NOPTR && return REG_NOMATCH
        v.mem[t.retry + 1] = (mid - begin_) + 1
    else
        mid = begin_ + (v.mem[t.retry + 1] - 1)
    end

    # iterate until satisfaction or failure
    while true
        # try this midpoint on for size
        er = cdissect(v, left, begin_, mid)
        if er == REG_OKAY && longest(v, d2, mid, end_, nothing) == end_
            er = cdissect(v, right, mid, end_)
            er == REG_OKAY && break                 # NOTE BREAK OUT
        end
        er != REG_OKAY && er != REG_NOMATCH && return er

        # that midpoint didn't work, find a new one
        mid == end_ && return REG_NOMATCH           # all possibilities exhausted
        mid = shortest(v, d, begin_, mid + 1, end_, nothing, nothing)
        mid == NOPTR && return REG_NOMATCH          # failed to find a new one
        v.mem[t.retry + 1] = (mid - begin_) + 1
        zapmem(v, left)
        zapmem(v, right)
    end

    # satisfaction
    return REG_OKAY
end

# PORT: regexec.c cbrdissect
"Determine backref subexpression matches; a regexec return code (regexec.c)."
function cbrdissect(v::exec_vars, t::subre, begin_::Int, end_::Int)::Int
    n = t.subno
    min = t.min
    max = t.max

    m = v.pmatch[n + 1]
    m.rm_so == -1 && return REG_NOMATCH
    paren = v.start + m.rm_so
    len = m.rm_eo - m.rm_so

    # no room to maneuver -- retries are pointless
    v.mem[t.retry + 1] != 0 && return REG_NOMATCH
    v.mem[t.retry + 1] = 1

    # special-case zero-length string
    len == 0 && return begin_ == end_ ? REG_OKAY : REG_NOMATCH

    # and too-short string
    end_ - begin_ < len && return REG_NOMATCH
    stop = end_ - len

    # count occurrences
    i = 0
    p = begin_
    while p <= stop && (i < max || max == INFINITY)
        (v.g.icase ? casecmp(v, paren, p, len) : cmp(v, paren, p, len)) != 0 && break
        i += 1
        p += len
    end

    # and sort it out
    p != end_ && return REG_NOMATCH                 # didn't consume all of it
    min <= i && (i <= max || max == INFINITY) && return REG_OKAY
    return REG_NOMATCH                              # out of range
end

# PORT: regexec.c UNTRIED
# What the retry memory of an alternative holds, one constant per #define.
const UNTRIED = 0                                   # not yet tried at all
const TRYING = 1                                    # top matched, trying submatches
const TRIED = 2                                     # top didn't match or submatches exhausted

# PORT: regexec.c caltdissect
"Determine alternative subexpression matches (w. complications); a regexec return code (regexec.c)."
function caltdissect(v::exec_vars, t::Union{Nothing, subre}, begin_::Int, end_::Int)::Int
    t === nothing && return REG_NOMATCH
    v.mem[t.retry + 1] == TRIED && return caltdissect(v, t.right, begin_, end_)

    left = t.left::subre

    if v.mem[t.retry + 1] == UNTRIED
        d = newdfa(v, left.cnfa, v.g.cmap)
        ISERR(v) && return v.err
        if longest(v, d, begin_, end_, nothing) != end_
            v.mem[t.retry + 1] = TRIED
            return caltdissect(v, t.right, begin_, end_)
        end
        v.mem[t.retry + 1] = TRYING
    end

    er = cdissect(v, left, begin_, end_)
    er != REG_NOMATCH && return er

    v.mem[t.retry + 1] = TRIED
    return caltdissect(v, t.right, begin_, end_)
end

# PORT: regexec.c cmp
"""
Chr-substring compare: 0 for equal, nonzero for unequal. Backrefs need this.  It should preferably be efficient. Note
that it does not need to report anything except equal/unequal. Note also that the length is exact, and the comparison
should not stop at embedded NULs (regexec.c)!
"""
function cmp(v::exec_vars, x::Int, y::Int, len::Int)::Int
    for i in 0:(len - 1)
        GETCHR(v, x + i) != GETCHR(v, y + i) && return 1
    end
    return 0
end

# PORT: regexec.c casecmp
"""
Case-independent chr-substring compare: 0 for equal, nonzero for unequal. REG_ICASE backrefs need this. Note that the
length is exact, and the comparison should not stop at embedded NULs (regexec.c)!
"""
function casecmp(v::exec_vars, x::Int, y::Int, len::Int)::Int
    for i in 0:(len - 1)
        c1 = GETCHR(v, x + i)
        c2 = GETCHR(v, y + i)
        c1 != c2 && towlower(c1) != towlower(c2) && return 1
    end
    return 0
end

include("rege_dfa.jl")
