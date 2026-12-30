# UPSTREAM: swipl-devel packages/xpce/src/rgx/regcomp.c @ 5d3ebfc0075c
# UPSTREAM: swipl-devel packages/xpce/src/rgx/regcompA.c @ 5d3ebfc0075c
# UPSTREAM: swipl-devel packages/xpce/src/rgx/regcompW.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c) 1998, 1999 Henry Spencer.  All rights reserved.
#
# S13XPRGX: the compilation of a regular expression: the parser, which builds the NFA and the tree of subexpressions, and
# the compaction of both. The whole notice is upstream's file COPYRIGHT in this directory.

# forward declaration: the type of `rfree` is part of the type of a `regex_t`
function rfree end

# PORT: regcomp.c vars
# DIVERGES: the pointers `now`, `stop`, `savenow` and `savestop` are indices into the vectors `string` and `savestring`,
# which have no C counterpart; `savenow` is 0 for C's NULL. No `sub10`: `subs` starts as a vector of that length.
"Internal variables of the compilation, bundled for easy passing around (regcomp.c)."
mutable struct vars{C}
    re::Union{
        Nothing,
        regex_t{
            Union{guts{charA, vars{charA}}, guts{charW, vars{charW}}}, fns{typeof(rfree)}
        }
    }
    string::Vector{C}                               # what `now` and `stop` point into
    now::Int                                        # scan pointer into string
    stop::Int                                       # end of string
    savestring::Vector{C}                           # saved string, now and stop for "subroutine call"
    savenow::Int
    savestop::Int
    err::Int                                        # error code (0 if none)
    cflags::Int                                     # copy of compile flags
    lasttype::Char                                  # type of previous token
    nexttype::Char                                  # type of next token
    nextvalue::Int                                  # value (if any) of next token
    lexcon::Int                                     # lexical context type (see regc_lex.jl)
    nsubexp::Int                                    # subexpression count
    subs::Vector{Union{Nothing, subre}}             # subRE vector; subexpression `n` is at n + 1
    nsubs::Int                                      # length of vector
    nfa::nfa{C, vars{C}}                            # the NFA
    cm::colormap{C, vars{C}}                        # character color map
    nlcolor::color                                  # color of newline
    wordchrs::Union{Nothing, state}                 # state in nfa holding word-char outarcs
    tree::Union{Nothing, subre}                     # subexpression tree
    treechain::Union{Nothing, subre}                # all tree nodes allocated
    treefree::Union{Nothing, subre}                 # any free tree nodes
    ntree::Int                                      # number of tree nodes
    cv::Union{Nothing, cvec{C}}                     # interface cvec
    cv2::Union{Nothing, cvec{C}}                    # utility cvec
    mcces::Union{Nothing, cvec{C}}                  # collating-element information
    mccepbegin::state                               # in nfa, start of MCCE prototypes
    mccepend::state                                 # in nfa, end of MCCE prototypes
    lacons::Vector{subre}                           # lookahead-constraint vector; constraint `n` is at n + 1
    nlacons::Int                                    # size of lacons
    vars{C}() where {C} = new{C}()
end

# ORIGINAL: C's `regex_t`, which hides `struct guts` behind a pointer: the one instance of the record of regex.jl.
"A compiled regular expression, of characters of either width."
const regex = regex_t{
    Union{guts{charA, vars{charA}}, guts{charW, vars{charW}}}, fns{typeof(rfree)}
}

# PORT: regcomp.c ISCELEADER
ISCELEADER(v::vars, c::Int)::Bool = (mcces=v.mcces; mcces !== nothing && haschr(mcces, c))

# parsing macros; most know that `v' is the struct vars pointer

# PORT: regcomp.c NEXT
"Advance by one token (regcomp.c)."
NEXT(v::vars)::Bool = next(v)
# PORT: regcomp.c SEE
"Is the next token this (regcomp.c)?"
SEE(v::vars, t::Char)::Bool = v.nexttype == t
# PORT: regcomp.c EAT
"If the next token is this, swallow it (regcomp.c)."
EAT(v::vars, t::Char)::Bool = SEE(v, t) && next(v)
# PORT: regcomp.c VISERR
"Have we seen an error yet (regcomp.c)?"
VISERR(vv::vars)::Bool = vv.err != 0
# PORT: regcomp.c ISERR
ISERR(v::vars)::Bool = VISERR(v)
# PORT: regcomp.c VERR
"Record an error; the first one stays (regcomp.c)."
function VERR(vv::vars, e::Int)::Nothing
    vv.nexttype = EOS
    vv.err == 0 && (vv.err = e)
    return nothing
end
# PORT: regcomp.c ERR
ERR(v::vars, e::Int)::Nothing = VERR(v, e)
# PORT: regcomp.c INSIST
"If the condition is false, error (regcomp.c)."
INSIST(v::vars, c::Bool, e::Int)::Nothing = c ? nothing : ERR(v, e)
# PORT: regcomp.c NOTE
"Note a visible condition (regcomp.c)."
function NOTE(v::vars, b::Integer)::Nothing
    (v.re::regex).re_info |= b
    return nothing
end
# PORT: regcomp.c EMPTYARC
EMPTYARC(v::vars, x::state, y::state)::Nothing = newarc(v.nfa, EMPTY, 0, x, y)

# PORT: regcomp.c EMPTY
# token type codes, some also used as NFA arc types; one constant per #define
const EMPTY = 'n'                                   # no token present
const EOS = 'e'                                     # end of string
const PLAIN = 'p'                                   # ordinary character
const DIGIT = 'd'                                   # digit (in bound)
const BACKREF = 'b'                                 # back reference
const COLLEL = 'I'                                  # start of [.
const ECLASS = 'E'                                  # start of [=
const CCLASS = 'C'                                  # start of [:
const END = 'X'                                     # end of [. [= [:
const RANGE = 'R'                                   # - within [] which might be range delim.
const LACON = 'L'                                   # lookahead constraint subRE
const AHEAD = 'a'                                   # color-lookahead arc
const BEHIND = 'r'                                  # color-lookbehind arc
const WBDRY = 'w'                                   # word boundary constraint
const NWBDRY = 'W'                                  # non-word-boundary constraint
const SBEGIN = 'A'                                  # beginning of string (even if not BOL)
const SEND = 'Z'                                    # end of string (even if not EOL)

# PORT: regcomp.c COLORED
"Is an arc colored, and hence on a color chain (regcomp.c)?"
COLORED(a::arc{state})::Bool = a.type == PLAIN || a.type == AHEAD || a.type == BEHIND

