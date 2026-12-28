# UPSTREAM: swipl-devel src/pl-op.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2024, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# THE OPERATOR TABLES (pl-op.c; since R1b): each module's table — `module_t.operators`, the
# `system` module's holding SWI's defaults (`initOperators!`) — defining an operator
# (`defOperator!`, `op/3`) and looking one up through the module's supers (`currentOperator`,
# `priorityOperator`), as the reader (R1c, R1d) and the writer (R1e) will. An operator record is
# upstream's `operator` — `type[3]` and `priority[3]` by kind — kept as a tuple with its key atom
# (src/pl-incl.jl, `module_t`).
#
# Since NF3 `current_op/3` and `$local_op/3` are upstream's NON-DETERMINISTIC foreign predicates: what they
# enumerate is `scanVisibleOperators!`'s buffer, their `FRG_*` iteration `current_op_ndet`, its state a
# record of the local data's pool (`ld.op_enums`, src/pl-incl.jl `op_enum`).
#
# A module's operators are a
# `name_table` field of its record (src/pl-incl.jl `module_t`), made with the module (a `const` field), so `initOperators!` fills the system module's, which upstream makes with
# `newOperatorTable(128)`; `newOperatorTable` below makes such a table but is not what the module's field is made with;
# `copyOperatorSymbol` and `freeOperatorSymbol` are written below as the symbol hooks of such a table (nothing calls them: the
# operators are not copied or freed per entry); `acquireModule`'s and `releaseModule`'s reference count
# of a temporary module (`current_op/3` over a Pengine's module: no temporary modules).
#
# Since S13OPCHK (11.1.0 ed5a27d60): `op_names`, the set of the names that are or were an operator of any module, which the reader and the
# writer ask before the tables.

# PORT: pl-op.c clearOperatorsModule
# SYNC: 11.1.0 534ec274c
# DIVERGES: an entry is a tuple, replaced whole (the table is read without a lock).
"Make every operator of the table of `m` inherit (pl-op.c); for `abolishModule`."
function clearOperatorsModule(gd::PL_global_data{T}, m::module_t{T})::Nothing where {T}
    PL_LOCK(gd, L_OP)
    try
        for (name, op) in collect(m.operators)
            m.operators[name] = (
                op[1], (OP_INHERIT, OP_INHERIT, OP_INHERIT),
                (Int16(-1), Int16(-1), Int16(-1))
            )
        end
    finally
        PL_UNLOCK(gd, L_OP)
    end
    return nothing
end

# PORT: pl-op.c hasOperatorsModule
# SYNC: 11.1.0 77c3148da
"Whether the table of `m` has an operator that does not inherit (pl-op.c); for `isEmptyModule`."
hasOperatorsModule(m::module_t)::Bool =
    any(op -> any(!=(OP_INHERIT), op[2]), values(m.operators))

# PORT: pl-op.c OP_INHERIT
"An operator record's type for a kind it does not define: look in the super modules (pl-op.c)."
const OP_INHERIT = 0x00

# ── operator names (pl-op.c:88-126) ────────────────────────────────────────────────────────────────
# SYNC: 11.1.0 ed5a27d60: this block and the two tests of `maybeOperatorName` (`currentOperator`, `priorityOperator`)
# Bit set of atoms that are or have been an operator in any module. A clear bit means the atom is not an operator. A set bit means it may be
# one, and the operator tables are searched. Bits are set and never cleared, so the set can be read without a lock.
# DIVERGES: upstream's index is the atom index modulo the size of the set. The callers hold the symbol, not its atom word, and finding the
# word is itself a search of a table, so the index is taken from the `hash` of the `sym_key`, the key of the operator tables themselves:
# one symbol always has one bit, and two symbols that share a bit only cost a search, as two atom indexes that are equal modulo the size.

# PORT: pl-op.c OP_NAME_BITS
"The number of bits of `op_names` (pl-op.c)."
const OP_NAME_BITS = 4096
# PORT: pl-op.c OP_NAME_WBITS
"The number of bits of a word of `op_names` (pl-op.c)."
const OP_NAME_WBITS = sizeof(UInt32) * 8

# ORIGINAL: upstream's `indexAtom(name) % OP_NAME_BITS` (see the DIVERGES above).
"The bit, from 0, of the symbol with the `sym_key` `key` in `op_names`."
@inline _operator_name_bit(key::UInt64)::Int = (hash(key) % OP_NAME_BITS) % Int

