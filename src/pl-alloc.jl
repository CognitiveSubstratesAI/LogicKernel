# UPSTREAM: swipl-devel src/pl-alloc.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-gc.h @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-incl.h @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): structure only, d755bdc4 — pl-alloc.c: cell-tag access behind pl-data.h macros, no change of value, order, error or side effect.
# What the kernel takes from SWI-Prolog's memory management (pl-alloc.c): raising a stack overflow
# as a Prolog error with the spare stack enabled (since V5d), and growing the argument stack.

# PORT: pl-alloc.c enableSpareStack as enableSpareStack!
# DIVERGES: the local stack's, in positions.
"""
Add the local stack's spare to its `max`, when there is one and its free room is below the spare's
size or `always` (pl-alloc.c); whether it did.
"""
function enableSpareStack!(ld::PL_local_data{T}, always::Bool)::Bool where {T}
    if ld.local_spare != 0 && (ld.lMax - ld.lTop < ld.local_def_spare || always)
        ld.lMax += ld.local_spare                   # s->max = addPointer(s->max, s->spare)
        ld.local_spare = 0
        return true
    end
    return false
end

# PORT: pl-alloc.c enableSpareStack as enableSpareStack_global!
# DIVERGES (since L1f f1b): the global stack's spare, a reserve in the one limit: enabling it returns it to the
# room under the limit (`_stacks_in_use`), which is that room (upstream: `roomStackP`).
"Release the global stack's spare when its room is below the spare's size or `always` (pl-alloc.c); whether it did."
function enableSpareStack_global!(ld::PL_local_data, always::Bool)::Bool
    if ld.global_spare != 0 &&
        (ld.stacks_limit - _stacks_in_use(ld, 0) < ld.global_def_spare || always)
        ld.global_spare = 0                         # s->max += s->spare; s->spare = 0
        return true
    end
    return false
end

# PORT: pl-alloc.c enableSpareStack as enableSpareStack_trail!
# DIVERGES (since L1f f1b): as `enableSpareStack_global!`, the trail's.
"Release the trail's spare when its room is below the spare's size or `always` (pl-alloc.c); whether it did."
function enableSpareStack_trail!(ld::PL_local_data, always::Bool)::Bool
    if ld.trail_spare != 0 &&
        (ld.stacks_limit - _stacks_in_use(ld, 0) < ld.trail_def_spare || always)
        ld.trail_spare = 0
        return true
    end
    return false
end

# PORT: pl-alloc.c enableSpareStacks as enableSpareStacks!
"Enable the spare stacks where they are needed (pl-alloc.c)."
function enableSpareStacks!(ld::PL_local_data{T})::Nothing where {T}
    enableSpareStack!(ld, false)                    # local
    enableSpareStack_global!(ld, false)
    enableSpareStack_trail!(ld, false)
    return nothing
end

# PORT: pl-alloc.c env_frames
# DIVERGES: a frame is a pool index (0 = NULL) and its parent is `parentFrame`'s (src/pl-wam.jl), which
# reads the parent of a query's top frame from the query record.
"The number of frames from frame `fr` out to the outermost one, over every open query (pl-alloc.c `env_frames`)."
function env_frames(ld::PL_local_data{T}, fr::Int)::Int where {T}
    count = 0
    while fr != 0
        count += 1
        fr = parentFrame(ld, fr)
    end
    return count
end

# PORT: pl-alloc.c choice_points
# DIVERGES: choice points and queries are pool indices (0 = NULL). As upstream, a chain that ends with
# no query left to continue in is not tested for: each query's first choice point is the one with no
# parent, so there is a query record for every such end.
"The number of choice points from `chp` on, over every open query (pl-alloc.c `choice_points`)."
function choice_points(ld::PL_local_data{T}, chp::Int)::Int where {T}
    count = 0
    qfr = ld.query                                  # QueryFrame qfr = LD->query
    while chp != 0
        count += 1
        if ld.choices[chp].parent != 0
            chp = ld.choices[chp].parent
        elseif qfr != 0
            q = ld.queries[qfr]
            @assert q.magic == QID_MAGIC
            chp = q.saved_bfr
            qfr = q.parent
        end
    end
    return count
end

# PORT: pl-alloc.c MAX_CYCLE
"The longest cycle of frames a stack overflow's context looks for (pl-alloc.c)."
const MAX_CYCLE = 20
# PORT: pl-alloc.c CYCLE_CTX
"The frames kept after a cycle, as its context (pl-alloc.c)."
const CYCLE_CTX = 1
# PORT: pl-alloc.c MAX_PRE_LOOP
"The frames a cycle may be preceded by: the frames tried as its start (pl-alloc.c)."
const MAX_PRE_LOOP = 20
# PORT: pl-alloc.c MIN_REPEAT
"The repetitions that make a cycle: one more than the walks compared (pl-alloc.c)."
const MIN_REPEAT = 100

# PORT: pl-alloc.c cycle_entry
# DIVERGES: the frame is a pool index (0 = NULL).
"One frame of the list a stack overflow's context shows (pl-alloc.c `cycle_entry`)."
struct cycle_entry
    frame::Int
end

# PORT: pl-alloc.c is_variant_frame
# (Its C type is `int` at 18168e62 and `bool` at af9e2e7e; the body is the same.)
# DIVERGES: frames are pool indices; `argFrameP(fr, i)` is the argument slot's LOCATION, so the test
# is `is_variant_ptr_cells` (src/pl-variant.jl, pl-variant.c `is_variant_ptr` on the cells).
"Whether frames `fr1` and `fr2` run one predicate with arguments that are pairwise variants (pl-alloc.c)."
function is_variant_frame(ld::PL_local_data{T}, fr1::Int, fr2::Int)::Bool where {T}
    f1 = ld.frames[fr1]
    f2 = ld.frames[fr2]
    if f1.predicate === f2.predicate
        arity = (f1.predicate::Definition{T}).arity    # fr1->predicate->functor->arity
        for i in 0:(arity - 1)
            is_variant_ptr_cells(
                ld, -(argFrameP(f1.base, i) + 1), -(argFrameP(f2.base, i) + 1)
            ) || return false
        end
        return true
    end
    return false
end