# PORT: regcomp.c compile
"Compile the first `len` characters of `string` as a regular expression; an error code (regcomp.c)."
function compile(re::regex, string::Vector{C}, len::Int, flags::Int)::Int where {C}
    # sanity checks
    flags & REG_QUOTE != 0 &&
        flags & (REG_ADVANCED | REG_EXPANDED | REG_NEWLINE) != 0 &&
        return REG_INVARG
    flags & REG_EXTENDED == 0 && flags & REG_ADVF != 0 && return REG_INVARG

    # initial setup (after which freev() is callable)
    v = vars{C}()
    v.re = re
    v.string = string
    v.now = 1
    v.stop = v.now + len
    v.savestring = string
    v.savenow = 0
    v.savestop = 0
    v.err = 0
    v.cflags = flags
    v.lasttype = EMPTY                              # C sets the four when the scan starts
    v.nexttype = EMPTY
    v.nextvalue = 0
    v.lexcon = 0
    v.nsubexp = 0
    v.nsubs = 10
    v.subs = Union{Nothing, subre}[nothing for _ in 1:(v.nsubs)]
    v.nlcolor = COLORLESS
    v.wordchrs = nothing
    v.tree = nothing
    v.treechain = nothing
    v.treefree = nothing
    v.ntree = 0
    v.cv = nothing
    v.cv2 = nothing
    v.mcces = nothing
    v.lacons = subre[]
    v.nlacons = 0
    re.re_magic = REMAGIC
    re.re_info = 0                                  # bits get set during parse
    re.re_csize = sizeof(C)
    re.re_guts = nothing
    re.re_fns = fns(rfree)

    # more complex setup, malloced things
    g = guts{C, vars{C}}()
    re.re_guts = g
    initcm(v, g.cmap)
    v.cm = g.cmap
    n = newnfa(v, v.cm, nothing)
    (n === nothing || ISERR(v)) && return freev(v, v.err)
    v.nfa = n
    v.cv = newcvec(C, 100, 20, 10)
    i = nmcces(v)
    if i > 0
        mcces = allmcces(v, newcvec(C, nleaders(v), 0, i))
        v.mcces = mcces
        leaders(v, mcces)
        addmcce(mcces, C[], 0, 0)                   # dummy
    end
    ISERR(v) && return freev(v, v.err)

    # parsing
    lexstart(v)                                     # also handles prefixes
    if v.cflags & REG_NLSTOP != 0 || v.cflags & REG_NLANCH != 0
        # assign newline a unique color
        v.nlcolor = subcolor(v.cm, newline())
        okcolors(v.nfa, v.cm)
    end
    ISERR(v) && return freev(v, v.err)
    tree = parse(v, EOS, PLAIN, v.nfa.init, v.nfa.final)
    v.tree = tree
    (tree === nothing || ISERR(v)) && return freev(v, v.err)

    # finish setup of nfa and its subre tree
    specialcolors(v.nfa)
    ISERR(v) && return freev(v, v.err)
    optst(v, tree)
    v.ntree = numst(tree, 1)
    markst(tree)
    cleanst(v)

    # build compacted NFAs for tree and lacons
    re.re_info |= nfatree(v, tree)
    ISERR(v) && return freev(v, v.err)
    for i in 1:(v.nlacons - 1)
        nfanode(v, v.lacons[i + 1])
    end
    ISERR(v) && return freev(v, v.err)
    tree.flags & SHORTER != 0 && NOTE(v, REG_USHORTEST)

    # build compacted NFAs for tree, lacons, fast search
    # can sacrifice main NFA now, so use it as work area
    optimize(v.nfa)
    ISERR(v) && return freev(v, v.err)
    makesearch(v, v.nfa)
    ISERR(v) && return freev(v, v.err)
    compact(v.nfa, g.search)
    ISERR(v) && return freev(v, v.err)

    # looks okay, package it up
    re.re_nsub = v.nsubexp
    v.re = nothing                                  # freev no longer frees re
    g.magic = GUTSMAGIC
    g.cflags = v.cflags
    g.info = re.re_info
    g.nsub = re.re_nsub
    g.tree = tree
    v.tree = nothing
    g.ntree = v.ntree
    g.icase = v.cflags & REG_ICASE != 0
    g.lacons = v.lacons
    v.lacons = subre[]
    g.nlacons = v.nlacons
    v.nlacons = 0

    g.cmap.v = nothing                              # C leaves the pointer to its dead local variable; nothing reads it
    return freev(v, 0)
end

# PORT: regcomp.c compile as re_compileA
"`compile` for an expression of 8-bit characters (regcompA.c)."
re_compileA(re::regex, string::Vector{charA}, len::Int, flags::Int)::Int =
    compile(re, string, len, flags)

# PORT: regcomp.c compile as re_compileW
"`compile` for an expression of wide characters (regcompW.c)."
re_compileW(re::regex, string::Vector{charW}, len::Int, flags::Int)::Int =
    compile(re, string, len, flags)

# PORT: regcomp.c moresubs
"Enlarge the subRE vector (regcomp.c)."
function moresubs(v::vars, wanted::Int)::Nothing
    n = wanted * 3 ÷ 2 + 1
    while v.nsubs < n
        push!(v.subs, nothing)
        v.nsubs += 1
    end
    return nothing
end

# PORT: regcomp.c freev
"""
Free the substructures of `v` where necessary. Optionally does error-number setting, and always returns error code (if
any), to make error-handling code terser (regcomp.c).
"""
function freev(v::vars, err::Int)::Int
    re = v.re
    re === nothing || rfree(re)
    isdefined(v, :nfa) && freenfa(v.nfa)
    tree = v.tree
    tree === nothing || freesubre(v, tree)
    v.treechain === nothing || cleanst(v)
    cv = v.cv
    cv === nothing || freecvec(cv)
    cv2 = v.cv2
    cv2 === nothing || freecvec(cv2)
    mcces = v.mcces
    mcces === nothing || freecvec(mcces)
    v.nlacons > 0 && freelacons(v.lacons, v.nlacons)
    err == 0 || ERR(v, err)                         # C calls ERR in any case: a nop if err==0

    return v.err
end

