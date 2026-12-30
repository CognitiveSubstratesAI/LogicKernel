# UPSTREAM: swipl-devel src/pl-bag.c @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# FINDALL SUPPORT (pl-bag.c): the bag a findall/3 collects its answers in. boot/bags.pl's
# findall/4 opens a bag (`'$new_findall_bag'`), runs the goal and records the template at every
# answer (`'$add_findall_bag'/1`, which fails: the goal is backtracked into), makes the list when
# the goal has no more (`'$collect_findall_bag'/2`) and closes the bag from its cleanup handler
# (`'$destroy_findall_bag'`) — however the goal ends. The bag is IMPLICIT: the innermost one of the
# thread (`LD->bags`), so a findall/3 inside the goal of another opens a bag above it.
#
# Left out (file-level, so no DIVERGES marker): the memory pool (`mem_pool`, `init_mem_pool`, `alloc_mem_pool`, `alloc_record`,
# `clear_mem_pool`: Julia's GC frees the records; they are the `record`s in `bag.answers`). `state->mutex`, which
# synchronises findall/3 with the atom GC's `markAtomsFindall` (at the end of this file), is `ld.bags_mutex`.

# PORT: pl-bag.c FINDALL_MAGIC
"The `magic` of a live bag (pl-bag.c)."
const FINDALL_MAGIC = 0x37ac78fe

# PORT: pl-bag.c new_findall_bag as pl_new_findall_bag0_va
# (PRED_IMPL("$new_findall_bag", 0, new_findall_bag, PL_FA_SIG_ATOMIC))
# DIVERGES: the bag is pushed on the local data's vector (see `findall_bag`, src/pl-incl.jl):
# there is no `findall_state` to allocate first. The push is under `ld.bags_mutex` (upstream: `MEMORY_BARRIER` and a
# pointer store): `push!` may move the vector `markAtomsFindall` walks.
"`'\$new_findall_bag'`: open a bag above the thread's others (pl-bag.c)."
function pl_new_findall_bag0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    bag = findall_bag{T}(FINDALL_MAGIC, false, 0, 0, 0, record{T}[])
    countingMutexLock(ld.bags_mutex)
    try
        push!(ld.bags, bag)                         # LD->bags->bags = bag
    finally
        countingMutexUnlock(ld.bags_mutex)
    end

    return FTRUE
end

# PORT: pl-bag.c current_bag
# DIVERGES: the bag below is the vector's previous element; `nothing` for NULL.
"The innermost bag that is not suspended, or `nothing` (pl-bag.c)."
function current_bag(ld::PL_local_data{T})::Union{Nothing, findall_bag{T}} where {T}
    i = length(ld.bags)                             # bag = LD->bags->bags

    while i > 0 && ld.bags[i].suspended
        @assert i > 1                               # assert(bag->parent)
        i -= 1                                      # bag = bag->parent
    end

    return i > 0 ? ld.bags[i] : nothing
end

# PORT: pl-bag.c add_findall_bag
# DIVERGES: `count` 0 is "no count", as upstream's; `globalStackLimit()` is `stacks_limit`, in words
# (upstream: bytes, divided by the word size). NOT PORTED: `PL_no_memory` (nothing here allocates
# fallibly). The push is under `ld.bags_mutex` (upstream's stack of blocks takes no lock here: it never moves an answer;
# `push!` may move the vector `markAtomsFindall` walks).
"Record the term `term` references in the current bag; unify `count` with the answers so far, or fail (pl-bag.c)."
function add_findall_bag(
    ld::PL_local_data{T}, term::term_t, count::term_t
)::foreign_t where {T}
    bag = current_bag(ld)

    if bag === nothing
        cbag = mk_sym(T, Symbol("findall-bag"))

        return if PL_error(
            ld, "", 0, "continuation in findall/3 generator?", ERR_PERMISSION,
            mk_sym(T, :append), cbag, term
        )
            FTRUE
        else
            FFALSE
        end
    end

    r = compileTermToHeap(ld, term, R_NOLOCK)      # compileTermToHeap_ex(term, alloc_record, bag, R_NOLOCK)
    countingMutexLock(ld.bags_mutex)
    try
        push!(bag.answers, r)                       # pushRecordSegStack(&bag->answers, r)
    finally
        countingMutexUnlock(ld.bags_mutex)
    end
    bag.gsize += r.gsize
    bag.solutions += 1

    if bag.gsize + bag.solutions * 3 > ld.stacks_limit
        return outOfStack!(ld, STACK_OVERFLOW_RAISE, :global) ? FTRUE : FFALSE
    end

    if count != 0
        return if PL_unify_integer(ld, count, bag.solutions + bag.suspended_solutions)
            FTRUE
        else
            FFALSE
        end
    else
        return FFALSE
    end