# PORT: pl-alloc.c non_terminating_recursion
# DIVERGES: frames are pool indices; `ce` is 1-based, so upstream's `ce[d]` is `ce[d+1]`; returns
# `(depth, is_cycle)`, where upstream sets `*is_cycle` (read only when the depth is not 0).
"""
The length of the recursion that starts at frame `fr0` and repeats, with its context frames laid in
`ce`, and whether it is a cycle: its two first frames are variants. `(0, false)` when there is none
(pl-alloc.c).
"""
function non_terminating_recursion(
    ld::PL_local_data{T}, fr0::Int, ce::Vector{cycle_entry}
)::Tuple{Int, Bool} where {T}
    mindepth = 1

    ce[1] = cycle_entry(fr0)

    @label again
    fr = parentFrame(ld, fr0)
    depth = 1
    while fr != 0 && depth < MAX_CYCLE
        if ld.frames[fr].predicate === ld.frames[fr0].predicate && depth >= mindepth
            break
        end
        ce[depth + 1] = cycle_entry(fr)
        depth += 1
        fr = parentFrame(ld, fr)
    end

    if fr == 0 || depth >= MAX_CYCLE
        return (0, false)
    end

    is_cycle = is_variant_frame(ld, fr0, fr)
    ctx = fr

    rep = MIN_REPEAT                                # repeat
    while fr != 0
        rep -= 1                                    # --repeat > 0
        rep > 0 || break
        i = 0
        while fr != 0 && i < depth
            if ld.frames[fr].predicate !== ld.frames[ce[i + 1].frame].predicate
                mindepth = depth + 1
                if mindepth > MAX_CYCLE
                    return (0, false)
                end
                # Sdprintf("Cycle not repeated at %d\n", i);
                @goto again
            end
            i += 1
            fr = parentFrame(ld, fr)
        end
    end

    if rep == 0
        nctx = CYCLE_CTX

        fr = ctx
        while fr != 0 && nctx > 0                   # fr && nctx-- > 0
            nctx -= 1
            ce[depth + 1] = cycle_entry(fr)
            depth += 1
            fr = parentFrame(ld, fr)
        end

        return (depth, is_cycle)
    end

    return (0, false)
end

# PORT: pl-alloc.c find_non_terminating_recursion
# DIVERGES: as `non_terminating_recursion`: returns `(length, is_cycle)`.
"""
The first recursion that repeats and starts at frame `fr` or at one of the `MAX_PRE_LOOP - 1` frames
below it, laid in `ce`: its length and whether it is a cycle; `(0, false)` when there is none
(pl-alloc.c).
"""
function find_non_terminating_recursion(
    ld::PL_local_data{T}, fr::Int, ce::Vector{cycle_entry}
)::Tuple{Int, Bool} where {T}
    max_pre_loop = MAX_PRE_LOOP

    while fr != 0 && max_pre_loop != 0
        len, is_cycle = non_terminating_recursion(ld, fr, ce)
        if len != 0
            return (len, is_cycle)
        end
        fr = parentFrame(ld, fr)
        max_pre_loop -= 1
    end

    return (0, false)
end

# PORT: pl-alloc.c top_of_stack
# DIVERGES: frames are pool indices; `ce` is 1-based.
"Lay in `ce` frame `fr` and the frames below it, at most `maxdepth` of them; their number (pl-alloc.c)."
function top_of_stack(
    ld::PL_local_data{T}, fr::Int, ce::Vector{cycle_entry}, maxdepth::Int
)::Int where {T}
    depth = 0
    while fr != 0 && depth < maxdepth
        ce[depth + 1] = cycle_entry(fr)
        fr = parentFrame(ld, fr)
        depth += 1
    end

    return depth
end

# Push a goal to the stack. This code uses low-level primitives to avoid stack shifts. The goal is a
# term `Module:Head`, where each Head argument is a primitive (var, atom, number, string), a term
# `'[|]'(Length, Tail)` for a list of length Length, a term `'[|]'(cyclic_term, [])` if the list is
# cyclic, otherwise a term `Name/Arity` to indicate the principal functor.

# PORT: pl-alloc.c size_frame_term
# DIVERGES: a frame is a pool index; `deRef(p)` and `isTerm(*p)` are `_deref_loc`'s answer for the
# argument slot's location. The room test that reads the sum upstream is described at
# `push_overflow_context` below; the kernel's `push_goal` allocates by it.
"An upper bound of the global cells `push_goal` lays for frame `fr` (pl-alloc.c)."
function size_frame_term(ld::PL_local_data{T}, fr::Int)::Int where {T}
    f = ld.frames[fr]
    arity = (f.predicate::Definition{T}).arity
    size = 4 + 3 + arity + 1

    for i in 0:(arity - 1)
        k, w, _ = _deref_loc(ld, -(argFrameP(f.base, i) + 1))
        if k == DU_WORD && _is_gcompound(w)         # isTerm(*p)
            size += 3                               # one of f/n, [Len] or [c]
        end
    end

    return size
end

# ORIGINAL: upstream's `*p++ = *a` and `*ad++ = *tail` on a dereferenced term that is no compound,
# from `_deref_loc`'s answer: the cell `p`, fresh from `allocGlobalCells!`, already is the variable
# upstream's copy of an unbound cell makes (`setVar`); a slot's side value gets a word of its own
# (`_value_word!`); every other word, an attributed variable's too, is copied.
"Copy into the fresh global cell `p` the dereferenced non-compound `(k, w)`."
function _push_deref_cell!(
    ld::PL_local_data{T}, p::Int, k::UInt8, w::word
)::Nothing where {T}
    if k == DU_VALUE
        ld.gstack[p] = _value_word!(ld, w)
    elseif k != DU_CELL
        ld.gstack[p] = w
    end
    return nothing
end