# PORT: regcomp.c makesearch
"Turn an NFA into a search NFA (implicit prepend of .*?). NFA must have been optimize()d already (regcomp.c)."
function makesearch(v::vars, nfa::nfa)::Nothing
    pre = nfa.pre

    # no loops are needed if it's anchored
    a = pre.outs
    while a !== nothing
        (a.co != nfa.bos[1] && a.co != nfa.bos[2]) && break
        a = a.outchain
    end
    if a !== nothing
        # add implicit .* in front
        rainbow(nfa, v.cm, PLAIN, COLORLESS, pre, pre)

        # and ^* and \A* too -- not always necessary, but harmless
        newarc(nfa, PLAIN, nfa.bos[1], pre, pre)
        newarc(nfa, PLAIN, nfa.bos[2], pre, pre)
    end

    # Now here's the subtle part.  Because many REs have no lookback constraints, often knowing when you were in the pre
    # state tells you little; it's the next state(s) that are informative.  But some of them may have other inarcs, i.e. it
    # may be possible to make actual progress and then return to one of them.  We must de-optimize such cases, splitting
    # each such state into progress and no-progress states.

    # first, make a list of the states
    slist = nothing
    a = pre.outs
    while a !== nothing
        s = a.to
        b = s.ins
        while b !== nothing
            b.from !== pre && break
            b = b.inchain
        end
        if b !== nothing                            # must be split
            if s.tmp === nothing                    # if not already in the list
                s.tmp = slist
                slist = s
            end
        end
        a = a.outchain
    end

    # do the splits
    s = slist
    while s !== nothing
        s2 = newstate(nfa)
        copyouts(nfa, s, s2)
        a = s.ins
        while a !== nothing
            b = a.inchain
            if a.from !== pre
                cparc(nfa, a, a.from, s2)
                freearc(nfa, a)
            end
            a = b
        end
        nexts = s.tmp
        s.tmp = nothing                             # clean up while we're at it
        s = nexts
    end
    return nothing
end

# PORT: regcomp.c parse
"""
Parse an RE; `nothing` on error. This is actually just the top level, which parses a bunch of branches tied together with
'|'.  They appear in the tree as the left children of a chain of '|' subres (regcomp.c).
"""
function parse(
    v::vars, stopper::Char, type::Char, init::state, final::state
)::Union{Nothing, subre}
    branches = subre(v, '|', LONGER, init, final)   # top level
    ISERR(v) && return nothing
    branch = branches                               # current branch
    firstbranch = true                              # is this the first branch?
    while true                                      # a branch
        if !firstbranch
            # need a place to hang it
            t = subre(v, '|', LONGER, init, final)
            branch.right = t
            ISERR(v) && return nothing
            branch = t
        end
        firstbranch = false
        left = newstate(v.nfa)                      # scaffolding for branch
        right = newstate(v.nfa)
        ISERR(v) && return nothing
        EMPTYARC(v, init, left)
        EMPTYARC(v, right, final)
        ISERR(v) && return nothing
        t = parsebranch(v, stopper, type, left, right, false)
        branch.left = t
        (t === nothing || ISERR(v)) && return nothing
        branch.flags |= UP(branch.flags | t.flags)
        if branch.flags & ~branches.flags != 0      # new flags
            t = branches
            while t !== branch
                t.flags |= branch.flags
                t = t.right::subre
            end
        end
        EAT(v, '|') || break
    end

    SEE(v, stopper) || ERR(v, REG_EPAREN)

    # optimize out simple cases
    if branch === branches                          # only one branch
        t = branch.left
        branch.left = nothing
        freesubre(v, branches)
        return t
    elseif !MESSY(branches.flags)                   # no interesting innards
        freesubre(v, branches.left)
        branches.left = nothing
        freesubre(v, branches.right)
        branches.right = nothing
        branches.op = '='
    end

    return branches
end

# PORT: regcomp.c parsebranch
"""
Parse one branch of an RE; `nothing` on error. This mostly manages concatenation, working closely with parseqatom().
Concatenated things are bundled up as much as possible, with separate ',' nodes introduced only when necessary due to
substructure (regcomp.c).
"""
function parsebranch(
    v::vars, stopper::Char, type::Char, left::state, right::state, partial::Bool
)::Union{Nothing, subre}
    lp = left                                       # left end of current construct
    seencontent = false                             # is there anything in this branch yet?
    t = subre(v, '=', 0, left, right)               # op '=' is tentative
    ISERR(v) && return nothing

    # Insert a \A (SBEGIN) in each toplevel branch
    if stopper == EOS && !partial && v.cflags & REG_BOSONLY != 0
        newarc(v.nfa, '^', 0, lp, right)
        newarc(v.nfa, '^', 1, lp, right)
        seencontent = true
    end

    while !SEE(v, '|') && !SEE(v, stopper) && !SEE(v, EOS)
        if seencontent                              # implicit concat operator
            lp = newstate(v.nfa)
            ISERR(v) && return nothing
            moveins(v.nfa, right, lp)
        end
        seencontent = true

        # NB, recursion in parseqatom() may swallow rest of branch
        parseqatom(v, stopper, type, lp, right, t)
    end

    if !seencontent                                 # empty branch
        partial || NOTE(v, REG_UUNSPEC)
        EMPTYARC(v, left, right)
    end

    return t
end