# PORT: pl-op.c addOperatorName
# DIVERGES: the database `gd` is an argument, the name its `sym_key`.
"Note that the symbol with the `sym_key` `key` is an operator in some module of `gd` (pl-op.c)."
function addOperatorName(gd::PL_global_data, key::UInt64)::Nothing
    bit = _operator_name_bit(key)
    words = gd.op_names.words
    @atomic :sequentially_consistent words[bit ÷ OP_NAME_WBITS + 1] |=
        UInt32(1) << (bit % OP_NAME_WBITS)              # ATOMIC_OR
    return nothing
end

# PORT: pl-op.c maybeOperatorName
# DIVERGES: as `addOperatorName`.
"Whether the symbol with the `sym_key` `key` may be an operator in some module of `gd`; `false`: it is none (pl-op.c)."
@inline function maybeOperatorName(gd::PL_global_data, key::UInt64)::Bool
    bit = _operator_name_bit(key)
    words = gd.op_names.words
    w = @atomic :monotonic words[bit ÷ OP_NAME_WBITS + 1]
    return (w & (UInt32(1) << (bit % OP_NAME_WBITS))) != 0
end

# PORT: pl-op.c cleanupOperators
# DIVERGES: the database `gd` is an argument.
"Empty `op_names` (pl-op.c). Called from `PL_cleanup`, after the modules and their operators are gone."
function cleanupOperators(gd::PL_global_data)::Nothing
    words = gd.op_names.words
    for i in 1:length(words)                            # memset(op_names, 0, sizeof(op_names))
        @atomic :monotonic words[i] = UInt32(0)
    end
    return nothing
end

"An operator record: its key atom, `type[3]` and `priority[3]` (pl-op.c `struct _operator`)."
const _operator{T} = Tuple{T, NTuple{3, UInt8}, NTuple{3, Int16}}

# ── the operator table's symbol hooks (pl-op.c:92-111) ─────────────────────────────────────────────
# PORT: pl-op.c copyOperatorSymbol
# DIVERGES: the record is an immutable tuple and the heap is Julia's: the `allocHeapOrHalt` is a new tuple with the same fields,
# the atom table is an argument (upstream's `PL_register_atom` has one global table); the new record is returned where upstream stores
# it through `*value`.
"A copy of the operator record `op` of the atom `name` (pl-op.c `copyOperatorSymbol`, the table's `copy_symbol` hook)."
function copyOperatorSymbol(
    atoms::atoms_t, syms::atom_symbols{T}, name::T, op::_operator{T}
)::_operator{T} where {T}
    _registered_atom_word!(atoms, syms, name)                        # PL_register_atom(name)
    return (op[1], (op[2][1], op[2][2], op[2][3]), (op[3][1], op[3][2], op[3][3]))   # *o2 = *op
end

# PORT: pl-op.c freeOperatorSymbol
# DIVERGES: the atom table is an argument; `freeHeap` is the garbage collector's.
"Free the operator record `op` of the atom `name` (pl-op.c `freeOperatorSymbol`, the table's `free_symbol` hook)."
function freeOperatorSymbol(
    atoms::atoms_t, syms::atom_symbols{T}, name::T, op::_operator{T}
)::Nothing where {T}
    PL_unregister_atom(atoms, _uncounted_atom_word!(atoms, syms, name))
    return nothing
end

# PORT: pl-op.c newOperatorTable
# DIVERGES: a `name_table` (src/pl-incl.jl) keyed by the atom's key, without the `copy_symbol` and `free_symbol` hooks (see the file header).
"An empty operator table with room for `size` entries (pl-op.c `newOperatorTable`)."
function newOperatorTable(::Type{T}, size::Int)::name_table{UInt64, _operator{T}} where {T}
    kvs = name_kvs{UInt64, _operator{T}}(nextpow(2, max(16, size)))
    t = name_table{UInt64, _operator{T}}(kvs, 0, ReentrantLock())    # TableWP t = newHTableWP(size)
    return t
end