end

# PORT: pl-bag.c $add_findall_bag as pl_add_findall_bag1_va
# (PRED_IMPL("$add_findall_bag", 1, add_findall_bag, 0))
"`'\$add_findall_bag'(+Term)`: record `Term` in the current bag, and fail (pl-bag.c)."
function pl_add_findall_bag1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1 = PL__t0

    return add_findall_bag(ld, A1, 0)
end

# PORT: pl-bag.c $add_findall_bag as pl_add_findall_bag2_va
# (PRED_IMPL("$add_findall_bag", 2, add_findall_bag, 0))
"`'\$add_findall_bag'(+Term, -Count)`: record `Term`; `Count` is the answers so far (pl-bag.c)."
function pl_add_findall_bag2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1

    return add_findall_bag(ld, A1, A2)
end

# PORT: pl-bag.c collect_findall_bag as pl_collect_findall_bag2_va
# (PRED_IMPL("$collect_findall_bag", 2, collect_findall_bag, 0))
# DIVERGES: an open bag is asserted. The answers are taken
# from the top — the LAST answer is put back first, so its fresh variables are the oldest, as
# upstream's. Every `pop!` is under `ld.bags_mutex` (upstream: `quickPopTopOfSegStack` without it, the lock only when
# a chunk is freed): `pop!` clears the slot `markAtomsFindall` may be reading.
"`'\$collect_findall_bag'(-List, +Tail)`: `List` is the current bag's answers, in order, before `Tail` (pl-bag.c)."
function pl_collect_findall_bag2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    bag = current_bag(ld)
    @assert bag !== nothing "'\$collect_findall_bag'/2: no bag"

    if bag.solutions != 0
        list = PL_copy_term_ref(ld, A2)
        answer = PL_new_term_ref(ld)

        ensureGlobalSpace(
            ld, bag.gsize + bag.solutions * 3, ALLOW_GC, :collect_findall_bag   # G1-GC safe point: collect_findall_bag
        ) || return FFALSE   # ensureGlobalSpace(space)

        while !isempty(bag.answers)                 # (rp=topOfSegStack(&bag->answers))
            r = bag.answers[end]
            copyRecordToGlobal(ld, answer, r, ALLOW_GC)   # G1-GC safe point: copyRecordToGlobal
            (@atomic ld.atoms.gc_active) && markAtomsRecord(ld, r)  # if (GD->atoms.gc_active)
            PL_cons_list(ld, list, answer, list)
            countingMutexLock(ld.bags_mutex)
            try
                pop!(bag.answers)                   # popTopOfSegStack(&bag->answers)
            finally
                countingMutexUnlock(ld.bags_mutex)
            end
        end

        return PL_unify(ld, A1, list) ? FTRUE : FFALSE
    else
        return PL_unify(ld, A1, A2) ? FTRUE : FFALSE
    end
end

# PORT: pl-bag.c destroy_findall_bag as pl_destroy_findall_bag0_va
# (PRED_IMPL("$destroy_findall_bag", 0, destroy_findall_bag, 0))
# DIVERGES: popping the vector is `LD->bags->bags = bag->parent` and `popSegStack_`; the records go
# with the bag (no pool to clear).
"`'\$destroy_findall_bag'`: close the innermost bag (pl-bag.c)."
function pl_destroy_findall_bag0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    @assert !isempty(ld.bags) "'\$destroy_findall_bag'/0: no bag"      # assert(bag)
    bag = ld.bags[end]                              # bag = LD->bags->bags
    @assert bag.magic == FINDALL_MAGIC
    @assert bag.suspended == false

    countingMutexLock(ld.bags_mutex)
    try
        pop!(ld.bags)                               # LD->bags->bags = bag->parent
    finally
        countingMutexUnlock(ld.bags_mutex)
    end

    bag.magic = 0
    empty!(bag.answers)                             # clearSegStack(&bag->answers)

    return FTRUE
end

