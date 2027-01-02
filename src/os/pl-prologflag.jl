# UPSTREAM: swipl-devel src/os/pl-prologflag.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/os/pl-prologflag.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-atom.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-fli.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-incl.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-index.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-read.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-tabling.c @ af9e2e7ed0be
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
# DIVERGES: the database is an argument, the key an atom WORD.
"Mark the flag `f`, with the key `key`, accessed, if it warns when it never is; a local flag marks the global one too (pl-prologflag.c)."
function accessed_prolog_flag(
    gd::PL_global_data{T}, f::prolog_flag{T}, key::UInt64
)::Nothing where {T}
    if (f.flags & FF_WARN_NOT_ACCESSED) != 0 && (f.flags & FF_ACCESSED) == 0
        f.flags |= FF_ACCESSED

        if (f.flags & FF_ISLOCAL) != 0
            fg = _prolog_flag_table_get(gd, key)
            if fg !== nothing
                fg.flags |= FF_ACCESSED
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

# PORT: pl-prologflag.c lookupFlag
# DIVERGES: the database is an argument, the key an atom WORD (the table's key). `ld` is upstream's `ld`; the default is its `LD`
# (`_flag_ld`); with `nothing` the global table answers.
"The flag with the key `key` (an atom word) in the scopes of `flags`: the table of the thread `ld` (`FF_LOCAL`), then that of `gd` (`FF_GLOBAL`); or `nothing` (pl-prologflag.c)."
function lookupFlag(
    gd::PL_global_data{T}, key::UInt64, ld::Union{Nothing, PL_local_data{T}}=_flag_ld(gd),
    flags::UInt32=FF_LOCAL | FF_GLOBAL
)::Union{Nothing, prolog_flag{T}} where {T}
    f = nothing

    if (flags & FF_LOCAL) != 0 && ld !== nothing
        tab = ld.prolog_flag_table
        if tab !== nothing
            f = _prolog_flag_table_get(tab, key)
        end
    end
    if f === nothing && (flags & FF_GLOBAL) != 0
        f = _prolog_flag_table_get(gd, key)
    end

    f !== nothing && accessed_prolog_flag(gd, f, key)

    return f
end

# PORT: pl-prologflag.c current_prolog_flag
# DIVERGES: the database is an argument, and `ld` as in `lookupFlag`.
"The flag named `name` as the thread `ld` sees it (its own table first), or `nothing` (pl-prologflag.c)."
function current_prolog_flag(
    gd::PL_global_data{T}, name::AbstractString,
    ld::Union{Nothing, PL_local_data{T}}=_flag_ld(gd)
)::Union{Nothing, prolog_flag{T}} where {T}
    k = _uncounted_atom_word!(
        gd.atoms, gd.atom_symbols, mk_sym(T, _sym_of_text(String(name)))
    )
    return lookupFlag(gd, k, ld)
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
deletePrologFlag!(gd::PL_global_data, key::UInt64)::Bool = deletePrologFlag!(
    gd.prolog_flag, key
)

# The flag `name` of the table of `gd`, made if it is new: `(flag, true)`; if it exists, `(flag, false)`,
# or `(nothing, false)` when `flags` has `FF_KEEP` (the first lines of upstream's `setPrologFlag`).
function _prolog_flag_slot!(
    gd::PL_global_data{T}, name::AbstractString, flags::UInt32
)::Tuple{Union{Nothing, prolog_flag{T}}, Bool} where {T}
    tab = gd.prolog_flag
    an = mk_sym(T, _sym_of_text(String(name)))
    w = _registered_atom_word!(gd.atoms, gd.atom_symbols, an)    # PL_new_atom: the reference is taken at the lookup, never given back
    f = _prolog_flag_table_get(tab, w)
    if f !== nothing
        @assert (f.flags & FT_MASK) == (flags & FT_MASK) "setPrologFlag($name): the type differs"
        (flags & FF_KEEP) != 0 && return (nothing, false)
        return (f, false)
    end
    f = prolog_flag{T}(flags, mk_sym(T, Symbol("false")))
    _add_prolog_flag!(tab, w, an, f)
    return (f, true)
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
    f, first_def = _prolog_flag_slot!(gd, name, flags)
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
    return nothing