# PORT: regcomp.c parseqatom
"""
Parse one quantified atom or constraint of an RE. The bookkeeping near the end cooperates very closely with
parsebranch(); in particular, it contains a recursion that can involve parsing the rest of the branch, making this
function's name somewhat inaccurate (regcomp.c).
"""
function parseqatom(
    v::vars, stopper::Char, type::Char, lp::state, rp::state, top::subre
)::Nothing
    # initial bookkeeping
    atom = nothing                                  # atom's subtree
    subno = 0                                       # capturing-parens or backref number

    # an atom or constraint...
    atomtype = v.nexttype
    if atomtype == ')'
        # an unbalanced paren
        if v.cflags & REG_ADVANCED != REG_EXTENDED
            ERR(v, REG_EPAREN)
            return nothing
        end
        # legal in EREs due to specification botch
        NOTE(v, REG_UPBOTCH)
        # fallthrough into case PLAIN
    end
    # first, constraints, which end by returning
    if atomtype == '^'
        ARCV(v, '^', 1, lp, rp)
        v.cflags & REG_NLANCH == 0 || ARCV(v, BEHIND, v.nlcolor, lp, rp)
        NEXT(v)
        return nothing
    elseif atomtype == '$'
        ARCV(v, '$', 1, lp, rp)
        v.cflags & REG_NLANCH == 0 || ARCV(v, AHEAD, v.nlcolor, lp, rp)
        NEXT(v)
        return nothing
    elseif atomtype == SBEGIN
        ARCV(v, '^', 1, lp, rp)                     # BOL
        ARCV(v, '^', 0, lp, rp)                     # or BOS
        NEXT(v)
        return nothing
    elseif atomtype == SEND
        ARCV(v, '$', 1, lp, rp)                     # EOL
        ARCV(v, '$', 0, lp, rp)                     # or EOS
        NEXT(v)
        return nothing
    elseif atomtype == '<'
        wordchrs(v)                                 # does NEXT()
        s = newstate(v.nfa)
        ISERR(v) && return nothing
        nonword(v, BEHIND, lp, s)
        word(v, AHEAD, s, rp)
        return nothing
    elseif atomtype == '>'
        wordchrs(v)                                 # does NEXT()
        s = newstate(v.nfa)
        ISERR(v) && return nothing
        word(v, BEHIND, lp, s)
        nonword(v, AHEAD, s, rp)
        return nothing
    elseif atomtype == WBDRY
        wordchrs(v)                                 # does NEXT()
        s = newstate(v.nfa)
        ISERR(v) && return nothing
        nonword(v, BEHIND, lp, s)
        word(v, AHEAD, s, rp)
        s = newstate(v.nfa)
        ISERR(v) && return nothing
        word(v, BEHIND, lp, s)
        nonword(v, AHEAD, s, rp)
        return nothing
    elseif atomtype == NWBDRY
        wordchrs(v)                                 # does NEXT()
        s = newstate(v.nfa)
        ISERR(v) && return nothing
        word(v, BEHIND, lp, s)
        word(v, AHEAD, s, rp)
        s = newstate(v.nfa)
        ISERR(v) && return nothing
        nonword(v, BEHIND, lp, s)
        nonword(v, AHEAD, s, rp)
        return nothing
    elseif atomtype == LACON                        # lookahead constraint
        pos = v.nextvalue                           # positive lookahead?
        NEXT(v)
        s = newstate(v.nfa)
        s2 = newstate(v.nfa)
        ISERR(v) && return nothing
        t = parse(v, ')', LACON, s, s2)
        freesubre(v, t)                             # internal structure irrelevant
        NEXT(v)
        n = newlacon(v, s, s2, pos)
        ISERR(v) && return nothing
        ARCV(v, LACON, n, lp, rp)
        return nothing
        # then errors, to get them out of the way
    elseif atomtype == '*' || atomtype == '+' || atomtype == '?' || atomtype == '{'
        ERR(v, REG_BADRPT)
        return nothing
        # then plain characters, and minor variants on that theme
    elseif atomtype == PLAIN || atomtype == ')'
        onechr(v, v.nextvalue, lp, rp)
        okcolors(v.nfa, v.cm)
        ISERR(v) && return nothing
        NEXT(v)
    elseif atomtype == '['
        if v.nextvalue == 1
            bracket(v, lp, rp)
        else
            cbracket(v, lp, rp)
        end
        NEXT(v)
    elseif atomtype == '.'
        rainbow(
            v.nfa,
            v.cm,
            PLAIN,
            v.cflags & REG_NLSTOP != 0 ? Int(v.nlcolor) : COLORLESS,
            lp,
            rp
        )
        NEXT(v)
        # and finally the ugly stuff
    elseif atomtype == '('                          # value flags as capturing or non
        cap = type != LACON && v.nextvalue != 0     # capturing parens?
        if cap
            v.nsubexp += 1
            subno = v.nsubexp
            subno >= v.nsubs && moresubs(v, subno)
        else
            atomtype = PLAIN                        # something that's not '('
        end
        NEXT(v)
        # need new endpoints because tree will contain pointers
        s = newstate(v.nfa)
        s2 = newstate(v.nfa)
        ISERR(v) && return nothing
        EMPTYARC(v, lp, s)
        EMPTYARC(v, s2, rp)
        ISERR(v) && return nothing
        inner = parse(v, ')', PLAIN, s, s2)
        NEXT(v)
        (inner === nothing || ISERR(v)) && return nothing
        atom = inner
        if cap
            v.subs[subno + 1] = inner
            t = subre(v, '(', inner.flags | CAP, lp, rp)
            ISERR(v) && return nothing
            t.subno = subno
            t.left = inner
            atom = t
        end
        # postpone everything else pending possible {0}
    elseif atomtype == BACKREF                      # the Feature From The Black Lagoon
        INSIST(v, type != LACON, REG_ESUBREG)
        INSIST(v, v.nextvalue < v.nsubs && v.subs[v.nextvalue + 1] !== nothing, REG_ESUBREG)
        ISERR(v) && return nothing
        atom = subre(v, 'b', BACKR, lp, rp)
        subno = v.nextvalue
        atom.subno = subno
        EMPTYARC(v, lp, rp)                         # temporarily, so there's something
        NEXT(v)
    else
        ERR(v, REG_ASSERT)
        return nothing
    end

    # ...and an atom may be followed by a quantifier
    m = 1
    n = 1
    qprefer = 0                                     # quantifier short/long preference
    if SEE(v, '*')
        m = 0
        n = INFINITY
        qprefer = v.nextvalue != 0 ? LONGER : SHORTER
        NEXT(v)
    elseif SEE(v, '+')
        m = 1
        n = INFINITY
        qprefer = v.nextvalue != 0 ? LONGER : SHORTER
        NEXT(v)
    elseif SEE(v, '?')
        m = 0
        n = 1
        qprefer = v.nextvalue != 0 ? LONGER : SHORTER
        NEXT(v)
    elseif SEE(v, '{')
        NEXT(v)
        m = scannum(v)
        if EAT(v, ',')
            n = SEE(v, DIGIT) ? scannum(v) : INFINITY
            if m > n
                ERR(v, REG_BADBR)
                return nothing
            end
            # {m,n} exercises preference, even if it's {m,m}
            qprefer = v.nextvalue != 0 ? LONGER : SHORTER
        else
            n = m
            # {m} passes operand's preference through
            qprefer = 0
        end
        if !SEE(v, '}')                             # catches errors too
            ERR(v, REG_BADBR)
            return nothing
        end
        NEXT(v)
    end

    # annoying special case:  {0} or {0,0} cancels everything
    if m == 0 && n == 0
        atom === nothing || freesubre(v, atom)
        atomtype == '(' && (v.subs[subno + 1] = nothing)
        delsub(v.nfa, lp, rp)
        EMPTYARC(v, lp, rp)
        return nothing
    end

    # if not a messy case, avoid hard part
    f = top.flags | qprefer | (atom === nothing ? 0 : atom.flags)
    if atomtype != '(' && atomtype != BACKREF && !MESSY(UP(f))
        (m == 1 && n == 1) || repeat(v, lp, rp, m, n)
        atom === nothing || freesubre(v, atom)
        top.flags = f
        return nothing
    end

    # hard part:  something messy
    # That is, capturing parens, back reference, short/long clash, or an atom with substructure containing one of those.

    # now we'll need a subre for the contents even if they're boring
    if atom === nothing
        atom = subre(v, '=', 0, lp, rp)
        ISERR(v) && return nothing
    end
    return _qatomhard(v, stopper, type, lp, rp, top, atom, atomtype, subno, m, n, qprefer)
end

