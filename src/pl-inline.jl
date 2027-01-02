# UPSTREAM: swipl-devel src/pl-inline.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-incl.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-data.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-gvar.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-wam.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-vmi.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  2008-2024, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): structure only, d755bdc4 — pl-inline.h, pl-data.h, pl-gvar.c: cell-tag access behind pl-data.h macros, no change of value, order, error or side effect. Also re-cited: pl-incl.h: access-only (d755bdc4) ported; ATOM_RESERVE_BATCH is pl-incl.jl:460 (commit 5); the PLFLAG_EPILOG comma is no value.
# SWI-Prolog's inline helpers the clause store uses: the bit scan behind bucket counts, the
# cleaning of hashed index keys, clause visibility in a generation, and the database generation —
# and the binding primitives the unifier (src/pl-prims.jl) is built on: the trail's entries, `Mark`
# and `Undo` (pl-incl.h macros) and `deRef` (a pl-data.h macro). They take the local data
# explicitly, so they are defined here, after it (src/pl-global.jl), rather than in pl-incl.jl.
# Where upstream asks "inside a transaction on a P_TRANSACT predicate?", the forms with `tr` or `ld` answer it (`ld.transaction`).

# No code, for the work is Julia's or the compiler's:
#   - pl-inline.h `COMPARE_AND_SWAP_PTR`, `COMPARE_AND_SWAP_INT64`, `COMPARE_AND_SWAP_INT`, `COMPARE_AND_SWAP_SIZE`, `COMPARE_AND_SWAP_WORD`: the one
#     atomic operation in a C type each. A field that needs it is `@atomic` (`@atomicreplace`), and a writer that holds a lock stores;
#   - `__builtin_popcount`, `__builtin_saddll_overflow`, `__atomic_load_n` (`_MSC_VER`: a compiler without these builtins): `count_ones`,
#     `Base.Checked.add_with_overflow` and `@atomic :acquire`; `POPCOUNT64` and `LSB64` are `count_ones` and `trailing_zeros`;
#   - `struct bit_vector` with `sizeof_bitvector`, `init_bitvector`, `new_bitvector`, `free_bitvector`, `clear_bitvector`, `setall_bitvector`,
#     `set_bit`, `clear_bit`, `true_bit` and `popcount_bitvector`: a `BitVector`, a `Vector{Bool}` or a set of indices where it is used;
#   - pl-incl.h `copyWordsScalarUp`, `copyWordsScalarDown` and `clearWordsScalar`: loops over a few words that the C compiler must not turn into a
#     call of memmove() or memset(). The cells are written by the loops of the instructions (src/pl-wam.jl).

# PORT: pl-inline.h MSB
"Index of the most significant set bit: `MSB(1) == 0`, `MSB(2) == 1` (pl-inline.h)."
MSB(i::Integer)::Int = 63 - leading_zeros(UInt64(i))

# ORIGINAL: the address of a field of a Julia object, for the `ATOMIC_*` helpers below (upstream writes `&(s)->flags`). The offset is
# computed when the method is compiled for the type `S`, so the generated body is one addition of a literal; a field that is not
# stored inline as an integer is refused there. The caller keeps `obj` alive (`GC.@preserve`) while it uses the pointer.
"The address of the integer field `f` of the mutable object `obj`."
@generated function _field_ptr(obj::S, ::Val{f}) where {S, f}
    F = fieldtype(S, f)
    ismutabletype(S) && isbitstype(F) && F <: Integer ||
        return :(error(
            "_field_ptr: the field is not an integer stored in a mutable object"
        ))
    offset = Int(fieldoffset(S, Base.fieldindex(S, f)))
    return :(Ptr{$F}(pointer_from_objref(obj)) + $offset)
end

# The atomic read-modify-writes of a plain field (S13GCT4). As upstream, only the WRITE is atomic: a reader (`ison`, `m.code_size`)
# loads the field as any other, so the fields are not declared `@atomic`.
# DIVERGES (representation only): the operand `ptr` is the object and the field's name, `Val(:flags)`.

# PORT: pl-inline.h ATOMIC_ADD
"Add `v` to the field `f` of `obj` atomically; the new value (pl-inline.h)."
@inline function ATOMIC_ADD(obj, f::Val, v::Integer)
    GC.@preserve obj begin
        p = _field_ptr(obj, f)
        r = Base.unsafe_modify!(p, +, v % eltype(p), :sequentially_consistent)
    end
    return r.second
end

# PORT: pl-inline.h ATOMIC_SUB
"Subtract `v` from the field `f` of `obj` atomically; the new value (pl-inline.h)."
@inline function ATOMIC_SUB(obj, f::Val, v::Integer)
    GC.@preserve obj begin
        p = _field_ptr(obj, f)
        r = Base.unsafe_modify!(p, -, v % eltype(p), :sequentially_consistent)
    end
    return r.second
end

# PORT: pl-inline.h ATOMIC_OR
"Set the bits `v` in the field `f` of `obj` atomically; the old value (pl-inline.h)."
@inline function ATOMIC_OR(obj, f::Val, v::Integer)
    GC.@preserve obj begin
        p = _field_ptr(obj, f)
        r = Base.unsafe_modify!(p, |, v % eltype(p), :sequentially_consistent)
    end
    return r.first
end

# PORT: pl-inline.h ATOMIC_AND
"Keep only the bits `v` in the field `f` of `obj` atomically; the old value (pl-inline.h)."
@inline function ATOMIC_AND(obj, f::Val, v::Integer)
    GC.@preserve obj begin
        p = _field_ptr(obj, f)
        r = Base.unsafe_modify!(p, &, v % eltype(p), :sequentially_consistent)
    end
    return r.first
end

# PORT: pl-inline.h COMPARE_AND_SWAP_UINT
"Store `to` in the field `f` of `obj` if it still holds `from`; whether it did (pl-inline.h)."
@inline function COMPARE_AND_SWAP_UINT(obj, f::Val, from::UInt32, to::UInt32)::Bool
    GC.@preserve obj begin
        r = Base.unsafe_replace!(
            _field_ptr(obj, f), from, to, :sequentially_consistent, :sequentially_consistent
        )
    end
    return r.success
end

# PORT: pl-inline.h COMPARE_AND_SWAP_UINT64
"Store `to` in the field `f` of `obj` if it still holds `from`; whether it did (pl-inline.h)."
@inline function COMPARE_AND_SWAP_UINT64(obj, f::Val, from::UInt64, to::UInt64)::Bool
    GC.@preserve obj begin
        r = Base.unsafe_replace!(
            _field_ptr(obj, f), from, to, :sequentially_consistent, :sequentially_consistent
        )
    end
    return r.success
end

# PORT: pl-inline.h COMPARE_AND_SWAP_ATOM
# DIVERGES (representation only): an atom word is a `UInt64` here on every platform, so this is `COMPARE_AND_SWAP_UINT64`.
"Store the atom word `to` in the field `f` of `obj` if it still holds `from`; whether it did (pl-inline.h)."
@inline COMPARE_AND_SWAP_ATOM(obj, f::Val, from::word, to::word)::Bool =
    COMPARE_AND_SWAP_UINT64(obj, f, from, to)

# PORT: pl-inline.h LOAD_SEQ_CST
# DIVERGES (representation only): `var` is the integer field `f` of `obj`, a plain field (see above). A field declared `@atomic` is read by
# `@atomic obj.f`, which is this load.
"The value of the field `f` of `obj`, by a sequentially consistent load: no later read moves before it (pl-inline.h)."
@inline function LOAD_SEQ_CST(obj, f::Val)
    GC.@preserve obj begin
        v = unsafe_load(_field_ptr(obj, f), :sequentially_consistent)
    end
    return v
end

# PORT: pl-inline.h MEMORY_ACQUIRE
"No read or write after this call moves before a read that precedes it (pl-inline.h: `__atomic_thread_fence(__ATOMIC_ACQUIRE)`)."
@inline MEMORY_ACQUIRE()::Nothing = Core.Intrinsics.atomic_fence(:acquire)

# PORT: pl-inline.h MEMORY_RELEASE
"No read or write before this call moves after a write that follows it (pl-inline.h: `__atomic_thread_fence(__ATOMIC_RELEASE)`)."
@inline MEMORY_RELEASE()::Nothing = Core.Intrinsics.atomic_fence(:release)

# PORT: pl-inline.h STORE_RELEASE
# SYNC: 11.1.0 128d85acd
# DIVERGES (representation only): `lv` is the field `f` of `obj`, a plain field, so this is upstream's second form (the fence, then the
# store), the one it uses where the compiler has no `__atomic_store_n`.
"Store `v` in the field `f` of `obj` after all earlier stores are visible: for publishing a structure to threads that read it unlocked (pl-inline.h)."
@inline function STORE_RELEASE(obj, ::Val{f}, v)::Nothing where {f}
    MEMORY_RELEASE()
    setfield!(obj, f, v)
    return nothing
end

# PORT: pl-inline.h consPtr
# DIVERGES: `p` is a 1-based POSITION in the stack the storage bits of `ts` name (`STG_GLOBAL` the
# global stack, `STG_LOCAL` the local stack), where upstream's is an address (`ptr2word`).
"The word pointing at position `p` with tag and storage `ts` (pl-inline.h)."
consPtr(p::Int, ts::word)::word = (UInt64(p) << LMASK_BITS) | ts
# PORT: pl-inline.h valPtr
# DIVERGES: the POSITION `w` points at (see `consPtr`), in the stack its storage bits name.
"The position word `w` points at (pl-inline.h)."
valPtr(w::word)::Int = Int(w >> LMASK_BITS)
# PORT: pl-data.h makeRefG
"A reference to position `p` of the global stack (pl-data.h)."
makeRefG(p::Int)::word = consPtr(p, TAG_REFERENCE | STG_GLOBAL)
# PORT: pl-data.h makeRefLok
"A reference to position `p` of the local stack (pl-data.h)."
makeRefLok(p::Int)::word = consPtr(p, TAG_REFERENCE | STG_LOCAL)
# PORT: pl-data.h unRef
"The position a reference word points at (pl-data.h)."
unRef(w::word)::Int = valPtr(w)

# PORT: pl-inline.h fetchAtomArray
# DIVERGES: the table is an argument (`GD->atoms`); block `idx` is `blocks[idx + 1]`, indexed from 1
# (upstream offsets each block's pointer so `blocks[idx][index]` is direct).
"The atom at `index` in the table `atoms` (pl-inline.h)."
function fetchAtomArray(atoms::atoms_t, index::Int)::atom
    idx = MSB(index)
    return ((@atomic atoms.array.blocks[idx + 1])::Vector{atom})[index - (1 << idx) + 1]
end

# PORT: pl-inline.h fetchFunctorArray
# DIVERGES: the table is an argument (`GD->functors`); block `idx` is `array[idx + 1]`, from 1.
"The functor definition at `index` in the table `functors` (pl-inline.h)."
function fetchFunctorArray(functors::functors_t, index::Int)::functorDef
    idx = MSB(index)
    b = functors.array[idx + 1]::Vector{Union{Nothing, functorDef}}
    return b[index - (1 << idx) + 1]::functorDef
end

# PORT: pl-inline.h clean_index_key
"A hashed key that is never 0 and never reads as a functor (pl-inline.h)."
function clean_index_key(key::word)::word
    key = nonFunctorKey(key)
    if key == 0
        key = word(1)
    end
    return key
end