end

"Define the integer flag `name` (`FT_INTEGER` or `FT_INT64`) with value `val` (pl-prologflag.c `setPrologFlag`)."
function setPrologFlag(
    gd::PL_global_data{T}, name::AbstractString, flags::UInt32, val::Integer
)::Nothing where {T}
    type = flags & FT_MASK
    (type == FT_INTEGER || type == FT_INT64) ||
        error("setPrologFlag($name): not an integer type")
    flags = (flags & ~FT_MASK) | FT_INTEGER             # FT_INT64 is stored as FT_INTEGER
    f, _ = _prolog_flag_slot!(gd, name, flags)
    f === nothing && return nothing
    f.i = Int64(val)
    return nothing
end

"Define the float flag `name` with value `val` (pl-prologflag.c `setPrologFlag`, `FT_FLOAT`)."
function setPrologFlag(
    gd::PL_global_data{T}, name::AbstractString, flags::UInt32, val::AbstractFloat
)::Nothing where {T}
    (flags & FT_MASK) == FT_FLOAT || error("setPrologFlag($name): not a float type")
    f, _ = _prolog_flag_slot!(gd, name, flags)
    f === nothing && return nothing
    f.f = Float64(val)
    return nothing
end

"Define the atom flag `name` with the atom of the text `val` (pl-prologflag.c `setPrologFlag`, `FT_ATOM`)."
function setPrologFlag(
    gd::PL_global_data{T}, name::AbstractString, flags::UInt32, val::AbstractString
)::Nothing where {T}
    (flags & FT_MASK) == FT_ATOM || error("setPrologFlag($name): not an atom type")
    f, _ = _prolog_flag_slot!(gd, name, flags)
    f === nothing && return nothing
    a = mk_sym(T, _sym_of_text(String(val)))
    _registered_atom_word!(gd.atoms, gd.atom_symbols, a)    # textToAtom: the flag keeps the reference
    f.a = a
    return nothing
end

"Define the term flag `name` with a record of the term `t` references (pl-prologflag.c `setPrologFlag`, `FT_TERM`)."
function setPrologFlag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::AbstractString, flags::UInt32,
    t::term_t
)::Nothing where {T}
    (flags & FT_MASK) == FT_TERM || error("setPrologFlag($name): not a term type")
    f, _ = _prolog_flag_slot!(gd, name, flags)
    f === nothing && return nothing
    f.t = PL_record(ld, t)
    return nothing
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
    :ci_min_speedup, :ci_max_var_fraction, :ci_min_speedup_ratio, :ci_max_lookahead,
    :ci_min_clauses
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
# DIVERGES: the key is compared with the atom of each name of `CI_FLAG_NAMES`, where upstream interns each name on first use.
"Whether the atom `key` names a clause-indexing flag (pl-index.c `ci_is_flag`)."
function ci_is_flag(::Type{T}, key::T)::Bool where {T}
    for f in CI_FLAG_NAMES                              # a loop: `in` on the tuple allocates one tuple a step
        _atom_is(T, key, f) && return true
    end
    return false