# ORIGINAL: the second half of parseqatom, from "prepare a general-purpose state skeleton" on: a function of its own so
# that the atom, which is there from here on, has a concrete type.
"The hard part of parseqatom: an atom with captures, a back reference or a clash of preferences."
function _qatomhard(
    v::vars,
    stopper::Char,
    type::Char,
    lp::state,
    rp::state,
    top::subre,
    atom::subre,
    atomtype::Char,
    subno::Int,
    m::Int,
    n::Int,
    qprefer::Int
)::Nothing
    # prepare a general-purpose state skeleton
    #
    #    ---> [s] ---prefix---> [begin] ---atom---> [end] ----rest---> [rp]
    #   /                                            /
    # [lp] ----> [s2] ----bypass---------------------
    #
    # where bypass is an empty, and prefix is some repetitions of atom
    abegin = newstate(v.nfa)                        # first, new endpoints for the atom
    aend = newstate(v.nfa)
    ISERR(v) && return nothing
    moveouts(v.nfa, lp, abegin)
    moveins(v.nfa, rp, aend)
    ISERR(v) && return nothing
    atom.begin_ = abegin
    atom.end_ = aend
    s = newstate(v.nfa)                             # and spots for prefix and bypass
    s2 = newstate(v.nfa)
    ISERR(v) && return nothing
    EMPTYARC(v, lp, s)
    EMPTYARC(v, lp, s2)
    ISERR(v) && return nothing

    # break remaining subRE into x{...} and what follows
    t = subre(v, '.', COMBINE(qprefer, atom.flags), lp, rp)
    t.left = atom
    atomp = t                                       # the node whose `left` is the pointer to atom
    # here we should recurse... but we must postpone that to the end

    # split top into prefix and remaining
    top.left = subre(v, '=', top.flags, top.begin_::state, lp)
    top.op = '.'
    top.right = t

    # if it's a backref, now is the time to replicate the subNFA
    if atomtype == BACKREF
        delsub(v.nfa, abegin, aend)
        # and here's why the recursion got postponed:  it must wait until the skeleton is filled in, because it may hit a
        # backref that wants to copy the filled-in skeleton
        sub = v.subs[subno + 1]::subre
        dupnfa(v.nfa, sub.begin_::state, sub.end_::state, abegin, aend)
        ISERR(v) && return nothing
    end

    # it's quantifier time; first, turn x{0,...} into x{1,...}|empty
    if m == 0
        EMPTYARC(v, s2, aend)                       # the bypass
        f = COMBINE(qprefer, atom.flags)
        t = subre(v, '|', f, lp, aend)
        ISERR(v) && return nothing
        t.left = atom
        tr = subre(v, '|', PREF(f), s2, aend)
        t.right = tr
        ISERR(v) && return nothing
        tr.left = subre(v, '=', 0, s2, aend)
        ISERR(v) && return nothing
        atomp.left = t
        atomp = t
        m = 1
    end

    # deal with the rest of the quantifier
    if atomtype == BACKREF
        # special case:  backrefs have internal quantifiers
        EMPTYARC(v, s, abegin)                      # empty prefix
        # just stuff everything into atom
        repeat(v, abegin, aend, m, n)
        atom.min = m
        atom.max = n
        atom.flags |= COMBINE(qprefer, atom.flags)
    elseif m == 1 && n == 1
        # no/vacuous quantifier:  done
        EMPTYARC(v, s, abegin)                      # empty prefix
    else
        # turn x{m,n} into x{m-1,n-1}x, with capturing parens in only second x
        dupnfa(v.nfa, abegin, aend, s, abegin)
        repeat(v, s, abegin, m - 1, n == INFINITY ? n : n - 1)
        f = COMBINE(qprefer, atom.flags)
        t = subre(v, '.', f, s, aend)               # prefix and atom
        ISERR(v) && return nothing
        t.left = subre(v, '=', PREF(f), s, abegin)
        ISERR(v) && return nothing
        t.right = atom
        atomp.left = t
    end

    # and finally, look after that postponed recursion
    t = top.right::subre
    if !(SEE(v, '|') || SEE(v, stopper) || SEE(v, EOS))
        rest = parsebranch(v, stopper, type, aend, rp, true)
        t.right = rest
        rest === nothing && return nothing          # only where C's malloc fails
    else
        EMPTYARC(v, aend, rp)
        rest = subre(v, '=', 0, aend, rp)
        t.right = rest
    end
    t.flags |= COMBINE(t.flags, rest.flags)
    top.flags |= COMBINE(top.flags, t.flags)
    return nothing
end

# PORT: regcomp.c ARCV
"A new arc from `lp` to `rp` (regcomp.c)."
ARCV(v::vars, t::Char, val::pcolor, lp::state, rp::state)::Nothing =
    newarc(v.nfa, t, val, lp, rp)

# PORT: regcomp.c nonword
"Generate arcs for non-word-character ahead or behind (regcomp.c)."
function nonword(v::vars, dir::Char, lp::state, rp::state)::Nothing
    anchor = dir == AHEAD ? '$' : '^'

    newarc(v.nfa, anchor, 1, lp, rp)
    newarc(v.nfa, anchor, 0, lp, rp)
    colorcomplement(v.nfa, v.cm, dir, v.wordchrs::state, lp, rp)
    # (no need for special attention to \n)
    return nothing
end

# PORT: regcomp.c word
"Generate arcs for word character ahead or behind (regcomp.c)."
function word(v::vars, dir::Char, lp::state, rp::state)::Nothing
    cloneouts(v.nfa, v.wordchrs::state, lp, rp, dir)
    # (no need for special attention to \n)
    return nothing
end

# PORT: regcomp.c scannum
"Scan a number; the value, <= DUPMAX (regcomp.c)."
function scannum(v::vars)::Int
    n = 0
    while SEE(v, DIGIT) && n < DUPMAX
        n = n * 10 + v.nextvalue
        NEXT(v)
    end
    if SEE(v, DIGIT) || n > DUPMAX
        ERR(v, REG_BADBR)
        return 0
    end
    return n
end

# PORT: regcomp.c SOME
const SOME = 2
# PORT: regcomp.c INF
const INF = 3
# PORT: regcomp.c PAIR
PAIR(x::Int, y::Int)::Int = x * 4 + y
# PORT: regcomp.c REDUCE
REDUCE(x::Int)::Int = x == INFINITY ? INF : (x > 1 ? SOME : x)

