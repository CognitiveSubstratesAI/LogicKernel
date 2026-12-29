# UPSTREAM: swipl-devel src/os/pl-prologflag.c @ b610936f1d70
# UPSTREAM: swipl-devel src/os/pl-prologflag.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-atom.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-fli.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-incl.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-index.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-read.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-tabling.c @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-prologflag.c: flags validate_api and the tabling restraint flags ported, 1412ce49 ported; pl-incl.h: access-only (d755bdc4) ported; ATOM_RESERVE_BATCH is pl-incl.jl:460 (commit 5); the PLFLAG_EPILOG comma is no value; pl-read.c: access-only (d755bdc4) and the ported backport 7f8024cc; pl-tabling.c: the bodies are text-identical at the pin, the rest is written since (src/pl-tabling.jl). Also re-cited: pl-fli.c: access-only (d755bdc4), the validate_api flag ported; PL_get_arg_values, PL_get_list_slice and the validateAPI gate are in src/pl-fli.jl.
# PROLOG FLAGS (pl-prologflag.c). Since R1e's write_term/2,3: `setBackQuotes` and (read_term_from_atom/3)
# `setDoubleQuotes`. Since R2 F1a (design evidence/r2/design/flags_rest.md): the flag TABLE
# (`GD->prolog_flag.table`, src/pl-incl.jl's `prolog_flag_table`), `setPrologFlag`, `initPrologFlags`
# with the flags of `initArith`, `initClauseIndexing` and `initTabling`, the mask of the fast Boolean flags
# (`truePrologFlag`), `current_prolog_flag/2` and `'$current_prolog_flag'/5` (`pl_prolog_flag5`, the
# NON-DETERMINISTIC foreign predicate over `unify_prolog_flag_value`), `PL_current_prolog_flag` and
# `PL_get_prolog_flag`. Since R2 F1b: the write side — `set_prolog_flag/2`, `create_prolog_flag/3`,
# `set_flag_value` and the value setters; since R2 F2 `push_prolog_flag/2` and `pop_prolog_flag/1`. The flags' threading is upstream's:
# `GD->prolog_flag.table` is `gd.prolog_flag`, `LD->prolog_flag.table` is `ld.prolog_flag_table` (S13DIVFLAG; `nothing` until
# `register_local_flag` makes it): once a second thread was made, `set_prolog_flag/2` writes a copy of the flag in the calling
# thread's table, `push_prolog_flag/2` does so always, `create_prolog_flag/3` writes the global table unless `local(true)`; the walks
# and changes hold `L_PLFLAG`, a `FF_SHARED` value its own lock (`lock_shared_value`).
#
# WHICH FLAGS EXIST (design D4, D5). `initPrologFlags!` defines the flags of upstream's `initPrologFlags`
# for a Linux build, at upstream's default; the machine-dependent ones (`pid`, `executable`,
# `arch`, `tmp_dir`, `cpu_count`, `path_max`, `address_bits`, `timezone`, `version`, `argv`, …) take the
# kernel's own values. NOT DEFINED (the pinned list in test/core_lang/test_prolog_flag_swipl.jl names every flag
# swipl has and the kernel has not, with the reason): `resource_database`, and every flag that Prolog code of
# boot/ and library/ creates (`create_prolog_flag/3`, R2 F1b).
#
# A BUILD-FEATURE FLAG answers as upstream's build with or without that feature (audit D-0151 item 6), at the pin
# (pl-prologflag.c): `open_shared_object`, `shared_object_extension`, `shared_object_search_path` and the
# `c_*` flags are inside `#ifdef O_DYNAMIC_EXTENSIONS` (:2626-2640, no `#else`): all are DEFINED, the kernel has that code (src/pl-load.jl);
# `shared_table_space` (:2589-2591) and `system_thread_id` are inside `#ifdef O_PLMT` and DEFINED: the kernel has
# upstream's O_PLMT code (thread_create/3, the shared tables), so `threads` (= !nothreads, writable) and `gc_thread`
# (= !nothreads && PLFLAG_GCTHREAD) are set as that branch sets them (:2616-2623). `pipe` (`#ifdef HAVE_POPEN`, :2608-2610) is defined true: the
# kernel has `Sopen_pipe` (pl-stream.jl). Since R2 F1c (audit D-0370 item 5) `shared_object_extension`, `libswipl` and `version_git`
# are DEFINED, as upstream sets them (the boot reads them: boot/init.pl:1406, boot/messages.pl:1275), and the rest of the
# `O_DYNAMIC_EXTENSIONS` block with them. Upstream's C leaves `xref` to the loader: `$set_no_xref` (boot/init.pl:3062-3067) creates it by
# `set_prolog_flag(xref, false)` (`user_flags` silent), and the kernel does the same: the flag appears when the loader first runs it. `home` is DEFINED (the kernel's own value, :2548-2549).
# The kernel is the cmake build MULTI_THREADED=OFF, ENGINES=ON (CMakeLists.txt:91-97): the engine predicates are ported
# (src/pl-thread.jl), so `engines` is defined true, as the `#ifdef O_ENGINES` of the `#else` does (:2623-2625).
# `compiled_at` is DEFINED, though the C toolchain is not the kernel's: its `__DATE__`/`__TIME__` branch (:2785-2787) has
# no feature test. `abi_version` is DEFINED as every upstream build defines it (`setABIVersionPrologFlag`, :2956-2963, called
# from pl-setup.c:178, at the end of the database's constructor), for a term type whose terms hold integers. `resource_database`
# (pl-init.c:1611) waits for the resource database (`openResourceDB` is written and called by nothing). `malloc` (pl-alloc.c:1827) is
# defined by `initMalloc` (src/pl-alloc.jl). `emacs_inferior_process` (pl-init.c:857) is defined by
# `setupGNUEmacsInferiorMode` (src/pl-init.jl).
#
# DIVERGES (file-wide): the per-module flags are read from the module record. `var_prefix` is the module's
# (`module_t.var_prefix`, MOD1: the character, 0 for none), as upstream's `m->var_prefix`; the write side
# (`setVarPrefix`, `set_prolog_flag(var_prefix, V)`) is F1b's. `var_tag` is the module's too, as upstream's: the
# VARTAG_* bits of `module_t.flags` (`setVarTagFlag`, `getVarTagFlag`; the reader's `build_dict` takes them from
# the read data's flags); its `set_prolog_flag/2` arm (:1383) writes the module's flags (since READ-OPTIONS-1).
# The flags whose value upstream reads from the debugger (`debug`, `debugger_show_context`), the toplevel
# (`break_level`) or the local data (`access_level`) read what the kernel has: the debugger's status fields of the local data
# (since R2 F1c; the tracer itself is DBG1's) and the toplevel's level (since R2 TOP1b: `currentBreakLevel`, -1 outside one),
# `access_level` the local data's (since R2 LB2: `user` unless `setAccessLevel!` set `system`).
# Since R2 F1b the compiler, the VM and write read the Boolean flags from the mask (`truePrologFlag`), as upstream:
# the five stand-in fields of the local data and `_prolog_flag_bit` are deleted; the flag `determinism_error` is read
# from the table (`determinism_error_flag`).
# WINDOWS ONLY: `set_win_file_access_check` and `get_win_file_access_check` (`O_XOS`, the flag `win_file_access_check`) are in
# src/os/windows/uxnt.jl.

# PORT: pl-prologflag.c setDoubleQuotes
# DIVERGES: as `setBackQuotes`.
"`flags` with the double-quote syntax the atom `a` names (`chars`, `codes`, `atom`, `string`), or `nothing` after `domain_error(double_quotes, A)` (pl-prologflag.c)."
function setDoubleQuotes(
    ld::PL_local_data{T}, a::T, flags::UInt32
)::Union{Nothing, UInt32} where {T}
    k = sym_key(a)
    if k == sym_key(mk_sym(T, :chars))
        f = DBLQ_CHARS
    elseif k == sym_key(mk_sym(T, :codes))
        f = UInt32(0)
    elseif k == sym_key(mk_sym(T, :atom))
        f = DBLQ_ATOM
    elseif k == sym_key(mk_sym(T, :string))
        f = DBLQ_STRING
    else
        value = PL_new_term_ref(ld)
        setSlotValue!(ld, value + 1, a)                     # PL_put_atom(value, a)
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :double_quotes), value)
        return nothing
    end

    flags &= ~DBLQ_MASK
    flags |= f

    return flags
end

# PORT: pl-prologflag.c setBackQuotes
# DIVERGES: returns the new flags, or `nothing` with the error raised, where upstream writes them
# through `flagp` and returns a Boolean.
"`flags` with the back-quote syntax the atom `a` names (`string`, `symbol_char`, `codes`, `chars`), or `nothing` after `domain_error(back_quotes, A)` (pl-prologflag.c)."
function setBackQuotes(
    ld::PL_local_data{T}, a::T, flags::UInt32
)::Union{Nothing, UInt32} where {T}
    k = sym_key(a)
    if k == sym_key(mk_sym(T, :string))
        f = BQ_STRING
    elseif k == sym_key(mk_sym(T, :symbol_char))
        f = UInt32(0)
    elseif k == sym_key(mk_sym(T, :codes))
        f = BQ_CODES
    elseif k == sym_key(mk_sym(T, :chars))
        f = BQ_CHARS
    else
        value = PL_new_term_ref(ld)
        setSlotValue!(ld, value + 1, a)                     # PL_put_atom(value, a)
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :back_quotes), value)
        return nothing
    end

    flags &= ~BQ_MASK
    flags |= f

    return flags
end

# PORT: pl-prologflag.c setVarTagFlag
# DIVERGES: as `setBackQuotes`.
"`flags` with the VARTAG_* bits the atom `a` names (`attvar`, `#`, `dict`, `error`, `warning`), or `nothing` after `domain_error(var_tag, A)` (pl-prologflag.c)."
function setVarTagFlag(
    ld::PL_local_data{T}, a::T, flags::UInt32
)::Union{Nothing, UInt32} where {T}
    k = sym_key(a)
    if k == sym_key(mk_sym(T, :attvar))
        f = VARTAG_ATTVAR
    elseif k == sym_key(mk_sym(T, Symbol("#")))             # ATOM_dyndict
        f = VARTAG_DYNDICT
    elseif k == sym_key(mk_sym(T, :dict))                   # ATOM_dict_txt
        f = VARTAG_DICT
    elseif k == sym_key(mk_sym(T, :error))
        f = VARTAG_ERROR
    elseif k == sym_key(mk_sym(T, :warning))
        f = VARTAG_WARNING
    else
        value = PL_new_term_ref(ld)
        setSlotValue!(ld, value + 1, a)                     # PL_put_atom(value, a)
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :var_tag), value)
        return nothing
    end

    flags &= ~VARTAG_MASK
    flags |= f

    return flags
end

# PORT: pl-prologflag.c getVarTagFlag
# DIVERGES: the atom is the term type's symbol; the VARTAG_* bits are always one of the five values (the
# `assert(0)` default is a refusal here).
"The atom naming the VARTAG_* bits of `flags` (pl-prologflag.c): `dict`, `#`, `attvar`, `error` or `warning`."
function getVarTagFlag(::Type{T}, flags::UInt32)::T where {T}
    m = flags & VARTAG_MASK
    m == VARTAG_DICT && return mk_sym(T, :dict)             # ATOM_dict_txt
    m == VARTAG_DYNDICT && return mk_sym(T, Symbol("#"))    # ATOM_dyndict
    m == VARTAG_ATTVAR && return mk_sym(T, :attvar)
    m == VARTAG_ERROR && return mk_sym(T, :error)
    m == VARTAG_WARNING && return mk_sym(T, :warning)
    error("getVarTagFlag: the VARTAG bits $(m) name no mode")   # assert(0)
end

# PORT: pl-atom.c PL_atom_normalize_hook
# DIVERGES: the database and the local data are arguments (`PL_set_prolog_flag` needs both); the hook is a Julia function
# from the UTF-8 text to its normal form (`atoms_t.normalize_hook`; the kernel's one hook is `_normalize_hook`), `nothing` is
# NULL. Upstream's `PL_atom_normalize_t` has no local data, and the flag it sets goes through `PL_set_prolog_flag`, as here.
"Install `new` as the normalisation hook (`nothing` removes it), set the `atom_normalize_hook` flag; the old hook (pl-atom.c:1550)."
function PL_atom_normalize_hook(
    gd::PL_global_data{T}, ld::PL_local_data{T}, new::Union{Nothing, NormalizeHook}
)::Union{Nothing, NormalizeHook} where {T}
    old = gd.atoms.normalize_hook
    gd.atoms.normalize_hook = new                                           # GD->atoms.normalize_hook = new
    PL_set_prolog_flag(gd, ld, "atom_normalize_hook", new !== nothing)
    new === nothing && (gd.atoms.normalize_hook_load_attempted = false)
    return old
end

# PORT: pl-prologflag.c hook_missing_error
"Raise `existence_error(hook, unicode_normalize)` (pl-prologflag.c:822): false."
function hook_missing_error(ld::PL_local_data{T})::Bool where {T}
    obj = PL_new_term_ref(ld)
    PL_put_atom(ld, obj, mk_sym(T, :unicode_normalize))
    return PL_error(ld, ERR_EXISTENCE, mk_sym(T, :hook), obj)
end

# PORT: pl-prologflag.c ensure_unicode_normalize_hook
# DIVERGES: the call of `system:'$install_unicode_normalize_hook'/0` (upstream: `use_module(library(unicode), [])`, whose foreign
# code registers the hook through `PL_atom_normalize_hook`) is the kernel's own installation of its normaliser, Julia's
# `Unicode.normalize(s, :NFC)` (`_normalize_hook` in pl-atom.jl; the dispatcher's design call, ENC1): it cannot raise the load's
# `existence_error(source_sink, library(unicode))`. The pin (no library(unicode)) raises it on the first request and
# `existence_error(hook, unicode_normalize)` after; the kernel answers true, and `hook_missing_error` is reached only after the
# hook was removed through `PL_atom_normalize_hook(…, nothing)`, which resets the attempt flag.
"Make sure the normalisation hook is registered, installing the kernel's on the first request; whether it is (pl-prologflag.c:862)."
function ensure_unicode_normalize_hook(
    ld::PL_local_data{T}, mandatory::Bool
)::Bool where {T}
    gd = _query_gd(ld)
    gd.atoms.normalize_hook !== nothing && return true                      # if ( GD->atoms.normalize_hook )
    gd.atoms.normalize_hook_load_attempted &&
        return mandatory ? hook_missing_error(ld) : false
    gd.atoms.normalize_hook_load_attempted = true
    PL_atom_normalize_hook(gd, ld, _normalize_hook)                         # $install_unicode_normalize_hook, ENC1
    gd.atoms.normalize_hook !== nothing && return true
    return mandatory ? hook_missing_error(ld) : false                       # loaded but no hook: defensive
end

# PORT: pl-prologflag.c atom_to_unicode_atoms_ex
# DIVERGES: the local data is an argument; the answer is the mode, or `nothing` after `domain_error(unicode_atoms, A)`
# (upstream's `false` with the mode in `*m`); `nfc` asks `ensure_unicode_normalize_hook`, which installs the kernel's hook.
"The `Sunicode_atoms_t` the atom `a` names, or `nothing` after `domain_error(unicode_atoms, A)` (pl-prologflag.c)."
function atom_to_unicode_atoms_ex(
    ld::PL_local_data{T}, a::T, ensure_hook::Bool
)::Union{Nothing, Sunicode_atoms_t} where {T}
    k = sym_key(a)
    if k == sym_key(mk_sym(T, :accept))
        m = S_UATOMS_ACCEPT
    elseif k == sym_key(mk_sym(T, :nfc))
        m = S_UATOMS_NFC
    elseif k == sym_key(mk_sym(T, :error))
        m = S_UATOMS_ERROR
    elseif k == sym_key(mk_sym(T, :reject))
        m = S_UATOMS_REJECT
    else
        v = PL_new_term_ref(ld)
        setSlotValue!(ld, v + 1, a)                         # PL_put_atom(v, a)
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :unicode_atoms), v)
        return nothing
    end
    ensure_hook && m == S_UATOMS_NFC && !ensure_unicode_normalize_hook(ld, true) &&
        return nothing
    return m
end

# ── the mask (pl-incl.h) ─────────────────────────────────────────────────────────────────────────
# PORT: pl-incl.h truePrologFlag
# DIVERGES: the local data is an argument (upstream's `LD`); the mask is one 64-bit word (see src/pl-incl.jl).
"Whether the bit `flag` (a `PLFLAG_*`) of the local data's mask is set (pl-incl.h)."
truePrologFlag(ld::PL_local_data, flag::Integer)::Bool =
    (ld.prolog_flag_mask & prologFlagMask(flag)) != 0

# PORT: pl-incl.h setPrologFlagMask
# DIVERGES: the local data is an argument (upstream's `LD`).
"Set the bit `flag` (a `PLFLAG_*`) of the local data's mask (pl-incl.h)."
function setPrologFlagMask!(ld::PL_local_data, flag::Integer)::Nothing
    ld.prolog_flag_mask |= prologFlagMask(flag)
    return nothing
end

# PORT: pl-incl.h clearPrologFlagMask
# DIVERGES: as `setPrologFlagMask!`.
"Clear the bit `flag` (a `PLFLAG_*`) of the local data's mask (pl-incl.h)."
function clearPrologFlagMask!(ld::PL_local_data, flag::Integer)::Nothing
    ld.prolog_flag_mask &= ~prologFlagMask(flag)
    return nothing
end

# PORT: pl-incl.h RUN_MODE_NORMAL
"The mask bits of the normal run mode: `PLFLAG_LASTCALL` and `PLFLAG_VMI_BUILTIN` (pl-incl.h); debug mode clears them."
const RUN_MODE_NORMAL = prologFlagMask(PLFLAG_LASTCALL) | prologFlagMask(PLFLAG_VMI_BUILTIN)

# PORT: pl-incl.h setPrologRunMode
# DIVERGES: the local data is an argument (upstream's `LD`); the mask is one word, so the run-mode bits are in it, not in the word of `PLFLAG_LASTCALL`.
"Set the run-mode bits `mask` of the local data's mask (pl-incl.h)."
function setPrologRunMode!(ld::PL_local_data, mask::UInt64)::Nothing
    ld.prolog_flag_mask |= mask
    return nothing
end

# PORT: pl-incl.h clearPrologRunMode
# DIVERGES: as `setPrologRunMode!`.
"Clear the run-mode bits `mask` of the local data's mask (pl-incl.h)."
function clearPrologRunMode!(ld::PL_local_data, mask::UInt64)::Nothing
    ld.prolog_flag_mask &= ~mask
    return nothing
end

# ── the table (pl-prologflag.c) ──────────────────────────────────────────────────────────────────
# ORIGINAL: upstream's `lookupHTableWP(table, k)` of a flag table: the flag with the key `w` (an atom word), or `nothing`. It
# marks no flag accessed (`lookupFlag` does), takes no lock and allocates nothing. The table is the database's (`GD->prolog_flag.table`) or a thread's
# (`LD->prolog_flag.table`); with the database as the argument, its own.
function _prolog_flag_table_get(
    tab::prolog_flag_table{T}, w::UInt64
)::Union{Nothing, prolog_flag{T}} where {T}
    return get(tab.table, w, nothing)
end
_prolog_flag_table_get(
    gd::PL_global_data{T}, w::UInt64
) where {T} = _prolog_flag_table_get(gd.prolog_flag, w)

# PORT: pl-prologflag.c accessed_prolog_flag
# SYNC 11.0.4: 8f911f8a6 (the bit is set atomically: threads read a flag without a lock)
# DIVERGES: the database is an argument, the key an atom WORD.
"Mark the flag `f`, with the key `key`, accessed, if it warns when it never is; a local flag marks the global one too (pl-prologflag.c)."
function accessed_prolog_flag(
    gd::PL_global_data{T}, f::prolog_flag{T}, key::UInt64
)::Nothing where {T}
    if (f.flags & FF_WARN_NOT_ACCESSED) != 0 && (f.flags & FF_ACCESSED) == 0
        ATOMIC_OR(f, Val(:flags), FF_ACCESSED)

        if (f.flags & FF_ISLOCAL) != 0
            fg = _prolog_flag_table_get(gd, key)
            if fg !== nothing
                ATOMIC_OR(fg, Val(:flags), FF_ACCESSED)
            end
        end
    end
    return nothing
end

# ORIGINAL: upstream's `LD` for a caller that has only the database (`_database_ld`, src/pl-thread.jl). A task attached to no engine sees the
# flags of the database: upstream reads a null `LD` there.
"The engine whose flags the calling task sees, or `nothing` for a task attached to none."
_flag_ld(gd::PL_global_data{T}) where {T} =
    _database_ld(gd)::Union{Nothing, PL_local_data{T}}

# PORT: pl-prologflag.c FLAG_CACHE_INVALIDATE
# SYNC 11.0.4: d05ef95f5
"Make every engine's cache of `lookupFlag` stale: a name may map to another flag now (pl-prologflag.c)."
function FLAG_CACHE_INVALIDATE(gd::PL_global_data)::Nothing
    Threads.atomic_add!(gd.prolog_flag.generation, UInt32(1))   # ATOMIC_INC(&GD->prolog_flag.generation)
    return nothing
end

# PORT: pl-prologflag.c lookupFlag
# SYNC 11.0.4: d05ef95f5
# The calling thread caches lookups in both tables, including failed ones, in `ld.prolog_flag_cache`. The cache holds no references and is only
# accessed by its thread, so a hit needs no synchronisation. `gd.prolog_flag.generation` invalidates all caches if the flag a name maps to may
# change: a new global flag, a new local flag of some thread (copy on write, push_prolog_flag/2) or a deleted flag (popping a flag that was
# absent). Changing the value of a flag changes the value in the record, so it needs no invalidation.
# DIVERGES: the database is an argument, the key an atom WORD (the table's key). `ld` is upstream's `ld`; the default is its `LD`
# (`_flag_ld`); with `nothing` the global table answers. `own` is upstream's test `!ld || ld == LD`: a caller that names `ld` passes its own
# engine, and the method without `ld`, whose `_flag_ld` may be another task's engine, asks.
"The flag with the key `key` (an atom word) in the scopes of `flags`: the table of the thread `ld` (`FF_LOCAL`), then that of `gd` (`FF_GLOBAL`); or `nothing` (pl-prologflag.c)."
function lookupFlag(
    gd::PL_global_data{T}, key::UInt64, ld::Union{Nothing, PL_local_data{T}},
    flags::UInt32=FF_LOCAL | FF_GLOBAL, own::Bool=true
)::Union{Nothing, prolog_flag{T}} where {T}
    f = nothing
    ci = 0
    cache =
        if own && ld !== nothing &&
            (flags & (FF_LOCAL | FF_GLOBAL)) == (FF_LOCAL | FF_GLOBAL)
            ld.prolog_flag_cache
        else
            nothing
        end

    if cache !== nothing
        ci = (indexAtom(key) & (FLAG_CACHE_SIZE - 1)) + 1
        gen = gd.prolog_flag.generation[]                   # LOAD_SEQ_CST

        if @inbounds(cache.name[ci]) == key && cache.generation == gen
            f = @inbounds cache.flag[ci]
            f !== nothing && accessed_prolog_flag(gd, f, key)
            return f
        end
        if cache.generation != gen
            fill!(cache.name, UInt64(0))
            cache.generation = gen
        end
    end

    if (flags & FF_LOCAL) != 0 && ld !== nothing
        tab = ld.prolog_flag_table
        if tab !== nothing
            f = _prolog_flag_table_get(tab, key)
        end
    end
    if f === nothing && (flags & FF_GLOBAL) != 0
        f = _prolog_flag_table_get(gd, key)
    end

    if cache !== nothing
        @inbounds cache.name[ci] = key
        @inbounds cache.flag[ci] = f
    end

    f !== nothing && accessed_prolog_flag(gd, f, key)

    return f
end
function lookupFlag(gd::PL_global_data{T}, key::UInt64) where {T}
    ld = _flag_ld(gd)
    return lookupFlag(gd, key, ld, FF_LOCAL | FF_GLOBAL, ld === GLOBAL_LD())
end

# PORT: pl-prologflag.c current_prolog_flag
# DIVERGES: the database is an argument, and `ld` as in `lookupFlag`.
"The flag named `name` as the thread `ld` sees it (its own table first), or `nothing` (pl-prologflag.c)."
function current_prolog_flag(
    gd::PL_global_data{T}, name::AbstractString, ld::Union{Nothing, PL_local_data{T}}
)::Union{Nothing, prolog_flag{T}} where {T}
    k = _uncounted_atom_word!(
        gd.atoms, gd.atom_symbols, mk_sym(T, _sym_of_text(String(name)))
    )
    return lookupFlag(gd, k, ld)
end
function current_prolog_flag(gd::PL_global_data{T}, name::AbstractString) where {T}
    k = _uncounted_atom_word!(
        gd.atoms, gd.atom_symbols, mk_sym(T, _sym_of_text(String(name)))
    )
    return lookupFlag(gd, k)
end

