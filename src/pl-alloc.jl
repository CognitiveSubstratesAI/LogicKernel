# UPSTREAM: swipl-devel src/pl-alloc.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-gc.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-incl.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-gc.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-atom.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-alloc.h @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): structure only, d755bdc4 — pl-alloc.c: cell-tag access behind pl-data.h macros, no change of value, order, error or side effect.
# What the kernel takes from SWI-Prolog's memory management (pl-alloc.c): raising a stack overflow
# as a Prolog error with the spare stack enabled (since V5d), and growing the argument stack.
#
# TARGET af9e2e7e (LB15): pl-alloc.c differs from the pin in `alloc_lazy_zeroed`/`free_lazy_zeroed` (:1549-1584, new; callers pl-atom.c:992,
# :996 the new block of the atom array and :3431 its release at cleanup) and in the two `idleLocalSweep()` calls of `thread_idle/2` (:1917,
# :1923; `idleLocalSweep` is pl-atom.c:2542, also called by `PL_set_engine`, pl-thread.c:7471). The other lines of the diff
# (`is_variant_frame` returning `bool`, `PL_LONGJMP` in `outOfStack`) are spellings of C, with the same behaviour here. `tmp_malloc`/`tmp_free`/
# `tmp_realloc`/`stack_malloc`/`stack_free` (pl-alloc.c:1353-1450, :1590-1625) are below, for foreign code; the kernel's own
# stacks are vectors (src/pl-setup.jl) and its scratch tables arrays of their callers.
# DIVERGES (LB15): the memory of the kernel's own tables is Julia's. `alloc_lazy_zeroed` is a zero-filled `Vector{UInt8}` of `size` bytes and
# `free_lazy_zeroed` empties it (below): upstream's `mmap` (`MMAP_STACK`, `size >= MMAP_THRESHOLD`) or `PL_malloc_uncollectable` plus `memset`
# arm, and its `munmap`/`PL_free` arm, differ in memory use only. Nothing in the kernel calls the two yet: `allocateAtomBlock` (src/pl-atom.jl) builds its
# block of `atom` records, which are initialised one by one (a `Vector{atom}` has no zero bit pattern). `idleLocalSweep` is below.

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
# (pl-alloc.c:271-282 at 18168e62: `if ( s->spare && (roomStackP(s) < s->def_spare || always) )`, then `s->max += s->spare;
# s->spare = 0`)
# DIVERGES (since L1f f1b; G1-E): the global stack's, in positions. `roomStackP(s)` is the room under the modelled size,
# `_globalMax(ld) - gTop` (src/pl-gc.jl: upstream's `gMax - gTop`); `_globalMax` counts the spare out, so `global_spare = 0`
# is `s->max += s->spare; s->spare = 0`.
"Release the global stack's spare when its room is below the spare's size or `always` (pl-alloc.c); whether it did."
function enableSpareStack_global!(ld::PL_local_data, always::Bool)::Bool
    if ld.global_spare != 0 &&
        (_globalMax(ld) - ld.gTop < ld.global_def_spare || always)
        ld.global_spare = 0                         # s->max += s->spare; s->spare = 0
        return true
    end
    return false
end

# PORT: pl-alloc.c enableSpareStack as enableSpareStack_trail!
# DIVERGES (since L1f f1b; G1-E): as `enableSpareStack_global!`, the trail's: its room is `_trailMax(ld) - length(ld.trail)`
# (src/pl-gc.jl: upstream's `tMax - tTop`).
"Release the trail's spare when its room is below the spare's size or `always` (pl-alloc.c); whether it did."
function enableSpareStack_trail!(ld::PL_local_data, always::Bool)::Bool
    if ld.trail_spare != 0 &&
        (_trailMax(ld) - length(ld.trail) < ld.trail_def_spare || always)
        ld.trail_spare = 0                          # s->max += s->spare; s->spare = 0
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
# argument slot's location. `push_cycle` tests the room by the sum, as upstream;
# the kernel's `push_goal` allocates by it too.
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
        ld.gstack[p] = lookupVolatileFunctor(ld, _atom_word!(ld, def.name), arity)  # functor->functor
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
# DIVERGES: `ce` is 1-based.
"Lay the list of the goals of the first `depth` frames of `ce` on the global stack; its compound word, or 0 without room (pl-alloc.c)."
function push_cycle(
    ld::PL_local_data{T}, ce::Vector{cycle_entry}, depth::Int
)::word where {T}
    size = depth * 3
    for i in 1:depth
        size += size_frame_term(ld, ce[i].frame)
    end
    ld.gTop + size < _globalMax(ld) || return word(0)   # gTop+size < gMax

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
# (upstream: `gTop = p+2`).
"Add to the dict being laid at `p` the pair of the key `name` and the goals of `ce`; the position after it, `p` without room (pl-alloc.c)."
function push_stack(
    ld::PL_local_data{T}, ce::Vector{cycle_entry}, depth::Int, name::Symbol, p::Int
)::Int where {T}
    pair = allocGlobalCells!(ld, 2)                 # gTop = p+2
    @assert pair == p "push_stack: the pair is not above the dict's last pair"
    w = push_cycle(ld, ce, depth)
    if w == word(0)
        ld.gTop = p - 1                             # gTop = p
        return p
    end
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
#   * ROOM TESTS. `gMax` is `_globalMax(ld)` (src/pl-gc.jl) and `roomStack(local)` is `lMax - lTop`, in positions. With too little room on
#     the global stack the context is the stack's name, and in `push_cycle` the dict gets no `cycle`, `non_terminating` or `stack`.
"The context of a stack overflow's error: a `stack_overflow` dict on the global stack, as a compound word (pl-alloc.c `push_overflow_context`)."
function push_overflow_context(ld::PL_local_data{T}, stack::Symbol)::word where {T}
    if ld.gTop + 2 * 7 + 6 >= _globalMax(ld)        # gTop+2*keys+extra < gMax, the caller's `extra` 6
        return _atom_word!(ld, mk_sym(T, stack))    # PL_new_atom(stack->name)
    end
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

# ORIGINAL: upstream's `Stack` has the two sizes as fields; here they are fields of the local data, in positions.
"The spare and the default spare of the stack `stack`, in bytes (upstream: `s->spare`, `s->def_spare`)."
function _stack_spares(ld::PL_local_data, stack::Symbol)::Tuple{Int, Int}
    stack === :local && return (8 * ld.local_spare, 8 * ld.local_def_spare)
    stack === :global && return (8 * ld.global_spare, 8 * ld.global_def_spare)
    stack === :trail && return (8 * ld.trail_spare, 8 * ld.trail_def_spare)
    return (0, 0)                                   # GD->combined_stack
end

# ORIGINAL: `allocGlobal` answers NULL for a string that does not fit (pl-alloc.c `globalBlob`) and every string after it; the kernel counts first
# and asks for the room at the next check. The newest strings past the room are those; what other cells put past `gMax` counts as it is.
"The cells counted on the global stack that upstream would have refused: the newest strings, whole, until the rest fits (0: all of it fits)."
function _refused_cells(ld::PL_local_data)::Int
    excess = ld.gTop - _globalMax(ld)
    over = 0
    i = length(ld.vblob)
    while over < excess && i > 0
        over += ld.vblob[i]
        i -= 1
    end
    return max(over, excess, 0)
end

# PORT: pl-alloc.c outOfStack as outOfStack!
# DIVERGES: the stacks that overflow here are the local, the global and the trail one (`stack`, the name `LD->outofstack` keeps since G1-C).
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
#   * THE ROOM. Upstream refuses the cells the global stack has no room for (`allocGlobal`), so `gTop` is not above `gMax` here, and the ball
#     has the room the refused cells did not get. The kernel has counted them already (a string's, `globalBlob`; `allocGlobalCells!`):
#     `_refused_cells`, the strings upstream would not have laid, are taken off the count while the ball is laid.
# The backtrace is saved under upstream's name, `out-of-stack`, and printed with the low-spare message (a spare is in positions,
# 8 bytes each); the combined stack (`:stack`) has no spare, as upstream's. NOT PORTED: the longjmp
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
        text = "[Thread $(PL_thread_self())]: failed to recover from $stack-overflow"      # s->name
        _qlf_Sdprintf!(ld, text * "\n")
        print_backtrace_named(ld, "out-of-stack")   # print_backtrace_named(msg)
        save_backtrace("crash")
        print_backtrace_named(ld, "crash")
        error(text, ": Sorry, cannot continue")
    end
    save_backtrace("out-of-stack")                  # save_backtrace(msg)
    spare, def_spare = _stack_spares(ld, stack)
    if spare < def_spare ÷ 4                        # s->spare < s->def_spare/4
        _qlf_Sdprintf!(
            ld,
            "[Thread $(PL_thread_self())]: $stack-overflow: spare=$spare (def=$def_spare)\nLast resource exception:\n"
        )
        print_backtrace_named(ld, "out-of-stack")
    end
    over = _refused_cells(ld)                       # (the DIVERGES of the room, above)
    ld.gblob -= over
    enableSpareStacks!(ld)
    ld.trim_stack_requested = true                  # LD->trim_stack_requested = true (pl-alloc.c:695)
    ld.exception_processing = true
    ld.outofstack = stack                           # LD->outofstack = stack
    ctx = push_overflow_context(ld, stack)          # word ctx = push_overflow_context(s, 6)
    if ld.gTop + 5 < _globalMax(ld)                 # gTop+5 < gMax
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
    else
        _qlf_Sdprintf!(
            ld,
            "ERROR: Out of global-stack.\nERROR: No room for exception term.  Aborting.\n"
        )
        ld.slots[ld.exception_bin + 1] = _atom_word!(ld, mk_sym(T, Symbol("abort")))   # *valTermRef(LD->exception.bin) = the atom
    end
    ld.gblob += over
    ld.exception_term = ld.exception_bin            # exception_term = exception_bin
    return false