# PORT: pl-bag.c suspend_findall_bag as pl_suspend_findall_bag0_va
# (PRED_IMPL("$suspend_findall_bag", 0, suspend_findall_bag, PL_FA_NONDETERMINISTIC), pl-bag.c:332-361 at the pin)
# DIVERGES: the foreign state upstream keeps is the bag's ADDRESS (`ForeignRedoPtr(bag)`, `CTX_PTR`); here it is the bag's
# position in `ld.bags` (the vector of bags: a bag below the top stays where it is while the bags above it come and go, and
# the redo or the cut of the call finds it there). `clear_mem_pool(&bag->records)` is left out with the hold of
# `state->mutex` around it (the records are Julia objects, `bag.answers` holds them: `'$collect_findall_bag'/2` has
# emptied it, so nothing the atom GC walks changes here).
"""
`'\$suspend_findall_bag'`: findnsols/4,5's — after a complete chunk is delivered, put the current bag in suspended mode;
on redo re-enable it and fail, to backtrack into the goal; on a cut re-enable it and succeed (pl-bag.c).
"""
function pl_suspend_findall_bag0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ctl = PL_foreign_control(PL__ctx)

    if ctl == FRG_FIRST_CALL
        at = length(ld.bags)                            # the bag's address: its position in ld.bags, found as current_bag does
        while at > 0 && ld.bags[at].suspended
            at -= 1                                     # bag = bag->parent
        end
        @assert at > 0 "'\$suspend_findall_bag'/0: no bag"
        bag = ld.bags[at]
        bag.suspended_solutions += bag.solutions
        bag.solutions = 0
        bag.gsize = 0
        bag.suspended = true

        return PL_retry_address(at)                     # ForeignRedoPtr(bag)
    elseif ctl == FRG_REDO
        at = PL_foreign_context_address(PL__ctx)        # bag = CTX_PTR
        bag = ld.bags[at]
        bag.suspended = false

        return FFALSE
    elseif ctl == FRG_CUTTED
        at = PL_foreign_context_address(PL__ctx)        # bag = CTX_PTR
        bag = ld.bags[at]
        bag.suspended = false

        return FTRUE
    end

    @assert false                                       # assert(0)
    return FFALSE
end

# PORT: pl-bag.c cleanup_bags
# DIVERGES: the thread's bags are the vector `ld.bags`, which always exists: dropping the state (`ld->bags = NULL`, its bag
# stack and its mutex) is emptying the vector. Its caller is `freePrologLocalData!` (src/pl-setup.jl).
"Drop all of the thread `ld`'s findall bags (pl-bag.c)."
function cleanup_bags(ld::PL_local_data)::Nothing
    empty!(ld.bags)                                 # ld->bags = NULL; clearSegStack(&state->bag_stack)

    return nothing
end

# PORT: pl-bag.c BeginPredDefs as PL_predicates_from_bag
# DIVERGES: none: upstream's six entries, in its order.
"pl-bag.c's registration table (`BeginPredDefs(bag)`)."
const PL_predicates_from_bag = (
    PL_extension("\$new_findall_bag", 0, pl_new_findall_bag0_va, PL_FA_VARARGS),
    PL_extension("\$add_findall_bag", 1, pl_add_findall_bag1_va, PL_FA_VARARGS),
    PL_extension("\$add_findall_bag", 2, pl_add_findall_bag2_va, PL_FA_VARARGS),
    PL_extension("\$collect_findall_bag", 2, pl_collect_findall_bag2_va, PL_FA_VARARGS),
    PL_extension("\$destroy_findall_bag", 0, pl_destroy_findall_bag0_va, PL_FA_VARARGS),
    PL_extension(
        "\$suspend_findall_bag",
        0,
        pl_suspend_findall_bag0_va,
        PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    )
)

# ── THE MEMORY POOL AND THE ATOM-GC MARKING (BAGGAP1; pl-bag.c at 18168e62) ─────────────────────────────────────────────
# Upstream allocates a bag's answer records from a `mem_pool`: chunks that are discarded together (`clear_mem_pool`), the first
# one inside the pool itself. The kernel keeps a bag's answers as `record`s (Julia objects) in `bag.answers`, so findall/3 does not
# call these: they are the pool itself, written with the same chunk arithmetic, for a caller that owns a `mem_pool` (C statics
# and the `findall_bag` field `records` become caller-owned state; adding the pool to every bag would allocate its 2 KB first
# chunk at every findall/3). The atom GC's marking (`markAtomsFindall`, `markAtomsAnswers`) is walked as upstream walks it.