# PORT: pl-alloc.c push_goal
# DIVERGES: a frame is a pool index; the module is read from the database's table by its index
# (`definition.module_`), the functor and name words are looked up from the definition's symbol. The
# cells are allocated at once, before they are written (`allocGlobalCells!` moves `gTop`; upstream
# writes above `gTop` and moves it afterwards): their number is `size_frame_term`'s, one less for
# arity 0, where upstream's `gTop` ends one cell below its sum.
"Lay `frame(Level, Module:Goal, [])` for frame `fr` on the global stack; its compound word (pl-alloc.c)."
function push_goal(ld::PL_local_data{T}, fr::Int)::word where {T}
    f = ld.frames[fr]
    def = f.predicate::Definition{T}
    arity = def.arity
    p = allocGlobalCells!(ld, size_frame_term(ld, fr) - (arity > 0 ? 0 : 1))    # Word p = gTop
    r = consPtr(p, TAG_COMPOUND | STG_GLOBAL)       # consCompound(p)

    ld.gstack[p] = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :frame)), 3)   # FUNCTOR_frame3
    ld.gstack[p + 1] = consInt(Int64(levelFrame(f)))
    ld.gstack[p + 2] = consPtr(p + 4, TAG_COMPOUND | STG_GLOBAL)    # consCompound(&p[4])
    ld.gstack[p + 3] = ld.atom_nil_w                # reserved
    p += 4

    ld.gstack[p] = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :(:))), 2)     # FUNCTOR_colon2
    ld.gstack[p + 1] = _atom_word!(ld, _query_gd(ld).modules[def.module_].atom)   # predicate->module->name
    if arity > 0
        ld.gstack[p + 2] = consPtr(p + 3, TAG_COMPOUND | STG_GLOBAL)    # consCompound(&p[3])
        p += 3
        ld.gstack[p] = lookupFunctorDef(ld.functors, _atom_word!(ld, def.name), arity)  # functor->functor
        p += 1
        ad = p + arity                              # argument descriptions
        for i in 0:(arity - 1)
            a = -(argFrameP(f.base, i) + 1)         # argFrameP(fr, i)

            k, w, _ = _deref_loc(ld, a)             # deRef(a)
            if k == DU_WORD && _is_gcompound(w)     # isTerm(*a)
                ld.gstack[p] = consPtr(ad, TAG_COMPOUND | STG_GLOBAL)  # *p++ = consCompound(ad)
                p += 1

                if _is_list_word(ld, k, w)          # isList(*a)
                    len, tk, tw, _ = skip_list_cells(ld, a)     # skip_list(a, &tail), deRef(tail)

                    ld.gstack[ad] = ld.functor_dot2             # FUNCTOR_dot2
                    if _is_list_word(ld, tk, tw)    # isList(*tail)
                        ld.gstack[ad + 1] = _atom_word!(ld, mk_sym(T, :cyclic_term))
                        ld.gstack[ad + 2] = ld.atom_nil_w
                    else
                        ld.gstack[ad + 1] = consInt(len)
                        if tk == DU_WORD && _is_gcompound(tw)       # isTerm(*tail)
                            ld.gstack[ad + 2] = _atom_word!(ld, mk_sym(T, :compound))
                        else
                            _push_deref_cell!(ld, ad + 2, tk, tw)   # *ad++ = *tail
                        end
                    end
                else
                    fd = valueFunctor(ld.functors, ld.gstack[valPtr(w)])    # valueFunctor(functorTerm(*a))

                    ld.gstack[ad] = lookupFunctorDef(                       # FUNCTOR_divide2
                        ld.functors, _atom_word!(ld, mk_sym(T, :/)), 2
                    )
                    ld.gstack[ad + 1] = fd.name
                    ld.gstack[ad + 2] = consInt(fd.arity)
                end
                ad += 3
            else
                _push_deref_cell!(ld, p, k, w)      # *p++ = *a
                p += 1
            end
        end
    else
        ld.gstack[p + 2] = _atom_word!(ld, def.name)    # functor->name
    end

    return r
end

# PORT: pl-alloc.c push_cycle
# DIVERGES: `ce` is 1-based. The test of the global stack's room is left out (ROOM TESTS, at
# `push_overflow_context` below), so the list is always laid, where upstream returns 0 without it.
"Lay the list of the goals of the first `depth` frames of `ce` on the global stack; its compound word (pl-alloc.c)."
function push_cycle(
    ld::PL_local_data{T}, ce::Vector{cycle_entry}, depth::Int
)::word where {T}
    p = allocGlobalCells!(ld, depth * 3)            # Word p = gTop; … gTop = p+depth*3
    r = consPtr(p, TAG_COMPOUND | STG_GLOBAL)       # consCompound(p)

    for i in 0:(depth - 1)
        ld.gstack[p] = ld.functor_dot2              # FUNCTOR_dot2
        goal = push_goal(ld, ce[i + 1].frame)
        ld.gstack[p + 1] = goal
        if i + 1 < depth
            ld.gstack[p + 2] = consPtr(p + 3, TAG_COMPOUND | STG_GLOBAL)   # consCompound(&p[3])
        else
            ld.gstack[p + 2] = ld.atom_nil_w
        end
        p += 3
    end

    return r
end

# PORT: pl-alloc.c push_stack
# DIVERGES: returns the position after the pair, where upstream advances `*pp`; `name` is the key's
# name. `p` is the cell above the dict's last pair, the next one `allocGlobalCells!` gives
# (upstream: `gTop = p+2`). `push_cycle` always lays the list (see there), so upstream's arm that
# gives the pair's two cells back (`gTop = p`) has no trigger and is left out.
"Add to the dict being laid at `p` the pair of the key `name` and the goals of `ce`; the position after it (pl-alloc.c)."
function push_stack(
    ld::PL_local_data{T}, ce::Vector{cycle_entry}, depth::Int, name::Symbol, p::Int
)::Int where {T}
    pair = allocGlobalCells!(ld, 2)                 # gTop = p+2
    @assert pair == p "push_stack: the pair is not above the dict's last pair"
    w = push_cycle(ld, ce, depth)
    return _push_context_pair!(ld, p, w, name)      # *p++ = w; *p++ = name
end

# ORIGINAL: upstream writes each pair of the context in line (`*p++ = value; *p++ = ATOM_key;`); the
# atom word of a key is looked up here, so the two statements are one function.
"Lay the dict pair `value`, `key` at the cells `p`, `p+1`; the position after it."
function _push_context_pair!(
    ld::PL_local_data{T}, p::Int, value::word, key::Symbol
)::Int where {T}
    ld.gstack[p] = value
    ld.gstack[p + 1] = _atom_word!(ld, mk_sym(T, key))
    return p + 2
end