end

# PORT: pl-alloc.c raiseStackOverflow
# DIVERGES: the overflow of the combined stack (`STACK_OVERFLOW`, `&GD->combined_stack`) is kept in `LD->outofstack` as `:stack`. There is no `ARGUMENT_OVERFLOW` (the argument stack doubles), and `MEMORY_OVERFLOW` is Julia's
# `OutOfMemoryError`; `false` ("some other error is pending") returns `false`, as upstream.
"Raise the overflow `overflow` reports (pl-alloc.c)."
function raiseStackOverflow(ld::PL_local_data{T}, overflow::boolex_t)::Bool where {T}
    if overflow == LOCAL_OVERFLOW
        return outOfStack!(ld, STACK_OVERFLOW_RAISE)
    elseif overflow == GLOBAL_OVERFLOW
        return outOfStack!(ld, STACK_OVERFLOW_RAISE, :global)
    elseif overflow == STACK_OVERFLOW
        return outOfStack!(ld, STACK_OVERFLOW_RAISE, :stack)
    elseif overflow == TRAIL_OVERFLOW
        return outOfStack!(ld, STACK_OVERFLOW_RAISE, :trail)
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
# goes to the HOST. Not every one gets that far: three bare `catch` blocks in src/ return a value and do not
# rethrow, so an `OutOfMemoryError` raised inside their `try` stops there: `leapsecs_read` (src/os/pl-libtai.jl),
# `_timezone_seconds` (src/os/pl-prologflag.jl)
# and `_functor_arity_checked` (src/pl-gc.jl).
# Test: test/foreign/test_query_out_of_memory.jl; it raises the error at ONE point of a step (a host value's
# equality, during head unification), not by exhausting memory.

# ORIGINAL (L1f f2, audit D-0036; pl-gc.c grow_stacks: `tsize + gsize + lsize > LD->stacks.limit`): the ONE limit over the three
# stacks as the callers that are not yet G1-D's measure it. DIVERGES: in words; the local stack by its size (`lMax` and its spare),
# the global stack by its use (`gTop`) and its spare, the trail by its entries and its spare (the spares since L1f f1b, audit D-0042:
# reserves, released by `enableSpareStacks!`); the record pools (frames, choices) are Julia objects and do not count. Since G1-D the
# stack shifter (`grow_stacks!`, src/pl-gc.jl) and `ensureGlobalSpace`/`hasStackSpace` below use the modelled sizes instead
# (`global_size`, `trail_size`), and so do `allocGlobalNoShift`, pl-dict.jl's `_dict_overflow` and pl-fli.jl's
# `has_emergency_space_global` (G1-D4), the spares' room (`enableSpareStack_global!`, `trim_stack_global!` and the trail's,
# upstream's `roomStackP`), `set_stack_limit!`'s sizes and `statistics/2`'s free room (G1-E). Only pl-wam.jl's kernel-only check
# at `depart_or_retry_continue` (the trail's limit, DIVERGES (2) there) still reads this sum.
"The words the three stacks take once `g` more global cells are laid out (pl-gc.c `grow_stacks`' sum)."
@inline _stacks_in_use(ld::PL_local_data, g::Int)::Int =
    (ld.lMax + ld.local_spare) + (ld.gTop + ld.gblob + g + ld.global_spare) +
    (length(ld.trail) + ld.trail_spare)

# ORIGINAL: upstream refuses a growth by what the stacks NEED, never by their sizes (af9e2e7e pl-gc.c grow_stacks: `need = ulocal + utrail +
# uglobal`, `limit > need`). The sizes may be above the limit with little in use: an overflow that passes several queries (callProlog) is
# trimmed in the innermost one, where the local stack is still full, and `LD->outofstack` is NULL in the others
# (`resumeAfterException`); the local stack then keeps the size the raised limit gave it, in upstream too.
"Do the stacks need more than the limit (pl-gc.c `grow_stacks`' `need`; at least the sizes a thread starts with)? For the run loop's own check at the call port."
@noinline _stacks_over_limit(ld::PL_local_data)::Bool =
    needStack(ld, :local) + needStack(ld, :global) + needStack(ld, :trail) >
    max(ld.stacks_limit, STACKS_INITIAL)

# PORT: pl-incl.h BIND_GLOBAL_SPACE
"The global cells `hasStackSpace` keeps free beyond a request: room to bind an attributed variable (pl-incl.h)."
const BIND_GLOBAL_SPACE = 7

# PORT: pl-incl.h BIND_TRAIL_SPACE
"The trail entries `hasStackSpace` keeps free beyond a request (pl-incl.h)."
const BIND_TRAIL_SPACE = 6

# PORT: pl-incl.h hasStackSpace
# (pl-incl.h:2662-2668 at 18168e62:
#     #define hasStackSpace(g, t) \
#             (hasGlobalSpace_((g)+BIND_GLOBAL_SPACE) && \
#              hasTrailSpace(t+BIND_TRAIL_SPACE))
#     #define hasGlobalSpace_(n) likely(hasSpace(gTop, gMax, (n)))
# )
# DIVERGES (G1-C3; G1-D): `gMax` and `tMax` are the modelled sizes' (`_globalMax`, `_trailMax`, src/pl-gc.jl); the vector must hold the `g` cells as
# well (it grows on demand, and the VM's `@ENSURE_GLOBAL_SPACE` writes after this test without growing it).
"Do `g` more global cells and `t` more trail entries fit, with the room to bind, without growing a stack (pl-incl.h `hasStackSpace`; `hasGlobalSpace(g)` is `t` = 0)?"
@inline hasStackSpace(ld::PL_local_data, g::Int, t::Int=0)::Bool =
    ld.gTop + g <= length(ld.gstack) &&
    _hasGlobalSpace(ld, g + BIND_GLOBAL_SPACE) &&
    _hasTrailSpace(ld, t + BIND_TRAIL_SPACE)

# ORIGINAL: `hasGlobalSpace_(n)` and `hasTrailSpace(n)` (pl-incl.h:2665-2668 at 18168e62) under the modelled sizes (`_globalMax`, `_trailMax`, src/pl-gc.jl).
"Do `n` more global cells fit the stack's size (pl-incl.h `hasGlobalSpace_`)?"
@inline _hasGlobalSpace(ld::PL_local_data, n::Int)::Bool = ld.gTop + n <= _globalMax(ld)
"Do `n` more trail entries fit the stack's size (pl-incl.h `hasTrailSpace`)?"
@inline _hasTrailSpace(ld::PL_local_data, n::Int)::Bool =
    length(ld.trail) + n <= _trailMax(ld)

# PORT: pl-gc.c f_ensureStackSpace
# (pl-gc.c:4696-4743 at 18168e62)
# DIVERGES: the stacks grow whatever `flags` says (a shift moves nothing here: positions are offsets, so `ALLOW_SHIFT` has nothing to guard; flags 0 =
# no collection, every site not ruled SAFE in docs/g1gc_safe_points.md). The collection of `ALLOW_GC` is the hook `considerGC` (src/pl-gc.jl; `site` is
# the audit table's row, recorded under `ld.gc_force`, FAKE_GC's model: a forced collection runs even when the room is there); its `rc != true` arm is
# the hook's false: the growth follows. A shifter that is blocked (`growStacks` answers false) ends in the overflow of the stack without room, where
# upstream passes the false on: a caller here must find an exception.
# DIVERGES (G1-D5): a stack without room for 0 cells asks for one. It is short only when the kernel's unchecked 1-cell allocations
# (`allocGlobalCells!`) have put `gTop` past the modelled size, which upstream's checked allocations never do (its `gmin = 0` makes no request:
# `grow_stacks`' `!(l || g || t)`); `nextStackSize` adds the overshoot (`needed += top - max`), so the stack grows past `gTop` instead of raising.
"Make room for `gcells` cells on the global stack and `tcells` entries on the trail, collecting and growing the stacks: `BOOLEX_TRUE` or an overflow code (pl-gc.c `f_ensureStackSpace`); `flags` `ALLOW_GC` lets the stack collector run first at a site the audit rules SAFE."
function f_ensureStackSpace(
    ld::PL_local_data, gcells::Int, tcells::Int, flags::Int=0,
    site::Symbol=:ensureStackSpace
)::boolex_t
    fits = _hasGlobalSpace(ld, gcells) && _hasTrailSpace(ld, tcells)
    fits && !ld.gc_force && return BOOLEX_TRUE

    if !fits && (ld.gc.active != 0 || ld.exception_processing)
        enableSpareStack_global!(ld, true)          # enableSpareStack((Stack)&LD->stacks.global, true)
        enableSpareStack_trail!(ld, true)           # enableSpareStack((Stack)&LD->stacks.trail,  true)

        if _hasGlobalSpace(ld, gcells) && _hasTrailSpace(ld, tcells)
            return BOOLEX_TRUE
        end
    end

    if (flags & ALLOW_GC) != 0 && considerGC(ld, flags, GC_GLOBAL_OVERFLOW, site)   # G1-GC safe point: garbageCollect(GC_GLOBAL_OVERFLOW)
        fits = _hasGlobalSpace(ld, gcells) && _hasTrailSpace(ld, tcells)
    end
    fits && return BOOLEX_TRUE

    # Consider a stack-shift.  ALLOW_GC implies ALLOW_SHIFT
    gmin = if !_hasGlobalSpace(ld, gcells)          # if ( !hasGlobalSpace_(gcells) || tight(global) )
        max(gcells, 1)
    elseif tight(ld, :global) != 0
        gcells
    else
        0
    end
    tmin = if !_hasTrailSpace(ld, tcells)           # if ( !hasTrailSpace(tcells) || tight(trail) )
        max(tcells, 1)
    elseif tight(ld, :trail) != 0
        tcells
    else
        0
    end

    rc = growStacks(ld, 0, gmin, tmin)
    Int(rc) < 0 && return rc                        # if ( (rc=growStacks(0, gmin, tmin)) != true ) return rc;
    if _hasGlobalSpace(ld, gcells) && _hasTrailSpace(ld, tcells)
        return BOOLEX_TRUE
    end

    return _hasGlobalSpace(ld, gcells) ? TRAIL_OVERFLOW : GLOBAL_OVERFLOW