# PORT: regcomp.c repeat
"""
Replicate a subNFA for quantifiers. The duplication sequences used here are chosen carefully so that any pointers starting
out pointing into the subexpression end up pointing into the last occurrence.  (Note that it may not be strung between
the same left and right end states, however!)  This used to be important for the subRE tree, although the important bits
are now handled by the in-line code in parse(), and when this is called, it doesn't matter any more (regcomp.c).
"""
function repeat(v::vars, lp::state, rp::state, m::Int, n::Int)::Nothing
    rm = REDUCE(m)
    rn = REDUCE(n)

    pair = PAIR(rm, rn)
    if pair == PAIR(0, 0)                           # empty string
        delsub(v.nfa, lp, rp)
        EMPTYARC(v, lp, rp)
    elseif pair == PAIR(0, 1)                       # do as x|
        EMPTYARC(v, lp, rp)
    elseif pair == PAIR(0, SOME)                    # do as x{1,n}|
        repeat(v, lp, rp, 1, n)
        ISERR(v) && return nothing
        EMPTYARC(v, lp, rp)
    elseif pair == PAIR(0, INF)                     # loop x around
        s = newstate(v.nfa)
        ISERR(v) && return nothing
        moveouts(v.nfa, lp, s)
        moveins(v.nfa, rp, s)
        EMPTYARC(v, lp, s)
        EMPTYARC(v, s, rp)
    elseif pair == PAIR(1, 1)                       # no action required
    elseif pair == PAIR(1, SOME)                    # do as x{0,n-1}x = (x{1,n-1}|)x
        s = newstate(v.nfa)
        ISERR(v) && return nothing
        moveouts(v.nfa, lp, s)
        dupnfa(v.nfa, s, rp, lp, s)
        ISERR(v) && return nothing
        repeat(v, lp, s, 1, n - 1)
        ISERR(v) && return nothing
        EMPTYARC(v, lp, s)
    elseif pair == PAIR(1, INF)                     # add loopback arc
        s = newstate(v.nfa)
        s2 = newstate(v.nfa)
        ISERR(v) && return nothing
        moveouts(v.nfa, lp, s)
        moveins(v.nfa, rp, s2)
        EMPTYARC(v, lp, s)
        EMPTYARC(v, s2, rp)
        EMPTYARC(v, s2, s)
    elseif pair == PAIR(SOME, SOME) || pair == PAIR(SOME, INF)
        # do as x{m-1,n-1}x, or as x{m-1,}x
        s = newstate(v.nfa)
        ISERR(v) && return nothing
        moveouts(v.nfa, lp, s)
        dupnfa(v.nfa, s, rp, lp, s)
        ISERR(v) && return nothing
        repeat(v, lp, s, m - 1, rn == INF ? n : n - 1)
    else
        ERR(v, REG_ASSERT)
    end
    return nothing
end

# PORT: regcomp.c bracket
"""
Handle a non-complemented bracket expression. Also called from cbracket for complemented bracket expressions
(regcomp.c).
"""
function bracket(v::vars, lp::state, rp::state)::Nothing
    NEXT(v)
    while !SEE(v, ']') && !SEE(v, EOS)
        brackpart(v, lp, rp)
    end
    okcolors(v.nfa, v.cm)
    return nothing
end

# PORT: regcomp.c cbracket
"""
Handle a complemented bracket expression. We do it by calling bracket() with dummy endpoints, and then complementing the
result.  The alternative would be to invoke rainbow(), and then delete arcs as the b.e. is seen... but that gets messy
(regcomp.c).
"""
function cbracket(v::vars, lp::state, rp::state)::Nothing
    left = newstate(v.nfa)
    right = newstate(v.nfa)

    ISERR(v) && return nothing
    bracket(v, left, right)
    v.cflags & REG_NLSTOP == 0 || newarc(v.nfa, PLAIN, v.nlcolor, left, right)
    ISERR(v) && return nothing

    # easy part of complementing
    colorcomplement(v.nfa, v.cm, PLAIN, left, lp, rp)
    ISERR(v) && return nothing
    mcces = v.mcces
    if mcces === nothing                            # no MCCEs -- we're done
        dropstate(v.nfa, left)
        freestate(v.nfa, right)
        return nothing
    end

    # but complementing gets messy in the presence of MCCEs...
    NOTE(v, REG_ULOCALE)
    for i in 1:(mcces.nchrs)
        co = GETCOLOR(v.cm, Int(mcces.chrs[i]))
        a = findarc(lp, PLAIN, co)                  # arc from lp
        ba = findarc(left, PLAIN, co)               # arc from left, from bracket()
        ba === nothing && freearc(v.nfa, a::arc{state})
        s = newstate(v.nfa)
        ISERR(v) && return nothing
        newarc(v.nfa, PLAIN, co, lp, s)
        ISERR(v) && return nothing
        pa = findarc(v.mccepbegin, PLAIN, co)::arc{state}   # MCCE-prototype arc
        if ba === nothing                           # easy case, need all of them
            cloneouts(v.nfa, pa.to, s, rp, PLAIN)
            newarc(v.nfa, '$', 1, s, rp)
            newarc(v.nfa, '$', 0, s, rp)
            colorcomplement(v.nfa, v.cm, AHEAD, pa.to, s, rp)
        else                                        # must be selective
            if findarc(ba.to, '$', 1) === nothing
                newarc(v.nfa, '$', 1, s, rp)
                newarc(v.nfa, '$', 0, s, rp)
                colorcomplement(v.nfa, v.cm, AHEAD, pa.to, s, rp)
            end
            p = pa.to.outs
            while p !== nothing
                findarc(ba.to, PLAIN, p.co) === nothing && newarc(v.nfa, PLAIN, p.co, s, rp)
                p = p.outchain
            end
            s.nouts == 0 && dropstate(v.nfa, s)     # limit of selectivity: none; frees arc too
        end
        ISERR(v) && return nothing
    end

    delsub(v.nfa, left, right)
    freestate(v.nfa, left)
    freestate(v.nfa, right)
    return nothing
end

# PORT: regcomp.c brackpart
"Handle one item (or range) within a bracket expression (regcomp.c)."
function brackpart(v::vars{C}, lp::state, rp::state)::Nothing where {C}
    icase = v.cflags & REG_ICASE != 0
    # parse something, get rid of special cases, take shortcuts
    if SEE(v, RANGE)                                # a-b-c or other botch
        ERR(v, REG_ERANGE)
        return nothing
    elseif SEE(v, PLAIN)
        c = v.nextvalue
        NEXT(v)
        # shortcut for ordinary chr (not range, not MCCE leader)
        if !SEE(v, RANGE) && !ISCELEADER(v, c)
            onechr(v, c, lp, rp)
            return nothing
        end
        startc = element(v, C[c % C], 1, 2)
        ISERR(v) && return nothing
    elseif SEE(v, COLLEL)
        src = v.string                              # what the two pointers point into
        startp = v.now
        endp = scanplain(v)
        INSIST(v, startp < endp, REG_ECOLLATE)
        ISERR(v) && return nothing
        startc = element(v, src, startp, endp)
        ISERR(v) && return nothing
    elseif SEE(v, ECLASS)
        src = v.string
        startp = v.now
        endp = scanplain(v)
        INSIST(v, startp < endp, REG_ECOLLATE)
        ISERR(v) && return nothing
        startc = element(v, src, startp, endp)
        ISERR(v) && return nothing
        cv = eclass(v, startc, icase)
        ISERR(v) && return nothing
        dovec(v, cv, lp, rp)
        return nothing
    elseif SEE(v, CCLASS)
        src = v.string
        startp = v.now
        endp = scanplain(v)
        INSIST(v, startp < endp, REG_ECTYPE)
        ISERR(v) && return nothing
        cc = cclass(v, src, startp, endp, icase)
        (cc === nothing || ISERR(v)) && return nothing
        dovec(v, cc, lp, rp)
        return nothing
    else
        ERR(v, REG_ASSERT)
        return nothing
    end

    if SEE(v, RANGE)
        NEXT(v)
        if SEE(v, PLAIN) || SEE(v, RANGE)
            c = v.nextvalue
            NEXT(v)
            endc = element(v, C[c % C], 1, 2)
            ISERR(v) && return nothing
        elseif SEE(v, COLLEL)
            src = v.string
            startp = v.now
            endp = scanplain(v)
            INSIST(v, startp < endp, REG_ECOLLATE)
            ISERR(v) && return nothing
            endc = element(v, src, startp, endp)
            ISERR(v) && return nothing
        else
            ERR(v, REG_ERANGE)
            return nothing
        end
    else
        endc = startc
    end

    # Ranges are unportable.  Actually, standard C does guarantee that digits are contiguous, but making that an exception
    # is just too complicated.
    startc != endc && NOTE(v, REG_UUNPORT)
    cr = range(v, startc, endc, icase)
    (cr === nothing || ISERR(v)) && return nothing
    dovec(v, cr, lp, rp)
    return nothing