# PORT: pl-bag.c FIRST_CHUNK_SIZE
"The size of the first chunk of a pool, inside the pool (pl-bag.c `FIRST_CHUNK_SIZE`)."
const FIRST_CHUNK_SIZE = 256 * sizeof(Ptr{Cvoid})

# ORIGINAL: `sizeof(mem_chunk)` (three words: `prev`, `size`, `used`) as pl-bag.c's `alloc_mem_pool` writes it.
const _MEM_CHUNK_HEADER = 3 * sizeof(Ptr{Cvoid})

# PORT: pl-bag.c mem_chunk
# DIVERGES: the bytes after the header (`chunk+1` upstream) are the vector `data`, `size` of them.
"One chunk of a memory pool (pl-bag.c `mem_chunk`): the chunk before it, the bytes it holds and the bytes used."
mutable struct mem_chunk
    prev::Union{Nothing, mem_chunk}
    size::Int                           # bytes of `data` (the header is not counted)
    used::Int                           # bytes handed out
    data::Vector{UInt8}                 # the bytes after the header
end

# PORT: pl-bag.c mem_pool
# DIVERGES: `first_data` is the `data` of `first`; `mem_pool()` is the malloc'ed struct: `init_mem_pool` makes it usable.
"A memory pool (pl-bag.c `mem_pool`): chunks to be discarded together; the first chunk is part of the pool."
mutable struct mem_pool
    chunks::mem_chunk                   # the newest chunk
    chunk_count::Int
    first::mem_chunk                    # the chunk inside the pool
end

# ORIGINAL: the struct upstream's `mem_pool()` stands for; `first_data` is a field of the struct there.
"A pool with its first chunk's bytes in place and nothing initialised yet: call `init_mem_pool` (pl-bag.c `mem_pool`)."
function mem_pool()::mem_pool
    first = mem_chunk(nothing, 0, 0, Vector{UInt8}(undef, FIRST_CHUNK_SIZE))

    return mem_pool(first, 0, first)
end

# ORIGINAL: a pointer into a chunk's bytes: the Julia form of upstream's `void *` result of `alloc_mem_pool`.
"Where `alloc_mem_pool` put a block: the chunk and the 0-based byte offset in its `data`."
struct mem_ptr
    chunk::mem_chunk
    offset::Int
end

# PORT: pl-bag.c ROUNDUP as _pool_roundup
"`n` rounded up to a multiple of the power of two `m` (pl-bag.c `ROUNDUP`)."
_pool_roundup(n::Int, m::Int)::Int = (n + (m - 1)) & ~(m - 1)

# ORIGINAL: pl-alloc.c `tmp_nalloc` as it is at the pin with `MMAP_STACK` (defined at pl-alloc.c:60): below `MMAP_THRESHOLD`
# (32768) less the header `SA_OFFSET` (16) the request itself, above it the request with the header rounded up to a whole
# number of pages, less the header. Private to the pool: the size functions of pl-alloc.c are another piece's.
"The usable size `tmp_nalloc(req)` gives a request of `req` bytes (pl-alloc.c)."
function _pool_tmp_nalloc(req::Int)::Int
    req < 32768 - 16 && return req
    pg = pgsize()

    return cld(req + 16, pg) * pg - 16
end

# PORT: pl-bag.c init_mem_pool
"Make `mp` an empty pool whose only chunk is its first (pl-bag.c)."
function init_mem_pool(mp::mem_pool)::Nothing
    mp.chunks = mp.first
    mp.chunk_count = 1
    mp.first.size = FIRST_CHUNK_SIZE
    mp.first.used = 0

    return nothing
end