# PORT: pl-alloc.c push_overflow_context
# (The same at 18168e62 and at af9e2e7e, as `env_frames` and `choice_points` are.)
# DIVERGES (audit D-1168 (1)): the dict has the fixed keys (`stack_limit`, `localused`, `globalused`,
# `trailused`, `depth`, `environments`, `choicepoints`) and, when there is an environment frame, one of
# `cycle`, `non_terminating` or `stack`, a list of `frame(Level, Module:Goal, [])`, as upstream's.
#   * The cells are allocated at once (`allocGlobalCells!`), which moves `gTop`; upstream writes above
#     `gTop` and moves it afterwards. So `globalused` is read BEFORE the allocation, to count what
#     upstream's counts: the stack without the dict. `push_stack` allocates the optional pair's cells,
#     directly above the fixed pairs'.
#   * `ce` is a Julia vector made for the call (upstream: an array on the C stack).
#   * The values are the kernel's own sizes and counts: bytes of 8 per position (`_used_stack`,
#     src/pl-prims.jl), the frames and choice points this engine has. They need not equal swipl's.
#   * The pairs are in the order of the kernel's key words (`dict_order`, src/pl-dict.jl), not swipl's.
#   * NOT PORTED: the writer's dict arm (src/pl-write.jl), its own step.
#   * ROOM TESTS. The test of the LOCAL stack's room, which chooses how the optional key's frames are
#     found (a recursion is looked for when the room is below the spare's size and `LOCAL_MARGIN`), is
#     upstream's, in positions: `roomStack(local)` is `lMax - lTop`.
#     The two of the GLOBAL stack's room are left out — DIVERGES (Julia forces it; path to close: the one at
#     `outOfCore`, below; audit D-1160 (3)): upstream's `push_overflow_context` tests `gTop+2*keys+extra < gMax`
#     (else the context is the stack's name atom, so `stack` is not read here) and `push_cycle` tests
#     `gTop+size < gMax` (else the dict gets no `cycle`, `non_terminating` or `stack` key; `size_frame_term`,
#     whose sum that test reads, gives `push_goal`'s allocation here). The kernel has no `gMax`: the global
#     stack grows on demand and no request is refused while an exception is processed (`ensureGlobalSpace`),
#     so there is no bound to test and neither fallback has a trigger. An allocation Julia cannot make is
#     its `OutOfMemoryError`.
"The context of a stack overflow's error: a `stack_overflow` dict on the global stack, as a compound word (pl-alloc.c `push_overflow_context`)."
function push_overflow_context(ld::PL_local_data{T}, stack::Symbol)::word where {T}
    fr = ld.environment_frame                       # environment_frame
    globalused = _used_stack(ld, :global)           # usedStack(global): before the dict's cells
    pairs = fr != 0 ? 7 : 6
    dict = allocGlobalCells!(ld, 2 + 2 * pairs)     # Word p = gTop; Word dict = p; … gTop = p
    ld.gstack[dict] = dict_functor(ld, 1)           # *p++ = dict_functor(1): replaced below
    ld.gstack[dict + 1] = _atom_word!(ld, mk_sym(T, :stack_overflow))     # the dict's tag
    p = dict + 2
    p = _push_context_pair!(ld, p, consInt(8 * ld.stacks_limit ÷ 1024), :stack_limit)
    p = _push_context_pair!(ld, p, consInt(_used_stack(ld, :local) ÷ 1024), :localused)
    p = _push_context_pair!(ld, p, consInt(globalused ÷ 1024), :globalused)
    p = _push_context_pair!(ld, p, consInt(_used_stack(ld, :trail) ÷ 1024), :trailused)
    if fr != 0
        level = UInt64(levelFrame(ld.frames[fr]))   # environment_frame->level
        p = _push_context_pair!(ld, p, consUInt(level), :depth)
    end
    p = _push_context_pair!(ld, p, consInt(env_frames(ld, fr)), :environments)
    p = _push_context_pair!(ld, p, consInt(choice_points(ld, ld.BFR)), :choicepoints)

    ce = Vector{cycle_entry}(undef, MAX_CYCLE + CYCLE_CTX)  # cycle_entry ce[MAX_CYCLE+CYCLE_CTX]
    if ld.lMax - ld.lTop < ld.local_def_spare + LOCAL_MARGIN    # roomStack(local) < def_spare + LOCAL_MARGIN
        depth, is_cycle = find_non_terminating_recursion(ld, fr, ce)
        if depth != 0
            p = push_stack(ld, ce, depth, is_cycle ? :cycle : :non_terminating, p)
        elseif (depth = top_of_stack(ld, fr, ce, 5)) != 0
            p = push_stack(ld, ce, depth, :stack, p)
        end
    else
        depth = top_of_stack(ld, fr, ce, 5)
        if depth != 0
            p = push_stack(ld, ce, depth, :stack, p)
        end
    end

    ld.gstack[dict] = dict_functor(ld, (p - dict - 2) ÷ 2)                # final functor
    dict_order(ld, dict)                            # dict_order(dict, NULL)
    return consPtr(dict, TAG_COMPOUND | STG_GLOBAL) # consCompound(dict)
end

# PORT: pl-alloc.c outOfStack as outOfStack!
# DIVERGES: the stacks that overflow here are the local and the global one (`stack`, the name `LD->outofstack` keeps since G1-C).
#   * A SECOND overflow OF THE SAME STACK before the first is recovered from (`LD->outofstack` still set): upstream
#     prints a backtrace and ENDS THE PROCESS (`fatalError`), because it can no longer trust its
#     state. A library must not end its host, so the kernel marks the local data `unusable` —
#     `PL_open_query` refuses every later query on it — and throws a Julia error with upstream's
#     message: nothing runs on a state that cannot be trusted, and the host survives (user,
#     2026-10-07).
#   * (f3b-1) The ball is laid as upstream lays it — five global cells at `gTop`,
#     `error(resource_error(stack), Ctx)`, `exception_bin` its reference, then `freezeGlobal!` — where
#     until f3b-1 it was a value in `exception_bin`'s side entry (`SLOT_VALUE`). The frozen region is
#     released when the outermost query ends (`_release_frozen!`, audit D-0029 (b)), as for every ball.
# NOT PORTED: the backtraces and the low-spare message (the kernel prints nothing, decision 1);
# the "no room for
# exception term" abort (`gTop+5 < gMax`: the global stack grows on demand and the spares are enabled
# first, so the five cells are always laid); the longjmp
# of `STACK_OVERFLOW_THROW` — every caller that throws a local-stack overflow sets `LD->outofstack`
# first, so the fatal branch runs before it, and the other stacks do not overflow here.
"""
    outOfStack!(ld, how) -> false

Raise `error(resource_error(stack), Ctx)`, `Ctx` the `stack_overflow` dict, for an overflow of the stack
`stack`: enable the spares, mark the exception processed and the stack out of room (pl-alloc.c). A second overflow before the
first is recovered from makes `ld` unusable and throws.
"""
function outOfStack!(
    ld::PL_local_data{T}, how::stack_overflow_action, stack::Symbol=:local
)::Bool where {T}
    if ld.outofstack === stack                      # LD->outofstack == stack (G1-C: the stack, no longer a flag)
        ld.unusable = true                          # (see above: no fatalError)
        error(
            "[Thread 1]: failed to recover from ",
            stack,
            "-overflow: Sorry, cannot continue"
        )   # s->name
    end
    enableSpareStacks!(ld)
    ld.trim_stack_requested = true                  # LD->trim_stack_requested = true (pl-alloc.c:695)
    ld.exception_processing = true
    ld.outofstack = stack                           # LD->outofstack = stack
    ctx = push_overflow_context(ld, stack)          # word ctx = push_overflow_context(s, 6)
    p = allocGlobalCells!(ld, 5)                    # Word p = gTop; … gTop += 5 (see (*) upstream)
    ld.gstack[p] = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :error)), 2)   # p[0] = FUNCTOR_error2
    ld.gstack[p + 1] = consPtr(p + 3, TAG_COMPOUND | STG_GLOBAL)  # p[1] = consPtr(&p[3], TAG_COMPOUND|STG_GLOBAL)
    ld.gstack[p + 2] = ctx                                        # p[2] = ctx
    ld.gstack[p + 3] = lookupFunctorDef(                          # p[3] = FUNCTOR_resource_error1
        ld.functors, _atom_word!(ld, mk_sym(T, :resource_error)), 1
    )
    ld.gstack[p + 4] = _atom_word!(ld, mk_sym(T, :stack))         # p[4] = ATOM_stack
    ld.slots[ld.exception_bin + 1] = consPtr(p, TAG_COMPOUND | STG_GLOBAL)   # *valTermRef(LD->exception.bin) = …
    freezeGlobal!(ld)                               # freezeGlobal()
    ld.exception_term = ld.exception_bin            # exception_term = exception_bin
    return false