end

# PORT: pl-gc.h ensureStackSpace_ex
# DIVERGES: `if ( hasStackSpace(gcells, tcells) ) return true;` is the first test of `f_ensureStackSpace`, which a forced collection (`ld.gc_force`) must reach.
"Make room for `gcells` cells and `tcells` trail entries, or raise the overflow (pl-gc.h `ensureStackSpace_ex`)."
function ensureStackSpace_ex(
    ld::PL_local_data, gcells::Int, tcells::Int, flags::Int=0,
    site::Symbol=:ensureStackSpace
)::Bool
    rc = f_ensureStackSpace(
        ld, gcells + BIND_GLOBAL_SPACE, tcells + BIND_TRAIL_SPACE, flags, site
    )
    rc == BOOLEX_TRUE && return true
    return raiseStackOverflow(ld, rc)
end

# PORT: pl-gc.h ensureGlobalSpace
"Make room for `n` cells above `gTop`, collecting and growing the stack, or raise the overflow (pl-gc.h `ensureGlobalSpace(n, flags)`)."
ensureGlobalSpace(
    ld::PL_local_data, n::Int, flags::Int=0, site::Symbol=:ensureGlobalSpace
)::Bool = ensureStackSpace_ex(ld, n, 0, flags, site)

# PORT: pl-alloc.c allocGlobalNoShift
# (pl-alloc.c:820-831 at 18168e62: `if ( gTop+n > gMax ) return NULL; result = gTop; gTop += n; return result;`)
# DIVERGES (G1-D): `gMax` is the modelled size's (`_globalMax`, src/pl-gc.jl; a released spare raises it, as `s->max += spare`); the
# cells are `allocGlobalCells!`'s, whose vector grows on demand past the model; returns the first cell's position, 0 for NULL. No
# growth, no limit and no exception arm: the caller passes `GLOBAL_OVERFLOW` up and its predicate makes room (`makeMoreStackSpace`,
# src/pl-gc.jl, which releases the spare while an exception is processed, then grows the stack) and retries, as upstream's.
"`n` cells at `gTop` if they fit the global stack's modelled size, else 0 (pl-alloc.c `allocGlobalNoShift`)."
function allocGlobalNoShift(ld::PL_local_data, n::Int)::Int
    ld.gTop + n <= _globalMax(ld) || return 0       # if ( gTop+n > gMax ) return NULL;
    return allocGlobalCells!(ld, n)                 # result = gTop; gTop += n;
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
# the vector grows to hold position `top`, doubling. No cap of its own: the modelled size governs, where
# the callers check it (`ensureGlobalSpace`, `allocGlobalNoShift`: G1-D), and `stacks_limit` through `grow_stacks!`.
# It is no shift: `grow_stacks!` counts those (`shift_status.global_shifts`) when the modelled size changes.
"Grow the global stack to hold at least `top` cells."
@noinline function _growGlobalStack!(ld::PL_local_data, top::Int)::Nothing
    n = max(top, 2 * length(ld.gstack), 1024)
    enterGC(ld)                                                  # atom-gc synchronisation: the vector is replaced
    try
        resize!(ld.gstack, n)
    finally
        leaveGC(ld)
    end
    return nothing
end

# PORT: pl-alloc.c globalIndirectFromCode
# (pl-alloc.c:1051-1058 at the pin, over `VM_globalIndirectFromCode`; its callers are `H_STRING` (pl-vmi.c:625), `B_STRING` (:1027) and `T_STRING` (:6576)
# after `ENSURE_GLOBAL_SPACE(gsizeIndirectFromCode(PC), ...)`:
#     word
#     globalIndirectFromCode(Code *PC)
#     { GET_LD
#       struct word_and_Code retval = VM_globalIndirectFromCode(*PC);
#       *PC = retval.code;
#       return retval.word;
#     }
# )
# DIVERGES: a clause holds no inline indirect: its operand is ONE code word, the index of the literal in the clause's literal vector (the
# `B_FLOAT`/`B_STRING` labels of src/pl-wam.jl read `PCl[PCc[PC]]`), so the "copy of the data words from the code" is the literal's word
# in a cell (`_word_of!`: a value-table entry with its box at `gTop+1`, `_vword!`), and the answer is the pair `(word, PC after the
# operand)` instead of a word and a pointer written through `*PC`. The room is `_vword!`'s own (the stack grows on demand): there is no
# `gsizeIndirectFromCode` and no `ENSURE_GLOBAL_SPACE` to call first. A literal that is a small integer answers its tagged word and no box.
"The word of the literal the operand at `PC` of the code `PCc` names (an index into `PCl`) and the position after the operand (pl-alloc.c `globalIndirectFromCode`)."
function globalIndirectFromCode(
    ld::PL_local_data{T}, PCc::Vector{code}, PCl::Vector{T}, PC::Int
)::Tuple{word, Int} where {T}
    w = _word_of!(ld, PCl[PCc[PC]])                         # VM_globalIndirectFromCode(*PC): the data, copied to the global stack
    return (w, PC + 1)                                      # *PC = retval.code; return retval.word
end

# The foreign-code allocation family (pl-alloc.c:1104-1207 at the pin). At the pin `GC_MALLOC`, `GC_MALLOC_ATOMIC`, `GC_MALLOC_UNCOLLECTABLE`,
# `GC_MALLOC_ATOMIC_UNCOLLECTABLE`, `GC_REALLOC` and `GC_FREE` are macros for libc `malloc`, `realloc` and `free` (pl-alloc.h:42-49: `HAVE_BOEHM_GC`
# is defined nowhere), and the `GC_SET_FLAGS(mem, GC_FLAG_UNCOLLECTABLE)` lines of the two `_unmanaged` variants are compiled out
# (`#if defined(HAVE_BOEHM_GC) && defined(GC_FLAG_UNCOLLECTABLE)`). So the six allocators are one `malloc` with `outOfCore()` on NULL, `PL_realloc`
# is `realloc` with the same test and `PL_free` is `free`: `Libc.malloc`, `Libc.realloc` and `Libc.free` do the same job on the same C heap.
# DIVERGES (all nine): `outOfCore` is `fatalError(...)` upstream (the process ends); in the kernel `outOfCore` (ALLOCGAP2, below) raises a Julia
# error through the kernel's `fatalError` (src/pl-init.jl), so a NULL from the C heap raises that error. `size` is an `Int`
# (upstream `size_t`): a size past 2^63-1 is not supported. The block is a `Ptr{Cvoid}` of the C heap, not a Julia value: Julia's
# collector does not see it, so every block is freed with `PL_free` (`PL_malloc_atomic` and the `_uncollectable` / `_unmanaged` variants differ from
# `PL_malloc` only for a Boehm collector, which the pin does not use, and are `PL_malloc`'s own body here). No kernel function takes such a pointer:
# the text functions drop `BUF_MALLOC` (src/pl-fli.jl:1070) and answer Julia vectors, so these are the entries a Julia foreign function calls
# when it hands C code memory C will `free()`.
# PORT: pl-alloc.c PL_malloc
"`PL_malloc(size)`: `size` bytes of C heap; `outOfCore()` ends the process when there are none (pl-alloc.c)."
function PL_malloc(size::Int)::Ptr{Cvoid}
    mem = Libc.malloc(size)
    mem != C_NULL && return mem                             # if ( (mem = GC_MALLOC(size)) ) return mem;
    return outOfCore()                                     # outOfCore(); return NULL;
end

# PORT: pl-alloc.c PL_malloc_atomic
"`PL_malloc_atomic(size)`: as `PL_malloc`; upstream only tells a Boehm collector the block holds no pointers (pl-alloc.c)."
function PL_malloc_atomic(size::Int)::Ptr{Cvoid}
    mem = Libc.malloc(size)                                 # GC_MALLOC_ATOMIC(size)
    mem != C_NULL && return mem
    return outOfCore()
end

# PORT: pl-alloc.c PL_malloc_uncollectable
"`PL_malloc_uncollectable(size)`: as `PL_malloc`; upstream only asks a Boehm collector never to free the block (pl-alloc.c)."
function PL_malloc_uncollectable(size::Int)::Ptr{Cvoid}
    mem = Libc.malloc(size)                                 # GC_MALLOC_UNCOLLECTABLE(size)
    mem != C_NULL && return mem
    return outOfCore()
end

# PORT: pl-alloc.c PL_malloc_atomic_uncollectable
"`PL_malloc_atomic_uncollectable(size)`: `PL_malloc_atomic` and `PL_malloc_uncollectable` together (pl-alloc.c)."
function PL_malloc_atomic_uncollectable(size::Int)::Ptr{Cvoid}
    mem = Libc.malloc(size)                                 # GC_MALLOC_ATOMIC_UNCOLLECTABLE(size)
    mem != C_NULL && return mem
    return outOfCore()
end