end

# PORT: regcomp.c scanplain
"""
Scan the PLAIN contents of [. etc.; just after the end of the sequence. Certain bits of trickery in regc_lex.jl know that
this code does not try to look past the final bracket of the [. etc (regcomp.c).
"""
function scanplain(v::vars)::Int
    NEXT(v)

    endp = v.now
    while SEE(v, PLAIN)
        endp = v.now
        NEXT(v)
    end

    NEXT(v)
    return endp
end

# PORT: regcomp.c leaders
"""
Process a cvec of collating elements to also include leaders. Also gives all characters involved their own colors, which
is almost certainly necessary, and sets up little disconnected subNFA (regcomp.c).
"""
function leaders(v::vars, cv::cvec)::Nothing
    v.mccepbegin = newstate(v.nfa)
    v.mccepend = newstate(v.nfa)
    ISERR(v) && return nothing

    for mcce in 1:(cv.nmcces)
        p = cv.mcces[mcce]
        leader = Int(cv.chrs[p])
        if !haschr(cv, leader)
            addchr(cv, leader)
            s = newstate(v.nfa)
            newarc(v.nfa, PLAIN, subcolor(v.cm, leader), v.mccepbegin, s)
            okcolors(v.nfa, v.cm)
        else
            a = findarc(v.mccepbegin, PLAIN, GETCOLOR(v.cm, leader))::arc{state}
            s = a.to
        end
        p += 1                                      # only 2-char MCCEs for now
        newarc(v.nfa, PLAIN, subcolor(v.cm, Int(cv.chrs[p])), s, v.mccepend)
        okcolors(v.nfa, v.cm)
    end
    return nothing
end

# PORT: regcomp.c onechr
"""
Fill in arcs for a plain character, and possible case complements. This is mostly a shortcut for efficient handling of
the common case (regcomp.c).
"""
function onechr(v::vars, c::Int, lp::state, rp::state)::Nothing
    if v.cflags & REG_ICASE == 0
        newarc(v.nfa, PLAIN, subcolor(v.cm, c), lp, rp)
        return nothing
    end

    # rats, need general case anyway...
    dovec(v, allcases(v, c), lp, rp)
    return nothing
end

# PORT: regcomp.c dovec
"""
Fill in arcs for each element of a cvec. This one has to handle the messy cases, like MCCEs and MCCE leaders (regcomp.c).
"""
function dovec(v::vars{C}, cv::cvec{C}, lp::state, rp::state)::Nothing where {C}
    # need a place to store leaders, if any
    leads = nothing
    if nmcces(v) > 0
        mcces = v.mcces::cvec{C}
        cv2 = v.cv2
        if cv2 === nothing || cv2.nchrs < mcces.nchrs
            leads = newcvec(C, mcces.nchrs, 0, mcces.nmcces)
            v.cv2 = leads
        else
            leads = clearcvec(cv2)
        end
    end

    # first, get the ordinary characters out of the way
    for i in 1:(cv.nchrs)
        ch = Int(cv.chrs[i])
        if !ISCELEADER(v, ch)
            newarc(v.nfa, PLAIN, subcolor(v.cm, ch), lp, rp)
            ISERR(v) && return nothing
        else
            l = leads::cvec{C}
            haschr(l, ch) || addchr(l, ch)
        end
    end

    # and the ranges
    for i in 1:(cv.nranges)
        from = Int(cv.ranges[2i - 1])
        to = Int(cv.ranges[2i])
        while from <= to
            ce = nextleader(v, from, to)
            ce == NOCELT && break
            from < ce && subrange(v, from, ce - 1, lp, rp)
            l = leads::cvec{C}
            haschr(l, ce) || addchr(l, ce)
            from = ce + 1
        end
        from <= to && subrange(v, from, to, lp, rp)
        ISERR(v) && return nothing
    end

    (leads === nothing || leads.nchrs == 0) && cv.nmcces == 0 && return nothing

    # deal with the MCCE leaders
    NOTE(v, REG_ULOCALE)
    l = leads::cvec{C}
    for i in 1:(l.nchrs)
        co = GETCOLOR(v.cm, Int(l.chrs[i]))
        a = findarc(lp, PLAIN, co)
        if a !== nothing
            s = a.to
        else
            s = newstate(v.nfa)
            ISERR(v) && return nothing
            newarc(v.nfa, PLAIN, co, lp, s)
            ISERR(v) && return nothing
        end
        pa = findarc(v.mccepbegin, PLAIN, co)::arc{state}   # arc in prototype
        ps = pa.to                                  # state in prototype
        newarc(v.nfa, '$', 1, s, rp)
        newarc(v.nfa, '$', 0, s, rp)
        colorcomplement(v.nfa, v.cm, AHEAD, ps, s, rp)
        ISERR(v) && return nothing
    end

    # and the MCCEs
    for i in 1:(cv.nmcces)
        p = cv.mcces[i]
        ch = Int(cv.chrs[p])
        if !singleton(v.cm, ch)
            ERR(v, REG_ASSERT)
            return nothing
        end
        co = GETCOLOR(v.cm, ch)
        a = findarc(lp, PLAIN, co)
        if a !== nothing
            s = a.to
        else
            s = newstate(v.nfa)
            ISERR(v) && return nothing
            newarc(v.nfa, PLAIN, co, lp, s)
            ISERR(v) && return nothing
        end
        co = GETCOLOR(v.cm, Int(cv.chrs[p + 1]))    # two chars, and only two, for now
        newarc(v.nfa, PLAIN, co, s, rp)
        ISERR(v) && return nothing
    end
    return nothing