# ── defining operators (pl-op.c) ────────────────────────────────────────────────────────────────
# PORT: pl-op.c defOperator as defOperator!
# DIVERGES: the database `gd` and the local data `ld` are arguments (the error is raised in `ld`;
# `nothing` when `force`, which raises nothing: `initOperators!` runs before any local data exists, so
# `SYSTEM_MODE` is read only when not `force`); the record is
# replaced in the table, a tuple, where upstream updates it in place. LOCK (S13MODLK): as upstream, `L_OP` is held from the search of
# the record to its store (two threads that define two types of one name lose neither), and a reader takes no lock: the table is safe
# (`lookupHTableWP`; here `name_table`) and answers a whole record. Under `L_OP` only the atom table's lock is taken.
"""
    defOperator!(gd, ld, m, name, type, priority, force) -> Bool

Define `name` as an operator of `type` and `priority` in module `m` (pl-op.c); priority 0 cancels
it, -1 inherits. Unless `force`, `,` cannot be redefined and `|` only as an infix operator of
priority 1001 or more (or 0): `permission_error(modify | create, operator, Name)`.
"""
function defOperator!(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, m::module_t{T}, name::T,
    type::UInt8, priority::Int16, force::Bool
)::Bool where {T}
    t = Int(type & OP_MASK)                                 # OP_PREFIX, ...
    @assert OP_PREFIX <= t <= OP_POSTFIX
    if !force && !SYSTEM_MODE(ld::PL_local_data{T})         # pl-op.c:147
        comma = sym_key(name) == sym_key(mk_sym(T, Symbol(",")))
        if comma || (
            sym_key(name) == sym_key(mk_sym(T, Symbol("|"))) &&
            (t != OP_INFIX || (priority < 1001 && priority != 0))
        )
            action = comma ? mk_sym(T, :modify) : mk_sym(T, :create)
            ld === nothing &&
                error("defOperator!: an unforced definition needs the local data")
            tr = PL_new_term_ref(ld)
            tr == 0 && return false
            setSlotValue!(ld, tr + 1, name)                         # PL_put_atom(t, name)
            return PL_error(ld, "", 0, "", ERR_PERMISSION, action, mk_sym(T, :operator), tr)
        end
    end
    key = sym_key(name)
    PL_LOCK(gd, L_OP)                                       # pl-op.c:162-190
    try
        op = get(m.operators, key, nothing)
        if op === nothing
            priority < 0 && return true                     # already inherited: do not change
            types = (OP_INHERIT, OP_INHERIT, OP_INHERIT)
            prios = (Int16(-1), Int16(-1), Int16(-1))
        else
            _, types, prios = op
        end
        prios = Base.setindex(prios, priority, t + 1)       # op->priority[t] = priority
        types = Base.setindex(types, priority >= 0 ? type : OP_INHERIT, t + 1)
        # a new record: PL_register_atom(name) (no local data: `initOperators!`, whose names are built-in atoms)
        op === nothing && ld !== nothing && PL_register_atom(ld, name)
        op === nothing && addOperatorName(gd, key)          # before the entry: a reader takes no lock
        m.operators[key] = (name, types, prios)
        if op === nothing                                   # addNewHTableWP(m->operators, name, op)
            names = m.operator_names
            if names === nothing                            # newOperatorTable(8); initOperators(): newOperatorTable(128)
                names = newHTable(m.index == MODULE_system(gd).index ? 128 : 8)
                m.operator_names = names
            end
            w = _uncounted_atom_word!(gd.atoms, gd.atom_symbols, name, ld)
            addHTable(names, w, w)
        end
    finally
        PL_UNLOCK(gd, L_OP)
    end
    return true
end

# ── querying operators (pl-op.c) ────────────────────────────────────────────────────────────────
# PORT: pl-op.c visibleOperator
# DIVERGES: the name is its `sym_key`; the super modules are indices into `gd`'s module table; upstream has
# no thread-local table either (only its comments name one).
"The record of `name` (its `sym_key`) that defines `kind` in module `m` or its supers, or `nothing` (pl-op.c)."
function visibleOperator(
    gd::PL_global_data{T}, m::module_t{T}, key::UInt64, kind::Int
)::Union{Nothing, _operator{T}} where {T}
    op = get(m.operators, key, nothing)
    if op !== nothing && op[2][kind + 1] != OP_INHERIT
        return op
    end
    for s in (@atomic :acquire m.supers)
        op = visibleOperator(gd, gd.modules[s], key, kind)
        op === nothing || return op
    end
    return nothing
end

# PORT: pl-op.c currentOperator
# DIVERGES: returns `(found, type, priority)`, where upstream writes them through pointers; `m`
# `nothing` is upstream's NULL (`user`).
"""
    currentOperator(gd, m, name, kind) -> (found, type, priority)

Whether `name` is an operator of `kind` (`OP_PREFIX`, `OP_INFIX`, `OP_POSTFIX`) visible from module
`m` (`user` when `nothing`), with a priority above 0, and its type and priority (pl-op.c).
"""
function currentOperator(
    gd::PL_global_data{T}, m::Union{Nothing, module_t{T}}, name::T, kind::Int
)::Tuple{Bool, UInt8, Int16} where {T}
    @assert OP_PREFIX <= kind <= OP_POSTFIX
    maybeOperatorName(gd, sym_key(name)) || return (false, 0x00, Int16(0))
    mm = m === nothing ? MODULE_user(gd) : m
    op = visibleOperator(gd, mm, sym_key(name), kind)
    if op !== nothing && op[3][kind + 1] > 0
        return (true, op[2][kind + 1], op[3][kind + 1])
    end
    return (false, 0x00, Int16(0))