end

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
# DIVERGES: the database and the module (an index into its table) are arguments; the key is compared with the
# atom of each name (its key), where upstream compares atom handles. The per-module flags are the module record's (see the file
# header for `var_tag`, which reads the table); `debug` and `debugger_show_context` answer
# the local data's debugger status (`debugstatus.debugging`, `.showContext`, pl-prologflag.c:2113-2116; since R2 F1c), `break_level` fails outside a toplevel (`currentBreakLevel() < 0`, since R2 TOP1b the local data's), `access_level` is
# the local data's (`user` by default); `stack_limit` is the local stack's limit in bytes (the kernel counts words). A `FF_SHARED`
# flag is answered by `unify_shared_prolog_flag`, which calls this function on a copy of the flag.
"Unify `val` with the value of the flag `f`, named `key`, as module `m` sees it (pl-prologflag.c)."
function unify_prolog_flag_value(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::Int, key::T, f::prolog_flag{T},
    val::term_t
)::Bool where {T}
    mdl = gd.modules[m]
    if _atom_is(T, key, :character_escapes)
        return PL_unify_bool(ld, val, (mdl.flags & M_CHARESCAPE) != 0)
    elseif _atom_is(T, key, :var_prefix)
        # m->var_prefix ? codeToAtom(m->var_prefix) : ATOM_false
        v = mdl.var_prefix != 0 ? Symbol(Char(mdl.var_prefix)) : Symbol("false")   # (`:false` is the Bool)
        return PL_unify_atom(ld, val, mk_sym(T, v))
    elseif _atom_is(T, key, :double_quotes)
        if (mdl.flags & DBLQ_CHARS) != 0
            v = :chars
        elseif (mdl.flags & DBLQ_ATOM) != 0
            v = :atom
        elseif (mdl.flags & DBLQ_STRING) != 0
            v = :string
        else
            v = :codes
        end
        return PL_unify_atom(ld, val, mk_sym(T, v))
    elseif _atom_is(T, key, :back_quotes)
        if (mdl.flags & BQ_STRING) != 0
            v = :string
        elseif (mdl.flags & BQ_CODES) != 0
            v = :codes
        elseif (mdl.flags & BQ_CHARS) != 0
            v = :chars
        else
            v = :symbol_char
        end
        return PL_unify_atom(ld, val, mk_sym(T, v))
    elseif _atom_is(T, key, :rational_syntax)
        v = (mdl.flags & RAT_MASK) == RAT_NATURAL ? :natural : :compatibility
        return PL_unify_atom(ld, val, mk_sym(T, v))
    elseif _atom_is(T, key, :var_tag)
        return PL_unify_atom(ld, val, getVarTagFlag(T, mdl.flags))
    elseif _atom_is(T, key, :unknown)
        u = getUnknownModule(gd, mdl)
        u == UNKNOWN_ERROR && return PL_unify_atom(ld, val, mk_sym(T, :error))
        u == UNKNOWN_WARNING && return PL_unify_atom(ld, val, mk_sym(T, :warning))
        u == UNKNOWN_FAIL && return PL_unify_atom(ld, val, mk_sym(T, :fail))
        return false
    elseif _atom_is(T, key, :system_thread_id)           # pl-prologflag.c:2110-2111 `system_thread_id(NULL)`
        return PL_unify_integer(ld, val, system_thread_id(ld))
    elseif _atom_is(T, key, :debug)
        return PL_unify_bool_ex(ld, val, ld.debugstatus_debugging)
    elseif _atom_is(T, key, :debugger_show_context)
        return PL_unify_bool_ex(ld, val, ld.debugstatus_showContext)
    elseif _atom_is(T, key, :break_level)
        bl = currentBreakLevel(ld)
        return bl >= 0 && PL_unify_integer(ld, val, bl)
    elseif _atom_is(T, key, :access_level)
        # PL_unify_atom(val, accessLevel()): `system` in system mode, else `user` (pl-prologflag.c:2011; R2 LB2)
        return PL_unify_atom(ld, val, mk_sym(T, SYSTEM_MODE(ld) ? :system : :user))
    elseif _atom_is(T, key, :stack_limit)
        return PL_unify_int64(ld, val, _stack_limit_bytes(ld))
    elseif tbl_is_restraint_flag(T, key)                   # pl-prologflag.c:2127
        return tbl_get_restraint_flag(ld, val, key)
    elseif is_arith_flag(T, key)
        return get_arith_flag(ld, val, key)
    elseif ci_is_flag(T, key)
        return ci_get_flag(gd, ld, val, key)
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
# nothing else (upstream's `prolog_flag copy = {0}`: no index, so a Boolean answers from `a`). The copied atom is held
# by `PL_register_atom` until `PL_unregister_atom` after the unification; the record is `PL_duplicate_record`'s, given back by
# `PL_erase` under the lock, as upstream's.
"Unify `value`, and `access` and `type` if given, with the flag `k`, a `FF_SHARED` one, from a copy of its value taken under the lock of the shared values (pl-prologflag.c)."
function unify_shared_prolog_flag(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::Int, k::T, f::prolog_flag{T},
    value::term_t, access::term_t, type::term_t
)::Bool where {T}
    lock_shared_value(gd, f)
    cflags = f.flags & FT_MASK
    copy = prolog_flag{T}(cflags, UInt32(0), f.a, f.i, f.f, f.t, nothing, nothing)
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
    _prolog_flag_value(gd, name, type, _flag_ld(gd))
