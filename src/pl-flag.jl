# UPSTREAM: swipl-devel src/pl-flag.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# What the kernel takes from SWI-Prolog's flag database (pl-flag.c, owner FL1): `get_flag/2` and `set_flag/2`, the two
# built-ins `flag/3` (boot/syspred.pl) is written over, and the table they read: `GD->flags.table`, a hash table of
# the key's word to a `struct flag`, here `gd.flags_table` (src/pl-global.jl) of `flag{T}` (src/pl-incl.jl).
#
# NOT PORTED: `initFlags` and `cleanupFlags` (the table is made empty by the database's constructor, src/pl-setup.jl, and
# dies with it);
# `current_flag/1` is ported below (`pl_current_flag`, a `FRG` entry of pl-ext.c:173, registered in `foreigns` of src/pl-ext.jl).
# `freeFlagSymbol` (the table's `free_symbol` hook) is written (TAIL5) as a function `cleanupFlags` calls on every entry.
# DIVERGES (file-wide): the table is a `Dict`, so the reads upstream makes of its lock-free table (`lookupFlag`, `current_flag/1`)
# take L_FLAG too; the value of a flag is read and written under L_FLAG as upstream does.
# Source at af9e2e7e (swipl 10.1.21 development) differs in two places, neither ported: `lookupFlag` also makes a
# functor key permanent (`else if ( isFunctor(key) ) permanentFunctor((functor_t)key)`: the kernel has no functor GC),
# and `set_flag/2` raises `int_range_error(value, ATOM_int64_t, false)` for a big integer where the pin raises
# `representation_error(int64_t)`.

# PORT: pl-flag.c freeFlagSymbol
# DIVERGES: the flag table is a `Dict` (`gd.flags_table`, src/pl-global.jl), which has no `free_symbol` slot: upstream installs this
# function after `newHTableWP(FLAGHASHSIZE)` (`GD->flags.table->free_symbol = freeFlagSymbol`, in `initFlags`) and `destroyHTableWP` calls it;
# the Julia `Table` (src/os/pl-table.jl `newHTable`) fixes a hook when it is made, and the flag table is not one, so `cleanupFlags` calls
# it on every entry itself (as `cleanupSourceFiles!` does `freeSymbolSourceFile`). The key (`name`) is unused upstream too; the value is
# the `flag` itself (`val2ptr(value)`); `freeHeap(f, sizeof(*f))` is left out (the GC owns the record).
"The `free_symbol` hook of the flag table: give back what the flag `f` holds (pl-flag.c); the record itself is the GC's."
function freeFlagSymbol(name::word, f::flag{T})::Nothing where {T}
    freeFlagValue(f)                                    # freeFlagValue(f); freeHeap(f, sizeof(*f)) is the GC's
    return nothing
end

# PORT: pl-flag.c initFlags
# DIVERGES: the table is made by the database's constructor (`flags_table`, src/pl-setup.jl: `newHTableWP(FLAGHASHSIZE)`, with no
# `free_symbol` hook: `freeFlagValue` is called by `cleanupFlags` itself); the function leaves it empty.
"Make the flag table empty, as `initFlags` leaves it (pl-flag.c)."
function initFlags(gd::PL_global_data{T})::Nothing where {T}
    empty!(gd.flags_table)                              # GD->flags.table = newHTableWP(FLAGHASHSIZE)
    empty!(gd.flags_order)                              # (the order of its keys, src/pl-global.jl)
    return nothing
end

# PORT: pl-flag.c cleanupFlags
# DIVERGES: the table object stays (the field is `const`), and is emptied: `destroyHTableWP` runs `free_symbol` (`freeFlagSymbol`)
# on every flag, here `freeFlagSymbol` is called on every flag and then the `empty!`; upstream's NULL table is an empty one.
"Free the flag table: every flag's value is freed and the table is empty (pl-flag.c)."
function cleanupFlags(gd::PL_global_data{T})::Nothing where {T}
    for (k, f) in gd.flags_table                        # destroyHTableWP(t): free_symbol on every entry
        freeFlagSymbol(k, f)
    end
    empty!(gd.flags_table)                              # GD->flags.table = NULL
    empty!(gd.flags_order)                              # (the order of its keys)
    return nothing
end

# PORT: pl-flag.c freeFlagValue
# DIVERGES: `ld` is an argument (the atom counts); `cleanupFlags` passes none: the database's atoms die with its flags.
"Give back what the value of the flag `f` holds (pl-flag.c): the reference of an atom value."
function freeFlagValue(f::flag{T}, ld::L=nothing)::Nothing where {T, L}
    if ld !== nothing && f.type == FLG_ATOM
        PL_unregister_atom(ld, f.a)
    end
    return nothing
end