end

# PORT: pl-alloc.c raiseStackOverflow
# DIVERGES: only `LOCAL_OVERFLOW` exists here — there is no global, trail, combined or argument stack
# of fixed size, and Julia raises its own `OutOfMemoryError` (`MEMORY_OVERFLOW`); `false` ("some
# other error is pending") returns `false`, as upstream.
"Raise the overflow `overflow` reports (pl-alloc.c)."
function raiseStackOverflow(ld::PL_local_data{T}, overflow::boolex_t)::Bool where {T}
    if overflow == LOCAL_OVERFLOW
        return outOfStack!(ld, STACK_OVERFLOW_RAISE)
    elseif overflow == GLOBAL_OVERFLOW                  # L1f f2
        return outOfStack!(ld, STACK_OVERFLOW_RAISE, :global)
    end
    @assert overflow == BOOLEX_FALSE "raiseStackOverflow: not an overflow: $overflow"
    return false
end

# DIVERGES: pl-alloc.c `outOfCore` has no twin — Julia forces it: the host owns the process; path to close: a host
# hook that ends the process on request (audit D-1160 (3)). Upstream's is
# `fatalError("Could not allocate memory: %s", OsError())`: the process ends and Prolog sees nothing, no
# exception and nothing for catch/3. In the kernel an allocation Julia cannot make is its `OutOfMemoryError`.
# `PL_next_solution` (pl-wam.jl) takes only a `PrologThrow` into Prolog's exception handling: for any other
# exception it closes the query (`_abandon_query`) and rethrows, so a step's `OutOfMemoryError` that gets that far
# goes to the HOST. Not every one gets that far: four bare `catch` blocks in src/ return a value and do not
# rethrow, so an `OutOfMemoryError` raised inside their `try` stops there: `leapsecs_read` (src/os/pl-libtai.jl),
# `_timezone_seconds` (src/os/pl-prologflag.jl), the `ispath` call of `_open_julia_file` (src/os/pl-stream.jl)
# and `_functor_arity_checked` (src/pl-gc.jl).
# Test: test/foreign/test_query_out_of_memory.jl; it raises the error at ONE point of a step (a host value's
# equality, during head unification), not by exhausting memory.

# ORIGINAL (L1f f2, audit D-0036; pl-gc.c grow_stacks: `tsize + gsize + lsize > LD->stacks.limit`): what
# the ONE limit over the three stacks is measured against. DIVERGES: in words; the local stack by its size
# (`lMax` and its spare, as `growStacks!` grows it), the global stack by its use (`gTop`: it grows cell by
# cell on demand) and its spare, the trail by its entries and its spare (the spares since L1f f1b, audit
# D-0042: reserves, released by `enableSpareStacks!`); the record pools (frames, choices) are Julia objects
# and do not count.
"The words the three stacks take once `g` more global cells are laid out (pl-gc.c `grow_stacks`' sum)."
@inline _stacks_in_use(ld::PL_local_data, g::Int)::Int =
    (ld.lMax + ld.local_spare) + (ld.gTop + g + ld.global_spare) +
    (length(ld.trail) + ld.trail_spare)

# PORT: pl-incl.h hasStackSpace
# (pl-incl.h:2662-2664 at the pin:
#     #define hasStackSpace(g, t) \
#             (hasGlobalSpace_((g)+BIND_GLOBAL_SPACE) && \
#              hasTrailSpace(t+BIND_TRAIL_SPACE))
# )
# DIVERGES (G1-C3): the global stack's "room" is `ensureGlobalSpace`'s full test below: the vector has room for `g` cells (past its end
# is upstream's `gTop+g > gMax`: it grows on demand) and the three stacks with `g` more stay within the limit (not tested while an
# exception is processed: upstream's spare stacks), as `ensureGlobalSpace` measures it: no `BIND_GLOBAL_SPACE` margin, and no trail part (the trail grows on demand: never full). Its caller is the VM's `@ENSURE_GLOBAL_SPACE`.
"Do `g` more global cells fit without growing the stack or passing the limit (pl-incl.h `hasStackSpace`)?"
@inline hasStackSpace(ld::PL_local_data, g::Int)::Bool =
    ld.gTop + g <= length(ld.gstack) &&
    (_stacks_in_use(ld, g) <= ld.stacks_limit || ld.exception_processing)