# ORIGINAL (design D2): upstream's `deleteHTableWP(table, k)` of a popped `FF_PUSH_ABSENT` frame
# (`pop_prolog_flag/1`, R2 F2): the slot is emptied and not reused (see `prolog_flag_table`).
"Delete the flag with the key `key` (an atom word) from the flag table `tab`; whether there was one. The caller holds `L_PLFLAG`."
function deletePrologFlag!(tab::prolog_flag_table, key::UInt64)::Bool
    f = pop!(tab.table, key, nothing)
    f === nothing && return false
    i = findlast(x -> x === f, tab.entries)
    tab.entries[i::Int] = nothing
    return true
end
function deletePrologFlag!(gd::PL_global_data, key::UInt64)::Bool
    rc = deletePrologFlag!(gd.prolog_flag, key)
    FLAG_CACHE_INVALIDATE(gd)
    return rc
end

# ORIGINAL: the first lines of upstream's `setPrologFlag` (SYNC 11.0.4: 8f911f8a6): the record to fill for the flag `name` of `gd`, whether it is
# new and whether it is a copy: `(f, first_def, copied)`; `(nothing, false, false)` when the flag exists and `flags` has `FF_KEEP`. Once a
# second thread exists, an existing flag is modified in a copy (see THREAD SAFETY below). `_prolog_flag_done!` puts the record in the table.
# DIVERGES: the copy needs the engine (`copy_prolog_flag`); a task attached to none (upstream has no `LD` there) fills the flag in place.
function _prolog_flag_slot!(
    gd::PL_global_data{T}, name::AbstractString, flags::UInt32
)::Tuple{Union{Nothing, prolog_flag{T}}, Bool, Bool} where {T}
    an = mk_sym(T, _sym_of_text(String(name)))
    w = _uncounted_atom_word!(gd.atoms, gd.atom_symbols, an)    # (PL_new_atom, PL_unregister_atom: the table has a reference)
    f = _prolog_flag_table_get(gd.prolog_flag, w)
    if f !== nothing
        @assert (f.flags & FT_MASK) == (flags & FT_MASK) "setPrologFlag($name): the type differs"
        (flags & FF_KEEP) != 0 && return (nothing, false, false)
        if gd.statistics_threads_created > 1
            ld = _flag_ld(gd)
            ld === nothing || return (copy_prolog_flag(ld, f), false, true)
        end
        return (f, false, false)
    end
    f = prolog_flag{T}(flags, mk_sym(T, Symbol("false")))
    f.special = find_special_flag(an)
    return (f, true, false)
end

# ORIGINAL: the last lines of upstream's `setPrologFlag` (SYNC 11.0.4: 8f911f8a6): the filled record `f` goes into the table, if it is not in it.
function _prolog_flag_done!(
    gd::PL_global_data{T}, name::AbstractString, f::prolog_flag{T}, first_def::Bool,
    copied::Bool
)::Nothing where {T}
    an = mk_sym(T, _sym_of_text(String(name)))
    if first_def
        w = _registered_atom_word!(gd.atoms, gd.atom_symbols, an)   # PL_new_atom: the table's reference
        _add_prolog_flag!(gd.prolog_flag, w, an, f)
        FLAG_CACHE_INVALIDATE(gd)
    elseif copied
        w = _uncounted_atom_word!(gd.atoms, gd.atom_symbols, an)
        publish_global_flag(gd, w, an, f)
    end
    return nothing
end

# ORIGINAL: upstream's `addNewHTableWP(table, k, f)` of a flag table: the flag `f`, named `k` (its atom word `w`), at the end. As
# there the table may not hold `k` yet, and one add is whole whatever the caller holds (`setPrologFlag` holds no lock): the leaf lock of
# `entries` is around it. The name goes first and the table last, so a reader without a lock never meets a slot without its name.
function _add_prolog_flag!(
    tab::prolog_flag_table{T}, w::UInt64, k::T, f::prolog_flag{T}
)::Nothing where {T}
    lock(tab.entries.lock)
    try
        @assert !haskey(tab.table, w) "addNewHTableWP: the table holds the flag already"
        push!(tab.names, k)
        push!(tab.entries, f)
        tab.table[w] = f
    finally
        unlock(tab.entries.lock)
    end
    return nothing
end

# PORT: pl-prologflag.c lock_shared_value
# DIVERGES: the database is an argument (upstream reads `GD`); `GD->prolog_flag.shared_mutex` is a `ReentrantLock` (the
# synchronisation fold of src/pl-thread.jl: a `simpleMutex` is one), so a task that takes it twice does not deadlock, where a pthread
# mutex would. `#ifdef O_PLMT` has no code here: the lock is taken for every `FF_SHARED` flag, whether `threads` is on or not
# (the kernel's threads are a run-time switch, `gd.thread_enabled`); one thread takes an uncontended lock.
"Take the lock of the shared values if the flag `f` is `FF_SHARED`: held only while a value is copied or stored (pl-prologflag.c)."
function lock_shared_value(gd::PL_global_data, f::prolog_flag)::Nothing
    if (f.flags & FF_SHARED) != 0
        lock(gd.prolog_flag.shared_mutex)               # simpleMutexLock(&GD->prolog_flag.shared_mutex)
    end
    return nothing
end

# PORT: pl-prologflag.c unlock_shared_value
# DIVERGES: as `lock_shared_value`.
"Release the lock of the shared values if the flag `f` is `FF_SHARED` (pl-prologflag.c)."
function unlock_shared_value(gd::PL_global_data, f::prolog_flag)::Nothing
    if (f.flags & FF_SHARED) != 0
        unlock(gd.prolog_flag.shared_mutex)             # simpleMutexUnlock(&GD->prolog_flag.shared_mutex)
    end
    return nothing
end

# PORT: pl-prologflag.c setPrologFlag
# SYNC 11.0.4: 8f911f8a6
# DIVERGES: upstream's one variadic function is one method per value type (`FT_BOOL`: a `Bool` and the mask bit;
# `FT_INTEGER`/`FT_INT64`: an `Integer`; `FT_FLOAT`; `FT_ATOM`: a string; `FT_TERM`: a term reference, with the
# local data that holds it); the database is the first argument. The mask it writes is the database's
# (`gd.prolog_flag.mask`, the initial thread's, which every new local data copies): `setPrologFlag` runs
# where there is no local data yet, and upstream's `LD` is the initial thread's.
"Define the Boolean flag `name` with value `val`, owning the mask bit `index` (0: none) (pl-prologflag.c, `FT_BOOL`)."
function setPrologFlag(
    gd::PL_global_data{T}, name::AbstractString, flags::UInt32, val::Bool, index::Integer
)::Nothing where {T}
    (flags & FT_MASK) == FT_BOOL || error("setPrologFlag($name): not a Boolean type")
    f, first_def, copied = _prolog_flag_slot!(gd, name, flags)
    f === nothing && return nothing
    if !first_def && index != 0 && f.index == 0         # type definition
        f.index = UInt32(index)
        val = sym_key(f.a) == sym_key(mk_sym(T, Symbol("true")))
    elseif first_def                                    # 1st definition
        f.index = UInt32(index)
    end

    f.a = mk_sym(T, val ? Symbol("true") : Symbol("false"))
    if f.index != 0
        if val
            gd.prolog_flag.mask |= prologFlagMask(f.index)      # setPrologFlagMask(f->index)
        else
            gd.prolog_flag.mask &= ~prologFlagMask(f.index)     # clearPrologFlagMask(f->index)
        end
    end
    return _prolog_flag_done!(gd, name, f, first_def, copied)
end

"Define the integer flag `name` (`FT_INTEGER` or `FT_INT64`) with value `val` (pl-prologflag.c `setPrologFlag`)."
function setPrologFlag(
    gd::PL_global_data{T}, name::AbstractString, flags::UInt32, val::Integer
)::Nothing where {T}
    type = flags & FT_MASK
    (type == FT_INTEGER || type == FT_INT64) ||
        error("setPrologFlag($name): not an integer type")
    flags = (flags & ~FT_MASK) | FT_INTEGER             # FT_INT64 is stored as FT_INTEGER
    f, first_def, copied = _prolog_flag_slot!(gd, name, flags)
    f === nothing && return nothing
    f.i = Int64(val)
    return _prolog_flag_done!(gd, name, f, first_def, copied)
end

"Define the float flag `name` with value `val` (pl-prologflag.c `setPrologFlag`, `FT_FLOAT`)."
function setPrologFlag(
    gd::PL_global_data{T}, name::AbstractString, flags::UInt32, val::AbstractFloat
)::Nothing where {T}
    (flags & FT_MASK) == FT_FLOAT || error("setPrologFlag($name): not a float type")
    f, first_def, copied = _prolog_flag_slot!(gd, name, flags)
    f === nothing && return nothing
    f.f = Float64(val)
    return _prolog_flag_done!(gd, name, f, first_def, copied)
end

"Define the atom flag `name` with the atom of the text `val` (pl-prologflag.c `setPrologFlag`, `FT_ATOM`)."
function setPrologFlag(
    gd::PL_global_data{T}, name::AbstractString, flags::UInt32, val::AbstractString
)::Nothing where {T}
    (flags & FT_MASK) == FT_ATOM || error("setPrologFlag($name): not an atom type")
    f, first_def, copied = _prolog_flag_slot!(gd, name, flags)
    f === nothing && return nothing
    a = mk_sym(T, _sym_of_text(String(val)))
    _registered_atom_word!(gd.atoms, gd.atom_symbols, a)    # textToAtom: the flag keeps the reference
    if !first_def
        ld = _flag_ld(gd)
        ld === nothing || PL_unregister_atom(ld, f.a)
    end
    f.a = a
    return _prolog_flag_done!(gd, name, f, first_def, copied)
end

"Define the term flag `name` with a record of the term `t` references (pl-prologflag.c `setPrologFlag`, `FT_TERM`)."
function setPrologFlag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::AbstractString, flags::UInt32,
    t::term_t
)::Nothing where {T}
    (flags & FT_MASK) == FT_TERM || error("setPrologFlag($name): not a term type")
    f, first_def, copied = _prolog_flag_slot!(gd, name, flags)
    f === nothing && return nothing
    old = f.t
    if !first_def && old !== nothing
        PL_erase(ld, old)
    end
    f.t = PL_record(ld, t)
    return _prolog_flag_done!(gd, name, f, first_def, copied)
end

# ── reading a flag (pl-prologflag.c) ─────────────────────────────────────────────────────────────
# PORT: pl-prologflag.c put_oneof
# DIVERGES: the term is built whole (`oneof(List)`) and put, where upstream conses the list cell by cell.
"Put `oneof([V1, …])`, the values of the flag type `of`, into term reference `t` (pl-prologflag.c)."
function put_oneof(ld::PL_local_data{T}, t::term_t, of::oneof_t{T})::Bool where {T}
    lst = mk_nil(T)
    for i in length(of.values):-1:1
        lst = mk_expr(T, T[_query_gd(ld).atom_dot, of.values[i], lst])
    end
    putSlotValue!(ld, t + 1, mk_expr(T, T[mk_sym(T, :oneof), lst]))
    return true
end

# PORT: pl-index.c ciflags as CI_FLAG_NAMES
# DIVERGES: only the names are kept, in `ciflags` order. Upstream's `ci_flag` also holds the flag type, the interned atom
# (`symbol`, cached on first use) and a pointer into `GD->clause_index` (`CI_FFLAG`/`CI_IFLAG`); `ci_set_flag` and
# `ci_get_flag` below name the field per flag instead. They are here and not in src/pl-index.jl because that file is
# included before the local data's type is defined. (No atom cache to restart; upstream takes no lock either.)
"The names of the clause-indexing flags, in pl-index.c's `ciflags` order."
const CI_FLAG_NAMES = (
    "ci_min_speedup", "ci_max_var_fraction", "ci_min_speedup_ratio", "ci_max_lookahead",
    "ci_min_clauses"
)

# PORT: pl-index.c initClauseIndexing as initClauseIndexing!
# DIVERGES: `i_tag_arg_info = 0; i_tag_hash = 0` (the I_TAG arguments' cache) and `f->symbol = 0` ("allow restarting", the
# interned atoms) have no state here. The flag values are the fields widened to Float64, as upstream passes its `float`s.
"Set the parameters of the clause indexing and define their Prolog flags (pl-index.c `initClauseIndexing`)."
function initClauseIndexing!(gd::PL_global_data{T})::Nothing where {T}
    conf = gd.clause_index
    conf.min_speedup = 1.5f0
    conf.max_var_fraction = 0.1f0
    conf.min_speedup_ratio = 3.0f0
    conf.max_lookahead = 100
    conf.min_clauses = 10

    setPrologFlag(gd, "ci_min_speedup", FT_FLOAT, Float64(conf.min_speedup))
    setPrologFlag(gd, "ci_max_var_fraction", FT_FLOAT, Float64(conf.max_var_fraction))
    setPrologFlag(gd, "ci_min_speedup_ratio", FT_FLOAT, Float64(conf.min_speedup_ratio))
    setPrologFlag(gd, "ci_max_lookahead", FT_INTEGER, conf.max_lookahead)
    setPrologFlag(gd, "ci_min_clauses", FT_INTEGER, conf.min_clauses)
    return nothing
end

# PORT: pl-index.c ci_is_flag
# DIVERGES: the key is compared by its text against `CI_FLAG_NAMES`, where upstream interns each name on first use and
# compares atom handles.
"Whether the atom `key` names a clause-indexing flag (pl-index.c `ci_is_flag`)."
ci_is_flag(key::T) where {T} = _atom_name(key) in CI_FLAG_NAMES

# PORT: pl-index.c ci_set_flag
# DIVERGES: the database and the local data are arguments; the flag is found by the key's text and the field named per flag,
# where upstream walks `ciflags` and writes through its pointer. A key that is no clause-indexing flag returns false, where
# upstream asserts (`assert(0)`: the caller goes through `ci_is_flag` first).
"Set the parameter of the clause-indexing flag `key` to the value of `t`; false after an error (pl-index.c `ci_set_flag`)."
function ci_set_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, key::T
)::Bool where {T}
    name = _atom_name(key)
    conf = gd.clause_index
    if name == "ci_min_speedup" || name == "ci_max_var_fraction" ||
        name == "ci_min_speedup_ratio"                  # FT_FLOAT
        d = PL_get_float_ex(ld, t)
        d === nothing && return false
        f = Float32(d)                                  # safe cast
        if name == "ci_min_speedup"
            conf.min_speedup = f
        elseif name == "ci_max_var_fraction"
            conf.max_var_fraction = f
        else
            conf.min_speedup_ratio = f
        end
        return true
    elseif name == "ci_max_lookahead" || name == "ci_min_clauses"
        i = PL_get_integer_ex(ld, t)
        i === nothing && return false
        if name == "ci_max_lookahead"
            conf.max_lookahead = i
        else
            conf.min_clauses = i
        end
        return true
    end
    return false
end

# PORT: pl-index.c ci_get_flag
# DIVERGES: the database and the local data are arguments; the key is found by its text; a key that is no clause-indexing
# flag fails, where upstream asserts (`assert(0)`: callers go through `ci_is_flag` first).
"Unify `t` with the value of the clause-indexing flag `key` (pl-index.c `ci_get_flag`)."
function ci_get_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, key::T
)::Bool where {T}
    name = _atom_name(key)
    conf = gd.clause_index
    name == "ci_min_speedup" && return PL_unify_float(ld, t, Float64(conf.min_speedup))
    name == "ci_max_var_fraction" &&
        return PL_unify_float(ld, t, Float64(conf.max_var_fraction))
    name == "ci_min_speedup_ratio" &&
        return PL_unify_float(ld, t, Float64(conf.min_speedup_ratio))
    name == "ci_max_lookahead" && return PL_unify_integer(ld, t, conf.max_lookahead)
    name == "ci_min_clauses" && return PL_unify_integer(ld, t, conf.min_clauses)
    return false
end

# PORT: pl-prologflag.c unify_prolog_flag_value
# SYNC 11.0.4: d05ef95f5
# DIVERGES: the database and the module (an index into its table) are arguments. A `FF_SHARED` flag is answered by
# `unify_shared_prolog_flag`, which calls this function on a copy of the flag.
"Unify `val` with the value of the flag `f`, named `key`, as module `m` sees it (pl-prologflag.c)."
function unify_prolog_flag_value(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::Int, key::T, f::prolog_flag{T},
    val::term_t
)::Bool where {T}
    s = f.special
    if s !== nothing && s.get != 0
        return _flag_get(s.get, gd, ld, gd.modules[m], key, val)
    end

    type = f.flags & FT_MASK
    if type == FT_BOOL
        if f.index != 0
            return PL_unify_bool_ex(ld, val, truePrologFlag(ld, f.index))
        end
        return PL_unify_atom(ld, val, f.a)
    elseif type == FT_ATOM
        return PL_unify_atom(ld, val, f.a)
    elseif type == FT_INTEGER
        return PL_unify_int64(ld, val, Int(f.i))
    elseif type == FT_FLOAT
        return PL_unify_float(ld, val, f.f)
    elseif type == FT_TERM
        tmp = PL_new_term_ref(ld)
        if PL_recorded(ld, f.t::record{T}, tmp)
            return PL_unify(ld, val, tmp)
        end
        return false                                    # the overflow is raised (raiseStackOverflow)
    end
    error("unify_prolog_flag_value: the flag $(_atom_name(key)) has the type $type")
end

# PORT: pl-prologflag.c unify_prolog_flag_access
"Unify `access` with `read` for a read-only flag, `write` for another (pl-prologflag.c)."
function unify_prolog_flag_access(
    ld::PL_local_data{T}, f::prolog_flag{T}, access::term_t
)::Bool where {T}
    if (f.flags & FF_READONLY) != 0
        return PL_unify_atom(ld, access, mk_sym(T, :read))
    end
    return PL_unify_atom(ld, access, mk_sym(T, :write))
end

# PORT: pl-prologflag.c unify_prolog_flag_type
"Unify `type` with the type of the flag `f`: `boolean`, `atom`, `oneof(List)`, `integer`, `float` or `term` (pl-prologflag.c)."
function unify_prolog_flag_type(
    ld::PL_local_data{T}, f::prolog_flag{T}, type::term_t
)::Bool where {T}
    t = f.flags & FT_MASK
    if t == FT_BOOL
        a = :boolean
    elseif t == FT_ATOM
        of = f.oneof
        if of !== nothing
            tt = PL_new_term_ref(ld)
            return put_oneof(ld, tt, of) && PL_unify(ld, tt, type)
        end
        a = :atom
    elseif t == FT_INTEGER
        a = :integer
    elseif t == FT_FLOAT
        a = :float
    elseif t == FT_TERM
        a = :term
    else
        error("unify_prolog_flag_type: type $t")
    end
    return PL_unify_atom(ld, type, mk_sym(T, a))
end

# PORT: pl-prologflag.c unify_shared_prolog_flag
# DIVERGES: the database and the module (an index into its table) are arguments, `access` and `type` are 0 for no such
# argument; the key is the atom `k`. The copy is a `prolog_flag` holding the type, the value fields (`a`, `i`, `f`, `t`) and
# the `special` (upstream's `prolog_flag copy = {0}`: no index, so a Boolean answers from `a`). The copied atom is held
# by `PL_register_atom` until `PL_unregister_atom` after the unification; the record is `PL_duplicate_record`'s, given back by
# `PL_erase` under the lock, as upstream's.
"Unify `value`, and `access` and `type` if given, with the flag `k`, a `FF_SHARED` one, from a copy of its value taken under the lock of the shared values (pl-prologflag.c)."
function unify_shared_prolog_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::Int, k::T, f::prolog_flag{T},
    value::term_t, access::term_t, type::term_t
)::Bool where {T}
    lock_shared_value(gd, f)
    cflags = f.flags & FT_MASK
    copy = prolog_flag{T}(
        cflags, UInt32(0), f.a, f.i, f.f, f.t, nothing, f.special, nothing
    )
    if cflags == FT_ATOM || cflags == FT_BOOL
        PL_register_atom(ld, copy.a)
    elseif cflags == FT_TERM
        copy.t = PL_duplicate_record(ld, copy.t::record{T})
    end
    unlock_shared_value(gd, f)

    rc = (
        unify_prolog_flag_value(gd, ld, m, k, copy, value) &&
        (access == 0 || unify_prolog_flag_access(ld, f, access)) &&
        (type == 0 || unify_prolog_flag_type(ld, f, type))
    )

    if cflags == FT_ATOM || cflags == FT_BOOL
        PL_unregister_atom(ld, copy.a)
    elseif cflags == FT_TERM
        lock_shared_value(gd, f)                        # PL_erase() is not thread-safe
        PL_erase(ld, copy.t::record{T})
        unlock_shared_value(gd, f)
    end

    return rc
end

# PORT: pl-prologflag.c pl_prolog_flag5
# DIVERGES: the database is an argument; the state of an enumeration is a record of the local data's pool
# (`ld.prolog_flag_enums`), its index the `REDO_PTR` context, and the walk is over the slots of the table (the thread's for
# the scope `local`, then the database's) in creation order (upstream's `TableEnum`, hash-table order: audit D-0149 item 1;
# pinned in test/core_lang/test_s13ruled2_wb.jl).
# The foreign frame is closed before a retry (the kernel's non-deterministic built-ins do: upstream leaves it to the exit
# of the predicate). `L_PLFLAG` is held for the walk of the table, as upstream's.
"""
    pl_prolog_flag5(gd, ld, key, value, scope, access, type, h)

`current_prolog_flag/2` and `'\$current_prolog_flag'/5` (pl-prologflag.c): `scope`, `access` and `type` are
term references, 0 when the predicate has no such argument. With the key bound it is deterministic; with
it unbound it enumerates the flags whose value, scope, access and type unify, one per answer.
"""
function pl_prolog_flag5(
    gd::PL_global_data{T}, ld::PL_local_data{T}, key::term_t, value::term_t, scope::term_t,
    access::term_t, type::term_t, h::control_t{T}
)::foreign_t where {T}
    pool = ld.prolog_flag_enums
    ctl = PL_foreign_control(h)
    if ctl == FRG_FIRST_CALL
        ok, module_ = PL_strip_module(gd, ld, key, MODULE_parse(ld), key)
        ok || return FFALSE

        k = PL_get_atom(ld, key)
        if k !== nothing
            f = lookupFlag(gd, _atom_word!(ld, k), ld)
            f === nothing && return FFALSE
            if (f.flags & FF_SHARED) != 0
                shared = unify_shared_prolog_flag(
                    gd, ld, module_, k, f, value, access, type
                )
                return shared ? FTRUE : FFALSE
            end
            return if (
                unify_prolog_flag_value(gd, ld, module_, k, f, value) &&
                (access == 0 || unify_prolog_flag_access(ld, f, access)) &&
                (type == 0 || unify_prolog_flag_type(ld, f, type))
            )
                FTRUE
            else
                FFALSE
            end
        elseif PL_is_variable(ld, key)
            idx = alloc_foreign_state!(pool)
            e = pool.states[idx]
            e.module_ = module_
            e.next = 1
            sa = scope != 0 ? PL_get_atom(ld, scope) : nothing
            if sa !== nothing
                e.explicit_scope = true
                sname = _atom_name(sa)
                if !(sname == "local" || sname == "global")
                    free_foreign_state!(pool, idx)
                    return if PL_error(ld, ERR_DOMAIN, mk_sym(T, :scope), scope)
                        FTRUE
                    else
                        FFALSE
                    end
                end
                e.is_local = sname == "local"
            else
                e.explicit_scope = false
                e.is_local = ld.prolog_flag_table !== nothing   # ATOM_local if there is a local table, else ATOM_global
            end
            if e.is_local && ld.prolog_flag_table === nothing   # if ( !LD->prolog_flag.table ) (upstream 1412ce49)
                free_foreign_state!(pool, idx)
                return FFALSE
            end
        else
            return PL_error(ld, ERR_TYPE, mk_sym(T, :atom), key) ? FTRUE : FFALSE
        end
    elseif ctl == FRG_REDO
        idx = PL_foreign_context_address(h)             # e = ForeignContextPtr(h)
    else                                                # FRG_CUTTED
        idx = PL_foreign_context_address(h)
        idx != 0 && free_foreign_state!(pool, idx)
        return FTRUE
    end
    e = pool.states[idx]

    fid = PL_open_foreign_frame(ld)
    if fid == 0
        free_foreign_state!(pool, idx)
        return FFALSE
    end
    ltab = ld.prolog_flag_table                             # LD->prolog_flag.table
    locked = PL_LOCK_unheld(gd, L_PLFLAG)
    try
        while true
            tab = e.is_local && ltab !== nothing ? ltab : gd.prolog_flag    # e->table_enum's table
            while e.next <= length(tab.entries)
                i = e.next
                e.next += 1
                f = tab.entries[i]
                f === nothing && continue                   # a deleted flag
                fn = tab.names[i]

                if !e.explicit_scope && !e.is_local && ltab !== nothing &&
                    _prolog_flag_table_get(ltab, _atom_word!(ld, fn)) !== nothing
                    continue                                # answered from the thread's table
                end

                if PL_unify_atom(ld, key, fn) &&
                    unify_prolog_flag_value(gd, ld, e.module_, fn, f, value) &&
                    (
                        scope == 0 ||
                        PL_unify_atom(
                            ld,
                            scope,
                            mk_sym(T, e.is_local ? Symbol("local") : Symbol("global"))
                        )
                    ) &&
                    (access == 0 || unify_prolog_flag_access(ld, f, access)) &&
                    (type == 0 || unify_prolog_flag_type(ld, f, type))
                    PL_close_foreign_frame(ld, fid)
                    return PL_retry_address(idx)            # ForeignRedoPtr(e)
                end
                PL_exception(ld, 0) != 0 && PL_clear_exception(ld)
                PL_rewind_foreign_frame(ld, fid)
            end

            if e.is_local
                e.is_local = false                          # on to the global table
                e.next = 1
            else
                break
            end
        end
    finally
        PL_UNLOCK_taken(gd, L_PLFLAG, locked)
    end

    PL_close_foreign_frame(ld, fid)
    free_foreign_state!(pool, idx)
    return FFALSE