end

# PORT: regcomp.c nextleader
"Find the next MCCE leader within range; NOCELT means none (regcomp.c)."
function nextleader(v::vars, from::Int, to::Int)::celt
    it = NOCELT

    mcces = v.mcces
    mcces === nothing && return it

    for i in 1:(mcces.nchrs)
        ch = Int(mcces.chrs[i])
        if from <= ch <= to
            (it == NOCELT || ch < it) && (it = ch)
        end
    end
    return it
end

# PORT: regcomp.c wordchrs
"""
Set up the word-chr list for word-boundary stuff, if needed. The list is kept as a bunch of arcs between two dummy
states; it's disposed of by the unreachable-states sweep in NFA optimization. Does NEXT().  Must not be called from any
unusual lexical context. This should be reconciled with the \\w etc. handling in regc_lex.jl, and should be cleaned up to
reduce dependencies on input scanning (regcomp.c).
"""
function wordchrs(v::vars)::Nothing
    if v.wordchrs !== nothing
        NEXT(v)                                     # for consistency
        return nothing
    end

    left = newstate(v.nfa)
    right = newstate(v.nfa)
    ISERR(v) && return nothing
    # fine point:  implemented with [::], and lexer will set REG_ULOCALE
    lexword(v)
    NEXT(v)
    bracket(v, left, right)
    NEXT(v)
    ISERR(v) && return nothing

    v.wordchrs = left
    return nothing
end

# PORT: regcomp.c subre as subre
"Allocate a subre (regcomp.c)."
function subre(v::vars, op::Char, flags::Int, begin_::state, end_::state)::subre
    ret = v.treefree
    if ret !== nothing
        v.treefree = ret.left
    else
        ret = subre()
        ret.chain = v.treechain
        v.treechain = ret
    end

    ret.op = op
    ret.flags = flags
    ret.retry = 0
    ret.subno = 0
    ret.min = 1
    ret.max = 1
    ret.left = nothing
    ret.right = nothing
    ret.begin_ = begin_
    ret.end_ = end_
    ZAPCNFA(ret.cnfa)

    return ret
end

# PORT: regcomp.c freesubre
"Free a subRE subtree (regcomp.c)."
function freesubre(v::Union{Nothing, vars}, sr::Union{Nothing, subre})::Nothing
    sr === nothing && return nothing

    left = sr.left
    left === nothing || freesubre(v, left)
    right = sr.right
    right === nothing || freesubre(v, right)

    freesrnode(v, sr)
    return nothing
end

# PORT: regcomp.c freesrnode
"Free one node in a subRE subtree (regcomp.c)."
function freesrnode(v::Union{Nothing, vars}, sr::subre)::Nothing
    NULLCNFA(sr.cnfa) || freecnfa(sr.cnfa)
    sr.flags = 0

    if v !== nothing
        sr.left = v.treefree
        v.treefree = sr
    end
    return nothing
end

# PORT: regcomp.c optst
"Optimize a subRE subtree (regcomp.c)."
function optst(v::vars, t::subre)::Nothing
    # recurse through children
    left = t.left
    left === nothing || optst(v, left)
    right = t.right
    right === nothing || optst(v, right)
    return nothing
end

# PORT: regcomp.c numst
"Number tree nodes (assigning retry indexes); the next number (regcomp.c)."
function numst(t::subre, start::Int)::Int
    i = start
    t.retry = i
    i += 1
    left = t.left
    left === nothing || (i = numst(left, i))
    right = t.right
    right === nothing || (i = numst(right, i))
    return i
end

# PORT: regcomp.c markst
"Mark tree nodes as INUSE (regcomp.c)."
function markst(t::subre)::Nothing
    t.flags |= INUSE
    left = t.left
    left === nothing || markst(left)
    right = t.right
    right === nothing || markst(right)
    return nothing
end

# PORT: regcomp.c cleanst
"Free any tree nodes not marked INUSE: C walks the chain to do so, the collector needs only its end (regcomp.c)."
function cleanst(v::vars)::Nothing
    v.treechain = nothing
    v.treefree = nothing                            # just on general principles
    return nothing
end

# PORT: regcomp.c nfatree
"Turn a subRE subtree into a tree of compacted NFAs; optimize results from top node (regcomp.c)."
function nfatree(v::vars, t::subre)::Int
    left = t.left
    left === nothing || nfatree(v, left)
    right = t.right
    right === nothing || nfatree(v, right)

    return nfanode(v, t)
end

# PORT: regcomp.c nfanode
"Do one NFA for nfatree; optimize results (regcomp.c)."
function nfanode(v::vars, t::subre)::Int
    ret = 0
    n = newnfa(v, v.cm, v.nfa)
    (n === nothing || ISERR(v)) && return 0
    dupnfa(n, t.begin_::state, t.end_::state, n.init, n.final)
    if !ISERR(v)
        specialcolors(n)
        ret = optimize(n)
    end
    ISERR(v) || compact(n, t.cnfa)

    freenfa(n)
    return ret
end

# PORT: regcomp.c newlacon
"Allocate a lookahead-constraint subRE; the lacon number (regcomp.c)."
function newlacon(v::vars, begin_::state, end_::state, pos::Int)::Int
    if v.nlacons == 0
        push!(v.lacons, subre(), subre())
        n = 1                                       # skip 0th
        v.nlacons = 2
    else
        push!(v.lacons, subre())
        n = v.nlacons
        v.nlacons += 1
    end
    sub = v.lacons[n + 1]
    sub.begin_ = begin_
    sub.end_ = end_
    sub.subno = pos
    ZAPCNFA(sub.cnfa)
    return n
end

# PORT: regcomp.c freelacons
"Free the lookahead-constraint subRE vector (regcomp.c)."
function freelacons(subs::Vector{subre}, n::Int)::Nothing
    for i in 1:(n - 1)                              # no 0th
        NULLCNFA(subs[i + 1].cnfa) || freecnfa(subs[i + 1].cnfa)
    end
    return nothing
end

# PORT: regcomp.c rfree
"Free a whole RE (insides of regfree) (regcomp.c)."
function rfree(re::regex)::Nothing
    re.re_magic != REMAGIC && return nothing

    re.re_magic = 0                                 # invalidate RE
    g = re.re_guts
    re.re_guts = nothing
    re.re_fns = nothing
    g === nothing && return nothing
    g.magic = 0
    freecm(g.cmap)
    g.tree === nothing || freesubre(nothing, g.tree)
    g.nlacons > 0 && freelacons(g.lacons, g.nlacons)
    NULLCNFA(g.search) || freecnfa(g.search)
    return nothing
end

include("regc_lex.jl")
include("regc_color.jl")
include("regc_nfa.jl")
include("regc_cvec.jl")
include("regc_locale.jl")