PL_current_prolog_flag(
    gd::PL_global_data{T}, name::T, type::Symbol, ld::Union{Nothing, PL_local_data{T}}
) where {T} = _prolog_flag_value(gd, name, type, ld)

# ORIGINAL (S13JETPKG): the body of the two methods above under a name of its own: called with an engine whose type is not known, the
# four arguments could also mean the method with a term reference.
"The value of the flag `name` as the engine `ld` sees it, if it has the type `type`, else `nothing`."
function _prolog_flag_value(
    gd::PL_global_data{T}, name::T, type::Symbol, ld::Union{Nothing, PL_local_data{T}}
) where {T}
    f = lookupFlag(gd, _uncounted_atom_word!(gd.atoms, gd.atom_symbols, name), ld)
    f === nothing && return nothing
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
    gd::PL_global_data{T}, name::T, ld::Union{Nothing, PL_local_data{T}}=_flag_ld(gd)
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

# PORT: pl-prologflag.c set_oneof
# DIVERGES: the local data `ld` is an argument that binds the term type `T`
# (with `f` and `of` both `nothing`, `T` is otherwise unbound: UndefVarError).
"Make `of` the `oneof` of the flag `f` on creation (`FF_ISCREATE`), dropping the reference to its old one (pl-prologflag.c)."
function set_oneof(
    ld::PL_local_data{T}, f::Union{Nothing, prolog_flag{T}, PseudoFlag},
    of::Union{Nothing, oneof_t{T}}, flags::UInt32
)::Nothing where {T}
    if f isa prolog_flag{T} && of !== nothing && (flags & FF_ISCREATE) != 0 &&
        f.oneof !== of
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

    f2 = prolog_flag{T}(flags, f.index, f.a, f.i, f.f, f.t, of, f.pushed)   # f2 = *f; f2.oneof, f2.flags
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