end

# PORT: pl-prologflag.c PL_get_prolog_flag
# DIVERGES: the database is an argument; the name is an atom (`T`).
"Unify `value` with the value of the flag `name` (pl-prologflag.c); false if there is no such flag."
function PL_get_prolog_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, value::term_t
)::Bool where {T}
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return false
    key = PL_new_term_ref(ld)
    PL_put_atom(ld, key, name)
    h = foreign_context{T}(FRG_FIRST_CALL, UInt(0), nothing)
    rc = pl_prolog_flag5(gd, ld, key, value, 0, 0, 0, h) != FFALSE
    PL_close_foreign_frame(ld, fid)
    return rc
end

# PORT: pl-prologflag.c PL_current_prolog_flag
# DIVERGES: `ld` as in `lookupFlag`; `type` is one of `:atom`, `:bool`, `:integer` and `:float`, and the value is returned (upstream
# writes it through a pointer); `nothing` when there is no such flag or it has another type. The `:term`
# form is the method with a term reference, which it makes hold the term and returns whether it did.
"The value of the flag `name` if it has the type `type`, else `nothing` (pl-prologflag.c)."
PL_current_prolog_flag(gd::PL_global_data{T}, name::T, type::Symbol) where {T} =
    _prolog_flag_value(
        lookupFlag(gd, _uncounted_atom_word!(gd.atoms, gd.atom_symbols, name)), type
    )
PL_current_prolog_flag(
    gd::PL_global_data{T}, name::T, type::Symbol, ld::Union{Nothing, PL_local_data{T}}
) where {T} = _prolog_flag_value(
    lookupFlag(gd, _uncounted_atom_word!(gd.atoms, gd.atom_symbols, name), ld), type
)

# ORIGINAL (S13JETPKG): the body of the two methods above under a name of its own: called with an engine whose type is not known, the
# four arguments could also mean the method with a term reference.
"The value of the flag `f`, if there is one and it has the type `type`, else `nothing`."
_prolog_flag_value(::Nothing, type::Symbol) = nothing
function _prolog_flag_value(f::prolog_flag{T}, type::Symbol) where {T}
    t = f.flags & FT_MASK
    if type === :atom
        t == FT_ATOM && return f.a
    elseif type === :bool
        t == FT_BOOL && return sym_key(f.a) == sym_key(mk_sym(T, Symbol("true")))
    elseif type === :integer
        t == FT_INTEGER && return f.i
    elseif type === :float
        t == FT_FLOAT && return f.f
    end
    return nothing
end

# ORIGINAL: `PL_current_prolog_flag(name, type)` above returns `Union{Nothing,T,Bool,Int64,Float64}` by the Symbol
# `type`; the `:atom` form the kernel's own callers use is this method, typed, so no caller dispatches at run time (D-0282).
"The atom value of the flag `name`, or `nothing` if there is no such flag or it is not an atom flag (`PL_current_prolog_flag(..., PL_ATOM, &a)`)."
function current_prolog_flag_atom(
    gd::PL_global_data{T}, name::T
)::Union{Nothing, T} where {T}
    f = lookupFlag(gd, _uncounted_atom_word!(gd.atoms, gd.atom_symbols, name))
    f === nothing && return nothing
    (f.flags & FT_MASK) == FT_ATOM && return f.a
    return nothing
end
function current_prolog_flag_atom(
    gd::PL_global_data{T}, name::T, ld::Union{Nothing, PL_local_data{T}}
)::Union{Nothing, T} where {T}
    f = lookupFlag(gd, _uncounted_atom_word!(gd.atoms, gd.atom_symbols, name), ld)
    f === nothing && return nothing
    (f.flags & FT_MASK) == FT_ATOM && return f.a
    return nothing
end

# ORIGINAL: the callers of upstream (`det_goal_error`, `determinism_error`) start from `atom_t a = ATOM_error`
# and call `PL_current_prolog_flag(ATOM_determinism_error, PL_ATOM, &a)`; the kernel's callers compare symbols.
"The flag `determinism_error` as `:error`, `:warning` or `:silent`; `:error` if the flag has no atom value (pl-comp.c, pl-wam.c)."
function determinism_error_flag(ld::PL_local_data{T})::Symbol where {T}
    gd = ld.GD
    gd === nothing && return :error                    # (no database: upstream's `a = ATOM_error`)
    a = current_prolog_flag_atom(gd, mk_sym(T, :determinism_error), ld)
    a === nothing && return :error
    k = sym_key(a)
    k == sym_key(mk_sym(T, :silent)) && return :silent
    k == sym_key(mk_sym(T, :warning)) && return :warning
    return :error
end

"Make the term reference `t` hold the term of the term flag `name`; false if there is no such flag, or another type (pl-prologflag.c `PL_current_prolog_flag`, `PL_TERM`)."
function PL_current_prolog_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, t::term_t
)::Bool where {T}
    f = lookupFlag(gd, _uncounted_atom_word!(gd.atoms, gd.atom_symbols, name, ld), ld)
    f === nothing && return false
    (f.flags & FT_MASK) == FT_TERM || return false
    return PL_recorded(ld, f.t::record{T}, t)
end

# ── setting a flag: the value setters (pl-prologflag.c), R2 F1b ──────────────────────────────────
# The pseudo-flags of pl-index.c and pl-tabling.c (ci_*, the tabling restraints) keep their state as constants here.
# The arithmetic LIMITS (`max_rational_size`, `max_rational_size_action`, `max_integer_size`) are stored by `set_arith_flag` in
# `LD->arith.rat` / `LD->gmp` (AR1-D). `file_name_case_handling` has its setter (`setFileNameCaseHandling`).
# `on_error`/`on_warning` are checked and stored (the `halt`/`status` actions belong to the toplevel).
# The term reference holding the atom `a` (`PL_put_atom` into a fresh reference), for an error's culprit.
function _flag_atom_ref(ld::PL_local_data{T}, a::T)::term_t where {T}
    t = PL_new_term_ref(ld)
    PL_put_atom(ld, t, a)
    return t
end

# PORT: pl-prologflag.c setRationalSyntax
# DIVERGES: as `setBackQuotes`.
"`flags` with the rational syntax the atom `a` names (`natural`, `compatibility`), or `nothing` after `domain_error(rational_syntax, A)` (pl-prologflag.c)."
function setRationalSyntax(
    ld::PL_local_data{T}, a::T, flags::UInt32
)::Union{Nothing, UInt32} where {T}
    k = sym_key(a)
    if k == sym_key(mk_sym(T, :natural))
        f = RAT_NATURAL
    elseif k == sym_key(mk_sym(T, :compatibility))
        f = RAT_COMPAT
    else
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :rational_syntax), _flag_atom_ref(ld, a))
        return nothing
    end

    flags &= ~RAT_MASK
    flags |= f

    return flags
end

# PORT: pl-read.c var_prefix_code
# DIVERGES: the local data `ld` is an argument that binds the term type `T` (`a` may be a subtype of it).
"The code of the character `var_prefix` names — `false` 0, `true` `_`, a one-character atom that is `_` or an ASCII symbol character other than `.` and `` ` `` — or -1 (pl-read.c)."
function var_prefix_code(::PL_local_data{T}, a::T)::Int where {T}
    k = sym_key(a)
    k == sym_key(mk_sym(T, Symbol("false"))) && return 0
    k == sym_key(mk_sym(T, Symbol("true"))) && return Int('_')
    txt = _atom_name(a)
    if length(txt) == 1
        c = Int(first(txt))
        if c == Int('_') || (c < 0x80 && PlSymbolW(c) && c != Int('.') && c != Int('`'))
            return c
        end
    end
    return -1
end

# PORT: pl-read.c get_var_prefix_ex
# DIVERGES: the code is returned, `nothing` after the error is raised.
"The `var_prefix` code the term `t` holds, or `nothing` after `type_error`/`domain_error(var_prefix, T)` (pl-read.c)."
function get_var_prefix_ex(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    a = PL_get_atom_ex(ld, t)
    a === nothing && return nothing
    c = var_prefix_code(ld, a)
    if c < 0
        PL_domain_error(ld, "var_prefix", t)
        return nothing
    end
    return c
end

# PORT: pl-prologflag.c setVarPrefix
# DIVERGES: returns the normalised atom (`true` is `_`), or `nothing` after the error is raised, where upstream
# writes it through `a`.
"Set the `var_prefix` of the module `m` from the term `value` (an atom, `true` an alias for `_`); the atom the flag then holds, or `nothing` (pl-prologflag.c)."
function setVarPrefix(
    ld::PL_local_data{T}, value::term_t, m::module_t{T}
)::Union{Nothing, T} where {T}
    c = get_var_prefix_ex(ld, value)
    c === nothing && return nothing
    m.var_prefix = c
    return c != 0 ? mk_sym(T, Symbol(Char(c))) : mk_sym(T, Symbol("false"))
end

# PORT: pl-prologflag.c setUnknown
# DIVERGES: the database is an argument.
"Set the `unknown` flag of the module `m` from the atom `a` (`error`, `warning`, `fail`); in `user` and `system` a value other than `error` warns, and in `system` it is refused outside system mode (pl-prologflag.c)."
function setUnknown(
    gd::PL_global_data{T}, ld::PL_local_data{T}, value::term_t, a::T, m::module_t{T}
)::Bool where {T}
    flags = m.flags & ~UNKNOWN_MASK
    k = sym_key(a)
    if k == sym_key(mk_sym(T, :error))
        flags |= UNKNOWN_ERROR
    elseif k == sym_key(mk_sym(T, :warning))
        flags |= UNKNOWN_WARNING
    elseif k == sym_key(mk_sym(T, :fail))
        flags |= UNKNOWN_FAIL
    else
        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :unknown), value)
    end

    if (flags & UNKNOWN_ERROR) == 0 &&
        (m.index == MODULE_user(gd).index || m.index == MODULE_system(gd).index)
        if m.index == MODULE_system(gd).index && !SYSTEM_MODE(ld)
            key = _flag_atom_ref(ld, mk_sym(T, :unknown))
            return PL_error(
                ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :modify), mk_sym(T, :flag), key
            )
        end

        if !SYSTEM_MODE(ld)
            msg = _flag_atom_ref(ld, mk_sym(T, :unknown_in_module_user))
            printMessage(ld, :warning, msg) || return false
        end
    end

    m.flags = flags

    return true
end

# PORT: pl-prologflag.c setUnknownOption
"Set the `unknown_option` flag from the atom `a` (`ignore`, `warning`, `error`) (pl-prologflag.c)."
function setUnknownOption(ld::PL_local_data{T}, value::term_t, a::T)::Bool where {T}
    k = sym_key(a)
    if k == sym_key(mk_sym(T, :ignore))
        ld.prolog_flag_unknown_option = OPT_UNKNOWN_IGNORE
    elseif k == sym_key(mk_sym(T, :warning))
        ld.prolog_flag_unknown_option = OPT_UNKNOWN_WARNING
    elseif k == sym_key(mk_sym(T, :error))
        ld.prolog_flag_unknown_option = OPT_UNKNOWN_ERROR
    else
        return PL_domain_error(ld, "unknown_option", value)
    end
    return true
end

# PORT: pl-prologflag.c checkOnError
"Whether the atom `a` is a valid action of the flag `key` (`on_error`, `on_warning`): `print`, `halt` or `status`; else `domain_error(Key, Value)` (pl-prologflag.c)."
function checkOnError(ld::PL_local_data{T}, value::term_t, a::T, key::T)::Bool where {T}
    k = sym_key(a)
    if k == sym_key(mk_sym(T, :print)) ||
        k == sym_key(mk_sym(T, :halt)) ||
        k == sym_key(mk_sym(T, :status))
        return true
    end
    return PL_error(ld, ERR_DOMAIN, key, value)
end

# PORT: pl-prologflag.c setWriteAttributes
"Set the `write_attributes` flag from the atom `a` (`ignore`, `dots`, `write`, `portray`) (pl-prologflag.c)."
function setWriteAttributes(ld::PL_local_data{T}, a::T)::Bool where {T}
    mask = writeAttributeMask(ld, a)
    if mask != 0
        ld.prolog_flag_write_attributes = mask
        return true
    end
    return PL_error(ld, ERR_DOMAIN, mk_sym(T, :write_attributes), _flag_atom_ref(ld, a))
end

# PORT: pl-prologflag.c setAccessLevelFromAtom
# DIVERGES: pl-init.c's `getAccessLevelMask` is inlined: `user` and `system`.
"Set the engine's access level from the atom `a` (`user`, `system`) (pl-prologflag.c)."
function setAccessLevelFromAtom(ld::PL_local_data{T}, a::T)::Bool where {T}
    k = sym_key(a)
    if k == sym_key(mk_sym(T, :user))
        setAccessLevel!(ld, ACCESS_LEVEL_USER)
    elseif k == sym_key(mk_sym(T, :system))
        setAccessLevel!(ld, ACCESS_LEVEL_SYSTEM)
    else
        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :access_level), _flag_atom_ref(ld, a))
    end
    return true
end

# PORT: pl-prologflag.c getOccursCheckMask
# DIVERGES: the local data `ld` is an argument that binds the term type `T` (`a` may be a subtype of it).
"The `occurs_check_t` the atom `a` names (`false`, `true`, `error`), or `nothing` (pl-prologflag.c)."
function getOccursCheckMask(
    ::PL_local_data{T}, a::T
)::Union{Nothing, occurs_check_t} where {T}
    k = sym_key(a)
    k == sym_key(mk_sym(T, Symbol("false"))) && return OCCURS_CHECK_FALSE
    k == sym_key(mk_sym(T, Symbol("true"))) && return OCCURS_CHECK_TRUE
    k == sym_key(mk_sym(T, :error)) && return OCCURS_CHECK_ERROR
    return nothing
end

# PORT: pl-prologflag.c setOccursCheck
# DIVERGES: the local data `ld` is an argument (upstream's `GET_LD`). Since VMIC1 it runs `updateAlerted`, which refreshes
# `LD->slow_unify` (src/pl-wam.jl).
"Set the `occurs_check` flag from the atom `a` and refresh `ld.slow_unify` (pl-prologflag.c)."
function setOccursCheck(ld::PL_local_data{T}, a::T)::Bool where {T}
    v = getOccursCheckMask(ld, a)
    if v !== nothing                                # if ( getOccursCheckMask(a, &LD->prolog_flag.occurs_check) )
        ld.prolog_flag_occurs_check = v
        updateAlerted(ld)                           # { updateAlerted(LD);
        return true
    end
    return PL_error(ld, ERR_DOMAIN, mk_sym(T, :occurs_check), _flag_atom_ref(ld, a))
end

# PORT: pl-prologflag.c setFileNameCaseHandlingName
# DIVERGES: the local data is an argument (upstream's `GET_LD`); `name` is a Julia string (`const char *`).
"Set the file-name case bits of the mask from `case_sensitive`, `case_preserving` or `case_insensitive`; false for another name (pl-prologflag.c)."
function setFileNameCaseHandlingName(ld::PL_local_data, name::AbstractString)::Bool
    if name == "case_sensitive"
        setPrologFlagMask!(ld, PLFLAG_FILE_CASE)
        setPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)
    elseif name == "case_preserving"
        setPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)
        clearPrologFlagMask!(ld, PLFLAG_FILE_CASE)
    elseif name == "case_insensitive"
        clearPrologFlagMask!(ld, PLFLAG_FILE_CASE)
        clearPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)
    else
        return false
    end
    return true
end

# PORT: pl-prologflag.c setFileNameCaseHandling
"Set the `file_name_case_handling` flag from the atom `a`; else `domain_error(file_name_case_handling, A)` (pl-prologflag.c)."
function setFileNameCaseHandling(ld::PL_local_data{T}, a::T)::Bool where {T}
    if !setFileNameCaseHandlingName(ld, _atom_name(a))
        return PL_error(
            ld, ERR_DOMAIN, mk_sym(T, :file_name_case_handling), _flag_atom_ref(ld, a)
        )
    end
    return true
end

# PORT: pl-prologflag.c setGCCode
# SYNC: 11.1.0 77c3148da
# DIVERGES: the local data `ld` is an argument (upstream: `GET_LD`); the error takes the atom's reference (`_flag_atom_ref`, as `setOccursCheck`).
"Set the `gc_code` flag, what code is garbage collected, from the atom `a` (`false`, `clause`, `procedure` or `module`) (pl-prologflag.c)."
function setGCCode(ld::PL_local_data{T}, a::T)::Bool where {T}
    k = sym_key(a)
    if k == sym_key(mk_sym(T, Symbol("false")))                 # (`:false` is the Bool)
        level = GC_CODE_FALSE
    elseif k == sym_key(mk_sym(T, :clause))
        level = GC_CODE_CLAUSE
    elseif k == sym_key(mk_sym(T, :procedure))
        level = GC_CODE_PROCEDURE
    elseif k == sym_key(mk_sym(T, :module))
        level = GC_CODE_MODULE
    else
        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :gc_code), _flag_atom_ref(ld, a))
    end

    @atomic _query_gd(ld).modules.gc_sync.gc_level = level  # GD->clauses.gc_level
    return true
end

# PORT: pl-prologflag.c setIncomparable
# DIVERGES: the local data `ld` is an argument (upstream: `GET_LD`); no `PL_new_term_ref`/`PL_put_atom`: the error takes the atom's
# reference (`_flag_atom_ref`, as `setOccursCheck`). A new thread gets the value of its creator (`copy_local_data!`, pl-thread.c:2299).
"Set the `incomparable` flag from the atom `a` (`arbitrary` or `error`) (pl-prologflag.c); it decides what compare/3 does with two terms no order exists between."
function setIncomparable(ld::PL_local_data{T}, a::T)::Bool where {T}
    k = sym_key(a)
    karb = sym_key(mk_sym(T, :arbitrary))               # ATOM_arbitrary
    kerr = sym_key(mk_sym(T, :error))                   # ATOM_error
    if k == karb || k == kerr
        ld.prolog_flag_incomparable_error = (k == kerr)
        return true
    end
    return PL_error(ld, ERR_DOMAIN, mk_sym(T, :incomparable), _flag_atom_ref(ld, a))
end

# PORT: pl-prologflag.c setEncoding
# DIVERGES: as `setIncomparable`.
"Set the default encoding of new streams from the atom `a` (pl-prologflag.c)."
function setEncoding(ld::PL_local_data{T}, a::T)::Bool where {T}
    enc = PL_atom_to_encoding(a)
    if enc == ENC_UNKNOWN
        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :encoding), _flag_atom_ref(ld, a))
    end
    ld.encoding = enc
    return true
end

# PORT: pl-prologflag.c setUnicodeAtoms
# DIVERGES: as `setIncomparable`.
"Set the `unicode_atoms` flag from the atom `a` (`accept`, `nfc`, `error`, `reject`) (pl-prologflag.c)."
function setUnicodeAtoms(ld::PL_local_data{T}, a::T)::Bool where {T}
    mode = atom_to_unicode_atoms_ex(ld, a, true)
    mode === nothing && return false
    ld.unicode_atoms = mode
    return true
end

# PORT: pl-prologflag.c setStreamTypeCheck
"Set the `stream_type_check` flag from the atom `a` (`false`, `loose`, `true`) (pl-prologflag.c)."
function setStreamTypeCheck(ld::PL_local_data{T}, a::T)::Bool where {T}
    k = sym_key(a)
    if k == sym_key(mk_sym(T, Symbol("false")))
        check = ST_FALSE
    elseif k == sym_key(mk_sym(T, :loose))
        check = ST_LOOSE
    elseif k == sym_key(mk_sym(T, Symbol("true")))
        check = ST_TRUE
    else
        return PL_error(
            ld, ERR_DOMAIN, mk_sym(T, :stream_type_check), _flag_atom_ref(ld, a)
        )
    end
    ld.IO_stream_type_check = check
    return true
end

# PORT: pl-prologflag.c setAutoload
# DIVERGES: the local data is an argument (upstream's `GET_LD`). Only `false` and not-`false` matter to the C side
# (the mask bit `PLFLAG_AUTOLOAD`); the Prolog side (`autoload_in/3`, boot/autoload.pl) tells `explicit`, `user` and
# `user_or_explicit` from `true`. Upstream's setter alone checks the domain (AUTOLOAD1 ruling Q7).
"Set the mask bit `PLFLAG_AUTOLOAD` from the atom `a` (`false` clears it; `explicit`, `true`, `user`, `user_or_explicit` set it), else `domain_error(autoload, A)` (pl-prologflag.c)."
function setAutoload(ld::PL_local_data{T}, a::T)::Bool where {T}
    k = sym_key(a)
    if k == sym_key(mk_sym(T, Symbol("false")))
        clearPrologFlagMask!(ld, PLFLAG_AUTOLOAD)
    elseif k == sym_key(mk_sym(T, :explicit)) ||
        k == sym_key(mk_sym(T, Symbol("true"))) ||
        k == sym_key(mk_sym(T, :user)) ||
        k == sym_key(mk_sym(T, :user_or_explicit))
        setPrologFlagMask!(ld, PLFLAG_AUTOLOAD)
    else
        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :autoload), _flag_atom_ref(ld, a))
    end
    return true
end

# PORT: pl-prologflag.c propagateAutoload
# DIVERGES: the database and the local data are arguments; `PL_predicate("set_autoload", 1, "$autoload")` is
# `lookupProcedure` in `lookupModule`'s module (both create what is not there), looked up on each call. Before
# boot/autoload.pl is loaded `$autoload:set_autoload/1` has no clauses, so a call outside the boot session raises
# the existence error upstream raises too (`PL_Q_PASS_EXCEPTION`).
"Tell the Prolog side that `autoload` is set to the term `val`: `\$autoload:set_autoload(Val)`, not in the boot session (pl-prologflag.c)."
function propagateAutoload(
    gd::PL_global_data{T}, ld::PL_local_data{T}, val::term_t
)::Bool where {T}
    gd.bootsession && return true
    pred = lookupProcedure(
        mk_sym(T, :set_autoload), 1, lookupModule(gd, mk_sym(T, Symbol("\$autoload")))
    )
    av = PL_new_term_refs(ld, 2)
    return PL_put_term(ld, av, val) &&
           PL_call_predicate(gd, ld, nothing, PL_Q_PASS_EXCEPTION, pred, av)
end

# PORT: pl-prologflag.c setTheme
# DIVERGES: the database and the local data are arguments; `PL_predicate("theme_changed", 1, "$toplevel")` is `lookupProcedure` in
# `lookupModule`'s module, looked up on each call (as `propagateAutoload`). The kernel's boot image holds boot/toplevel.pl, so
# `$toplevel:theme_changed/1` (`forall(prolog:theme_hook(Theme), true)`) is defined after the boot; in the boot session the call is skipped.
"Store `a` as the value of the flag `theme` after `\$toplevel:theme_changed(a)` ran, not in the boot session; false with the exception pending if the hook raised (pl-prologflag.c)."
function setTheme(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, a::T
)::Bool where {T}
    sym_key(a) == sym_key(f.a) && return true

    if !gd.bootsession
        pred = lookupProcedure(
            mk_sym(T, :theme_changed), 1, lookupModule(gd, mk_sym(T, Symbol("\$toplevel")))
        )
        fid = PL_open_foreign_frame(ld)
        av = PL_new_term_ref(ld)
        rc =
            PL_put_atom(ld, av, a) &&
            PL_call_predicate(gd, ld, nothing, PL_Q_PASS_EXCEPTION, pred, av)
        PL_close_foreign_frame(ld, fid)
        rc || return false
    end

    lock_shared_value(gd, f)
    set_flag_atom(ld, f, a)
    unlock_shared_value(gd, f)

    return true
end

# ── changing a flag: oneof, keep_flag, new_prolog_flag, set_flag_value (pl-prologflag.c), R2 F1b ─────
# ORIGINAL (pl-prologflag.c `PSEUDO_FLAG`): the value `set_prolog_flag_unlocked` answers for a flag that lives
# outside the table (the arithmetic, clause-indexing and tabling-restraint flags).
"The marker `set_prolog_flag_unlocked` returns for a pseudo flag (pl-prologflag.c `PSEUDO_FLAG`)."
struct PseudoFlag end
const PSEUDO_FLAG = PseudoFlag()

# PORT: pl-prologflag.c FF_COPY_FLAGS
"The attributes a flag created from another's definition copies (pl-prologflag.c `FF_COPY_FLAGS`)."
const FF_COPY_FLAGS = FF_READONLY | FF_WARN_NOT_ACCESSED | FF_SHARED