# PORT: pl-gc.h ensureGlobalSpace
# DIVERGES (since L1f f2, audit D-0029 D1 (a), D3 (a), D-0036; the garbage collection of `ALLOW_GC` is the hook `considerGC` below, src/pl-gc.jl, the collector `garbageCollect`, src/pl-gcdriver.jl): nothing to
# shift — the stack grows on demand (`_growGlobalStack!`) — so the check is the LIMIT: the three
# stacks with `n` more cells within `stacks_limit` (`_stacks_in_use`), else the overflow is raised
# (`resource_error(stack)`). While an exception is processed no request is refused: upstream's
# `grow_stacks` in its error condition raises the limit to the need plus 1 MiB (pl-gc.c:5381,
# `EMERGENCY_LIMIT`) for every request, so none fails for the limit (since L1f f1b: the audit's D-0042 traced).
# The handler itself runs after `resumeAfterException` (processing cleared): under the limit again.
# G1-GC safe point: `flags` (default 0 = no collection: every site not ruled SAFE in docs/g1gc_safe_points.md) and `site` (the name of the
# audit table's row, recorded under `ld.gc_force`). With `ALLOW_GC` the order is upstream's `f_ensureStackSpace` (pl-gc.c:4707-4719): when the
# area is full (here: `gTop + n` past the vector, or the limit passed) or the collector is forced, the hook `considerGC` runs, and the limit is
# checked AFTER it (a collection that gained room lets the call through). A collection that finds nothing to give back leaves the check as it was.
"Make room for `n` cells above `gTop` within the limit, or raise the global overflow (pl-gc.h `ensureGlobalSpace`); `flags` `ALLOW_GC` lets the stack collector run first at a site the audit rules SAFE."
function ensureGlobalSpace(
    ld::PL_local_data, n::Int, flags::Int=0, site::Symbol=:ensureGlobalSpace
)::Bool
    fits = _stacks_in_use(ld, n) <= ld.stacks_limit || ld.exception_processing
    if (flags & ALLOW_GC) != 0 && (ld.gc_force || ld.gTop + n > length(ld.gstack) || !fits)
        if considerGC(ld, flags, GC_GLOBAL_OVERFLOW, site)   # G1-GC safe point: garbageCollect(GC_GLOBAL_OVERFLOW)
            fits = _stacks_in_use(ld, n) <= ld.stacks_limit || ld.exception_processing   # hasGlobalSpace(n) again (pl-gc.c:4714-4719)
        end
    end
    fits && return true
    return raiseStackOverflow(ld, GLOBAL_OVERFLOW)
end

# PORT: pl-alloc.c allocGlobalNoShift
# DIVERGES (since L1f f1b): the stack grows on demand (`allocGlobalCells!`), so "no room without shifting"
# (`gTop+n > gMax`) is the LIMIT, as `ensureGlobalSpace` tests it; returns the first cell's position, 0
# for NULL. Raises nothing: the caller passes `GLOBAL_OVERFLOW` up, as upstream's.
"`n` cells at `gTop` if they fit the limit, else 0 (pl-alloc.c `allocGlobalNoShift`)."
function allocGlobalNoShift(ld::PL_local_data, n::Int)::Int
    (_stacks_in_use(ld, n) <= ld.stacks_limit || ld.exception_processing) || return 0
    return allocGlobalCells!(ld, n)
end

# PORT: pl-alloc.c f_pushArgumentStack
# DIVERGES: the stack doubles; nothing is re-based (`aSave` is a height, not a pointer), and there is
# no limit of its own (upstream's `outOfStack` on the argument stack).
"Grow the argument stack and push `e` (pl-alloc.c)."
function f_pushArgumentStack(ld::PL_local_data{T}, e::argstack_entry{T})::Nothing where {T}
    resize!(ld.astack, 2 * length(ld.astack))
    ld.aTop += 1
    ld.astack[ld.aTop] = e
    return nothing
end

# PORT: pl-alloc.c allocGlobal as allocGlobalCells!
# DIVERGES: allocates `n` cell VARIABLES (L1a): each cell unbound (`setVar`); returns the first
# cell's position, the others follow it (upstream returns its address). Growth is
# `_growGlobalStack!`'s, the only allocating path; no garbage collection here (a caller that may collect passes `ALLOW_GC` to
# `ensureGlobalSpace` first, as upstream's).
"Allocate `n` fresh variables on the global stack; the position of the first (pl-alloc.c `allocGlobal`)."
function allocGlobalCells!(ld::PL_local_data{T}, n::Int)::Int where {T}
    p = ld.gTop + 1
    top = ld.gTop + n
    top > length(ld.gstack) && _growGlobalStack!(ld, top)
    for i in 0:(n - 1)
        ld.gstack[p + i] = word(0)    # setVar()
    end
    ld.gTop = top
    return p
end

# ORIGINAL: the global stack's growth (upstream: `growStacks`, pl-gc.c, which shifts the stacks):
# the vector grows to hold position `top`, doubling. No cap of its own: `stacks_limit` governs, where
# the callers check it (`ensureGlobalSpace`, `allocGlobalNoShift`: L1f f2).
# DIVERGES (G1, audit D-0966 (2); see `growStacks!`, src/pl-gc.jl): a growth to a size past `GLOBAL_INITIAL` ticks
# `shift_status.global_shifts` (pl-gc.c:5496-5497 `if ( g ) LD->shift_status.global_shifts++` at 18168e62); the growths up to it
# stand for upstream's initial allocation (pl-setup.c:1599/1605), not shifts, so a fresh engine reads 0 as swipl's does.
"Grow the global stack to hold at least `top` cells."
@noinline function _growGlobalStack!(ld::PL_local_data, top::Int)::Nothing
    n = max(top, 2 * length(ld.gstack), 1024)
    resize!(ld.gstack, n)
    n > GLOBAL_INITIAL && (ld.shift_status.global_shifts += 1)   # if ( g ) LD->shift_status.global_shifts++ (pl-gc.c:5496-5497)
    return nothing
end

# PORT: pl-alloc.c globalBlob
# (pl-alloc.c:865-880 at the pin)
# DIVERGES: positions: returns the position of the blob's first cell (its header), 0 for NULL, where upstream returns the address.
#   * `allocGlobal(n)` is `ensureGlobalSpace(n, ALLOW_GC)` then `gTop += n`; here `ensureGlobalSpace(ld, n)` with no `ALLOW_GC`
#     (the collector runs only at the sites docs/g1gc_safe_points.md rules SAFE, and this function has no caller in the kernel
#     to be ruled), then `allocGlobalCells!`. The overflow it raises is upstream's: false (NULL) with the exception pending.
#   * Nothing in the kernel calls it: a string, a float or a big number is a VALUE cell of the global stack (ruling D1: no inline
#     indirects), so upstream's callers `globalString`, `globalWString` and `globalIndirect` have no twin that lays text into the
#     stack. The function is the allocation as upstream makes it (header, data words, zeroed pad word, header), complete in itself.
"""
`len` bytes of blob data of tag `tag` on the global stack, behind and before a header word, the last data word zeroed so the pad
bytes and the 0 that ends a string are canonical; the position of the first cell, 0 when the stack has no room (pl-alloc.c).
"""
function globalBlob(ld::PL_local_data{T}, len::Int, tag::word)::Int where {T}
    lw = (len + sizeof(word)) ÷ sizeof(word)        # size_t lw = (len+sizeof(word))/sizeof(word)
    pad = lw * sizeof(word) - len                   # int pad = (int)(lw*sizeof(word) - len)
    ensureGlobalSpace(ld, 2 + lw) || return 0       # Word p = allocGlobal(2 + lw); if ( !p ) return NULL
    p = allocGlobalCells!(ld, 2 + lw)
    m = mkBlobHdr(lw, pad, tag)                     # word m = mkBlobHdr(lw, pad, tag)
    ld.gstack[p] = m                                # p[0]    = m
    ld.gstack[p + lw] = word(0)                     # p[lw]   = 0L: zero the pad bytes
    ld.gstack[p + lw + 1] = m                       # p[lw+1] = m
    return p