# PORT: pl-prologflag.c set_flag_value
# DIVERGES: the database and the local data are arguments, the module is its record, and the key an atom. `Sinput` is
# `Sinput(ld)`, `ttytab` and `ttymodified` are the record `gd.os_tty`, `LD->fli.string_buffers` is `ld.fli.string_buffers`.
# Since R2 F1c `debug` and `debugger_show_context` are accepted: `debug` calls `debugmode` and `tracemode` (src/pl-trace.jl) and
# `rval` is their answer, as upstream's (pl-prologflag.c:1317-1326); the value goes to the table as upstream does, the mask bit only if `rval`.
# `threads` calls `enableThreads` (upstream's `O_PLMT` branch); on its permission error the value is not changed.
# `string_stack_tripwire` is no flag of swipl's
# boot (swipl 10.1.19 creates it on the first `set_prolog_flag`); its branch is reached when it is set a second time.
# `setVarPrefix` answers the atom the flag then holds (`true` is `_`) in place of writing it through `a`. The mask
# bit is the LOCAL data's (`setPrologFlagMask`). `on_error` and `on_warning` are checked and stored (their action
# belongs to the toplevel). `win_file_access_check` is `O_XOS`'s: the Windows build's.
"Set the flag `f`, named `k`, as module `m` sees it, to the value of the term `value`, with the side effects of upstream's flags (pl-prologflag.c)."
function set_flag_value(
    gd::PL_global_data{T}, ld::PL_local_data{T}, f::prolog_flag{T}, m::module_t{T}, k::T,
    value::term_t
)::Bool where {T}
    name = _atom_name(k)
    type = f.flags & FT_MASK
    rval = true

    if type == FT_BOOL
        val = PL_get_stdbool_ex(ld, value)
        val === nothing && return false

        # deal with side-effects
        if name == "threads"                        # `#ifdef O_PLMT` (pl-prologflag.c, ATOM_threads)
            if val != gd.thread_enabled
                enableThreads(ld, val) || return false      # do not change value
            end
        elseif name == "character_escapes"
            if val
                m.flags |= M_CHARESCAPE
            else
                m.flags &= ~M_CHARESCAPE
            end
        elseif name == "debug"
            if val
                rval = debugmode(ld, true, nothing, DBG_ALL)
            else
                rval =
                    tracemode(ld, false, nothing) &&
                    debugmode(ld, false, nothing, UInt32(0))
            end
        elseif name == "debugger_show_context"
            ld.debugstatus_showContext = val
        elseif name == "tty_control"
            if val != (sym_key(f.a) == sym_key(mk_sym(T, Symbol("true"))))
                tty = gd.os_tty                                 # pl-file.c: ttytab, ttymodified
                sin = Sinput(ld)::IOSTREAM
                if !val && tty.modified
                    PopTty(gd, ld, sin, tty.tab, false)
                elseif val
                    setPrologFlagMask!(ld, PLFLAG_TTY_CONTROL)
                    PushTty(gd, ld, sin, tty.tab, TTY_SAVE)
                end
            end
        elseif name == "debug_on_interrupt"
            rval = enable_debug_on_interrupt(ld, val)
        elseif name == "protect_static_code"
            if val != (sym_key(f.a) == sym_key(mk_sym(T, Symbol("true")))) && val == false
                ex = PL_new_term_ref(ld)
                PL_put_atom(ld, ex, mk_sym(T, :protect_static_code))
                return PL_error(
                    ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :set), mk_sym(T, :prolog_flag),
                    ex
                )
            end
        end
        # set the flag value
        if f.index != 0 && rval
            if val
                setPrologFlagMask!(ld, f.index)
            else
                clearPrologFlagMask!(ld, f.index)
            end
        end
        lock_shared_value(gd, f)
        f.a = mk_sym(T, val ? Symbol("true") : Symbol("false"))
        unlock_shared_value(gd, f)
    elseif type == FT_ATOM
        a = PL_get_atom_ex(ld, value)
        a === nothing && return false

        check_oneof_flag(ld, f.oneof, a, true) || return false

        if name == "double_quotes"
            nf = setDoubleQuotes(ld, a, m.flags)
            nf === nothing && return false
            m.flags = nf
        elseif name == "back_quotes"
            nf = setBackQuotes(ld, a, m.flags)
            nf === nothing && return false
            m.flags = nf
        elseif name == "rational_syntax"
            nf = setRationalSyntax(ld, a, m.flags)
            nf === nothing && return false
            m.flags = nf
        elseif name == "var_tag"
            nf = setVarTagFlag(ld, a, m.flags)
            nf === nothing && return false
            m.flags = nf
        elseif name == "var_prefix"
            na = setVarPrefix(ld, value, m)
            na === nothing && return false
            a = na
        elseif name == "unknown"
            setUnknown(gd, ld, value, a, m) || return false
        elseif name == "unknown_option"
            setUnknownOption(ld, value, a) || return false
        elseif name == "on_error" || name == "on_warning"
            checkOnError(ld, value, a, k) || return false
        elseif name == "write_attributes"
            setWriteAttributes(ld, a) || return false
        elseif name == "occurs_check"
            setOccursCheck(ld, a) || return false
        elseif name == "incomparable"
            setIncomparable(ld, a) || return false
        elseif name == "gc_code"
            setGCCode(ld, a) || return false
        elseif name == "access_level"
            setAccessLevelFromAtom(ld, a) || return false
        elseif name == "encoding"
            setEncoding(ld, a) || return false
        elseif name == "unicode_atoms"
            setUnicodeAtoms(ld, a) || return false
        elseif name == "stream_type_check"
            setStreamTypeCheck(ld, a) || return false
        elseif name == "file_name_case_handling"
            setFileNameCaseHandling(ld, a) || return false
        elseif name == "autoload"
            setAutoload(ld, a) || return false
        elseif name == "table_monotonic"
            setMonotonicMode(ld, a) || return false
        elseif name == "win_file_access_check"          # `#if O_XOS`: elsewhere a flag of that name is a plain one
            @static if Sys.iswindows()
                set_win_file_access_check(ld, XOS, value) || return false
            end
        elseif name == "theme"
            return setTheme(gd, ld, f, a)                   # stores the value itself (pl-prologflag.c)
        end

        lock_shared_value(gd, f)
        set_flag_atom(ld, f, a)                             # upstream's inline `if ( f->value.a != a )`
        unlock_shared_value(gd, f)
    elseif type == FT_INTEGER
        i = PL_get_int64_ex(ld, value)
        i === nothing && return false

        if name == "agc_margin"
            # DIVERGES: `i > SIZE_MAX` cannot happen for an `Int64`. The margin is stored (`GD->atoms.margin`) and
            # read back by `AGC_wanted`/`considerAGC` (pl-atom.jl), which raises the request at the next atom dropped.
            if i < 0
                int_range_error(ld, value, mk_sym(T, :size_t), true)    # SYNC: 10.1.21
                return false
            end
            gd.atoms.margin = Int(i)
        elseif name == "table_space"
            # DIVERGES: `i > SIZE_MAX` cannot happen for an `Int64`.
            if i < 0
                int_range_error(ld, value, mk_sym(T, :size_t), true)    # SYNC: 10.1.21
                return false
            end
            if ld.tabling.node_pool === nothing
                ld.tabling.node_pool = new_alloc_pool("private_table_space", Int(i))
            else
                ld.tabling.node_pool.limit = Int(i)
            end
        elseif name == "shared_table_space"         # `#ifdef O_PLMT` (pl-prologflag.c:1454-1463)
            if i < 0
                int_range_error(ld, value, mk_sym(T, :size_t), true)    # SYNC: 10.1.21
                return false
            end
            # L_PLFLAG is held here, so the shared-table mutex is not taken: its holder may run a hook that sets a flag.
            pool = @atomic gd.tabling_node_pool
            if pool === nothing
                pool = new_alloc_pool("shared_table_space", Int(i), ReentrantLock())
                @atomicreplace gd.tabling_node_pool nothing => pool     # COMPARE_AND_SWAP_PTR; the loser's is the collector's
            else
                pool.limit = Int(i)
            end
        elseif name == "table_compile_threshold"
            if i < 0
                int_range_error(ld, value, mk_sym(T, :size_t), true)    # SYNC: 10.1.21
                return false
            end
            ld.table_flags_compile_threshold = Int(i)
        elseif name == "table_drop_intermediate"
            if i < 0
                int_range_error(ld, value, mk_sym(T, :size_t), true)    # SYNC: 10.1.21
                return false
            end
            ld.table_flags_drop_intermediate = Int(i)
        elseif name == "stack_limit"
            if i < 0
                int_range_error(ld, value, mk_sym(T, :size_t), true)    # SYNC: 10.1.21
                return false
            end
            set_stack_limit!(ld, Int(i)) || return false
        elseif name == "string_stack_tripwire"
            if i < 0 || i > typemax(UInt32)
                int_range_error(ld, value, mk_sym(T, :uint), true)      # SYNC: 10.1.21
                return false
            end
            ld.fli.string_buffers.tripwire = Int(i)         # LD->fli.string_buffers.tripwire
        elseif name == "heartbeat"
            if i < 0
                PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), value)
                return false
            end
            # DIVERGES: `(i+15)/16` written so that it cannot wrap at the largest `Int64`, where upstream's `int64_t` sum would.
            ld.yield_frequency = div(i, 16) + (rem(i, 16) != 0)  # LD->yield.frequency = (i+15)/16
        end

        lock_shared_value(gd, f)
        f.i = i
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
        error("set_flag_value: the flag $name has the type $type")
    end

    return rval