# PORT: pl-prologflag.c free_oneof
# DIVERGES: the local data is an argument (the atom table); the record itself (`freeHeap`) is the garbage collector's. Called where the
# count of references reaches 0, as upstream.
"Free the `oneof_t` `of`, whose last reference is gone: drop the reference on each of its atoms (pl-prologflag.c)."
function free_oneof(ld::PL_local_data{T}, of::oneof_t{T})::Nothing where {T}
    for a in of.values
        PL_unregister_atom(ld, a)
    end
    return nothing
end

# PORT: pl-prologflag.c create_oneof
# DIVERGES: a list that is no proper list of atoms answers `nothing`, as upstream's NULL
# (the `type_error(atom, X)` of an element is raised, a tail that is no `[]` raises nothing).
"The `oneof_t` of the list of atoms `atoms` (one reference), or `nothing` (pl-prologflag.c)."
function create_oneof(
    ld::PL_local_data{T}, atoms::term_t
)::Union{Nothing, oneof_t{T}} where {T}
    tail = PL_copy_term_ref(ld, atoms)
    head = PL_new_term_ref(ld)
    values = T[]
    while PL_get_list(ld, tail, head, tail)
        a = PL_get_atom_ex(ld, head)
        a === nothing && return nothing
        push!(values, a)
    end
    PL_get_nil(ld, tail) || return nothing

    for a in values
        PL_register_atom(ld, a)                             # the partner is free_oneof
    end
    return oneof_t{T}(values, 1)
end

# PORT: pl-prologflag.c oneof_equal
# SYNC 11.0.4: 8f911f8a6
"Whether `a` and `b` hold the same atoms in the same order, or both are `nothing` (pl-prologflag.c)."
function oneof_equal(
    a::Union{Nothing, oneof_t{T}}, b::Union{Nothing, oneof_t{T}}
)::Bool where {T}
    a === b && return true
    (a === nothing || b === nothing || length(a.values) != length(b.values)) && return false
    for i in eachindex(a.values)
        sym_key(a.values[i]) != sym_key(b.values[i]) && return false
    end

    return true
end

# PORT: pl-prologflag.c set_oneof
# SYNC 11.0.4: 8f911f8a6 (an equal `oneof` is left: the flag may be a published one)
# DIVERGES: the local data `ld` is an argument that binds the term type `T`
# (with `f` and `of` both `nothing`, `T` is otherwise unbound: UndefVarError).
"Make `of` the `oneof` of the flag `f` on creation (`FF_ISCREATE`), dropping the reference to its old one (pl-prologflag.c)."
function set_oneof(
    ld::PL_local_data{T}, f::Union{Nothing, prolog_flag{T}, PseudoFlag},
    of::Union{Nothing, oneof_t{T}}, flags::UInt32
)::Nothing where {T}
    if f isa prolog_flag{T} && of !== nothing && (flags & FF_ISCREATE) != 0 &&
        !oneof_equal(f.oneof, of)
        old = f.oneof
        if old !== nothing
            old.references -= 1
            old.references == 0 && free_oneof(ld, old)
        end
        f.oneof = of
        of.references += 1
    end
    return nothing
end

# PORT: pl-prologflag.c check_oneof_flag
# DIVERGES: the exception is built on the term references (`PL_unify_term`'s `PL_FUNCTOR`, `PL_TERM`, `PL_ATOM`,
# `PL_VARIABLE` arguments); `error` is a Boolean.
"Whether the atom `a` is one of the values of `of` (always, without one); with `error`, raise `error(domain_error(oneof(List), A), _)` if not (pl-prologflag.c)."
function check_oneof_flag(
    ld::PL_local_data{T}, of::Union{Nothing, oneof_t{T}}, a::T, error::Bool
)::Bool where {T}
    if of !== nothing
        for v in of.values
            sym_key(v) == sym_key(a) && return true
        end

        if error
            dom = PL_new_term_ref(ld)
            ex = PL_new_term_ref(ld)
            put_oneof(ld, dom, of)
            formal = _message_term(ld, :domain_error, dom, _err_atom(ld, a))
            var = PL_new_term_ref(ld)
            PL_put_variable(ld, var)
            PL_cons_functor(ld, ex, _err_functor(ld, :error, 2), formal, var)
            return PL_raise_exception(ld, ex)
        else
            return false
        end
    end

    return true
end

# PORT: pl-prologflag.c set_flag_type
"Give the flag `f` the type of `flags` (pl-prologflag.c)."
function set_flag_type(f::prolog_flag, flags::UInt32)::Bool
    f.flags = (f.flags & ~FT_MASK) | (flags & FT_MASK)
    return true
end

# PORT: pl-prologflag.c set_flag_atom
# DIVERGES: the local data is an argument (the atom table).
"Make the atom `a` the value of the flag `f` (pl-prologflag.c)."
function set_flag_atom(ld::PL_local_data{T}, f::prolog_flag{T}, a::T)::Bool where {T}
    if sym_key(f.a) != sym_key(a)
        PL_unregister_atom(ld, f.a)
        PL_register_atom(ld, a)
        f.a = a
    end
    return true
end

# PORT: pl-prologflag.c clean_prolog_flag
# DIVERGES: the local data is an argument (the atom table); `freeHeap` is the garbage collector's;
# `memset(&f->value, 0, …)` is the zero of each member's field. The `oneof` stays with its flag while another flag
# holds a reference, as upstream's.
"Empty the flag `f`: it becomes an integer flag without value, its pushed values dropped (pl-prologflag.c)."
function clean_prolog_flag(ld::PL_local_data{T}, f::prolog_flag{T})::Nothing where {T}
    type = f.flags & FT_MASK
    t = f.t
    if (f.flags & FF_PUSH_ABSENT) == 0 && type == FT_TERM && t !== nothing
        PL_erase(ld, t)                                 # PL_erase(f->value.t)
    end
    set_flag_type(f, FT_INTEGER)
    if (f.flags & FF_PUSH_ABSENT) == 0 && type == FT_ATOM
        PL_unregister_atom(ld, f.a)
    end
    f.a = mk_sym(T, Symbol("false"))
    f.i = 0
    f.f = 0.0
    f.t = nothing

    of = f.oneof
    if of !== nothing
        of.references -= 1
        if of.references == 0
            f.oneof = nothing
            free_oneof(ld, of)
        end
    end

    p = f.pushed
    while p !== nothing
        f.pushed = p.pushed
        p.pushed = nothing
        clean_prolog_flag(ld, p)
        p = f.pushed
    end
    return nothing
end

# PORT: pl-prologflag.c keep_flag_unchanged
# SYNC 11.0.4: 8f911f8a6
"True if `keep_flag` keeps `f` as it is and `set_oneof` does not change it (pl-prologflag.c)."
function keep_flag_unchanged(
    ld::PL_local_data{T}, f::prolog_flag{T}, flags::UInt32, of::Union{Nothing, oneof_t{T}}
)::Bool where {T}
    (flags & FF_KEEP) == 0 && return false
    if of !== nothing
        return check_oneof_flag(ld, of, f.a, false) &&
               ((flags & FF_ISCREATE) == 0 || oneof_equal(f.oneof, of))
    end
    return (flags & FT_MASK) == (f.flags & FT_MASK)
end

# PORT: pl-prologflag.c keep_flag
# DIVERGES: the database and the local data are arguments; the answer is an `Int`, upstream's: 1 the flag stays
# as it is, 0 it is altered and the caller sets the value, -1 an error is raised.
# `f2 = *f` is a shallow copy (`prolog_flag`'s fields).
"With `FF_KEEP`: 1 if the flag `f` keeps its definition, else (after the converted or the warning) 0; -1 after an error. Without it, 0 (pl-prologflag.c)."
function keep_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, k::T, f::prolog_flag{T}, flags::UInt32,
    of::Union{Nothing, oneof_t{T}}, value::term_t
)::Int where {T}
    (flags & FF_KEEP) == 0 && return 0

    if of !== nothing
        check_oneof_flag(ld, of, f.a, false) && return 1
    elseif (flags & FT_MASK) == (f.flags & FT_MASK)
        return 1
    else
        ftype = f.flags & FT_MASK
        rc = -2                                         # not converted

        lock_shared_value(gd, f)
        target = flags & FT_MASK
        if target == FT_FROM_VALUE
            rc = 1
        elseif target == FT_ATOM
            if ftype == FT_BOOL
                rc = set_flag_type(f, flags) ? 1 : 0
            end
        elseif target == FT_BOOL
            if ftype == FT_ATOM
                bv = atom_to_bool(ld, f.a)
                if bv !== nothing
                    set_flag_type(f, flags)
                    rc =
                        if set_flag_atom(
                            ld, f, mk_sym(T, bv ? Symbol("true") : Symbol("false"))
                        )
                            1
                        else
                            0
                        end
                end
            end
        elseif target == FT_FLOAT
            if ftype == FT_INTEGER
                f.f = Float64(f.i)
                rc = set_flag_type(f, flags) ? 1 : 0
            end
        elseif target == FT_TERM
            v = PL_new_term_ref(ld)
            if unify_prolog_flag_value(gd, ld, MODULE_user(gd).index, k, f, v)
                f.t = PL_record(ld, v)
                rc = set_flag_type(f, flags) ? 1 : 0
            else
                rc = -1
            end
        end
        unlock_shared_value(gd, f)
        rc != -2 && return rc
    end

    f2 = prolog_flag{T}(flags, f.index, f.a, f.i, f.f, f.t, of, f.special, f.pushed)    # f2 = *f; f2.oneof, f2.flags
    type = PL_new_term_ref(ld)
    preset = PL_new_term_ref(ld)
    unify_prolog_flag_type(ld, f2, type) || return -1
    unify_prolog_flag_value(gd, ld, MODULE_user(gd).index, k, f, preset) || return -1
    msg = _message_term(
        ld, :prolog_flag_invalid_preset, _err_atom(ld, k), preset, type, value
    )
    printMessage(ld, :warning, msg) || return -1

    clean_prolog_flag(ld, f)
    set_flag_type(f, flags)
    set_oneof(ld, f, of, flags)

    return 0
end

# PORT: pl-prologflag.c new_prolog_flag
# DIVERGES: the local data is an argument; `nothing` after the error is raised (upstream's NULL); an `int64_t` is
# `PL_get_long` (LP64); no `allocHeapOrHalt`.
"A new flag of the type `flags` says, with the value of the term `value` (the type taken from it for `FT_FROM_VALUE`), or `nothing` (pl-prologflag.c)."
function new_prolog_flag(
    ld::PL_local_data{T}, value::term_t, flags::UInt32
)::Union{Nothing, prolog_flag{T}} where {T}
    f = prolog_flag{T}(UInt32(0), mk_sym(T, Symbol("false")))
    type = flags & FT_MASK

    if type == FT_FROM_VALUE
        a = PL_get_atom(ld, value)
        if a !== nothing
            bv = atom_to_bool(ld, a)
            if bv !== nothing
                f.a = mk_sym(T, bv ? Symbol("true") : Symbol("false"))
                f.flags = FT_BOOL
            else
                f.a = a
                f.flags = FT_ATOM
            end
            PL_register_atom(ld, f.a)
        elseif (i = PL_get_int64(ld, value)) !== nothing
            f.flags = FT_INTEGER
            f.i = i
        elseif (d = PL_get_float(ld, value)) !== nothing
            f.flags = FT_FLOAT
            f.f = d
        else
            f.flags = FT_TERM
            if ground_cells(ld, -(value + 1)) != 0              # !PL_is_ground(value)
                PL_error(ld, ERR_INSTANTIATION)
                return nothing
            end
            f.t = PL_record(ld, value)
        end
    elseif type == FT_ATOM
        a = PL_get_atom_ex(ld, value)
        a === nothing && return nothing
        f.a = a
        f.flags = FT_ATOM
        PL_register_atom(ld, a)
    elseif type == FT_BOOL
        b = PL_get_stdbool_ex(ld, value)
        b === nothing && return nothing
        f.flags = FT_BOOL
        f.a = mk_sym(T, b ? Symbol("true") : Symbol("false"))
    elseif type == FT_INTEGER
        i = PL_get_int64_ex(ld, value)
        i === nothing && return nothing
        f.i = i
        f.flags = FT_INTEGER
    elseif type == FT_FLOAT
        d = PL_get_float_ex(ld, value)
        d === nothing && return nothing
        f.f = d
        f.flags = FT_FLOAT
    elseif type == FT_TERM
        if ground_cells(ld, -(value + 1)) != 0                  # !PL_is_ground(value)
            PL_error(ld, ERR_INSTANTIATION)
            return nothing
        end
        f.t = PL_record(ld, value)
        f.flags = FT_TERM
    end
    f.flags |= (flags & FF_COPY_FLAGS)

    return f
end

# ── special flags (pl-prologflag.c, SYNC 11.0.4: d05ef95f5) ──────────────────────────────────────
# Some flags are more than the value in their record. The record names a `flag_special` that is attached when the record is made
# (see `find_special_flag`):
#   - `get`, if not 0, computes the value. The value in the record is not used.
#   - `set`, if not 0, validates the new value and realises its side effects. It is called with the value converted to the type `type` of the
#     flag in `v`, which it may modify. It returns `FLAG_SET_STORE` to store `v` in the flag, `FLAG_SET_DONE` if it stored the value itself or
#     0 on failure.
#   - `FS_PSEUDO` flags keep their value elsewhere. The value is not stored, and these flags are never localised.
# Of the getters: `gd` and `ld` are arguments, `m` is the module's record, `k` the flag's name and `val` the term to unify.
# Of the setters: the same, `f` is the flag's record, `value` the term given and `v` its converted value.
# PORT: pl-prologflag.c FLAG_SET_STORE
"A setter's answer: store the value in the flag (pl-prologflag.c)."
const FLAG_SET_STORE = 1
# PORT: pl-prologflag.c FLAG_SET_DONE
"A setter's answer: it stored the value itself (pl-prologflag.c)."
const FLAG_SET_DONE = 2
# PORT: pl-prologflag.c FS_PSEUDO
"The value of the flag is kept elsewhere (pl-prologflag.c)."
const FS_PSEUDO = 0x00000001

# PORT: pl-prologflag.c SETRC
"The answer of a setter whose function returned `g` (pl-prologflag.c)."
SETRC(g::Bool)::Int = g ? FLAG_SET_STORE : 0

# PORT: pl-prologflag.c BOOLV
"The new value of a Boolean flag (pl-prologflag.c)."
BOOLV(v::flag_value{T}) where {T} = sym_key(v.a) == sym_key(mk_sym(T, Symbol("true")))