end

# PORT: pl-op.c maxOp
# DIVERGES: returns `(sofar, done)`, where upstream updates `done` through a pointer.
"The highest priority of `op`'s kinds not yet in `done` (pl-op.c), and `done` with them added."
function maxOp(op::_operator{T}, done::Int, sofar::Int)::Tuple{Int, Int} where {T}
    for i in 0:2
        if (done & (1 << i)) == 0 && op[2][i + 1] != OP_INHERIT
            if op[3][i + 1] > sofar
                sofar = Int(op[3][i + 1])
            end
            done |= (1 << i)
        end
    end
    return (sofar, done)
end

# PORT: pl-op.c scanPriorityOperator
# DIVERGES: as `maxOp`, and the super modules are indices into `gd`'s table.
"The highest priority of `name` (its `sym_key`) in module `m` and its supers, kind by kind (pl-op.c)."
function scanPriorityOperator(
    gd::PL_global_data{T}, m::module_t{T}, key::UInt64, done::Int, sofar::Int
)::Tuple{Int, Int} where {T}
    if done != 0x7
        op = get(m.operators, key, nothing)
        if op !== nothing
            sofar, done = maxOp(op, done, sofar)
        end
        if done != 0x7
            for s in (@atomic :acquire m.supers)
                sofar, done = scanPriorityOperator(gd, gd.modules[s], key, done, sofar)
            end
        end
    end
    return (sofar, done)
end

# PORT: pl-op.c priorityOperator
"The highest priority `name` has as an operator of any kind, from module `m` (`user` when `nothing`), else 0 (pl-op.c)."
function priorityOperator(
    gd::PL_global_data{T}, m::Union{Nothing, module_t{T}}, name::T
)::Int where {T}
    maybeOperatorName(gd, sym_key(name)) || return 0
    mm = m === nothing ? MODULE_user(gd) : m
    return scanPriorityOperator(gd, mm, sym_key(name), 0, 0)[1]
end

# ── the Prolog binding (pl-op.c) ────────────────────────────────────────────────────────────────
# PORT: pl-op.c atomToOperatorType
# DIVERGES: the term type `T` is passed, as `operatorTypeToAtom`'s is: an atom's own type may be a
# subtype of it (the conformance suite's alternative term types), which cannot make the type names.
"The operator type the atom `atom` names (`fx`, …, `yfx`), else 0 (pl-op.c)."
function atomToOperatorType(::Type{T}, atom::T)::UInt8 where {T}
    kind(atom) === SYM || return 0x00
    k = sym_key(atom)
    k == sym_key(mk_sym(T, :fx)) && return OP_FX
    k == sym_key(mk_sym(T, :fy)) && return OP_FY
    k == sym_key(mk_sym(T, :xfx)) && return OP_XFX
    k == sym_key(mk_sym(T, :xfy)) && return OP_XFY
    k == sym_key(mk_sym(T, :yfx)) && return OP_YFX
    k == sym_key(mk_sym(T, :yf)) && return OP_YF
    k == sym_key(mk_sym(T, :xf)) && return OP_XF
    return 0x00
end

# PORT: pl-op.c operatorTypeToAtom
# DIVERGES: `nothing` for upstream's NULL_ATOM (type 0).
"The atom naming operator type `type` (pl-op.c)."
function operatorTypeToAtom(::Type{T}, type::UInt8)::Union{Nothing, T} where {T}
    i = Int(type >> 4)
    i == 0 && return nothing
    return mk_sym(T, (:fx, :fy, :xf, :yf, :xfx, :xfy, :yfx)[i])
end