# PORT: pl-alloc.c PL_malloc_unmanaged
"`PL_malloc_unmanaged(size)`: as `PL_malloc`; upstream clears a Boehm collector's hold on the block, a line compiled out at the pin (pl-alloc.c)."
function PL_malloc_unmanaged(size::Int)::Ptr{Cvoid}
    mem = Libc.malloc(size)                                 # GC_MALLOC(size), then GC_SET_FLAGS under HAVE_BOEHM_GC: compiled out
    mem != C_NULL && return mem
    return outOfCore()
end

# PORT: pl-alloc.c PL_malloc_atomic_unmanaged
"`PL_malloc_atomic_unmanaged(size)`: `PL_malloc_unmanaged` for a block without pointers (pl-alloc.c)."
function PL_malloc_atomic_unmanaged(size::Int)::Ptr{Cvoid}
    mem = Libc.malloc(size)                                 # GC_MALLOC_ATOMIC(size), then GC_SET_FLAGS under HAVE_BOEHM_GC: compiled out
    mem != C_NULL && return mem
    return outOfCore()
end

# PORT: pl-alloc.c PL_realloc
# DIVERGES: as the family above. `mem == C_NULL` is a plain `malloc(size)` as `realloc(NULL, size)` is. As upstream, a `size` of 0 is passed to
# `realloc` as it is: a libc that answers NULL for it makes this end the process through `outOfCore()`.
"`PL_realloc(mem, size)`: resize the C-heap block `mem` to `size` bytes; `outOfCore()` ends the process on failure (pl-alloc.c)."
function PL_realloc(mem::Ptr{Cvoid}, size::Int)::Ptr{Cvoid}
    newmem = Libc.realloc(mem, size)                        # GC_REALLOC(mem, size)
    newmem != C_NULL && return newmem
    return outOfCore()                                     # if ( !(newmem = ...) ) outOfCore();
end

# PORT: pl-alloc.c PL_free
"`PL_free(mem)`: release a block of `PL_malloc` and its variants; `C_NULL` is accepted as `free(NULL)` is (pl-alloc.c)."
function PL_free(mem::Ptr{Cvoid})::Nothing
    Libc.free(mem)                                          # GC_FREE(mem)
    return nothing
end

# PORT: pl-alloc.c newTerm
# DIVERGES: returns the position of the cell (upstream: its address). `allocGlobalCells!` is not a safe point (see its note and the
# row `pl-alloc.c:811` of docs/g1gc_safe_points.md) and cannot fail.
# MEMORY/THREAD: one fresh unbound cell of the engine's own global stack; a second thread has its own stack (`ld`), and a collection
# never runs inside this call.
"A fresh variable cell on the global stack; its position (pl-alloc.c `newTerm`)."
newTerm(ld::PL_local_data{T}) where {T} = allocGlobalCells!(ld, 1)

# PORT: pl-alloc.c put_double
# DIVERGES: returns the term, as `put_number` (src/pl-gmp.jl) does for its write through `at`; a float is a value-table word (D1: row
# `pl-alloc.c:1013` of docs/g1gc_safe_points.md), so there are no two guard words and no `ensureGlobalSpace(2+WORDS_PER_DOUBLE, ALLOW_GC)`:
# it cannot fail. A NaN is the canonical one (SWI-Prolog's 1.5NaN).
# MEMORY/THREAD: no cells are laid out; the float is an immutable value, shared safely by any thread and kept alive by Julia's GC.
"The float `d` as a term, a NaN as the canonical NaN (pl-alloc.c `put_double`)."
function put_double(::Type{T}, d::Float64)::T where {T}
    isnan(d) && (d = PL_nan())                      # SWI-Prolog canonical 1.5NaN
    return mk_gnd(T, d)
end

# PORT: pl-alloc.c PL_linger
# DIVERGES: the pin's build has no Boehm collector (`HAVE_BOEHM_GC` is defined nowhere at 18168e62), so upstream's body is `return false`:
# nothing to clear, memory is not "uncollectable" here (Julia's); `mem` is any object.
"Hand `mem` back to the collector: false, there is none to hand it to (pl-alloc.c `PL_linger`)."
PL_linger(mem)::Bool = false

# PORT: pl-alloc.c heapUsed
# DIVERGES: upstream asks tcmalloc (`MallocExtension_GetNumericProperty`, a weak symbol) and answers 0 where it is not linked; the kernel's
# heap is Julia's (see `programSpace`, src/pl-prims.jl, the same 0 as the 10.1.19 oracle's).
"The bytes of the C heap in use: 0, no allocator statistics (pl-alloc.c `heapUsed`)."
heapUsed()::Int = 0

# PORT: pl-alloc.c initAlloc
# DIVERGES: nothing is left to initialise (the Boehm collector, `MALLOC_TRACE` and `malloc_debug` are builds the kernel has no twin of), so
# the once-only guard (`static int done`) has nothing to guard and is left out: the kernel keeps no module-level mutable state.
"Initialise the allocator (pl-alloc.c `initAlloc`): nothing to do in the kernel."
initAlloc()::Nothing = nothing

# ORIGINAL: `WEAK_IMPORT(MallocExtension_GetNumericProperty)` and `..._SetNumericProperty` (pl-incl.h:3250-3264): the address of the function
# in this process, NULL when no tcmalloc is loaded. Asked again at each use, where the C keeps `wf<Name>`.
"The address of tcmalloc's reader of a numeric property, `C_NULL` when this process has no tcmalloc."
_tcmalloc_get()::Ptr{Cvoid} = PL_dlsym(C_NULL, "MallocExtension_GetNumericProperty")
"The address of tcmalloc's writer of a numeric property, `C_NULL` when this process has no tcmalloc."
_tcmalloc_set()::Ptr{Cvoid} = PL_dlsym(C_NULL, "MallocExtension_SetNumericProperty")

# ORIGINAL: `WEAK_FUNC(MallocExtension_GetNumericProperty)(name, &val)`: the value, or `nothing` where the C function answers 0. The NULL
# test is for a database that was made in another process than the one that asks.
"The value of tcmalloc's numeric property `name`, read with the function at `get`; `nothing` when it has none."
function _malloc_numeric_property(get::Ptr{Cvoid}, name::String)::Union{Nothing, UInt64}
    get == C_NULL && return nothing
    val = Ref{Csize_t}(0)
    ok = ccall(get, Cint, (Cstring, Ref{Csize_t}), name, val)
    return ok != 0 ? UInt64(val[]) : nothing
end

# PORT: pl-alloc.c tcmalloc_properties
# DIVERGES: a tuple knows its length, so there is no NULL at its end.
"The numeric properties of tcmalloc that `malloc_property/1` and `set_malloc/1` know (pl-alloc.c)."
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

# ORIGINAL: `streq(s, *pname)` over `tcmalloc_properties`, for the bytes `PL_atom_nchars(name, NULL)` answers.
"The index of the property with the bytes `s` in `tcmalloc_properties`, 0 when there is none."
function _tcmalloc_property_index(s::AbstractVector{UInt8})::Int
    for i in 1:length(tcmalloc_properties)
        codeunits(tcmalloc_properties[i]) == s && return i
    end
    return 0
end

# PORT: pl-alloc.c malloc_property
# (pl-alloc.c:1664-1736 at af9e2e7e)
# DIVERGES: `pname` is an index in `tcmalloc_properties`, which is what the retry address holds; the function `get` is an argument. A `prop`
# that is neither unbound nor a term `Name(Value)` fails.
"""
    malloc_property(ld, get, prop, handle) -> foreign_t

`malloc_property(?Property)`: `Property` is `Name(Value)` for a numeric property of tcmalloc, read with the function at `get` (pl-alloc.c).
"""
function malloc_property(
    ld::PL_local_data{T}, get::Ptr{Cvoid}, prop::term_t, handle::control_t{T}
)::foreign_t where {T}
    ctl = PL_foreign_control(handle)
    ctl == FRG_CUTTED && return FTRUE
    if ctl == FRG_FIRST_CALL
        na = PL_get_name_arity(ld, prop)
        if na !== nothing && na[2] == 1
            s = PL_atom_nchars(ld, na[1])
            if s !== nothing
                i = _tcmalloc_property_index(view(s[2], 1:s[1]))
                val =
                    i == 0 ? nothing : _malloc_numeric_property(get, tcmalloc_properties[i])
                if val !== nothing
                    a = PL_new_term_ref(ld)
                    _PL_get_arg(ld, 1, prop, a)
                    return PL_unify_uint64(ld, a, val) ? FTRUE : FFALSE
                end
            end
            return FFALSE
        end
        PL_is_variable(ld, prop) || return FFALSE
        pname = 1                                           # pname = tcmalloc_properties; goto enumerate
    else                                                    # PL_REDO
        pname = PL_foreign_context_address(handle)
    end

    fid = PL_open_foreign_frame(ld)                         # enumerate:
    a = PL_new_term_ref(ld)
    while pname <= length(tcmalloc_properties)
        name = tcmalloc_properties[pname]
        val = _malloc_numeric_property(get, name)
        # PL_unify_term(prop, PL_FUNCTOR_CHARS, *pname, 1, PL_INT64, val)
        if val !== nothing && PL_unify_functor(ld, prop, mk_sym(T, Symbol(name)), 1) &&
            PL_get_arg(ld, 1, prop, a) && PL_unify_int64(ld, a, val % Int64)
            PL_close_foreign_frame(ld, fid)
            pname += 1
            return pname <= length(tcmalloc_properties) ? PL_retry_address(pname) : FTRUE
        end
        PL_exception(ld, 0) != 0 && return FFALSE
        PL_rewind_foreign_frame(ld, fid)
        a = PL_new_term_ref(ld)
        pname += 1
    end
    PL_close_foreign_frame(ld, fid)
    return FFALSE
end