# getters
# PORT: pl-prologflag.c fget_character_escapes
"The flag `character_escapes` of the module `m` (pl-prologflag.c)."
function fget_character_escapes(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    return PL_unify_bool(ld, val, (m.flags & M_CHARESCAPE) != 0)
end

# PORT: pl-prologflag.c fget_var_prefix
"The flag `var_prefix` of the module `m`: its character, or `false` (pl-prologflag.c)."
function fget_var_prefix(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    # m->var_prefix ? codeToAtom(m->var_prefix) : ATOM_false
    v = m.var_prefix != 0 ? Symbol(Char(m.var_prefix)) : Symbol("false")   # (`:false` is the Bool)
    return PL_unify_atom(ld, val, mk_sym(T, v))
end

# PORT: pl-prologflag.c fget_double_quotes
"The flag `double_quotes` of the module `m` (pl-prologflag.c)."
function fget_double_quotes(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    if (m.flags & DBLQ_CHARS) != 0
        v = :chars
    elseif (m.flags & DBLQ_ATOM) != 0
        v = :atom
    elseif (m.flags & DBLQ_STRING) != 0
        v = :string
    else
        v = :codes
    end
    return PL_unify_atom(ld, val, mk_sym(T, v))
end

# PORT: pl-prologflag.c fget_back_quotes
"The flag `back_quotes` of the module `m` (pl-prologflag.c)."
function fget_back_quotes(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    if (m.flags & BQ_STRING) != 0
        v = :string
    elseif (m.flags & BQ_CODES) != 0
        v = :codes
    elseif (m.flags & BQ_CHARS) != 0
        v = :chars
    else
        v = :symbol_char
    end
    return PL_unify_atom(ld, val, mk_sym(T, v))
end

# PORT: pl-prologflag.c fget_rational_syntax
"The flag `rational_syntax` of the module `m` (pl-prologflag.c)."
function fget_rational_syntax(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    v = (m.flags & RAT_MASK) == RAT_NATURAL ? :natural : :compatibility
    return PL_unify_atom(ld, val, mk_sym(T, v))
end

# PORT: pl-prologflag.c fget_var_tag
"The flag `var_tag` of the module `m` (pl-prologflag.c)."
function fget_var_tag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    return PL_unify_atom(ld, val, getVarTagFlag(T, m.flags))
end

# PORT: pl-prologflag.c fget_unknown
"The flag `unknown` as the module `m` sees it (pl-prologflag.c)."
function fget_unknown(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    u = getUnknownModule(gd, m)
    u == UNKNOWN_ERROR && return PL_unify_atom(ld, val, mk_sym(T, :error))
    u == UNKNOWN_WARNING && return PL_unify_atom(ld, val, mk_sym(T, :warning))
    u == UNKNOWN_FAIL && return PL_unify_atom(ld, val, mk_sym(T, :fail))
    return false
end

# PORT: pl-prologflag.c fget_system_thread_id
"The flag `system_thread_id`: the OS id of the calling thread, `system_thread_id(NULL)` (pl-prologflag.c)."
function fget_system_thread_id(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    return PL_unify_integer(ld, val, system_thread_id(ld))
end

# PORT: pl-prologflag.c fget_debug
"The flag `debug`: `debugstatus.debugging` (pl-prologflag.c)."
function fget_debug(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    return PL_unify_bool_ex(ld, val, ld.debugstatus_debugging)
end

# PORT: pl-prologflag.c fget_debugger_show_context
"The flag `debugger_show_context`: `debugstatus.showContext` (pl-prologflag.c)."
function fget_debugger_show_context(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    return PL_unify_bool_ex(ld, val, ld.debugstatus_showContext)
end

# PORT: pl-prologflag.c fget_break_level
"The flag `break_level`; fails outside a toplevel (pl-prologflag.c)."
function fget_break_level(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    bl = currentBreakLevel(ld)
    return bl >= 0 && PL_unify_integer(ld, val, bl)
end

# PORT: pl-prologflag.c fget_access_level
"The flag `access_level`: `system` in system mode, else `user` (pl-prologflag.c)."
function fget_access_level(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    return PL_unify_atom(ld, val, mk_sym(T, SYSTEM_MODE(ld) ? :system : :user))     # accessLevel()
end

# PORT: pl-prologflag.c fget_stack_limit
# DIVERGES: the kernel counts words, the flag bytes.
"The flag `stack_limit`: `LD->stacks.limit`, in bytes (pl-prologflag.c)."
function fget_stack_limit(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    return PL_unify_int64(ld, val, ld.stacks_limit * 8)
end

# setters for Booleans
# PORT: pl-prologflag.c fset_character_escapes
"Set `character_escapes` of the module `m` (pl-prologflag.c)."
function fset_character_escapes(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    if BOOLV(v)
        m.flags |= M_CHARESCAPE
    else
        m.flags &= ~M_CHARESCAPE
    end
    return FLAG_SET_STORE
end

# PORT: pl-prologflag.c fset_debug
"Set the flag `debug`: change the debug mode (pl-prologflag.c)."
function fset_debug(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    if BOOLV(v)
        return SETRC(debugmode(ld, true, nothing, DBG_ALL))
    else
        return SETRC(
            tracemode(ld, false, nothing) && debugmode(ld, false, nothing, UInt32(0))
        )
    end
end

# PORT: pl-prologflag.c fset_debugger_show_context
"Set the flag `debugger_show_context` (pl-prologflag.c)."
function fset_debugger_show_context(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    ld.debugstatus_showContext = BOOLV(v)
    return FLAG_SET_STORE
end

# PORT: pl-prologflag.c fset_threads
"Set the flag `threads`: `enableThreads`; on its permission error the value is not changed (pl-prologflag.c)."
function fset_threads(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    val = BOOLV(v)
    val != gd.thread_enabled && return SETRC(enableThreads(ld, val))
    return FLAG_SET_STORE
end

# PORT: pl-prologflag.c fset_tty_control
# DIVERGES: `Sinput` is `Sinput(ld)`, `ttytab` and `ttymodified` (pl-file.c) are the record `gd.os_tty`.
"Set the flag `tty_control`: restore the terminal, or take it over (pl-prologflag.c)."
function fset_tty_control(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    val = BOOLV(v)
    if val != (sym_key(f.a) == sym_key(mk_sym(T, Symbol("true"))))
        tty = gd.os_tty
        sin = Sinput(ld)::IOSTREAM
        if !val && tty.modified
            PopTty(gd, ld, sin, tty.tab, false)
        elseif val
            setPrologFlagMask!(ld, PLFLAG_TTY_CONTROL)
            PushTty(gd, ld, sin, tty.tab, TTY_SAVE)
        end
    end
    return FLAG_SET_STORE
end

# PORT: pl-prologflag.c fset_debug_on_interrupt
"Set the flag `debug_on_interrupt` (pl-prologflag.c)."
function fset_debug_on_interrupt(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(enable_debug_on_interrupt(ld, BOOLV(v)))
end

# PORT: pl-prologflag.c fset_protect_static_code
"Set the flag `protect_static_code`: once true it cannot be made false (pl-prologflag.c)."
function fset_protect_static_code(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    if !BOOLV(v) && sym_key(f.a) == sym_key(mk_sym(T, Symbol("true")))
        ex = PL_new_term_ref(ld)
        PL_put_atom(ld, ex, mk_sym(T, :protect_static_code))
        PL_error(
            ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :set), mk_sym(T, :prolog_flag), ex
        )
        return 0
    end
    return FLAG_SET_STORE
end

# setters for atoms
# PORT: pl-prologflag.c fset_double_quotes
# DIVERGES: `setDoubleQuotes` answers the new flags of the module, `nothing` for false, in place of writing them through `&m->flags`.
"Set `double_quotes` of the module `m` (pl-prologflag.c)."
function fset_double_quotes(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    nf = setDoubleQuotes(ld, v.a, m.flags)
    nf === nothing && return 0
    m.flags = nf
    return FLAG_SET_STORE
end

# PORT: pl-prologflag.c fset_back_quotes
# DIVERGES: as `fset_double_quotes`.
"Set `back_quotes` of the module `m` (pl-prologflag.c)."
function fset_back_quotes(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    nf = setBackQuotes(ld, v.a, m.flags)
    nf === nothing && return 0
    m.flags = nf
    return FLAG_SET_STORE
end

# PORT: pl-prologflag.c fset_rational_syntax
# DIVERGES: as `fset_double_quotes`.
"Set `rational_syntax` of the module `m` (pl-prologflag.c)."
function fset_rational_syntax(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    nf = setRationalSyntax(ld, v.a, m.flags)
    nf === nothing && return 0
    m.flags = nf
    return FLAG_SET_STORE
end

# PORT: pl-prologflag.c fset_var_tag
# DIVERGES: as `fset_double_quotes`.
"Set `var_tag` of the module `m` (pl-prologflag.c)."
function fset_var_tag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    nf = setVarTagFlag(ld, v.a, m.flags)
    nf === nothing && return 0
    m.flags = nf
    return FLAG_SET_STORE
end

# PORT: pl-prologflag.c fset_var_prefix
# DIVERGES: `setVarPrefix` answers the atom the flag then holds (`true` is `_`), `nothing` for false, in place of writing it through `&v->a`.
"Set `var_prefix` of the module `m` (pl-prologflag.c)."
function fset_var_prefix(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    na = setVarPrefix(ld, value, m)
    na === nothing && return 0
    v.a = na
    return FLAG_SET_STORE
end

# PORT: pl-prologflag.c fset_unknown
"Set `unknown` of the module `m` (pl-prologflag.c)."
function fset_unknown(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(setUnknown(gd, ld, value, v.a, m))
end

# PORT: pl-prologflag.c fset_unknown_option
"Set the flag `unknown_option` (pl-prologflag.c)."
function fset_unknown_option(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(setUnknownOption(ld, value, v.a))
end

# PORT: pl-prologflag.c fset_on_error
"Set the flag `on_error` or `on_warning` (pl-prologflag.c)."
function fset_on_error(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(checkOnError(ld, value, v.a, k))
end

# the setters upstream makes with `ATOM_SETTER(name, func)`
# PORT: pl-prologflag.c fset_write_attributes
"Set the flag `write_attributes`: `setWriteAttributes` (pl-prologflag.c `ATOM_SETTER`)."
function fset_write_attributes(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(setWriteAttributes(ld, v.a))
end

# PORT: pl-prologflag.c fset_occurs_check
"Set the flag `occurs_check`: `setOccursCheck` (pl-prologflag.c `ATOM_SETTER`)."
function fset_occurs_check(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(setOccursCheck(ld, v.a))
end

# PORT: pl-prologflag.c fset_incomparable
"Set the flag `incomparable`: `setIncomparable` (pl-prologflag.c `ATOM_SETTER`)."
function fset_incomparable(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(setIncomparable(ld, v.a))
end

# PORT: pl-prologflag.c fset_gc_code
"Set the flag `gc_code`: `setGCCode` (pl-prologflag.c `ATOM_SETTER`)."
function fset_gc_code(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(setGCCode(ld, v.a))
end

# PORT: pl-prologflag.c fset_access_level
"Set the flag `access_level`: `setAccessLevelFromAtom` (pl-prologflag.c `ATOM_SETTER`)."
function fset_access_level(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(setAccessLevelFromAtom(ld, v.a))
end

# PORT: pl-prologflag.c fset_encoding
"Set the flag `encoding`: `setEncoding` (pl-prologflag.c `ATOM_SETTER`)."
function fset_encoding(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(setEncoding(ld, v.a))
end

# PORT: pl-prologflag.c fset_unicode_atoms
"Set the flag `unicode_atoms`: `setUnicodeAtoms` (pl-prologflag.c `ATOM_SETTER`)."
function fset_unicode_atoms(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(setUnicodeAtoms(ld, v.a))
end

# PORT: pl-prologflag.c fset_stream_type_check
"Set the flag `stream_type_check`: `setStreamTypeCheck` (pl-prologflag.c `ATOM_SETTER`)."
function fset_stream_type_check(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(setStreamTypeCheck(ld, v.a))
end

# PORT: pl-prologflag.c fset_file_name_case_handling
"Set the flag `file_name_case_handling`: `setFileNameCaseHandling` (pl-prologflag.c `ATOM_SETTER`)."
function fset_file_name_case_handling(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(setFileNameCaseHandling(ld, v.a))
end

# PORT: pl-prologflag.c fset_autoload
"Set the flag `autoload`: `setAutoload` (pl-prologflag.c `ATOM_SETTER`)."
function fset_autoload(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(setAutoload(ld, v.a))
end

# PORT: pl-prologflag.c fset_table_monotonic
"Set the flag `table_monotonic`: `setMonotonicMode` (pl-prologflag.c `ATOM_SETTER`)."
function fset_table_monotonic(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(setMonotonicMode(ld, v.a))
end

# PORT: pl-prologflag.c fset_theme
"Set the flag `theme`: `setTheme` stores the value itself (pl-prologflag.c)."
function fset_theme(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return setTheme(gd, ld, f, v.a) ? FLAG_SET_DONE : 0
end

# PORT: pl-prologflag.c fset_win_file_access_check_flag
# DIVERGES: `#if O_XOS`: elsewhere no entry of `special_flags` names it, and a flag of that name is a plain one.
"Set the flag `win_file_access_check` (pl-prologflag.c)."
function fset_win_file_access_check_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    @static if Sys.iswindows()
        return SETRC(set_win_file_access_check(ld, XOS, value))
    else
        return FLAG_SET_STORE
    end
end

# setters for integers
# PORT: pl-prologflag.c size_flag
# DIVERGES: `v->i > SIZE_MAX` cannot happen for an `Int64`. The size is the answer, `nothing` for false.
"The new value `v` as a `size_t`; without one a range error is raised and `nothing` returned (pl-prologflag.c)."
function size_flag(
    ld::PL_local_data{T}, value::term_t, v::flag_value{T}
)::Union{Nothing, Int} where {T}
    if v.i < 0
        int_range_error(ld, value, mk_sym(T, :size_t), true)    # SYNC: 10.1.21
        return nothing
    end
    return Int(v.i)
end

# PORT: pl-prologflag.c fset_agc_margin
# DIVERGES: the margin is stored (`GD->atoms.margin`) and read back by `AGC_wanted`/`considerAGC` (pl-atom.jl), which raises the request
# at the next atom dropped.
"Set the flag `agc_margin` (pl-prologflag.c)."
function fset_agc_margin(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    sz = size_flag(ld, value, v)
    sz === nothing && return 0
    gd.atoms.margin = sz
    return FLAG_SET_STORE
end

# PORT: pl-prologflag.c fset_table_space
"Set the flag `table_space`: the limit of the engine's node pool, made if there is none (pl-prologflag.c)."
function fset_table_space(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    sz = size_flag(ld, value, v)
    sz === nothing && return 0
    if ld.tabling.node_pool === nothing
        ld.tabling.node_pool = new_alloc_pool("private_table_space", sz)
    else
        ld.tabling.node_pool.limit = sz
    end
    return FLAG_SET_STORE
end

# PORT: pl-prologflag.c fset_shared_table_space
"Set the flag `shared_table_space`: the limit of the shared node pool, made if there is none (pl-prologflag.c)."
function fset_shared_table_space(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    sz = size_flag(ld, value, v)
    sz === nothing && return 0
    # L_PLFLAG is held here, so the shared-table mutex is not taken: its holder may run a hook that sets a flag.
    pool = @atomic gd.tabling_node_pool
    if pool === nothing
        pool = new_alloc_pool("shared_table_space", sz, ReentrantLock())
        @atomicreplace gd.tabling_node_pool nothing => pool     # COMPARE_AND_SWAP_PTR; the loser's is the collector's
    else
        pool.limit = sz
    end
    return FLAG_SET_STORE
end

# PORT: pl-prologflag.c fset_table_compile_threshold
"Set the flag `table_compile_threshold` (pl-prologflag.c)."
function fset_table_compile_threshold(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    sz = size_flag(ld, value, v)
    sz === nothing && return 0
    ld.table_flags_compile_threshold = sz
    return FLAG_SET_STORE
end

# PORT: pl-prologflag.c fset_table_drop_intermediate
"Set the flag `table_drop_intermediate` (pl-prologflag.c)."
function fset_table_drop_intermediate(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    sz = size_flag(ld, value, v)
    sz === nothing && return 0
    ld.table_flags_drop_intermediate = sz
    return FLAG_SET_STORE
end

# PORT: pl-prologflag.c fset_stack_limit
"Set the flag `stack_limit` (pl-prologflag.c)."
function fset_stack_limit(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    sz = size_flag(ld, value, v)
    sz === nothing && return 0
    return SETRC(set_stack_limit!(ld, sz))
end

# PORT: pl-prologflag.c fset_string_stack_tripwire
# DIVERGES: no flag of swipl's boot (swipl 10.1.19 creates it on the first `set_prolog_flag`): the setter runs when it is set a second time.
"Set the flag `string_stack_tripwire` (pl-prologflag.c)."
function fset_string_stack_tripwire(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    if v.i < 0 || v.i > typemax(UInt32)
        int_range_error(ld, value, mk_sym(T, :uint), true)      # SYNC: 10.1.21
        return 0
    end
    ld.fli.string_buffers.tripwire = Int(v.i)       # LD->fli.string_buffers.tripwire
    return FLAG_SET_STORE
end

# PORT: pl-prologflag.c fset_heartbeat
# DIVERGES: `(i+15)/16` written so that it cannot wrap at the largest `Int64`, where upstream's `int64_t` sum would.
"Set the flag `heartbeat` (pl-prologflag.c)."
function fset_heartbeat(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    if v.i < 0
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), value)
        return 0
    end
    ld.yield_frequency = div(v.i, 16) + (rem(v.i, 16) != 0)     # LD->yield.frequency = (v->i+15)/16
    return FLAG_SET_STORE
end

# pseudo flags: families stored elsewhere
# DIVERGES (the three setters): `v` is NULL upstream; here it is a record that is not read.
# PORT: pl-prologflag.c fget_restraint_flag
"The tabling restraint flag `k` (pl-prologflag.c)."
function fget_restraint_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    return tbl_get_restraint_flag(ld, val, k)
end

# PORT: pl-prologflag.c fset_restraint_flag
"Set the tabling restraint flag `k` (pl-prologflag.c)."
function fset_restraint_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(tbl_set_restraint_flag(ld, value, k))
end

# PORT: pl-prologflag.c fget_arith_flag_value
"The arithmetic limit flag `k` (pl-prologflag.c)."
function fget_arith_flag_value(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    return get_arith_flag(ld, val, k)
end

# PORT: pl-prologflag.c fset_arith_flag_value
"Set the arithmetic limit flag `k` (pl-prologflag.c)."
function fset_arith_flag_value(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(set_arith_flag(ld, value, k))
end

# PORT: pl-prologflag.c fget_ci_flag
"The clause-indexing flag `k` (pl-prologflag.c)."
function fget_ci_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    return ci_get_flag(gd, ld, val, k)
end

# PORT: pl-prologflag.c fset_ci_flag
"Set the clause-indexing flag `k` (pl-prologflag.c)."
function fset_ci_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    return SETRC(ci_set_flag(gd, ld, value, k))
end

# ORIGINAL: the numbers of `flag_special.get` and `flag_special.set`, upstream's function pointers.
"The getters, by the number a `flag_special` holds."
const flag_getters = (
    fget_character_escapes,
    fget_debug,
    fget_debugger_show_context,
    fget_system_thread_id,
    fget_double_quotes,
    fget_back_quotes,
    fget_rational_syntax,
    fget_var_tag,
    fget_var_prefix,
    fget_unknown,
    fget_access_level,
    fget_break_level,
    fget_stack_limit,
    fget_restraint_flag,
    fget_arith_flag_value,
    fget_ci_flag
)
"The setters, by the number a `flag_special` holds."
const flag_setters = (
    fset_character_escapes,
    fset_debug,
    fset_debugger_show_context,
    fset_threads,
    fset_tty_control,
    fset_debug_on_interrupt,
    fset_protect_static_code,
    fset_double_quotes,
    fset_back_quotes,
    fset_rational_syntax,
    fset_var_tag,
    fset_var_prefix,
    fset_unknown,
    fset_unknown_option,
    fset_on_error,
    fset_write_attributes,
    fset_occurs_check,
    fset_incomparable,
    fset_gc_code,
    fset_access_level,
    fset_encoding,
    fset_unicode_atoms,
    fset_stream_type_check,
    fset_file_name_case_handling,
    fset_autoload,
    fset_table_monotonic,
    fset_theme,
    fset_agc_margin,
    fset_table_space,
    fset_shared_table_space,
    fset_table_compile_threshold,
    fset_table_drop_intermediate,
    fset_stack_limit,
    fset_string_stack_tripwire,
    fset_heartbeat,
    fset_win_file_access_check_flag,
    fset_restraint_flag,
    fset_arith_flag_value,
    fset_ci_flag
)

# ORIGINAL: one row of `special_flags`, with the functions named as upstream's initialisers name them, `nothing` for NULL.
function _flag_special(
    name::String, type::UInt32, get, set, flags::UInt32=UInt32(0)
)::flag_special
    gi = get === nothing ? 0 : findfirst(g -> g === get, flag_getters)::Int
    si = set === nothing ? 0 : findfirst(s -> s === set, flag_setters)::Int
    return flag_special(name, type, gi, si, flags)
end

# PORT: pl-prologflag.c restraint_flag
"The special handling of the tabling restraint flags (pl-prologflag.c)."
const restraint_flag = _flag_special(
    "", UInt32(0), fget_restraint_flag, fset_restraint_flag, FS_PSEUDO
)
# PORT: pl-prologflag.c arith_flag
"The special handling of the arithmetic limit flags (pl-prologflag.c)."
const arith_flag = _flag_special(
    "", UInt32(0), fget_arith_flag_value, fset_arith_flag_value, FS_PSEUDO
)
# PORT: pl-prologflag.c ci_flag_special
"The special handling of the clause-indexing flags (pl-prologflag.c)."
const ci_flag_special = _flag_special(
    "", UInt32(0), fget_ci_flag, fset_ci_flag, FS_PSEUDO
)

# PORT: pl-prologflag.c special_flags
# DIVERGES: no sentinel ends the table; `#if O_XOS` is the Windows build.
"The flags with a getter or a setter of their own (pl-prologflag.c)."
const special_flags = flag_special[
    _flag_special(
        "character_escapes", FT_BOOL, fget_character_escapes, fset_character_escapes
    ),
    _flag_special("debug", FT_BOOL, fget_debug, fset_debug),
    _flag_special(
        "debugger_show_context", FT_BOOL, fget_debugger_show_context,
        fset_debugger_show_context
    ),
    _flag_special("threads", FT_BOOL, nothing, fset_threads),
    _flag_special("system_thread_id", FT_INTEGER, fget_system_thread_id, nothing),
    _flag_special("tty_control", FT_BOOL, nothing, fset_tty_control),
    _flag_special("debug_on_interrupt", FT_BOOL, nothing, fset_debug_on_interrupt),
    _flag_special("protect_static_code", FT_BOOL, nothing, fset_protect_static_code),
    _flag_special("double_quotes", FT_ATOM, fget_double_quotes, fset_double_quotes),
    _flag_special("back_quotes", FT_ATOM, fget_back_quotes, fset_back_quotes),
    _flag_special("rational_syntax", FT_ATOM, fget_rational_syntax, fset_rational_syntax),
    _flag_special("var_tag", FT_ATOM, fget_var_tag, fset_var_tag),
    _flag_special("var_prefix", FT_ATOM, fget_var_prefix, fset_var_prefix),
    _flag_special("unknown", FT_ATOM, fget_unknown, fset_unknown),
    _flag_special("unknown_option", FT_ATOM, nothing, fset_unknown_option),
    _flag_special("on_error", FT_ATOM, nothing, fset_on_error),
    _flag_special("on_warning", FT_ATOM, nothing, fset_on_error),
    _flag_special("write_attributes", FT_ATOM, nothing, fset_write_attributes),
    _flag_special("occurs_check", FT_ATOM, nothing, fset_occurs_check),
    _flag_special("incomparable", FT_ATOM, nothing, fset_incomparable),
    _flag_special("gc_code", FT_ATOM, nothing, fset_gc_code),
    _flag_special("access_level", FT_ATOM, fget_access_level, fset_access_level),
    _flag_special("encoding", FT_ATOM, nothing, fset_encoding),
    _flag_special("unicode_atoms", FT_ATOM, nothing, fset_unicode_atoms),
    _flag_special("stream_type_check", FT_ATOM, nothing, fset_stream_type_check),
    _flag_special(
        "file_name_case_handling", FT_ATOM, nothing, fset_file_name_case_handling
    ),
    _flag_special("autoload", FT_ATOM, nothing, fset_autoload),
    _flag_special("table_monotonic", FT_ATOM, nothing, fset_table_monotonic),
    _flag_special("theme", FT_ATOM, nothing, fset_theme),
    _flag_special("break_level", FT_INTEGER, fget_break_level, nothing),
    _flag_special("agc_margin", FT_INTEGER, nothing, fset_agc_margin),
    _flag_special("table_space", FT_INTEGER, nothing, fset_table_space),
    _flag_special("shared_table_space", FT_INTEGER, nothing, fset_shared_table_space),
    _flag_special(
        "table_compile_threshold", FT_INTEGER, nothing, fset_table_compile_threshold
    ),
    _flag_special(
        "table_drop_intermediate", FT_INTEGER, nothing, fset_table_drop_intermediate
    ),
    _flag_special("stack_limit", FT_INTEGER, fget_stack_limit, fset_stack_limit),
    _flag_special("string_stack_tripwire", FT_INTEGER, nothing, fset_string_stack_tripwire),
    _flag_special("heartbeat", FT_INTEGER, nothing, fset_heartbeat)
]
@static if Sys.iswindows()
    push!(
        special_flags,
        _flag_special(
            "win_file_access_check", FT_ATOM, nothing, fset_win_file_access_check_flag
        )
    )
end

# PORT: pl-prologflag.c find_special_flag
# DIVERGES: the key is compared by its text, where upstream compares atom handles. Called when the record of a flag is made only.
"The special handling of the flag named `k`, or `nothing` (pl-prologflag.c)."
function find_special_flag(k::T)::Union{Nothing, flag_special} where {T}
    name = _atom_name(k)
    for s in special_flags
        s.name == name && return s
    end

    tbl_is_restraint_flag(k) && return restraint_flag
    is_arith_flag(k) && return arith_flag
    ci_is_flag(k) && return ci_flag_special

    return nothing
end

# ORIGINAL: the call through a function pointer of `flag_special`, `(*s->get)(m, k, val)`: a branch on the number, each leaf a static call.
@eval function _flag_get(
    i::Int, gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, val::term_t
)::Bool where {T}
    $(
        [
            :(i == $n && return $(nameof(g))(gd, ld, m, k, val)) for
            (n, g) in enumerate(flag_getters)
        ]...
    )
    return error("_flag_get: no getter $i")
end

# ORIGINAL: as `_flag_get`, `(*s->set)(f, m, k, value, v)`.
@eval function _flag_set(
    i::Int, gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T},
    k::T, value::term_t, v::flag_value{T}
)::Int where {T}
    $(
        [
            :(i == $n && return $(nameof(s))(gd, ld, f, m, k, value, v)) for
            (n, s) in enumerate(flag_setters)
        ]...
    )
    return error("_flag_set: no setter $i")
end

# PORT: pl-prologflag.c run_flag_setter
# DIVERGES: the database and the local data are arguments.
"Run the setter of `f`, if any, for the new value `v` (pl-prologflag.c)."
function run_flag_setter(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t, v::flag_value{T}
)::Int where {T}
    s = f.special

    if s !== nothing && s.set != 0 && s.type == (f.flags & FT_MASK)
        return _flag_set(s.set, gd, ld, f, m, k, value, v)
    end

    return FLAG_SET_STORE
end

# PORT: pl-prologflag.c set_flag_value
# SYNC 11.0.4: d05ef95f5
# DIVERGES: the database and the local data are arguments, the module is its record, and the key an atom. The mask bit is the LOCAL data's
# (`setPrologFlagMask`).
"Set the flag `f`, named `k`, as module `m` sees it, to the value of the term `value`, with the side effects of upstream's flags (pl-prologflag.c)."
function set_flag_value(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t
)::Bool where {T}
    v = flag_value{T}(mk_sym(T, Symbol("false")), Int64(0))
    type = f.flags & FT_MASK

    if type == FT_BOOL
        val = PL_get_stdbool_ex(ld, value)
        val === nothing && return false
        v.a = mk_sym(T, val ? Symbol("true") : Symbol("false"))
        rc = run_flag_setter(gd, ld, f, m, k, value, v)
        rc != FLAG_SET_STORE && return rc != 0

        if f.index != 0
            if val
                setPrologFlagMask!(ld, f.index)
            else
                clearPrologFlagMask!(ld, f.index)
            end
        end
        lock_shared_value(gd, f)
        f.a = v.a
        unlock_shared_value(gd, f)
    elseif type == FT_ATOM
        a = PL_get_atom_ex(ld, value)
        a === nothing && return false
        v.a = a

        check_oneof_flag(ld, f.oneof, v.a, true) || return false
        rc = run_flag_setter(gd, ld, f, m, k, value, v)
        rc != FLAG_SET_STORE && return rc != 0

        lock_shared_value(gd, f)
        set_flag_atom(ld, f, v.a)                           # upstream's inline `if ( f->value.a != v.a )`
        unlock_shared_value(gd, f)
    elseif type == FT_INTEGER
        i = PL_get_int64_ex(ld, value)
        i === nothing && return false
        v.i = i
        rc = run_flag_setter(gd, ld, f, m, k, value, v)
        rc != FLAG_SET_STORE && return rc != 0

        lock_shared_value(gd, f)
        f.i = v.i
        unlock_shared_value(gd, f)
    elseif type == FT_FLOAT
        d = PL_get_float_ex(ld, value)
        d === nothing && return false
        lock_shared_value(gd, f)
        f.f = d
        unlock_shared_value(gd, f)
    elseif type == FT_TERM
        r = PL_record(ld, value)
        lock_shared_value(gd, f)
        if f.t !== nothing
            PL_erase(ld, f.t::record{T})
        end
        f.t = r
        unlock_shared_value(gd, f)
    else
        error("set_flag_value: the flag $(_atom_name(k)) has the type $type")
    end

    return true
end

# ── set_prolog_flag/2 and create_prolog_flag/3 (pl-prologflag.c), R2 F1b ─────────────────────────
# PORT: pl-tabling.c tbl_is_restraint_flag
# DIVERGES: the key is the atom (`sym_text`), where upstream compares atom handles.
"Whether the atom `k` names a tabling restraint flag (pl-tabling.c)."
function tbl_is_restraint_flag(k::T)::Bool where {T}
    name = _atom_name(k)
    return name == "max_table_subgoal_size" ||
           name == "max_table_answer_size" ||
           name == "max_answers_for_subgoal" ||
           name == "max_table_subgoal_size_action" ||
           name == "max_table_answer_size_action" ||
           name == "max_answers_for_subgoal_action" ||
           name == "max_incomplete_subgoals" ||
           name == "max_incomplete_subgoals_action" ||
           name == "max_scc_subgoals" ||
           name == "max_scc_subgoals_action"
end

# ── thread safety (pl-prologflag.c, SYNC 11.0.4: 8f911f8a6) ──────────────────────────────────────
# THREAD SAFETY. Threads read flags without locking. Writers hold `L_PLFLAG`. This is safe because, once a second thread was created, a record
# that other threads may read is not modified, except for
#   - The value of FF_SHARED flags, which readers and writers access under `gd.prolog_flag.shared_mutex` (see `lock_shared_value`).
#   - Bits that are only set, using `ATOMIC_OR`, such as FF_ACCESSED.
# Other updates of a global flag modify a private copy that replaces the flag in the global table (`publish_global_flag`). Threads may still be
# using the old record, so it is not freed before the end. Local flags are only accessed by their thread, except for copying them into a new
# thread, which is done under `L_PLFLAG`.
# PORT: pl-prologflag.c must_copy_global_flag
"Whether an update of the global flag `f` must be made in a copy (pl-prologflag.c)."
must_copy_global_flag(gd::PL_global_data{T}, f::prolog_flag{T}) where {T} =
    gd.statistics_threads_created > 1 && (f.flags & FF_SHARED) == 0

# PORT: pl-prologflag.c retire_flag
# DIVERGES: `struct retired_flag`, a cell of a list, is an entry of `gd.prolog_flag.retired`.
"Keep `f`, which another flag replaced, until `free_retired_flags` (pl-prologflag.c)."
function retire_flag(gd::PL_global_data{T}, f::prolog_flag{T})::Nothing where {T}
    registry_add!(gd.prolog_flag.retired, f)
    return nothing
end

# PORT: pl-prologflag.c publish_global_flag
# Most callers hold `L_PLFLAG`, but not all (see `set_prolog_flag_ptr`), and `L_PLFLAG` is not recursive. The shared value mutex makes sure we
# retire every record exactly once.
# DIVERGES: the database is an argument, the key an atom word and its atom; the table is `table` and the slot of `entries` (design D2).
"Make `f`, a modified copy of a global flag, the global flag `k`, whose atom word is `w` (pl-prologflag.c)."
function publish_global_flag(
    gd::PL_global_data{T}, w::UInt64, k::T, f::prolog_flag{T}
)::Nothing where {T}
    tab = gd.prolog_flag
    lock(tab.shared_mutex)
    old = try
        o = _prolog_flag_table_get(tab, w)
        if o === nothing                                    # updateHTableWP(GD->prolog_flag.table, k, f)
            _add_prolog_flag!(tab, w, k, f)
        else
            i = findlast(x -> x === o, tab.entries)
            tab.entries[i::Int] = f
            tab.table[w] = f
        end
        FLAG_CACHE_INVALIDATE(gd)
        o
    finally
        unlock(tab.shared_mutex)
    end

    old !== nothing && old !== f && retire_flag(gd, old)
    return nothing
end

# PORT: pl-prologflag.c free_retired_flags
# DIVERGES: the database and the local data are arguments; the cells are the garbage collector's.
"Free the flags that others replaced (pl-prologflag.c)."
function free_retired_flags(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    for f in gd.prolog_flag.retired
        freePrologFlag(ld, f)
    end
    empty!(gd.prolog_flag.retired)
    return nothing
end

# PORT: pl-prologflag.c register_local_flag
# DIVERGES: the hooks `copy_symbol` and `free_symbol` of upstream's `newHTableWP(4)` are called by name (`copyPrologFlagTable`,
# `destroyPrologFlagTable!`); the addition to the table is the method below.
"Mark the flag `f`, named `k`, local (`FF_ISLOCAL`) and add it to the table of the thread `ld`, made on first use (pl-prologflag.c)."
function register_local_flag(
    ld::PL_local_data{T}, k::T, f::prolog_flag{T}
)::Nothing where {T}
    tab = ld.prolog_flag_table
    if tab === nothing                                  # if ( !LD->prolog_flag.table )
        tab = prolog_flag_table{T}()                    # LD->prolog_flag.table = newHTableWP(4)
        ld.prolog_flag_table = tab
    end
    return register_local_flag(ld, tab, k, f)
end

# ORIGINAL: `register_local_flag`'s addition, with the table as an argument.
"Mark the flag `f`, named `k`, local (`FF_ISLOCAL`) and add it to the thread's table `tab`, which holds no flag `k` yet (pl-prologflag.c)."
function register_local_flag(
    ld::PL_local_data{T}, tab::prolog_flag_table{T}, k::T, f::prolog_flag{T}
)::Nothing where {T}
    f.flags |= FF_ISLOCAL

    _add_prolog_flag!(tab, _atom_word!(ld, k), k, f)        # addNewHTableWP(LD->prolog_flag.table, k, f)
    FLAG_CACHE_INVALIDATE(_query_gd(ld))
    return nothing
end

# PORT: pl-prologflag.c check_flag_write_access
"Whether the flag `f`, named `k`, may be written: not if it is read-only, unless `FF_FORCE`; else `permission_error(modify, flag, K)` (pl-prologflag.c)."
function check_flag_write_access(
    ld::PL_local_data{T}, f::prolog_flag{T}, k::T, flags::UInt32
)::Bool where {T}
    if (f.flags & FF_READONLY) != 0 && (flags & FF_FORCE) == 0
        key = PL_new_term_ref(ld)
        PL_put_atom(ld, key, k)
        return PL_error(
            ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :modify), mk_sym(T, :flag), key
        )
    end

    return true
end

# PORT: pl-prologflag.c check_create_flag
# DIVERGES: the database is an argument.
"Whether a flag `k` may be created implicitly (`FF_NOCREATE`): by the `user_flags` flag, `silent` yes, `warning` with a message, `error` with `existence_error(prolog_flag, K)` (pl-prologflag.c)."
function check_create_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, k::T, flags::UInt32
)::Bool where {T}
    (flags & FF_NOCREATE) == 0 && return true

    how = current_prolog_flag_atom(gd, mk_sym(T, :user_flags), ld)
    if how !== nothing
        if sym_key(how) == sym_key(mk_sym(T, :error))
            key = PL_new_term_ref(ld)
            PL_put_atom(ld, key, k)
            return PL_error(ld, ERR_EXISTENCE, mk_sym(T, :prolog_flag), key)
        elseif sym_key(how) == sym_key(mk_sym(T, :warning))
            msg = _message_term(ld, :implicit_create_flag, _err_atom(ld, k))
            printMessage(ld, :warning, msg) || return false     # may not ignore printMessage()
        end
    end

    return true
end

# PORT: pl-prologflag.c set_prolog_flag_unlocked
# SYNC 11.0.4: d05ef95f5, 8f911f8a6
# DIVERGES: the module is its record. A flag that lives outside the table is set by its owner (`set_arith_flag`,
# pl-arith.c: the limits are stored in `LD->arith.rat` and `LD->gmp` there, AR1-D; `ci_set_flag`, pl-index.c: in
# `GD->clause_index`); the tabling restraints are
# set by `tbl_set_restraint_flag` (pl-tabling.c, TAB1 TB8). A creation that `check_create_flag` refuses returns at once
# (upstream's code continues below the `if` chain).
"Set, or with `FF_ISCREATE`/`FF_NOCREATE` create, the flag `k` to the value of the term `value`; the flag, `PSEUDO_FLAG`, or `nothing` after an error (pl-prologflag.c)."
function set_prolog_flag_unlocked(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, k::T, value::term_t,
    flags::UInt32, of::Union{Nothing, oneof_t{T}}
)::Union{Nothing, prolog_flag{T}, PseudoFlag} where {T}
    w = _atom_word!(ld, k)
    copied = false                                      # f is a copy of the global flag
    # set existing Prolog flag
    ltab = ld.prolog_flag_table
    f = if ltab !== nothing && (flags & FF_GLOBAL) == 0
        _prolog_flag_table_get(ltab, w)
    else
        nothing
    end
    if f !== nothing                                    # found flag locally
        accessed_prolog_flag(gd, f, w)
        check_flag_write_access(ld, f, k, flags) || return nothing

        rc = keep_flag(gd, ld, k, f, flags, of, value)
        rc == 1 && return f
        rc == -1 && return nothing
    elseif (f = _prolog_flag_table_get(gd, w)) !== nothing      # found flag globally
        accessed_prolog_flag(gd, f, w)
        check_flag_write_access(ld, f, k, flags) || return nothing

        s = f.special
        if s !== nothing && (s.flags & FS_PSEUDO) != 0
            (flags & FF_KEEP) != 0 && return f
            v = flag_value{T}(mk_sym(T, Symbol("false")), Int64(0))     # NULL
            rc = _flag_set(s.set, gd, ld, f, m, k, value, v)
            return rc != 0 ? PSEUDO_FLAG : nothing
        end
        keep_flag_unchanged(ld, f, flags, of) && return f

        if must_copy_global_flag(gd, f)                 # see THREAD SAFETY
            f = copy_prolog_flag(ld, f)
            if (flags & FF_GLOBAL) != 0
                copied = true
            else                                        # localised Prolog flag
                register_local_flag(ld, k, f)
                PL_register_atom(ld, k)                 # the partner is freeSymbolPrologFlagTable
            end
        end

        rc = keep_flag(gd, ld, k, f, flags, of, value)
        if rc != 0                                      # goto out
            return _set_prolog_flag_out(gd, ld, w, k, f, flags, of, copied, rc == 1)
        end

        if (flags & FF_ISCREATE) != 0 && (flags & FF_SHARED) != 0 && f.index == 0
            f.flags |= FF_SHARED                        # f is private or no threads
        end
    elseif check_create_flag(gd, ld, k, flags)          # define new Prolog flag
        PL_register_atom(ld, k)                             # the table's key; the partner is pop_prolog_flag
        f = new_prolog_flag(ld, value, flags)
        f === nothing && return nothing
        f.special = find_special_flag(k)

        if (flags & FF_LOCAL) != 0
            register_local_flag(ld, k, f)
        else
            _add_prolog_flag!(gd.prolog_flag, w, k, f)  # addNewHTableWP(GD->prolog_flag.table, k, f)
        end
        FLAG_CACHE_INVALIDATE(gd)

        return f
    else
        return nothing
    end

    ok = set_flag_value(gd, ld, f, m, k, value)
    return _set_prolog_flag_out(gd, ld, w, k, f, flags, of, copied, ok)
end

# ORIGINAL: the label `out` of upstream's `set_prolog_flag_unlocked` (SYNC 11.0.4: 8f911f8a6): a changed copy of the global flag (`copied`) replaces
# it, or is freed after an error.
function _set_prolog_flag_out(
    gd::PL_global_data{T}, ld::PL_local_data{T}, w::UInt64, k::T, f::prolog_flag{T},
    flags::UInt32, of::Union{Nothing, oneof_t{T}}, copied::Bool, ok::Bool
)::Union{Nothing, prolog_flag{T}} where {T}
    if copied
        if ok
            set_oneof(ld, f, of, flags)
            publish_global_flag(gd, w, k, f)
        else
            freePrologFlag(ld, f)
        end
    end

    return ok ? f : nothing
end

# PORT: pl-prologflag.c set_prolog_flag_ptr
# DIVERGES: `L_PLFLAG` is taken with `PL_LOCK_unheld` (a hook run while the flag is stored may set a flag).
# `autoload` is propagated to `$autoload:set_autoload/1` first (`propagateAutoload`, AUTOLOAD1 A4). The module is the
# parse module unless the key is qualified.
"Set the flag the possibly module-qualified key `key` names to the value of `value`; the flag, `PSEUDO_FLAG` or `nothing` after an error (pl-prologflag.c)."
function set_prolog_flag_ptr(
    gd::PL_global_data{T}, ld::PL_local_data{T}, key::term_t, value::term_t, flags::UInt32,
    of::Union{Nothing, oneof_t{T}}
)::Union{Nothing, prolog_flag{T}, PseudoFlag} where {T}
    ok, mi = PL_strip_module(gd, ld, key, MODULE_parse(ld), key)
    ok || return nothing
    k = PL_get_atom_ex(ld, key)
    k === nothing && return nothing
    m = gd.modules[mi]

    sym_key(k) == sym_key(mk_sym(T, :autoload)) &&
        !propagateAutoload(gd, ld, value) &&
        return nothing

    if sym_key(k) == sym_key(mk_sym(T, :threads)) ||
        sym_key(k) == sym_key(mk_sym(T, :unicode_atoms)) ||
        sym_key(k) == sym_key(mk_sym(T, :theme))
        return set_prolog_flag_unlocked(gd, ld, m, k, value, flags, of)
    end

    locked = PL_LOCK_unheld(gd, L_PLFLAG)
    try
        f = set_prolog_flag_unlocked(gd, ld, m, k, value, flags, of)
        set_oneof(ld, f, of, flags)
        if (flags & FF_GLOBAL) != 0 &&
            lookupFlag(gd, _atom_word!(ld, k), ld, FF_LOCAL) !== nothing
            # the thread has its own copy: it gets the value too
            set_prolog_flag_unlocked(gd, ld, m, k, value, flags & ~FF_GLOBAL, of)
        end
        return f
    finally
        PL_UNLOCK_taken(gd, L_PLFLAG, locked)
    end
end

# PORT: pl-prologflag.c set_prolog_flag
# DIVERGES: the database and the local data are arguments.
"Set the flag `key` to `value` (C-interface; pl-prologflag.c)."
function set_prolog_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, key::term_t, value::term_t, flags::UInt32
)::Bool where {T}
    return set_prolog_flag_ptr(gd, ld, key, value, flags, nothing) !== nothing
end

# ORIGINAL: the first branch of `PL_set_prolog_flag` for each of its types: `set_prolog_flag` on two term references, if the
# engine's I/O is up (`HAS_LD && GD->io_initialised && PL_open_foreign_frame() && PL_new_term_refs(2)`), else `nothing`.
function _set_prolog_flag_by_term(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::AbstractString, val::V, flags::UInt32
)::Union{Nothing, Bool} where {T, V <: Union{Bool, Int, String}}
    ld.IO_initialised || return nothing
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return nothing
    av = PL_new_term_refs(ld, 2)
    PL_put_atom(ld, av, mk_sym(T, _sym_of_text(String(name))))
    ok = if val isa Bool
        PL_put_atom(ld, av + 1, mk_sym(T, Symbol(val ? "true" : "false")))      # PL_put_bool
    elseif val isa Int
        PL_put_int64(ld, av + 1, val)                                           # PL_put_integer
    else
        PL_put_atom(ld, av + 1, mk_sym(T, _sym_of_text(val)))                   # PL_put_atom_chars
    end
    rval = ok && set_prolog_flag(gd, ld, av, av + 1, flags)
    PL_close_foreign_frame(ld, fid)
    return rval
end

# PORT: pl-fli.c PL_set_prolog_flag
# DIVERGES: the database and the local data are arguments, and it lives with `set_prolog_flag`, not in src/pl-fli.jl. Upstream's
# variadic function is one method per value type (`PL_BOOL` a `Bool`, `PL_ATOM` a string, `PL_INTEGER` an integer); `flags` are the
# `FF_*` bits or'ed into its `type`. `setPrologFlag` writes the database's mask, so the engine's own bit is written here.
"Set the flag `name` to the Boolean `val`: through `set_prolog_flag`, or by `setPrologFlag` while the I/O of `ld` is not up (pl-fli.c)."
function PL_set_prolog_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::AbstractString, val::Bool,
    flags::UInt32=UInt32(0)
)::Bool where {T}
    rval = _set_prolog_flag_by_term(gd, ld, name, val, FT_BOOL | flags)
    rval === nothing || return rval

    index = name == "tty_control" ? PLFLAG_TTY_CONTROL : 0      # TODO: Generalize (upstream's)
    setPrologFlag(gd, name, FT_BOOL | flags, val, index)
    if index != 0 && (flags & FF_KEEP) == 0
        val ? setPrologFlagMask!(ld, index) : clearPrologFlagMask!(ld, index)
    end
    return true
end

"Set the flag `name` to the atom of the text `val` (pl-fli.c `PL_set_prolog_flag`, `PL_ATOM`)."
function PL_set_prolog_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::AbstractString, val::AbstractString,
    flags::UInt32=UInt32(0)
)::Bool where {T}
    rval = _set_prolog_flag_by_term(gd, ld, name, String(val), FT_ATOM | flags)
    rval === nothing || return rval
    setPrologFlag(gd, name, FT_ATOM | flags, val)
    return true
end

"Set the flag `name` to the integer `val` (pl-fli.c `PL_set_prolog_flag`, `PL_INTEGER`)."
function PL_set_prolog_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::AbstractString, val::Int,
    flags::UInt32=UInt32(0)
)::Bool where {T}
    rval = _set_prolog_flag_by_term(gd, ld, name, val, FT_INTEGER | flags)
    rval === nothing || return rval
    setPrologFlag(gd, name, FT_INTEGER | flags, val)
    return true
end

# PORT: pl-prologflag.c set_prolog_flag as pl_set_prolog_flag2_va
# (PRED_IMPL("set_prolog_flag", 2, set_prolog_flag, PL_FA_ISO))
"`set_prolog_flag(+Key, +Value)` (pl-prologflag.c)."
function pl_set_prolog_flag2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    return if set_prolog_flag(_query_gd(ld), ld, A1, A2, FF_NOCREATE | FT_FROM_VALUE)
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-prologflag.c prolog_flag_options
const prolog_flag_options = (
    PL_option_t(:type, OPT_TERM),
    PL_option_t(:access, OPT_ATOM),
    PL_option_t(:keep, OPT_BOOL),
    PL_option_t(:warn_not_accessed, OPT_BOOL),
    PL_option_t(:local, OPT_BOOL),
    PL_option_t(:shared, OPT_BOOL)
)

# PORT: pl-prologflag.c create_prolog_flag as pl_create_prolog_flag3_va
# (PRED_IMPL("create_prolog_flag", 3, create_prolog_flag, PL_FA_ISO); registered with 0)
# DIVERGES: `PL_scan_options` answers the option values (`nothing` for one not given, where upstream keeps its
# defaults).
"`create_prolog_flag(+Key, +Value, +Options)`: options `type(T)`, `access(A)`, `keep(B)`, `warn_not_accessed(B)`, `local(B)`, `shared(B)` (pl-prologflag.c)."
function pl_create_prolog_flag3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    flags = FF_ISCREATE | FF_GLOBAL
    of = nothing

    vals = PL_scan_options(ld, A3, 0, "prolog_flag_option", prolog_flag_options)
    vals === nothing && return FFALSE
    type = something(vals[1], 0)::Int
    access = vals[2] === nothing ? mk_sym(T, :read_write) : vals[2]::T
    keep = vals[3] === nothing ? false : vals[3]::Bool
    warn_not_accessed = vals[4] === nothing ? false : vals[4]::Bool
    local_ = vals[5] === nothing ? false : vals[5]::Bool
    shared = vals[6] === nothing ? false : vals[6]::Bool

    if type == 0
        flags |= FT_FROM_VALUE
    elseif (a = PL_get_atom(ld, type)) !== nothing
        k = sym_key(a)
        if k == sym_key(mk_sym(T, :boolean))
            flags |= FT_BOOL
        elseif k == sym_key(mk_sym(T, :integer))
            flags |= FT_INTEGER
        elseif k == sym_key(mk_sym(T, :float))
            flags |= FT_FLOAT
        elseif k == sym_key(mk_sym(T, :atom))
            flags |= FT_ATOM
        elseif k == sym_key(mk_sym(T, :term))
            flags |= FT_TERM
        else
            PL_error(ld, ERR_DOMAIN, mk_sym(T, :prolog_flag_type), type)
            return FFALSE
        end
    elseif PL_is_functor(ld, type, mk_sym(T, :oneof), 1)
        _PL_get_arg(ld, 1, type, type)
        of = create_oneof(ld, type)
        of === nothing && return FFALSE
        flags |= FT_ATOM
    else
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :prolog_flag_type), type)
        return FFALSE
    end

    if sym_key(access) == sym_key(mk_sym(T, :read_only))
        flags |= FF_READONLY
    elseif sym_key(access) != sym_key(mk_sym(T, :read_write))
        at = PL_new_term_ref(ld)
        PL_put_atom(ld, at, access)
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :prolog_flag_access), at)
        return FFALSE
    end

    keep && (flags |= FF_KEEP)
    warn_not_accessed && (flags |= FF_WARN_NOT_ACCESSED)
    if local_ && shared
        PL_error(
            ld, "", 0, "local(true) conflicts with shared(true)", ERR_DOMAIN,
            mk_sym(T, :prolog_flag_option), A3
        )
        return FFALSE
    end
    if local_
        flags &= ~FF_GLOBAL
        flags |= FF_LOCAL
    end
    shared && (flags |= FF_SHARED)

    f = set_prolog_flag_ptr(_query_gd(ld), ld, A1, A2, flags, of)
    if of !== nothing
        of.references -= 1
        of.references == 0 && free_oneof(ld, of)
    end

    return f !== nothing ? FTRUE : FFALSE
end

# ── push_prolog_flag/2 and pop_prolog_flag/1 (pl-prologflag.c), R2 F2 ───────────────────────────
# PORT: pl-prologflag.c copy_prolog_flag
# DIVERGES: the copy's record is `PL_duplicate_record`'s (the record itself, see src/pl-fli.jl); no `allocHeapOrHalt`; the local data
# is an argument (the atom table).
"A copy of the flag `f` with no pushed values; it shares the `oneof`, whose count it raises (pl-prologflag.c)."
function copy_prolog_flag(
    ld::PL_local_data{T}, f::prolog_flag{T}
)::prolog_flag{T} where {T}
    copy = prolog_flag{T}(
        f.flags, f.index, f.a, f.i, f.f, f.t, f.oneof, f.special, nothing
    )                                                       # *copy = *f; copy->pushed = NULL
    of = f.oneof
    if of !== nothing
        of.references += 1
    end
    if (f.flags & FT_MASK) == FT_TERM
        copy.t = PL_duplicate_record(ld, f.t::record{T})
    end
    (f.flags & FT_MASK) == FT_ATOM && PL_register_atom(ld, copy.a)
    return copy
end

# PORT: pl-prologflag.c copySymbolPrologFlagTable
# DIVERGES: a function of the local data, the name and the flag that answers its copy, where upstream is the `copy_symbol` hook of a `TableWP` (the key `name`, the
# value `*value` replaced in place). The kernel's flag table is the `prolog_flag_table` (design D2), not a
# `Table` of words (src/os/pl-table.jl: its hooks take and answer words), so `copyPrologFlagTable` calls it per entry, not `copyHTable`.
"The copy of the flag `f` that goes into a new thread's table: `copy_prolog_flag` (pl-prologflag.c)."
function copySymbolPrologFlagTable(
    ld::PL_local_data{T}, name::T, f::prolog_flag{T}
)::prolog_flag{T} where {T}
    PL_register_atom(ld, name)                              # the partner is freeSymbolPrologFlagTable
    return copy_prolog_flag(ld, f)
end

# PORT: pl-prologflag.c freePrologFlag
# DIVERGES: `freeHeap(f, sizeof(*f))` is the garbage collector's; the rest is `clean_prolog_flag`'s. Not a declared-equivalent candidate:
# the flag is altered (it becomes an integer flag without value).
"Empty the flag `f` and release it: `clean_prolog_flag` (pl-prologflag.c)."
function freePrologFlag(ld::PL_local_data{T}, f::prolog_flag{T})::Nothing where {T}
    clean_prolog_flag(ld, f)
    return nothing
end

# PORT: pl-prologflag.c freeSymbolPrologFlagTable
# DIVERGES: a function of the local data, the name and the flag, as `copySymbolPrologFlagTable` (the `free_symbol` hook of upstream's
# `TableWP`).
"Release the flag `f` and its name when their table is cleared or freed (pl-prologflag.c)."
function freeSymbolPrologFlagTable(
    ld::PL_local_data{T}, name::T, f::prolog_flag{T}
)::Nothing where {T}
    PL_unregister_atom(ld, name)
    freePrologFlag(ld, f)
    return nothing
end

# ORIGINAL: upstream's `copyHTableWP(ldold->prolog_flag.table)` of `copy_local_data` (pl-thread.c:2308-2312), which runs under
# `L_PLFLAG`: the flag table is not a `Table` of words (design D2). A deleted flag's empty slot is not copied.
"The table a new thread gets: a copy of the thread `ld`'s own flag table, each flag by `copySymbolPrologFlagTable`; `nothing` if it has none."
function copyPrologFlagTable(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Union{Nothing, prolog_flag_table{T}} where {T}
    tab = ld.prolog_flag_table
    tab === nothing && return nothing
    new = prolog_flag_table{T}()
    locked = PL_LOCK_unheld(gd, L_PLFLAG)
    try
        for (i, f) in enumerate(tab.entries)
            f === nothing && continue
            k = tab.names[i]
            _add_prolog_flag!(
                new, _atom_word!(ld, k), k, copySymbolPrologFlagTable(ld, k, f)
            )
        end
    finally
        PL_UNLOCK_taken(gd, L_PLFLAG, locked)
    end
    return new
end

# ORIGINAL: upstream's `destroyHTableWP(ld->prolog_flag.table)` of `freePrologLocalData` (pl-setup.c:1790-1794), which runs
# under `L_PLFLAG`.
"Release the flag table of the finished thread `ld`, each flag by `freeSymbolPrologFlagTable`."
function destroyPrologFlagTable!(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Nothing where {T}
    tab = ld.prolog_flag_table
    tab === nothing && return nothing
    ld.prolog_flag_table = nothing
    fill!(ld.prolog_flag_cache.name, UInt64(0))             # (upstream's engine ends here; this record can be used again)
    locked = PL_LOCK_unheld(gd, L_PLFLAG)
    try
        for (i, f) in enumerate(tab.entries)
            f === nothing && continue
            freeSymbolPrologFlagTable(ld, tab.names[i], f)
        end
        empty!(tab.entries)
        empty!(tab.names)
        empty!(tab.table)
    finally
        PL_UNLOCK_taken(gd, L_PLFLAG, locked)
    end
    return nothing
end

# PORT: pl-prologflag.c put_saved_flag_value
# DIVERGES: the local data is an argument; a type upstream's `switch` does not hold (`assert(0)`) raises an error.
"Put the value of the saved flag `saved` into the term reference `val` (pl-prologflag.c)."
function put_saved_flag_value(
    ld::PL_local_data{T}, val::term_t, saved::prolog_flag{T}
)::Bool where {T}
    type = saved.flags & FT_MASK
    if type == FT_BOOL || type == FT_ATOM
        return PL_put_atom(ld, val, saved.a)
    elseif type == FT_INTEGER
        return PL_put_int64(ld, val, Int(saved.i))
    elseif type == FT_FLOAT
        return PL_put_float(ld, val, saved.f)
    elseif type == FT_TERM
        return PL_recorded(ld, saved.t::record{T}, val)
    end
    error("put_saved_flag_value: the saved flag has the type $type")
end

# PORT: pl-prologflag.c ensure_local_flag
# DIVERGES: the local data is an argument.
"The flag `f`, named `k`, as the table of the thread `ld` holds it: `f` if it is local, else a local copy, also while one thread exists (pl-prologflag.c)."
function ensure_local_flag(
    ld::PL_local_data{T}, k::T, f::prolog_flag{T}
)::prolog_flag{T} where {T}
    if (f.flags & FF_ISLOCAL) == 0
        f = copy_prolog_flag(ld, f)
        register_local_flag(ld, k, f)
        PL_register_atom(ld, k)                             # the partner is freeSymbolPrologFlagTable
    end
    return f
end

# ORIGINAL: `f = lookupHTableWP(LD->prolog_flag.table, k)`, and if there is none that of the database: the lookup of
# `push_prolog_flag/2` and `pop_prolog_flag/1`, which marks no flag accessed. The table it was found in is the second value.
function _local_or_global_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, w::UInt64
)::Tuple{Union{Nothing, prolog_flag{T}}, prolog_flag_table{T}} where {T}
    tab = ld.prolog_flag_table
    if tab !== nothing
        f = _prolog_flag_table_get(tab, w)
        f !== nothing && return (f, tab)
    end
    return (_prolog_flag_table_get(gd, w), gd.prolog_flag)
end

# PORT: pl-prologflag.c push_prolog_flag
# DIVERGES: the database and the local data are arguments; the module is its record; `L_PLFLAG` is taken with `PL_LOCK_unheld`.
"`push_prolog_flag(+Flag, +Value)`: save the value of `Flag`, or that it is absent, and set it to `Value` (pl-prologflag.c)."
function push_prolog_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, A1::term_t, value::term_t
)::Bool where {T}
    key = PL_new_term_ref(ld)
    ok, mi = PL_strip_module(gd, ld, A1, MODULE_parse(ld), key)
    ok || return false
    k = PL_get_atom_ex(ld, key)
    k === nothing && return false
    m = gd.modules[mi]
    w = _atom_word!(ld, k)
    locked = PL_LOCK_unheld(gd, L_PLFLAG)
    try
        f, _ = _local_or_global_flag(gd, ld, w)
        if f !== nothing
            check_flag_write_access(ld, f, k, UInt32(0)) || return false
            if (f.flags & FF_SHARED) != 0                   # pushing is per thread
                key2 = PL_new_term_ref(ld)
                return PL_put_atom(ld, key2, k) &&
                       PL_error(
                    ld, "", 0, "the flag is shared", ERR_PERMISSION, mk_sym(T, :push),
                    mk_sym(T, :prolog_flag), key2
                )
            end
            f = ensure_local_flag(ld, k, f)
            saved = copy_prolog_flag(ld, f)
            rc = set_flag_value(gd, ld, f, m, k, value)
            if rc
                saved.pushed = f.pushed
                f.pushed = saved
            else
                clean_prolog_flag(ld, saved)
            end
            return rc
        end

        nf = new_prolog_flag(ld, value, FT_FROM_VALUE)
        nf === nothing && return false
        nf.special = find_special_flag(k)
        absent = prolog_flag{T}(FT_INTEGER | FF_PUSH_ABSENT, mk_sym(T, Symbol("false")))
        nf.pushed = absent
        register_local_flag(ld, k, nf)
        PL_register_atom(ld, k)                                 # the partner is pop_prolog_flag
        return true
    finally
        PL_UNLOCK_taken(gd, L_PLFLAG, locked)
    end
end

# PORT: pl-prologflag.c push_prolog_flag as pl_push_prolog_flag2_va
# (PRED_IMPL("push_prolog_flag", 2, push_prolog_flag, 0))
"`push_prolog_flag(+Flag, +Value)` (pl-prologflag.c)."
function pl_push_prolog_flag2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    return push_prolog_flag(_query_gd(ld), ld, A1, A2) ? FTRUE : FFALSE
end

# PORT: pl-prologflag.c pop_prolog_flag
# DIVERGES: as `push_prolog_flag`; the table's slot of a flag that was absent at its push is emptied (`deletePrologFlag!`).
"`pop_prolog_flag(+Flag)`: restore the state `push_prolog_flag/2` saved; `existence_error(pushed_flag, Flag)` without a push (pl-prologflag.c)."
function pop_prolog_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, A1::term_t
)::Bool where {T}
    key = PL_new_term_ref(ld)
    ok, mi = PL_strip_module(gd, ld, A1, MODULE_parse(ld), key)
    ok || return false
    k = PL_get_atom_ex(ld, key)
    k === nothing && return false
    m = gd.modules[mi]
    w = _atom_word!(ld, k)
    locked = PL_LOCK_unheld(gd, L_PLFLAG)
    try
        f, tab = _local_or_global_flag(gd, ld, w)
        if f === nothing || f.pushed === nothing
            ex = PL_new_term_ref(ld)
            return PL_put_atom(ld, ex, k) &&
                   PL_error(ld, ERR_EXISTENCE, mk_sym(T, :pushed_flag), ex)
        end

        prev = f.pushed::prolog_flag{T}
        if (prev.flags & FF_PUSH_ABSENT) != 0
            f.pushed = nothing
            deletePrologFlag!(tab, w)
            FLAG_CACHE_INVALIDATE(gd)                       # before freeing f
            clean_prolog_flag(ld, f)
            PL_unregister_atom(ld, k)
            return true
        end

        restore = PL_new_term_ref(ld)
        rc = put_saved_flag_value(ld, restore, prev)
        if rc
            f.pushed = prev.pushed
            prev.pushed = nothing
            rc = set_flag_value(gd, ld, f, m, k, restore)
            clean_prolog_flag(ld, prev)
        end
        return rc
    finally
        PL_UNLOCK_taken(gd, L_PLFLAG, locked)
    end
end

# PORT: pl-prologflag.c pop_prolog_flag as pl_pop_prolog_flag1_va
# (PRED_IMPL("pop_prolog_flag", 1, pop_prolog_flag, 0))
"`pop_prolog_flag(+Flag)` (pl-prologflag.c)."
function pl_pop_prolog_flag1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return pop_prolog_flag(_query_gd(ld), ld, PL__t0) ? FTRUE : FFALSE
end

# ── the predicates (pl-prologflag.c) ─────────────────────────────────────────────────────────────
# PORT: pl-prologflag.c dcurrent_prolog_flag as pl_dcurrent_prolog_flag5_va
# (PRED_IMPL("$current_prolog_flag", 5, dcurrent_prolog_flag, PL_FA_NONDETERMINISTIC))
"`'\$current_prolog_flag'(?Key, ?Value, ?Scope, ?Access, ?Type)` (pl-prologflag.c)."
function pl_dcurrent_prolog_flag5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4, A5 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4
    return pl_prolog_flag5(_query_gd(ld), ld, A1, A2, A3, A4, A5, PL__ctx)
end

# PORT: pl-prologflag.c dcurrent_prolog_flag as pl_dcurrent_prolog_flag2_va
# (PRED_IMPL("$current_prolog_flag", 2, dcurrent_prolog_flag, 0))
# SYNC 11.0.4: d05ef95f5
"`'\$current_prolog_flag'(+Key, ?Value)` is semidet: current_prolog_flag/2 for an atom Key (pl-prologflag.c)."
function pl_dcurrent_prolog_flag2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)
    m = MODULE_parse(ld)

    k = PL_get_atom_ex(ld, A1)
    k === nothing && return FFALSE
    f = lookupFlag(gd, _atom_word!(ld, k), ld)
    f === nothing && return FFALSE
    if (f.flags & FF_SHARED) != 0
        return unify_shared_prolog_flag(gd, ld, m, k, f, A2, 0, 0) ? FTRUE : FFALSE
    end

    return unify_prolog_flag_value(gd, ld, m, k, f, A2) ? FTRUE : FFALSE
end

# PORT: pl-prologflag.c current_prolog_flag as pl_current_prolog_flag2_va
# (PRED_IMPL("current_prolog_flag", 2, current_prolog_flag, PL_FA_ISO|PL_FA_NONDETERMINISTIC))
"`current_prolog_flag(?Key, ?Value)` (pl-prologflag.c)."
function pl_current_prolog_flag2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    return pl_prolog_flag5(_query_gd(ld), ld, A1, A2, 0, 0, 0, PL__ctx)
end

# ── defining the flags (pl-prologflag.c) ─────────────────────────────────────────────────────────
# PORT: pl-prologflag.c currentFileNameCaseHandling as _current_file_name_case_handling
# (pl-prologflag.c:675-684) on the database's mask.
"The value of the flag `file_name_case_handling` from the mask bits of `gd` (pl-prologflag.c)."
function _current_file_name_case_handling(gd::PL_global_data)::String
    mask = gd.prolog_flag.mask
    (mask & prologFlagMask(PLFLAG_FILE_CASE)) != 0 && return "case_sensitive"
    (mask & prologFlagMask(PLFLAG_FILE_CASE_PRESERVING)) != 0 && return "case_preserving"
    return "case_insensitive"
end

# ORIGINAL: the machine-dependent values of design D5, read from Julia and the OS.
"The seconds west of Greenwich of the standard time (`timezone`, set by `tzset()`): the UTC offset of local time, the smaller of now's and six months on (a daylight saving time only adds), negated; 0 where libc has none."
function _timezone_seconds()::Int
    @static Sys.iswindows() && return win32_timezone_seconds()      # its `strftime` may write a name for `%z`
    try
        now = time()
        east = min(_utc_offset(now), _utc_offset(now + 182 * 86400.0))
        return -east
    catch
        return 0
    end
end

# The offset of local time from UTC at the Unix time `t`, in seconds east: libc's `%z` (`+hhmm`).
function _utc_offset(t::Float64)::Int
    z = Libc.strftime("%z", t)
    sgn = z[1] == '-' ? -1 : 1
    return sgn * (parse(Int, z[2:3]) * 3600 + parse(Int, z[4:5]) * 60)
end

# ORIGINAL: `unicode_syntax_version` is a build-time constant of upstream (src/pl-umap-version.h, generated
# with src/pl-umap.c by Unicode/prolog_syntax_map.pl); the kernel's table (src/pl-umap.jl) is carried from the
# same generated file, so the version is the oracle's at the pin.
"The Unicode version of the syntax map (pl-umap-version.h `UNICODE_SYNTAX_VERSION`)."
const UNICODE_SYNTAX_VERSION = "17.0.0"

# ORIGINAL: the version of the system the pin names (src/pl-version.h `PLVERSION`: major*10000+minor*100+patch).
"The SWI-Prolog version the port follows, as the flag `version` has it: 11.0.4 is 110004 (SWI-Prolog.h `PLVERSION`)."
const PLVERSION = 110004

# `PLARCH` is the build's own (pl-version.h is generated by the build, it is not in the pin's tree), so no PORT marker:
# (the build's `<cpu>-<os>` name; the `arch` flag and pl-init.c `arch` print it)
# cmake/Ports.cmake:17-20 is the lower-cased `<processor>-<system>` name of CMake; cmake/port/Windows.cmake:12-25 names Windows itself.
"The architecture name of a build for the system `kernel` (`Sys.KERNEL`) and the processor `cpu` (`Sys.ARCH`) (cmake/Ports.cmake)."
function _plarch(kernel::Symbol, cpu::Symbol)::String
    if kernel === :NT
        cpu === :aarch64 && return "arm64-win64"
        return cpu === :x86_64 ? "x64-win64" : "i386-win32"
    end
    kernel === :Darwin && cpu === :aarch64 && return "arm64-darwin"     # the processor's name there
    return string(cpu, "-", lowercase(string(kernel)))
end

"The architecture name of the build, as the flag `arch` has it, `x86_64-linux` (pl-version.h `PLARCH`)."
const PLARCH = _plarch(Sys.KERNEL, Sys.ARCH)

# ORIGINAL: upstream's `compiled_at` is the C compiler's `__DATE__ ", " __TIME__` (the `#elif defined(__DATE__) &&
# defined(__TIME__)` branch, pl-prologflag.c:2785-2787, which every C compiler satisfies, so a build without cmake's
# BUILD_DATE still defines it): `Mmm dd yyyy, hh:mm:ss`. The kernel has no C compilation: the value is the time Julia
# compiled this file (the package's precompilation), in the same layout.
"The time the kernel was compiled, laid out as the C compiler's `__DATE__`, `__TIME__` (the flag `compiled_at`)."
const COMPILED_AT = Libc.strftime("%b %e %Y, %T", time())

# ORIGINAL (design D3, D4): initTabling's flags (pl-tabling.c:12696-12706 at the pin, with the two of
# `initPrologFlags` for the tabling thresholds, pl-prologflag.c:2587-2592); `initTabling!` (src/pl-tabling.jl) is the
# thread's part of it, so the flags are defined here, at their defaults, in upstream's order.
"Define the Prolog flags of the tabling restraints (pl-tabling.c `initTabling`)."
function _init_tabling_flags!(gd::PL_global_data{T})::Nothing where {T}
    setPrologFlag(gd, "max_table_subgoal_size_action", FT_ATOM, "error")
    setPrologFlag(gd, "max_table_answer_size_action", FT_ATOM, "error")
    setPrologFlag(gd, "max_answers_for_subgoal_action", FT_ATOM, "error")
    setPrologFlag(gd, "max_table_subgoal_size", FT_INTEGER, -1)
    setPrologFlag(gd, "max_table_answer_size", FT_INTEGER, -1)
    setPrologFlag(gd, "max_answers_for_subgoal", FT_INTEGER, -1)
    # the four flags of the incomplete-subgoal and SCC tripwires: swipl-devel V10.1.20 src/pl-tabling.c:12709-12712 (initTabling)
    setPrologFlag(gd, "max_incomplete_subgoals_action", FT_ATOM, "error")
    setPrologFlag(gd, "max_incomplete_subgoals", FT_INTEGER, -1)
    setPrologFlag(gd, "max_scc_subgoals_action", FT_ATOM, "error")
    setPrologFlag(gd, "max_scc_subgoals", FT_INTEGER, -1)
    setPrologFlag(gd, "table_monotonic", FT_ATOM, "eager")
    return nothing
end

# PORT: pl-prologflag.c setArgvPrologFlag as _set_argv_prolog_flag!
# The flags that hold a list of atoms: `os_argv` and `argv` (pl-prologflag.c `setArgvPrologFlag`,
# swipl-devel cbf4e189 src/os/pl-prologflag.c:2857-2876): the list is built in a foreign frame of its own,
# discarded once the flag holds its record, so the term reference and the list's cells do not outlive the call.
function _set_argv_prolog_flag!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, flag::String, argv::Vector{String}
)::Nothing where {T}
    fid = PL_open_foreign_frame(ld)                 # fid_t fid = PL_open_foreign_frame();
    t = PL_new_term_ref(ld)
    lst = mk_nil(T)
    for i in length(argv):-1:1
        if !isvalid(argv[i])                        # !PL_unify_chars(e, PL_ATOM|REP_FN, -1, argv[n])
            fatalError_noreturn(                    # its clean-up has emptied the stacks: no frame is left to discard
                ld,
                "Could not set Prolog flag argv:\n\tcurrent locale cannot represent argv[$(i - 1)] ($(argv[i]))"
            )
        end
        lst = mk_expr(T, T[gd.atom_dot, mk_sym(T, Symbol(argv[i])), lst])
    end
    putSlotValue!(ld, t + 1, lst)
    setPrologFlag(gd, ld, flag, FT_TERM, t)
    PL_discard_foreign_frame(ld, fid)               # PL_discard_foreign_frame(fid);
    return nothing
end

# PORT: pl-prologflag.c checkPrologFlagsAccess
# (swipl-devel cbf4e189, src/os/pl-prologflag.c:2968-3010)
# DIVERGES: the database and the local data are arguments (`HAS_LD` holds: `PL_cleanup` runs in a local data); the
# list of names is built as one term and put in one reference, where upstream unifies it cell by cell through
# `head` and `tail`; the walk is the table's creation order, not upstream's hash order (design D2, audit D-0149
# item 1), so with two or more names the list's order can differ.
"""
    checkPrologFlagsAccess(gd, ld) -> Bool

Print the warning `not_accessed_flags(Names)` for the flags created with `warn_not_accessed(true)` (as `-D`
makes an unknown flag) that nothing has read since; false where printing it raised (pl-prologflag.c).
"""
function checkPrologFlagsAccess(gd::PL_global_data{T}, ld::PL_local_data{T})::Bool where {T}
    rc = true
    fid = isempty(ld.slots) ? 0 : PL_open_foreign_frame(ld)     # lBase ? .. : 0: no stacks. SYNC 11.0.4: 24ce35d98
    if fid != 0
        tbl = gd.prolog_flag
        names = T[]
        for i in eachindex(tbl.entries)                 # FOR_TABLE(GD->prolog_flag.table, n, v): no lock, as there
            f = tbl.entries[i]
            isnothing(f) && continue
            if (f.flags & FF_WARN_NOT_ACCESSED) != 0 && (f.flags & FF_ACCESSED) == 0
                push!(names, tbl.names[i])              # found++; PL_unify_list(tail, head, tail) …
            end
        end
        if !isempty(names)                              # if ( found && rc )
            list = PL_new_term_ref(ld)
            lst = mk_nil(T)                             # PL_unify_nil(tail)
            for i in length(names):-1:1
                lst = mk_expr(T, T[gd.atom_dot, names[i], lst])
            end
            putSlotValue!(ld, list + 1, lst)
            rc = printMessage(                          # printMessage(ATOM_warning, PL_FUNCTOR_CHARS,
                ld, :warning, _message_term(ld, :not_accessed_flags, list)
            )                                           #   "not_accessed_flags", 1, PL_TERM, list)
        end
        PL_discard_foreign_frame(ld, fid)
    end
    return rc
end

# Not a port of C code: the cmake variable SO_EXT (src/CMakeLists.txt:40).
"The shared-object extension, `SO_EXT` (src/CMakeLists.txt:40: `CMAKE_SHARED_MODULE_SUFFIX` without its dot)."
const SO_EXT = Sys.iswindows() ? "dll" : "so"

# Not a port of C code: the macros of config.h that the flags of the `O_DYNAMIC_EXTENSIONS` block hold (cmake/Params.cmake:28-58).
# DIVERGES: they are the build's own; there is no C build here, so they are what CMake gives the pin on a Linux host with the compilers in /usr/bin.
"The environment variable with the search path of the shared objects (cmake/Params.cmake `SO_PATH`)."
const SO_PATH = if Sys.iswindows()
    "PATH"
elseif Sys.isapple()
    "DYLD_LIBRARY_PATH"
else
    "LD_LIBRARY_PATH"
end
"The C compiler of the build (config.h `C_CC`)."
const C_CC = "/usr/bin/cc"
"The C++ compiler of the build (config.h `C_CXX`)."
const C_CXX = "/usr/bin/c++"
"The libraries a foreign extension is linked with (config.h `C_LIBS`)."
const C_LIBS = ""
# cmake/Params.cmake:68: the lower-cased CMAKE_EXECUTABLE_FORMAT, which CMake reads from the first bytes of a program it built
# (CMakeDetermineCompilerId.cmake:1046-1068: `ELF`, `MACHO`; it has no name for a Windows program: `Unknown`, :239).
"The format of an executable file of the system `kernel` (`EXEC_FORMAT`, cmake/Params.cmake)."
_exec_format(kernel::Symbol)::String =
    if kernel === :NT
        "unknown"
    elseif kernel === :Darwin
        "macho"
    else
        "elf"
    end
"The format of the build's executable file (`EXEC_FORMAT`)."
const EXEC_FORMAT = _exec_format(Sys.KERNEL)
"The Prolog library a foreign extension is linked with (config.h `C_LIBPLSO`): none where the format is ELF (cmake/Params.cmake:42-46)."
const C_LIBPLSO = EXEC_FORMAT == "elf" ? "" : "-lswipl"
"The linker's options for a foreign extension (config.h `C_LDFLAGS`)."
const C_LDFLAGS = ""
"The compiler's options for a foreign extension (config.h `C_CFLAGS`)."
const C_CFLAGS = "-fPIC -pthread"
# DIVERGES: the kernel has one build; it leaves out the checks of the C's debug build (`O_DEBUG`), as the build type `Release` does.
"The build type (`BUILD_TYPE`, src/CMakeLists.txt:559, and the `CMAKE_BUILD_TYPE` of version.h)."
const BUILD_TYPE = "Release"

# Not a port of C code: the value of cmake/GitVersion.cmake's GIT_VERSION, which pl-version.c setGITVersion reads.
"The `version_git` flag: `git describe --match \"V*\"` of the pin b610936f1d70, the tag V11.0.4, with the `V` cut (cmake/GitVersion.cmake)."
const GIT_VERSION = "11.0.4"

# PORT: pl-prologflag.c set_arch
# (src/os/pl-prologflag.c:2445-2471)
# DIVERGES: the database is the argument. The `__APPLE__` branch (`apple_universal_binary`, `sysctlbyname("hw.cputype")`) is that of a
# program for two processors, `PLARCH` "fat-darwin"; Julia's is for one, so `_plarch` never answers that name.
"Define the flag `arch` (read only) as `PLARCH` (pl-prologflag.c `set_arch`)."
function set_arch(gd::PL_global_data{T})::Nothing where {T}
    setPrologFlag(gd, "arch", FT_ATOM | FF_READONLY, PLARCH)
    return nothing
end

# PORT: pl-prologflag.c set_libswipl
# (src/os/pl-prologflag.c:2474-2497)
# DIVERGES: no libswipl is loaded, so `dladdr` (:2483-2488) has no object to find and the `#ifdef LIBPL_PATH` fallback
# (:2491-2493, `FT_ATOM`, writable) answers: `<prefix>/lib/libswipl.so` as cmake/Params.cmake:60-63 builds it (`LIBSWIPL_DIR`
# = `lib`, src/CMakeLists.txt:421-422; `SO_EXT`, :40), the prefix being the package directory `home` lies in. The file is none.
"Define the flag `libswipl` (writable) as the path the library would have under the package directory (pl-prologflag.c `set_libswipl`)."
function set_libswipl(gd::PL_global_data{T})::Nothing where {T}
    @static if Sys.iswindows()
        s = findModulePath("libswipl.dll")
        if s !== nothing
            setPrologFlag(gd, "libswipl", FT_ATOM | FF_READONLY, s)
            return nothing
        end
    end
    setPrologFlag(
        gd,
        "libswipl",
        FT_ATOM,
        joinpath(dirname(dirname(@__DIR__)), "lib", "libswipl." * SO_EXT)
    )
    return nothing
end

# PORT: pl-prologflag.c setTmpDirPrologFlag
# (src/os/pl-prologflag.c:2831-2863, the `__unix__` branch)
# DIVERGES: the database is the argument; `PrologPath` answers `nothing` where the path does not fit `PATH_MAX`
# (NULL), as ported in pl-os.jl, and the value of the environment stays then.
"Define the flag `tmp_dir` as `\$TMP` (read with `Getenv`, so none that is too long), else `SWIPL_TMP_DIR`, in Prolog's path syntax (pl-prologflag.c `setTmpDirPrologFlag`)."
function setTmpDirPrologFlag(gd::PL_global_data{T})::Nothing where {T}
    td = Getenv(Sys.iswindows() ? "TEMP" : "TMP", PATH_MAX)
    td === nothing && (td = SWIPL_TMP_DIR)
    plbuf = PrologPath(td)
    if plbuf !== nothing
        td = plbuf
        @static if Sys.iswindows()                      # `O_XOS`: %TEMP% is often an 8+3 name
            longbuf = xos_case_canonical_filename(plbuf)
            longbuf === nothing || (td = longbuf)
        end
    end
    setPrologFlag(gd, "tmp_dir", FT_ATOM, td)
    return nothing
end

# PORT: pl-prologflag.c setTZPrologFlag
# (src/os/pl-prologflag.c:2890-2899)
# DIVERGES: the database is the argument; `tzset()` is libc's own, read at the first `strftime`, and `timezone` is
# `_timezone_seconds` (the UTC offset of standard time, derived from `%z` as Julia has no `timezone` variable).
"Define the flag `timezone` (read only), the seconds west of Greenwich of standard time (pl-prologflag.c `setTZPrologFlag`)."
function setTZPrologFlag(gd::PL_global_data{T})::Nothing where {T}
    setPrologFlag(gd, "timezone", FT_INTEGER | FF_READONLY, _timezone_seconds())
    return nothing
end

# PORT: pl-prologflag.c setVersionPrologFlag
# (src/os/pl-prologflag.c:2902-2942, with `setGITVersion`, pl-version.c:41-48, called at its end)
# DIVERGES: the database and the local data are arguments (the foreign frame of the C is the caller's `ld`); `PLVERSION_TAG`
# is empty at the pin, so the `tag(_)` option list is `[]`; the term is built as one expression, `swi(11, 1, 0, [])`, as
# the `PL_FUNCTOR_CHARS` of `PLNAME` builds it, and only for a term type whose terms hold integers (`_holds_payload`).
# `GIT_VERSION` is cmake/GitVersion.cmake's `git describe --match "V*"` of the pin with the `V` cut, as a build of the pin
# gets it.
"Define the flags `version_data` (read only; `swi(Major, Minor, Patch, [])`), `version_git` and `cmake_build_type` (pl-prologflag.c `setVersionPrologFlag`, pl-version.c `setGITVersion`)."
function setVersionPrologFlag(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Nothing where {T}
    if _holds_payload(T, Int64)                         # version_data holds integers
        major = PLVERSION ÷ 10000
        minor = (PLVERSION ÷ 100) % 100
        patch = PLVERSION % 100
        t = PL_new_term_ref(ld)
        putSlotValue!(
            ld, t + 1,
            mk_expr(
                T,
                T[
                    mk_sym(T, :swi), mk_gnd(T, major), mk_gnd(T, minor),
                    mk_gnd(T, patch), mk_nil(T)
                ]
            )
        )
        setPrologFlag(gd, ld, "version_data", FT_TERM | FF_READONLY, t)
    end
    setGITVersion(gd)                                   # the end of the version flags (pl-prologflag.c:2930)
    return nothing
end

# PORT: pl-prologflag.c initPrologFlagTable
# (src/os/pl-prologflag.c:2519-2528)
# DIVERGES: the database's table is made by its constructor (`prolog_flag_table{T}()`, and the field is `const`), so the
# `if ( !GD->prolog_flag.table )` branch (`initPrologThreads`, `newHTableWP(256)`, `simpleMutexInit`) never runs: the call
# answers the table that is there and leaves its flags alone, as upstream does for a table that exists.
"The table of the Prolog flags of `gd`, created if there is none (pl-prologflag.c `initPrologFlagTable`; the constructor made it)."
function initPrologFlagTable(gd::PL_global_data{T})::prolog_flag_table{T} where {T}
    return gd.prolog_flag
end

# PORT: pl-prologflag.c cleanupPrologFlags
# (src/os/pl-prologflag.c:3024-3040)
# DIVERGES: the table cannot be unset (a `const` field), so it is emptied: its slots, the names and the index of the atom
# words. The local data is an argument (the atom table); the mutex (`simpleMutexDelete`) is the garbage collector's. The mask of the initial thread is
# the database's own field, not the table's, and stays (upstream leaves `GD->prolog_flag.mask` alone too).
"Release every Prolog flag of `gd`, each by `freeSymbolPrologFlagTable` (pl-prologflag.c `cleanupPrologFlags`, the cleanup of `PL_cleanup`)."
function cleanupPrologFlags!(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Nothing where {T}
    t = gd.prolog_flag
    for (i, f) in enumerate(t.entries)                  # destroyHTableWP(t), t->free_symbol = freeSymbolPrologFlagTable
        f === nothing || freeSymbolPrologFlagTable(ld, t.names[i], f)
    end
    empty!(t.entries)
    empty!(t.names)
    empty!(t.table)
    FLAG_CACHE_INVALIDATE(gd)                           # (upstream clears `GD` and `LD`)
    free_retired_flags(gd, ld)
    return nothing
end

# PORT: pl-prologflag.c abi_version_dict
# DIVERGES: the six numbers `PL_version_info(PL_VERSION_FLI, _REC, _QLF, _QLF_LOAD, _VM, _BUILT_IN)` answers are the argument `versions`,
# in that order (`setABIVersionPrologFlag(gd, ld)` asks for them). The local data is an argument; `values` is the first of six consecutive
# term references, as `PL_put_dict` takes it.
"Put the dict `abi{foreign_interface: V1, record: V2, qlf: V3, qlf_min_load: V4, vmi: V5, built_in: V6}` of the numbers `versions` into `dict`; false after an error (pl-prologflag.c)."
function abi_version_dict(
    ld::PL_local_data{T}, dict::term_t, versions::NTuple{6, Int}
)::Bool where {T}
    ks = T[
        mk_sym(T, :foreign_interface), mk_sym(T, :record), mk_sym(T, :qlf),
        mk_sym(T, :qlf_min_load), mk_sym(T, :vmi), mk_sym(T, :built_in)
    ]
    vals = PL_new_term_refs(ld, 6)

    for i in 0:5
        PL_unify_integer(ld, vals + i, versions[i + 1]) || return false
    end

    return PL_put_dict(ld, dict, mk_sym(T, :abi), 6, ks, vals)
end

# PORT: pl-prologflag.c setABIVersionPrologFlag
# DIVERGES: the database, the local data and the six numbers (see `abi_version_dict`) are arguments; a foreign frame that cannot be
# opened ends the function (upstream does not look). The method below, without the numbers, is the one the setup calls (pl-setup.c:178).
"Define the read-only flag `abi_version` with the dict of `abi_version_dict` (pl-prologflag.c)."
function setABIVersionPrologFlag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, versions::NTuple{6, Int}
)::Nothing where {T}
    fid = PL_open_foreign_frame(ld)
    fid == 0 && return nothing
    t = PL_new_term_ref(ld)

    if abi_version_dict(ld, t, versions)
        setPrologFlag(gd, ld, "abi_version", FF_READONLY | FT_TERM, t)
    end

    PL_discard_foreign_frame(ld, fid)
    return nothing
end

# A METHOD of `setABIVersionPrologFlag` (its marker is above): upstream's own form, which asks `PL_version_info` for the numbers.
# DIVERGES: `vmi` and `built_in` are the signatures of the kernel's own instruction and built-in tables (`PL_version_info`, src/pl-fli.jl), so
# those two NUMBERS differ from swipl's; the flag is defined only for a term type whose terms hold integers, as `version_data`.
"Define the read-only flag `abi_version` with the version numbers of this kernel (pl-prologflag.c, called by pl-setup.c `setupProlog`)."
function setABIVersionPrologFlag(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Nothing where {T}
    _holds_payload(T, Int64) || return nothing
    versions = (
        Int(PL_version_info(PL_VERSION_FLI)), Int(PL_version_info(PL_VERSION_REC)),
        Int(PL_version_info(PL_VERSION_QLF)), Int(PL_version_info(PL_VERSION_QLF_LOAD)),
        Int(PL_version_info(PL_VERSION_VM)), Int(PL_version_info(PL_VERSION_BUILT_IN))
    )
    setABIVersionPrologFlag(gd, ld, versions)
    return nothing
end

# ORIGINAL: upstream has no such function: pl-init.c initPaths finds the running program through `argv[0]` (`findExecutable`, pl-os.c:3293), on
# Windows through `GetModuleFileNameW(NULL)` (pl-nt.c:345). libuv's `uv_exepath` (uv.h, in Julia's library) asks the system for the process's file.
"The file of the running program, links followed: the process's own, whatever name it was started by."
function _running_program()::String
    @static if Sys.iswindows()
        exe = findExecutable(nothing)
        exe === nothing || return exe
    else
        buf = zeros(UInt8, PATH_MAX)
        size = Ref{Csize_t}(PATH_MAX)
        if ccall(:uv_exepath, Cint, (Ptr{UInt8}, Ref{Csize_t}), buf, size) == 0
            n = something(findfirst(iszero, buf), PATH_MAX + 1) - 1
            n > 0 && return String(buf[1:n])
        end
    end
    return joinpath(Sys.BINDIR, Base.julia_exename())
end

# ORIGINAL: the flag `executable` before the command line is read (see `initPaths`, src/pl-init.jl).
"The program the flag `executable` of `gd` names: a host's own value where it set the flag, else `_running_program`."
function _flag_program(gd::PL_global_data{T}, ld::PL_local_data{T})::String where {T}
    f = current_prolog_flag(gd, "executable", ld)
    (f === nothing || (f.flags & FT_MASK) != FT_ATOM) && return _running_program()
    return sym_text(f.a)::String
end

# PORT: pl-prologflag.c initPrologFlags as initPrologFlags!
# DIVERGES: the database is the argument and the flags go to its table, in upstream's order. The order of the
# calls of pl-setup.c (`initClauseIndexing`, `initPrologFlags`, `initTabling`, `initArith`) is kept inside
# this function, so the constructor of the database makes one call, before `initBuildIns!` (pl-setup.c:136
# comes before :158). The command-line options are their defaults, with `-q` absent (`verbose` is `normal`),
# and `GD->options.traditional` read from `gd`. NOT DEFINED, as the file header says: the build's configuration flags,
# the Android, conda, WASM
# and runtime-only flags; `xpce` (`--pce` and `--no-pce` define it: `apply_options_to_flags!`); `asan`. `PL_set_prolog_flag`'s
# `cpu_count` (setOSPrologFlags, pl-os.c) is a plain definition here. Records are made in a local data of its
# own, which this function drops.
"Define the Prolog flags of the database `gd` at their defaults (pl-prologflag.c `initPrologFlags`, and the flags of the files it calls)."
function initPrologFlags!(gd::PL_global_data{T})::Nothing where {T}
    # the bits pl-os.c (:164-167) and pl-init.c (:998, :1001, :1512) set before initPrologFlags
    Sys.iswindows() || (gd.prolog_flag.mask |= prologFlagMask(PLFLAG_FILE_CASE))
    gd.prolog_flag.mask |=
        prologFlagMask(PLFLAG_FILE_CASE_PRESERVING) |
        prologFlagMask(PLFLAG_DEBUGINFO) | prologFlagMask(PLFLAG_SIGNALS) |
        prologFlagMask(PLFLAG_TTY_CONTROL) |            # systemDefaults.notty is false
        prologFlagMask(PLFLAG_GCTHREAD)                 # pl-init.c:1002

    initClauseIndexing!(gd)                             # pl-setup.c:123

    setPrologFlag(gd, "iso", FT_BOOL, false, PLFLAG_ISO)
    set_arch(gd)
    @static if Sys.iswindows()
        setPrologFlag(gd, "windows", FT_BOOL | FF_READONLY, true, 0)
        wine_version = PL_w32_running_under_wine()
        wine_version === nothing ||
            setPrologFlag(gd, "wine_version", FT_ATOM | FF_READONLY, wine_version)
        setPrologFlag(          # `#if O_XOS`
            gd, "win_file_access_check", FT_ATOM, get_win_file_access_check(XOS)
        )
    end
    setPrologFlag(
        gd,
        "file_name_case_handling",
        FT_ATOM | FF_READONLY,
        _current_file_name_case_handling(gd)
    )
    setPrologFlag(gd, "path_max", FT_INTEGER | FF_READONLY, 4096)
    setPrologFlag(gd, "version", FT_INTEGER | FF_READONLY, PLVERSION)
    setPrologFlag(gd, "dialect", FT_ATOM | FF_READONLY, "swi")
    # pl-prologflag.c:2548-2549 defines `home` where `systemDefaults.home` is known; the kernel's own is the HOME TREE of R2 LB4
    # (design D5, audit D-0151 item 6; loader_boot.md LD6): `home` in the package directory, a tree of links over vendor/swipl-devel
    # and packages/plunit that tools/build_home.jl builds (swipl's build home, cmake/InstallSource.cmake:8-25)
    home = _plhome()
    gd.defaults_home = home                             # systemDefaults.home (pl-init.c initPaths): `$cmd_option_val(home, _)` reads it
    setPrologFlag(gd, "home", FT_ATOM | FF_READONLY, home)
    set_libswipl(gd)
    # Upstream: pl-prologflag.c:2557-2559 `#ifdef EXEC_FORMAT  setPrologFlag("executable_format", FT_ATOM|FF_READONLY, EXEC_FORMAT)`, placed
    # before `executable`; cmake/Params.cmake:68 sets EXEC_FORMAT to the lower-cased CMAKE_EXECUTABLE_FORMAT, `elf` on Linux.
    # library(qsave) reads it in `system_specific_join/2` (qsave.pl:267).
    setPrologFlag(gd, "executable_format", FT_ATOM | FF_READONLY, EXEC_FORMAT)
    setPrologFlag(gd, "executable", FT_ATOM | FF_READONLY, _running_program())
    setPrologFlag(gd, "pid", FT_INTEGER | FF_READONLY, Int(Libc.getpid()))
    setPrologFlag(gd, "optimise", FT_BOOL, false, PLFLAG_OPTIMISE)
    setPrologFlag(gd, "optimise_unify", FT_BOOL, true, PLFLAG_OPTIMISE_UNIFY)
    setPrologFlag(
        gd, "generate_debug_info", FT_BOOL,
        (gd.prolog_flag.mask & prologFlagMask(PLFLAG_DEBUGINFO)) != 0, PLFLAG_DEBUGINFO
    )
    setPrologFlag(gd, "protect_static_code", FT_BOOL, false, PLFLAG_PROTECT_STATIC_CODE)
    setPrologFlag(gd, "last_call_optimisation", FT_BOOL, true, PLFLAG_LASTCALL)
    setPrologFlag(gd, "vmi_builtin", FT_BOOL, true, PLFLAG_VMI_BUILTIN)
    setPrologFlag(
        gd, "warn_override_implicit_import", FT_BOOL, true,
        PLFLAG_WARN_OVERRIDE_IMPLICIT_IMPORT
    )
    setPrologFlag(gd, "tmp_dir", FT_ATOM, SWIPL_TMP_DIR)            # setTmpDirPrologFlag, below, sets the value
    setPrologFlag(gd, "large_files", FT_BOOL | FF_READONLY, true, 0)
    setPrologFlag(gd, "unload_foreign_libraries", FT_BOOL, false, 0)
    setPrologFlag(gd, "gc", FT_BOOL, true, PLFLAG_GC)
    setPrologFlag(gd, "trace_gc", FT_BOOL, false, PLFLAG_TRACE_GC)
    setPrologFlag(gd, "gc_generational", FT_BOOL, true, PLFLAG_GC_GENERATIONAL)
    setPrologFlag(gd, "gc_code", FT_ATOM, "clause")         # see gc_code_level
    setPrologFlag(gd, "agc_margin", FT_INTEGER, gd.atoms.margin)   # pl-prologflag.c:2612 `(intptr_t)GD->atoms.margin` (INIT2; initAtoms ran first: 0 here, `do_init_atoms!`)
    setPrologFlag(gd, "agc_close_streams", FT_BOOL, false, PLFLAG_AGC_CLOSE_STREAMS)
    setPrologFlag(gd, "table_space", FT_INTEGER, 1 << 30)
    setPrologFlag(gd, "table_compile_threshold", FT_INTEGER, TABLE_COMPILE_THRESHOLD)
    setPrologFlag(gd, "table_drop_intermediate", FT_INTEGER, 0)
    setPrologFlag(gd, "shared_table_space", FT_INTEGER, gd.options.sharedTableSpace)   # `#ifdef O_PLMT` (:2589-2591)
    setPrologFlag(gd, "stack_limit", FT_INTEGER, STACK_LIMIT_DEFAULT * 8)
    # The `O_DYNAMIC_EXTENSIONS` block (pl-prologflag.c:2626-2640). boot/syspred.pl:487-549 compiles its shared-object clauses when the first
    # is true: `use_foreign_library/1,2` go through library(shlib), whose `open_shared_object/3` knows the kernel's own packages by name.
    setPrologFlag(gd, "open_shared_object", FT_BOOL | FF_READONLY, true, 0)
    setPrologFlag(gd, "shared_object_extension", FT_ATOM | FF_READONLY, SO_EXT)
    setPrologFlag(gd, "shared_object_search_path", FT_ATOM | FF_READONLY, SO_PATH)
    setPrologFlag(gd, "c_cc", FT_ATOM, C_CC)
    setPrologFlag(gd, "c_cxx", FT_ATOM, C_CXX)
    setPrologFlag(gd, "c_libs", FT_ATOM, C_LIBS)
    setPrologFlag(gd, "c_libplso", FT_ATOM, C_LIBPLSO)
    setPrologFlag(gd, "c_ldflags", FT_ATOM, C_LDFLAGS)
    setPrologFlag(gd, "c_cflags", FT_ATOM, C_CFLAGS)
    setPrologFlag(gd, "address_bits", FT_INTEGER | FF_READONLY, 64)
    setPrologFlag(gd, "pipe", FT_BOOL, true, 0)        # `#ifdef HAVE_POPEN`: open(pipe(Command), Mode, S) is `Sopen_pipe` (pl-stream.jl)
    setPrologFlag(gd, "threads", FT_BOOL, !gd.options.nothreads, 0)   # `#ifdef O_PLMT` (pl-prologflag.c:2616)
    setPrologFlag(gd, "engines", FT_BOOL, true, 0)      # the `#else` of `O_PLMT`: `#ifdef O_ENGINES` (:2623-2625)
    setPrologFlag(gd, "system_thread_id", FT_INTEGER | FF_READONLY, 0)   # `#ifdef O_PLMT` (:2620); read per thread
    # pl-prologflag.c:2621-2623. `signalGCThread` reads the flag; `GCthread` starts the collector thread (src/pl-thread.jl).
    setPrologFlag(
        gd, "gc_thread", FT_BOOL,
        !gd.options.nothreads &&
            (gd.prolog_flag.mask & prologFlagMask(PLFLAG_GCTHREAD)) != 0,
        PLFLAG_GCTHREAD
    )
    Sys.iswindows() && setPrologFlag(gd, "dde", FT_BOOL | FF_READONLY, true, 0)    # `#ifdef O_DDE`
    setPrologFlag(gd, "debug_on_error", FT_BOOL, true, PLFLAG_DEBUG_ON_ERROR)
    setPrologFlag(gd, "report_error", FT_BOOL, true, PLFLAG_REPORT_ERROR)
    setPrologFlag(gd, "on_error", FT_ATOM, "print")
    setPrologFlag(gd, "on_warning", FT_ATOM, "print")
    setPrologFlag(gd, "break_level", FT_INTEGER | FF_READONLY, 0)
    setPrologFlag(gd, "user_flags", FT_ATOM, "silent")
    setPrologFlag(gd, "editor", FT_ATOM, "default")
    setPrologFlag(gd, "debugger_show_context", FT_BOOL, false, 0)
    setPrologFlag(gd, "autoload", FT_ATOM, "true")
    gd.prolog_flag.mask |= prologFlagMask(PLFLAG_AUTOLOAD)  # setPrologFlagMask(PLFLAG_AUTOLOAD)
    setPrologFlag(gd, "max_tagged_integer", FT_INT64 | FF_READONLY, PLMAXTAGGEDINT)
    setPrologFlag(gd, "min_tagged_integer", FT_INT64 | FF_READONLY, PLMINTAGGEDINT)
    setPrologFlag(gd, "bounded", FT_BOOL | FF_READONLY, false, 0)
    setPrologFlag(gd, "rationals", FT_BOOL | FF_READONLY, true, 0)
    setPrologFlag(gd, "prefer_rationals", FT_BOOL, false, PLFLAG_RATIONAL)
    setPrologFlag(
        gd, "rational_syntax", FT_ATOM,
        O_RATIONAL_SYNTAX == RAT_NATURAL ? "natural" : "compatibility"
    )
    setPrologFlag(gd, "gmp_version", FT_INTEGER | FF_READONLY, Base.GMP.version().major)
    setPrologFlag(gd, "integer_rounding_function", FT_ATOM | FF_READONLY, "toward_zero")
    setPrologFlag(gd, "max_char_code", FT_INTEGER | FF_READONLY, UNICODE_MAX)
    setPrologFlag(
        gd, "unicode_syntax_version", FT_ATOM | FF_READONLY, UNICODE_SYNTAX_VERSION
    )
    setPrologFlag(gd, "max_arity", FT_ATOM | FF_READONLY, "unbounded")
    setPrologFlag(gd, "max_procedure_arity", FT_INTEGER | FF_READONLY, MAXARITY)
    setPrologFlag(gd, "colon_sets_calling_context", FT_BOOL | FF_READONLY, true, 0)
    setPrologFlag(gd, "character_escapes", FT_BOOL, true, PLFLAG_CHARESCAPE)
    setPrologFlag(gd, "character_escapes_unicode", FT_BOOL, true, PLFLAG_CHARESCAPE_UNICODE)
    setPrologFlag(gd, "var_prefix", FT_ATOM, "false")
    setPrologFlag(gd, "unicode_atoms", FT_ATOM, "accept")
    setPrologFlag(gd, "atom_normalize_hook", FT_BOOL, false, 0)
    setPrologFlag(gd, "char_conversion", FT_BOOL, false, PLFLAG_CHARCONVERSION)
    setPrologFlag(gd, "quasi_quotations", FT_BOOL, true, PLFLAG_QUASI_QUOTES)
    setPrologFlag(gd, "write_attributes", FT_ATOM, "ignore")
    setPrologFlag(gd, "stream_type_check", FT_ATOM, "loose")
    setPrologFlag(gd, "occurs_check", FT_ATOM, "false")
    setPrologFlag(gd, "incomparable", FT_ATOM, "arbitrary")
    setPrologFlag(gd, "shift_check", FT_BOOL, false, PLFLAG_SHIFT_CHECK)
    # Upstream pl-prologflag.c:2695-2700 at swipl-devel V10.1.20: `#if O_VALIDATE_API ... setPrologFlag("validate_api", FT_BOOL,
    # !GD->cmdline.optimise, PLFLAG_VALIDATE_API)`. Differs (representation only): the kernel is the build WITH `O_VALIDATE_API`
    # (the reference oracle is one, `validate_api` is `true`); `validateAPI()` (pl-fli.h:138) is read by no kernel code yet, so the
    # bit only carries the flag's value. (owner: FLI, PIN1 red list)
    setPrologFlag(gd, "validate_api", FT_BOOL, !gd.cmdline.optimise, PLFLAG_VALIDATE_API)
    setPrologFlag(gd, "access_level", FT_ATOM, "user")
    setPrologFlag(
        gd, "double_quotes", FT_ATOM, gd.options.traditional ? "codes" : "string"
    )
    setPrologFlag(
        gd, "back_quotes", FT_ATOM, gd.options.traditional ? "symbol_char" : "codes"
    )
    setPrologFlag(gd, "var_tag", FT_ATOM, "dict")
    setPrologFlag(gd, "portable_vmi", FT_BOOL, true, PLFLAG_PORTABLE_VMI)
    setPrologFlag(
        gd, "traditional", FT_BOOL | FF_READONLY, gd.options.traditional, 0
    )
    setPrologFlag(gd, "unknown", FT_ATOM, "error")
    setPrologFlag(gd, "unknown_option", FT_ATOM, "ignore")
    setPrologFlag(gd, "debug", FT_BOOL, false, 0)
    setPrologFlag(gd, "debug_on_interrupt", FT_BOOL, false, PLFLAG_DEBUG_ON_INTERRUPT)
    setPrologFlag(gd, "verbose", FT_ATOM | FF_KEEP, "normal")
    setPrologFlag(gd, "verbose_load", FT_ATOM, "silent")
    setPrologFlag(gd, "verbose_autoload", FT_BOOL, false, 0)
    setPrologFlag(gd, "verbose_file_search", FT_BOOL, false, 0)
    setPrologFlag(gd, "source", FT_BOOL, false, 0)
    setPrologFlag(gd, "source_search_working_directory", FT_BOOL, true, 0)
    setPrologFlag(gd, "sandboxed_load", FT_BOOL, false, 0)
    setPrologFlag(
        gd, "allow_variable_name_as_functor", FT_BOOL, false, ALLOW_VARNAME_FUNCTOR
    )
    setPrologFlag(gd, "allow_dot_in_atom", FT_BOOL, false, PLFLAG_DOT_IN_ATOM)
    setPrologFlag(gd, "toplevel_var_size", FT_INTEGER, 1000)
    setPrologFlag(gd, "toplevel_print_anon", FT_BOOL, false, 0)
    setPrologFlag(gd, "toplevel_name_variables", FT_BOOL, true, 0)
    setPrologFlag(gd, "toplevel_prompt", FT_ATOM, "~m~d~l~! ?- ")
    setPrologFlag(gd, "theme", FT_ATOM | FF_SHARED, "default")
    setPrologFlag(gd, "file_name_variables", FT_BOOL, false, PLFLAG_FILEVARS)
    setPrologFlag(gd, "fileerrors", FT_BOOL, true, PLFLAG_FILEERRORS)
    setPrologFlag(gd, "determinism_error", FT_ATOM, "error")
    # `bundle` (macOS, Windows) is an installed program's, `android` and `conda` are builds of their own: none is this one.
    # `__unix__` is defined on macOS too (pl-incl.h:364-367). A Windows build has `xdg` only for conda and MSYS2.
    Sys.isunix() && setPrologFlag(gd, "unix", FT_BOOL | FF_READONLY, true, 0)
    Sys.islinux() && setPrologFlag(gd, "linux", FT_BOOL | FF_READONLY, true, 0)
    Sys.isapple() && setPrologFlag(gd, "apple", FT_BOOL | FF_READONLY, true, 0)
    Sys.iswindows() || setPrologFlag(gd, "xdg", FT_BOOL | FF_READONLY, true, 0)
    setPrologFlag(gd, "encoding", FT_ATOM, "utf8")
    setPrologFlag(gd, "epilog", FT_BOOL, false, PLFLAG_EPILOG)
    setPrologFlag(
        gd, "tty_control", FT_BOOL,
        (gd.prolog_flag.mask & prologFlagMask(PLFLAG_TTY_CONTROL)) != 0, PLFLAG_TTY_CONTROL
    )
    setPrologFlag(
        gd, "signals", FT_BOOL | FF_READONLY,
        (gd.prolog_flag.mask & prologFlagMask(PLFLAG_SIGNALS)) != 0, PLFLAG_SIGNALS
    )
    setPrologFlag(gd, "packs", FT_BOOL, true, 0)
    setPrologFlag(gd, "heartbeat", FT_INTEGER, 0)
    setPrologFlag(gd, "halt_grace_time", FT_FLOAT, 1.0)
    setPrologFlag(gd, "build_type", FT_ATOM | FF_READONLY, BUILD_TYPE)     # `#ifdef BUILD_TYPE` (:2790-2792)
    setPrologFlag(gd, "compiled_at", FT_ATOM | FF_READONLY, COMPILED_AT)
    setPrologFlag(
        gd, "error_ambiguous_stream_pair", FT_BOOL, false,
        PLFLAG_ERROR_AMBIGUOUS_STREAM_PAIR
    )
    setPrologFlag(gd, "mitigate_spectre", FT_BOOL, false, PLFLAG_MITIGATE_SPECTRE)
    setPrologFlag(gd, "posix_shell", FT_ATOM, "/bin/sh")
    setPrologFlag(gd, "path_sep", FT_ATOM | FF_READONLY, Sys.iswindows() ? ";" : ":")
    setPrologFlag(gd, "dir_sep", FT_ATOM | FF_READONLY, Sys.iswindows() ? "\\" : "/")
    setPrologFlag(gd, "table_incremental", FT_BOOL, false, PLFLAG_TABLE_INCREMENTAL)
    setPrologFlag(gd, "table_subsumptive", FT_BOOL, false, 0)
    setPrologFlag(gd, "table_shared", FT_BOOL, false, PLFLAG_TABLE_SHARED)

    setTmpDirPrologFlag(gd)
    setTZPrologFlag(gd)
    setOSPrologFlags(gd)                                                # cpu_count

    # the flags that hold a term: records, made in a local data of their own
    ld = _bare_local_data(gd)                           # (no stream: the template holds none)
    setVersionPrologFlag(gd, ld)
    _set_argv_prolog_flag!(gd, ld, "os_argv", ["swipl"])
    _set_argv_prolog_flag!(gd, ld, "argv", ["swipl"])
    releaseReservedAtoms(ld)                            # upstream goes on with its batch in LD; this local data ends here

    _init_tabling_flags!(gd)                            # pl-setup.c:154
    initArith!(gd)                                      # pl-setup.c:168
    return nothing
end

# PORT: pl-prologflag.c BeginPredDefs as PL_predicates_from_prologflag
# DIVERGES: the entries of the predicates the kernel has ported, in upstream's order; `PRED_DEF` ors in
# `PL_FA_VARARGS`.
"pl-prologflag.c's registration table (`BeginPredDefs(prologflag)`): the ported entries."
const PL_predicates_from_prologflag = (
    PL_extension("set_prolog_flag", 2, pl_set_prolog_flag2_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension("create_prolog_flag", 3, pl_create_prolog_flag3_va, PL_FA_VARARGS),
    PL_extension(
        "current_prolog_flag", 2, pl_current_prolog_flag2_va,
        PL_FA_ISO | PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension(
        "\$current_prolog_flag", 5, pl_dcurrent_prolog_flag5_va,
        PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("\$current_prolog_flag", 2, pl_dcurrent_prolog_flag2_va, PL_FA_VARARGS),  # SYNC 11.0.4: d05ef95f5
    PL_extension("push_prolog_flag", 2, pl_push_prolog_flag2_va, PL_FA_VARARGS),
    PL_extension("pop_prolog_flag", 1, pl_pop_prolog_flag1_va, PL_FA_VARARGS)
)