# PORT: pl-flag.c lookupFlag as lookupFlagEntry
# DIVERGES: the database is the argument (`GD->flags.table`); named apart from pl-prologflag.c's `lookupFlag`
# (src/os/pl-prologflag.jl), which has the same signature on the Prolog flags; a new flag's atom value is `none`
# (upstream leaves the union at 0, the integer, which is the type of the new flag); the
# look-up and `addHTableWP` are one step under L_FLAG, where upstream's table adds atomically and hands back the flag that won.
"The `flag` of the key word `key`, made with the integer value 0 when there is none (pl-flag.c `lookupFlag`)."
function lookupFlagEntry(gd::PL_global_data{T}, key::word)::flag{T} where {T}
    PL_LOCK(gd, L_FLAG)
    try
        of = get(gd.flags_table, key, nothing)          # lookupHTableWP(GD->flags.table, key)
        of === nothing || return of
        f = flag{T}(key, FLG_INTEGER, mk_sym(T, :none), Int64(0), 0.0)  # f->key = key; type = FLG_INTEGER; value.i = 0
        isAtomW(key) && PL_register_atom(gd.atoms, key)  # if ( isAtom(key) ) PL_register_atom(word2atom(key))
        gd.flags_table[key] = f                         # addHTableWP(GD->flags.table, key, f)
        registry_add!(gd.flags_order, key)              # (the order `current_flag/1` enumerates, read without a lock)
        return f
    finally
        PL_UNLOCK(gd, L_FLAG)
    end
end

# PORT: pl-flag.c get_flag as pl_get_flag2_va
# (PRED_IMPL("get_flag", 2, get_flag, 0), pl-flag.c at the pin 18168e62; unchanged at af9e2e7e)
"`get_flag(+Key, -Value)`: the value of the flag `Key`, 0 when it has none yet (pl-flag.c)."
function pl_get_flag2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    name = PL__t0                                       # term_t name  = A1
    value = PL__t0 + 1                                  # term_t value = A2

    key = getKeyEx(ld, name)                            # if ( !getKeyEx(name, &key) ) return false
    key === nothing && return FFALSE
    f = lookupFlagEntry(gd, key)                        # f = lookupFlag(key)
    PL_LOCK(gd, L_FLAG)                                 # pl-flag.c:132
    try
        rc = if f.type == FLG_ATOM
            PL_unify_atom(ld, value, f.a)               # PL_unify_atom(value, f->value.a)
        elseif f.type == FLG_INTEGER
            PL_unify_int64(ld, value, f.i)              # PL_unify_int64(value, f->value.i)
        else
            @assert f.type == FLG_FLOAT                 # default: rc = false; assert(0)
            PL_unify_float(ld, value, f.f)              # PL_unify_float(value, f->value.f)
        end
        return rc ? FTRUE : FFALSE
    finally
        PL_UNLOCK(gd, L_FLAG)                           # pl-flag.c:147
    end
end

# PORT: pl-flag.c set_flag as pl_set_flag2_va
# (PRED_IMPL("set_flag", 2, set_flag, 0), pl-flag.c at the pin 18168e62; af9e2e7e: see the file's comment)
# DIVERGES: see the file's comment; a new atom
# is registered before the old one is given back; `PL_error(NULL, 0, NULL, ...)` is
# `PL_error(ld, ERR_REPRESENTATION, int64_t)`, whose context names no predicate; the number arms are `_set_flag_number`, over
# the pooled number `n` the C function holds as a local.
"`set_flag(+Key, +Value)`: set the flag `Key` to an atom, an integer (in the `int64_t` range) or a float (pl-flag.c)."
function pl_set_flag2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    name = PL__t0                                       # term_t name  = A1
    value = PL__t0 + 1                                  # term_t value = A2

    key = getKeyEx(ld, name)                            # if ( !getKeyEx(name, &key) ) return false
    key === nothing && return FFALSE
    f = lookupFlagEntry(gd, key)                        # f = lookupFlag(key)

    a = PL_get_atom(ld, value)                          # PL_get_atom(value, &a)
    if a !== nothing
        PL_LOCK(gd, L_FLAG)                             # pl-flag.c:169
        try
            PL_register_atom(ld, a)                     # (upstream: after `f->value.a = a`)
            freeFlagValue(f, ld)
            f.type = FLG_ATOM                           # f->type = FLG_ATOM
            f.a = a
        finally
            PL_UNLOCK(gd, L_FLAG)                       # pl-flag.c:174
        end
        return FTRUE
    end
    n = _number_alloc!(ld)                              # number n
    rc = _set_flag_number(ld, f, value, n)
    _number_free!(ld, 1)                                # n is released once, here
    return rc ? FTRUE : FFALSE
end