end

# ── set_prolog_flag/2 and create_prolog_flag/3 (pl-prologflag.c), R2 F1b ─────────────────────────
# PORT: pl-tabling.c tbl_is_restraint_flag
"Whether the atom `k` names a tabling restraint flag (pl-tabling.c)."
function tbl_is_restraint_flag(::Type{T}, k::T)::Bool where {T}
    return _atom_is(T, k, :max_table_subgoal_size) ||
           _atom_is(T, k, :max_table_answer_size) ||
           _atom_is(T, k, :max_answers_for_subgoal) ||
           _atom_is(T, k, :max_table_subgoal_size_action) ||
           _atom_is(T, k, :max_table_answer_size_action) ||
           _atom_is(T, k, :max_answers_for_subgoal_action) ||
           _atom_is(T, k, :max_incomplete_subgoals) ||
           _atom_is(T, k, :max_incomplete_subgoals_action) ||
           _atom_is(T, k, :max_scc_subgoals) ||
           _atom_is(T, k, :max_scc_subgoals_action)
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

    return _add_prolog_flag!(tab, _atom_word!(ld, k), k, f) # addNewHTableWP(LD->prolog_flag.table, k, f)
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

        rc = keep_flag(gd, ld, k, f, flags, of, value)
        rc == 1 && return f
        rc == -1 && return nothing

        tbl_is_restraint_flag(T, k) &&
            return tbl_set_restraint_flag(ld, value, k) ? PSEUDO_FLAG : nothing   # pl-prologflag.c:1628
        is_arith_flag(T, k) && return set_arith_flag(ld, value, k) ? PSEUDO_FLAG : nothing
        ci_is_flag(T, k) && return ci_set_flag(gd, ld, value, k) ? PSEUDO_FLAG : nothing

        if (flags & FF_ISCREATE) != 0 && (flags & FF_SHARED) != 0 && f.index == 0
            f.flags |= FF_SHARED
        end
        if gd.statistics_threads_created > 1 && (flags & FF_GLOBAL) == 0 &&
            (f.flags & FF_SHARED) == 0                  # localised Prolog flag
            f = copy_prolog_flag(ld, f)
            register_local_flag(ld, k, f)
            PL_register_atom(ld, k)                     # the partner is freeSymbolPrologFlagTable
        end
    elseif check_create_flag(gd, ld, k, flags)          # define new Prolog flag
        PL_register_atom(ld, k)                             # the table's key; the partner is pop_prolog_flag
        f = new_prolog_flag(ld, value, flags)
        f === nothing && return nothing

        if (flags & FF_LOCAL) != 0
            register_local_flag(ld, k, f)
        else
            _add_prolog_flag!(gd.prolog_flag, w, k, f)  # addNewHTableWP(GD->prolog_flag.table, k, f)
        end

        return f
    else
        return nothing
    end

    return set_flag_value(gd, ld, f, m, k, value) ? f : nothing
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
    copy = prolog_flag{T}(f.flags, f.index, f.a, f.i, f.f, f.t, f.oneof, nothing)   # *copy = *f; copy->pushed = NULL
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
# The words of the names come from the engine that makes the copy, `by` (upstream's `LD`): `ld` may run in another thread, and an
# engine's cache of atom words has no lock (S13POOLLINT).
"The table a new thread gets: a copy of the thread `ld`'s own flag table, each flag by `copySymbolPrologFlagTable`; `nothing` if it has none."
function copyPrologFlagTable(
    gd::PL_global_data{T}, ld::PL_local_data{T}, by::PL_local_data{T}=ld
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
                new, _atom_word!(by, k), k, copySymbolPrologFlagTable(by, k, f)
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
"The SWI-Prolog version the port follows, as the flag `version` has it: 11.1.0 is 110100 (pl-version.h `PLVERSION`)."
const PLVERSION = 110100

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
    fid = PL_open_foreign_frame(ld)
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
# DIVERGES: git chooses how many digits of the commit it prints, by the number of objects in the clone; the kernel's has eight.
"The `version_git` flag: `git describe --match \"V*\"` of the pin af9e2e7ed0be with the `V` cut (cmake/GitVersion.cmake)."
const GIT_VERSION = "11.1.0-10-gaf9e2e7e"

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
        joinpath(_package_dir(), "lib", "libswipl." * SO_EXT)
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
    setPrologFlag(gd, "optimise", FT_BOOL, gd.cmdline.optimise, PLFLAG_OPTIMISE)   # pl-prologflag.c:2592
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
    setPrologFlag(gd, "agc_margin", FT_INTEGER, gd.atoms.margin)   # pl-prologflag.c:2612 `(intptr_t)GD->atoms.margin` (INIT2; `do_init_atoms!` ran first: 10000)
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
    PL_extension("push_prolog_flag", 2, pl_push_prolog_flag2_va, PL_FA_VARARGS),
    PL_extension("pop_prolog_flag", 1, pl_pop_prolog_flag1_va, PL_FA_VARARGS)
)