# PORT: pl-inline.h visibleClause
# (swipl-devel cbf4e189, src/pl-inline.h:655-680; TX1c: the pin 18168e629eab, src/pl-inline.h:655-680 with the transaction test)
# DIVERGES: upstream reads `LD->reload.generation` and `LD->transaction`; this core takes the value as `rgen` and the transaction state as
# `tr`, and the form with `ld` below passes `ld.reload_generation` and `ld.transaction` (R2 LB6a, QUESTION 1 option B: a
# search holds both in its `index_context`). The form without `tr` (and so without a transaction) is for the callers that have no local data
# (the first-clause search of pl-proc.jl, pl-supervisor.jl, pl-wrap.jl): inside a transaction they see the global generations only.
# `rgen` is GEN_INVALID (0) outside a reload, and then the two tests are skipped: the kernel's generations start at 0, where upstream's start at 1, so a clause of generation 0 must not match.
# DIVERGES (representation): upstream's `LD->reload.pending` is `tr.reload_pending`: it holds clauses only inside a transaction.
# SYNC: 11.1.4 ba6496011 (the `rgen != GEN_INVALID` guard is upstream's too from here on)
"True when clause `cl` is visible in generation `gen`, with `rgen` the generation being reloaded and `tr` the transaction state (pl-inline.h)."
function visibleClause(
    cl::Clause{T}, gen::gen_t, rgen::gen_t, tr::Union{Nothing, ld_transaction{T}}
)::Bool where {T}
    c = cl.generation_created
    MEMORY_ACQUIRE()
    e = cl.generation_erased
    if rgen != GEN_INVALID
        if e == rgen
            return false
        end
        if c == rgen
            return true
        end
        # A transactional reconsult must not change the shared generations of clauses it may yet keep (startReconsultFile).
        # SYNC: 11.1.4 ba6496011
        if tr !== nothing
            pending = tr.reload_pending
            pending !== nothing && haskey(pending, cl) && return false
        end
    end
    if c <= gen && e > gen
        return true
    end
    if tr !== nothing && tr.gen_base != 0 && gen >= tr.gen_base &&
        (cl.predicate.flags & P_TRANSACT) != 0
        return transaction_visible_clause(tr, cl, gen)
    end
    return false
end

"`visibleClause` outside a transaction: no local data to read it from (pl-inline.h)."
function visibleClause(cl::Clause{T}, gen::gen_t, rgen::gen_t)::Bool where {T}
    return visibleClause(cl, gen, rgen, nothing)
end

"`visibleClause` for the local data `ld`: `rgen` is `ld.reload_generation` (pl-inline.h `LD->reload.generation`), `tr` is `ld.transaction`."
function visibleClause(ld, cl::Clause{T}, gen::gen_t)::Bool where {T}
    return visibleClause(
        cl, gen, ld.reload_generation::gen_t,
        ld.transaction::ld_transaction{T}
    )
end

# ORIGINAL (S13DIVQLF3): `LD->reload.generation` where upstream's `GET_LD` finds the local data and the kernel's caller has the database only.
"The generation the calling thread reloads a file of the database `gd` at; `GEN_INVALID` outside a reload, and for a task attached to no engine."
function _reload_generation(gd::PL_global_data{T})::gen_t where {T}
    ld = _database_ld(gd)
    return ld === nothing ? GEN_INVALID : ld.reload_generation
end

# PORT: pl-inline.h visibleClauseCNT
# DIVERGES: the form without the local data (a caller that has the database only) keeps no count; the form with `ld` counts the miss in
# `ld.clauses_erased_skipped`, as upstream's `LD->clauses.erased_skipped++` (S99-CGC); a clause search counts in its context (src/pl-index.jl).
"`visibleClauseCNT` outside a transaction, without a count (pl-inline.h)."
function visibleClauseCNT(cl::Clause{T}, gen::gen_t, rgen::gen_t)::Bool where {T}
    return visibleClause(cl, gen, rgen, nothing)
end

"`visibleClauseCNT` for the local data `ld`: a clause that is not visible is counted in `ld.clauses_erased_skipped` (pl-inline.h)."
function visibleClauseCNT(ld, cl::Clause{T}, gen::gen_t)::Bool where {T}
    visibleClause(ld, cl, gen) && return true
    ld.clauses_erased_skipped += 1                  # LD->clauses.erased_skipped++
    return false
end

# PORT: pl-inline.h global_generation
# (pl-inline.h:692-695 at the pin: a read of the `volatile` field; here an acquire load, a plain load on x86-64)
"The generation of the database (pl-inline.h)."
global_generation(gd::PL_global_data)::gen_t = @atomic :acquire gd._generation

# PORT: pl-inline.h current_generation
# DIVERGES: two forms. With `ld` upstream's (pl-inline.h:690-697): the transaction's generation for a predicate with P_TRANSACT while a
# transaction runs (`def` is never NULL here); without `ld` (no thread state to read: pl-thread.jl, the tests' builders) the global generation.
"The generation a call of `def` runs in (pl-inline.h)."
current_generation(gd::PL_global_data{T}, def::Definition{T}) where {T} =
    global_generation(gd)