# PORT: pl-op.c op as pl_op3_va
# (PRED_IMPL("op", 3, op, PL_FA_TRANSPARENT|PL_FA_ISO))
# DIVERGES: the module is `MODULE_parse` (src/pl-modul.jl): the source module while loading, else the typein
# module; modules are indices into the database's table.
"`op/3` (pl-op.c): define operators in `user`, or in the module the name is qualified with."
function pl_op3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    gd = _query_gd(ld)
    m = MODULE_parse(ld)
    pri, type, name = A1, A2, A3
    ok, m = PL_strip_module(gd, ld, name, m, name)
    ok || return FFALSE
    if m == MODULE_system(gd).index
        t = PL_new_term_ref(ld)
        a = PL_new_term_ref(ld)
        (t == 0 || a == 0) && return FFALSE
        PL_put_atom(ld, a, gd.modules[m].atom)             # PL_put_atom(a, m->name)
        PL_cons_functor(ld, t, _err_functor(ld, :(:), 2), a, name)  # (t, FUNCTOR_colon2, a, name)
        PL_error(
            ld, "", 0, "system operators are protected", ERR_PERMISSION,
            mk_sym(T, :redefine),
            mk_sym(T, :operator), t
        )
        return FFALSE
    end
    tp = PL_get_atom_ex(ld, type)
    tp === nothing && return FFALSE
    p = PL_get_integer_ex(ld, pri)
    p === nothing && return FFALSE
    if !((p >= 0 && p <= OP_MAXPRIORITY) || (p == -1 && m != MODULE_user(gd).index))
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :operator_priority), pri)
        return FFALSE
    end
    t = atomToOperatorType(T, tp)
    if t == 0
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :operator_specifier), type)
        return FFALSE
    end
    nm = PL_get_atom(ld, name)
    if nm !== nothing
        return defOperator!(gd, ld, gd.modules[m], nm, t, Int16(p), false) ? FTRUE : FFALSE
    else
        l = PL_copy_term_ref(ld, name)
        e = PL_new_term_ref(ld)
        while PL_get_list_ex(ld, l, e, l)
            nm = PL_get_atom(ld, e)
            if nm === nothing
                PL_error(ld, ERR_TYPE, mk_sym(T, :atom), e)
                return FFALSE
            end
            defOperator!(gd, ld, gd.modules[m], nm, t, Int16(p), false) || return FFALSE
        end
        PL_get_nil_ex(ld, l) || return FFALSE
    end
    return FTRUE
end

# ── what current_op/3 enumerates (pl-op.c) ──────────────────────────────────────────────────────
# PORT: pl-op.c addOpToBuffer as addOpToBuffer!
# DIVERGES: the buffer is a vector of `(name, type, priority)`, upstream's `opdef`s.
"Add the operator `name`/`type`/`priority` to `b` unless one of its name and kind is there (pl-op.c)."
function addOpToBuffer!(
    b::Vector{Tuple{T, UInt8, Int16}}, name::T, type::UInt8, priority::Int16
)::Nothing where {T}
    for (n, ty, _) in b
        sym_key(n) == sym_key(name) && (ty & OP_MASK) == (type & OP_MASK) && return nothing
    end
    push!(b, (name, type, priority))
    return nothing
end

# PORT: pl-op.c addOpsFromTable as addOpsFromTable!
# The pin cbf4e189 plus upstream fix 1772f4062 (BP2, a named backport): no priority parameter — the priority is
# matched when `current_op/3` enumerates, so an operator hidden by a local definition stays hidden.
# DIVERGES: the name `nothing` is upstream's NULL_ATOM (any name); the module is the argument: `m.operator_names` gives the walk its
# order, `m.operators` the record of a name.
"Add the operators of the table of `m` matching `name` and `type` (0: any) to `b` (pl-op.c)."
function addOpsFromTable!(
    gd::PL_global_data{T}, m::module_t{T}, name::Union{Nothing, T}, type::UInt8,
    b::Vector{Tuple{T, UInt8, Int16}}
)::Nothing where {T}
    names = m.operator_names
    names === nothing && return nothing
    e = newTableEnum(names)
    while true
        found, tk, _ = advanceTableEnum(e)
        found || break
        nm = atomSymbol(gd.atom_symbols, indexAtom(tk))
        nm === nothing && continue
        if name === nothing || sym_key(nm) == sym_key(name)
            op = get(m.operators, sym_key(nm), nothing)
            op === nothing && continue                      # taken out by `_traditional_syntax!`
            if type != 0
                kd = Int(type & OP_MASK)
                @assert OP_PREFIX <= kd <= OP_POSTFIX
                (op[3][kd + 1] < 0 || (op[2][kd + 1] & OP_MASK) != (type & OP_MASK)) &&
                    continue
                addOpToBuffer!(b, nm, op[2][kd + 1], op[3][kd + 1])
            else
                for kd in OP_PREFIX:OP_POSTFIX
                    op[3][kd + 1] < 0 && continue
                    addOpToBuffer!(b, nm, op[2][kd + 1], op[3][kd + 1])
                end
            end
        end
    end
    freeTableEnum(e)
    return nothing