end

# PORT: pl-alloc.c trim_heap as pl_trim_heap0_va
# (PRED_IMPL("trim_heap", 0, trim_heap, 0), pl-alloc.c:1852-1859 at the pin)
# DIVERGES: the heap is Julia's: upstream asks tcmalloc (`MallocExtension_ReleaseFreeMemory`) or glibc (`malloc_trim(0)`)
# to hand free memory back to the system, and neither has a Julia counterpart. The call succeeds without releasing
# anything, as upstream's does when the allocator offers neither (both calls are weak symbols tried with
# `WEAK_TRY_CALL`; `return true` follows them unconditionally).
"`trim_heap`: release as much memory as possible to the system (pl-alloc.c); the kernel has no allocator to ask, so it succeeds."
function pl_trim_heap0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return FTRUE
end

# PORT: pl-alloc.c thread_idle as pl_thread_idle2_va
# (PRED_IMPL("thread_idle", 2, thread_idle, PL_FA_TRANSPARENT), pl-alloc.c:1867-1890 at the pin)
# DIVERGES (TH1): the thread parts are unwritten by design: upstream's `MallocExtension_MarkThreadTemporarilyIdle`,
# `_MarkThreadIdle` and `_MarkThreadBusy` tell tcmalloc what this thread does (weak symbols, no Prolog-visible effect), and
# `garbageCollect(GC_USER)` with `trim_stack_requested` set may notify the background GC thread; the kernel has one engine
# and the idle `garbageCollect(GC_USER)` is not wired (the NO-COUNTERPART row of docs/g1gc_safe_points.md; `pl_garbage_collect`, src/pl-gc.jl, is the
# collector's one entry from Prolog), so `long` trims the stacks as the collector's
# trim request would (`trimStacks!`) and `short` trims them as upstream's `trimStacks(true)`. As upstream, a `How` that is
# neither atom `short` nor atom `long` does the housekeeping of neither and still runs `Goal`; a `How` that is no atom raises
# `type_error(atom, How)` before `Goal` runs. `Goal` runs in the context module as `sig_atomic/1`'s does (`callProlog(NULL, …)`),
# its exception passed on (`PL_Q_PASS_EXCEPTION`); the kernel's query keeps the goal's bindings, as upstream's.
"`thread_idle(:Goal, +How)`: do the idle-time housekeeping `How` (`short` or `long`) asks for, then call `Goal` once (pl-alloc.c)."
function pl_thread_idle2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    how = PL_get_atom_ex(ld, A2)
    how === nothing && return FFALSE

    if sym_key(how) == sym_key(mk_sym(T, :short))
        trimStacks!(ld, true)                           # trimStacks(true)
    elseif sym_key(how) == sym_key(mk_sym(T, :long))
        # DIVERGES (G1): upstream's sequence is `LD->trim_stack_requested = true; garbageCollect(GC_USER); LD->trim_stack_requested = false`
        # (pl-alloc.c:1880): the collection, whose end does the trim. Here the trim only (`trimStacks!(ld, true)`), by the dispatcher's ruling:
        # a collection the collector declines (blocked or off, `garbageCollect` returns without reaching its trim) would otherwise leave
        # the stacks untrimmed, and `long` exists to trim them. No Prolog-visible difference but which cells a `long` idle moves.
        trimStacks!(ld, true)
    end

    rc = callProlog(_query_gd(ld), ld, 0, A1, PL_Q_PASS_EXCEPTION)
    return rc ? FTRUE : FFALSE
end

# ORIGINAL: the tcmalloc extension's two weak symbols (pl-alloc.c:1603-1604 `WEAK_DECLARE(int, MallocExtension_GetNumericProperty, (const char *, size_t *))`
# and `MallocExtension_SetNumericProperty`), as the two functions `malloc_property` and `set_malloc` call them. A weak symbol the process does not
# resolve is NULL: `initTCMalloc` (pl-alloc.c:1763) then registers neither predicate. The kernel runs on Julia's allocator, which has no such
# interface, so both answer "no property" (`nothing`, and false): the unresolved symbol's side of the weak call. The two predicates take the
# function pair as an argument (below), so the code that reads and sets the properties is the code upstream runs with tcmalloc present.
"The tcmalloc property `name` as an integer, or `nothing` when the allocator has none (`MallocExtension_GetNumericProperty`, weak: unresolved)."
MallocExtension_GetNumericProperty(name::String)::Union{Nothing, Int} = nothing
"Set the tcmalloc property `name` to `val`; whether it was set (`MallocExtension_SetNumericProperty`, weak: unresolved)."
MallocExtension_SetNumericProperty(name::String, val::Int)::Bool = false

# PORT: pl-alloc.c tcmalloc_properties
# (pl-alloc.c:1610-1620 at the pin: the names `malloc_property/1` enumerates, in this order)
const tcmalloc_properties = (
    "generic.current_allocated_bytes",
    "generic.heap_size",
    "tcmalloc.max_total_thread_cache_bytes",
    "tcmalloc.current_total_thread_cache_bytes",
    "tcmalloc.central_cache_free_bytes",
    "tcmalloc.transfer_cache_free_bytes",
    "tcmalloc.thread_cache_free_bytes",
    "tcmalloc.pageheap_free_bytes",
    "tcmalloc.pageheap_unmapped_bytes"
)

# ORIGINAL: the text of the name of a compound or atom `name` as `PL_atom_nchars(name, NULL)` answers it: `nothing` for NULL (a blob or a
# reserved symbol has no text to hand out), as `pl_set_blob_type2_va` reads the name of its property.
_malloc_name_text(name::T) where {T} =
    (is_blob(name) || is_reserved_symbol(name)) ? nothing : sym_text(name)