# PORT: pl-alloc.c set_malloc
# (pl-alloc.c:1738-1768 at af9e2e7e)
# DIVERGES: the function `set` is an argument.
"`set_malloc(+Property)`: set the numeric property `Name` of `Name(Value)` with the function at `set` (pl-alloc.c)."
function set_malloc(
    ld::PL_local_data{T}, set::Ptr{Cvoid}, prop::term_t
)::foreign_t where {T}
    na = PL_get_name_arity(ld, prop)
    if na !== nothing && na[2] == 1
        s = PL_atom_nchars(ld, na[1])
        a = PL_new_term_ref(ld)
        PL_get_arg(ld, 1, prop, a) || return FFALSE
        val = PL_get_size_ex(ld, a, UInt64)
        val === nothing && return FFALSE
        if s !== nothing
            i = _tcmalloc_property_index(view(s[2], 1:s[1]))
            if i != 0
                name = tcmalloc_properties[i]
                if set != C_NULL && ccall(set, Cint, (Cstring, Csize_t), name, val) != 0
                    return FTRUE
                end
                return if PL_permission_error(ld, "set", "malloc_property", prop)
                    FTRUE
                else
                    FFALSE
                end
            end
            return PL_domain_error(ld, "malloc_property", prop) ? FTRUE : FFALSE
        end
    end
    return PL_type_error(ld, "malloc_property", prop) ? FTRUE : FFALSE
end

# ORIGINAL: the two entry points `initTCMalloc` registers, with the varargs signature of the dispatch table.
"`malloc_property/1` as the dispatch calls it."
pl_malloc_property1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} = malloc_property(ld, _tcmalloc_get(), PL__t0, PL__ctx)
"`set_malloc/1` as the dispatch calls it."
pl_set_malloc1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
) where {T} = set_malloc(ld, _tcmalloc_set(), PL__t0)