end

# PORT: pl-op.c scanVisibleOperators as scanVisibleOperators!
# The pin cbf4e189 plus upstream fix 1772f4062 (BP2, a named backport): no priority parameter.
# DIVERGES: the super modules are indices into `gd`'s module table.
"Add the operators visible from module `m` (with `inherit`, through its supers) matching the pattern to `b` (pl-op.c)."
function scanVisibleOperators!(
    gd::PL_global_data{T}, m::module_t{T}, name::Union{Nothing, T}, type::UInt8,
    b::Vector{Tuple{T, UInt8, Int16}}, inherit::Bool
)::Nothing where {T}
    addOpsFromTable!(gd, m, name, type, b)              # if ( m->operators )
    if inherit
        for s in (@atomic :acquire m.supers)
            scanVisibleOperators!(gd, gd.modules[s], name, type, b, inherit)
        end
    end
    return nothing
end

# ── current_op/3 and '$local_op'/3 (pl-op.c; NF3) ───────────────────────────────────────────────
# PORT: pl-op.c current_op as current_op_ndet
# DIVERGES: named `current_op_ndet` (the predicate is `pl_current_op3_va`). The state is a record of
# `ld.op_enums` (`op_enum`, design D3), its index the `REDO_PTR` context (`PL_retry_address`);
# `nm == NULL_ATOM` is `nothing`; the module is the record; the buffer is emptied (and kept) where
# upstream `discardBuffer`s. The foreign frame `fid` is CLOSED before every return, where upstream
# returns with it open for the VM to drop: no frame outlives the call, as in clause/2 (src/pl-comp.jl);
# closing keeps the bindings, as the VM's drop does. Upstream does not test
# `PL_open_foreign_frame`'s result; here a frame that cannot be opened (the local stack is full, the
# exception raised) fails after freeing the state.
# ORDER (S13ORDER2): upstream's, from a table of the same size, hash and keys (`module_t.operator_names`). It is the same order as far as the
# atoms have upstream's numbers: the built-in ones do; an atom made while the boot files or a program are read may not, so an operator
# of that name may come at another place.
"""
    current_op_ndet(ld, m, inherit, prec, type, name, h) -> foreign_t

The enumeration under `current_op/3` (`inherit`) and `\$local_op/3` (pl-op.c `current_op()`): the first
call checks the arguments and collects the matching operators of module `m` (and, with `inherit`, its
supers); each answer unifies the next of them; the state is freed at the last answer, on failure and
at `FRG_CUTTED`.
"""
function current_op_ndet(
    ld::PL_local_data{T}, m::module_t{T}, inherit::Bool, prec::term_t, type::term_t,
    name::term_t, h::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    pool = ld.op_enums
    k = 0                                                   # (the state's index)

    ctl = PL_foreign_control(h)
    if ctl == FRG_FIRST_CALL
        # atom_t a, nm: NULL_ATOM is any name; int t: 0 is any type
        if PL_is_variable(ld, name)
            nm = nothing
        else
            nm = PL_get_atom_ex(ld, name)
            nm === nothing && return FFALSE
        end

        if !PL_is_variable(ld, prec)                        # matched when enumerating
            pv = PL_get_integer_ex(ld, prec)
            pv === nothing && return FFALSE
            if !(pv > 0 && pv <= 1200)
                PL_domain_error(ld, "operator_priority", prec)
                return FFALSE
            end
        end

        t = 0x00
        if !PL_is_variable(ld, type)
            a = PL_get_atom_ex(ld, type)
            a === nothing && return FFALSE
            t = atomToOperatorType(T, a)
            if t == 0x00
                PL_error(ld, ERR_DOMAIN, mk_sym(T, :operator_specifier), type)
                return FFALSE
            end
        end

        k = alloc_foreign_state!(pool)                      # allocHeapOrHalt(sizeof(*e))
        e = pool.states[k]
        empty!(e.buffer)                                    # initBuffer(b)
        e.index = 0
        scanVisibleOperators!(gd, m, nm, t, e.buffer, inherit)
    elseif ctl == FRG_REDO
        k = PL_foreign_context_address(h)                   # e = ForeignContextPtr(h)
        e = pool.states[k]
    elseif ctl == FRG_CUTTED
        k = PL_foreign_context_address(h)                   # e = ForeignContextPtr(h)

        if k != 0                                           # if ( e )
            empty!(pool.states[k].buffer)                   # discardBuffer(&e->buffer)
            free_foreign_state!(pool, k)                    # freeHeap(e, sizeof(*e)): FRG_CUTTED
        end

        return FTRUE
    else
        @assert false "current_op/3: control $ctl"
        return FFALSE
    end

    fid = PL_open_foreign_frame(ld)
    if fid == 0
        empty!(e.buffer)
        free_foreign_state!(pool, k)
        return FFALSE
    end
    b = e.buffer
    mx = length(b)                                          # mx = entriesBuffer(b, opdef)
    while e.index < mx                                      # for(; e->index++ < mx; match++)
        match = b[e.index + 1]                              # match = baseBuffer(b, opdef) + e->index
        e.index += 1
        match[3] == 0 && continue                           # canceled operator

        if PL_unify_atom(ld, name, match[1]) &&
            PL_unify_integer(ld, prec, Int(match[3])) &&
            PL_unify_atom(ld, type, operatorTypeToAtom(T, match[2])::T)
            if e.index == mx
                empty!(b)                                   # discardBuffer(&e->buffer)
                free_foreign_state!(pool, k)                # freeHeap(e, sizeof(*e)): the last answer
                PL_close_foreign_frame(ld, fid)
                return FTRUE
            end
            PL_close_foreign_frame(ld, fid)
            return PL_retry_address(k)                      # ForeignRedoPtr(e)
        end

        PL_rewind_foreign_frame(ld, fid)
    end

    empty!(b)                                               # discardBuffer(&e->buffer)
    free_foreign_state!(pool, k)                            # freeHeap(e, sizeof(*e)): no more answers
    PL_close_foreign_frame(ld, fid)
    return FFALSE
end

# PORT: pl-op.c get_op_module
# DIVERGES: returns `(ok, m)`, where upstream writes `*m` through a pointer; `name` (a fresh term
# reference) is linked to the stripped term with `_slot_link_loc!` (`*valTermRef(name) = w`, `w =
# linkValG(p)`). A temporary module gets a reference (`acquireModule`), which `current_op/3` gives back.
"The module `A3`'s qualifier names, `m` when it has none or none exists, and its plain term put into `name` (pl-op.c)."
function get_op_module(
    gd::PL_global_data{T}, ld::PL_local_data{T}, a3::term_t, name::term_t, m::module_t{T}
)::Tuple{Bool, module_t{T}} where {T}
    ok, rc, mname = stripModuleName_cells(ld, -(a3 + 1))     # stripModuleName(valTermRef(a3), &mname)
    ok || return (false, m)
    _slot_link_loc!(ld, name + 1, rc)                       # *valTermRef(name) = w
    if mname != 0
        msym = _atom_value(ld, mname)
        m.name == sym_key(msym) && return (true, m)         # if ( *m && (*m)->name == mname )
        mm = acquireModule(gd, msym)                        # *m = acquireModule(mname)
        m = mm === nothing ? MODULE_user(gd) : mm           # else *m = MODULE_user
    end
    return (true, m)
end

# PORT: pl-op.c current_op as pl_current_op3_va
# (PRED_IMPL("current_op", 3, current_op, PL_FA_NONDETERMINISTIC|PL_FA_TRANSPARENT|PL_FA_ISO))
"`current_op(?Precedence, ?Type, ?Name)` (pl-op.c): the operators visible from the module, one per answer."
function pl_current_op3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    gd = _query_gd(ld)
    mp = gd.modules[MODULE_parse(ld)]                       # the source module while loading, else the typein module
    m = mp
    name = A3

    if PL_foreign_control(PL__ctx) != FRG_CUTTED
        name = PL_new_term_ref(ld)
        name == 0 && return FFALSE
        ok, m = get_op_module(gd, ld, A3, name, m)
        ok || return FFALSE
    end

    rc = current_op_ndet(ld, m, true, A1, A2, name, PL__ctx)          # inherit = true
    m === mp || releaseModule(gd, ld, m)
    return rc
end

# PORT: pl-op.c local_op as pl_local_op3_va
# (PRED_IMPL("$local_op", 3, local_op, PL_FA_NONDETERMINISTIC|PL_FA_TRANSPARENT))
"`'\$local_op'(?Precedence, ?Type, ?Name)` (pl-op.c): as `current_op/3`, but only the operators the module defines itself."
function pl_local_op3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    gd = _query_gd(ld)
    m = MODULE_user(gd)                                     # Module m = MODULE_user
    name = A3

    if PL_foreign_control(PL__ctx) != FRG_CUTTED
        name = PL_new_term_ref(ld)
        name == 0 && return FFALSE
        ok, m = get_op_module(gd, ld, A3, name, m)
        ok || return FFALSE
    end

    return current_op_ndet(ld, m, false, A1, A2, name, PL__ctx)       # inherit = false
end

# ── initialising the operators (pl-op.c) ────────────────────────────────────────────────────────
# PORT: pl-op.c operators
"SWI-Prolog's default operators (pl-op.c `operators[]`): `(name, type, priority)`."
const operators = (
    ("*", OP_YFX, 400), ("+", OP_FY, 200), ("+", OP_YFX, 500), (",", OP_XFY, 1000),
    ("-", OP_FY, 200), ("-", OP_YFX, 500), ("-->", OP_XFX, 1200), ("->", OP_XFY, 1050),
    ("*->", OP_XFY, 1050), ("/", OP_YFX, 400), ("//", OP_YFX, 400), ("div", OP_YFX, 400),
    ("rdiv", OP_YFX, 400), ("/\\", OP_YFX, 500), (":", OP_XFY, 600), (":-", OP_FX, 1200),
    (":-", OP_XFX, 1200), ("=>", OP_XFX, 1200), ("==>", OP_XFX, 1200), (";", OP_XFY, 1100),
    ("|", OP_XFY, 1105), ("<", OP_XFX, 700), ("<<", OP_YFX, 400), ("=", OP_XFX, 700),
    ("=..", OP_XFX, 700), ("=:=", OP_XFX, 700), ("=<", OP_XFX, 700), (">=", OP_XFX, 700),
    ("==", OP_XFX, 700), ("=\\=", OP_XFX, 700), (">:<", OP_XFX, 700), (":<", OP_XFX, 700),
    (">", OP_XFX, 700), (">>", OP_YFX, 400), ("?-", OP_FX, 1200), ("@<", OP_XFX, 700),
    ("@=<", OP_XFX, 700), ("@>", OP_XFX, 700), ("@>=", OP_XFX, 700), ("\\", OP_FY, 200),
    ("\\+", OP_FY, 900), ("\\/", OP_YFX, 500), ("\\=", OP_XFX, 700), ("\\==", OP_XFX, 700),
    ("=@=", OP_XFX, 700), ("\\=@=", OP_XFX, 700), ("^", OP_XFY, 200), ("**", OP_XFX, 200),
    ("discontiguous", OP_FX, 1150), ("dynamic", OP_FX, 1150), ("volatile", OP_FX, 1150),
    ("thread_local", OP_FX, 1150), ("initialization", OP_FX, 1150),
    ("thread_initialization", OP_FX, 1150), ("is", OP_XFX, 700), ("as", OP_XFX, 700),
    ("mod", OP_YFX, 400), ("rem", OP_YFX, 400), ("module_transparent", OP_FX, 1150),
    ("multifile", OP_FX, 1150), ("meta_predicate", OP_FX, 1150), ("public", OP_FX, 1150),
    ("table", OP_FX, 1150), ("xor", OP_YFX, 400)
)

# PORT: pl-op.c initOperators as initOperators!
# DIVERGES: the database `gd` is an argument; the definitions are forced, so they need no local
# data. The table is the system module's, created with it (src/pl-modul.jl).
"Define SWI-Prolog's default operators in the `system` module of the database `gd` (pl-op.c)."
function initOperators!(gd::PL_global_data{T})::Nothing where {T}
    sys = MODULE_system(gd)
    for (name, type, priority) in operators
        defOperator!(gd, nothing, sys, mk_sym(T, Symbol(name)), type, Int16(priority), true)
    end
    if !gd.options.traditional
        defOperator!(gd, nothing, sys, mk_sym(T, Symbol(".")), OP_YFX, Int16(100), true)
        defOperator!(gd, nothing, sys, mk_sym(T, Symbol(":=")), OP_XFX, Int16(800), true)
    end
    return nothing
end

# PORT: pl-op.c BeginPredDefs as PL_predicates_from_op
# DIVERGES: all three entries, in upstream's order; `PRED_DEF` ors in `PL_FA_VARARGS`.
"pl-op.c's registration table (`BeginPredDefs(op)`)."
const PL_predicates_from_op = (
    PL_extension("op", 3, pl_op3_va, PL_FA_TRANSPARENT | PL_FA_ISO | PL_FA_VARARGS),
    PL_extension(
        "current_op", 3, pl_current_op3_va,
        PL_FA_NONDETERMINISTIC | PL_FA_TRANSPARENT | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension(
        "\$local_op", 3, pl_local_op3_va,
        PL_FA_NONDETERMINISTIC | PL_FA_TRANSPARENT | PL_FA_VARARGS
    )
)