# PORT: pl-bag.c alloc_mem_pool
# DIVERGES: the result is a `mem_ptr` (the chunk and the offset), `nothing` for NULL; `tmp_malloc` has no refusal here (Julia
# raises `OutOfMemoryError`), so `nothing` is never the result. `4000*(1<<chunk_count)` is not reduced for a count of 63 or more.
"A block of `bytes` bytes from `mp`: in the newest chunk if it fits, else in a new chunk twice the size of the last (pl-bag.c)."
function alloc_mem_pool(mp::mem_pool, bytes::Int)::Union{Nothing, mem_ptr}
    if mp.chunks.used + bytes <= mp.chunks.size
        ptr = mem_ptr(mp.chunks, mp.chunks.used)    # &((char *)(mp->chunks+1))[mp->chunks->used]
        mp.chunks.used += _pool_roundup(bytes, sizeof(Ptr{Cvoid}))
    else
        chunksize = _pool_tmp_nalloc(4000 * (1 << mp.chunk_count) + _MEM_CHUNK_HEADER)
        mp.chunk_count += 1                         # (size_t)1<<mp->chunk_count++

        if bytes > chunksize - _MEM_CHUNK_HEADER
            chunksize = _pool_tmp_nalloc(bytes + _MEM_CHUNK_HEADER)
        end

        csize = chunksize - _MEM_CHUNK_HEADER       # c->size = chunksize-sizeof(mem_chunk)
        c = mem_chunk(
            mp.chunks, csize, _pool_roundup(bytes, sizeof(Ptr{Cvoid})),
            Vector{UInt8}(undef, csize)
        )
        mp.chunks = c
        ptr = mem_ptr(c, 0)                         # (char *)(mp->chunks+1)
    end

    return ptr
end

# PORT: pl-bag.c clear_mem_pool
# DIVERGES: `tmp_free(c)` is dropping the chunk's bytes (`data` becomes empty: Julia's GC frees them).
"Discard every chunk but the first and empty the first (pl-bag.c)."
function clear_mem_pool(mp::mem_pool)::Nothing
    c = mp.chunks

    while c !== mp.first
        p = c.prev::mem_chunk
        c.data = UInt8[]                            # tmp_free(c)
        c = p
    end

    mp.chunk_count = 1
    mp.chunks = mp.first
    mp.first.used = 0

    return nothing
end

# PORT: pl-bag.c alloc_record
# DIVERGES: `ctx` is the pool itself (upstream: the `findall_bag`, whose `records` is the pool; the kernel's bag has no pool field).
"The allocator `compileTermToHeap_ex` is handed for a bag's answers: `bytes` bytes of the pool `ctx` (pl-bag.c)."
function alloc_record(ctx::mem_pool, bytes::Int)::Union{Nothing, mem_ptr}
    return alloc_mem_pool(ctx, bytes)
end

# PORT: pl-bag.c markAtomsAnswers
# DIVERGES: `data` is the record (upstream: a pointer to the `Record` cell of the chunked stack); the local data is an argument.
"Mark the atoms of the answer record `r` for the atom GC (pl-bag.c)."
function markAtomsAnswers(
    ld::PL_local_data{T}, r::record{T}, mark::F=a -> markAtom(ld.atoms, a),
    functors::Bool=false
)::Nothing where {T, F}
    markAtomsRecord(ld, r, mark, functors)              # SYNC: 10.1.21
    return nothing
end

# PORT: pl-bag.c markAtomsFindall
# `markLocalAtomsAnswers` (11.1.0: `markAtomsAnswers` with `markLocalAtom`) is `markAtomsAnswers` above with another `mark`.
# DIVERGES: `state->mutex` is `ld.bags_mutex`; the bags are `ld.bags` (the
# vector always exists: an empty one is upstream's NULL `ld->bags`, and it is locked too), walked from the innermost (`state->bags`) to the outermost
# (`parent`), each bag's answers last to first (`scanSegStack`), the suspended ones included.
"Mark the atoms of every answer of every bag of the thread `ld` for the atom GC (pl-bag.c): their records are `R_NOLOCK`, this mark is all that holds their atoms."
function markAtomsFindall(
    ld::PL_local_data, mark::F=a -> markAtom(ld.atoms, a), functors::Bool=false
)::Nothing where {F}
    countingMutexLock(ld.bags_mutex)                # simpleMutexLock(&state->mutex)
    try
        i = length(ld.bags)

        while i >= 1                                    # for( ; bag; bag = bag->parent )
            bag = ld.bags[i]
            j = length(bag.answers)

            while j >= 1                                # scanSegStack(&bag->answers, markAtomsAnswers)
                markAtomsAnswers(ld, bag.answers[j], mark, functors)
                j -= 1
            end

            i -= 1
        end
    finally
        countingMutexUnlock(ld.bags_mutex)          # simpleMutexUnlock(&state->mutex)
    end

    return nothing
end