# ORIGINAL: the `PL_register_foreign_in_module` calls of `initTCMalloc`, a table that is bound on demand (see `_N_BUILTIN_VA`, src/pl-ext.jl).
"The predicates `initTCMalloc` registers: `malloc_property/1` and `set_malloc/1`."
const tcmalloc_extension = (
    PL_extension(
        "malloc_property", 1, pl_malloc_property1_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("set_malloc", 1, pl_set_malloc1_va, PL_FA_VARARGS)
)

# PORT: pl-alloc.c initTCMalloc
# (pl-alloc.c:1805-1846 at af9e2e7e)
# DIVERGES: the database is the argument, so the `static` guard and `is_tcmalloc` are left out: each database gets its flag and its predicates.
# The two functions are arguments with the found ones as defaults. A process without tcmalloc defines nothing, as upstream: a call of
# `malloc_property/1` or `set_malloc/1` is `existence_error(procedure, Name/1)` there (test/core_lang/test_allocgap2.jl, rows ag5 and ag6).
# The imports for thread_idle/2 and trim_heap/0 (`MallocExtension_MarkThreadIdle`, ...) are not made here: see `pl_thread_idle2_va`.
"Probe for tcmalloc and, where it is in use, set the flag `malloc` and register its two predicates; how many (pl-alloc.c `initTCMalloc`)."
function initTCMalloc(
    gd::PL_global_data{T}, get::Ptr{Cvoid}=_tcmalloc_get(), set::Ptr{Cvoid}=_tcmalloc_set()
)::Int where {T}
    count = 0                                               # int set = 0
    if get != C_NULL
        in_use = _malloc_numeric_property(get, "generic.current_allocated_bytes")
        (in_use !== nothing && in_use > 100000) || return 0
        setPrologFlag(gd, "malloc", FT_ATOM, "tcmalloc")
        _register_tcmalloc(gd, 1)
        count += 1
    end
    if set != C_NULL
        _register_tcmalloc(gd, 2)
        count += 1
    end
    return count
end

# ORIGINAL: `PL_register_foreign_in_module("system", ...)` for entry `k` of `tcmalloc_extension`.
"Register entry `k` of `tcmalloc_extension` in the module `system`."
function _register_tcmalloc(gd::PL_global_data{T}, k::Int)::Bool where {T}
    e = if k == 1
        ("malloc_property", PL_FA_NONDETERMINISTIC | PL_FA_VARARGS)
    else
        ("set_malloc", PL_FA_VARARGS)
    end
    return PL_register_foreign_in_module(
        gd, _bare_local_data(gd), "system", e[1], 1, _EXT_TCMALLOC_FIRST + k, e[2]
    )
end

# Not a port of C code: glibc's `struct mallinfo2` (malloc.h).
"What glibc's `mallinfo2(3)` answers; `uordblks` is the number of bytes in use."
struct mallinfo2_t
    arena::Csize_t
    ordblks::Csize_t
    smblks::Csize_t
    hblks::Csize_t
    hblkhd::Csize_t
    usmblks::Csize_t
    fsmblks::Csize_t
    uordblks::Csize_t
    fordblks::Csize_t
    keepcost::Csize_t
end

# PORT: pl-alloc.c initPTMalloc
# (`#ifdef HAVE_MALLINFO2`, the pin's build; `mallinfo` is the branch of an older glibc. `malloc_trim` is imported by the function that calls it.)
# DIVERGES: the database is the argument. The `static` guard and `is_ptmalloc` are left out: each database gets its flag, and the C library of a
# process does not change. A C library without `mallinfo2` leaves the flag undefined, as upstream's weak import does.
"Probe for glibc's malloc: more than 100000 bytes given out by it define the flag `malloc` as `ptmalloc` (pl-alloc.c `initPTMalloc`)."
function initPTMalloc(gd::PL_global_data{T})::Bool where {T}
    f = PL_dlsym(C_NULL, "mallinfo2")                       # WEAK_IMPORT(mallinfo2)
    f == C_NULL && return false
    if ccall(f, mallinfo2_t, ()).uordblks > 100000
        setPrologFlag(gd, "malloc", FT_ATOM, "ptmalloc")
        return true
    end
    return false
end

# PORT: pl-alloc.c initMalloc
"Probe the known allocators and define the flag `malloc` for the one found; whether there was one (pl-alloc.c `initMalloc`)."
initMalloc(gd::PL_global_data)::Bool = initTCMalloc(gd) != 0 || initPTMalloc(gd)

# PORT: pl-alloc.c globalBlob
# (pl-alloc.c:866-883 at 18168e62: `lw = (len+sizeof(word))/sizeof(word)`, `p = allocGlobal(2+lw)`, `mkBlobHdr(lw, pad, tag)` at
# both ends, the pad word zeroed.) `len` is in bytes.
# DIVERGES: a string's bytes are a Julia `String` in the value table (D1), so nothing is laid out: the `2+lw` cells are COUNTED in
# `ld.gblob`, less the one that is the entry's box on the stack. No `tag` (the only one is `TAG_STRING`), no header or pad word. It is
# called where the string gets its word (`_vword!`, `_vword_at!`), not from `globalString`, which builds a term and has no engine.
# No NULL and no shift or collection here: the word's callers check nothing, so an overflow is raised by the next checked
# allocation or the next call (`hasStackSpace`, src/pl-wam.jl), which the string's room is part of: past the limit by at most
# what one built-in builds. A term reference holding a string without a box (a slot's side value) counts nothing.
"Count the cells of a blob of `len` bytes on the global stack (pl-alloc.c `globalBlob`); the cells beyond its box."
@inline function globalBlob(ld::PL_local_data, len::Int)::Int
    lw = (len + sizeof(word)) ÷ sizeof(word)
    extra = 2 + lw - 1
    ld.gblob += extra
    return extra
end

# PORT: pl-alloc.c globalString
# DIVERGES: a string is a grounded `String` term (the term interface), not 'B' + bytes in words on the global stack (D1: a string is a
# value-table word, row `pl-alloc.c:1013` of docs/g1gc_safe_points.md): the term is built by `mk_gnd`, its blob is counted when it gets
# its word (`globalBlob`), and there is no NULL when the stack is full: the term is returned (upstream returns the `word`, 0 on
# failure). `len` is `length(s)`; the bytes `s` are
# the Latin-1 characters of the text (the term holds them as UTF-8, `utf8_put_char`), as upstream's 'B' string is read back by
# `getCharsString`. The `DEBUG(CHK_SECURE, ...)` read-back is left out.
# MEMORY/THREAD: nothing is laid out on the engine's stacks; the string is an immutable value, kept by Julia's GC, safe under any thread.
"The string term of the Latin-1 bytes `s` (pl-alloc.c `globalString`)."
function globalString(::Type{T}, s::Vector{UInt8})::T where {T}
    b = UInt8[]
    sizehint!(b, length(s))
    for c in s
        utf8_put_char(b, Int(c))
    end
    return mk_gnd(T, String(b))
end

# PORT: pl-alloc.c globalWString
# DIVERGES: as `globalString`, a `String` term. Upstream stores a text whose characters are all `<= 0xff` as a 'B' string and any other as
# a 'W' string; the term holds the characters as they are and `getCharsString` / `getCharsWString` tell the two kinds by the content
# (the same split: no character above 0xff is 'B'). `s` holds the code points (upstream: `pl_wchar_t`, `len` is `length(s)`).
# MEMORY/THREAD: as `globalString`.
"The string term of the code points `s` (pl-alloc.c `globalWString`)."
function globalWString(::Type{T}, s::Vector{Int})::T where {T}
    b = UInt8[]
    sizehint!(b, length(s))
    for c in s
        utf8_put_char(b, c)
    end
    return mk_gnd(T, String(b))
end

# ORIGINAL: the code points of the string term `w` (the term holds a `String`, `getCharsString` and `getCharsWString` read it
# by the 'B' / 'W' kind of upstream's layout).
"The code points of the string term `w`, in order."
function _string_code_points(w)::Vector{Int}
    cu = codeunits(string_value(w))
    cps = Int[]
    sizehint!(cps, length(cu))
    i = 1
    while i <= length(cu)
        i, chr = utf8_get_char(cu, i)
        push!(cps, chr)
    end
    return cps
end

# PORT: pl-alloc.c getCharsString
# DIVERGES: the bytes are a fresh vector (upstream: a pointer into the global stack, and `*len` is its length: `length` of the result);
# a 'W' string gives `nothing` (upstream's NULL, with `*len` left meaningless). The kind is told by the content: a string with a code
# above 0xff is a 'W' string, any other a 'B' string (see `globalWString`). `w` must be a string term: upstream reads its words
# unchecked, here `string_value` throws `ArgumentError`.
"The Latin-1 bytes of the string term `w`, `nothing` for a wide string (pl-alloc.c `getCharsString`)."
function getCharsString(w::T)::Union{Nothing, Vector{UInt8}} where {T}
    cps = _string_code_points(w)
    b = UInt8[]
    sizehint!(b, length(cps))
    for c in cps
        c > 0xff && return nothing                  # a 'W' string
        push!(b, UInt8(c))
    end
    return b
end

# PORT: pl-alloc.c getCharsWString
# DIVERGES: as `getCharsString`: a fresh vector of code points, `nothing` for a 'B' string (upstream's NULL), `*len` is its `length`.
"The code points of the wide string term `w`, `nothing` for a byte string (pl-alloc.c `getCharsWString`)."
function getCharsWString(w::T)::Union{Nothing, Vector{Int}} where {T}
    cps = _string_code_points(w)
    for c in cps
        c > 0xff && return cps                      # a 'W' string
    end
    return nothing
end

# PORT: pl-alloc.c equalIndirect
# DIVERGES: on terms, not words (`addressIndirect` is the value table's, D1); upstream compares the header word and then the data bytes
# (`memcmp`), which for an indirect is the term type's `gnd_equal`, SWI's identity (`1` and `1.0` differ, a NaN is the canonical NaN):
# the same twin `unify_simple_ptrs` and `compareStandard` use for two value-table words (src/pl-prims.jl:2144).
"Whether the indirect terms `w1` and `w2` are equal: header and data (pl-alloc.c `equalIndirect`)."
(equalIndirect(w1::T, w2::T)::Bool) where {T} = gnd_equal(w1, w2)

# ORIGINAL: `MMAP_THRESHOLD` and `SA_OFFSET` of pl-alloc.c (the `MMAP_STACK` branch, defined for sys/mman.h): the size from which a region
# is mapped, and the bytes the `map_region` header (`size_t size; bool mmapped;` padded to the alignment of `double data[1]`) takes.
const MMAP_THRESHOLD = 32768
const SA_OFFSET = 16

# PORT: pl-alloc.c pgsize
# DIVERGES: there is no `static` cache: every call asks `sysconf` (`Sys.PAGESIZE` is an untyped global: reading it allocates).
# `_SC_PAGESIZE` is 30 in glibc's bits/confname.h and 29 in macOS's Libc include/unistd.h:259.
"The size of a page of memory in bytes (pl-alloc.c `pgsize`)."
pgsize()::Int = Int(ccall(:sysconf, Clong, (Cint,), Cint(Sys.isapple() ? 29 : 30)))   # _SC_PAGESIZE

# PORT: pl-alloc.c roundpgsize
# DIVERGES: sizes are `Int` (upstream `size_t`): a size past 2^63 - pgsize is not supported.
"`sz` rounded up to a whole number of pages (pl-alloc.c `roundpgsize`)."
function roundpgsize(sz::Int)::Int
    r = pgsize()
    return div(sz + r - 1, r) * r
end

# PORT: pl-alloc.c tmp_nalloc
# DIVERGES: the `MMAP_STACK` branch only (the build with sys/mman.h; the other branch returns `req`). `Int` sizes as `roundpgsize`.
"The size `tmp_malloc(req)` would give a block of `req` bytes: `req`, or the whole pages that hold it and its header, less the header (pl-alloc.c `tmp_nalloc`)."
function tmp_nalloc(req::Int)::Int
    req < MMAP_THRESHOLD - SA_OFFSET && return req
    return roundpgsize(req + SA_OFFSET) - SA_OFFSET
end

# PORT: pl-alloc.c tmp_nrealloc
# DIVERGES: there is no `mem`: `mmapped` is its header's `reg->mmapped` (`nothing` for upstream's `mem == NULL`). `MMAP_STACK` branch only, as `tmp_nalloc`.
"The size `tmp_realloc` would give a block (`mmapped` its header's flag, `nothing` for no block) resized to `req` bytes (pl-alloc.c `tmp_nrealloc`)."
function tmp_nrealloc(mmapped::Union{Nothing, Bool}, req::Int)::Int
    if mmapped !== nothing
        !mmapped && req < MMAP_THRESHOLD - SA_OFFSET && return req
        return roundpgsize(req + SA_OFFSET) - SA_OFFSET
    end
    return tmp_nalloc(req)
end

# PORT: pl-alloc.c stack_nalloc
"The size of a stack block of `req` bytes: `tmp_nalloc` (pl-alloc.c `stack_nalloc`)."
stack_nalloc(req::Int)::Int = tmp_nalloc(req)

# PORT: pl-alloc.c stack_nrealloc
# DIVERGES: `mmapped` for `mem`, as `tmp_nrealloc`.
"The size of a stack block resized to `req` bytes: `tmp_nrealloc` (pl-alloc.c `stack_nrealloc`)."
stack_nrealloc(mmapped::Union{Nothing, Bool}, req::Int)::Int = tmp_nrealloc(mmapped, req)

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

# PORT: pl-alloc.c alloc_lazy_zeroed
# DIVERGES (LB15; af9e2e7e pl-alloc.c:1549-1571): the result is a `Vector{UInt8}`, zero-filled, of `size` bytes (upstream: `void *`). There is
# no `mmap` arm and no `PL_malloc_uncollectable` arm, hence no `MMAP_THRESHOLD` test and no `outOfCore()` (Julia raises `OutOfMemoryError`).
"A zero-filled block of `size` bytes for a large table that may stay mostly unused (pl-alloc.c); give it back with `free_lazy_zeroed` and the same size."
function alloc_lazy_zeroed(size::Int)::Vector{UInt8}
    return zeros(UInt8, size)                           # memset(mem, 0, size)
end

# PORT: pl-alloc.c free_lazy_zeroed
# DIVERGES (LB15; af9e2e7e pl-alloc.c:1573-1584): the collector frees the memory; this call empties the block and drops its capacity, so a later
# use of it is a bounds error, as a read of unmapped memory would be a fault upstream. `size` is the argument of upstream's signature: it
# chooses between `munmap` and `PL_free` there, and has no use here.
"Give back the block `mem` that `alloc_lazy_zeroed(size)` made (pl-alloc.c)."
function free_lazy_zeroed(mem::Vector{UInt8}, size::Int)::Nothing
    empty!(mem)                                         # munmap(mem, size) / PL_free(mem)
    sizehint!(mem, 0)
    return nothing
end

# PORT: pl-atom.c idleLocalSweep
# SYNC: 10.1.21
# Called by `thread_idle/2` (below) and `PL_set_engine` (src/pl-thread.jl).
"""
The engine is going to idle (pl-atom.c): only its own sweep releases its local atoms, so it sweeps now if it created any since the last
sweep. Else the resources of their blobs remain claimed for as long as it idles.
"""
function idleLocalSweep(ld::PL_local_data{T})::Nothing where {T}
    if ld.atoms_local.created != 0 && !ld.atoms_local.sweeping
        collectLocalAtoms(ld)
    end
    return nothing
end

# PORT: pl-alloc.c thread_idle as pl_thread_idle2_va
# (PRED_IMPL("thread_idle", 2, thread_idle, PL_FA_TRANSPARENT), pl-alloc.c:1867-1890 at the pin)
# DIVERGES (TH1): the thread parts are unwritten by design: upstream's `MallocExtension_MarkThreadTemporarilyIdle`,
# `_MarkThreadIdle` and `_MarkThreadBusy` tell tcmalloc what this thread does (weak symbols, no Prolog-visible effect).
# As upstream, `long` collects the stacks and the end of the collection trims them (a collection that is blocked or off trims nothing), and a `How` that is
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
        idleLocalSweep(ld)                              # idleLocalSweep()  (af9e2e7e pl-alloc.c:1917)
    elseif sym_key(how) == sym_key(mk_sym(T, :long))
        ld.trim_stack_requested = true                  # LD->trim_stack_requested = true  (af9e2e7e pl-alloc.c:1920)
        garbageCollect(ld, Int(GC_USER); vmi_state_of=get_vmi_state)
        ld.trim_stack_requested = false
        idleLocalSweep(ld)                              # idleLocalSweep()  (af9e2e7e pl-alloc.c:1923)
    end

    rc = callProlog(_query_gd(ld), ld, 0, A1, PL_Q_PASS_EXCEPTION)
    return rc ? FTRUE : FFALSE
end

# ── lingering objects (pl-alloc.c, pl-alloc.h) ──────────────────────────────────────────────────
# An object a running thread may still read (an index array, a clause-list reference, a replaced wrapper clause reference) is not
# freed when it is replaced: it is put on the definition's `lingering` list with the generation it was lingered in, and
# `free_lingering!` frees what no generation in use can see. Since STRUCT-C (D-1335 (a)) the list is `definition.lingering`.

# PORT: pl-alloc.h unalloc as LINGER_VFREE_CLAUSE_LIST_REF
# DIVERGES: TYPE: the numbers stand for the functions upstream stores in a cell (`void (*unalloc)(void *)`): pl-index.c
# `vfree_clause_list_ref` (1), `unalloc_index_array` (2), `unalloc_ci` (3), pl-wrap.c `free_wrapper_cref` (4) and pl-supervisor.c
# `free_codes_ptr` (5); see `linger_list`.
"`linger_list.unalloc`: pl-index.c `vfree_clause_list_ref`."
const LINGER_VFREE_CLAUSE_LIST_REF = 1
"`linger_list.unalloc`: pl-index.c `unalloc_index_array`."
const LINGER_UNALLOC_INDEX_ARRAY = 2
"`linger_list.unalloc`: pl-index.c `unalloc_ci`."
const LINGER_UNALLOC_CI = 3
"`linger_list.unalloc`: pl-wrap.c `free_wrapper_cref`."
const LINGER_FREE_WRAPPER_CREF = 4
"`linger_list.unalloc`: pl-supervisor.c `free_codes_ptr`."
const LINGER_FREE_CODES_PTR = 5

# PORT: pl-alloc.c linger_always
# DIVERGES: the list is `def.lingering` (the one list of this lane: `&def->lingering`), the database an argument (the generation
# and `GD->halt.cleaning`); what the cell holds of `object` is in the DIVERGES of `linger_list` (MEMORY). The `DEBUG(0, ...)`
# assert that `object` is not already on the list is a debug build's. `linger(list, func, obj)` is this function under
# `O_PLMT` (pl-alloc.h:76-79), which the pin's build has.
"Put `object` on `def`'s lingering list under the current generation (pl-alloc.c); it is freed at once during the final data cleanup."
function linger_always!(
    gd::PL_global_data{T}, def::Definition{T}, unalloc::Int, object::O
)::Nothing where {T, O}
    lingered = if object isa supervisor_table{ClauseRef{T}}
        object
    elseif object isa Vector{code}
        supervisor_table(object, ClauseRef{T}[])
    elseif object isa ClauseIndex{T}
        if object.is_list || _is_deep_index(object)
            object                                  # its references give their clauses back
        else
            UInt(object.entries === nothing ? 0 : 1)    # what `unalloc_ci` will count
        end
    elseif object isa ClauseRef{T} && unalloc == LINGER_VFREE_CLAUSE_LIST_REF
        object
    elseif object isa ClauseRef{T} && unalloc == LINGER_FREE_WRAPPER_CREF
        object.clause::Clause{T}                    # what `free_wrapper_cref` will release
    else
        objectid(object)
    end
    if gd.halt_cleaning != CLN_DATA
        c = linger_list{Clause{T}}(nothing, global_generation(gd), lingered, unalloc)
        while true
            o = @atomic def.lingering
            @atomic c.next = o
            (@atomicreplace def.lingering o => c).success && break  # COMPARE_AND_SWAP_PTR(list, o, c)
        end
    elseif lingered isa ClauseIndex{T}                      # (*unalloc)(object)
        unalloc_ci(lingered, gd)
    elseif lingered isa ClauseRef{T}
        vfree_clause_list_ref(lingered, gd)
    else
        _linger_unalloc(gd, nothing, unalloc, lingered)
    end
    return nothing
end

# ORIGINAL (S13BLOBREL3): the call through the cell's function pointer, `(*c->unalloc)(c->object)` (pl-alloc.c:246, :260); see `linger_list`.
"Free the lingering `object` with the function `unalloc` stands for: `free_codes_ptr` for a supervisor's codes, the count of destroyed indexes for a hash index of the predicate, nothing for the others."
function _linger_unalloc(
    gd::Union{Nothing, PL_global_data}, ld::L, unalloc::Int,
    object::Union{UInt, supervisor_table, clause}
)::Nothing where {L}
    if unalloc == LINGER_FREE_CODES_PTR && object isa supervisor_table
        free_codes_ptr(object.codes, gd, ld)
    end
    if unalloc == LINGER_FREE_WRAPPER_CREF && object isa clause && gd !== nothing
        free_wrapper_cref(object, gd, ld)
    end
    if unalloc == LINGER_UNALLOC_CI && object isa UInt && gd !== nothing
        @atomic gd.statistics_indexes_destroyed += object % Int     # unallocClauseIndexTable()
    end
    return nothing
end

# PORT: pl-alloc.c free_lingering
# DIVERGES: the list is `def.lingering` (`&def->lingering`); `gd` and `ld` are what `free_codes_ptr` needs to give atom references back
# (`nothing`: none is); `freeHeap(c)` is the garbage collector's, and the freed cell is emptied (see `linger_list`). `linger_list **p` is `prev`, the cell whose `next` it
# points to, `nothing` for `&def->lingering`.
"Drop from `def`'s lingering list every cell lingered in a generation before `generation` and free its object (pl-alloc.c)."
function free_lingering!(
    def::Definition{T}, generation::gen_t, gd::Union{Nothing, PL_global_data{T}}=nothing,
    ld::Union{Nothing, PL_local_data{T}}=nothing
)::Nothing where {T}
    prev::Union{Nothing, linger_list{Clause{T}}} = nothing
    c = @atomic def.lingering
    while c !== nothing
        if c.generation < generation
            while !_linger_unlink(def, prev, c)     # !COMPARE_AND_SWAP_PTR(p, c, c->next): another thread linked a cell before `c`
                prev = _linger_next(def, prev)::linger_list{Clause{T}}  # p = &(*p)->next
            end
            object = c.object
            c.object = UInt(0)                      # freeHeap(c, sizeof(*c))
            if object isa ClauseIndex{T}                    # (*c->unalloc)(c->object)
                unalloc_ci(object, gd, ld)
            elseif object isa ClauseRef{T}
                vfree_clause_list_ref(object, gd, ld)
            else
                _linger_unalloc(gd, ld, c.unalloc, object)
            end
        else
            prev = _linger_next(def, prev)          # p = &(*p)->next
        end
        c = _linger_next(def, prev)                 # c = *p
    end
    return nothing
end

# ORIGINAL: `*p` and the compare-and-swap of `*p` in `free_lingering!`, where `p` is the head of the list (`prev` is `nothing`) or the `next` of `prev`.
"The cell after `prev` in `def`'s lingering list; the first one for `nothing`."
function _linger_next(
    def::Definition{T}, prev::Union{Nothing, linger_list{Clause{T}}}
)::Union{Nothing, linger_list{Clause{T}}} where {T}
    return prev === nothing ? (@atomic def.lingering) : (@atomic prev.next)
end

"Take `c` out of `def`'s lingering list if it is the cell after `prev`; whether it was."
function _linger_unlink(
    def::Definition{T}, prev::Union{Nothing, linger_list{Clause{T}}},
    c::linger_list{Clause{T}}
)::Bool where {T}
    nxt = @atomic c.next
    if prev === nothing
        return (@atomicreplace def.lingering c => nxt).success
    end
    return (@atomicreplace prev.next c => nxt).success
end

# PORT: pl-alloc.c BeginPredDefs as PL_predicates_from_alloc
# DIVERGES: upstream's table also lists `garbage_collect_heap/0` under `HAVE_BOEHM_GC` (the Boehm collector, a build option
# the kernel has no twin of): left out.
# The same for `GC_linger` (`GC_DEBUG` too) and `heap_gc_warn_proc`, the collector's warning hook. `xmalloc` and `xrealloc` of pl-alloc.c are under
# `O_XMALLOC`, which no build file defines.
"pl-alloc.c's registration table (`BeginPredDefs(alloc)`): `thread_idle/2` and `trim_heap/0`."
const PL_predicates_from_alloc = (
    PL_extension("thread_idle", 2, pl_thread_idle2_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension("trim_heap", 0, pl_trim_heap0_va, PL_FA_VARARGS)
)

# ── ALLOCGAP2: the C heap and the temporary regions of pl-alloc.c (swipl-devel 18168e629eab) ───────────────────────────────
# The kernel's own structures are Julia values; these functions are for a host or a foreign function that hands C code raw
# memory (the same reading as the `PL_malloc` family). At the pin `HAVE_BOEHM_GC`, `ALLOC_DEBUG` and `O_DEBUG` are not defined, so the
# live `allocHeap` family is the `malloc` one (pl-alloc.c:178-215) and the `0xFB` fills are not compiled.

# PORT: pl-alloc.c outOfCore
# DIVERGES: a caller holds no engine: `fatalError` finds it through the calling task (src/pl-init.jl). Where the halt seam returns, `ProcessEnded` leaves the caller, which has no memory to answer.
# The kernel's OWN allocation failures stay `OutOfMemoryError` (the DIVERGES block of `raiseStackOverflow`, audit D-1160 (3)).
"Report that the C heap is exhausted: `fatalError(\"Could not allocate memory: \" OsError())` (pl-alloc.c)."
function outOfCore()::Union{}
    fatalError_noreturn(nothing, string("Could not allocate memory: ", OsError()))
end

# PORT: pl-alloc.c allocHeap
# DIVERGES: `n` is an `Int`; the block is `Libc.malloc`'s (NULL is `C_NULL`).
"`n` bytes of the C heap, or `C_NULL` when there is no memory (pl-alloc.c, the `malloc` version)."
allocHeap(n::Int)::Ptr{Cvoid} = Libc.malloc(n)

# PORT: pl-alloc.c allocHeapOrHalt
# DIVERGES: where the halt seam returns (see `outOfCore`), the answer is the NULL `allocHeap` gave.
"`n` bytes of the C heap; `C_NULL` for `n == 0`; `outOfCore()` when the heap has no memory (pl-alloc.c)."
function allocHeapOrHalt(n::Int)::Ptr{Cvoid}
    if n != 0
        mem = allocHeap(n)
        mem == C_NULL && outOfCore()
        return mem
    end
    return C_NULL
end

# PORT: pl-alloc.c freeHeap
# DIVERGES: `n` is read by upstream only for the `ALLOC_DEBUG` fill, which is not compiled at the pin: unused here.
"Give the block `mem` (of `n` bytes) back to the C heap (pl-alloc.c). `C_NULL` is a no-op, as `free(NULL)`."
function freeHeap(mem::Ptr{Cvoid}, n::Int)::Nothing
    Libc.free(mem)
    return nothing
end

# ORIGINAL: pl-alloc.c `MMAP_THRESHOLD`, `SA_OFFSET` (`offsetof(map_region, data)`: a `size_t`, a `bool`, padded to the `double`) and
# `pgsize()`/`roundpgsize()` (`MMAP_STACK` is defined at the pin: pl-alloc.c:60). Private here: the page-size helpers of the
# size functions (`tmp_nalloc`) are another piece's.
const _TMP_MMAP_THRESHOLD = 32768
const _TMP_SA_OFFSET = 16
const _TMP_PROT_READ_WRITE = Cint(3)
const _TMP_MAP_PRIVATE_ANONYMOUS = Cint(Sys.isapple() ? 0x1002 : 0x22)
"The page size of the OS in bytes (`sysconf(_SC_PAGESIZE)`)."
_tmp_pgsize()::Int = pgsize()
"`sz` rounded up to a whole number of pages (pl-alloc.c `roundpgsize`)."
_tmp_roundpgsize(sz::Int)::Int = cld(sz, _tmp_pgsize()) * _tmp_pgsize()
_tmp_size_ptr(reg::Ptr{Cvoid}) = Ptr{UInt}(reg)
_tmp_mmapped_ptr(reg::Ptr{Cvoid}) = Ptr{UInt8}(reg + 8)

# PORT: pl-alloc.c tmp_malloc_size
# DIVERGES: none (the `MMAP_STACK` version, pl-alloc.c:1343).
"The usable size of the block `mem` that `tmp_malloc` made: its size less the header; 0 for `C_NULL` (pl-alloc.c)."
function tmp_malloc_size(mem::Ptr{Cvoid})::Int
    mem == C_NULL && return 0
    return Int(unsafe_load(_tmp_size_ptr(mem - _TMP_SA_OFFSET))) - _TMP_SA_OFFSET
end

# PORT: pl-alloc.c tmp_malloc
# DIVERGES: `req` is an `Int` (a request past the address space is NULL, as `mmap`'s failure); the `O_DEBUG` fill is not compiled
# at the pin. A block under 32 KiB is `malloc`'s, a larger one an anonymous `mmap` of whole pages.
"`req` bytes of temporary memory, `malloc` below 32 KiB and `mmap` above; `C_NULL` when there is none (pl-alloc.c)."
function tmp_malloc(req::Int)::Ptr{Cvoid}
    req += _TMP_SA_OFFSET
    reg = C_NULL
    mmapped = false
    if req < _TMP_MMAP_THRESHOLD
        reg = Libc.malloc(req)
        mmapped = false
    else
        req = _tmp_roundpgsize(req)
        reg = ccall(
            :mmap, Ptr{Cvoid},
            (Ptr{Cvoid}, Csize_t, Cint, Cint, Cint, Int64),
            C_NULL, req, _TMP_PROT_READ_WRITE, _TMP_MAP_PRIVATE_ANONYMOUS, -1, 0
        )
        reg == Ptr{Cvoid}(typemax(UInt)) && (reg = C_NULL)      # MAP_FAILED
        mmapped = true
    end
    if reg != C_NULL
        unsafe_store!(_tmp_size_ptr(reg), UInt(req))
        unsafe_store!(_tmp_mmapped_ptr(reg), mmapped ? 0x01 : 0x00)
        return reg + _TMP_SA_OFFSET
    end
    return C_NULL
end

# PORT: pl-alloc.c tmp_realloc
# DIVERGES: the same as `tmp_malloc`. The body is upstream's line for line, including that the mmap growth passes the request that
# already holds the header to `tmp_malloc` (which adds it again).
"Resize the block `mem` to `req` bytes (`tmp_malloc` for `C_NULL`), keeping its prefix; `C_NULL` when there is no memory (pl-alloc.c)."
function tmp_realloc(mem::Ptr{Cvoid}, req::Int)::Ptr{Cvoid}
    mem == C_NULL && return tmp_malloc(req)
    reg = mem - _TMP_SA_OFFSET
    req += _TMP_SA_OFFSET
    if unsafe_load(_tmp_mmapped_ptr(reg)) == 0x00
        if req < _TMP_MMAP_THRESHOLD
            nw = Libc.realloc(reg, req)
            if nw != C_NULL
                unsafe_store!(_tmp_size_ptr(nw), UInt(req))
                return nw + _TMP_SA_OFFSET
            end
            return C_NULL
        else                                    # malloc --> mmap
            nw = tmp_malloc(req - _TMP_SA_OFFSET)
            if nw != C_NULL
                copy = Int(unsafe_load(_tmp_size_ptr(reg)))
                copy > req && (copy = req)
                Base.unsafe_copyto!(Ptr{UInt8}(nw), Ptr{UInt8}(mem), copy - _TMP_SA_OFFSET)
                Libc.free(reg)
            end
            return nw
        end
    else
        req = _tmp_roundpgsize(req)
        size = Int(unsafe_load(_tmp_size_ptr(reg)))
        if size != req
            if size > req
                trunk = size - req
                ccall(:munmap, Cint, (Ptr{Cvoid}, Csize_t), reg + req, trunk)
                unsafe_store!(_tmp_size_ptr(reg), UInt(req))
                return reg + _TMP_SA_OFFSET
            else
                ra = tmp_malloc(req)
                if ra != C_NULL
                    Base.unsafe_copyto!(
                        Ptr{UInt8}(ra), Ptr{UInt8}(mem), size - _TMP_SA_OFFSET
                    )
                    tmp_free(mem)
                end
                return ra
            end
        else
            return mem
        end
    end
end

# PORT: pl-alloc.c tmp_free
# DIVERGES: none.
"Give the block `mem` of `tmp_malloc` back: `munmap` for a mapped one, `free` otherwise; `C_NULL` is a no-op (pl-alloc.c)."
function tmp_free(mem::Ptr{Cvoid})::Nothing
    if mem != C_NULL
        reg = mem - _TMP_SA_OFFSET
        if unsafe_load(_tmp_mmapped_ptr(reg)) != 0x00
            ccall(
                :munmap, Cint, (Ptr{Cvoid}, Csize_t), reg, unsafe_load(_tmp_size_ptr(reg))
            )
        else
            Libc.free(reg)
        end
    end
    return nothing
end

# ── CAND1: the stack region functions of pl-alloc.c (swipl-devel 18168e629eab, pl-alloc.c:1549-1586) ────────────────────────
# The counter (one reason for all three DIVERGES lines below): upstream adds to and subtracts from `GD->statistics.stack_space` (`ATOMIC_ADD`/`ATOMIC_SUB`, a `size_t`
# field of the one global). The kernel's stacks are Vectors that `growStacks` resizes (src/pl-gc.jl) and `statistics(stack, X)` sums
# them (src/pl-prims.jl `_size_stack`), so no kernel code reads such a field; the counter is the CALLER's `Threads.Atomic{Int}` (the
# lint of module-level state refuses a global one), the first argument. A host or foreign function that takes stack memory through these three
# keeps its own count: the block itself is `tmp_malloc`'s (above).

# PORT: pl-alloc.c stack_malloc
# DIVERGES: `GD->statistics.stack_space` is the caller's `Threads.Atomic{Int}`, the first argument (see the block above).
"`size` bytes of stack memory (`tmp_malloc`), the block's usable size added to the counter `stack_space`; `C_NULL` when there is none (pl-alloc.c)."
function stack_malloc(stack_space::Threads.Atomic{Int}, size::Int)::Ptr{Cvoid}
    ptr = tmp_malloc(size)
    if ptr != C_NULL
        Threads.atomic_add!(stack_space, tmp_malloc_size(ptr))
    end
    return ptr
end

# PORT: pl-alloc.c stack_realloc
# DIVERGES: `GD->statistics.stack_space` is the caller's `Threads.Atomic{Int}`, the first argument (see the block above).
"Resize the stack block `mem` to `size` bytes (`tmp_realloc`; `tmp_malloc` for `C_NULL`), the counter moving by the difference of the usable sizes (pl-alloc.c)."
function stack_realloc(
    stack_space::Threads.Atomic{Int}, mem::Ptr{Cvoid}, size::Int
)::Ptr{Cvoid}
    osize = tmp_malloc_size(mem)
    if mem != C_NULL
        ptr = tmp_realloc(mem, size)
    else
        ptr = tmp_malloc(size)
    end
    if ptr != C_NULL
        size = tmp_malloc_size(ptr)
        if osize > size
            Threads.atomic_sub!(stack_space, osize - size)
        else
            Threads.atomic_add!(stack_space, size - osize)
        end
    end
    return ptr
end

# PORT: pl-alloc.c stack_free
# DIVERGES: `GD->statistics.stack_space` is the caller's `Threads.Atomic{Int}`, the first argument (see the block above).
"Give the stack block `mem` back (`tmp_free`), its usable size taken off the counter `stack_space`; `C_NULL` takes off 0 (pl-alloc.c)."
function stack_free(stack_space::Threads.Atomic{Int}, mem::Ptr{Cvoid})::Nothing
    size = tmp_malloc_size(mem)
    Threads.atomic_sub!(stack_space, size)
    tmp_free(mem)
    return nothing
end