# PORT: pl-alloc.c malloc_property as pl_malloc_property1_va
# (static foreign_t malloc_property(term_t prop, control_t handle), pl-alloc.c:1624-1696 at the pin; registered by `initTCMalloc`:
# `PL_register_foreign_in_module("system", "malloc_property", 1, malloc_property, PL_FA_NONDETERMINISTIC)`, pl-alloc.c:1782)
# DIVERGES: the weak symbol `MallocExtension_GetNumericProperty` is the last argument (`getnum`, default the unresolved one: `nothing`), so a
# caller with a property source runs the very code; `PL_unify_uint64` and `PL_INT64` are `PL_unify_int64` (a property is an `Int`: tcmalloc's
# sizes are far below 2^63); the state of a redo is the INDEX of the next name in `tcmalloc_properties` (upstream: a pointer into it).
#   * The predicate is not in `PL_predicates_from_alloc`: upstream registers it only when tcmalloc answers (`initTCMalloc`), and the kernel
#     has no tcmalloc, so `malloc_property/1` is unknown here as it is in a swipl built without tcmalloc.
#   * A first call whose `prop` is neither `name(_)` of arity 1 nor a variable fails here (`false`); see the private upstream register.
"`malloc_property(?Property)`: enumerate or look up a tcmalloc property `Name(Value)` (pl-alloc.c)."
function pl_malloc_property1_va(
    ld::PL_local_data{T},
    PL__t0::term_t,
    PL__ac::Int,
    PL__ctx::control_t{T},
    getnum=MallocExtension_GetNumericProperty
)::foreign_t where {T}
    prop = PL__t0
    ctl = PL_foreign_control(PL__ctx)
    k = 0                                           # const char **pname, as an index into tcmalloc_properties (0: NULL)
    if ctl == FRG_FIRST_CALL
        na = PL_get_name_arity(ld, prop)
        if na !== nothing && na[2] == 1             # PL_get_name_arity(prop, &name, &arity) && arity == 1
            s = _malloc_name_text(na[1])            # const char *s = PL_atom_nchars(name, NULL)
            if s !== nothing
                for pname in tcmalloc_properties
                    if s == pname                   # streq(s, *pname)
                        val = getnum(pname)
                        if val !== nothing          # WEAK_FUNC(MallocExtension_GetNumericProperty)(*pname, &val)
                            a = PL_new_term_ref(ld)
                            _PL_get_arg(ld, 1, prop, a)
                            return PL_unify_int64(ld, a, val) ? FTRUE : FFALSE   # PL_unify_uint64(a, val)
                        end
                    end
                end
            end
            return FFALSE
        elseif PL_is_variable(ld, prop)
            k = 1                                   # pname = tcmalloc_properties; goto enumerate
        else
            return FFALSE                           # (the fall into REDO with a NULL context, above)
        end
    elseif ctl == FRG_REDO
        k = PL_foreign_context_address(PL__ctx)     # pname = PL_foreign_context_address(handle)
    else                                            # FRG_CUTTED
        return FTRUE
    end

    n = length(tcmalloc_properties)
    fid = PL_open_foreign_frame(ld)
    while k <= n                                    # for(; *pname; pname++)
        pname = tcmalloc_properties[k]
        val = getnum(pname)
        if val !== nothing
            if PL_unify_functor(ld, prop, mk_sym(T, Symbol(pname)), 1)    # PL_unify_term(prop, PL_FUNCTOR_CHARS, *pname, 1, PL_INT64, val)
                a = PL_new_term_ref(ld)
                _PL_get_arg(ld, 1, prop, a)
                if PL_unify_int64(ld, a, val)
                    PL_close_foreign_frame(ld, fid)
                    k += 1                          # pname++
                    k <= n && return PL_retry_address(k)    # PL_retry_address(pname)
                    return FTRUE
                end
            end
        end
        PL_exception(ld, 0) != 0 && return FFALSE   # if ( PL_exception(0) ) return false
        PL_rewind_foreign_frame(ld, fid)
        k += 1
    end
    PL_close_foreign_frame(ld, fid)
    return FFALSE
end

# PORT: pl-alloc.c set_malloc as pl_set_malloc1_va
# (static foreign_t set_malloc(term_t prop), pl-alloc.c:1698-1730 at the pin; registered by `initTCMalloc`:
# `PL_register_foreign_in_module("system", "set_malloc", 1, set_malloc, 0)`, pl-alloc.c:1787)
# DIVERGES: the weak symbol `MallocExtension_SetNumericProperty` is the last argument (`setnum`, default the unresolved one: false), as
# `pl_malloc_property1_va`'s; a size is an `Int` (`PL_get_size_ex`); the predicate is not in `PL_predicates_from_alloc` (as
# `malloc_property/1`: registered upstream only with tcmalloc present).
"`set_malloc(+Property)`: set a tcmalloc property `Name(Size)` (pl-alloc.c)."
function pl_set_malloc1_va(
    ld::PL_local_data{T},
    PL__t0::term_t,
    PL__ac::Int,
    PL__ctx::control_t{T},
    setnum=MallocExtension_SetNumericProperty
)::foreign_t where {T}
    prop = PL__t0
    na = PL_get_name_arity(ld, prop)
    if na !== nothing && na[2] == 1                 # PL_get_name_arity(prop, &name, &arity) && arity == 1
        s = _malloc_name_text(na[1])                # const char *s = PL_atom_nchars(name, NULL)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, prop, a) || return FFALSE    # !PL_get_arg(1, prop, a)
        val = PL_get_size_ex(ld, a)                 # !PL_get_size_ex(a, &val)
        val === nothing && return FFALSE
        if s !== nothing
            for pname in tcmalloc_properties
                if s == pname                       # streq(s, *pname)
                    setnum(pname, val) && return FTRUE
                    PL_permission_error(ld, "set", "malloc_property", prop)
                    return FFALSE
                end
            end
            return PL_domain_error(ld, "malloc_property", prop) ? FTRUE : FFALSE
        end
    end
    return PL_type_error(ld, "malloc_property", prop) ? FTRUE : FFALSE
end

# PORT: pl-alloc.c BeginPredDefs as PL_predicates_from_alloc
# DIVERGES: upstream's table also lists `garbage_collect_heap/0` under `HAVE_BOEHM_GC` (the Boehm collector, a build option
# the kernel has no twin of): left out. `malloc_property/1` and `set_malloc/1` are not in it either: upstream registers them at run time
# (`initTCMalloc`) when tcmalloc answers, and the kernel has none.
"pl-alloc.c's registration table (`BeginPredDefs(alloc)`): `thread_idle/2` and `trim_heap/0`."
const PL_predicates_from_alloc = (
    PL_extension("thread_idle", 2, pl_thread_idle2_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension("trim_heap", 0, pl_trim_heap0_va, PL_FA_VARARGS)
)