function current_generation(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::gen_t where {T}
    tr = ld.transaction
    if tr.generation != 0 && (def.flags & P_TRANSACT) != 0
        return tr.generation
    end
    return global_generation(gd)
end

# PORT: pl-inline.h next_generation
# DIVERGES: two forms. Without `ld` the next global generation, under `L_GENERATION` (pl-inline.h:717-719). With `ld` upstream's
# (pl-inline.h:706-722): inside a transaction, for a predicate with P_TRANSACT, the transaction's next generation, 0 when its space
# (`gen_max`) is used up. Upstream's database starts at generation 1 (`setupProlog` calls it), the kernel's at 0
# (`gen_t(0)`, src/pl-global.jl): not observable from Prolog. (The assert and retract paths increment
# the generation inline, as upstream's do.)
"Advance the database generation; the new generation (pl-inline.h)."
function next_generation!(gd::PL_global_data{T}, def::Definition{T})::gen_t where {T}
    PL_LOCK(gd, L_GENERATION)
    gen = (@atomic :monotonic gd._generation) + gen_t(1)        # gen = ++GD->_generation (read and store under the lock)
    @atomic :release gd._generation = gen
    PL_UNLOCK(gd, L_GENERATION)
    return gen
end
function next_generation!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::gen_t where {T}
    tr = ld.transaction
    if tr.generation != 0 && (def.flags & P_TRANSACT) != 0
        if tr.generation < tr.gen_max
            tr.generation += 1
            return tr.generation
        end
        return gen_t(0)
    end
    return next_generation!(gd, def)
end

# PORT: pl-inline.h max_generation
# DIVERGES: two forms. Without `ld` always `GEN_MAX`; with `ld` upstream's (pl-inline.h:732-738): the transaction's `gen_max` for a
# predicate with P_TRANSACT while a transaction runs.
"The erased generation of a live clause of `def` (pl-inline.h)."
max_generation(def::definition)::gen_t = GEN_MAX
function max_generation(ld::PL_local_data{T}, def::Definition{T})::gen_t where {T}
    tr = ld.transaction
    if tr.generation != 0 && (def.flags & P_TRANSACT) != 0
        return tr.gen_max
    end
    return GEN_MAX
end

# PORT: pl-inline.h setGenerationFrame
# DIVERGES: two forms. On a frame (`fr`, an index), upstream's: the frame's `generation` becomes the
# current global generation. Without one — `retract/1`, which has no frame of its own as a
# foreign predicate — the generation is returned for the caller to run in. No transactions, so never
# the transaction's generation (`P_TRANSACT`, inl:749-752). TX1c: the form with `ld` and `def` (retract/1) and the form on a frame
# read the transaction's generation as upstream's (pl-inline.h:746-760); the form with `gd` and `def` alone is the global one.
"The generation a frame of `def` is (re)set to: the current global generation (pl-inline.h)."
function setGenerationFrame(gd::PL_global_data{T}, def::Definition{T})::gen_t where {T}
    gen = global_generation(gd)
    while gen != global_generation(gd)              # do … while(): there is no frame to store it in
        gen = global_generation(gd)
    end
    return gen
end
function setGenerationFrame(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::gen_t where {T}
    tr = ld.transaction
    if tr.generation != 0 && (def.flags & P_TRANSACT) != 0
        return tr.generation
    end
    return setGenerationFrame(gd, def)
end
function setGenerationFrame(
    gd::PL_global_data{T}, ld::PL_local_data{T}, fr::Int
)::Nothing where {T}
    f = ld.frames[fr]
    tr = ld.transaction
    pred = f.predicate
    if tr.generation != 0 && pred !== nothing && (pred.flags & P_TRANSACT) != 0
        f.generation = tr.generation                # setGenerationFrameVal(fr, LD->transaction.generation)
        return nothing
    end
    while true                                      # do … while(): stored BEFORE the re-check, so that a clause GC
        gen = global_generation(gd)                 # that did not see the frame started at `gen` or before it
        f.generation = gen                          # setGenerationFrameVal(fr, gen)
        gen == global_generation(gd) && break
    end
    return nothing
end

# PORT: pl-inline.h QueryFromQid
# DIVERGES: a query handle is the query frame's POSITION (decision 1); the record is found on the
# chain of open queries from `LD->query` (since V3), where upstream computes its address from
# the handle's offset. A handle that names no open query gives 0 — upstream's would point at a
# closed (`QID_CMAGIC`) or reused frame.
"The open query frame (an index) whose handle is `qid`, or 0 (pl-inline.h)."
function QueryFromQid(ld::PL_local_data{T}, qid::Int)::Int where {T}
    qf = ld.query
    while qf != 0
        q = ld.queries[qf]
        q.base == qid && return qf
        qf = q.parent
    end
    return 0
end

# PORT: pl-incl.h QidFromQuery
"The handle of query frame `qf` (pl-incl.h): its position."
QidFromQuery(ld::PL_local_data{T}, qf::Int) where {T} = ld.queries[qf].base

# PORT: pl-incl.h pushArgumentStack
# DIVERGES: an entry is an `argstack_entry` (src/pl-incl.jl). Growth is `f_pushArgumentStack`'s.
"Push `e` on the argument stack (pl-incl.h)."
function pushArgumentStack(ld::PL_local_data{T}, e::argstack_entry{T})::Nothing where {T}
    if ld.aTop < length(ld.astack)                  # aTop+1 < aMax
        ld.aTop += 1
        ld.astack[ld.aTop] = e                      # *aTop++ = (p)
    else
        f_pushArgumentStack(ld, e)
    end
    return nothing
end

# ORIGINAL: a value table's box (L1b stage C2) holds the word of its own entry, whose box is here —
# so a position a box occupies holds no variable (a cell's word names an entry boxed elsewhere, or
# is 0).
"Whether position `p` of the global stack is a value-table box."
@inline function _is_box(ld::PL_local_data, p::Int)::Bool
    w = ld.gstack[p]
    tagex(w) == (TAG_COMPOUND | STG_RESERVED) || return false
    i = valPtr(w)
    return i <= length(ld.vbox) && ld.vbox[i] == p
end

# ORIGINAL: a value-table word (`_vword!`): `TAG_COMPOUND|STG_RESERVED`, the entry's index its payload.
"Whether `w` is a value-table word (upstream: an indirect's word)."
@inline _is_vword(w::word)::Bool = tagex(w) == (TAG_COMPOUND | STG_RESERVED)

# ORIGINAL: the blob accounting of a new value-table entry: the calls `globalString` and `globalWString`
# make to `globalBlob` upstream (`len+1` bytes for a string whose characters are all `<= 0xff`, one per
# character; else `(len+1)*sizeof(pl_wchar_t)`, 4 here), made where the string gets its word. In UTF-8 a
# code above 0xff starts with a byte `>= 0xc4`; a continuation byte is `0x80-0xbf`. 0 for any other value.
"Account the blob of value `v` if it is a string; the cells beyond its box."
@inline function _value_blob!(ld::PL_local_data{T}, v::T)::Int where {T}
    isString(v) || return 0
    n = 0
    wide = false
    for c in codeunits(string_value(v))
        n += (c & 0xc0) != 0x80
        wide |= c >= 0xc4
    end
    return globalBlob(ld, wide ? (n + 1) * 4 : n + 1)
end

# ORIGINAL: the value table (L1b stage C2; src/pl-global.jl): a value with no word form yet, held
# by entry, pinned by a box word on the global stack so `Undo!` truncates the table with `gTop`.
# Only its own thread reads the table: it grows without the `scan_lock` (`markAtomsOnStacks`, src/pl-gcdriver.jl). `v` is a grounded value.
"The word of a new value-table entry holding `v`; its box is the next word of the global stack."
@inline function _vword!(ld::PL_local_data{T}, v::T)::word where {T}
    p = ld.gTop + 1
    p > length(ld.gstack) && _growGlobalStack!(ld, p)
    push!(ld.vtable, v)
    push!(ld.vbox, p)
    push!(ld.vblob, _value_blob!(ld, v))
    w = consPtr(length(ld.vtable), TAG_COMPOUND | STG_RESERVED)
    ld.gstack[p] = w                  # the box: the entry's own word (`_is_box` tells it apart)
    ld.gTop = p
    return w
end

# ORIGINAL: the exception the L1 plan §2c names (user, 2026-10-14), from before an atom could hold the character 0 (NUL-ATOM-1).
"""
    AtomNotRepresentableError(codes)

An atom whose text holds the character 0 has no recorded interface symbol. Every binding records it
with the 0 escaped (`_sym_of_text`), so only an atom made in the table alone raises this. Also raised
for a reserved symbol whose name has a character above 255: it has no atom (`_reserved_symbol_bytes`).
`codes` are the atom's code points.
"""
struct AtomNotRepresentableError <: Exception
    codes::Vector{UInt32}
end

# ORIGINAL (S13DIVFLI3): the word a blob or a text blob is made of, for a symbol that `has_blob_handle` holds of.
"The atom word the symbol `v` holds (`has_blob_handle(v)`)."
_held_atom_word(v)::word = is_blob(v) ? blob_handle(v) : text_blob_handle(v)

# ORIGINAL: a symbol's atom in a database's table (L1b stage C3; src/pl-global.jl `atoms`) — by its
# text: `textToAtom` for a text atom (canonical: one atom per text), `lookupBlob(…,
# reserved_symbol)` for a reserved symbol (`[]` is not the text atom `'[]'`) — its symbol recorded
# in the database's store (`atom_symbols`, L1b C6b), so every engine on that database reads the
# word back. The compiler's entry (an atom operand's word, C6b); an engine goes through its cache. `ld` is the engine a new atom may
# ask a collection for (`considerAGC`), `nothing` without one.
"The atom word of the symbol `v` in the atom table `atoms`, its symbol recorded in `syms`."
function _atom_word!(
    atoms::atoms_t, syms::atom_symbols{T}, v::T, ld::L=nothing
)::word where {T, L}
    if has_blob_handle(v)   # a blob's handle IS its atom word (`_blob_term!`, `_fli_blob_symbol!`); no lookup
        w = _held_atom_word(v)
        i = indexAtom(w)
        a = fetchAtomArray(atoms, i)
        atoms.check_freed && check_freed_atom(a)        # the handle may be older than a collection
        # a slot that was given back gets no name from an old handle: the next atom in it would answer to that name (S13STALE)
        atomSymbol(syms, i) === nothing && _atom_in_use(a) && setAtomSymbol!(syms, i, v)
        return w
    end
    w = if is_nil(v)    # `mk_nil` names ATOM_nil in both modes: with `--traditional` the atom has the text type and no reserved `[]` exists
        ATOM_nil        # a built-in atom: not counted
    elseif is_reserved_symbol(v)
        bytes = _reserved_symbol_bytes(v)
        new_reserved_symbol(atoms, length(bytes), bytes)
    else
        s = sym_text(v)
        bytes = Vector{UInt8}(codeunits(s))
        textToAtom(atoms, PL_chars_t(bytes, length(s), ENC_UTF8, false), ld)
    end
    i = indexAtom(w)
    atomSymbol(syms, i) === nothing && setAtomSymbol!(syms, i, v)
    return w
end

# ORIGINAL: an atom whose `release` hook runs (`ATOM_PRE_DESTROY_REFERENCE`) is still named by the hook; its name is cleared after it.
"Whether `a` is an atom, or one that is just being released: its slot is not free (`_atom_word!`)."
function _atom_in_use(a::atom)::Bool
    ref = @atomic a.references
    return ATOM_IS_VALID(ref) ||
           (ref & ATOM_PRE_DESTROY_REFERENCE) == ATOM_PRE_DESTROY_REFERENCE
end

# ORIGINAL: upstream's holder has the atom_t and calls `PL_register_atom` on it. Here the holder has the symbol: the lookup of a text
# atom takes a reference (`lookupBlob`), which IS the holder's; a blob's word is its handle, found without a lookup, so it is registered.
# A local atom becomes shared: without an engine by the lookup itself, with the engine `ld` after it, which counts it out of the live local atoms of
# `ld` (`promoted_atom`).
"The atom word of the symbol `v`, with one reference on the atom for the caller to keep (`PL_register_atom`)."
function _registered_atom_word!(
    atoms::atoms_t, syms::atom_symbols{T}, v::T, ld::L=nothing
)::word where {T, L}
    w = _atom_word!(atoms, syms, v, ld)
    if has_blob_handle(v)
        PL_register_atom(atoms, w, ld)
    elseif ld !== nothing
        promoteAtomIfLocal(atoms, w, ld)                    # a lookup by the owner does not promote, `PL_register_atom` does
    end
    return w
end

# ORIGINAL: as `_registered_atom_word!`, for a place where upstream only reads the atom_t: the lookup's reference is given back.
# Upstream's atom_t is held by the term or the clause it is read from. `ld` is the running engine: when the lookup's reference was the only one,
# the atom becomes that engine's `atoms_unregistering` (`PL_unregister_atom`), so a collection keeps it while the caller uses the word. A
# caller that names no engine (`nothing`) gets a word nothing protects: only its own holder of the atom does.
"The atom word of the symbol `v`; the atom's reference count is what it was."
function _uncounted_atom_word!(
    atoms::atoms_t, syms::atom_symbols{T}, v::T, ld::L=nothing
)::word where {T, L}
    w = _atom_word!(atoms, syms, v, ld)
    has_blob_handle(v) || PL_unregister_atom(atoms, w, ld)
    return w
end

# ORIGINAL: the blob TERM of an atom word `w` of a non-text blob type (the inverse of the blob branch of
# `_atom_word!`; what a blob producer — streams, clause references — calls): the handle is the word, the
# rank is the type's registration rank, the term is recorded in `syms`.
"The blob term of the atom `w` (a non-text blob), recorded in `syms`."
function _blob_term!(atoms::atoms_t, syms::atom_symbols{T}, ::Type{T}, w::word)::T where {T}
    type = atomValue(atoms, w).type
    reg = _blob_registration(atoms, type)
    reg === nothing &&
        throw(ArgumentError("_blob_term!: the blob type of atom $w is not registered"))
    v = mk_blob(T, w, Symbol(type.name), reg.rank)
    i = indexAtom(w)
    atomSymbol(syms, i) === nothing && setAtomSymbol!(syms, i, v)
    return v
end

# PORT: pl-inline.h pushVolatileAtom
# The store comes before the read of `gc_active`, and both are sequentially consistent: either this thread sees the collection and marks
# the atom itself, or the collection starts after the store and finds the atom in `atoms_unregistering` (`markAtomsOnStacks`).
"Note that the engine `ld` is about to put the atom `a` on its stacks, where a running atom collection may have been already (pl-inline.h)."
function pushVolatileAtom(ld::PL_local_data, a::word)::Nothing
    @atomic ld.atoms_unregistering = a
    (@atomic ld.atoms.gc_active) && markAtom(ld.atoms, a)
    return nothing
end

# ORIGINAL: per-engine cache of GD's lookupAtom (`atom_words`, sym_key → atom word) — a CACHE, not a
# second table (user, 2026-10-15): upstream goes straight to the `GD->atoms` hash table. Correct by
# construction, one atom per text: a miss falls through to the database's table and finds the atom
# any engine made, never a second one. Kept while no profile shows it mattering. An atom collection makes the cache out of date
# (`clear_atom_holders!`): it is emptied at the next lookup. A cached word holds NO reference on its atom, as upstream's `lookupAtom` in
# `PL_put_atom_chars` is followed by `PL_unregister_atom`: a holder that outlives the stacks registers the atom itself. Until the word is
# in a cell it has the protection of `PL_unregister_atom`, on a hit as on a miss: it is the engine's `atoms_unregistering`, which
# `markAtomsOnStacks` marks, and it is marked at once while a collection runs (`pushVolatileAtom`). A hit reads the atom's VALID bit
# and then the generation again after that, in this order: a collection running on another thread may have freed the atom in between.
# It takes the VALID bit (`invalidateAtom`), raises the generation (`clear_atom_holders!`), and only then frees the slot
# (`destroyAtom`). A built-in atom needs none of this and must not take the place of the atom the engine published before it: code that
# holds a new atom and compares it with `ATOM_error` reads a constant upstream, which leaves `LD->atoms.unregistering` alone.
# So an atom not yet freed for good fails the first test, and when the slot is VALID again for another atom the
# generation read after it has gone up.
"The atom word of the symbol `v` in the engine's atom table (its database's)."
function _atom_word!(ld::PL_local_data{T}, v::T)::word where {T}
    atoms = ld.atoms
    ld.atom_words_generation == (@atomic atoms.freed_generation) || _forget_atom_words!(ld)
    k = sym_key(v)
    w = get(ld.atom_words, k, word(0))
    if w != 0
        indexAtom(w) < atoms.builtin && return w        # a built-in atom is never freed: `ATOM_<id>`, a constant upstream
        pushVolatileAtom(ld, w)
        # a collection may have freed the atom between the check above and the publication: read both again, the generation last
        ATOM_IS_VALID(@atomic fetchAtomArray(atoms, indexAtom(w)).references) &&
            ld.atom_words_generation == (@atomic atoms.freed_generation) && return w
        _forget_atom_words!(ld)
    end
    # A blob's word is no lookup and has no reference to give back, so it is published here, before its symbol is recorded. Upstream's
    # `PL_put_blob` and `PL_unify_blob` publish it by the `PL_unregister_atom` after their `lookupBlob` (pl-fli.c).
    has_blob_handle(v) && pushVolatileAtom(ld, _held_atom_word(v))
    w = _atom_word!(atoms, ld.atom_symbols, v, ld)
    has_blob_handle(v) || PL_unregister_atom(atoms, w, ld)  # the lookup's reference
    ld.atom_words[k] = w
    return w
end

# ORIGINAL (S13PIN7, 11.1.0): `_atom_word!` where upstream's atom comes from `textToLocalAtom` (pl-text.c `unify_text`, pl-read.c `get_token`): a text
# that has no atom yet gets one that is local to `ld`. The word goes into the word cache, where the writer of the cell finds it. What makes that safe
# for other engines: one that wants the same text finds the atom by a lookup, which promotes it (`bump_local_references`), and so does every
# registration (records, clauses, functors, flags). A sweep that frees the atom empties its symbol and this cache (`_forget_local_atom!`).
"As `_atom_word!`, but an atom made here is local to the engine `ld`; the word may only go where the sweep of `ld` finds it."
function _local_atom_word!(ld::PL_local_data{T}, v::T)::word where {T}
    (has_blob_handle(v) || is_nil(v) || is_reserved_symbol(v)) && return _atom_word!(ld, v)
    atoms = ld.atoms
    ld.atom_words_generation == (@atomic atoms.freed_generation) || _forget_atom_words!(ld)
    k = sym_key(v)
    haskey(ld.atom_words, k) && return _atom_word!(ld, v)
    s = sym_text(v)
    w = textToLocalAtom(
        ld, PL_chars_t(Vector{UInt8}(codeunits(s)), length(s), ENC_UTF8, false)
    )
    @assert w != 0
    i = indexAtom(w)
    atomSymbol(ld.atom_symbols, i) === nothing && setAtomSymbol!(ld.atom_symbols, i, v)
    PL_unregister_atom(atoms, w, ld)                        # the reference of textToLocalAtom()
    ld.atom_words[k] = w
    return w
end

# ORIGINAL (S13PIN7): `_local_atom_word!` for a caller that goes on with the symbol.
"The symbol `v`, after its atom was made local to the engine `ld` if there was none."
function _local_atom!(ld::PL_local_data{T}, v::T)::T where {T}
    _local_atom_word!(ld, v)
    return v
end

# ORIGINAL: see `_atom_word!` above.
"Empty the word cache of the engine `ld`: atoms were freed since it was filled."
@noinline function _forget_atom_words!(ld::PL_local_data)::Nothing
    empty!(ld.atom_words)
    ld.atom_words_generation = @atomic ld.atoms.freed_generation
    return nothing
end

# ORIGINAL: an atom word's interface symbol (L1b stage C3), from the DATABASE's store (C6b). Every
# atom word that reaches a cell or a clause's code comes from `_atom_word!`, which records the
# symbol, so a miss is an error: an atom holding the character 0 planted in the table alone (every
# binding records its symbol, escaped; it raises `AtomNotRepresentableError`), or a broken invariant. The miss builds its error
# inside the `throw`, so the read itself allocates nothing (`deRef` stays allocation-free).
"The interface symbol of the atom word `w`."
function _atom_value(ld::PL_local_data{T}, w::word)::T where {T}
    v = atomSymbol(ld.atom_symbols, indexAtom(w))
    v === nothing || return v
    throw(_atom_value_error(ld, w))
end

# ORIGINAL: the error of an atom word with no cached symbol (`_atom_value`).
"`AtomNotRepresentableError` for an atom holding the character 0; else an internal error."
@noinline function _atom_value_error(ld::PL_local_data, w::word)::Exception
    a = atomValue(ld.atoms, w)
    codes = if a.type === ucs_atom
        UInt32[reinterpret(UInt32, view(a.name, 1:(a.length)))...]
    else
        UInt32[a.name[j] for j in 1:(a.length)]
    end
    any(iszero, codes) && return AtomNotRepresentableError(codes)
    return ErrorException(
        "atom word $(repr(w)) has no recorded symbol: every atom word in a cell or a clause comes from _atom_word!"
    )
end

# ── tagged small integers (L1d step 4; the workspace's L1_plan/stageL1d_design.md §3b) ────────────
# PORT: pl-data.h consInt as _tagged_int_word
# (`TAG_INTEGER|STG_INLINE`, for the cells: the word of an integer in the tagged range)
# DIVERGES: an integer in the TAGGED range (`PLMINTAGGEDINT..PLMAXTAGGEDINT`, pl-incl.h) is its own
# word, IN the cell, as upstream's — no value-table entry; a bigger integer, a rational, a float or a
# string stays a value-table word (upstream's indirects, `STG_GLOBAL`). Only for a term type that
# can hold an `Int64` (`_holds_payload`, a compile-time constant): the word reads back as
# `mk_gnd(T, valInt(w))` — an `Int64` payload whatever integer type the term was made with (Prolog
# sees one integer type; representation only: an `Int32` payload in range reads back as `Int64`).
"The tagged-integer word of `v` when it is an integer in the tagged range (and `T` holds `Int64`), else 0."
@inline function _tagged_int_word(::Type{T}, v::T)::word where {T}
    # a pointer integer is `consPtrInt(address)` for every term type (pl-data.h); one that does not fit
    # the tagged word is no pointer the engine can hold (PL_put_pointer raises) and stays a value word
    if number_kind(v) === NUM_INTEGER && is_pointer_integer(v)
        a = int64_value(v)
        PLMINTAGGEDINT <= a <= PLMAXTAGGEDINT && return consPtrInt(a)
    end
    _holds_payload(T, Int64) || return word(0)
    (number_kind(v) === NUM_INTEGER && integer_is_int64(v)) || return word(0)
    i = int64_value(v)
    return PLMINTAGGEDINT <= i <= PLMAXTAGGEDINT ? consInt(i) : word(0)
end

# ORIGINAL (L1d step 4): whether term type `T` can key a small integer by its WORD (`indexOfWord`'s
# `TAG_INTEGER: break`). A key must follow the term type's equality (CLAUDE.md): the word keys an
# integer by its value alone, which is right only when `T` keys integers at all and keys them APART
# from floats (a type whose `gnd_equal` made `1` and `1.0` one value would key them alike, and the
# word would split them into two buckets — a dropped answer). Both shipped term types qualify (SWI's
# identity: `1 \== 1.0`); a type that does not keeps its own keys (`_value_index_key`). Computed once
# per engine (`int_word_keys`).
"Whether term type `T` keys a small integer by its tagged word (see above)."
function _int_word_keys(::Type{T})::Bool where {T}
    _holds_payload(T, Int64) || return false
    k0 = gnd_key(mk_gnd(T, Int64(0)))
    k0 === nothing && return false
    _holds_payload(T, Float64) || return true
    return k0 != gnd_key(mk_gnd(T, 0.0))
end

# ORIGINAL: a GROUNDED value's word (L1d step 4): a small integer tagged, anything else a value-table
# entry (`_vword!`).
"The word of the grounded value `v`: a tagged integer, or a new value-table entry."
@inline function _gnd_word!(ld::PL_local_data{T}, v::T)::word where {T}
    w = _tagged_int_word(T, v)
    return w != 0 ? w : _vword!(ld, v)
end

# ORIGINAL: the VALUE a `DU_VALUE` word stands for (L1d step 4): a tagged integer's term (made: an
# `Int64` payload), or a value-table entry (stored). The readers that can decide on the word itself
# (unification, compare, the index, arithmetic, the VM's constants) never ask.
"The value term of `w`: a tagged integer (`mk_gnd(T, valInt(w))`), a value-table entry, or a slot's side value (a side word, f3-1)."
@inline function _value_term(ld::PL_local_data{T}, w::word)::T where {T}
    isPtrInt(w) && return mk_pointer(T, valInt(w))
    isTaggedIntW(w) && return mk_gnd(T, valInt(w))
    return _indirect_value(ld, w)
end

# ORIGINAL: a value's word on the global stack (L1b C3): an atom its own word, a compound a copy on
# the stack (L1c: `_compound_word!`, the cold import), a small integer its tagged word (L1d step 4:
# `consInt`), anything else a value-table entry (`_vword!`), a variable a fresh cell's reference
# (`_var_word!`: one write, its own variables — f3-2, audit D-0111, f3's Q3).
"The word that holds `v` in a cell."
@inline function _word_of!(ld::PL_local_data{T}, v::T)::word where {T}
    k = kind(v)
    k === SYM && return _atom_word!(ld, v)
    k === EXPR && return _compound_word!(ld, v)
    k === VAR && return _var_word!(ld, v)
    return _gnd_word!(ld, v)
end

# ORIGINAL (f3-2; audit D-0111, f3's Q3): `_word_of!`'s variable, a WRITE OF ITS OWN — ONE FRESH
# CELL, whose reference is the word (a term has no bindings since f3). The put semantics settled
# 2026-10-14 (`putSlotValue!`): separate writes are separate variables, and sharing with a variable
# already in the engine goes through its term reference, as in SWI's C interface. Until f3-2 two
# writes of one variable term shared a cell. The fresh cell is counted in `cold_imports`.
"The word a write of its own stores for the variable term `v`: a fresh cell's reference."
@noinline function _var_word!(ld::PL_local_data{T}, v::T)::word where {T}
    ld.cold_imports += 1                            # one fresh cell per variable per write
    return makeRefG(allocGlobalCells!(ld, 1))
end

# ── compounds on the global stack (L1c; the workspace's L1_plan/stageL1c_design.md) ─────────────
# A compound is its functor word at position `p` and its arguments at `p+1 … p+n`, referenced by
# `consPtr(p, TAG_COMPOUND|STG_GLOBAL)` (pl-data.h). A `$expr/n` compound (Q2) has the reserved
# `$expr` as its functor's name and ALL its children as arguments.
"Whether `w` references a compound on the global stack (pl-data.h `isTerm` with `STG_GLOBAL`)."
@inline _is_gcompound(w::word)::Bool = tagex(w) == (TAG_COMPOUND | STG_GLOBAL)

# ORIGINAL: upstream's in-place layout (pl-vmi.c B_RFUNCTOR: `*ARGP++ = f; setVar(*ap++)…; gTop =
# ap`) as one call: the functor word and `n` unbound arguments at `gTop`.
# DIVERGES: (pl-comp.c put_functor) the same layout as upstream's `put_functor(p, f)` (pl-comp.c:7095: `a = t = gTop; gTop += 1+arity;
# *a = f; setVar(*++a)…; *p = consCompound(t)`, used by the decompiler), and the cells are made unbound by `allocGlobalCells!`; but the
# CALLER stores the compound word (`consPtr(a, TAG_COMPOUND | STG_GLOBAL)`: `_dput_functor!`), where upstream writes `*p`, and
# there is no `GLOBAL_OVERFLOW` result: the stack grows (`_growGlobalStack!`).
"Lay out a compound of functor word `f` with `n` unbound arguments on the global stack; its position."
@inline function _alloc_compound!(ld::PL_local_data, f::word, n::Int)::Int
    p = allocGlobalCells!(ld, 1 + n)
    ld.gstack[p] = f
    return p
end

# ORIGINAL — THE COLD IMPORT (L1c): a compound TERM copied onto the global stack, for a writer that
# does not work on words yet (a built-in's result, a query's argument) — so neither the value table
# nor a `SLOT_VALUE` slot holds a compound. COUNTED in `cold_imports`. ITERATIVE (a long list nests
# in its last argument): each compound's cells laid out, then its arguments written — an atom its
# word, a nested compound its own copy, a number or a string its word (a tagged integer, or a
# value-table word), a VARIABLE (f3-2, audit D-0111, f3's Q3) ONE FRESH CELL per variable per import
# — a write-local map, as a put's (`PutVarMap`), so the variable's occurrences in this term share the
# cell and a separate write of the same variable term is a separate variable (`_var_word!`). A term
# has no bindings since f3: nothing is followed, and no term names a compound on the stack.
"Copy the compound term `t` onto the global stack; its compound word (the cold import, counted)."
function _compound_word!(ld::PL_local_data{T}, t::T)::word where {T}
    ld.cold_imports += 1
    todo = Tuple{T, Int}[]
    root = _import_layout!(ld, t, todo)
    vm = nothing                                    # (f3-2: this write's variables, Q3)
    while !isempty(todo)
        u, p = pop!(todo)
        off = _import_offset(u)
        for i in 1:(nchildren(u) - off)
            c = child(u, i + off)
            kc = kind(c)
            w = if kc === SYM
                _atom_word!(ld, c)
            elseif kc === EXPR
                _import_layout!(ld, c, todo)
            elseif kc === VAR                       # one fresh cell per variable per write (Q3)
                m = vm === nothing ? PutVarMap() : vm
                vm = m
                _write_var_word!(ld, m, var_key(c))
            else
                _gnd_word!(ld, c)                   # a small integer tagged (L1d step 4)
            end
            ld.gstack[p + i] = w
        end
    end
    return root
end

# ORIGINAL: how many leading children of `u` the functor names: 1 for a symbol head, 0 for `$expr`.
"The children of compound term `u` that are not arguments: 1 (a symbol head) or 0 (`\$expr`)."
@inline _import_offset(u)::Int = (nchildren(u) >= 1 && kind(child(u, 1)) === SYM) ? 1 : 0

# ORIGINAL: the cells of one compound of an import, its arguments still to be written.
"Lay out compound term `u`'s cells and queue its arguments; its compound word."
function _import_layout!(
    ld::PL_local_data{T}, u::T, todo::Vector{Tuple{T, Int}}
)::word where {T}
    off = _import_offset(u)
    n = nchildren(u) - off
    name = off == 1 ? _atom_word!(ld, child(u, 1)) : ld.atom_dexpr
    p = _alloc_compound!(ld, lookupVolatileFunctor(ld, name, n), n)     # (only the new cells keep it: SYNC 10.1.21 8783a5bd8)
    push!(todo, (u, p))
    return consPtr(p, TAG_COMPOUND | STG_GLOBAL)
end

# ORIGINAL: the value table follows the global stack down (L1b stage C2): every entry whose box lies
# above `gTop` is gone with it.
"Drop the value-table entries whose boxes lie above `gTop`."
@inline function _truncate_vtable!(ld::PL_local_data)::Nothing
    while !isempty(ld.vbox) && ld.vbox[end] > ld.gTop
        pop!(ld.vbox)
        pop!(ld.vtable)
        ld.gblob -= pop!(ld.vblob)
    end
    return nothing
end

# ── the trail's entries (L1b stage D; src/pl-global.jl) ─────────────────────────────────────────
# ORIGINAL: the address entry's stack codes: upstream's address says which stack itself.
"Trail stack code: a cell of the global stack."
const TRAIL_GLOBAL = 0
"Trail stack code: a slot of the local stack (S13LV1)."
const TRAIL_LOCAL = 1

# ORIGINAL: an address entry, `(pos << 3) | (stack << 1) | TAG_TRAILADDR`.
"The address entry naming position `p` of stack code `stack`."
_trail_addr(p::Int, stack::Int)::word =
    (UInt64(p) << 3) | (UInt64(stack) << 1) | TAG_TRAILADDR
"The stack code of address entry `e`."
_trail_stack(e::word)::Int = Int((e >> 1) & 0x3)
"The position address entry `e` names."
_trail_pos(e::word)::Int = Int(e >> 3)

# ── signed locations (S13LV1; docs: src/pl-prims.jl, "unification on the CELLS") ────────────────
# A location is upstream's `Word`: a global position (`loc > 0`), or slot `i` of the local stack (`loc = -i`).

# ORIGINAL (S13LV1): `p < q` on two of upstream's addresses. The local stack lies above the global one ("Note that the local
# stack is always _above_ the global stack", pl-inline.h at 18168e629eab), and a higher slot has the LOWER signed location:
# two global cells by position, two slots by slot index, and a global cell before every slot.
"Whether location `a` lies below location `b` in upstream's address order (`a < b` on two `Word`s)."
@inline _loc_before(a::Int, b::Int)::Bool = b > 0 ? 0 < a < b : (a > 0 || a > b)

# ORIGINAL (S13LV1): `*p` for a location.
"The word at location `loc`, not dereferenced."
@inline _loc_word(ld::PL_local_data, loc::Int)::word =
    loc > 0 ? ld.gstack[loc] : ld.slots[-loc]

# ORIGINAL (S13LV3): `*p = w` for a location, not trailed.
"Store word `w` at location `loc`, untrailed."
@inline function _loc_store!(ld::PL_local_data, loc::Int, w::word)::Nothing
    if loc > 0
        ld.gstack[loc] = w
    else
        ld.slots[-loc] = w
    end
    return nothing
end

# ORIGINAL (S13LV3): `te->address` of an address entry as a location (the inverse of `_trail_loc_addr`).
"The location address entry `e` names."
@inline _trail_loc(e::word)::Int =
    _trail_stack(e) == TRAIL_GLOBAL ? _trail_pos(e) : -_trail_pos(e)

# ORIGINAL (S13LV1): the address entry of a location: upstream's address says which stack itself.
"The address entry naming location `loc`."
@inline _trail_loc_addr(loc::Int)::word =
    loc > 0 ? _trail_addr(loc, TRAIL_GLOBAL) : _trail_addr(-loc, TRAIL_LOCAL)

# ORIGINAL: `setVar(*tt->address)` for an address entry: its cell, or its slot (S13LV1), to 0.
"Reset the variable address entry `e` names, as the newest entry popped."
function _untrail!(ld::PL_local_data, e::word)::Nothing
    if _trail_stack(e) == TRAIL_GLOBAL
        ld.gstack[_trail_pos(e)] = word(0)  # setVar(*p)
    else
        ld.slots[_trail_pos(e)] = word(0)   # setVar(*p), p >= lBase
    end
    return nothing
end

# ORIGINAL (S13LV1): `*tt->address = trailVal(p)` for the address entry `a` below a value entry.
"Give the variable address entry `a` names its old value `old` back."
@inline function _untrail_value!(ld::PL_local_data, a::word, old::word)::Nothing
    if _trail_stack(a) == TRAIL_GLOBAL
        ld.gstack[_trail_pos(a)] = old
    else
        ld.slots[_trail_pos(a)] = old
    end
    return nothing
end

# ORIGINAL: push entry `e` onto the trail (upstream's `(tTop++)->address = e`); every engine push goes through it, except the
# collector's sentinel (src/pl-gctrail.jl), which upstream writes into room the trail already has.
# DIVERGES (G1, audit D-0966 (2)): upstream's trail is a stack of fixed size that `grow_stacks` shifts when it is full, ticking
# `shift_status.trail_shifts` (pl-gc.c:5467-5473 at 18168e62). Here the trail is a Julia vector with no capacity of its own, so its
# size is MODELLED (`ld.trail_size`, TRAIL_INITIAL at `allocStacks!`): only so the counter ticks and the trail-growth loops that
# wait for it (test_gc_frames' tshift rows) end. One compare on the binding path; the growth is out of line.
# No `enterGC` around the vector's growth: only its own thread reads a trail; what other threads scan (`markAtomsOnStacks`, `markPredicatesInEnvironments`) is not the trail.
"Push entry `e` onto the trail; past the modelled trail size the trail is counted as shifted (`_growTrail!`)."
@inline function _trail_push!(ld::PL_local_data, e::UInt64)::Nothing
    push!(ld.trail, e)                                  # (tTop++)->address = e
    length(ld.trail) > ld.trail_size && _growTrail!(ld)
    return nothing
end

# ORIGINAL: the trail's shift (DIVERGES: see `_trail_push!`): the modelled size doubles until it holds the entries, as
# `nextStackSize` takes the next power of two above the size and the need (pl-gc.c:5270-5290), and the shift is counted (pl-gc.c:5472 at 18168e62).
"Grow the modelled trail size to hold the trail's entries and count a trail shift (pl-gc.c `grow_stacks`' trail part)."
@noinline function _growTrail!(ld::PL_local_data)::Nothing
    size = max(ld.trail_size, 1)
    while size < length(ld.trail)
        size *= 2                                       # tsize = stack_nrealloc(tb, tsize)
    end
    ld.trail_size = size
    ld.shift_status.trail_shifts += 1                   # LD->shift_status.trail_shifts++
    return nothing
end

# ORIGINAL: drop the entries above `n` WITHOUT undoing them (a frozen ball's bindings,
# `copy_exception!`).
"Truncate the trail to `n` entries, leaving their bindings in place."
function _trail_truncate!(ld::PL_local_data, n::Int)::Nothing
    length(ld.trail) > n && resize!(ld.trail, n)
    return nothing
end

# ── the local stack's slots: three accessors (L1b) ───────────────────────────────────────────────
# Every read and write of a slot goes through one of these, so that L1b's switch of the slots to
# WORDS (pl-data.h) changes three functions, not the 400 sites that call them (the L1 plan, §5 —
# docs/research/logickernel-step-memos/L1_plan/l1_plan.md in the workspace). `i` is the slot's
# 1-based position on the local stack: term reference `t` is position `t + 1`.

# ORIGINAL: THE SLOT WORDS (L1b stage C5; the workspace's L1_plan/stageC_design.md). A slot holds one
# of five words: `makeRefG(p)`, a reference to the cell variable at global position `p` (every
# live cell variable, whether the VM made it or it arrived as a term); an atom
# word, when one arrives as a word (copied from a cell); a COMPOUND word, a compound on the global
# stack (L1c: built there by the VM, or a term copied there by the cold import); a TAGGED INTEGER
# (L1d step 4: `consInt`, from a cell or a `*_SMALLINT` operand); or `SLOT_VALUE`,
# whose value is the slot's OWN entry of `slot_values` — since f3 only an indirect (a float, a big
# integer, a string) in a slot older than the innermost foreign frame (`_slot_store!`, audit D-0024).
# DIVERGES: the side entry is the slot's own, so a copy of a `SLOT_VALUE` word copies the value too
# (`_slot_copy!`) and no word names another slot's entry. The word 0 is an unbound variable. Since
# f3-1 (audit D-0110, f3's Q1 (b)) the side entry is READ as a value: `_deref_loc` hands it out as its
# SIDE WORD (`_side_word`, below), `DU_VALUE`.
"The slot word whose value is the slot's own entry of `slot_values` (L1b stage C5)."
const SLOT_VALUE = TAG_COMPOUND | STG_LOCAL

# ORIGINAL (f3-1; audit D-0110, f3's Q1 (b)): the SIDE WORD — a slot's grounded side value read as a
# VALUE word (`DU_VALUE`, `_deref_loc`): `SLOT_VALUE`'s tag with the slot's index as its payload
# (`SLOT_VALUE` itself, payload 0, is only ever the slot's own word). A value reader reads it as it reads a value-table word, through `_indirect_value` (or
# `_value_term`). It is a READ-ONLY word, never stored: it names the slot's own entry, which a
# later write of the slot replaces — so a writer stores its value's own word instead
# (`_value_word!` into a cell: a fresh value-table entry, as `_word_of!` made one on the term path
# before f3-1), and a slot takes the value as `_slot_store!` stores it (`_slot_link_loc!`). The
# side value itself is D-0024's (`_slot_store!`): it makes upstream's undefined read defined.
"The side word of slot `i`: its side value (`slot_values[i]`) read as a value (f3-1)."
@inline _side_word(i::Int)::word = consPtr(i, SLOT_VALUE)

"Whether `w` is a side word (`_side_word`): a slot's grounded side value read as a value."
@inline _is_side_word(w::word)::Bool = tagex(w) == SLOT_VALUE

"The stored value an indirect's word names: a value-table entry, or a slot's side value (a side word, f3-1)."
@inline function _indirect_value(ld::PL_local_data{T}, w::word)::T where {T}
    _is_side_word(w) && return ld.slot_values[valPtr(w)]
    return ld.vtable[valPtr(w)]
end

"The word a cell stores for the value word `w`: `w` itself — a side word its value's own word (f3-1)."
@inline _value_word!(ld::PL_local_data, w::word)::word =
    _is_side_word(w) ? _side_value_word!(ld, w) : w

"The word of the side value a side word names: a new value-table entry holding it (`_gnd_word!`), as `_word_of!` makes one."
@noinline function _side_value_word!(ld::PL_local_data{T}, w::word)::word where {T}
    return _gnd_word!(ld, ld.slot_values[valPtr(w)])
end

# ORIGINAL: the error of a slot word that is none of the slot words (`_deref_loc`).
"The internal error of a slot holding `w`, none of the slot words."
@noinline _slot_word_error(w::word)::Exception = ErrorException(
    "slot word $(repr(w)): a word that is no slot word"
)

# ORIGINAL (AV1; audit D-0122 condition 1): the error of a dereferenced global cell holding a word of
# no known kind — the catch-all readers (`_deref_loc`, `_argp_deref_word`, `_cell_link!`, `_slot_link!`,
# `_h_const_cell!`) ASSERT that a word they would read as a value-table word is one, where they took
# any unknown word for one before AV1.
"The internal error of global cell `p` holding `w`, a word of no kind the readers know."
@noinline _cell_word_error(p::Int, w::word)::Exception = ErrorException(
    "global cell $p holds $(repr(w)): no variable, reference, atom, compound, small integer, " *
    "attributed variable or value-table word"
)

# ORIGINAL (L1e e1; the workspace's L1_plan/stageL1e_design.md §1): whether slot `i` is OLDER than the
# innermost foreign frame — a term reference made before `PL_open_foreign_frame`. A value-table entry made
# now is dropped by that frame's rewind (`_truncate_vtable!` with `gTop`) while the slot lives on, so such a
# slot keeps its own side value (`SLOT_VALUE`): its read stays defined, where upstream's is not (PL_put_float
# writes the reference untrailed, and the float's cells are freed by the rewind). The VM's own frames need
# no test: no VM writer overwrites a slot still live below a choice point (test_slot_words.jl, the review of
# 2026-10-15), as upstream's compiler guarantees for its frames. Pinned: test_slot_indirects.jl's probe.
"Whether slot `i` lies below the innermost foreign frame (it can outlive a value-table entry made now)."
@inline function _slot_older_than_fli(ld::PL_local_data, i::Int)::Bool
    c = ld.fli_context
    return c != 0 && i <= ld.fliframes[c].base
end

# ORIGINAL: a term's slot word (L1b stage C5): a compound its copy on the stack, an atom its word, a
# number its word, a variable a fresh cell's reference (`_slot_store_var!`: a write of its own,
# f3-2). Only a slot OLDER than the innermost foreign frame keeps a side value
# (`SLOT_VALUE`): an indirect (a float, a big integer, a string), whose word that frame's rewind
# would free while the slot lives on — the read stays defined (L1e e1, audit D-0024: upstream's is
# not). DECIDED (audit D-0110, f3's Q1 (b)): the indirect's side value STAYS — a divergence for
# safety (upstream: the reference dangles after the rewind, its read undefined), revisited after L1
# in the divergence review — and since f3-1 it is READ as a value (`_side_word`, `DU_VALUE`). A
# variable gets a fresh cell wherever the slot lies (f3-2, audit D-0111, f3's Q3), as
# `PL_put_variable` gives it one.
"Store the term `v` in slot `i` as its word."
@inline function _slot_store!(ld::PL_local_data{T}, i::Int, v::T)::Nothing where {T}
    k = kind(v)
    if k === EXPR                                               # a copy on the stack (L1c)
        ld.slots[i] = _compound_word!(ld, v)
        return nothing
    elseif k === VAR                                            # a fresh cell
        return _slot_store_var!(ld, i, v)
    elseif k === SYM                                            # its atom word (L1e e1)
        ld.slots[i] = _atom_word!(ld, v)
        return nothing
    elseif k === GND                                            # L1e e1: a tagged integer, or an
        w = _tagged_int_word(T, v)                              # indirect's word unless the slot
        if w == 0 && !_slot_older_than_fli(ld, i)               # outlives the entry (see below)
            w = _vword!(ld, v)
        end
        if w != 0
            ld.slots[i] = w
            return nothing
        end
    end
    ld.slot_values[i] = v                                       # older than the foreign frame (above)
    ld.slots[i] = SLOT_VALUE
    return nothing
end

# ORIGINAL (S13SPAN, audit D-1694): the store of `L_ATOM`'s operand without an atom word, out of line: a value-table entry, which can
# grow the table and the global stack. The run loop calls this and not `_slot_store!`, so that the allocation check of its spans
# (test/static_analysis_manifest.jl `SPAN_CALLEE_EXEMPT`) excuses this one call and no other store of a term.
"Store the opaque literal `v` (a grounded value that is no atom, number or string) in slot `i`."
@noinline function _slot_store_opaque!(
    ld::PL_local_data{T}, i::Int, v::T
)::Nothing where {T}
    _slot_store!(ld, i, v)
    return nothing
end

# ORIGINAL (f3-2; audit D-0111, f3's Q3): `_slot_store!`'s variable, a WRITE OF ITS OWN (as
# `_var_word!`): ONE FRESH CELL referenced from the slot (`_slot_new_var!`, counted in
# `cold_imports`), wherever the slot lies, as `PL_put_variable` does. Separate writes are separate
# variables: sharing goes through a term reference (`PL_put_term`).
"Store the variable term `v` in slot `i`: a fresh cell's reference."
@noinline function _slot_store_var!(ld::PL_local_data{T}, i::Int, v::T)::Nothing where {T}
    ld.cold_imports += 1                            # one fresh cell per variable per write
    _slot_new_var!(ld, i)
    return nothing
end

# ORIGINAL: a slot's word into another slot (L1b stage C5) — upstream's `*to = *from` between frame
# cells — the side entry with it.
"Copy slot `from`'s word to slot `to` (and its side entry, for `SLOT_VALUE`)."
@inline function _slot_copy!(ld::PL_local_data, to::Int, from::Int)::Nothing
    w = ld.slots[from]
    w == SLOT_VALUE && (ld.slot_values[to] = ld.slot_values[from])
    ld.slots[to] = w
    return nothing
end

# ORIGINAL: a fresh cell variable referenced from slot `i` (L1b stage C5) — upstream's `setVar` of a
# new global cell and its `makeRefG` into the frame — with no term built.
"Allocate a fresh cell variable and store its reference in slot `i`; returns its position."
@inline function _slot_new_var!(ld::PL_local_data, i::Int)::Int
    p = allocGlobalCells!(ld, 1)
    ld.slots[i] = makeRefG(p)
    return p
end

# ORIGINAL: the ENGINE's slot write — its own value (upstream `setHandle`). A variable term is a
# write of its own since f3-2 (audit D-0111, f3's Q3: `_slot_store_var!`, a fresh cell): a
# variable's identity across writes goes through its term reference (`PL_put_term`), as SWI's.
"Store the engine's value `v` in slot `i`; returns `v`, as the assignment it replaces did."
@inline function setSlotValue!(ld::PL_local_data{T}, i::Int, v::T)::T where {T}
    _slot_store!(ld, i, v)
    return v
end

# ORIGINAL: the variables one put shares with the puts that pass the same map (L1b): a caller's
# variable key → the POSITION of its cell (f3b-1; the key of its fresh cell until then). One map is
# one record's worth of variables — a goal's arguments put slot by slot with one map share them as SWI's
# record of the goal would.
# It DIVERGES from SWI as a Julia-side convenience with no C counterpart: SWI shares variables
# between puts only through `term_t` handles (`PL_put_term`), or by putting one compound.
"""
    PutVarMap()

The variables shared by the puts that pass this map (`putSlotValue!`): each caller variable met
by any of them is ONE fresh variable of the engine — `cells[var_key(x)]` is its cell's position. A map
is good while its cells live — not across backtracking below the puts.
"""
struct PutVarMap
    cells::Dict{UInt64, Int}
end
PutVarMap() = PutVarMap(Dict{UInt64, Int}())

# ORIGINAL (f3-2; audit D-0111, f3's Q3): a writer's write-local variable map (`_compound_word!`,
# `import_cells!`) — the put's map (`PutVarMap`) for a write of a term: the unbound variable `key`'s
# cell in `vm`, a fresh one on its first sight (counted in `cold_imports`).
"The reference word of the cell that write-local map `vm` gives the unbound variable `key` (a fresh cell on first sight)."
function _write_var_word!(ld::PL_local_data, vm::PutVarMap, key::UInt64)::word
    p = get(vm.cells, key, 0)
    if p == 0
        p = allocGlobalCells!(ld, 1)
        ld.cold_imports += 1
        vm.cells[key] = p
    end
    return makeRefG(p)
end

# ORIGINAL: THE BOUNDARY — a Julia caller's value put into a slot, with SWI's semantics (user,
# 2026-10-14): the value is COPIED as a record is (`copyRecordToGlobal`) — every variable a fresh
# cell, one per variable per `vm` — so separate puts make separate variables, and sharing with a
# variable already in the engine goes through its handle (`PL_put_term`, `setSlotValue!`), as in
# SWI's C interface. Since f3b-1 (F1-Q4 (a), audit D-0042) the value
# is LAID OUT on the cells directly, no term walk (`copy_term`) and no export, in two passes: first a
# fresh cell for each new variable, in depth-first order of first occurrence — the order the term walk
# made them in until f3b-1, and the order swipl's reader makes a goal's variables in (the standard order
# of variables follows it); then each compound's cells at its first visit, depth-first, its variable
# arguments references to their cells (toward the lower cell, as pl-rec.c `copy_record` keeps them). A
# compound met again by identity (a subterm shared) is laid out once and referenced again
# (`copy_record`'s `PL_REC_CYCLE`). A value has no identity, so every compound is copied (a record
# copies every cell: nothing of the value is shared with the stacks).
"""
    putSlotValue!(ld, i, v[, vm])

Put a CALLER's value `v` into slot `i`: a copy with fresh variables, shared with the other puts
that pass the same `vm` (`PutVarMap`); without `vm`, a put of its own. Variable identity is the
handle: read the value — and an answer — through the slot (`export_cells`, `query_answers`), never
through the caller's variable. (Until f3b-1 it returned the value stored, read back through the cold
export.)
"""
function putSlotValue!(ld::PL_local_data{T}, i::Int, v::T, vm::PutVarMap)::Nothing where {T}
    k = kind(v)
    if k === EXPR
        ld.slots[i] = _put_compound!(ld, v, vm)
    elseif k === VAR                                # one fresh cell per variable per map
        key = var_key(v)
        p = get(vm.cells, key, 0)
        if p == 0
            p = allocGlobalCells!(ld, 1)
            vm.cells[key] = p
        end
        ld.slots[i] = makeRefG(p)
    else                                            # an atom or a number: its word (in a slot older
        _slot_store!(ld, i, v)                      # than the innermost foreign frame an indirect's
    end                                             # side value, D-0024 — as before f3b-1)
    return nothing
end
putSlotValue!(ld::PL_local_data{T}, i::Int, v::T) where {T} =
    putSlotValue!(ld, i, v, PutVarMap())

# ORIGINAL (f3b-1): `putSlotValue!`'s compound laid out on the cells — see there. ITERATIVE (a long list
# nests in its last argument): the work stack holds each compound being filled and its next argument, so
# the arguments are visited depth-first, left to right — the order a record's variables are numbered in
# (`compile_term_to_heap`); the variables' cells are made first, in that order (`_put_vars!`).
"Lay the compound `t` out on the global stack as `putSlotValue!` copies it; its compound word."
function _put_compound!(ld::PL_local_data{T}, t::T, vm::PutVarMap)::word where {T}
    _put_vars!(ld, t, vm)                           # the new variables' cells, in order
    done = IdDict{T, word}()                        # the compounds laid out: met again, referenced
    stack = Tuple{T, Int, Int}[]                    # (compound, its functor cell, its next argument)
    root = _put_layout!(ld, t, stack, done)
    while !isempty(stack)
        u, p, i = stack[end]
        off = _import_offset(u)
        if i > nchildren(u) - off
            pop!(stack)
            continue
        end
        stack[end] = (u, p, i + 1)
        c = child(u, i + off)
        kc = kind(c)
        if kc === EXPR
            w = get(done, c, word(0))
            ld.gstack[p + i] = w != 0 ? w : _put_layout!(ld, c, stack, done)
        elseif kc === VAR                           # its cell, made by `_put_vars!` (or an earlier put)
            ld.gstack[p + i] = makeRefG(vm.cells[var_key(c)])
        elseif kc === SYM
            ld.gstack[p + i] = _atom_word!(ld, c)
        else
            ld.gstack[p + i] = _gnd_word!(ld, c)    # a tagged integer, or a value-table word
        end
    end
    return root
end

# ORIGINAL (f3b-1): one compound of `_put_compound!`: its cells (the arguments unbound), recorded in
# `done` and pushed to be filled.
"Lay out the cells of compound `u` for `_put_compound!`; its compound word."
function _put_layout!(
    ld::PL_local_data{T}, u::T, stack::Vector{Tuple{T, Int, Int}}, done::IdDict{T, word}
)::word where {T}
    off = _import_offset(u)
    n = nchildren(u) - off
    name = off == 1 ? _atom_word!(ld, child(u, 1)) : ld.atom_dexpr
    p = _alloc_compound!(ld, lookupVolatileFunctor(ld, name, n), n)     # (as `_import_layout!`)
    w = consPtr(p, TAG_COMPOUND | STG_GLOBAL)
    done[u] = w
    push!(stack, (u, p, 1))
    return w
end

# ORIGINAL (f3b-1): `putSlotValue!`'s first pass — a fresh cell for each unbound variable of compound `t`
# that `vm` does not hold yet, in depth-first order of first occurrence (as `copy_term`'s walk made them
# until f3b-1); a compound met again by identity (a subterm shared) is not walked again.
"Give each new variable of the compound `t` a fresh cell in `vm`, depth-first."
function _put_vars!(ld::PL_local_data{T}, t::T, vm::PutVarMap)::Nothing where {T}
    seen = IdDict{T, Nothing}()
    seen[t] = nothing
    stack = Tuple{T, Int}[(t, 1)]                   # (compound, its next argument)
    while !isempty(stack)
        u, i = stack[end]
        off = _import_offset(u)
        if i > nchildren(u) - off
            pop!(stack)
            continue
        end
        stack[end] = (u, i + 1)
        c = child(u, i + off)
        kc = kind(c)
        if kc === VAR
            key = var_key(c)
            haskey(vm.cells, key) || (vm.cells[key] = allocGlobalCells!(ld, 1))
        elseif kc === EXPR && !haskey(seen, c)
            seen[c] = nothing
            push!(stack, (c, 1))
        end
    end
    return nothing
end

# PORT: pl-vmi.c globaliseVar as globaliseVar!
# (pl-vmi.c:254-258 at 18168e629eab, a macro on `p`; S13LV1)
# DIVERGES: on slot `i`; returns the new cell's position, which upstream's callers read back from `*p`. The slot binding is always
# trailed (`p >= lBase`, `_bind_const!`). As in upstream the CALLER ensures the room (`ENSURE_GLOBAL_SPACE(1)`); the vector itself grows
# on demand (`allocGlobalCells!`).
"Give the unbound variable in slot `i` a cell on the global stack and make the slot a reference to it, trailed: the cell's position (pl-vmi.c)."
@noinline function globaliseVar!(ld::PL_local_data, i::Int)::Int
    v = allocGlobalCells!(ld, 1)                    # Word __v = gTop++; setVar(*__v)
    _bind_const!(ld, -i, makeRefG(v))               # Trail(p, makeRefG(__v))
    return v
end

# PORT: pl-inline.h linkValI as _slot_link!
# DIVERGES: from slot to slot on the WORDS (L1b stage C6a): a reference is followed through the
# cells it is bound to; a cell that `needsRef` — unbound, or (AV1) an attributed variable — gives its
# reference, an atom, a compound (L1c) or a small
# integer its word, and an indirect (a value-table word, asserted since AV1; a `SLOT_VALUE`) its word, shared — or, into
# a slot older than the innermost foreign frame, its value into `to`'s side entry (`_slot_store!`,
# audit D-0024). An unbound variable in slot `from` is globalised first (S13LV1): upstream asserts a global
# cell here (`p < lBase`) and its callers globalise (pl-vmi.c bvar_globalise), so no reference made here names a slot.
# A reference to a slot (`makeRefLok`: `term_variables`, `protect_var`) is followed to that slot first, as `deRef` does (S13LVFOL).
"Store in slot `to` what slot `from` refers to, dereferenced (pl-inline.h `*to = linkValI(from)`)."
function _slot_link!(ld::PL_local_data{T}, to::Int, from::Int)::Nothing where {T}
    @label deref
    w = ld.slots[from]
    if isRef(w)
        p = unRef(w)
        if storage(w) == STG_LOCAL                  # a reference to a slot: deRef goes on there (S13LVFOL)
            from = p
            @goto deref
        end
        while true
            c = ld.gstack[p]
            if needsRef(c)                      # unbound or attributed: a reference to its cell
                ld.slots[to] = makeRefG(p)
                return nothing
            elseif isRef(c)
                p = unRef(c)
            elseif isAtomW(c) || _is_gcompound(c) || isTaggedIntW(c)   # an atom, a compound or a small integer: its word (L1c, L1d step 4)
                ld.slots[to] = c
                return nothing
            elseif !_is_vword(c)                    # no word of a known kind (AV1)
                throw(_cell_word_error(p, c))
            elseif !_slot_older_than_fli(ld, to)
                ld.slots[to] = c                    # an indirect's word, shared (L1e e1)
                return nothing
            else
                _slot_store!(ld, to, ld.vtable[valPtr(c)])   # into a slot the entry cannot outlive
                return nothing
            end
        end
    elseif w == SLOT_VALUE                          # a side value: an indirect (D-0024)
        _slot_store!(ld, to, ld.slot_values[from])
    elseif _is_vword(w)                             # a value-table word (L1e e1): as from a cell
        if !_slot_older_than_fli(ld, to)
            ld.slots[to] = w
        else
            _slot_store!(ld, to, ld.vtable[valPtr(w)])
        end
    elseif isAtomW(w) || _is_gcompound(w) || isTaggedIntW(w)
        ld.slots[to] = w
    else
        isVar(w) || throw(_slot_word_error(w))
        ld.slots[to] = makeRefG(globaliseVar!(ld, from))    # globaliseVar(p); *to = *p (S13LV1)
    end
    return nothing
end

# PORT: pl-inline.h linkValI as _cell_link!
# DIVERGES: from slot `i` into the global cell `p` on the WORDS (L1c), as `_slot_link!` into a slot:
# a reference followed through the cells; a cell that `needsRef` — unbound, or (AV1) an attributed
# variable — gives its reference (upstream's `makeRefG(k)`: H_VAR's and B_ARGVAR's `isAttVar(*k)`
# branch, `bindConsVal`'s, `bArgVar`'s), an atom, a compound, a small integer or a value-table word
# (asserted since AV1) its word (`*ARGP = *k`: an entry shared,
# as upstream shares an indirect; the entry's box lies below every cell that can reach it); a slot's
# side value (an indirect, audit D-0024) as its value's own word. An unbound variable in the slot is
# globalised first, as in `_slot_link!` (S13LV1): a global cell never gets a reference to a slot,
# and one found in slot `i` is followed to the slot it names (S13LVFOL).
"Store in global cell `p` what slot `i` refers to, dereferenced (`*ARGP = linkValI(k)`)."
function _cell_link!(ld::PL_local_data{T}, p::Int, i::Int)::Nothing where {T}
    @label deref
    w = ld.slots[i]
    if isRef(w)
        q = unRef(w)
        if storage(w) == STG_LOCAL                  # a reference to a slot: deRef goes on there (S13LVFOL)
            i = q
            @goto deref
        end
        while true
            c = ld.gstack[q]
            if needsRef(c)                      # unbound or attributed: a reference to its cell
                ld.gstack[p] = makeRefG(q)
                return nothing
            elseif isRef(c)
                q = unRef(c)
            else                                # an atom, a compound, a value: its word
                (isAtomW(c) || _is_gcompound(c) || isTaggedIntW(c) || _is_vword(c)) ||
                    throw(_cell_word_error(q, c))   # (a known kind, asserted: AV1)
                ld.gstack[p] = c                    # (a value-table word shared, as upstream
                return nothing                      #  copies an indirect's pointer)
            end
        end
    elseif w == SLOT_VALUE
        ld.gstack[p] = _word_of!(ld, ld.slot_values[i])
    elseif isAtomW(w) || _is_gcompound(w) || isTaggedIntW(w) || _is_vword(w)
        ld.gstack[p] = w                            # an atom, a compound, a small integer or (L1e e1) a value-table word: shared
    else
        isVar(w) || throw(_slot_word_error(w))
        ld.gstack[p] = makeRefG(globaliseVar!(ld, i))   # globaliseVar(k); *ARGP = *k (S13LV1)
    end
    return nothing
end

# PORT: pl-inline.h linkValI as _cell_link_lower!
# DIVERGES: with the direction rule of pl-vmi.c B_ARGVAR and H_VAR (write mode), on the WORDS (as `_cell_link!`): the variable is the slot's dereferenced global cell `q`
# or the slot itself (S13LV1: above every global cell, upstream's "k on local stack", so always bound to `p`, trailed); the tests
# `ARGP < k` (B_ARGVAR) and `k > ARGP` (H_VAR) are `p < q`, where both are global positions (never slots). An UNBOUND cell above the argument
# cell is bound (trailed below `mark_bar`, as `Trail(k, makeRefG(ARGP))`) to a reference to the argument
# cell, which is set unbound: the variable's identity — its address, standard order (pl-prims.c
# compareStandard) — is the LOWER cell. Every other case is `_cell_link!`, an attributed variable
# included (upstream's `isAttVar(*k)` branch gives `makeRefG(k)` whatever the direction); the trail
# space check disappears (the trail grows on demand).
"Store in global cell `p` what slot `i` refers to, as B_ARGVAR/H_VAR: a younger unbound cell is bound to `p`."
function _cell_link_lower!(ld::PL_local_data{T}, p::Int, i::Int)::Nothing where {T}
    @label deref
    w = ld.slots[i]
    if isRef(w)
        q = unRef(w)
        if storage(w) == STG_LOCAL                  # a reference to a slot: deRef goes on there (S13LVFOL)
            i = q
            @goto deref
        end
        while true
            c = ld.gstack[q]
            if isVar(c)
                if p < q                                # if ( ARGP < k )
                    ld.gstack[p] = word(0)              #   setVar(*ARGP)
                    _bind_const!(ld, q, makeRefG(p))    #   Trail(k, makeRefG(ARGP++))
                    return nothing
                end
                break
            elseif isRef(c)
                q = unRef(c)
            else
                break
            end
        end
    elseif isVar(w)                                     # k is the slot: ARGP < k (S13LV1)
        ld.gstack[p] = word(0)                          #   setVar(*ARGP)
        _bind_const!(ld, -i, makeRefG(p))               #   Trail(k, makeRefG(ARGP++))
        return nothing
    end
    _cell_link!(ld, p, i)
    return nothing
end

# PORT: pl-inline.h register_attvar
# DIVERGES: `gp` is a global POSITION and the chain's head `ld.attvar_attvars` one too, 0 for
# upstream's NULL (no cell lies at position 0). Its callers, `link_attvar` and `alloc_attvar`,
# are in src/pl-attvar.jl.
"Make the cell at global position `gp` the newest link of the attributed variables' chain (pl-inline.h)."
@inline function register_attvar(ld::PL_local_data, gp::Int)::Nothing
    if ld.attvar_attvars != 0                       # if ( LD->attvar.attvars )
        ld.gstack[gp] = makeRefG(ld.attvar_attvars) # *gp = makeRefG(LD->attvar.attvars)
    else
        ld.gstack[gp] = word(0)                     # setVar(*gp)
    end
    ld.attvar_attvars = gp                          # LD->attvar.attvars = gp
    return nothing
end

# PORT: pl-incl.h Mark
"A mark at the current heights of the trail and the global stack; sets `mark_bar` (pl-incl.h `Mark`)."
function Mark(ld::PL_local_data)::mark
    m = mark(length(ld.trail), ld.gTop, ld.mark_bar)
    ld.mark_bar != NO_MARK_BAR && (ld.mark_bar = ld.gTop)
    return m
end

# PORT: pl-incl.h f_hasSpace
# QUIRK, as upstream: the distance is signed and `esize` unsigned, so C converts a NEGATIVE distance
# (`here` above `top`) to a huge unsigned one, and the answer is `true`. Callers that can see
# `lTop > lMax` test that first (`ENSURE_LOCAL_SPACE`, vmi:142).
"Whether `nelem` elements of `esize` fit between `here` and `top` (pl-incl.h)."
function f_hasSpace(here::Int, top::Int, nelem::Int, esize::Int)::Bool
    return reinterpret(UInt, top - here) ÷ UInt(esize) >= UInt(nelem)
end

# PORT: pl-incl.h hasLocalSpace
# DIVERGES: `n` is in positions, where upstream's is in bytes.
"Whether `n` positions are free above `lTop` (pl-incl.h)."
hasLocalSpace(ld::PL_local_data, n::Int)::Bool = f_hasSpace(ld.lTop, ld.lMax, n, 1)

# PORT: pl-incl.h DiscardMark
"Abandon mark `m` without undoing to it: `mark_bar` back to what `m` replaced, not below the frozen bar (pl-incl.h `DiscardMark`)."
function DiscardMark(ld::PL_local_data, m::mark)::Nothing
    ld.mark_bar = max(ld.frozen_bar, m.saved_bar)   # (frozen_bar > saved_bar ? frozen_bar : saved_bar)
    return nothing
end

# PORT: pl-gvar.c freezeGlobal as freezeGlobal!
"Freeze the global stack below `gTop` (pl-gvar.c `freezeGlobal`): no undo frees it, every binding of it trailed."
function freezeGlobal!(ld::PL_local_data)::Nothing
    ld.frozen_bar = ld.mark_bar = ld.gTop          # LD->frozen_bar = LD->mark_bar = gTop
    return nothing
end

# ORIGINAL (e5): the global position word `w` references — a reference's cell, a compound's first cell, a
# value-table word's box — or 0 for a word that references none (an atom, a small integer, a free cell).
"The global position the word `w` references, 0 for none (`_release_frozen!`'s reading of a word)."
@inline function _global_pos(ld::PL_local_data, w::word)::Int
    return if isRef(w)
        unRef(w)
    elseif _is_gcompound(w)
        valPtr(w)
    elseif _is_vword(w)
        ld.vbox[valPtr(w)]
    else
        0
    end
end

# ORIGINAL (ENG2a, audit D-0411): the scan of pl-gc.c `gvars_to_term_refs` (:1109-1131), reduced to the
# highest position: every value of the table, a `b_setval` entry being the reference to its cell. A value
# made before a mark lies wholly at or below that mark's `globaltop` (the stack only grows between), so its
# first position decides. Linear in the number of global variables; no allocation (a Dict's values).
"The highest global position a global variable's value references, 0 for none (pl-gc.c `gvars_to_term_refs`)."
function _gvar_reach(ld::PL_local_data)::Int
    hi = 0
    for w in values(ld.gvar_nb_vars)
        hi = max(hi, _global_pos(ld, w))
    end
    return hi
end

# ORIGINAL (e5; audit D-0029 option (b)): the frozen region released when the OUTERMOST query ends.
# DIVERGES: upstream keeps `frozen_bar` for the thread's life (pl-gvar.c `destroyGlobalVars`) and its
# garbage collector frees a frozen ball once nothing references it; the kernel's collector (G1) keeps the frozen
# region (`ld.frozen_bar` is a root it saves and relocates, `gvars_to_term_refs`, src/pl-gcmark.jl) and frees no ball,
# so without this every throw would pin the global stack below its ball for the engine's life
# (evidence/A-0029 in the audit channel). When the outermost query has ended (`ld.query == 0`) with no
# exception pending, nothing the engine runs can reach the region: the bar is lowered to 0 and, after a
# CLOSE, `gTop` to the query's own mark `target` — but first every live term reference and every open
# foreign frame's mark is checked to point at or below `target` (raises otherwise). GOES with the collector.
# ENG2 (audit D-0435 option (a)): the live term references are what upstream's collector marks as roots
# from foreign code, pl-gc.c `mark_term_refs` (:1016-1055): the `size` references above each frame of the
# `fli_context` chain. With no query open nothing else on the local stack is live; a frame's header and a
# slot a closed frame or query left behind may still hold an old word, which is not a reference.
# DIVERGES (ENG2a, audit D-0411): global variables (pl-gvar.c, G1; design D7). Upstream's `Undo` leaves
# `gTop = max(frozen_bar, mark.globaltop)` (pl-incl.h:2250, pl-wam.c:1632) and the bar stays until
# `destroyGlobalVars` (pl-gvar.c:62-70); a ball above a global variable's value is then the collector's:
# `gvars_to_term_refs` makes every value a root and keeps the bar across the collection (pl-gc.c:1109-1163).
# The kernel releases what the collector would release for a dead ball: it scans the live values (the
# `nb_vars` table, whose `b_setval` entries reference their trailed cell; `_gvar_reach`) and keeps the
# region, returning at once, when a value reaches above `target` — or above the mark of an open foreign
# frame, which a later `Undo!` to that mark would otherwise cut through with the bar at 0 (all but frame 1,
# the one `emptyStacks` opens at global position 0 (pl-setup.c:1544), which nothing undoes). Every value
# at or below both: the region is released as above. The full collector is `garbageCollect` (src/pl-gcdriver.jl).
"Release the frozen region after the outermost query ended, its mark `m` (`close`: lower `gTop` to `m.globaltop`)."
function _release_frozen!(ld::PL_local_data, m::mark, close::Bool)::Nothing
    target = m.globaltop
    (ld.frozen_bar == 0 || ld.query != 0 || ld.exception_term != 0) && return nothing
    if ld.gvar_grefs > 0                            # a value on the global stack (LD->gvar.grefs)
        lim = target
        for f in 2:(ld.nfliframes)                  # … must survive an Undo! to an open frame's mark
            lim = min(lim, ld.fliframes[f].mark.globaltop)  # (not frame 1: emptyStacks' own, never undone)
        end
        _gvar_reach(ld) > lim && return nothing     # a live value above it: the region stays
    end
    if close && ld.gTop > target
        fr = ld.fli_context                         # live term references: none above `target`
        while fr != 0                               # (pl-gc.c mark_term_refs: each open frame's own)
            f = ld.fliframes[fr]
            for n in 0:(f.size - 1)
                r = refFliP(f.base, n)              # Word sp = refFliP(fr, 0); n-- > 0; sp++
                p = _global_pos(ld, ld.slots[r + 1])
                p > target && error(
                    "_release_frozen!: term reference $r of foreign frame $fr references global position $p above the reset target $target"
                )
            end
            fr = f.parent
        end
        for f in 1:(ld.nfliframes)                  # open foreign frames: none above `target`
            g = ld.fliframes[f].mark.globaltop
            g > target && error(
                "_release_frozen!: foreign frame $f's mark $g lies above the reset target $target"
            )
        end
    end
    ld.frozen_bar = 0
    ld.mark_bar = m.saved_bar                       # what DiscardMark(m) restores with no frozen bar
    if close && ld.gTop > target
        reclaim_attvars(ld, target)                 # (the attvar chain with it, as Undo!: AV1)
        ld.gTop = target                            # what Undo!'s max(frozen_bar, …) kept
        ld.gen_bar > target && (ld.gen_bar = target)    # (the old generation with it, as Undo!)
        _truncate_vtable!(ld)
    end
    return nothing
end

# PORT: pl-incl.h NoMark
"A mark that must never be undone to (pl-incl.h `NoMark`): a built-in's foreign frame has one."
NoMark()::mark = mark(NOT_A_MARK, 0, 0)

# PORT: pl-incl.h isRealMark
"Whether `m` was taken by `Mark`, not made by `NoMark` (pl-incl.h)."
isRealMark(m::mark)::Bool = m.trailtop != NOT_A_MARK

# PORT: pl-wam.c __do_undo as Undo!
# SYNC: 10.1.21 25ebf765d
# DIVERGES: `Undo!` is also what upstream's `Undo` macro names (pl-incl.h; pl-wam.c makes it `__do_undo`). Since L1b stage D
# it is the body WITH O_DESTRUCTIVE_ASSIGNMENT: newest first, an address entry resets its cell, a value entry steps down to its address entry and restores the old value saved on the global stack
# (`*tt->address = trailVal(p)`; `TrailAssignment!` pushes them since group F). Since TX1e a value entry for the FIRST global cell
# (`gBase` upstream, `ld.undo_list` here) calls `push_undo` BEFORE the cell is restored (pl-wam.c:1612-1613 at the pin): the undo
# goals on the list being undone are scheduled (src/pl-undo.jl). Since AV1 the attributed variables' chain is cut back to the
# new top first (`reclaim_attvars`, src/pl-wam.jl). Since e5 `frozen_bar` is kept:
# `gTop = max(frozen_bar, m.globaltop)`. Marks nest: undoing to a mark above the trail's or the global stack's top is a misuse,
# asserted; so is undoing to a `NoMark`, which upstream never does.
"Undo every binding made since mark `m`, and free the cells allocated since (pl-wam.c `__do_undo`, pl-incl.h `Undo`)."
function Undo!(ld::PL_local_data, m::mark)::Nothing
    @assert isRealMark(m) "Undo! to a NoMark"
    @assert m.trailtop <= length(ld.trail) "Undo! to a mark above the trail: marks undone out of order"
    @assert m.globaltop <= ld.gTop "Undo! to a mark above the global stack: marks undone out of order"
    while length(ld.trail) > m.trailtop        # while(--tt >= mt)
        e = pop!(ld.trail)
        if !isTrailVal(e)
            _untrail!(ld, e)                    # setVar(*p)
        else
            a = pop!(ld.trail)                  # tt--
            a == _trail_addr(ld.undo_list, TRAIL_GLOBAL) && push_undo(ld, ld.undo_list)  # if ( tt->address == gBase ) push_undo(tt->address)
            _untrail_value!(ld, a, ld.gstack[trailValP(e)])     # *tt->address = trailVal(p)
        end
    end
    ngtop = max(ld.frozen_bar, m.globaltop)     # Word ngtop = max(LD->frozen_bar, m->globaltop.as_ptr)
    reclaim_attvars(ld, ngtop)                  # reclaim_attvars(ngtop) (AV1)
    ld.gTop = ngtop                             # gTop = ngtop
    ld.gen_bar > ngtop && (ld.gen_bar = ngtop)  # if ( LD->gen_bar > ngtop ) LD->gen_bar = ngtop (V10.1.21)
    _truncate_vtable!(ld)                       # (the value table follows it: L1b stage C2)
    return nothing
end

# PORT: pl-inline.h is_signalled
# DIVERGES: the pending signals are the bits of `ld.gc.sig_pending` (src/pl-wam.jl `raiseSignal`; G1-C);
# `HAS_LD` always holds.
"Is a signal pending (pl-inline.h `is_signalled`)?"
is_signalled(ld::PL_local_data)::Bool = (@atomic :monotonic ld.gc.sig_pending) != 0

# ORIGINAL: the test `LD->signal.forced == SIGINT` of `is_signalled_unblocked` and `handleSigInt`, both Windows only; 2 is SIGINT.
"Was a pending SIGINT raised again (`LD->signal.forced == SIGINT`)?"
sigint_forced(ld::PL_local_data)::Bool = (@atomic :monotonic ld.gc.sig_forced) == 2

# PORT: pl-inline.h is_signalled_unblocked
# (pl-inline.h:712-721; THR-T1)
# DIVERGES: the local data is an argument (`ld`).
"Is a signal pending that may be handled: none in a critical region, but on Windows a forced SIGINT (pl-inline.h)?"
function is_signalled_unblocked(ld::PL_local_data)::Bool
    # DIVERGES (S13UP8): the walks over a term that ask every 32768 cells (pl-prims.c, pl-comp.c) neither allocate nor call the runtime, and
    # Julia's collector waits for each thread at a safepoint, so a collection another thread starts would stop every thread until the walk ends
    GC.safepoint()
    is_signalled(ld) || return false
    ld.critical == 0 && return true
    @static if Sys.iswindows()                      # #ifndef __unix__
        return sigint_forced(ld)
    else
        return false
    end
end