# PORT: pl-flag.c set_flag as _set_flag_number
# DIVERGES: the `else if ( PL_get_number(value, &n) )` and the `type_error:` arms of upstream's `set_flag`, over the pooled number
# `n` of the caller. The kernel's `V_INTEGER` holds every `Int64` (src/pl-gmp.jl) where the C `V_INTEGER` is the tagged range
# (`PLMINTAGGEDINT..PLMAXTAGGEDINT`, +-2^55, 8 mask bits), the rest being `V_MPZ`: an `Int64` outside the tagged range takes the `V_MPZ` arm
# (`representation_error(int64_t)`, the answer at 2^55, -2^55-1 and the `Int64` limits).
"The number and error arms of `set_flag/2` on the flag `f` and the pooled number `n` (pl-flag.c)."
function _set_flag_number(
    ld::PL_local_data{T}, f::flag{T}, value::term_t, n::number
)::Bool where {T}
    if PL_get_number(ld, value, n)                      # else if ( PL_get_number(value, &n) )
        if n.type === V_INTEGER && PLMINTAGGEDINT <= n.i <= PLMAXTAGGEDINT  # case V_INTEGER: (the tagged range)
            gd = _query_gd(ld)
            PL_LOCK(gd, L_FLAG)                         # pl-flag.c:179
            try
                freeFlagValue(f, ld)
                f.type = FLG_INTEGER                    # f->type = FLG_INTEGER
                f.i = n.i                               # f->value.i = n.value.i
            finally
                PL_UNLOCK(gd, L_FLAG)                   # pl-flag.c:183
            end
            return true
        elseif n.type === V_MPZ || n.type === V_INTEGER  # case V_MPZ: (an Int64 beyond the tagged range is V_MPZ upstream)
            return PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :int64_t))
        elseif n.type === V_FLOAT                       # case V_FLOAT:
            gd = _query_gd(ld)
            PL_LOCK(gd, L_FLAG)                         # pl-flag.c:193
            try
                freeFlagValue(f, ld)
                f.type = FLG_FLOAT                      # f->type = FLG_FLOAT
                f.f = n.f                               # f->value.f = n.value.f
            finally
                PL_UNLOCK(gd, L_FLAG)                   # pl-flag.c:197
            end
            return true
        end                                             # V_MPQ and default: goto type_error
    end
    return PL_error(ld, "flag", 3, "", ERR_TYPE, mk_sym(T, :flag_value), value)  # type_error:
end

# ORIGINAL (S13DICTLK): `lookupHTableWP(GD->flags.table, key)` of `current_flag/1`, which upstream makes without a lock.
"The `flag` of the key word `key`, or `nothing`."
function _lookup_flag(gd::PL_global_data{T}, key::word)::Union{Nothing, flag{T}} where {T}
    PL_LOCK(gd, L_FLAG)
    try
        return get(gd.flags_table, key, nothing)
    finally
        PL_UNLOCK(gd, L_FLAG)
    end
end

# PORT: pl-flag.c pl_current_flag
# (FRG("current_flag", 1, pl_current_flag, NDET), pl-ext.c:173: a `foreigns[]` entry, not a `PRED_IMPL`; registered in `foreigns`
# of src/pl-ext.jl, between garbage_collect_clauses/0 and read/2, at upstream's place)
# DIVERGES: the enumeration state is the next index in `gd.flags_order` (the keys in the order their flags were made), handed
# back as an integer (`PL_retry`, upstream: a `TableEnum`, `ForeignRedoPtr`), so a cut has nothing to free; upstream walks
# the hash table in its own order, so the order of the answers differs and a flag made between two answers is visited when
# the enumeration reaches it. `PL_FA_NONDETERMINISTIC` is the whole flag set (no `PL_FA_VARARGS`: an FRG entry takes the
# arguments, then the context). As in the C there is no foreign frame: an unbound `k` takes `unifyKey` always.
"`current_flag(?Key)`: `Key` is a key of the flag table, the keys enumerated when it is unbound (pl-flag.c)."
function pl_current_flag(
    ld::PL_local_data{T}, k::term_t, ctx::control_t{T}
)::foreign_t where {T}
    ctl = PL_foreign_control(ctx)
    if ctl == FRG_CUTTED                                # e = ForeignContextPtr(h); freeTableEnum(e); return true
        return FTRUE
    end
    gd = _query_gd(ld)
    e = 1
    if ctl == FRG_FIRST_CALL
        if !PL_is_variable(ld, k)                       # if ( PL_is_variable(k) ) e = newTableEnumWP(GD->flags.table)
            key = getKeyEx(ld, k)
            (key !== nothing && _lookup_flag(gd, key) !== nothing) && return FTRUE   # lookupHTableWP(GD->flags.table, key)
            return FFALSE
        end
    else                                                # FRG_REDO: e = ForeignContextPtr(h)
        e = PL_foreign_context(ctx)
    end

    while e <= length(gd.flags_order)                   # while( advanceTableEnum(e, NULL, &v) )
        f = _lookup_flag(gd, gd.flags_order[e])::flag{T}
        e += 1
        unifyKey(ld, k, f.key) || continue              # if ( !unifyKey(k, f->key) ) continue
        return PL_retry(e)                              # ForeignRedoPtr(e)
    end
    return FFALSE                                       # freeTableEnum(e); return false
end

# PORT: pl-flag.c BeginPredDefs as PL_predicates_from_flag
# DIVERGES: `PRED_DEF` ors in `PL_FA_VARARGS`.
"pl-flag.c's registration table (`BeginPredDefs(flag)`): `get_flag/2` and `set_flag/2`."
const PL_predicates_from_flag = (
    PL_extension("get_flag", 2, pl_get_flag2_va, PL_FA_VARARGS),
    PL_extension("set_flag", 2, pl_set_flag2_va, PL_FA_VARARGS)
)
