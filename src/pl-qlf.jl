# UPSTREAM: swipl-devel src/pl-qlf.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/SWI-Prolog.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-vmi.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-fli.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# THE BOOT COMPILATION (R2 LB3; design evidence/r2/design/loader_boot.md LD2, LD3): pl-qlf.c's restricted
# compilation toplevel for `-b` — `compileFile` reads a file clause by clause, runs its directives in `user`
# (`directiveClause` qualifies each with the source module), honours `:- if/else/endif` to a depth of
# `MAX_IFDEF_NEST` (`update_conditional_compilation`), runs a `'$:-'` term without recording it, and asserts
# every other term; `compileFileList` runs it over the boot files in system mode with `autoload` off.
# THE BOOT OF THE TEMPLATE WRITES NO STATE FILE (LD2): `boot_from_source!` gives `compileFileList` no stream, so `LD->qlf.write_state`
# (`ld.qlf_write_state`, a `wic_state` or `nothing`; typed since QLFB11) is NULL while it compiles, the write steps (`qlfStartFile`,
# `qlfEndPart`, `addDirectiveWic`, `saveWicClause`, `writeWicHeader`, `writeWicTrailer`) write nothing, and the write-side predicates
# take their NULL branch — upstream's whole behaviour when no state is open. With a stream `compileFileList` writes the state file as
# upstream's does; `'\$qlf_open'/1` and `'\$open_wic'/2` open a state too (QLFB11). A message the C loop prints with `Sdprintf` goes to the error
# stream and is kept on the local data's `messages` (`_qlf_Sdprintf!`), as printMessage's fallback branches are (src/pl-error.jl).
# 0bf03c7fb: upstream's `qlfSaveXR` writes an integer XR as `qlfPutInt64(valInt(xr))` after `isTaggedInt(xr)`
# (pl-qlf.c af9e2e7e:2545-2547), so a pointer integer is saved as its plain value; `saveXR` below does the same (`isTaggedIntW`, `valInt`).
# A `.qlf` file holds no pointer as data. No cell is held by a thread or moved by GC here.

# ── conditional compilation (pl-qlf.c:4582-4689) ───────────────────────────────────────────────────

# PORT: pl-qlf.c directiveClause
# (swipl-devel cbf4e189, src/pl-qlf.c:4582-4608)
# DIVERGES: the functor's name is compared as a symbol (`streq(stringAtom(name), functor)`); the module is
# the source module's atom (`LD->modules.source->name`).
"""
If the term `clause` is `functor(D)` (`":-"` or `"\$:-"`), put the directive `D` into `directive`, qualified with
the source module unless it is `M:G` already, and return true (pl-qlf.c).
"""
function directiveClause(
    gd::PL_global_data{T}, ld::PL_local_data{T}, directive::term_t, clause::term_t,
    functor::Symbol
)::Bool where {T}
    d0 = PL_new_term_ref(ld)

    na = PL_get_name_arity(ld, clause)
    (na === nothing || na[2] != 1 || sym_key(na[1]) != sym_key(mk_sym(T, functor))) &&
        return false

    _PL_get_arg(ld, 1, clause, d0)
    if PL_is_functor(ld, d0, mk_sym(T, :(:)), 2)    # PL_get_functor(d0, &f) && f == FUNCTOR_colon2
        PL_put_term(ld, directive, d0)
    else
        m = PL_new_term_ref(ld)
        m == 0 && return false
        PL_put_atom(ld, m, gd.modules[ld.modules_source].atom)   # LD->modules.source->name
        return PL_cons_functor(ld, directive, FUNCTOR_colon2, m, d0)
    end

    return true
end

# PORT: pl-qlf.c iftrue
# (swipl-devel cbf4e189, src/pl-qlf.c:4611-4615)
"The state of one `:- if` level (pl-qlf.c `iftrue`): its part is compiled (`IF_TRUE`), not yet (`IF_FALSE`), or never (`IF_ELSE_FALSE`)."
@enum iftrue::Int8 begin
    IF_FALSE
    IF_TRUE
    IF_ELSE_FALSE
end

# PORT: pl-qlf.c MAX_IFDEF_NEST
# (swipl-devel cbf4e189, src/pl-qlf.c:4617)
"The levels of `:- if` the boot compilation keeps, the file's own level 0 included (pl-qlf.c)."
const MAX_IFDEF_NEST = 3

# PORT: pl-qlf.c condc
# (swipl-devel cbf4e189, src/pl-qlf.c:4619-4622)
# DIVERGES: `ctrue` is a vector of `MAX_IFDEF_NEST` entries indexed `depth + 1` (upstream: a C array from 0).
"The conditional-compilation state of one file (pl-qlf.c `condc`): the current depth and each level's state."
mutable struct condc
    depth::Int
    const ctrue::Vector{iftrue}
end
"`condc cond = {.depth = 0, .ctrue[0] = IF_TRUE}` (pl-qlf.c compileFile)."
condc() = condc(0, iftrue[IF_TRUE, IF_FALSE, IF_FALSE])

# PORT: pl-qlf.c cond_true
# (swipl-devel cbf4e189, src/pl-qlf.c:4624-4627)
"True when terms at the current `:- if` level are compiled (pl-qlf.c)."
cond_true(cond::condc)::Bool = cond.ctrue[cond.depth + 1] == IF_TRUE

# PORT: pl-qlf.c update_conditional_compilation
# (swipl-devel cbf4e189, src/pl-qlf.c:4632-4689)
# DIVERGES: where the halt seam returned from `fatalError`, `ProcessEnded` leaves the caller; upstream never returns.
"""
If the qualified directive `term` is `M:if(G)`, `M:else` or `M:endif`, update `cond` and return true; `if(G)`'s goal
runs in `user` when the current level is compiled (pl-qlf.c). There is no `elif`.
"""
function update_conditional_compilation(
    gd::PL_global_data{T}, ld::PL_local_data{T}, term::term_t, cond::condc
)::Bool where {T}
    PL_is_functor(ld, term, mk_sym(T, :(:)), 2) || return false   # FUNCTOR_colon2

    g = PL_new_term_ref(ld)
    _PL_get_arg(ld, 2, term, g)
    rc = false
    ctrue = cond_true(cond)

    if PL_is_functor(ld, g, mk_sym(T, :if), 1)      # FUNCTOR_if1
        if cond.depth + 1 >= MAX_IFDEF_NEST
            fatalError_noreturn(ld, "To deeply nested :- if")
        end

        if ctrue
            arg = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, g, arg)
            if callProlog(gd, ld, MODULE_user(gd).index, arg, PL_Q_NODEBUG)
                new = IF_TRUE
            else
                new = IF_FALSE
            end
        else
            new = IF_ELSE_FALSE
        end

        cond.depth += 1
        cond.ctrue[cond.depth + 1] = new            # cond->ctrue[++cond->depth] = new
        rc = true
    else
        a = PL_get_atom(ld, g)
        if a !== nothing
            if sym_key(a) == sym_key(mk_sym(T, :else))          # a == ATOM_else
                cur = cond.ctrue[cond.depth + 1]
                if cur == IF_TRUE
                    new = IF_FALSE
                elseif cur == IF_FALSE
                    new = IF_TRUE
                else
                    new = IF_ELSE_FALSE
                end
                cond.ctrue[cond.depth + 1] = new
                rc = true
            elseif sym_key(a) == sym_key(mk_sym(T, :endif))     # a == ATOM_endif
                if cond.depth == 0
                    fatalError_noreturn(ld, "Too many :- endif\n")
                end
                cond.depth -= 1
                rc = true
            end
        end
    end

    PL_reset_term_refs(ld, g)

    return rc
end

# ── the state file's write steps, with no state (LD2) ───────────────────────────────────────────────

# ORIGINAL (LB3; written to the stream since S13DIVQLF4, audit D-1665): upstream's `Sdprintf(fmt, …)` with the text formatted by the caller. The
# text goes to `Serror(ld)`, the process's stream, which is flushed, and is ALSO kept on the local data's `messages` (the atom of the text, severity `:error`), so
# a boot message can be read afterwards (the design's H1). `%Us`: a Julia string is UTF-8. Without standard streams it is only kept.
"Write the diagnostic `text` to the error stream and keep it on `ld.messages` (upstream: `Sdprintf`)."
function _qlf_Sdprintf!(ld::PL_local_data{T}, text::String)::Nothing where {T}
    push!(ld.messages, (:error, mk_sym(T, _sym_of_text(text))))
    s = Serror(ld)
    s === nothing || Sdprintf(s, "%Us", text)
    return nothing
end

# ORIGINAL (LB4 b2; written to the stream since S13DIVQLF4, audit D-1665): upstream's `PL_write_term(Serror, t, 1200, 0)` after a diagnostic
# text (printMessage). The term is also kept on `messages` (`_qlf_keep_term!`), after the text it follows.
"Write the term `t` references to the error stream and keep it on `ld.messages` (upstream: `PL_write_term(Serror, t, 1200, 0)`)."
function _qlf_pl_write!(ld::PL_local_data{T}, t::term_t)::Bool where {T}
    _qlf_keep_term!(ld, t)
    s, gd = Serror(ld), ld.GD
    (s === nothing || gd === nothing) && return true
    return PL_write_term(gd, ld, s, t, 1200, 0)
end

# ORIGINAL: upstream's `PL_backtrace(depth, flags)` after a diagnostic text (printMessage, put_environment): the frames go to `user_error`,
# not to `Serror` (pl-trace.c `PL_backtrace`), and their text is kept on `messages` after the text it follows.
"Write the backtrace to `user_error` and keep its text on `ld.messages` (upstream: `PL_backtrace(depth, flags)`)."
function _qlf_backtrace!(ld::PL_local_data{T}, depth::Int, flags::Int)::Nothing where {T}
    bt = PL_backtrace_string(ld, depth, flags)
    bt === nothing && return nothing
    push!(ld.messages, (:error, mk_sym(T, _sym_of_text(bt))))
    s = Suser_error(ld)
    s === nothing || PutString(bt, s)
    return nothing
end

# ORIGINAL (LB4 b2): the term of a diagnostic, EXPORTED off the cells once (`export_cells`), kept with severity `:error`.
"Keep the term `t` references on `ld.messages`."
function _qlf_keep_term!(ld::PL_local_data{T}, t::term_t)::Nothing where {T}
    push!(ld.messages, (:error, export_cells(ld, cell_export{T}(), -(t + 1))))
    return nothing
end

# PORT: pl-qlf.c qlfStartFile
# (swipl-devel cbf4e189, src/pl-qlf.c:4069-4078)
# DIVERGES: the method for a boot that writes no state file (LD2: `state` is `nothing`, the template's `boot_from_source!`):
# `closePredicateWic`, `Sputc('Q', fd)` and `qlfSaveSource` write nothing. The method with a `wic_state` below is upstream's.
"Start the part of the state file for the source file `f` (pl-qlf.c); with no state, nothing to write."
qlfStartFile(state::Nothing, f::SourceFile)::Bool = true

# PORT: pl-qlf.c qlfEndPart
# (swipl-devel cbf4e189, src/pl-qlf.c:4081-4089)
# DIVERGES: as `qlfStartFile` (`closePredicateWic`, `Sputc('X', fd)`).
"End the current part of the state file (pl-qlf.c); with no state, nothing to write."
qlfEndPart(state::Nothing)::Bool = true

# PORT: pl-qlf.c addDirectiveWic
# (swipl-devel cbf4e189, src/pl-qlf.c:3240-3250)
# DIVERGES: as `qlfStartFile` (`closePredicateWic`, `Sputc('D', fd)`, the line, `saveQlfTerm`); `ld` is the argument of
# the method with a state (`GET_LD`), so that `compileFile` makes one call for both.
"Record the directive `term` in the state file (pl-qlf.c); with no state, nothing to write."
addDirectiveWic(ld::PL_local_data, state::Nothing, term::term_t)::Bool = true

# PORT: pl-qlf.c addClauseWic
# (swipl-devel cbf4e189, src/pl-qlf.c:3220-3238)
# DIVERGES: the method for no state file, as `qlfStartFile`: the clause is asserted as upstream's, `openPredicateWic` and
# `saveWicClause` write nothing.
"Assert the clause `term` read from `file` at the end of its predicate, as loading the file does (pl-qlf.c)."
function addClauseWic(
    gd::PL_global_data{T}, ld::PL_local_data{T}, state::Nothing, term::term_t, file::T
)::Bool where {T}
    loc = sourceloc{T}(file, ld.read_source.position.lineno)   # loc.file = file; loc.line = source_line_no

    clause = assert_term!(gd, ld, term, 0, CL_END, file, loc, 0, 0)
    if clause !== nothing
        # openPredicateWic(state, clause->predicate, ATOM_development); saveWicClause(state, clause): no state
        return true
    end

    _qlf_Sdprintf!(ld, "Failed to compile: ")
    _qlf_keep_term!(ld, term)
    pl_write(ld, term)                              # to the current output, as upstream
    _qlf_Sdprintf!(ld, "\n")
    return false
end

# ── the boot loop (pl-qlf.c:4691-4820) ─────────────────────────────────────────────────────────────

# ORIGINAL (LB3): `source_file_name` (an atom, NULL_ATOM while no file is read) as the text `%s` prints.
function _qlf_source_file_text(ld::PL_local_data{T}) where {T}
    f = ld.read_source.file                         # read once: the field is mutable
    return f === nothing ? "" : _message_text(f)
end

# PORT: pl-qlf.c compileFile
# (swipl-devel cbf4e189, src/pl-qlf.c:4691-4780)
# DIVERGES: `GET_LD` is the argument `ld`; `state` is `nothing` for a boot that writes no state file (LD2), whose write steps are the
# `Nothing` methods; `Sdprintf` is `_qlf_Sdprintf!`. As upstream: a syntax error's `continue` and the end of file's `break` leave that
# iteration's foreign frame open (:4738, :4741), `endConsult` is not called, and the source file's reference
# from `lookupSourceFile` is kept.
"""
Compile the file `file` the way the boot compilation does (pl-qlf.c): read it clause by clause from its own
input context; run each directive `:- D` in `user`, qualified with the source module, unless it is a
conditional-compilation one or in a part not compiled; run `'\$:-'(D)` without recording it; assert every other
term. A directive that fails is reported as `File:Line: directive failed` and the loop continues. With a `state` the
file, its directives and its clauses are also written to that state file.
"""
function compileFile(
    gd::PL_global_data{T}, ld::PL_local_data{T}, state::Union{Nothing, wic_state{T}},
    file::String
)::Bool where {T}
    f = PL_new_term_ref(ld)
    cond = condc()                                  # {.depth = 0, .ctrue[0] = IF_TRUE}

    path = AbsoluteFile(ld, file)                   # AbsoluteFile(file, tmp, sizeof(tmp))
    path === nothing && return false

    if !PL_unify_chars(ld, f, PL_ATOM | Int(REP_MB), -1, codeunits(path))
        fatalError_noreturn(ld, "Could not unify path")
    end
    nf = PL_get_atom(ld, f)::T
    if !pl_see(ld, f)
        _qlf_Sdprintf!(ld, "Failed to open $path\n")
        return false
    end
    sf = lookupSourceFile(gd, nf, true)::SourceFile{T}
    startConsult(gd, ld, sf)
    mtime, err = LastModifiedFile(path)             # LastModifiedFile(path, &sf->mtime)
    if err == 0
        sf.mtime = mtime
    else
        _qlf_Sdprintf!(ld, "Failed to get time from $path\n")
    end
    qlfStartFile(state, sf)

    while true
        cid = PL_open_foreign_frame(ld)
        t = PL_new_term_ref(ld)
        directive = PL_new_term_ref(ld)

        PL_put_variable(ld, t)
        if !read_clause(gd, ld, Scurin(ld)::IOSTREAM, t, 0)   # syntax error
            _qlf_Sdprintf!(
                ld,
                "$(_qlf_source_file_text(ld)):$(ld.read_source.position.lineno): Syntax error\n"
            )
            continue
        end
        eof = PL_get_atom(ld, t)
        (eof !== nothing && sym_key(eof) == sym_key(mk_sym(T, :end_of_file))) && break

        if directiveClause(gd, ld, directive, t, Symbol(":-"))
            if !update_conditional_compilation(gd, ld, directive, cond)
                if cond_true(cond)
                    addDirectiveWic(ld, state, directive)
                    if !callProlog(gd, ld, MODULE_user(gd).index, directive, PL_Q_NODEBUG)
                        _qlf_Sdprintf!(
                            ld,
                            "$(_qlf_source_file_text(ld)):$(ld.read_source.position.lineno): directive failed\n"
                        )
                    end
                end
            end
        elseif cond_true(cond)
            if directiveClause(gd, ld, directive, t, Symbol("\$:-"))
                callProlog(gd, ld, MODULE_user(gd).index, directive, PL_Q_NODEBUG)
            else
                addClauseWic(gd, ld, state, t, nf)
            end
        end

        PL_discard_foreign_frame(ld, cid)
    end

    qlfEndPart(state)
    pl_seen(ld)

    return true
end

# PORT: pl-qlf.c compileFileList
# (swipl-devel cbf4e189, src/pl-qlf.c:4783-4820)
# DIVERGES: `GET_LD` is the argument `ld`; `fd` is `nothing` for a boot that writes no state file (LD2, `boot_from_source!`): there is
# no state then, and neither header nor trailer; `freeHeap(state)` has nothing to free; `argv` is a vector of file names. `PL_set_prolog_flag("autoload",
# PL_BOOL, …)` is the kernel's `PL_set_prolog_flag` (src/os/pl-prologflag.jl): through `set_prolog_flag`, so the
# mask bit `PLFLAG_AUTOLOAD` follows the flag (`setAutoload`; `propagateAutoload` is skipped in the boot session). `setAccessLevel` returns nothing, so the level to
# restore is read first.
# As upstream: a false `compileFile` returns false with the access level, `autoload` and the write state not restored.
"""
Compile the boot files `argv` in system mode with `autoload` off, up to an argument `"-c"`, then call
`user:'\$load_additional_boot_files'/0` (pl-qlf.c). The state file is written to `fd`: the header, what is compiled, the
trailer. False when a file fails to compile, or that predicate fails or raises.
"""
function compileFileList(
    gd::PL_global_data{T}, ld::PL_local_data{T}, fd::Union{Nothing, IOSTREAM},
    argv::Vector{String}
)::Bool where {T}
    if fd === nothing
        state = nothing
    else
        state = wic_state{T}()
        state.wicFd = fd
        writeWicHeader(ld, state) || return false
    end

    alevel = ld.prolog_flag_access_level                       # alevel = setAccessLevel(ACCESS_LEVEL_SYSTEM)
    setAccessLevel!(ld, ACCESS_LEVEL_SYSTEM)
    PL_set_prolog_flag(gd, ld, "autoload", false)

    ld.qlf_write_state = state                                 # make Prolog compilation go into state
    for file in argv
        file == "-c" && break
        compileFile(gd, ld, state, file) || return false
    end

    PL_set_prolog_flag(gd, ld, "autoload", true)
    setAccessLevel!(ld, alevel)

    pred = lookupProcedure(
        mk_sym(T, Symbol("\$load_additional_boot_files")), 0, MODULE_user(gd)
    )
    rc = PL_call_predicate(gd, ld, MODULE_user(gd), PL_Q_DEBUG, pred, 0)   # PL_call_predicate(MODULE_user, true, pred, 0)
    if rc && state !== nothing
        rc = writeWicTrailer(ld, state)
    end

    ld.qlf_write_state = nothing
    return rc
end

# ORIGINAL (LB3): pl-init.c has no function of its own for this: it is the `GD->bootsession` branch of
# `PL_initialise` (pl-init.c:1614-1647, :1654-1666) — system mode, the boot flag on, `compileFileList` over the
# command line's files, the flag off, the style checks every later load runs under, user mode — as one call.
# DIVERGES: this is the boot of the template, which writes no state file (LD2) and ends no process: a false `compileFileList` returns false and
# `$boot_message` is not called. The branch itself, for `swipl -b`, is `PL_initialise_boot!` (src/pl-init.jl).
"""
Run the boot compilation over the files `argv` (see `compileFileList`) the way `PL_initialise` does in a boot session:
returns whether it succeeded; leaves `gd.bootsession` false, the style checks set and the access level `USER`.
"""
function boot_from_source!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, argv::Vector{String}
)::Bool where {T}
    setAccessLevel!(ld, ACCESS_LEVEL_SYSTEM)
    gd.bootsession = true
    rc = compileFileList(gd, ld, nothing, argv)
    gd.bootsession = false
    rc || return false

    ld.debugstatus_styleCheck =
        SINGLETON_CHECK | SEMSINGLETON_CHECK | DISCONTIGUOUS_STYLE | NOEFFECT_CHECK
    setAccessLevel!(ld, ACCESS_LEVEL_USER)
    return true
end

# ORIGINAL (R2 LB4 b2-1; loader_boot.md LD4, H11): the database the process boots once per term type, the build of the
# template registry (src/gd_template.jl). `PL_initialise`'s order (pl-init.c:1603-1666): `setupProlog`, then the boot
# session over the files the build passes, `-b HOME/boot/init.pl` (src/CMakeLists.txt:357-361), whose `'$:-'` loads
# HOME/boot/load.pl and the files it lists (init.pl:4797-4806). It runs on a LOCAL DATA OF ITS OWN, which is dropped:
# the template keeps nothing of it. H11 asserts the boot left the stacks as `compileFile` and the call after it leave them
# (`boot_leaves`): no other frame or term reference made by the boot survives it.
# `threads` is true during the boot, as in the oracle's threaded build (src/os/pl-prologflag.jl), so the
# `:- if(current_prolog_flag(threads, true))` sections of the boot (init.pl, load.pl:78, toplevel.pl:560) compile their
# threaded branches. They are chosen at LOAD: a database keeps them whatever the flag is set to later, as a saved state.
# The boot session runs with the build's `-O` (src/CMakeLists.txt:359; pl-init.c `case 'O'`, `GD->cmdline.optimise`), as
# `_boot_optimise!` sets it: `optimise` true and `validate_api` false while the boot files are compiled, and after the
# boot what a `swipl` started without `-O` has. The `HOME` the boot reads is the `home` flag's tree (tools/build_home.jl).
# ORIGINAL (S13BOOTO): upstream's build compiles the boot file in a process of its own, `swipl -O -b`, and the process
# that runs the file has the flags of its own command line. Here the two are one database, so `-O` is set for the boot
# and taken back after it: `GD->cmdline.optimise` and the two flags initPrologFlags makes of it (pl-prologflag.c:2592,
# :2725).
"""
    _boot_optimise!(gd, on)

Set (`on`) or take back the command line's `-O` in the database `gd`: `cmdline.optimise`, the flags `optimise` and
`validate_api` and their bits of the database's mask. A local data made afterwards has the bits.
"""
function _boot_optimise!(gd::PL_global_data{T}, on::Bool)::Nothing where {T}
    gd.cmdline.optimise = on
    setPrologFlag(gd, "optimise", FT_BOOL, on, PLFLAG_OPTIMISE)
    setPrologFlag(gd, "validate_api", FT_BOOL, !on, PLFLAG_VALIDATE_API)
    return nothing
end

"""
    boot_global_data(T, traditional = false) -> PL_global_data{T}

A new database of term type `T` booted from the vendored boot files (`setupProlog`, then `boot_from_source!` over
`HOME/boot/init.pl`). Raises if the home tree is missing or the boot fails. Called once per process and type, by
the template registry (`gd_template`); a database is made with `PL_global_data{T}()`, the template's copy.
`traditional` makes the database of `swipl --traditional`: its list constants are `'.'` and the text atom `'[]'`.
"""
function boot_global_data(::Type{T}, traditional::Bool=false)::PL_global_data{T} where {T}
    gd = setupProlog(T, traditional)
    home = current_prolog_flag_atom(gd, mk_sym(T, :home))
    home === nothing && error("boot_global_data: the `home` flag has no atom value")
    initpl = joinpath(sym_text(home), "boot", "init.pl")
    isfile(initpl) || error(
        "boot_global_data: $initpl is missing: build the home tree first (julia tools/build_home.jl)"
    )
    me = GLOBAL_LD()                                              # the caller's engine: the boot session is another process
    _boot_optimise!(gd, true)                                     # the build's `-O`: before `ld` takes the database's mask
    ld = PL_local_data{T}(gd, ENC_UTF8)                           # the boot files are UTF-8, whatever the locale
    try
        argv = [initpl]
        setupGNUEmacsInferiorMode(gd, ld)                             # pl-init.c:1603, before setupProlog: the `-b` session's
        empty_at = boot_stacks(ld)                                    # H11: as emptyStacks! left them
        # the build's `-q` (src/CMakeLists.txt:359): `'$boot_message'/2` prints nothing while the files are compiled
        setPrologFlag(gd, "verbose", FT_ATOM, "silent")
        boot_from_source!(gd, ld, argv) ||
            error("boot_global_data: the boot compilation of $initpl failed")
        setPrologFlag(gd, "verbose", FT_ATOM, "normal")              # the run's `-q` sets it again (pl-init.c:2706)
        _boot_optimise!(gd, false)                                    # the run's command line has no `-O`
        after = boot_stacks(ld)
        left = boot_leaves(empty_at, ld.gc.stats.totals.collections > 0)    # H11
        (left != empty_at && after == left) ||
            error(
                "boot_global_data: the boot left its stacks at $after, not $left (from $empty_at, H11)"
            )
        # ORIGINAL (S13CYCAT): a running swipl has been through `'$initialise'`, whose `'$run_initialization'` calls `'$thread_init'`
        # in the main thread (boot/toplevel.pl:235-238, :545): the flag `toplevel_thread` is there, `false`. The template
        # is queried without `PL_initialise!`, so the boot session makes that call, as `PL_thread_attach_engine` makes it.
        init0 = visibleProcedure(
            gd, mk_sym(T, Symbol("\$thread_init")), 0, MODULE_system(gd)
        )
        (
            init0 !== nothing &&
            PL_call_predicate(gd, ld, MODULE_system(gd), PL_Q_NORMAL, init0, 0)
        ) ||
            error("boot_global_data: '\$thread_init' failed after the boot")
        drop_boot_std_streams!(gd, ld)                                # the template keeps no stream of the dropped ld
        replay_boot_imports!(gd, ld)                                  # the imports the state's loader makes in `system`
        drop_boot_autoimports!(gd)                                    # nor a run-time autoImport link (src/gd_template.jl)
        drop_boot_queues!(gd, ld)                                     # nor a message queue of the boot's loads
        # The boot's engine ends here, as in free_prolog_thread. Its instances of the thread-local predicates go with it: the state upstream's
        # build writes has none, and the next engine of thread 1 would find them without having them in its chain.
        cleanupLocalDefinitions(gd, ld)
        pl_garbage_collect_clauses!(gd, ld)                           # they are left to clause GC (destroyDefinition!): it runs before the copy
        any(d -> (d.flags & P_ERASED) != 0, keys(gd.procedures_dirty)) &&
            error("boot_global_data: a destroyed predicate is left to clause GC")
        releaseReservedAtoms(ld)
        releaseLocalAtoms(ld)                                         # its chunks would stay reserved for an engine that is gone
        drop_boot_atom_pool!(ld)                                      # nor does the template keep a pooled chunk of thread-local atoms
    finally
        TLD_set_LD(me)                                            # and the calling task has the engine it came with, also when the boot throws
        main = gd.thread.infos[1]                                 # nor does the record hold it: the main engine is the next one made
        main !== nothing && main.thread_data === ld && (main.thread_data = nothing)
    end
    traditional && _traditional_syntax!(gd)                       # the boot files are SWI-7 text, as in upstream's build
    return gd
end

# ORIGINAL (loader_boot.md H11): the boot ld's standard streams leave the database with it. Upstream's initIO registers
# the process's Sinput, Soutput and Serror for enumeration (swipl-devel cbf4e189 src/os/pl-file.c:547-549, run by
# setupProlog, src/pl-setup.c:173) in every process, the boot session's included; the boot session then halts
# (pl-init.c:1620-1646), and the state it writes carries no stream table: the process that loads it registers its own
# three at its own initIO. The kernel's boot ld (`initIO` the first time the boot writes, src/os/pl-file.jl) is dropped,
# so the entries of its three streams (`S__getiob`) are cleared as a close clears one (`freeStream`: the slot becomes
# `nothing`), after a flush of the output ones (upstream's halt flushes them). Only those three: any other stream the
# boot left open stays, and the template's copy refuses it (src/gd_template.jl `_copy_stream_free`).
"Clear the stream-table entries of `ld`'s three standard streams (flushed first) from `gd`: the boot's dropped ld."
function drop_boot_std_streams!(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Nothing where {T}
    for s in S__getiob(ld)
        s === nothing && continue
        (s.flags & SIO_OUTPUT) == 0 || Sflush(s)
        if 1 <= s.context <= length(gd.stream_table) && gd.stream_table[s.context] === s
            gd.stream_table[s.context] = nothing                  # deleteHTablePP(streamContext, s), as freeStream
        end
    end
    return nothing
end

# ORIGINAL: the boot files import into `user` in one place, `user:topvars` (boot/load.pl:75). A started swipl has those imports in
# `system`, not in `user`: the state's 'I' record names no module, and loadImport (pl-qlf.c:1771-1779) imports into
# `LD->modules.source`, which is `system` while the state is loaded. The other boot modules find the predicates there
# (boot/toplevel.pl:2415 calls `'$replace_toplevel_vars'/4` in `'$toplevel'`). The template is made without a state, so the move is made
# here. An imported procedure that was made before its import was counted in the module's size (pl-proc.c:104, pl-modul.c:1720).
"""
    replay_boot_imports!(gd, ld) -> Int

Move the imports the boot files made into `user` to `system`, where the loader of a saved state makes them (pl-qlf.c `loadImport`); the
number moved. Called by `boot_global_data` before the template is kept.
"""
function replay_boot_imports!(gd::PL_global_data{T}, ld::PL_local_data{T})::Int where {T}
    user = MODULE_user(gd)
    n = 0
    for (k, p) in collect(user.procedures)
        def = p.definition
        flags = @atomic p.flags
        # PROC_PINNED is no import flag: a link autoImport made has no other (SYNC: 11.1.0 ff01f74d8)
        (def.module_ == user.index || flags & ~PROC_PINNED == 0) && continue
        importDefinitionModule(gd, ld, MODULE_system(gd), def, Int(flags & PROC_WEAK)) ||
            error("replay_boot_imports!: an import of the boot files failed")
        delete!(user.procedures, k)
        (flags & PROC_IMPORTED) != 0 && (user.code_size -= SIZEOF_PROC)
        unshareDefinition(def)
        n += 1
    end
    return n
end

# ORIGINAL: the sweeps and the end of the boot's engine put its chunks of thread-local atoms in the pool (pl-atom.c returnLocalChunk). A started swipl
# reads the state another process wrote and has an empty pool. The slots of the chunks go back to the table as releaseReservedAtoms gives
# back an engine's reserved ones: emptying the pool alone would leave them reserved for good.
"Give the free slots of the pooled chunks back to the atom table and empty the pool; called by `boot_global_data` before the template is kept."
function drop_boot_atom_pool!(ld::PL_local_data{T})::Nothing where {T}
    atoms = ld.atoms
    for chunk in atoms.local_pool
        c = localChunk(atoms, chunk)::local_atom_chunk
        while c.avail != 0
            index = (chunk << LOCAL_CHUNK_BITS) + trailing_zeros(c.avail)
            a = fetchAtomArray(atoms, index)

            c.avail &= c.avail - UInt64(1)
            @atomic :release a.references = UInt32(0)
            atoms.no_hole_before > index && (atoms.no_hole_before = index)
        end
    end
    empty!(atoms.local_pool)
    return nothing
end

# ORIGINAL: `'$mt_start_load'` (boot/init.pl:2763-2766) makes a message queue for every file it loads and `'$mt_end_load'` destroys it. The
# saved state a started swipl loads carries none of it: no queue, no erased `'$loading_file'/3` clause that names one, no atom of one
# (swipl 10.1.20: `message_queue_property/2` has no answer in a session that loaded no file). The template is the boot session itself,
# so the erased clauses and the atoms nothing uses (4085 of 7904) are collected and the registry of the queues starts anew: a queue is named by its
# number there, and an atom of a boot queue, freed later, would destroy the queue that has its number then. The counts of the
# collection are the boot session's; those of the clause GC are reset at the copy (src/gd_template.jl).
"""
    drop_boot_queues!(gd, ld) -> Int

Forget the message queues the boot made and destroyed, with the erased clauses and the atoms that named them; their number.
Called by `boot_global_data` before the template is kept.
"""
function drop_boot_queues!(gd::PL_global_data{T}, ld::PL_local_data{T})::Int where {T}
    ts = gd.thread
    for q in ts.queue_refs
        q === nothing || (q::message_queue{T}).destroyed ||
            error("drop_boot_queues!: a message queue of the boot was not destroyed")
    end
    emptyStacks!(ld)                                              # the boot's engine ends: no frame of it holds a clause
    pl_garbage_collect_clauses!(gd, ld)
    freeStacks!(ld)                                               # nor a word above the top an atom (markAtomsOnLocalStack)
    @atomic ld.atoms_unregistering = UInt64(0)                    # the boot's engine unregisters no more: its last atom is not kept
    pl_garbage_collect_atoms(gd, ld)                              # release_message_queue_ref: PL_free(queue)
    all(isnothing, ts.queue_refs) ||
        error("drop_boot_queues!: an atom of a boot queue is still used")
    gd.atoms.gc = 0                                               # statistics(agc)
    gd.atoms.collected = 0                                        # statistics(agc_gained)
    gd.atoms.gc_time = 0.0                                        # statistics(agc_time)
    n = length(ts.queue_refs)
    empty!(ts.queue_refs)
    ts.queue_table = nothing                                      # made at the first queue
    return n
end

# ORIGINAL (loader_boot.md H11): the one reader of the four positions H11 compares, used on both sides.
"The stack positions H11 compares (`ld.lTop`, the trail's length, `ld.fli_context`, `ld.nfliframes`)."
boot_stacks(ld::PL_local_data{T}) where {T} =
    (ld.lTop, length(ld.trail), ld.fli_context, ld.nfliframes)::NTuple{4, Int}

# ORIGINAL (loader_boot.md H11): what `compileFile` leaves on the stacks, as upstream's does (swipl-devel cbf4e189,
# src/pl-qlf.c:4700 `f`, os/pl-file.c:4446-4485 pl_see's `mode`, pl-qlf.c:4726-4741 the per-clause frame `cid`
# with `t` and `directive`, left open by the `break` at end_of_file, before `PL_discard_foreign_frame(cid)`): per
# file, two references, then that frame (its header and two references), and two trail entries: the bindings of `f`
# (`PL_unify_chars`) and of `t` (the read of end_of_file). A new term reference is an unbound local variable (S13LVTR), and
# `Trail` records every binding of a local address (pl-inline.h:541). Upstream's boot session halts after `compileFileList`, so the leftover is
# never freed there. A `read_clause` that fails takes the loop's `continue` and leaves one frame more (pl-qlf.c:
# 4734-4739); a syntax error under the default `syntax_errors` is reported and read past, so it takes no `continue`.
"""
    compileFile_leaves(at, nfiles) -> NTuple{4,Int}

The `boot_stacks` reading after `compileFile` ran over `nfiles` files from the reading `at`, with no `read_clause`
failure: per file 2 references and an open foreign frame of `SIZEOF_FLIFRAME` + 2, and two trail entries.
"""
function compileFile_leaves(at::NTuple{4, Int}, nfiles::Int)::NTuple{4, Int}
    nfiles >= 1 || error("compileFile_leaves: nfiles = $nfiles, at least one file")
    ltop, trail, _, nframes = at
    return (
        ltop + nfiles * (2 + SIZEOF_FLIFRAME + 2),
        trail + 2 * nfiles,
        nframes + nfiles,
        nframes + nfiles
    )
end

# ORIGINAL (S13BOOTO): the boot session's leftovers, one file: `compileFile`'s, one trail entry of the call of
# `'$load_additional_boot_files'` that follows it (pl-qlf.c compileFileList; a cut query keeps its trail), less the
# entry of `f` where the stacks were collected during the boot: `f` is bound before the oldest mark, and the collector
# drops such an entry (pl-gc.c). Without `-O` the boot collects, with `-O` it does not.
"""
    boot_leaves(at, collected) -> NTuple{4,Int}

The `boot_stacks` reading a boot of one file leaves from the reading `at`; `collected` says whether the boot's stacks
were garbage collected.
"""
function boot_leaves(at::NTuple{4, Int}, collected::Bool)::NTuple{4, Int}
    ltop, trail, fli, nframes = compileFile_leaves(at, 1)
    return (ltop, trail + 1 - Int(collected), fli, nframes)
end

# ── the predicates of pl-qlf.c (BeginPredDefs(wic), pl-qlf.c:4953-4976) ───────────────────────────────

# The eight write-side predicates take upstream's NULL-state branch while `LD->qlf.write_state` is NULL (the boot, LD2) and write into the state once
# `'\$qlf_open'/1` or `'\$open_wic'/2` has opened one (QLFB11). Each is `PRED_IMPL(name, arity, f, flags)` with `PRED_DEF` or-ing in
# `PL_FA_VARARGS`: the argument terms are `PL__t0 + i`. `GET_LD`/`PRED_LD` is the argument `ld`; `lookupSourceFile` and `PL_get_module_ex` take the
# database `gd = _query_gd(ld)`; a module the writers take is the `module_t`; an answer is `FTRUE`/`FFALSE`.

# PORT: pl-qlf.c $qlf_start_module as pl_qlf_start_module1_va
# (PRED_IMPL("$qlf_start_module", 1, qlf_start_module, 0)) — pl-qlf.c:4098-4114
"`'\$qlf_start_module'(+Module)` (pl-qlf.c): start a module in the state file; with no state, true."
function pl_qlf_start_module1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    state = ld.qlf_write_state
    if state !== nothing
        m = PL_get_module_ex(ld, PL__t0)
        m === nothing && return FFALSE
        return qlfStartModule(ld, state, m) ? FTRUE : FFALSE
    end
    return FTRUE
end

# PORT: pl-qlf.c $qlf_start_sub_module as pl_qlf_start_sub_module1_va
# (PRED_IMPL("$qlf_start_sub_module", 1, qlf_start_sub_module, 0)) — pl-qlf.c:4116-4132
"`'\$qlf_start_sub_module'(+Module)` (pl-qlf.c): as `'\$qlf_start_module'/1`; with no state, true."
function pl_qlf_start_sub_module1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    state = ld.qlf_write_state
    if state !== nothing
        m = PL_get_module_ex(ld, PL__t0)
        m === nothing && return FFALSE
        return qlfStartSubModule(ld, state, m) ? FTRUE : FFALSE
    end
    return FTRUE
end

# PORT: pl-qlf.c $qlf_start_file as pl_qlf_start_file1_va
# (PRED_IMPL("$qlf_start_file", 1, qlf_start_file, 0)) — pl-qlf.c:4134-4150
# DIVERGES: `lookupSourceFile(a, true)` answers the file made if there is none (never `nothing`: the assertion is the type's).
"`'\$qlf_start_file'(+File)` (pl-qlf.c): start a source file's part in the state file; with no state, true."
function pl_qlf_start_file1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    state = ld.qlf_write_state
    if state !== nothing
        a = PL_get_atom_ex(ld, PL__t0)
        a === nothing && return FFALSE
        sf = lookupSourceFile(_query_gd(ld), a, true)::SourceFile{T}
        return qlfStartFile(state, sf) ? FTRUE : FFALSE
    end
    return FTRUE
end

# PORT: pl-qlf.c $qlf_include as pl_qlf_include5_va
# (PRED_IMPL("$qlf_include", 5, qlf_include, 0)) — pl-qlf.c:4167-4200
# DIVERGES: the five arguments are checked in upstream's order (the atoms `Owner`, `PN`, the integer `Line`, the atom `File`, the float `Time`),
# then `(state=LD->qlf.write_state)` is the last conjunct: with no state the predicate FAILS (FLAG Q2 (LB4): upstream's boot has a state open, so
# init.pl's `'\$record_included'` succeeds there; here the boot has none and it fails on an `include/1` read by the boot). The `DEBUG(MSG_QLF_INCLUDE,
# ...)` line is left out.
"`'\$qlf_include'(+Owner, +PN, +Line, +File, +Time)` (pl-qlf.c): record an include in the state file; with no state, false."
function pl_qlf_include5_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3, A4, A5 = PL__t0, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4
    owner = PL_get_atom_ex(ld, A1)
    owner === nothing && return FFALSE
    pn = PL_get_atom_ex(ld, A2)
    pn === nothing && return FFALSE
    line = PL_get_integer_ex(ld, A3)
    line === nothing && return FFALSE
    fn = PL_get_atom_ex(ld, A4)
    fn === nothing && return FFALSE
    time = PL_get_float(ld, A5)
    time === nothing && return FFALSE

    state = ld.qlf_write_state
    if state !== nothing
        fd = state.wicFd::IOSTREAM

        sourceMark(state)
        Sputc(Int('L'), fd)
        qlfSaveFileName(state, fn)
        qlfSaveFileHash(state, fn)
        qlfSaveFileName(state, owner)
        qlfSaveFileName(state, pn)
        qlfPutInt64(Int64(line), fd)
        qlfPutDouble(Float64(time), fd)

        return FTRUE
    end

    return FFALSE
end

# PORT: pl-qlf.c $qlf_end_part as pl_qlf_end_part0_va
# (PRED_IMPL("$qlf_end_part", 0, qlf_end_part, 0)) — pl-qlf.c:4222-4232
"`'\$qlf_end_part'` (pl-qlf.c): end the current part of the state file; with no state, true."
function pl_qlf_end_part0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    state = ld.qlf_write_state
    state !== nothing && return qlfEndPart(state) ? FTRUE : FFALSE
    return FTRUE
end

# PORT: pl-qlf.c $add_directive_wic as pl_add_directive_wic1_va
# (PRED_IMPL("$add_directive_wic", 1, add_directive_wic, PL_FA_TRANSPARENT)) — pl-qlf.c:4481-4507
# DIVERGES: the module `m` starts as `MODULE_system` (`MODULE_system(gd).index`, as `PL_strip_module` takes it); `PL_unify_term(qterm, PL_FUNCTOR,
# FUNCTOR_colon2, PL_ATOM, m->name, PL_TERM, term)` on the fresh `qterm` is `PL_cons_functor` of the module's name atom and `term`;
# `PL_error(NULL, 0, NULL, ERR_TYPE, ATOM_callable, A1)` is `PL_error(ld, ERR_TYPE, ...)`.
"`'\$add_directive_wic'(:Goal)` (pl-qlf.c): record a directive in the state file; with no state, true."
function pl_add_directive_wic1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    state = ld.qlf_write_state
    if state !== nothing
        gd = _query_gd(ld)
        term = PL_new_term_ref(ld)
        qterm = PL_new_term_ref(ld)
        mname = PL_new_term_ref(ld)

        ok, mi = PL_strip_module(gd, ld, PL__t0, MODULE_system(gd).index, term)
        ok || return FFALSE
        PL_is_callable(ld, term) ||
            return PL_error(ld, ERR_TYPE, mk_sym(T, :callable), PL__t0) ? FTRUE : FFALSE

        PL_put_atom(ld, mname, gd.modules[mi].atom)
        PL_cons_functor(ld, qterm, FUNCTOR_colon2, mname, term) || return FFALSE

        return addDirectiveWic(ld, state, qterm) ? FTRUE : FFALSE
    end
    return FTRUE
end

# PORT: pl-qlf.c $import_wic as pl_import_wic3_va
# (PRED_IMPL("$import_wic", 3, import_wic, 0)) — pl-qlf.c:4514-4533
# DIVERGES: `PL_get_module` is `PL_get_atom` and `lookupModule` (as `PL_get_module_ex`'s second step); `get_functor` answers `(name, arity, module index)` and
# the procedure is `lookupProcedure(name, arity, module)`; the module index 0 is NULL. `'\$import_wic'/3` is called by boot/init.pl in wic mode through
# `'\$ifcompiling'` (init.pl:3794, `'\$import_all2'`); the brief listed it among the 15 refused by name, it is an EIGHTH shell (FLAG Q1, audit).
"`'\$import_wic'(+Module, +PredicateIndicator, +Strength)` (pl-qlf.c): record an import in the state file; with no state, true."
function pl_import_wic3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    state = ld.qlf_write_state
    if state !== nothing
        gd = _query_gd(ld)
        A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2

        a = PL_get_atom(ld, A1)                                 # PL_get_module(A1, &m)
        a === nothing && return FFALSE
        m = lookupModule(gd, a)
        name, arity, mi = get_functor(gd, ld, A2, m.index, 0, GF_PROCEDURE)
        arity < 0 && return FFALSE
        strength = PL_get_atom_ex(ld, A3)
        strength === nothing && return FFALSE

        proc = lookupProcedure(name, arity, gd.modules[mi])
        return importWic(ld, state, proc, strength) ? FTRUE : FFALSE
    end
    return FTRUE
end

# PORT: pl-qlf.c $qlf_assert_clause as pl_qlf_assert_clause2_va
# (PRED_IMPL("$qlf_assert_clause", 2, qlf_assert_clause, 0)) — pl-qlf.c:4539-4563
# DIVERGES: `PL_get_clref` answers `(rc, clause)`; the second conjunct is tried only when the first answered `true` (1), as the C's `||`.
"`'\$qlf_assert_clause'(+ClauseRef, +Class)` (pl-qlf.c): save a clause in the state file; with no state, true."
function pl_qlf_assert_clause2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    state = ld.qlf_write_state
    if state !== nothing
        gd = _query_gd(ld)
        A1, A2 = PL__t0, PL__t0 + 1

        rc, clause = PL_get_clref(gd, ld, A1)
        sclass = rc == 1 ? PL_get_atom_ex(ld, A2) : nothing
        if clause === nothing || sclass === nothing
            rc == -1 && return PL_existence_error(ld, "clause", A1) ? FTRUE : FFALSE
            return FFALSE
        end

        openPredicateWic(ld, state, clause.predicate, sclass)
        saveWicClause(ld, state, clause)
    end
    return FTRUE
end

# PORT: pl-qlf.c $qlf_versions as pl_qlf_versions6_va
# (PRED_IMPL("$qlf_versions", 6, qlf_versions, 0)) — pl-qlf.c:3648-3660
"`'\$qlf_versions'(+File, -CurrentVersion, -MinLoadVersion, -FileVersion, -CurrentSignature, -FileSignature)` (pl-qlf.c); does not verify compatibility."
function pl_qlf_versions6_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    name = PL_get_file_name(ld, PL__t0, Int(PL_FILE_ABSOLUTE))
    name === nothing && return FFALSE                       # !PL_get_file_name(A1, &name, PL_FILE_ABSOLUTE)
    return if qlfInfo(
        ld, name, PL__t0 + 1, PL__t0 + 2, PL__t0 + 3, PL__t0 + 4, PL__t0 + 5, 0,
        Int(Q_VERSION)
    )
        FTRUE
    else
        FFALSE
    end
end

# PORT: pl-qlf.c $qlf_is_compatible as pl_qlf_is_compatible1_va
# (PRED_IMPL("$qlf_is_compatible", 1, qlf_is_compatible, 0)) — pl-qlf.c:3662-3680
"`'\$qlf_is_compatible'(+File)` (pl-qlf.c): raises `qlf_format_error` if File is not compatible with this version."
function pl_qlf_is_compatible1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    name = PL_get_file_name(ld, PL__t0, Int(PL_FILE_ABSOLUTE))
    name === nothing && return FFALSE
    return qlfInfo(ld, name, 0, 0, 0, 0, 0, 0, 0) ? FTRUE : FFALSE
end

# PORT: pl-qlf.c $qlf_sources as pl_qlf_sources2_va
# (PRED_IMPL("$qlf_sources", 2, qlf_sources, 0)) — pl-qlf.c:3686-3695
"`'\$qlf_sources'(+File, -Files)` (pl-qlf.c): `Files` is a list of `source(File, Hash)`, `include(File, Hash)`, `dependency(File, Hash)` as the QLF file records them."
function pl_qlf_sources2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    name = PL_get_file_name(ld, PL__t0, Int(PL_FILE_ABSOLUTE))
    name === nothing && return FFALSE                       # !PL_get_file_name(A1, &name, PL_FILE_ABSOLUTE)
    return qlfInfo(ld, name, 0, 0, 0, 0, 0, PL__t0 + 1, Int(Q_FILES)) ? FTRUE : FFALSE
end

# PORT: pl-qlf.c fileContentHash
# (pl-qlf.c:1892-1904)
"The content hash of the file `name`, 0 if it cannot be opened or read (pl-qlf.c)."
function fileContentHash(
    name::String, ld::Union{Nothing, AbstractLocalData}=nothing
)::UInt64
    hash = UInt64(0)
    s, _ = Sopen_file(name, "rbr")
    if s !== nothing
        hash = hashStreamContent(s)
        Sclose(s, ld)
    end
    return hash
end

# PORT: pl-qlf.c $file_hash as pl_file_hash2_va
# (PRED_IMPL("$file_hash", 2, file_hash, 0)) — pl-qlf.c:3708-3716
"`'\$file_hash'(+File, -Hash)` (pl-qlf.c): Hash is the FNV-1a 64 hash of the content of File, 0 if it cannot be read."
function pl_file_hash2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    name = PL_get_file_name(ld, PL__t0, Int(PL_FILE_ABSOLUTE))
    name === nothing && return FFALSE                       # !PL_get_file_name(A1, &name, PL_FILE_ABSOLUTE)
    return PL_unify_uint64(ld, PL__t0 + 1, fileContentHash(name, ld)) ? FTRUE : FFALSE
end

# PORT: pl-qlf.c $qlf_module as pl_qlf_module2_va
# (PRED_IMPL("$qlf_module", 2, qlf_module, 0)) — pl-qlf.c:3725-3733
"`'\$qlf_module'(+File, -ModuleInfo)` (pl-qlf.c): the dict `#{module:, class:, exports:, file:}` of the principal module the QLF file defines; fails if it defines none."
function pl_qlf_module2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    name = PL_get_file_name(ld, PL__t0, Int(PL_FILE_ABSOLUTE))
    name === nothing && return FFALSE                       # !PL_get_file_name(A1, &name, PL_FILE_ABSOLUTE)
    return qlfInfo(ld, name, 0, 0, 0, 0, 0, 0, Int(Q_MODULE), PL__t0 + 1) ? FTRUE : FFALSE
end

# PORT: pl-qlf.c $qlf_load as pl_qlf_load2_va
# (PRED_IMPL("$qlf_load", 2, qlf_load, PL_FA_TRANSPARENT)) — pl-qlf.c:4273-4312
# DIVERGES: `GET_LD` is the argument `ld`; `LD->modules.source` is the index `ld.modules_source`; `PL_strip_module` and `PL_get_stream_handle` are the
# kernel's (`term_stream_handle` with `SH_ERRORS|SH_ALIAS`, as `$put_token`'s); the module the load defines (`Module m`, in and out) is a
# `Ref` of the module or `nothing`; `memset(&state, 0, ...)` is `wic_state{T}()`; `remove_string(state.wicFile)` has nothing to free;
# `PL_release_stream(fd)` is `streamStatus`; the module source and the encoding are restored in a `finally`, so an `error` of the loader
# (`fatalError`) leaves them as upstream's normal path does.
"`'\$qlf_load'(:Stream, -ModuleOut)`: load the QLF data from `Stream`; `ModuleOut` is the name of the module loaded, or 0 if the object is not a module (pl-qlf.c)."
function pl_qlf_load2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)
    oldsrc = ld.modules_source
    stream = PL_new_term_ref(ld)

    ok, m = PL_strip_module(gd, ld, A1, oldsrc, stream)
    ok || return FFALSE
    fd = PL_get_stream_handle(ld, stream)
    fd === nothing && return FFALSE

    state = wic_state{T}()
    state.wicFd = fd

    saved_enc = fd.encoding
    fd.encoding = ENC_OCTET
    ld.modules_source = m
    mref = Ref{Union{Nothing, module_t{T}}}(gd.modules[m])
    local rval::Bool
    try
        rval = qlfLoad(ld, state, mref)
    finally
        ld.modules_source = oldsrc
        fd.encoding = saved_enc
    end

    if ld.exception_term != 0                                   # PL_exception(0)
        PL_release_stream_noerror(ld, fd)
        return FFALSE
    end

    if streamStatus(ld, fd) && rval                             # PL_release_stream(fd)
        lm = mref[]
        lm === nothing && return PL_unify_integer(ld, A2, 0) ? FTRUE : FFALSE
        return PL_unify_atom(ld, A2, lm.atom) ? FTRUE : FFALSE
    end

    return FFALSE
end

# PORT: pl-qlf.c $qlf_current_source as pl_qlf_current_source1_va
# (PRED_IMPL("$qlf_current_source", 1, qlf_current_source, 0)) — pl-qlf.c:4152-4163
# DIVERGES: `GET_LD` is the argument `ld`; with no state, or no current source in it, the predicate fails.
"`'\$qlf_current_source'(-File)` (pl-qlf.c): the source file being written to the state file; with no state, false."
function pl_qlf_current_source1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    state = ld.qlf_write_state
    if state !== nothing
        sf = state.currentSource
        sf !== nothing && return PL_unify_atom(ld, PL__t0, sf.name) ? FTRUE : FFALSE
    end
    return FFALSE
end

# PORT: pl-qlf.c $qlf_dependency as pl_qlf_dependency1_va
# (PRED_IMPL("$qlf_dependency", 1, $qlf_dependency, 0)) — pl-qlf.c:4202-4220
# DIVERGES: the argument is checked (`PL_get_atom_ex`), then `(state=LD->qlf.write_state)`: with no state the predicate FAILS.
"`'\$qlf_dependency'(+File)` (pl-qlf.c): record a dependency in the state file; with no state, false."
function pl_qlf_dependency1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    file = PL_get_atom_ex(ld, PL__t0)
    file === nothing && return FFALSE

    state = ld.qlf_write_state
    if state !== nothing
        sourceMark(state)
        Sputc(Int('D'), state.wicFd::IOSTREAM)
        qlfSaveFileName(state, file)
        qlfSaveFileHash(state, file)

        return FTRUE
    end

    return FFALSE
end

# PORT: pl-qlf.c $qlf_open as pl_qlf_open1_va
# (PRED_IMPL("$qlf_open", 1, qlf_open, 0)) — pl-qlf.c:4235-4247
# DIVERGES: `GET_LD` is the argument `ld`. Since QLFB11 `ld.qlf_write_state` is typed, so the new state becomes the one the writers use and keeps
# the previous one as its parent, as upstream's.
"`'\$qlf_open'(+File)` (pl-qlf.c): open the state file `File` for writing and make it the state being written."
function pl_qlf_open1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    state = qlfOpen(ld, PL__t0)
    if state !== nothing
        state.parent = ld.qlf_write_state
        ld.qlf_write_state = state
        return FTRUE
    end
    return FFALSE
end

# PORT: pl-qlf.c $qlf_close as pl_qlf_close0_va
# (PRED_IMPL("$qlf_close", 0, qlf_close, 0)) — pl-qlf.c:4250-4258
# DIVERGES: `GET_LD` is the argument `ld`; `qlfClose` makes the parent the state being written again. With no state open, true.
"`'\$qlf_close'` (pl-qlf.c): close the state file being written; with no state, true."
function pl_qlf_close0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    state = ld.qlf_write_state
    state === nothing && return FTRUE
    return qlfClose(ld, state) ? FTRUE : FFALSE
end

# PORT: pl-qlf.c open_wic_options
# (pl-qlf.c:4324-4328)
const open_wic_options = (PL_option_t(:obfuscate, OPT_BOOL),)

# PORT: pl-qlf.c $open_wic as pl_open_wic2_va
# (PRED_IMPL("$open_wic", 2, open_wic, 0)) — pl-qlf.c:4331-4358
# DIVERGES: `GET_LD` is the argument `ld`; `PL_scan_options` answers the values of `open_wic_options` (`nothing`: the error is raised); an option not
# given leaves `obfuscate` false as the C local; `PL_get_stream_handle` raises the exception upstream's comment names; `assert(V_LABEL > I_HIGHEST)` is a compile-time fact of the instruction table and is not repeated.
"`'\$open_wic'(+Stream, +Options)` (pl-qlf.c): write the header of a state to `Stream` and make it the state being written; `Options`: `obfuscate(Bool)`."
function pl_open_wic2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    vals = PL_scan_options(ld, A2, 0, "state_option", open_wic_options)
    vals === nothing && return FFALSE
    obfuscate = vals[1] === true

    fd = PL_get_stream_handle(ld, A1)
    fd === nothing && return FFALSE

    state = wic_state{T}()
    state.obfuscate = obfuscate ? 1 : 0
    state.wicFd = fd
    writeWicHeader(ld, state)
    state.parent = ld.qlf_write_state
    ld.qlf_write_state = state

    return FTRUE
end

# PORT: pl-qlf.c $close_wic as pl_close_wic0_va
# (PRED_IMPL("$close_wic", 0, close_wic, 0)) — pl-qlf.c:4360-4374
# DIVERGES: `GET_LD` is the argument `ld`; `freeHeap` has nothing to release. With no state open, false.
"`'\$close_wic'` (pl-qlf.c): end the state being written and make its parent the one being written; with no state, false."
function pl_close_wic0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    state = ld.qlf_write_state
    state === nothing && return FFALSE
    writeWicTrailer(ld, state)
    ld.qlf_write_state = state.parent
    return FTRUE
end

# ORIGINAL (QLFB11): the key of `state.idMap` for an identifier `get_id` answered: the atom word of an atom, the functor word of a `(name, arity)`
# (upstream's `word id` is the atom or the functor itself).
"The word `'\$map_id'/2` keys on for the identifier `id` (an atom, or the functor `(name, arity)`): the atom word or the functor word."
_map_id_word(ld::PL_local_data{T}, id::T) where {T} = _atom_word!(ld, id)
function _map_id_word(ld::PL_local_data{T}, id::Tuple{T, Int}) where {T}
    return lookupFunctorDef(ld.functors, _atom_word!(ld, id[1]), id[2])
end

# PORT: pl-qlf.c $map_id as pl_map_id2_va
# (PRED_IMPL("$map_id", 2, map_id, 0)) — pl-qlf.c:4423-4461
# DIVERGES: `isAtom(id_from) && !isAtom(id_to)` or `isFunctor(id_from) && !isFunctor(id_to)` is the two identifiers being of different kinds (an atom
# and a `(name, arity)`: what `get_id` answers); the table is made with `freeMapping` as hook (`newHTable(256, nothing, freeMapping)`: the hook is part of
# the table's type); `addNewHTable` takes `ld` for its warning. The two atoms are registered; `destroyXR`
# gives the references back (`freeMapping`).
# With no state, `permission_error(map, identifier, From)`.
"`'\$map_id'(+From, +To)` (pl-qlf.c): map an identifier while a state is written; with no state, `permission_error(map, identifier, From)`."
function pl_map_id2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    state = ld.qlf_write_state
    if state !== nothing
        gd = _query_gd(ld)

        id_from = get_id(gd, ld, A1)
        id_from === nothing && return FFALSE
        id_to = get_id(gd, ld, A2)
        id_to === nothing && return FFALSE

        (id_from isa Tuple) == (id_to isa Tuple) ||
            return PL_permission_error(ld, "map", "identifier", A1) ? FTRUE : FFALSE
        from = _map_id_word(ld, id_from)
        to = _map_id_word(ld, id_to)

        idm = state.idMap
        if idm === nothing
            idm = newHTable(256, nothing, freeMapping)
            state.idMap = idm
        end

        old = lookupHTable(idm, from)
        if old != 0
            old == to && return FTRUE
            return PL_permission_error(ld, "map", "identifier", A1) ? FTRUE : FFALSE
        else
            addNewHTable(ld, idm, from, to)
            if isAtomW(from)                        # if ( isAtom(id_from) )
                PL_register_atom(ld.atoms, from, ld)    # PL_register_atom(word2atom(id_from))
                PL_register_atom(ld.atoms, to, ld)      # PL_register_atom(word2atom(id_to))
            end
            return FTRUE
        end
    end
    return PL_permission_error(ld, "map", "identifier", A1) ? FTRUE : FFALSE
end

# PORT: pl-qlf.c $unmap_id as pl_unmap_id1_va
# (PRED_IMPL("$unmap_id", 1, unmap_id, 0)) — pl-qlf.c:4462-4479
"`'\$unmap_id'(+From)` (pl-qlf.c): remove a mapping while a state is written; with no state, true."
function pl_unmap_id1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    state = ld.qlf_write_state
    if state !== nothing
        id_from = get_id(_query_gd(ld), ld, PL__t0)
        id_from === nothing && return FFALSE

        idm = state.idMap
        idm !== nothing && deleteHTable(idm, _map_id_word(ld, id_from))
    end
    return FTRUE
end

# ── the state file's numbers, write side, and the public stream API (pl-qlf.c:590-594, 1175-1199, 2355-2405, 4826-4921) ──────────
# A saved integer is a zig-zag varint (7 bits a byte, the LOW group first, 0x80 on the LAST byte) written with `Sputc`; a double is
# its eight bytes, least significant first (little endian: upstream's `double_byte_order` is 0..7). A blob save function (pcre4pl.c)
# reaches these through `PL_qlf_put_int64` and the others. The READ side (`qlfGetInt64`, `qlfGetInt32`, `qlfGetUInt32`,
# `qlfGetDouble`, and so `PL_qlf_get_int64`, `PL_qlf_get_int32`, `PL_qlf_get_uint32`, `PL_qlf_get_double`) follows the header
# reader, after `wic_state`'s constructor (QLFB, taken from the wip/int-g2 line and fitted).

# PORT: pl-qlf.c zigzag_encode
# (pl-qlf.c:590-594)
"The unsigned integer that stands for the signed `n` in a state file: the sign in the low bit (pl-qlf.c)."
@inline zigzag_encode(n::Int64)::UInt64 =
    (reinterpret(UInt64, n) << 1) ⊻ reinterpret(UInt64, n >> 63)

# PORT: pl-qlf.c qlfPutInt64
# (pl-qlf.c:2355-2367)
# DIVERGES: `Sputc`'s result is ignored as in the C (`Sferror` reports a failure).
"Write `n` to `fd` as a zig-zag varint: 7 bits a byte, low group first, 0x80 on the last byte (pl-qlf.c)."
function qlfPutInt64(n::Int64, fd::IOSTREAM)::Nothing
    i = zigzag_encode(n)

    while true
        b = Int(i & 0x7f)
        i >>= 7
        i == 0 && (b |= 0x80)
        Sputc(b, fd)
        i == 0 && return nothing
    end
end

# PORT: pl-qlf.c qlfPutInt32
# (pl-qlf.c:2402-2405)
"`qlfPutInt64` of a C `int` (pl-qlf.c)."
function qlfPutInt32(v::Int32, fd::IOSTREAM)::Nothing
    qlfPutInt64(Int64(v), fd)
    return nothing
end

# PORT: pl-qlf.c qlfPutDouble
# (pl-qlf.c:2382-2391)
# DIVERGES: the byte order is the little endian one (`double_byte_order` = 0..7, the order of a build that is not `WORDS_BIGENDIAN`);
# the debug output is dropped; `Sputc`'s result is ignored as in the C.
"Write the eight bytes of `f` to `fd`, the least significant first (pl-qlf.c)."
function qlfPutDouble(f::Float64, fd::IOSTREAM)::Nothing
    bits = reinterpret(UInt64, f)

    for i in 0:7
        Sputc(Int((bits >> (8 * i)) & 0xff), fd)
    end
    return nothing
end

# PORT: pl-qlf.c PL_qlf_put_int64
# (pl-qlf.c:4861-4865)
"Write `i` as a state-file integer; true if the stream has no error afterwards (pl-qlf.c)."
function PL_qlf_put_int64(i::Int64, s::IOSTREAM)::Bool
    qlfPutInt64(i, s)
    return Sferror(s) == 0
end

# PORT: pl-qlf.c PL_qlf_put_int32
# (pl-qlf.c:4867-4871)
"`PL_qlf_put_int64` of a C `int` (pl-qlf.c)."
function PL_qlf_put_int32(i::Int32, s::IOSTREAM)::Bool
    qlfPutInt32(i, s)
    return Sferror(s) == 0
end

# PORT: pl-qlf.c PL_qlf_put_double
# (pl-qlf.c:4879-4884)
"Write `f` as a state-file double; true if the stream has no error afterwards (pl-qlf.c)."
function PL_qlf_put_double(f::Float64, s::IOSTREAM)::Bool
    qlfPutDouble(f, s)
    return Sferror(s) == 0
end

# PORT: pl-qlf.c PL_qlf_put_atom
# (pl-qlf.c:4886-4899)
# DIVERGES: `ld` is an argument; the atom `a` is its word in the database (`_atom_word!`), as
# `saveXR` reads it. Since QLFB11 `ld.qlf_write_state` is a `wic_state` while `'\$qlf_open'/1` or `'\$open_wic'/2` has one open.
"`PL_qlf_put_atom(a, s)`: write the atom `a` into the state file being written when `s` is its stream, else the error (pl-qlf.c)."
function PL_qlf_put_atom(ld::PL_local_data{T}, a::T, s::IOSTREAM)::Bool where {T}
    state = ld.qlf_write_state
    if state === nothing || s !== state.wicFd
        fatalError_noreturn(
            ld, "PL_qlf_put_atom() can only be used from a blob save function"
        )
    end
    putAtom(ld, state, _atom_word!(ld, a))
    return true
end

# PORT: pl-qlf.c PL_qlf_get_atom
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:4901-4921)
# DIVERGES: `ld` is an argument; the answer is the atom as a term, or nothing (upstream: a Bool and `*a`); `fatalError` never returns
# with upstream's text.
"Read an atom from the state file `s`; only valid from a blob load function, while `getBlob` has the read state set (pl-qlf.c)."
function PL_qlf_get_atom(ld::PL_local_data{T}, s::IOSTREAM)::Union{Nothing, T} where {T}
    state = ld.qlf_read_state
    if state === nothing || s !== state.wicFd
        fatalError_noreturn(
            ld,
            "PL_qlf_get_atom() can only be used from a blob load function (at index $(Stell(s)))"
        )
    end

    w = loadXR(ld, state)
    if !isAtomW(w)
        qlfError(ld, state, "Expected atom in QLF blob")
        return nothing
    end

    return _atom_value(ld, w)                           # *a = word2atom(w)
end

# PORT: pl-qlf.c PL_qlf_get_int64
# (pl-qlf.c:4924-4928)
# DIVERGES: returns `(ok, value)` in place of the out-pointer `ip`.
"Read a state-file integer: `(true if the stream has no error afterwards, the value)` (pl-qlf.c)."
function PL_qlf_get_int64(s::IOSTREAM)::Tuple{Bool, Int64}
    v = qlfGetInt64(s)
    return (Sferror(s) == 0, v)
end

# PORT: pl-qlf.c PL_qlf_get_int32
# (pl-qlf.c:4930-4934)
# DIVERGES: returns `(ok, value)` in place of the out-pointer `ip`.
"`PL_qlf_get_int64` of a C `int` (pl-qlf.c)."
function PL_qlf_get_int32(s::IOSTREAM)::Tuple{Bool, Int32}
    v = qlfGetInt32(s)
    return (Sferror(s) == 0, v)
end

# PORT: pl-qlf.c PL_qlf_get_uint32
# (pl-qlf.c:4936-4940)
# DIVERGES: returns `(ok, value)` in place of the out-pointer `ip`.
"Read a state-file unsigned integer: `(true if the stream has no error afterwards, the value)` (pl-qlf.c)."
function PL_qlf_get_uint32(s::IOSTREAM)::Tuple{Bool, UInt32}
    v = qlfGetUInt32(s)
    return (Sferror(s) == 0, v)
end

# PORT: pl-qlf.c PL_qlf_put_uint32
# (pl-qlf.c:4873-4877)
"Write `i` as a state-file unsigned integer; true if the stream has no error afterwards (pl-qlf.c)."
function PL_qlf_put_uint32(i::UInt32, s::IOSTREAM)::Bool
    qlfPutUInt32(i, s)
    return Sferror(s) == 0
end

# PORT: pl-qlf.c PL_qlf_get_double
# (pl-qlf.c:4942-4946)
# DIVERGES: returns `(ok, value)` in place of the out-pointer `fp`.
"Read a state-file double: `(true if the stream has no error afterwards, the value)` (pl-qlf.c)."
function PL_qlf_get_double(s::IOSTREAM)::Tuple{Bool, Float64}
    v = qlfGetDouble(nothing, s)                        # (the API function has no engine: the calling task's)
    return (Sferror(s) == 0, v)
end

# PORT: pl-qlf.c qlfCleanup
# (pl-qlf.c:4826-4857)
# DIVERGES: `GET_LD` is the argument `ld`; `PL_CHARS` of the file name is `PL_put_atom_chars`, the message `qlf(removed_after_error(File))` is built by
# `PL_cons_functor` (`PL_FUNCTOR_CHARS`); `remove_string` and `freeHeap` have nothing to release; `LD->qlf.getstr_buffer` is not kept (`qlfGetString` of the
# reader returns a Julia String). With no state open (the boot, LD2) the loop runs zero times.
"Remove the state files left half written (a warning each) and drop every state being written, the parent chain from the innermost (pl-qlf.c)."
function qlfCleanup(ld::PL_local_data{T})::Nothing where {T}
    while true
        state = ld.qlf_write_state
        state === nothing && break

        mk = state.mkWicFile
        if mk !== nothing
            inner = PL_new_term_ref(ld)
            msg = PL_new_term_ref(ld)
            name = PL_new_term_ref(ld)
            (
                PL_put_atom_chars(ld, name, codeunits(mk)) &&       # PL_CHARS, state->mkWicFile
                PL_cons_functor(
                    ld, inner, _err_functor(ld, :removed_after_error, 1), name
                ) && PL_cons_functor(ld, msg, _err_functor(ld, :qlf, 1), inner) &&
                printMessage(ld, :warning, msg)
            ) || PL_clear_exception(ld)
            RemoveFile(mk)
            state.mkWicFile = nothing
        end

        ld.qlf_write_state = state.parent
    end
    return nothing
end

# PORT: pl-qlf.c mp_cpsign
# (pl-qlf.c:1196-1199; `O_BIGNUM`)
"The limb count `mpsize` with the sign of the header size `hdrsize` (pl-qlf.c)."
mp_cpsign(hdrsize::Int, mpsize::Int)::Int = hdrsize >= 0 ? mpsize : -mpsize

# PORT: pl-qlf.c mpz_hdr_size
# (pl-qlf.c:1175-1189; `O_GMP`)
# DIVERGES: a Julia `BigInt` has no `_mp_size`/`_mp_alloc` to set: the limb count (what upstream stores in both) and the size in words
# are returned as a tuple. `sizeof(mp_limb_t)` and `sizeof(word)` are 8 (64-bit build).
"`(limpsize, wsize)`: the limbs and the words a header of `hdrsize` bytes stands for (pl-qlf.c)."
function mpz_hdr_size(hdrsize::Int)::Tuple{Int, Int}
    size = hdrsize >= 0 ? hdrsize : -hdrsize
    limpsize = (size + 8 - 1) ÷ 8
    wsize = (limpsize * 8 + 8 - 1) ÷ 8

    return (limpsize, wsize)
end

# ORIGINAL (QLFB6): the magnitude of the big-endian bytes `bytes`, the effect of `mpz_import(mpz, n, 1, 1, 1, 0, buf)` (most significant
# word first, one byte a word, big endian bytes, no nails).
"The non-negative integer the big-endian bytes `bytes` hold; zero bytes are 0."
function _qlf_mpz_magnitude(bytes::AbstractVector{UInt8})::BigInt
    isempty(bytes) && return BigInt(0)
    return parse(BigInt, bytes2hex(bytes); base=16)
end

# ORIGINAL: upstream's own function of this name in pl-qlf.c after our target (11.1.4, abf0a5006), taken with the repair it belongs to.
# SYNC: 11.1.4 abf0a5006
# DIVERGES: returns the size, `nothing` for false; upstream's second bound (the words a header can count) is above the first.
"Read the header size of a big integer; `nothing` if it is zero or cannot be the size of one (pl-qlf.c)."
function qlf_mp_size(fd::IOSTREAM)::Union{Nothing, Int}
    n = qlfGetInt64(fd)
    max_ = Int64(typemax(Int32)) * 8                        # INT_MAX*sizeof(mp_limb_t)
    (n == 0 || n < -max_ || n > max_) && return nothing
    return Int(n)
end

# PORT: pl-qlf.c qlf_mpz_load
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:1202-1249; `O_BIGNUM`)
# DIVERGES: the integer is returned as a `BigInt` where upstream builds its indirect on the buffer `buf` (the header word, the limb size
# with the sign of the header size `mp_cpsign`, the exponent of the `O_BF` build, the limbs padded to words): a Julia `BigInt` has no such
# layout, so `mpz_hdr_size`'s word count and `mp_cpsign` are not needed. What is read is upstream's: the header size as an Int64, then
# `ABS(hdrsize)` bytes by `Sfread`, most significant first; the sign is the header size's. `nothing` is false.
"Read an integer of a state file (its header size, with the sign, then the bytes of its magnitude, most significant first) (pl-qlf.c)."
function qlf_mpz_load(
    ld::PL_local_data{T}, fd::IOSTREAM
)::Union{Nothing, BigInt} where {T}
    hdrsize = qlf_mp_size(fd)
    hdrsize === nothing && return nothing
    nbytes = abs(hdrsize)
    cbuf = _qlf_malloc(nbytes)
    if cbuf === nothing
        PL_no_memory(ld)
        return nothing
    end
    (Sfread(cbuf, 1, nbytes, fd) == nbytes && cbuf[1] != 0x00) || return nothing

    mag = _qlf_mpz_magnitude(cbuf)
    return hdrsize >= 0 ? mag : -mag
end

# PORT: pl-qlf.c qlf_mpq_load
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:1251-1333; `O_BIGNUM`)
# DIVERGES: as `qlf_mpz_load`: the rational is a `Rational{BigInt}`, not a buffer of the two integers' limbs. Both header sizes are read
# first (numerator, then denominator), then the numerator's bytes, then the denominator's, as upstream's one `nbuf`/`dbuf` loop reads.
# A stored rational is canonical; `//` keeps it so (a zero denominator raises, upstream's is undefined).
"Read a rational of a state file: the two header sizes, the numerator's bytes, the denominator's bytes (pl-qlf.c)."
function qlf_mpq_load(
    ld::PL_local_data{T}, fd::IOSTREAM
)::Union{Nothing, Rational{BigInt}} where {T}
    num_hdrsize = qlf_mp_size(fd)
    num_hdrsize === nothing && return nothing
    den_hdrsize = qlf_mp_size(fd)
    (den_hdrsize === nothing || den_hdrsize < 0) && return nothing
    num_bytes = abs(num_hdrsize)
    den_bytes = den_hdrsize
    bytes = num_bytes + den_bytes
    nbuf = _qlf_malloc(bytes)
    if nbuf === nothing
        PL_no_memory(ld)
        return nothing
    end
    (
        Sfread(nbuf, 1, bytes, fd) == bytes && nbuf[1] != 0x00 &&
        nbuf[num_bytes + 1] != 0x00
    ) || return nothing

    num = _qlf_mpz_magnitude(view(nbuf, 1:num_bytes))
    den = _qlf_mpz_magnitude(view(nbuf, (num_bytes + 1):bytes))
    return (num_hdrsize >= 0 ? num : -num) // den
end

# PORT: pl-qlf.c BeginPredDefs as PL_predicates_from_wic
# DIVERGES: all 22 entries of the table, in upstream's order (pl-qlf.c:4953-4976), `'\$add_directive_wic'/1` `PL_FA_TRANSPARENT`, as the table's flags;
# since QLFB11 `'\$qlf_open'/1` and `'\$open_wic'/2` open a state and the eight write-side predicates write into it (the NULL-state branch is the
# boot's), so none is refused by name. `PRED_DEF` ors in `PL_FA_VARARGS`.
"pl-qlf.c's registration table (`BeginPredDefs(wic)`): the shells and the predicates that read or write a state file."
const PL_predicates_from_wic = (
    PL_extension("\$qlf_versions", 6, pl_qlf_versions6_va, PL_FA_VARARGS),
    PL_extension("\$qlf_is_compatible", 1, pl_qlf_is_compatible1_va, PL_FA_VARARGS),
    PL_extension("\$qlf_sources", 2, pl_qlf_sources2_va, PL_FA_VARARGS),
    PL_extension("\$file_hash", 2, pl_file_hash2_va, PL_FA_VARARGS),
    PL_extension("\$qlf_module", 2, pl_qlf_module2_va, PL_FA_VARARGS),
    PL_extension("\$qlf_load", 2, pl_qlf_load2_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),
    PL_extension(
        "\$add_directive_wic",
        1,
        pl_add_directive_wic1_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension("\$qlf_start_module", 1, pl_qlf_start_module1_va, PL_FA_VARARGS),
    PL_extension("\$qlf_start_sub_module", 1, pl_qlf_start_sub_module1_va, PL_FA_VARARGS),
    PL_extension("\$qlf_start_file", 1, pl_qlf_start_file1_va, PL_FA_VARARGS),
    PL_extension("\$qlf_current_source", 1, pl_qlf_current_source1_va, PL_FA_VARARGS),
    PL_extension("\$qlf_include", 5, pl_qlf_include5_va, PL_FA_VARARGS),
    PL_extension("\$qlf_dependency", 1, pl_qlf_dependency1_va, PL_FA_VARARGS),
    PL_extension("\$qlf_end_part", 0, pl_qlf_end_part0_va, PL_FA_VARARGS),
    PL_extension("\$qlf_open", 1, pl_qlf_open1_va, PL_FA_VARARGS),
    PL_extension("\$qlf_close", 0, pl_qlf_close0_va, PL_FA_VARARGS),
    PL_extension("\$qlf_assert_clause", 2, pl_qlf_assert_clause2_va, PL_FA_VARARGS),
    PL_extension("\$open_wic", 2, pl_open_wic2_va, PL_FA_VARARGS),
    PL_extension("\$close_wic", 0, pl_close_wic0_va, PL_FA_VARARGS),
    PL_extension("\$map_id", 2, pl_map_id2_va, PL_FA_VARARGS),
    PL_extension("\$unmap_id", 1, pl_unmap_id1_va, PL_FA_VARARGS),
    PL_extension("\$import_wic", 3, pl_import_wic3_va, PL_FA_VARARGS)
)

# ── the state file's primitives, the rest of the stream layer (pl-qlf.c:574-607, 697-706, 1860-1895, 2243-2405, 3170-3176) ────────────
# QLF2: the 4-byte big-endian integers of the part marks, the unsigned varint, the two string writers, the magic line, the
# zig-zag decoder, and the FNV-1a hash of a file's content. A C string is a byte sequence up to its first NUL; the Julia arguments
# are a `String` or a `Vector{UInt8}` and the bytes up to the first 0 are what upstream's `strlen` sees.

# PORT: pl-qlf.c STR_NOLEN
"The length argument of `qlfPutString`/`qlfPutStringW` that asks for `strlen`/`wcslen` of the text (pl-qlf.c)."
const STR_NOLEN = typemax(UInt)                     # ((size_t)-1)

# PORT: pl-qlf.c FNV1A_64_OFFSET
"The FNV-1a 64 bit offset basis: the hash of the empty content (pl-qlf.c)."
const FNV1A_64_OFFSET = UInt64(0xcbf29ce484222325)

# PORT: pl-qlf.c FNV1A_64_PRIME
"The FNV-1a 64 bit prime (pl-qlf.c)."
const FNV1A_64_PRIME = UInt64(0x00000100000001b3)

# ORIGINAL (QLF2): the bytes of a C string argument, up to (not including) its first NUL, as `strlen` and `for(; *s; s++)` see them.
function _qlf_cbytes(s::Union{String, Vector{UInt8}})::AbstractVector{UInt8}
    b = s isa String ? codeunits(s) : s
    z = findfirst(==(0x00), b)
    return z === nothing ? b : view(b, 1:(z - 1))
end

# PORT: pl-qlf.c zigzag_decode
# (pl-qlf.c:597-600)
"The signed integer that the unsigned `n` stands for in a state file: the inverse of `zigzag_encode` (pl-qlf.c)."
@inline zigzag_decode(n::UInt64)::Int64 = reinterpret(Int64, (n >> 1) ⊻ -(n & UInt64(1)))

# PORT: pl-qlf.c qlfGet4BytesInt
# SYNC: 11.1.4 f3321f88d
# (pl-qlf.c:696-706)
# DIVERGES: returns the value, `nothing` at the end of the stream, where upstream returns a Bool and sets `*vp`.
"Read a 4-byte big endian unsigned integer from `s`; `nothing` at the end of the stream (pl-qlf.c)."
function qlfGet4BytesInt(s::IOSTREAM)::Union{Nothing, UInt32}
    v = UInt32(0)
    for _ in 1:4
        c = Sgetc(s)
        c == EOF && return nothing                  # the stream ends inside the integer
        v = (v << 8) | (c % UInt32)
    end
    return v
end

# PORT: pl-qlf.c qlfPut4BytesInt
# SYNC: 11.1.4 f3321f88d
# (pl-qlf.c:2395-2400)
"Write the unsigned `v` to `fd` as 4 bytes, the most significant first; false when a byte could not be written (pl-qlf.c)."
function qlfPut4BytesInt(v::UInt32, fd::IOSTREAM)::Bool
    return Sputc(Int((v >> 24) & 0xff), fd) >= 0 &&
           Sputc(Int((v >> 16) & 0xff), fd) >= 0 &&
           Sputc(Int((v >> 8) & 0xff), fd) >= 0 &&
           Sputc(Int(v & 0xff), fd) >= 0
end

# PORT: pl-qlf.c qlfPutUInt32
# (pl-qlf.c:2371-2380)
# DIVERGES: `Sputc`'s result is ignored as in the C.
"Write the unsigned `i` to `fd` as a varint: 7 bits a byte, low group first, 0x80 on the last byte (pl-qlf.c)."
function qlfPutUInt32(i::UInt32, fd::IOSTREAM)::Nothing
    while true
        b = Int(i & 0x7f)
        i >>= 7
        i == 0 && (b |= 0x80)
        Sputc(b, fd)
        i == 0 && return nothing
    end
end

# PORT: pl-qlf.c qlfPutString
# (pl-qlf.c:2245-2258)
# DIVERGES: `s` is a `String` or a vector of bytes; `len == STR_NOLEN` is `strlen(s)`, the bytes up to the first NUL. `Sputc`'s result is
# ignored as in the C.
"Write the `len` bytes of `s` to `fd`, after their count as `qlfPutInt64` (pl-qlf.c); `STR_NOLEN`: up to the first NUL."
function qlfPutString(s::Union{String, Vector{UInt8}}, len::UInt, fd::IOSTREAM)::Nothing
    b = s isa String ? codeunits(s) : s
    if len == STR_NOLEN
        len = UInt(length(_qlf_cbytes(s)))
    end

    qlfPutInt64(reinterpret(Int64, len), fd)
    for i in 1:Int(len)
        Sputc(Int(b[i]), fd)
    end
    return nothing
end

# PORT: pl-qlf.c qlfPutStringW
# (pl-qlf.c:2266-2294)
# DIVERGES: `s` is a vector of `pl_wchar_t`s (32 bits, `SIZEOF_WCHAR_T == 4`: the length in code points is `len`, and `get_wchar` reads
# one character), `len == STR_NOLEN` is `wcslen(s)`. `Sputcode`'s result is ignored as in the C.
"Write the `len` wide characters of `s` to `fd`: their count, then their UTF-8 text; the stream's encoding is kept (pl-qlf.c)."
function qlfPutStringW(s::AbstractVector{UInt32}, len::UInt, fd::IOSTREAM)::Nothing
    oenc = fd.encoding
    if len == STR_NOLEN
        z = findfirst(==(UInt32(0)), s)
        len = UInt(z === nothing ? length(s) : z - 1)
    end

    qlfPutInt64(reinterpret(Int64, len), fd)
    fd.encoding = ENC_UTF8
    for i in 1:Int(len)
        Sputcode(Int(s[i]), fd)
    end
    fd.encoding = oenc
    return nothing
end

# PORT: pl-qlf.c getMagicString
# (pl-qlf.c:573-587)
# DIVERGES: `buf` is a byte vector of at least `maxlen` bytes, written as the C buffer is; the answer is `buf` or `nothing` (NULL).
"Read the NUL terminated magic line of the state file from `fd` into `buf`, at most `maxlen` bytes with the NUL; `nothing` if too long or at the end (pl-qlf.c)."
function getMagicString(
    fd::IOSTREAM, buf::Vector{UInt8}, maxlen::Int
)::Union{Nothing, Vector{UInt8}}
    s = 1
    while true
        maxlen -= 1
        maxlen >= 0 || break
        c = Sgetc(fd)
        buf[s] = c % UInt8                          # (char)c
        buf[s] == 0 && break
        c == EOF && return nothing
        s += 1
    end

    maxlen > 0 && return buf

    return nothing
end

# PORT: pl-qlf.c putMagic
# (pl-qlf.c:3169-3177)
# DIVERGES: `s` is a `String` or a vector of bytes; `Sputc`'s result is ignored as in the C.
"Write the C string `s` and its NUL to `fd` (pl-qlf.c). True."
function putMagic(s::Union{String, Vector{UInt8}}, fd::IOSTREAM)::Bool
    for c in _qlf_cbytes(s)
        Sputc(Int(c), fd)
    end
    Sputc(0, fd)                                    # EOS

    return true
end

# PORT: pl-qlf.c hashStreamContent
# (pl-qlf.c:1875-1889)
"The FNV-1a 64 bit hash of what is left to read of `s`; 0 if the stream has an error (pl-qlf.c)."
function hashStreamContent(s::IOSTREAM)::UInt64
    hash = FNV1A_64_OFFSET
    buf = Vector{UInt8}(undef, 4096)

    while true
        n = Sfread(buf, 1, 4096, s)
        n > 0 || break
        for i in 1:n
            hash ⊻= UInt64(buf[i])
            hash *= FNV1A_64_PRIME
        end
    end

    return Sferror(s) != 0 ? UInt64(0) : hash
end

# ── the flags of a predicate, a clause and a source file in the state file (pl-qlf.c:220-230, 2650-2656, 2875-2887, 3123-3142) ──────────

# PORT: pl-qlf.c PRED_SYSTEM
"State-file predicate flag: a system predicate (pl-qlf.c)."
const PRED_SYSTEM = UInt32(0x01)
# PORT: pl-qlf.c PRED_HIDE_CHILDS
"State-file predicate flag: hide the children of the predicate (pl-qlf.c)."
const PRED_HIDE_CHILDS = UInt32(0x02)
# PORT: pl-qlf.c PRED_DET
"State-file predicate flag: the determinism flag (pl-qlf.c)."
const PRED_DET = UInt32(0x04)
# PORT: pl-qlf.c PRED_MULTIFILE
"State-file predicate flag: multifile (pl-qlf.c)."
const PRED_MULTIFILE = UInt32(0x08)
# PORT: pl-qlf.c PRED_DYNAMIC
"State-file predicate flag: dynamic (pl-qlf.c)."
const PRED_DYNAMIC = UInt32(0x10)
# PORT: pl-qlf.c PRED_NON_TERMINAL
"State-file predicate flag: a DCG rule (pl-qlf.c)."
const PRED_NON_TERMINAL = UInt32(0x20)

# PORT: pl-qlf.c CLAUSE_UNIT_CLAUSE
"State-file clause flag: the clause has no body (pl-qlf.c)."
const CLAUSE_UNIT_CLAUSE = UInt32(0x01)
# PORT: pl-qlf.c CLAUSE_SSU_COMMIT
"State-file clause flag: a single sided unification clause that commits (pl-qlf.c)."
const CLAUSE_SSU_COMMIT = UInt32(0x02)
# PORT: pl-qlf.c CLAUSE_SSU_CHOICE
"State-file clause flag: a single sided unification clause that leaves a choice (pl-qlf.c)."
const CLAUSE_SSU_CHOICE = UInt32(0x04)
# PORT: pl-qlf.c CLAUSE_HEAD_TERMS
"State-file clause flag: the clause has head terms (pl-qlf.c)."
const CLAUSE_HEAD_TERMS = UInt32(0x08)
# PORT: pl-qlf.c CLAUSE_SHARED_SLOTS
"State-file clause flag: the clause has shared slots, its `shared_base` follows the flags (pl-qlf.c, target af9e2e7e)."
const CLAUSE_SHARED_SLOTS = UInt32(0x10)

# PORT: pl-qlf.c src_file_status
# (pl-qlf.c:2650-2656)
"The status letter of a source file in the state file: `s`/`u` a system/user file, `S`/`U` the same for a source that is not a file (pl-qlf.c)."
function src_file_status(f::SourceFile)::Int
    if f.isfile
        return f.system ? Int('s') : Int('u')
    else
        return f.system ? Int('S') : Int('U')
    end
end

# PORT: pl-qlf.c clauseFlags
# (pl-qlf.c:2875-2886)
"The state-file flags of `clause`, from its `UNIT_CLAUSE`, `SSU_COMMIT_CLAUSE`, `SSU_CHOICE_CLAUSE`, `CL_HEAD_TERMS` and `CL_SHARED_SLOTS` (pl-qlf.c)."
function clauseFlags(clause::Clause)::UInt32
    flags = UInt32(0)

    (clause.flags & UNIT_CLAUSE) != 0 && (flags |= CLAUSE_UNIT_CLAUSE)
    (clause.flags & SSU_COMMIT_CLAUSE) != 0 && (flags |= CLAUSE_SSU_COMMIT)
    (clause.flags & SSU_CHOICE_CLAUSE) != 0 && (flags |= CLAUSE_SSU_CHOICE)
    (clause.flags & CL_HEAD_TERMS) != 0 && (flags |= CLAUSE_HEAD_TERMS)
    (clause.flags & CL_SHARED_SLOTS) != 0 && (flags |= CLAUSE_SHARED_SLOTS)

    return flags
end

# PORT: pl-qlf.c predicateFlags
# (pl-qlf.c:3123-3142)
# DIVERGES: the class atom `sclass` is compared by `sym_key` with the atom `kernel` (`sclass == ATOM_kernel`).
"The state-file flags of the predicate `def` saved in the class `sclass`: a `kernel` predicate is a system one (pl-qlf.c)."
function predicateFlags(def::Definition{T}, sclass::T)::UInt32 where {T}
    flags = UInt32(0)

    if sym_key(sclass) == sym_key(mk_sym(T, :kernel))           # sclass == ATOM_kernel
        if (def.flags & P_LOCKED) != 0 && (def.flags & HIDE_CHILDS) == 0
            return PRED_SYSTEM
        end
        return PRED_SYSTEM | PRED_HIDE_CHILDS
    end

    (def.flags & P_LOCKED) != 0 && (flags |= PRED_SYSTEM)
    (def.flags & HIDE_CHILDS) != 0 && (flags |= PRED_HIDE_CHILDS)
    (def.flags & P_DET) != 0 && (flags |= PRED_DET)
    (def.flags & P_MULTIFILE) != 0 && (flags |= PRED_MULTIFILE)
    (def.flags & P_DYNAMIC) != 0 && (flags |= PRED_DYNAMIC)
    (def.flags & P_NON_TERMINAL) != 0 && (flags |= PRED_NON_TERMINAL)

    return flags
end

# The state of the writer and the reader (`wic_state`, `qlf_state`, `xr_table`, `source_mark`, `path_translated`, `freeMapping`) moved to
# src/pl-global.jl (QLFB11): the local data holds `LD->qlf.write_state`, so the types come before it. Nothing else changed.

# PORT: pl-qlf.c addClauseWic
# (pl-qlf.c:3222-3238)
# DIVERGES: with no state file `compileFile` calls the `Nothing` method; `source_line_no` is `ld.read_source.position.lineno`, `ATOM_development` is `:development`;
# `GET_LD` is the argument `ld`.
"Assert the clause `term` read from `file` at the end of its predicate and save it in the state file `state` (pl-qlf.c)."
function addClauseWic(
    gd::PL_global_data{T}, ld::PL_local_data{T}, state::wic_state{T}, term::term_t, file::T
)::Bool where {T}
    loc = sourceloc{T}(file, ld.read_source.position.lineno)   # loc.file = file; loc.line = source_line_no

    clause = assert_term!(gd, ld, term, 0, CL_END, file, loc, 0, 0)
    if clause !== nothing
        openPredicateWic(ld, state, clause.predicate, mk_sym(T, :development))
        saveWicClause(ld, state, clause)
        return true
    end

    _qlf_Sdprintf!(ld, "Failed to compile: ")
    _qlf_keep_term!(ld, term)
    pl_write(ld, term)                              # to the current output, as upstream
    _qlf_Sdprintf!(ld, "\n")
    return false
end

# PORT: pl-qlf.c addDirectiveWic
# (pl-qlf.c:3241-3250)
# DIVERGES: `GET_LD` is the argument `ld` (first, as for every function of the file that reads the local data); `source_line_no` is
# `ld.read_source.position.lineno`. With no state file `compileFile` calls the `Nothing` method.
"Record the directive `term` in the state file `state`: the open predicate's `X`, `D`, the source line and the term (`saveQlfTerm`) (pl-qlf.c)."
function addDirectiveWic(
    ld::PL_local_data{T}, state::wic_state{T}, term::term_t
)::Bool where {T}
    fd = state.wicFd::IOSTREAM

    closePredicateWic(state)
    Sputc(Int('D'), fd)
    qlfPutInt64(Int64(ld.read_source.position.lineno), fd)

    return saveQlfTerm(ld, state, term)
end

# PORT: pl-qlf.c importWic
# (pl-qlf.c:3256-3272)
# DIVERGES: `GET_LD` is the argument `ld`; `atomToImportStrength` takes the term type; the `DEBUG(MSG_QLF_IMPORT, ...)` line is left out;
# `assert(flags >= 0)` is `@assert`.
"Record the import of `proc` with the strength `strength` (`weak` or `strong`) in the state file: `I`, the procedure, the strength's flag (pl-qlf.c)."
function importWic(
    ld::PL_local_data{T}, state::wic_state{T}, proc::Procedure{T}, strength::T
)::Bool where {T}
    flags = atomToImportStrength(T, strength)
    @assert flags >= 0
    closePredicateWic(state)

    Sputc(Int('I'), state.wicFd::IOSTREAM)
    saveXRProc(ld, state, proc)
    qlfPutInt64(Int64(flags), state.wicFd::IOSTREAM)

    return true
end

# ── the QLF header: versions and compatibility (pl-qlf.c:573-636, 3329-3355, 3498-3578, 3648-3680, 3802-3816, 3914-3932) ──

# PORT: pl-qlf.c saveMagic
# (pl-qlf.c:232)
"The magic string a saved state starts with (the file stores it NUL terminated)."
const saveMagic = "SWI-Prolog state (www.swi-prolog.org)\n"

# PORT: pl-qlf.c qlfMagic
# (pl-qlf.c:233)
"The magic string a QLF file starts with (the file stores it NUL terminated)."
const qlfMagic = "SWI-Prolog .qlf file\n"

# PORT: pl-vmi.h VM_SIGNATURE
# DIVERGES: upstream's `VM_SIGNATURE` is generated by mkvmi.c (a MurmurHash of pl-vmi.def's synopsis, vmi-metadata.h); the
# kernel's VM is a subset with another code-word layout and no pl-vmi.def, so the constant is the value mkvmi.c writes for
# pl-vmi.c of V10.1.21 (for 10.1.20 the same program writes 0xe5ee110c, the current signature its swipl answers in
# `'$qlf_versions'/6`): the info predicates read a file written by that version, and swipl 11.1.0 (af9e2e7e) answers the same number.
# A file holds the pin's instruction numbers and labels, not our code words (`_pin_kernel_op`, `resolve_rlabel`), so `'$qlf_load'/2` reads such a file too.
"The VM signature a QLF file must carry to be compatible, as an unsigned 32-bit integer (V10.1.21: 0x8f19cc89)."
const VM_SIGNATURE = 0x8f19cc89

# PORT: pl-qlf.c Qgetc
# (pl-qlf.c:62-68; the non-O_DEBUG branch: `Snpgetc`, no position recording)
@inline Qgetc(s::IOSTREAM)::Int = Snpgetc(s)

# ORIGINAL: upstream's own function of this name in pl-qlf.c after our target (11.1.4, abf0a5006), taken with the repair it belongs to.
# SYNC: 11.1.4 abf0a5006
"Record a short or invalid read on `s`, keeping an error the stream already holds; 0 (pl-qlf.c)."
function qlfReadError(s::IOSTREAM)::Int
    Sferror(s) == 0 && Sseterr(s, SIO_FERR, "Invalid or truncated QLF data")
    return 0
end

# ORIGINAL (S13UPFIX8C): C's `malloc` of a length read from a file answers NULL; a Julia vector throws.
"A byte vector of `len` bytes, or `nothing` if it cannot be allocated."
function _qlf_malloc(len::Int)::Union{Nothing, Vector{UInt8}}
    try
        return Vector{UInt8}(undef, len)
    catch e
        e isa OutOfMemoryError || e isa ArgumentError || rethrow()
        return nothing
    end
end

# PORT: pl-qlf.c qlfGetInt64
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:602-630)
# DIVERGES: the debug output is dropped.
"A zig-zag, 7-bits-per-byte (little end first, the last byte has bit 0x80 set) integer from `s` (pl-qlf.c)."
function qlfGetInt64(s::IOSTREAM)::Int64
    c = Qgetc(s)
    c == EOF && return Int64(qlfReadError(s))

    if (c & 0x80) != 0
        return zigzag_decode(UInt64(c & 0x7f))
    else
        v = UInt64(c & 0x7f)
        shift = 7

        while true
            c = Qgetc(s)

            (c == EOF || (shift == 63 && c != 0x81)) && return Int64(qlfReadError(s))
            if (c & 0x80) != 0
                l = UInt64(c & 0x7f)
                v |= l << shift
                return zigzag_decode(v)
            else
                b = UInt64(c)
                v |= b << shift
                shift += 7
            end
        end
    end
end

# PORT: pl-qlf.c qlfGetInt32
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:632-637)
"`qlfGetInt64` as a C `int`: the low 32 bits, signed; a value outside `int` and `unsigned int` is a read error (pl-qlf.c)."
function qlfGetInt32(s::IOSTREAM)::Int32
    val = qlfGetInt64(s)
    # The VM signature can be an unsigned 32-bit bit pattern.
    (val < typemin(Int32) || val > typemax(UInt32)) && return Int32(qlfReadError(s))
    return val % Int32
end

# PORT: pl-qlf.c qlfGetString
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:446-488)
# DIVERGES: the bytes come back as a `Vector{UInt8}`, their count is its length (upstream: `LD->qlf.getstr_buffer` and
# `*length`); `want_length` is `length != NULL`, which picks the bound: `globalStackLimit()` in BYTES (`ld.stacks_limit` is in
# words, 8 bytes each) for a saved term's string, `PATH_MAX` for a file name; `nothing` is NULL. A short read is recorded on
# the stream (`qlfReadError`).
"Read a length (`qlfGetInt64`) and that many bytes from `s`; `nothing` if the length is above the bound `want_length` picks (pl-qlf.c)."
function qlfGetString(
    ld::PL_local_data{T}, s::IOSTREAM, want_length::Bool
)::Union{Nothing, Vector{UInt8}} where {T}
    n = qlfGetInt64(s)
    if n < 0
        qlfReadError(s)
        return nothing
    end
    Sferror(s) != 0 && return nothing
    n > (want_length ? Int(ld.stacks_limit) * 8 : PATH_MAX) && return nothing

    buf = _qlf_malloc(Int(n))
    if buf === nothing
        PL_no_memory(ld)
        return nothing
    end
    if Sfread(buf, 1, Int(n), s) != n
        qlfReadError(s)
        return nothing
    end

    return buf
end

# PORT: pl-qlf.c qlfGetStringW
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:496-523)
# DIVERGES: returns the code points as a `Vector{UInt32}` (upstream: a `Buffer` of `wchar_t`, `SIZEOF_WCHAR_T == 4`: the
# `utf16_encode` branch is the 2-byte build's).
"Read a length and that many UTF-8 encoded code points from `s`, as `PL_qlf_putStringW` wrote them (pl-qlf.c)."
function qlfGetStringW(ld::PL_local_data, s::IOSTREAM)::Vector{UInt32}
    len = qlfGetInt64(s)
    oenc = s.encoding
    out = UInt32[]

    if len < 0 || len > typemax(Int) ÷ 2                    # SIZE_MAX/sizeof(wchar_t)
        qlfReadError(s)
        return out
    end

    s.encoding = ENC_UTF8
    try
        i = 0
        while i < len
            c = Sgetcode(s)
            if c < 0
                qlfReadError(s)
                break
            end
            push!(out, c % UInt32)
            i += 1
        end
    finally
        s.encoding = oenc
    end

    return out
end

# ORIGINAL: upstream's own function of this name in pl-qlf.c after our target (11.1.4, abf0a5006), taken with the repair it belongs to.
# SYNC: 11.1.4 abf0a5006
"The bytes of an unsigned varint after its first, `v`, when that is not the only one; a short or too long one is a read error (pl-qlf.c)."
function qlfGetUInt32Tail(fd::IOSTREAM, v::UInt32)::UInt32
    v > 0x7f && return qlfReadError(fd) % UInt32            # the end of the file is 0xffffffff
    for shift in 7:7:28
        c = Qgetc(fd)
        (c == EOF || (shift == 28 && (c < 0x80 || c > 0x8f))) &&
            return qlfReadError(fd) % UInt32
        v |= (c % UInt32 & 0x7f) << shift
        (c & 0x80) != 0 && return v
    end
    return qlfReadError(fd) % UInt32
end

# PORT: pl-qlf.c qlfGetUInt32
# SYNC: 11.1.4 abf0a5006
"Read an unsigned varint from `fd`: 7 bits a byte, low group first, 0x80 on the last byte (pl-qlf.c)."
@inline function qlfGetUInt32(fd::IOSTREAM)::UInt32
    c = Qgetc(fd)
    return c >= 0x80 ? UInt32(c - 0x80) : qlfGetUInt32Tail(fd, c % UInt32)
end

# PORT: pl-qlf.c qlfGetDouble
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:675-692)
# DIVERGES: the byte order is the little endian one (`double_byte_order` = 0..7); `ld` is an argument the function no longer
# uses; a read error answers 0.0 (upstream: `return qlfReadError(fd)`, the int 0); the debug output is dropped.
"A double of eight bytes, the least significant first (pl-qlf.c)."
function qlfGetDouble(ld::Union{Nothing, PL_local_data}, fd::IOSTREAM)::Float64
    bits = UInt64(0)

    for i in 0:7
        c = Qgetc(fd)
        if c == EOF
            return Float64(qlfReadError(fd))
        end
        bits |= UInt64(c & 0xff) << (8 * i)
    end

    return reinterpret(Float64, bits)
end

# PORT: pl-qlf.c qlfError
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:3329-3355)
# DIVERGES: the message is formatted by the caller.
"Raise `error(qlf_format_error(File, Message), _)`, `File` the state's file; false (pl-qlf.c)."
function qlfError(ld::PL_local_data{T}, state::wic_state, message::String)::Bool where {T}
    state.read_error = true
    ld.exception_term != 0 && return false                  # PL_exception(0)
    fd = state.wicFd
    if fd !== nothing && fd.exception !== nothing
        reportStreamError(ld, fd)
        return false
    end
    wf = state.wicFile
    name = if wf === nothing && fd !== nothing
        fileNameStream(_query_gd(ld), fd)
    else
        nothing
    end
    file = wf === nothing ? "<unknown>" : wf
    fn = PL_new_term_ref(ld)
    fn == 0 && return false
    ok = if name === nothing
        PL_unify_chars(ld, fn, PL_ATOM | Int(REP_FN), -1, codeunits(file))
    else
        PL_put_atom(ld, fn, name)
    end
    ok || return false
    msg = _err_atom(ld, mk_sym(T, Symbol(message)))
    qf = _message_term(ld, :qlf_format_error, fn, msg)
    ex = PL_new_term_ref(ld)
    any_ = PL_new_term_ref(ld)                      # PL_VARIABLE
    (qf == 0 || ex == 0 || any_ == 0) && return false
    PL_cons_functor(ld, ex, _err_functor(ld, :error, 2), qf, any_)
    return PL_raise_exception(ld, ex)
end

# PORT: pl-qlf.c qlfVersion
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:3802-3816)
# DIVERGES: returns the file's version, or `nothing` after raising the `qlf_format_error` (upstream: a Bool and `*vp`).
"Verify the magic string and read the file version (pl-qlf.c)."
function qlfVersion(
    ld::PL_local_data{T}, state::wic_state, exp_magic::String
)::Union{Nothing, Int} where {T}
    s = state.wicFd::IOSTREAM
    mbuf = Vector{UInt8}(undef, 100)                        # char mbuf[100]
    magic = getMagicString(s, mbuf, 100)

    if magic === nothing || String(_qlf_cbytes(magic)) != exp_magic
        qlfError(ld, state, "Not a $exp_magic")
        return nothing
    end

    version = Int(qlfGetInt32(s))
    if Sferror(s) != 0
        qlfError(ld, state, "Invalid QLF version")
        return nothing
    end
    return version
end

# PORT: pl-qlf.c qlfIsCompatible
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:3914-3932)
"Verify the version and VM signature of a QLF file whose magic is `magic`; else raise `qlf_format_error` (pl-qlf.c)."
function qlfIsCompatible(
    ld::PL_local_data{T}, state::wic_state, magic::String
)::Bool where {T}
    lversion = qlfVersion(ld, state, magic)
    lversion === nothing && return false
    if lversion < PL_QLF_LOADVERSION
        return qlfError(
            ld, state, "incompatible version (file: $lversion, Prolog: $PL_QLF_VERSION)"
        )
    end
    state.saved_version = lversion

    vm_signature = qlfGetInt32(state.wicFd::IOSTREAM)
    Sferror(state.wicFd::IOSTREAM) != 0 &&
        return qlfError(ld, state, "Invalid QLF VM signature")
    if vm_signature != reinterpret(Int32, VM_SIGNATURE)     # (int)VM_SIGNATURE
        return qlfError(
            ld,
            state,
            "incompatible VM-signature (file: 0x$(string(reinterpret(UInt32, vm_signature); base=16)); " *
            "Prolog: 0x$(string(VM_SIGNATURE; base=16)))"
        )
    end

    return true
end

# PORT: pl-qlf.c open_qlf_file
# (pl-qlf.c:3498-3530)
# DIVERGES: returns the stream, or `nothing` (upstream: a Bool and `*sp`): after raising the file error, or, for an IRI, when
# the hook fails (no error of its own here, as upstream).
"Open the QLF file `file` for reading in binary, without position recording (pl-qlf.c)."
function open_qlf_file(
    ld::PL_local_data{T}, file::String
)::Union{Nothing, IOSTREAM} where {T}
    if file_name_is_iri(file) != 0
        s = iri_hook(ld, file, IRI_OPEN, 0, mk_sym(T, :read))::Union{Nothing, IOSTREAM}
        s === nothing && return nothing
        s.encoding = ENC_OCTET
        s.flags &= ~SIO_TEXT
        return s
    end
    s, errno = Sopen_file(file, "rbr")
    s !== nothing && return s
    f = PL_new_term_ref(ld)
    PL_put_atom_chars(ld, f, codeunits(file))       # the bytes of the file name, one character each
    PL_error(
        ld, "", 0, MSG_ERRNO, ERR_FILE_OPERATION, mk_sym(T, :open), mk_sym(T, :source_sink),
        f, errno
    )
    return nothing
end

# PORT: pl-qlf.c PATH_ISDIR
# (pl-qlf.c:424)
"`pushPathTranslation` flag: the load name is a directory, not a file."
const PATH_ISDIR = 1

# PORT: pl-qlf.c pushPathTranslation
# (pl-qlf.c:3818-3869)
# DIVERGES: the new state is a `qlf_state{T}` linked through `previous`; the strings are cut at the end of the common tail as the C
# buffers are, on `Vector{UInt8}` copies; `PL_representation_error("max_path_length")` is `PL_error(ERR_REPRESENTATION, max_path_length)`;
# `store_string` is a plain copy; a `DirName` that fails (NULL) is the same representation error.
"Read the path the QLF file was saved from and push the translation to the directory it is loaded from, if it moved (pl-qlf.c)."
function pushPathTranslation(
    ld::PL_local_data{T}, state::wic_state{T}, absloadname::Union{Nothing, String},
    flags::Int
)::Bool where {T}
    new = qlf_state{T}("", "", false, nothing, state.load_state)
    state.load_state = new

    raw = qlfGetString(ld, state.wicFd::IOSTREAM, false)
    raw === nothing && return qlfError(ld, state, "bad string")
    abssavename = String(copy(raw))

    if absloadname !== nothing && absloadname != abssavename
        if ncodeunits(abssavename) + 1 > PATH_MAX || ncodeunits(absloadname) + 1 > PATH_MAX
            return PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))
        end

        new.has_moved = true

        if (flags & PATH_ISDIR) != 0
            l = Vector{UInt8}(codeunits(absloadname))
            sv = Vector{UInt8}(codeunits(abssavename))
        else
            dl = DirName(absloadname)
            ds = DirName(abssavename)
            if dl === nothing || ds === nothing
                return PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :max_path_length))
            end
            l = Vector{UInt8}(codeunits(dl))
            sv = Vector{UInt8}(codeunits(ds))
        end
        le = length(l)
        se = length(sv)
        while le > 0 && se > 0 && l[le] == sv[se]               # le[-1] == se[-1]
            if l[le] == UInt8('/')
                resize!(l, le)                                  # *le = EOS
                resize!(sv, se)                                 # *se = EOS
            end
            le -= 1
            se -= 1
        end

        new.load_dir = String(l)
        new.save_dir = String(sv)
    end

    return true
end

# PORT: pl-qlf.c popPathTranslation
# (pl-qlf.c:3871-3912)
# DIVERGES: `$translated_source/2` is found with `lookupProcedure` (upstream: `_PL_predicate` with the cached
# `GD->procedures.dtranslated_source2`); the translated paths are Julia strings (upstream: atoms),
# so there is no reference to give back.
"Pop the path translation; tell `'\$translated_source'/2` each path that was rewritten, newest first (pl-qlf.c)."
function popPathTranslation(ld::PL_local_data{T}, state::wic_state{T})::Nothing where {T}
    old = state.load_state
    old === nothing && return nothing
    state.load_state = old.previous

    if old.has_moved
        tr = old.translated
        if tr !== nothing
            gd = _query_gd(ld)
            fid = PL_open_foreign_frame(ld)
            av = PL_new_term_refs(ld, 2)
            pred = lookupProcedure(
                mk_sym(T, Symbol("\$translated_source")), 2, MODULE_system(gd)
            )

            while tr !== nothing
                n = tr.next
                PL_put_atom(ld, av, tr.from)
                PL_put_atom(ld, av + 1, tr.to)

                if !PL_call_predicate(gd, ld, nothing, PL_Q_NORMAL, pred, av)
                    _qlf_Sdprintf!(ld, "\$translated_source/2 failed~n")
                end
                tr = n
            end

            PL_discard_foreign_frame(ld, fid)
        end
    end

    return nothing
end

# ORIGINAL: `file_name_to_atom(path)` for a name of a QLF file, which must give an atom.
"The atom of the filename bytes `path` by the locale; of the bytes as they are if it cannot decode them."
function _qlf_file_name_atom(::Type{T}, path::String)::T where {T}
    return something(_file_name_atom(T, path), mk_sym(T, Symbol(path)))
end

# PORT: pl-qlf.c qlfFixSourcePath
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:1782-1835)
# DIVERGES: a name whose bytes the locale does not decode is the atom of the bytes as they are (`_qlf_file_name_atom`), where
# upstream's `file_name_to_atom` answers 0 and the load goes on with that. The prefix and the tail
# are cut on bytes as the C `strprefix` and `&raw[lensave]` are.
"The path `raw` as read from the QLF file, moved to where the file is loaded from and canonicalised; a rewrite is recorded (pl-qlf.c)."
function qlfFixSourcePath(
    ld::PL_local_data{T}, state::wic_state{T}, raw::String
)::Union{Nothing, T} where {T}
    ls = state.load_state::qlf_state{T}

    if ls.has_moved && startswith(raw, ls.save_dir)
        lensave = ncodeunits(ls.save_dir)
        tail = String(Vector{UInt8}(codeunits(raw))[(lensave + 1):end])

        if ncodeunits(ls.load_dir) + 1 + ncodeunits(tail) + 1 > PATH_MAX
            qlfError(ld, state, "Path name too long: $raw")
            return nothing
        end
        buf = ls.load_dir * tail
    else
        if ncodeunits(raw) + 1 > PATH_MAX
            qlfError(ld, state, "Path name too long: $raw")
            return nothing
        end
        buf = raw
    end

    canonical = canonicalisePath(ld, buf)
    if canonical === nothing
        qlfError(ld, state, "Path name too long: $buf")
        return nothing
    end
    translated = _qlf_file_name_atom(T, canonical)      # file_name_to_atom(canonical)

    if raw != canonical
        ls.translated = path_translated{T}(
            ls.translated, _qlf_file_name_atom(T, raw), translated
        )
    end

    return translated
end

# PORT: pl-qlf.c loadFileName
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:1837-1853)
# DIVERGES: the debug output (`MSG_QLF_PATH`) is left out.
"Read a source file name from the QLF file and translate it, as an atom (pl-qlf.c)."
function loadFileName(
    ld::PL_local_data{T}, state::wic_state{T}
)::Union{Nothing, T} where {T}
    str = qlfGetString(ld, state.wicFd::IOSTREAM, false)
    if str === nothing
        qlfError(ld, state, "Invalid QLF file name")
        return nothing
    end
    return qlfFixSourcePath(ld, state, String(copy(str)))
end

# PORT: pl-qlf.c qlfLoadFileHash
# (pl-qlf.c:1927-1933)
"The content hash of a source file, which follows its name in the QLF file since version 72; else 0 (pl-qlf.c)."
function qlfLoadFileHash(state::wic_state)::UInt64
    if state.saved_version >= 72
        return reinterpret(UInt64, qlfGetInt64(state.wicFd::IOSTREAM))
    end

    return UInt64(0)
end

# PORT: pl-qlf.c qlfSourceInfo
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:3360-3395)
# DIVERGES: `OsError()` is `strerror` of the stream's `io_errno`; the functor is made from its name (`_err_functor`).
"Read the source entry at `offset` and add `source(File, Hash)`, `include(File, Hash)` or `dependency(File, Hash)` to the open list `list` (pl-qlf.c)."
function qlfSourceInfo(
    ld::PL_local_data{T}, state::wic_state{T}, offset::Int, list::term_t
)::Bool where {T}
    s = state.wicFd::IOSTREAM
    head = PL_new_term_ref(ld)
    tmp = PL_new_term_ref(ld)

    if Sseek64(s, Int64(offset), SIO_SEEK_SET) != 0
        return qlfError(
            ld, state, "seek to $offset failed: " * Base.Libc.strerror(s.io_errno)
        )
    end
    c = Sgetc(s)
    if c == Int('F')
        type = :source
    elseif c == Int('L')
        type = :include
    elseif c == Int('D')
        type = :dependency
    else
        return qlfError(ld, state, "No file at offset $offset")
    end
    fname = loadFileName(ld, state)             # the hash follows the name in
    hash = qlfLoadFileHash(state)               # every one of the three
    (fname === nothing || Sferror(s) != 0) &&
        return qlfError(ld, state, "Invalid QLF source mark")

    av = PL_new_term_refs(ld, 2)
    rc = (
        PL_put_atom(ld, av, fname) &&
        PL_put_uint64(ld, av + 1, hash) &&
        PL_cons_functor_v(ld, tmp, _err_functor(ld, type, 2), av) &&
        PL_unify_list(ld, list, head, list) &&
        PL_unify(ld, head, tmp)
    )
    PL_reset_term_refs(ld, head)
    return rc
end

# ORIGINAL (QLFB): the `files0` block of upstream's `qlfInfo` (pl-qlf.c:3587-3623), split out so `qlfInfo` pops the translation after it;
# SYNC: 11.1.4 f3321f88d
# `Sseek` is `Sseek64`; `qlfstart` is a `Vector{Int}`, a negative
# entry gives a negative offset that `Sseek64` refuses; `-4 * (nqlf + 1)` is an `Int64`; `OsError()` is `strerror` of the stream's
# `io_errno`; the `DEBUG(MSG_QLF_SECTION)` output is left out.
"Read the index at the end of the QLF file and add each source entry to the open list `files0` (pl-qlf.c)."
function qlfFilesInfo(
    ld::PL_local_data{T}, state::wic_state{T}, files0::term_t
)::Bool where {T}
    s = state.wicFd::IOSTREAM
    files = PL_copy_term_ref(ld, files0)

    if Sseek64(s, Int64(-4), SIO_SEEK_END) < 0                  # 4 bytes of PutInt32()
        qlfError(ld, state, "seek to index failed: " * Base.Libc.strerror(s.io_errno))
        return false
    end
    index = Stell64(s)
    n = qlfGet4BytesInt(s)
    if n === nothing || n > typemax(Int32) % UInt32 || index < 4 * Int64(n)
        qlfError(ld, state, "invalid source mark count")
        return false
    end
    nqlf = Int(n)
    index -= 4 * Int64(nqlf)
    if Sseek64(s, index, SIO_SEEK_SET) < 0
        qlfError(ld, state, "seek to files failed: " * Base.Libc.strerror(s.io_errno))
        return false
    end

    qlfstart = Vector{Int}(undef, nqlf)
    for i in 1:nqlf
        v = qlfGet4BytesInt(s)
        if v === nothing || Int64(v) >= index
            qlfError(ld, state, "invalid source mark")
            return false
        end
        qlfstart[i] = Int(v)
    end

    for i in 1:nqlf
        qlfSourceInfo(ld, state, qlfstart[i], files) || return false
    end

    return PL_unify_nil(ld, files)
end

# ORIGINAL (QLFB): upstream tests the term reference `files0` for 0 (none); a term reference 0 is valid here, so the caller of
# `'\$qlf_sources'/2` sets this flag instead.
"`qlfInfo` flag: unify the list of the source files the file records (`'\$qlf_sources'/2`)."
const Q_FILES = 0x02

# ORIGINAL (QLFB): upstream tests the term reference `minfo` for 0 (none), as it does `files0`; the caller of `'\$qlf_module'/2` sets this
# flag and passes the term reference.
"`qlfInfo` flag: unify the dict of the principal module the file defines (`'\$qlf_module'/2`)."
const Q_MODULE = 0x04

# PORT: pl-qlf.c Q_VERSION
# (pl-qlf.c:3532)
"`qlfInfo` flag: unify the version information (`'\$qlf_versions'/6`) instead of checking compatibility."
const Q_VERSION = 0x01

# PORT: pl-qlf.c qlfInfo
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:3532-3631)
# DIVERGES: `minfo` is the LAST argument (default 0) and, like `files0`, is used only when its flag (`Q_MODULE`, `Q_FILES`) is set (a term
# reference 0 is valid here; the other term references are 0 for "not used"). The `files0` block is `qlfFilesInfo`. The goto `out` is
# the nesting of `proceed`; the translation is popped when it was asked for, as upstream, even if the push failed.
"Open the QLF file `file`; with `Q_VERSION` unify the version information, else check compatibility; with `Q_MODULE` unify the module dict, with `Q_FILES` list the sources; close it (pl-qlf.c)."
function qlfInfo(
    ld::PL_local_data{T}, file::String, cversion::term_t, minload::term_t, fversion::term_t,
    csig::term_t, fsig::term_t, files0::term_t, flags::Int, minfo::term_t=0
)::Bool where {T}
    state = wic_state{T}(file)
    s = open_qlf_file(ld, file)
    s === nothing && return false
    state.wicFd = s

    rval = false
    ok = false
    if (flags & Q_VERSION) != 0
        # Current system QLF versions
        if PL_unify_integer(ld, cversion, PL_QLF_VERSION) &&
            PL_unify_integer(ld, minload, PL_QLF_LOADVERSION) &&
            PL_unify_int64(ld, csig, Int(VM_SIGNATURE))     # (unsigned int)VM_SIGNATURE
            lversion = qlfVersion(ld, state, qlfMagic)
            if lversion !== nothing && PL_unify_integer(ld, fversion, lversion)
                vm_signature = qlfGetInt32(s)
                if Sferror(s) != 0
                    qlfError(ld, state, "Invalid QLF VM signature")
                else
                    ok = PL_unify_int64(ld, fsig, Int(reinterpret(UInt32, vm_signature)))
                end
            end
        end
    else
        ok = qlfIsCompatible(ld, state, qlfMagic)
    end

    files = (flags & Q_FILES) != 0
    module_ = (flags & Q_MODULE) != 0
    if ok
        proceed = true
        if module_ || files                                 # if ( minfo || files0 )
            proceed = pushPathTranslation(ld, state, file, 0)
        end
        if proceed && module_                               # if ( minfo )
            pushXrIdTable(state)
            proceed = qlfModuleInfo(ld, state, minfo)
            popXrIdTable(ld, state)
        end
        if proceed
            rval = files ? qlfFilesInfo(ld, state, files0) : true
        end
    end

    (module_ || files) && popPathTranslation(ld, state)     # if ( minfo || files0 )
    Sclose(s, ld)
    return rval
end

# PORT: pl-qlf.c lookupXrId
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:393-400)
# DIVERGES: the id is looked up in `state.XR`'s blocks as `xr_table` describes; `DEBUG(CHK_SECURE, assert(t->blocks[idx]))` is a
# `TypeAssert` (the block exists or the lookup raises).
"The word of the XR id `id` in the table of `state` (pl-qlf.c); ids start at 1."
function lookupXrId(ld::PL_local_data, state::wic_state, id::UInt32)::UInt64
    t = state.XR::xr_table
    idx = MSB(id)
    blk = t.blocks[idx + 1]
    if blk === nothing
        qlfError(ld, state, "Undeclared QLF symbol $id")
        return UInt64(0)
    end

    return idx < 3 ? blk[Int(id)] : blk[Int(id) - (1 << idx) + 1]
end

# ── the XR reader of the state file (QLFB4-2; pl-qlf.c:349-417, 526-570, 710-905), written against QLF2A's `xr_table` ─────────────────
# An XR value is a `word` (`UInt64`), as upstream's: an atom or a functor word, a number or a string as the global stack holds it (`_word_of!`),
# or a pointer. A pointer has no address here: it is the key `_xr_pointer_key` (the writer's own), the object is kept in `xr_table.pointers`.

# ORIGINAL (QLFB): upstream's `ptr2word(p)` of an XR entry (a module, a procedure, a source file, a blob type); NULL is the word 0.
"The word of the object `p` in the XR table of `state` (`nothing`: the word 0); the object is kept in the table."
function _xr_ptr2word(state::wic_state, p)::UInt64
    p === nothing && return UInt64(0)
    key = _xr_pointer_key(p)
    (state.XR::xr_table).pointers[key] = p
    return key
end

# ORIGINAL (QLFB): upstream's `word2ptr(type, w)` of an XR entry; the word 0 is NULL (`nothing`). A word that no entry of the table made is a bug.
"The object the pointer word `w` stands for in the XR table of `state`, `nothing` for 0."
function _xr_word2ptr(state::wic_state, w::UInt64)
    w == 0 && return nothing
    return (state.XR::xr_table).pointers[w]
end

# ORIGINAL (QLFB): `word2ptr(type, w)` is a C cast to the pointer type `type`; the table holds `Any`, so the reader that knows the kind
# of the entry names it here and the answer has that concrete type (a `module_t{T}`, a `Procedure{T}`, a `SourceFile{T}`, a `PL_blob_t`).
"The object of the pointer word `w` as a `P` (pl-qlf.c `word2ptr(P, w)`): `nothing` for 0; an entry of another type is a bug (a Julia `TypeError`)."
function _xr_word2ptr(
    ::Type{P}, state::wic_state, w::UInt64
)::Union{Nothing, P} where {P}
    w == 0 && return nothing
    return (state.XR::xr_table).pointers[w]::P
end

# PORT: pl-qlf.c qlfLoadError
# SYNC: 11.1.4 abf0a5006
"Raise the format error of a record that cannot be read, at the present offset; false (pl-qlf.c)."
qlfLoadError(ld::PL_local_data, state::wic_state)::Bool =
    qlfError(ld, state, "Invalid QLF record at $(Stell64(state.wicFd::IOSTREAM))")

# PORT: pl-qlf.c pushXrIdTable
# (pl-qlf.c:349-358)
# DIVERGES: the table is made by `xr_table(previous)` (`memset` 0, `t->id = 0`, `INIT_DYN_ARRAY`, `t->previous = state->XR`).
"Push a new, empty XR table on `state` (pl-qlf.c)."
function pushXrIdTable(state::wic_state)::Nothing
    state.XR = xr_table(state.XR)
    return nothing
end

# PORT: pl-qlf.c popXrIdTable
# (pl-qlf.c:361-389)
# DIVERGES: `ld` is an argument (its atom table); the blocks are not freed (the table is dropped).
"Pop the XR table of `state`: the table below it is the table again, and the reference of every atom entry is given back (pl-qlf.c)."
function popXrIdTable(ld::PL_local_data, state::wic_state)::Nothing
    t = state.XR::xr_table
    state.XR = t.previous                                   # pop the stack

    for w in t.preallocated
        isAtomW(w) && PL_unregister_atom(ld.atoms, w, ld)
    end
    id = 7
    for idx in 3:(XR_BLOCKS - 1)
        p = t.blocks[idx + 1]
        p === nothing && break
        for w in p
            id < t.id || break
            isAtomW(w) && PL_unregister_atom(ld.atoms, w, ld)
            id += 1
        end
    end
    return nothing
end

# PORT: pl-qlf.c storeXrId
# (pl-qlf.c:403-417)
# DIVERGES: the block `idx` is a `Vector{UInt64}` of `1<<idx` words with the id `1<<idx` at the place 1 (`lookupXrId`); the blocks 0..2
# are `xr_table.preallocated`, already there. `allocHeapOrHalt` is `zeros`.
"Store the word `value` as the XR entry `id` of the current table of `state` (pl-qlf.c)."
function storeXrId(state::wic_state, id::UInt32, value::UInt64)::Nothing
    t = state.XR::xr_table
    idx = MSB(id)

    if t.blocks[idx + 1] === nothing
        bs = 1 << idx
        t.blocks[idx + 1] = zeros(UInt64, bs)
    end
    blk = t.blocks[idx + 1]::Vector{UInt64}

    if idx < 3
        blk[Int(id)] = value
    else
        blk[Int(id) - (1 << idx) + 1] = value
    end
    return nothing
end

# ORIGINAL (QLFB): the symbol of the text atom of `w` for the engine's database, as `_atom_word!` records it: every atom word that is read
# back as a term (`_atom_value`) has one. `getAtom` makes its atom in the table (`lookupAtom`), not through a symbol; a text with the
# character 0 is escaped in the symbol (`_sym_of_text`), and only text atoms are recorded here: `getBlob` records the others
# (`_fli_blob_symbol!`).
"Record the symbol of the text atom `w`, whose text is the characters `codes` (ISO Latin-1 bytes or code points), unless it has one."
function _qlf_record_atom!(
    ld::PL_local_data{T}, w::UInt64, codes::Union{Vector{UInt8}, Vector{UInt32}}
)::Nothing where {T}
    i = indexAtom(w)
    atomSymbol(ld.atom_symbols, i) === nothing || return nothing
    setAtomSymbol!(
        ld.atom_symbols, i, mk_sym(T, _sym_of_text(String(Char[Char(c) for c in codes])))
    )
    return nothing
end

# PORT: pl-qlf.c getAtom
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:525-559)
# DIVERGES: `ld` is an argument (`GET_LD`: its atom table); `type` is `nothing` for NULL; the buffer is a vector (`buf[1024]` or
# `allocHeapOrHalt`); the atom's symbol is recorded for a text atom (`_qlf_record_atom!`).
# DIVERGES: for a type with an `acquire` hook (with no `load` hook that is `record_blob`) this raises a Julia `error` after the bytes are read:
# a record reference has no saved form here; reading one raises. So `lookupBlob` runs no `acquire` from here: the other types that are read
# here (`text_atom`, `reserved_symbol`) have none.
"Read the length and the bytes of an atom from `fd` and look it up as a text atom, or as a blob of `type` (pl-qlf.c)."
function getAtom(
    ld::PL_local_data{T}, state::wic_state{T}, type::Union{Nothing, PL_blob_t}
)::UInt64 where {T}
    fd = state.wicFd::IOSTREAM
    n = qlfGetInt64(fd)
    if n < 0 || Sferror(fd) != 0
        qlfError(ld, state, "Invalid QLF atom size")
        return UInt64(0)
    end
    len = Int(n)
    tmp = _qlf_malloc(len)
    if tmp === nothing
        PL_no_memory(ld)
        return UInt64(0)
    end
    if Sfread(tmp, 1, len, fd) != len
        qlfError(ld, state, "Truncated QLF atom")
        return UInt64(0)
    end

    if type !== nothing
        type.acquire === nothing ||
            error("A blob of type $(type.name) has no saved form here: it cannot be read")
        a, _ = lookupBlob(ld.atoms, tmp, len, type, nothing, ld)
    else
        a = lookupAtom(ld.atoms, tmp, len, ld)
    end
    (type === nothing || type == text_atom) && _qlf_record_atom!(ld, a, tmp)

    return a
end

# PORT: pl-qlf.c getBlobType
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:562-570)
# DIVERGES: `PL_find_blob_type` finds a registration of the engine's database; the type is its `type` field, `nothing` is NULL;
"Read the name of a blob type from `fd` and find the registered type of that name (pl-qlf.c); `nothing` if there is none."
function getBlobType(ld::PL_local_data, fd::IOSTREAM)::Union{Nothing, PL_blob_t}
    name = qlfGetString(ld, fd, false)
    if name === nothing
        return nothing
    end
    reg = PL_find_blob_type(ld.atoms, String(copy(name)))

    return reg === nothing ? nothing : reg.type
end

# PORT: pl-qlf.c getBlob
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:890-907)
# DIVERGES: `ld` is an argument; the `load` hook takes it first and is called through `Base.invokelatest` (a function held in a field);
# a NULL type is a Julia `error`; `read_state` is reset by a `finally`, as a Julia `error` of the hook can be caught (upstream's ends the process).
# The atom, of whatever type and by a hook or by `getAtom`, gets its symbol recorded here (`_fli_blob_symbol!`): the clause's operand is
# made of the symbol (`_atom_value`). A hook's 0 is returned as it is.
"Read a blob (an atom of a type other than plain text) from the state file: its type entry, then its data, by the type's `load` hook when it has one (pl-qlf.c)."
function getBlob(ld::PL_local_data{T}, state::wic_state{T})::UInt64 where {T}
    tw = loadXR(ld, state)
    tw == 0 && return UInt64(0)
    type = _xr_word2ptr(PL_blob_t, state, tw)::PL_blob_t
    fd = state.wicFd::IOSTREAM

    load = type.load
    if load !== nothing
        save = ld.qlf_read_state
        ld.qlf_read_state = state
        a = try
            Base.invokelatest(load, ld, fd)::UInt64         # (*type->load)(state->wicFd)
        finally
            ld.qlf_read_state = save
        end
        a == 0 && return a
        _fli_blob_symbol!(ld, a)
        return a
    else
        a = getAtom(ld, state, type)
        a == 0 && return a
        type == text_atom || _fli_blob_symbol!(ld, a)
        return a
    end
end

# PORT: pl-qlf.c loadXR
# (pl-qlf.c:710-714)
"Load one XR entry: read its code and `loadXRc` it (pl-qlf.c)."
function loadXR(ld::PL_local_data, state::wic_state)::UInt64
    return loadXRc(ld, state, Qgetc(state.wicFd::IOSTREAM))
end

# ORIGINAL (S13UPFIX8C): `word2atom(loadXR(state))` with C's `!name` test: the word 0 of a failed read is `nothing`.
"The atom of the next XR entry, or `nothing` if it could not be read."
function _qlf_xr_atom(
    ld::PL_local_data{T}, state::wic_state{T}
)::Union{Nothing, T} where {T}
    w = loadXR(ld, state)
    return w == 0 ? nothing : _atom_value(ld, w)
end

# PORT: pl-qlf.c loadXRc
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:722-889)
# DIVERGES: `ld` is an argument; a pointer (blob type, module, procedure, source file) is `_xr_ptr2word`'s key; an atom is `getAtom`'s
# word, a functor `lookupFunctorDef`'s, a number or a string its word on the global stack (`_word_of!`: `put_int64`, `put_double`,
# `globalString`, `globalWString`; the NaN is the canonical one as `PL_put_float`'s; no float-flag check of `put_double`); a procedure
# is looked up by the name (the atom's symbol) and arity of its functor word; a string of bytes is ISO Latin-1 text and one of
# code points the text of those; the `XR_STRING` bound failure raises the stack
# overflow and returns 0 as upstream.
"Load the XR entry of the code `c` (already read) from the state file and return its word; new entries are stored under the next id (pl-qlf.c)."
function loadXRc(ld::PL_local_data{T}, state::wic_state{T}, c::Int)::UInt64 where {T}
    fd = state.wicFd::IOSTREAM
    t = state.XR::xr_table
    xr = UInt64(0)
    id = UInt32(0)                                          # make gcc happy!

    if c == XR_REF
        xrid = qlfGetUInt32(fd)
        if xrid == 0 || xrid > t.id || Sferror(fd) != 0
            qlfLoadError(ld, state)
            return UInt64(0)
        end
        return lookupXrId(ld, state, xrid)
    elseif c == XR_NIL
        return ld.atom_nil_w                                # ATOM_nil: the text atom '[]' with --traditional
    elseif c == XR_CONS
        return ATOM_dot
    elseif c == XR_ATOM
        id = (t.id += UInt32(1))
        xr = getAtom(ld, state, nothing)
        xr == 0 && return UInt64(0)
    elseif c == XR_BLOB
        id = (t.id += UInt32(1))
        xr = getBlob(ld, state)
        if xr == 0 || Sferror(fd) != 0
            xr != 0 && isAtomW(xr) && PL_unregister_atom(ld.atoms, xr, ld)
            qlfError(ld, state, "Cannot load QLF blob")
            return UInt64(0)
        end
    elseif c == XR_BLOB_TYPE
        id = (t.id += UInt32(1))
        bt = getBlobType(ld, fd)
        if bt === nothing
            qlfLoadError(ld, state)
            return UInt64(0)
        end
        xr = _xr_ptr2word(state, bt)
    elseif c == XR_FUNCTOR
        id = (t.id += UInt32(1))
        name = loadXR(ld, state)                            # word2atom(loadXR(state))
        arity = name == 0 ? Int64(-1) : qlfGetInt64(fd)
        if name == 0 || arity < 0 || arity > typemax(Int32) || Sferror(fd) != 0
            qlfError(ld, state, "Invalid QLF functor")
            return UInt64(0)
        end
        xr = lookupFunctorDef(ld.functors, name, arity)
    elseif c == XR_PRED
        id = (t.id += UInt32(1))
        f = loadXR(ld, state)                               # word2functor(loadXR(state))
        ok = isFunctor(f) && arityFunctor(ld.functors, f) <= MAXARITY
        mw = ok ? loadXR(ld, state) : UInt64(0)
        if mw == 0
            qlfError(ld, state, "Invalid QLF procedure")
            return UInt64(0)
        end
        m = _xr_word2ptr(module_t{T}, state, mw)::module_t{T}
        pname = _atom_value(ld, nameFunctor(ld.functors, f))
        xr = _xr_ptr2word(state, lookupProcedure(pname, arityFunctor(ld.functors, f), m))
    elseif c == XR_MODULE
        id = (t.id += UInt32(1))
        name = _qlf_xr_atom(ld, state)                      # word2atom(loadXR(state))
        name === nothing && return UInt64(0)
        xr = _xr_ptr2word(state, lookupModule(_query_gd(ld), name))
    elseif c == XR_INT
        i = qlfGetInt64(fd)
        Sferror(fd) != 0 && return UInt64(0)
        return _word_of!(ld, mk_gnd(T, i))                  # put_int64(&w, i)
    elseif c == XR_FLOAT
        f = qlfGetDouble(ld, fd)
        Sferror(fd) != 0 && return UInt64(0)
        isnan(f) && (f = PL_nan())
        return _word_of!(ld, mk_gnd(T, f))                  # put_double(&w, f)
    elseif c == XR_STRING
        s = qlfGetString(ld, fd, true)
        if s !== nothing
            return _word_of!(ld, mk_gnd(T, String(Char[Char(b) for b in s])))   # globalString(len, s)
        else
            if Sferror(fd) != 0
                qlfLoadError(ld, state)
                return UInt64(0)
            end
            raiseStackOverflow(ld, GLOBAL_OVERFLOW)
            return UInt64(0)
        end
    elseif c == XR_STRING_UTF8
        cps = qlfGetStringW(ld, fd)
        Sferror(fd) != 0 && return UInt64(0)
        return _word_of!(ld, mk_gnd(T, String(Char[Char(cp) for cp in cps])))   # globalWString(...)
    elseif c == XR_FILE
        id = (t.id += UInt32(1))
        c2 = Qgetc(fd)

        if c2 == Int('u') || c2 == Int('s') || c2 == Int('U') || c2 == Int('S')
            name = _qlf_xr_atom(ld, state)                  # word2atom(loadXR(state))
            time = qlfGetDouble(ld, fd)
            if name === nothing || Sferror(fd) != 0
                qlfError(ld, state, "Invalid QLF source reference")
                return UInt64(0)
            end
            path = qlfFixSourcePath(ld, state, sym_text(name))
            if path === nothing
                qlfError(ld, state, "Invalid QLF source path")
                return UInt64(0)
            end
            sf = lookupSourceFile(_query_gd(ld), path, true)::SourceFile{T}

            if sf.mtime == 0.0
                sf.mtime = time
                sf.system = (c2 == Int('s') || c2 == Int('S'))
                sf.isfile = (c2 == Int('s') || c2 == Int('u'))
            end
            sf.count += 1
            xr = _xr_ptr2word(state, sf)                    # do not release sf; part of state
        elseif c2 == Int('-')
            xr = UInt64(0)
        else
            qlfError(ld, state, "Invalid QLF source file tag $c2")
            return UInt64(0)
        end
    elseif c == XR_NULL
        return UInt64(0)
    else
        qlfError(ld, state, "Illegal QLF symbol tag $c")
        return UInt64(0)
    end

    storeXrId(state, id, xr)

    return xr
end

# PORT: pl-qlf.c qlfLoadSource
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:1936-1952)
# DIVERGES: the fields of the `struct sourceFile` the caller gets by pointer are returned as `(name, mtime, system, isfile)`; the
# `memset` of the rest is the caller's (nothing else is read).
"Read a source entry (name, hash, mtime, type) from the state file: `(name, mtime, system, isfile)` (pl-qlf.c)."
function qlfLoadSource(
    ld::PL_local_data{T}, state::wic_state{T}
)::Union{Nothing, Tuple{T, Float64, Bool, Bool}} where {T}
    fd = state.wicFd::IOSTREAM
    fname = loadFileName(ld, state)
    fname === nothing && return nothing
    qlfLoadFileHash(state)
    time = qlfGetDouble(ld, fd)
    ftype = Qgetc(fd)
    if Sferror(fd) != 0 || !(ftype in (Int('u'), Int('s'), Int('U'), Int('S')))
        qlfError(ld, state, "Invalid QLF source record")
        return nothing
    end

    return (
        fname,
        time,
        ftype == Int('s') || ftype == Int('S'),
        ftype == Int('s') || ftype == Int('u')
    )
end

# PORT: pl-qlf.c loadInclude
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:2155-2203)
# DIVERGES: the `DEBUG` output is left out; `PL_unify_term` of `system:'\$included'(Path, Line, File, Time)` is the unifications of its
# arguments in order, one `PL_unify_*` each; `loc` is a `sourceloc{T}` and `assert_term` is `assert_term!` (the clause asserted with
# the file `owner`, its result dropped as upstream drops it).
"Read one include entry of the state file; unless `skip`, assert its `'\$included'/4` fact (pl-qlf.c)."
function loadInclude(ld::PL_local_data{T}, state::wic_state{T}, skip::Bool)::Bool where {T}
    fd = state.wicFd::IOSTREAM
    fid = PL_open_foreign_frame(ld)
    t = PL_new_term_ref(ld)

    if state.saved_version >= 70
        fn = loadFileName(ld, state)
        qlfLoadFileHash(state)
        owner = loadFileName(ld, state)
        pn = loadFileName(ld, state)
        line = qlfGetInt32(fd)
        time = qlfGetDouble(ld, fd)
    else
        owner = _qlf_xr_atom(ld, state)                     # word2atom(loadXR(state))
        pn = _qlf_xr_atom(ld, state)
        line = qlfGetInt32(fd)
        fn = _qlf_xr_atom(ld, state)
        time = qlfGetDouble(ld, fd)
    end

    if owner === nothing || pn === nothing || fn === nothing || Sferror(fd) != 0
        PL_discard_foreign_frame(ld, fid)
        return qlfError(ld, state, "Invalid QLF include")
    end

    if !skip
        a = PL_new_term_ref(ld)
        b = PL_new_term_ref(ld)

        PL_unify_functor(ld, t, mk_sym(T, :(:)), 2) &&
        _PL_get_arg(ld, 1, t, a) && PL_unify_atom(ld, a, mk_sym(T, :system)) &&
        _PL_get_arg(ld, 2, t, a) &&
        PL_unify_functor(ld, a, mk_sym(T, Symbol("\$included")), 4) &&
        _PL_get_arg(ld, 1, a, b) && PL_unify_atom(ld, b, pn) &&
        _PL_get_arg(ld, 2, a, b) && PL_unify_integer(ld, b, Int(line)) &&
        _PL_get_arg(ld, 3, a, b) && PL_unify_atom(ld, b, fn) &&
        _PL_get_arg(ld, 4, a, b) && PL_unify_float(ld, b, time) || return false

        loc = sourceloc{T}(pn, Int(line))
        assert_term!(_query_gd(ld), ld, t, 0, CL_END, owner, loc, 0, 0)
    end

    PL_discard_foreign_frame(ld, fid)
    return true
end

# PORT: pl-qlf.c qlfLoadIncludes
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:2206-2227)
# DIVERGES: where the halt seam returns, `qlfLoadError` ends the loop, which upstream's never needs.
"Load the `{'L' <include>}` entries up to the `'Q'` that ends them; with `skip` they are only read (pl-qlf.c)."
function qlfLoadIncludes(
    ld::PL_local_data{T}, state::wic_state{T}, skip::Bool
)::Bool where {T}
    fd = state.wicFd::IOSTREAM

    while true
        c = Qgetc(fd)

        if c == Int('Q')
            return true
        elseif c == Int('I') || c == Int('L')               # 'I': load version 68 files
            loadInclude(ld, state, skip) || return false
            continue
        else
            return qlfLoadError(ld, state)
        end
    end
end

# ORIGINAL (QLFB): upstream's `unify_functor(head, f, GP_NAMEARITY)` of a functor WORD `f` (pl-comp.c takes a `Definition` here): `head` is
# unified with `Name/Arity`.
"Unify term reference `t` with `Name/Arity` of the functor word `f` (what pl-comp.c `unify_functor` does with `GP_NAMEARITY`)."
function _qlf_unify_name_arity(ld::PL_local_data{T}, t::term_t, f::UInt64)::Bool where {T}
    PL_unify_functor(ld, t, mk_sym(T, :/), 2) || return false
    a = PL_new_term_ref(ld)
    return _PL_get_arg(ld, 1, t, a) &&
           PL_unify_atom(ld, a, _atom_value(ld, nameFunctor(ld.functors, f))) &&
           _PL_get_arg(ld, 2, t, a) &&
           PL_unify_integer(ld, a, Int(arityFunctor(ld.functors, f)))
end

# PORT: pl-qlf.c qlfModuleInfo
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:3410-3497)
# DIVERGES: the tag `ATOM_dyndict` is the symbol `#` (its text, pl-atom `A dyndict "#"`), the keys `mkeys` are the symbols
# `module`, `class`, `exports`, `file`; `PL_new_term_refs` cannot fail here; no `PL_unregister_atom` of a file's name (none is taken: it is a term value); a `'F'` file entry's
# line is read and dropped as upstream does. The caller pushes and pops the XR table.
"Read the module header of the state file (after its includes) and unify `minfo` with the dict `#{module:, class:, exports:, file:}`; false if the file defines none (pl-qlf.c)."
function qlfModuleInfo(
    ld::PL_local_data{T}, state::wic_state{T}, minfo::term_t
)::Bool where {T}
    fd = state.wicFd::IOSTREAM
    mkeys = T[mk_sym(T, :module), mk_sym(T, :class), mk_sym(T, :exports), mk_sym(T, :file)]

    qlfLoadIncludes(ld, state, true) || return false        # Skip {'L' <include>}

    c0 = Qgetc(fd)
    if c0 == Int('M')
        mname = _qlf_xr_atom(ld, state)                     # word2atom(loadXR(state))
        c = Qgetc(fd)
        mname === nothing && return false
        av = PL_new_term_refs(ld, 4)                        # dict keys
        exports = av + 2                                    # export list
        head = PL_new_term_ref(ld)                          # tmp for building exports
        extail = PL_copy_term_ref(ld, exports)              # tail of exports
        dlen = 3                                            # #used dict keys

        PL_unify_atom(ld, av, mname)                        # XR atoms are owned by the XR table

        # deal with the source
        if c == Int('-')
            # no source
        elseif c == Int('F')
            sf = qlfLoadSource(ld, state)
            sf === nothing && return false
            PL_unify_atom(ld, av + 3, sf[1]) || return false
            dlen += 1
            qlfGetInt32(fd)                                 # int line
        else
            return qlfLoadError(ld, state)
        end

        # deal with the properties
        while true
            p = Qgetc(fd)
            if p == Int('C')                                # module class
                class = _qlf_xr_atom(ld, state)
                (class !== nothing && PL_unify_atom(ld, av + 1, class)) || return false
                continue
            elseif p == Int('S')                            # super
                loadXR(ld, state) == 0 && return false
                continue
            elseif p == Int('E')
                f = loadXR(ld, state)

                if isFunctor(f) && PL_unify_list(ld, extail, head, extail) &&
                    _qlf_unify_name_arity(ld, head, f)
                    continue
                end
                return false
            elseif p == Int('X')
                break
            else
                return qlfLoadError(ld, state)
            end
        end
        PL_unify_nil(ld, extail) || return false

        rc =
            PL_put_dict(ld, head, mk_sym(T, Symbol("#")), dlen, mkeys, av) &&
            PL_unify(ld, minfo, head)
        PL_reset_term_refs(ld, av)
        return rc
    elseif c0 == Int('F')
        return false
    else
        return qlfLoadError(ld, state)
    end
end

# ── the load side's statements (QLFB5; pl-qlf.c:914-1172, 1407-1421, 1771-1779, 1907-1935, 1954-2152) ─────────────────────────────────
# An XR value is a word (see `loadXRc`): an atom word is its atom, a number or string word its value.

# ORIGINAL (QLFB5): upstream's `PL_unify_atomic(term, w)` takes the word the XR reader made; here `PL_unify_atomic` takes the atomic TERM, so
# the word is turned back into the term it stands for (`_atom_value` for an atom word, `_value_term` for a number or a string).
"The atomic term the XR word `w` stands for (an atom word is its atom, a number or string word its value)."
function _qlf_atomic_term(ld::PL_local_data{T}, w::UInt64)::T where {T}
    return isAtomW(w) ? _atom_value(ld, w) : _value_term(ld, w)
end

# PORT: pl-qlf.c do_load_qlf_term
# (pl-qlf.c:914-961)
# DIVERGES: `vars` is a `Vector{term_t}` indexed from 1 (`vars[id+1]`), 0 is NULL; `PL_new_term_ref` cannot fail; the functor word `f`
# gives its name and arity to `PL_unify_functor`; `PL_unify_atomic(term, w)` takes the term of the word (`_qlf_atomic_term`).
"Load the term in the state file into `term`: `v <id>` a variable of the term (the first is `term`, a later one unified), `t <functor> <args>` a compound, anything else an atomic XR entry (pl-qlf.c)."
function do_load_qlf_term(
    ld::PL_local_data{T}, state::wic_state{T}, vars::Vector{term_t}, term::term_t
)::Bool where {T}
    fd = state.wicFd::IOSTREAM
    c = Qgetc(fd)

    if c == Int('v')
        id = Int(qlfGetInt32(fd))

        # SYNC: 10.1.21 8358437b6: a damaged file names a variable the term does not have
        0 <= id < length(vars) || return qlfLoadError(ld, state)
        if vars[id + 1] != 0
            return PL_unify(ld, term, vars[id + 1])
        else
            vars[id + 1] = PL_new_term_ref(ld)
            PL_put_term(ld, vars[id + 1], term)
            return true
        end
    elseif c == Int('t')
        f = loadXR(ld, state)                               # (functor_t)loadXR(state)
        f == 0 && return false
        c2 = PL_new_term_ref(ld)
        name = _atom_value(ld, nameFunctor(ld.functors, f))
        arity = Int(arityFunctor(ld.functors, f))

        if PL_unify_functor(ld, term, name, arity)
            for n in 1:arity
                _PL_get_arg(ld, n, term, c2)
                do_load_qlf_term(ld, state, vars, c2) || return false
            end

            return true
        end

        return false
    else
        w = loadXRc(ld, state, c)
        w != 0 && return PL_unify_atomic(ld, term, _qlf_atomic_term(ld, w))

        return false
    end
end

# PORT: pl-qlf.c loadQlfTerm
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:963-990)
# DIVERGES: `vars` is a vector (upstream: `alloca` and `memset`), `NULL` for no variables is the empty vector; the `DEBUG` output is left
# out.
"Read a term from the state file into `term`: its variable count, then `do_load_qlf_term`; dicts are sorted (pl-qlf.c)."
function loadQlfTerm(
    ld::PL_local_data{T}, state::wic_state{T}, term::term_t
)::Bool where {T}
    fd = state.wicFd::IOSTREAM
    nvars = Int(qlfGetInt32(fd))
    (nvars < 0 || Sferror(fd) != 0) && return qlfLoadError(ld, state)   # SYNC: 10.1.21 8358437b6
    vars = nvars != 0 ? fill(term_t(0), nvars) : term_t[]

    PL_put_variable(ld, term)
    rc = do_load_qlf_term(ld, state, vars, term)
    rc && resortDictsInTerm(ld, term)

    return rc
end

# PORT: pl-qlf.c loadPredicateFlags
# SYNC: 11.1.4 5453fa9b5
# (pl-qlf.c:1152-1172)
"Read the predicate flags of the state file and, unless `skip`, set the definition's flags they stand for (pl-qlf.c)."
function loadPredicateFlags(
    ld::PL_local_data{T}, state::wic_state{T}, def::Definition{T}, skip::Bool
)::Nothing where {T}
    flags = qlfGetUInt32(state.wicFd::IOSTREAM)

    if !skip
        lflags = UInt64(0)

        (flags & PRED_SYSTEM) != 0 && (lflags |= P_LOCKED)
        (flags & PRED_HIDE_CHILDS) != 0 && (lflags |= HIDE_CHILDS)
        (flags & PRED_DET) != 0 && (lflags |= P_DET)
        (flags & PRED_NON_TERMINAL) != 0 && (lflags |= P_NON_TERMINAL)
        if hasClausesDefinition(_query_gd(ld), def) === nothing
            # As dynamic/1, do not undo an earlier '$notransact'/1 declaration.
            if (flags & PRED_DYNAMIC) != 0 && (def.flags & P_DYNAMIC) == 0
                lflags |= P_DYNAMIC | P_TRANSACT
            end
            (flags & PRED_MULTIFILE) != 0 && (lflags |= P_MULTIFILE)
        end

        set(def, lflags)
    end

    return nothing
end

# PORT: pl-qlf.c loadClauseFlags
# (pl-qlf.c:1407-1421)
"Read the clause flags of the state file and, unless `skip`, make them the clause's flags; with `CLAUSE_SHARED_SLOTS` read its `shared_base` too (pl-qlf.c)."
function loadClauseFlags(state::wic_state, cl::Clause, skip::Bool)::Nothing
    flags = qlfGetUInt32(state.wicFd::IOSTREAM)

    if !skip
        lflags = UInt32(0)

        (flags & CLAUSE_UNIT_CLAUSE) != 0 && (lflags |= UNIT_CLAUSE)
        (flags & CLAUSE_SSU_COMMIT) != 0 && (lflags |= SSU_COMMIT_CLAUSE)
        (flags & CLAUSE_SSU_CHOICE) != 0 && (lflags |= SSU_CHOICE_CLAUSE)
        (flags & CLAUSE_HEAD_TERMS) != 0 && (lflags |= CL_HEAD_TERMS)
        (flags & CLAUSE_SHARED_SLOTS) != 0 && (lflags |= CL_SHARED_SLOTS)

        cl.flags = lflags
    end
    if (flags & CLAUSE_SHARED_SLOTS) != 0
        base = clsize_t(qlfGetUInt32(state.wicFd::IOSTREAM))    # read even when skipping: it is in the file

        skip || (cl.shared_base = base)
    end

    return nothing
end

# ── the instruction numbers of a state file (pl-vmi.c, pl-qlf.c:1424-1745) ──────────────────────────────────────────────────────
# DIVERGES (audit D-0408 item 2, the QLF step's own row; D-1004 Q1 taken as recommended): a state file holds the PIN's instruction numbers
# (the order of the 239 `VMI()` lines of pl-vmi.c at V10.1.21, `D_BREAK` = 0, `I_HIGHEST` = 239), `encode(op)` upstream's identity on this
# build. The kernel's table (`_CODE_TABLE`) is in its own order, so the loader names the pin's instruction by `_PIN_VMI_NAMES` and finds the
# kernel's opcode of that name.

# ORIGINAL (QLFB6b): the names of the 239 `VMI()` lines of pl-vmi.c (V10.1.21) in file order: the index in this tuple (from 0) is the op of a state file.
const _PIN_VMI_NAMES = (
    :D_BREAK, :I_NOP, :H_ATOM, :H_SMALLINT, :H_PTRINT, :H_SMALLINTW, :H_NIL, :H_FLOAT,
    :H_MPZ, :H_MPQ,
    :H_STRING, :H_VOID, :H_VOID_N,
    :H_VAR, :H_FIRSTVAR, :H_FUNCTOR, :H_RFUNCTOR, :H_LIST, :H_RLIST, :H_POP, :H_LIST_FF,
    :B_ATOM, :B_SMALLINT, :B_PTRINT, :B_SMALLINTW,
    :B_NIL, :B_FLOAT, :B_MPZ, :B_MPQ, :B_STRING, :B_ARGVAR, :B_VAR0, :B_VAR1, :B_VAR2,
    :B_VAR, :B_UNIFY_FIRSTVAR, :B_UNIFY_VAR,
    :B_UNIFY_EXIT, :B_UNIFY_FF, :B_UNIFY_VF, :B_UNIFY_FV, :B_UNIFY_VV, :B_UNIFY_FC,
    :B_UNIFY_VC, :B_EQ_VV, :B_EQ_VC, :B_NEQ_VV,
    :B_NEQ_VC, :B_ARG_CF, :B_ARG_VF, :B_ARGFIRSTVAR, :B_FIRSTVAR, :B_VOID, :B_FUNCTOR,
    :B_RFUNCTOR, :B_LIST, :B_RLIST, :B_POP,
    :I_CHP, :I_SSU_CHOICE, :I_SSU_COMMIT, :I_ENTER, :I_CONTEXT, :I_CALL, :I_DEPART,
    :I_DEPARTATM, :I_DEPARTM, :I_EXIT,
    :I_EXITFACT, :I_EXITQUERY, :I_YIELD, :L_NOLCO, :L_VAR, :L_VOID, :L_ATOM, :L_NIL,
    :L_SMALLINT, :L_SMALLINTW, :I_LCALL,
    :I_TCALL, :I_DET, :I_CUT, :C_JMP, :C_OR, :C_SOFTIFTHEN, :C_IFTHEN, :C_DET, :C_DETTRUE,
    :C_DETFALSE, :C_NOT, :C_IFTHENELSE,
    :C_FASTCOND, :C_FASTCUT, :C_VAR, :C_VAR_N, :C_LSCUT, :C_LCUT, :I_CUTCHP, :C_SCUT,
    :C_LCUTIFTHEN, :C_CUT, :C_SOFTIF,
    :C_SOFTCUT, :C_END, :C_FAIL, :I_FAIL, :I_TRUE, :I_VAR, :I_NONVAR, :I_INTEGER,
    :I_RATIONAL, :I_FLOAT, :I_NUMBER, :I_ATOMIC,
    :I_ATOM, :I_STRING, :I_COMPOUND, :I_CALLABLE, :S_VIRGIN, :S_UNDEF, :S_STATIC,
    :S_DYNAMIC, :S_THREAD_LOCAL, :S_INCR_DYNAMIC,
    :S_WRAP, :S_MULTIFILE, :S_TRUSTME, :S_CALLWRAPPER, :S_TABLED, :S_LIST, :S_MQUAL,
    :S_LMQUAL, :S_SSU_DET, :S_DET, :A_ENTER,
    :A_INTEGER, :A_INTEGERW, :A_MPZ, :A_MPQ, :A_DOUBLE, :A_VAR, :A_VAR0, :A_VAR1, :A_VAR2,
    :A_FUNC0, :A_FUNC1, :A_FUNC2,
    :A_FUNC, :A_ROUNDTOWARDS_A, :A_ROUNDTOWARDS_V, :A_ADD, :A_MUL, :A_ADD_FC, :A_LT, :A_LE,
    :A_GT, :A_GE, :A_EQ, :A_NE, :A_CMP_VV, :A_CMP_VI, :A_IS,
    :A_FIRSTVAR_IS, :I_FCALLDETVA, :I_FCALLDET0, :I_FCALLDET1, :I_FCALLDET2, :I_FCALLDET3,
    :I_FCALLDET4, :I_FCALLDET5,
    :I_FCALLDET6, :I_FCALLDET7, :I_FCALLDET8, :I_FCALLDET9, :I_FCALLDET10, :I_FEXITDET,
    :I_FOPENNDET, :I_FCALLNDETVA,
    :I_FCALLNDET0, :I_FCALLNDET1, :I_FCALLNDET2, :I_FCALLNDET3, :I_FCALLNDET4,
    :I_FCALLNDET5, :I_FCALLNDET6, :I_FCALLNDET7,
    :I_FCALLNDET8, :I_FCALLNDET9, :I_FCALLNDET10, :I_FEXITNDET, :I_FREDO, :I_CALLCLEANUP,
    :I_EXITCLEANUP, :I_CATCH,
    :I_EXITCATCH, :B_THROW, :I_CALLATM, :I_DEPARTATMV, :I_CALLATMV, :I_CALLM, :I_CALL1,
    :I_CALLN, :I_RESET, :I_EXITRESET,
    :I_CALLCONT, :I_SHIFT, :I_SHIFTCP, :S_TRIE_GEN, :T_TRIE_GEN2, :T_TRIE_GEN3, :T_VALUE,
    :T_DELAY, :T_TRY_FUNCTOR, :T_FUNCTOR,
    :T_POP, :T_POPN, :T_TRY_VAR, :T_VAR, :T_TRY_ATTVARA, :T_ATTVARA, :T_TRY_ATTVARZ,
    :T_ATTVARZ, :T_TRY_ATTVARZT, :T_ATTVARZT,
    :T_TRY_FLOAT, :T_FLOAT, :T_TRY_MPZ, :T_MPZ, :T_TRY_STRING, :T_STRING, :T_TRY_ATOM,
    :T_ATOM, :T_TRY_SMALLINT, :T_SMALLINT,
    :T_TRY_PTRINT, :T_PTRINT, :T_TRY_SMALLINTW, :T_SMALLINTW, :T_CHECKWAKEUP
)

# ORIGINAL (QLFB6b): the index in `_CODE_TABLE` of the instruction named `name` (the opcode + 1), 0 if the kernel has none.
function _pin_kernel_index(name::Symbol)::Int
    for i in 1:length(_CODE_TABLE)
        _CODE_TABLE[i].name === name && return i
    end
    return 0
end

# ORIGINAL (QLFB6b): for each pin op (index + 1), the kernel's opcode (index in the table - 1), -1 for one the kernel has none of.
const _PIN_KERNEL_OPS = ntuple(
    i -> _pin_kernel_index(_PIN_VMI_NAMES[i]) - 1, length(_PIN_VMI_NAMES)
)

# ORIGINAL (QLFB6b): the kernel's opcode of the pin's instruction number `op` (the number in a state file). An `op` of `I_HIGHEST` or more is the
# caller's fatal error (pl-qlf.c:1479).
"The kernel's opcode of the instruction the pin's state file numbers `op`."
_pin_kernel_op(op::Integer)::code = code(_PIN_KERNEL_OPS[Int(op) + 1])

# ── the clause code of a state file (pl-qlf.c:1424-1745): the operand builders ───────────────────────────────────────────────────
# DIVERGES (audit D-0408 item 2, with the instruction numbers above): the operands are the KERNEL's, by what its compiler emits (pl-comp.jl), not
# upstream's code words. A literal operand (atom, float, big number, string, a functor's name) is the index of the literal in the clause's literal
# table; a call's procedure the index in `clause.procedures`; a module the module's index (0: none); a small integer the tagged word (`consInt`), an
# integer outside the tagged range `H_MPZ`/`B_MPZ` with a literal; a functor `functor_operand`; an atom (`H_ATOM`, `B_ATOM`, `L_ATOM`, `T_ATOM`, `T_TRY_ATOM`) `atom_operand`; an arithmetic function
# `indexArithFunction` (0-based); a jump its label until `resolve_rlabel` turns it into a distance in the kernel's words. `CA1_FOREIGN`,
# `CA1_CLAUSEREF` and `CA1_TRIE_NODE` operands are `fatalError` as upstream's default case (so `S_CALLWRAPPER`, `S_TABLED` and `T_DELAY` fail there;
# the other trie instructions go by their operand kinds: `T_FUNCTOR` and `T_TRY_FUNCTOR` hold the functor word itself, as the run loop reads it,
# `T_SMALLINT` and `T_TRY_SMALLINT` the tagged word). The three constants below are upstream's.

# PORT: pl-qlf.c V_LABEL
"The pseudo opcode of a label in the code of a state file (pl-qlf.c)."
const V_LABEL = 256
# PORT: pl-qlf.c V_H_INTEGER
"The pseudo opcode of an integer of a head (`H_SMALLINT` or `H_SMALLINTW`) in the code of a state file (pl-qlf.c)."
const V_H_INTEGER = 257
# PORT: pl-qlf.c V_B_INTEGER
"The pseudo opcode of an integer of a body (`B_SMALLINT` or `B_SMALLINTW`) in the code of a state file (pl-qlf.c)."
const V_B_INTEGER = 258
# PORT: pl-qlf.c V_A_INTEGER
"The pseudo opcode of an integer of an arithmetic expression (`A_INTEGER` or `A_INTEGERW`) in the code of a state file (pl-qlf.c)."
const V_A_INTEGER = 259

# ORIGINAL (QLFB6c): upstream's `I_HIGHEST`, the number of the pin's instructions (the first op number that is none).
"The number of instructions of the pin (pl-vmi.h `I_HIGHEST`): an op of a state file must be below it."
const _PIN_I_HIGHEST = length(_PIN_VMI_NAMES)

# PORT: pl-qlf.c vm_rlabel as vm_rlabel
"One jump of a clause being loaded that waits for its label (pl-qlf.c `struct vm_rlabel`): where the jump is, where its instruction starts, the label."
struct vm_rlabel
    offset::Int                                     # location of jump
    soi::Int                                        # start of instruction
    id::UInt32                                      # label id
end

# PORT: pl-qlf.c vm_rlabel_state as vm_rlabel_state
# DIVERGES: the `tmp_buffer` of labels is a vector (src/pl-op.jl's precedent: `initBuffer` is `empty!`).
"The labels of the clause being loaded (pl-qlf.c `struct vm_rlabel_state`)."
mutable struct vm_rlabel_state
    soi::Int                                        # offset for start of instruction
    buf::Vector{vm_rlabel}                          # buffer labels
end

"A label state of no labels, offset 0."
vm_rlabel_state() = vm_rlabel_state(0, vm_rlabel[])

# ORIGINAL (QLFB6c): the clause upstream's `loadPredicate` builds in a `tmp_buffer` (the `struct clause` header and its code words), as the kernel's
# separate vectors, with the label state, the context module `ctx` (the module a procedure operand is looked up in), `has_dicts`' place (the
# clause refused, below) and the flag `I_CONTEXT` sets on the clause.
"The code, literals and procedures of a clause being loaded from a state file, its label state and the module of its code (pl-qlf.c `loadPredicate`'s locals)."
mutable struct qlf_clause_code{T}
    codes::Vector{code}
    literals::Vector{T}
    procedures::Vector{Procedure{T}}
    lstate::vm_rlabel_state
    ctx::module_t{T}                                # Module ctx = def->module
    skip::Bool                                      # the clause is read and dropped
    body_context::Bool                              # an I_CONTEXT was seen: CL_BODY_CONTEXT on the clause, P_MFCONTEXT on the predicate
    has_dicts::Int                                  # dict functors seen: resortDictsInClause
end

"A clause being loaded: no code, the code of `ctx`."
function qlf_clause_code(ctx::module_t{T}, skip::Bool) where {T}
    return qlf_clause_code{T}(
        code[], T[], Procedure{T}[], vm_rlabel_state(), ctx, skip, false, 0
    )
end

# ORIGINAL (QLFB6c): the integer instruction of the `V_*_INTEGER` pseudo ops and of `H_SMALLINT`/`B_SMALLINT` of a state file. `CODES_PER_WORD` is 1
# (pl-qlf.c:1491): upstream adds `encode(op)` and the value as one code; the kernel's small integer is the tagged word (`consInt`), so an integer
# outside the tagged range (or a term type whose integers are not an `Int64`) is `H_MPZ`/`B_MPZ` with the integer as a literal, as `_gnd_code`
# chooses; an `A_INTEGER`'s operand is the integer as a code, always.
"Add the instruction `op` (`:H_SMALLINT`, `:B_SMALLINT` or `:A_INTEGER`) for the integer `v` to the clause being loaded."
function _qlf_put_integer!(b::qlf_clause_code{T}, op::Symbol, v::Int64)::Nothing where {T}
    if op === :A_INTEGER
        push!(b.codes, A_INTEGER)
        push!(b.codes, reinterpret(code, v))
    elseif _holds_payload(T, Int64) && PLMINTAGGEDINT <= v <= PLMAXTAGGEDINT
        push!(b.codes, op === :H_SMALLINT ? H_SMALLINT : B_SMALLINT)
        push!(b.codes, consInt(v))
    else
        push!(b.codes, op === :H_SMALLINT ? H_MPZ : B_MPZ)
        push!(b.literals, _put_big(T, BigInt(v)))           # DIVERGES: `_put_big` throws where the term type holds no BigInt
        push!(b.codes, code(length(b.literals)))
    end
    return nothing
end

# ORIGINAL (QLFB6c): the string of a `CA1_STRING` operand: `'B'` the bytes of an ISO Latin-1 text (the length counts the marker), `'W'` that many
# code points in UTF-8 (the stream's encoding set and restored as upstream does). `pl_wchar_t` is 4 bytes, so no code point is invalid.
"Read the string operand of a state file: its length, the marker `B` or `W`, and the text (pl-qlf.c `CA1_STRING`)."
function _qlf_string_operand(
    ld::PL_local_data{T}, fd::IOSTREAM
)::Union{Nothing, String} where {T}
    len = qlfGetInt64(fd)
    c0 = Qgetc(fd)
    max_ = wsizeofInd(typemax(word)) * sizeof(word)
    if len < 0 || (c0 != Int('B') && c0 != Int('W')) ||
        (c0 == Int('B') && (len == 0 || len >= max_)) ||
        (c0 == Int('W') && len >= max_ ÷ 4 - 1)             # sizeof(pl_wchar_t)
        return nothing
    end

    if c0 == Int('B')
        l = Int(len) - 1
        buf = _qlf_malloc(l)
        if buf === nothing
            PL_no_memory(ld)
            return nothing
        end
        Sfread(buf, 1, l, fd) == l || return nothing
        return String(Char[Char(c) for c in buf])
    end

    oenc = fd.encoding
    fd.encoding = ENC_UTF8
    try
        chars = Char[]
        for _ in 1:len
            c = Sgetcode(fd)
            c < 0 && return nothing
            push!(chars, Char(c % UInt32))
        end
        return String(chars)
    finally
        fd.encoding = oenc
    end
end

# ORIGINAL (S13DIVQLF3): the instructions whose `CA1_INTEGER` operand is a tagged word here (src/pl-vmi.jl OPERANDS); `H_SMALLINT` and `B_SMALLINT`
# are too, and go through the `V_*_INTEGER` pseudo ops.
"Whether the `CA1_INTEGER` operand of the instruction `name` is the tagged word of the integer the state file holds."
_qlf_tagged_integer(name::Symbol)::Bool =
    name === :L_SMALLINT || name === :T_SMALLINT || name === :T_TRY_SMALLINT ||
    name === :H_PTRINT || name === :B_PTRINT || name === :T_PTRINT || name === :T_TRY_PTRINT

# PORT: pl-qlf.c loadPredicate as _qlf_operand!
# (the operand loop of loadPredicate, pl-qlf.c:1554-1693)
# DIVERGES: see the block above; `n` is the 1-based place of the operand; `name` the instruction; `ctx` is `b.ctx`;
# a `CA1_AFUNC` of an unknown function is an `error` (upstream's `assert(i>0)`, whose index starts at 1 where the kernel's is 0-based);
# the `CA1_LPROC` of version 71 or later is looked up as upstream does, and the procedure is an index in `b.procedures`; a `CA1_MODULE` of `I_CONTEXT` sets
# `b.ctx` and `b.body_context`; the word of a `CA1_DATA` is an atom (`H_ATOM`, `B_ATOM`, `L_ATOM`: `atom_operand`) or the constant of `B_UNIFY_FC`,
# `B_UNIFY_VC`, `B_EQ_VC`, `B_NEQ_VC` (a literal); a dict functor is counted (`has_dicts`).
"Read one operand of the kind `kind` of the instruction `name` from the state file and add it to the clause being loaded (pl-qlf.c)."
function _qlf_operand!(
    ld::PL_local_data{T}, state::wic_state{T}, b::qlf_clause_code{T}, name::Symbol,
    kind::UInt8, n::Int
)::Bool where {T}
    fd = state.wicFd::IOSTREAM
    gd = _query_gd(ld)

    if kind == CA1_LPROC && state.saved_version >= 71
        f = loadXR(ld, state)
        (isFunctor(f) && arityFunctor(ld.functors, f) <= MAXARITY) || return false
        pname = _atom_value(ld, nameFunctor(ld.functors, f))
        arity = arityFunctor(ld.functors, f)
        proc = isCurrentProcedure(sym_key(pname), arity, MODULE_system(gd))
        if proc === nothing || (proc.definition.flags & P_ISO) == 0
            proc = lookupProcedure(pname, arity, b.ctx)
        end
        push!(b.procedures, proc)
        push!(b.codes, code(length(b.procedures)))
    elseif kind == CA1_PROC || kind == CA1_LPROC
        w = loadXR(ld, state)
        w == 0 && return false
        push!(b.procedures, _xr_word2ptr(Procedure{T}, state, w)::Procedure{T})
        push!(b.codes, code(length(b.procedures)))
    elseif kind == CA1_FUNC
        w = loadXR(ld, state)
        isFunctor(w) || return false
        fname = nameFunctor(ld.functors, w)
        arity = arityFunctor(ld.functors, w)
        if fname == ATOM_dict
            b.has_dicts += 1
            _atom_word!(ld, mk_reserved_symbol(T, :dict))   # the database may have no symbol of `dict` yet
        end
        if name === :T_FUNCTOR || name === :T_TRY_FUNCTOR
            push!(b.codes, code(w))                             # addCode(w): the functor word itself, as T_FUNCTOR reads it
        else
            lit = code(0)                                       # `$expr/n`: no literal
            if fname != ld.atom_dexpr
                push!(b.literals, _atom_value(ld, fname))
                lit = code(length(b.literals))
            end
            push!(b.codes, functor_operand(lit, arity, w))
        end
    elseif kind == CA1_DATA
        w = loadXR(ld, state)                       # see register_clause_symbols()
        isatom = isAtomW(w)
        (isatom || isTaggedIntW(w)) || return false  # a pointer integer is a tagged one too
        d = isatom ? _atom_value(ld, w) : _value_term(ld, w)
        push!(b.literals, d)
        lit = code(length(b.literals))
        if name === :H_ATOM || name === :B_ATOM || name === :L_ATOM ||
            name === :T_ATOM || name === :T_TRY_ATOM
            push!(b.codes, atom_operand(lit, isatom ? w : word(0)))
        else
            push!(b.codes, lit)
        end
    elseif kind == CA1_AFUNC
        f = word(loadXR(ld, state))
        isFunctor(f) || return false
        aname = _atom_value(ld, nameFunctor(ld.functors, f))
        i = indexArithFunction(T, sym_key(aname), arityFunctor(ld.functors, f))
        i >= 0 || return false
        push!(b.codes, code(i))
    elseif kind == CA1_MODULE
        m = _xr_word2ptr(module_t{T}, state, loadXR(ld, state))
        (state.read_error || (m === nothing && name === :I_CONTEXT)) && return false
        push!(b.codes, m === nothing ? code(0) : code(m.index))
        if name === :I_CONTEXT && m !== nothing
            b.ctx = m
        end
    elseif kind == CA1_JUMP
        lbl = qlfGetUInt32(fd)
        off = length(b.codes)
        push!(b.codes, code(lbl))
        push_rlabel(b.lstate, lbl, off)
    elseif kind == CA1_INTEGER
        v = qlfGetInt64(fd)
        if _qlf_tagged_integer(name)
            # DIVERGES: the operand is the tagged word, the C's is the integer (`consInt((scode)*PC++)` in pl-vmi.c) or, for L_SMALLINT,
            # a word with other tag bits (8 here, 7 at the pin); the file holds the integer, and `consInt` rebuilds the word.
            # As upstream (pl-qlf.c:3012-3013), the number is not checked: a file our kernel writes holds one of the tagged range
            # (pl-comp.jl `_gnd_code`; a trie's key is such a word).
            push!(b.codes, endswith(String(name), "PTRINT") ? consPtrInt(v) : consInt(v))
        else
            push!(b.codes, reinterpret(code, v))
        end
    elseif kind == CA1_VAR || kind == CA1_FVAR || kind == CA1_CHP
        var = qlfGetInt64(fd)
        (var < typemin(Int32) || var > typemax(UInt32)) && return false
        push!(b.codes, VAROFFSET(Int(var)))
    elseif kind == CA1_WORD
        push!(b.codes, reinterpret(code, qlfGetInt64(fd)))      # addMultipleBuffer(&buf, &val, CODES_PER_WORD, code)
    elseif kind == CA1_FLOAT
        push!(b.literals, mk_gnd(T, qlfGetDouble(ld, fd)))
        push!(b.codes, code(length(b.literals)))
    elseif kind == CA1_STRING
        str = _qlf_string_operand(ld, fd)
        str === nothing && return false
        push!(b.literals, mk_gnd(T, str))
        push!(b.codes, code(length(b.literals)))
    elseif kind == CA1_MPZ
        z = qlf_mpz_load(ld, fd)
        z === nothing && return false
        push!(b.literals, _put_big(T, z))
        push!(b.codes, code(length(b.literals)))
    elseif kind == CA1_MPQ
        q = qlf_mpq_load(ld, fd)
        q === nothing && return false
        push!(b.literals, _put_big(T, q))
        push!(b.codes, code(length(b.literals)))
    else                                                        # CA1_FOREIGN, CA1_CLAUSEREF, CA1_TRIE_NODE
        return false                                            # goto bad_clause
    end

    return true
end

# PORT: pl-qlf.c loadPredicate as _qlf_instruction!
# (the instruction loop of loadPredicate, pl-qlf.c:1460-1553)
# DIVERGES: see the block above; the clause's code is `b`'s, `lstate.soi` is the count of code words before the instruction; the integer ops write the
# kernel's operand (`_qlf_put_integer!`); an op number from `I_HIGHEST` up is upstream's `fatalError` of "Illegal op-code"; the instruction
# must take as many words as the table says. Returns true when the instruction ends the clause (`I_EXIT`, `I_EXITFACT`).
"Read one instruction (its op number `op` already read) of a clause of the state file and add its code to the clause being loaded; true at its last (pl-qlf.c)."
function _qlf_instruction!(
    ld::PL_local_data{T}, state::wic_state{T}, b::qlf_clause_code{T}, op::UInt32
)::Union{Nothing, Bool} where {T}
    fd = state.wicFd::IOSTREAM
    b.lstate.soi = length(b.codes)                              # lstate.soi = entriesBuffer(&buf, code)

    if op == V_LABEL
        lbl = qlfGetUInt32(fd)
        resolve_rlabel(b.lstate, lbl, b.codes) || return nothing
        return false
    elseif op == V_H_INTEGER || op == V_B_INTEGER || op == V_A_INTEGER
        v = qlfGetInt64(fd)
        _qlf_put_integer!(
            b,
            if op == V_H_INTEGER
                :H_SMALLINT
            elseif op == V_B_INTEGER
                :B_SMALLINT
            else
                :A_INTEGER
            end,
            v
        )
        return false
    end

    if op >= _PIN_I_HIGHEST
        return nothing                                          # goto bad_clause
    end
    name = _PIN_VMI_NAMES[Int(op) + 1]
    if _PIN_KERNEL_OPS[Int(op) + 1] < 0                         # an instruction the kernel has none of
        fatalError_noreturn(ld, "No instruction $name at $(Stell64(fd))")
    end
    kop = _pin_kernel_op(op)
    if name === :H_SMALLINT || name === :B_SMALLINT
        _qlf_put_integer!(b, name, qlfGetInt64(fd))
        return false
    end

    if name === :I_CONTEXT
        b.body_context = true                                   # set(clause, CL_BODY_CONTEXT); set(def, P_MFCONTEXT)
    end
    start = length(b.codes)
    push!(b.codes, kop)
    info = codeTable(kop)
    for n in 1:length(info.argtype)
        kind = info.argtype[n]
        kind == 0x00 && break
        _qlf_operand!(ld, state, b, name, kind, n) || return nothing
    end
    length(b.codes) - start == 1 + info.arguments ||
        error(
            "the operands of $name are $(length(b.codes) - start - 1) words, the table says $(info.arguments)"
        )

    return kop == I_EXITFACT || kop == I_EXIT
end

# ORIGINAL: pl-qlf.c `loadPredicate`'s label `bad_clause`, which Julia has no `goto` into.
"Give up the clause being read: its labels, and the format error at the present offset; false."
function _qlf_bad_clause(
    ld::PL_local_data{T}, state::wic_state{T}, b::qlf_clause_code{T}
)::Bool where {T}
    exit_rlabels(b.lstate)
    return qlfError(
        ld, state,
        "Invalid or truncated QLF clause at $(Stell64(state.wicFd::IOSTREAM))"
    )
end

# PORT: pl-qlf.c loadPredicate
# SYNC: 11.1.4 abf0a5006
# SYNC: 11.1.4 14f77da11
# SYNC: 11.1.4 b1d539468
# (pl-qlf.c:1424-1745)
# DIVERGES: the instructions of a clause are `_qlf_instruction!`'s (the kernel's opcodes and operand tables, see "operands are the kernel's"),
# the `tmp_buffer` is the three vectors of one `qlf_clause_code` for the record, emptied per clause and copied into the clause, `statistics.codes` is
# counted by `assertDefinition!`, as every clause's; the dicts of a clause with a dict functor are re-sorted (`has_dicts`, `resortDictsInClause`) before it is asserted.
# `lookupProcedureToDefine` answering `nothing` (an exception is set) returns false where upstream goes on with a NULL `proc`; a source
# file word of 0 for `sf` takes no `acquireSourceFile` or `addProcedureSourceFile` (upstream's NULL test is on `sf` for the first and on `of`
# for the second, then calls them with the other pointer: a NULL dereference), and `of` of 0 is not acquired.
# NOT a difference: a value of `Qgetc` that is no `case`, -1 included, is skipped and the loop reads on, as upstream's `switch` without a default.
"Read the record of a predicate: its flags and its clauses (VM code with the kernel's opcodes), asserted into the procedure unless `skip` (pl-qlf.c)."
function loadPredicate(
    ld::PL_local_data{T}, state::wic_state{T}, skip::Bool
)::Bool where {T}
    gd = _query_gd(ld)
    fd = state.wicFd::IOSTREAM
    f = loadXR(ld, state)
    csf::Union{Nothing, SourceFile{T}} = nothing        # SourceFile csf = NULL
    (isFunctor(f) && arityFunctor(ld.functors, f) <= MAXARITY) ||
        return qlfLoadError(ld, state)
    name = _atom_value(ld, nameFunctor(ld.functors, f))
    arity = Int(arityFunctor(ld.functors, f))
    proc = if skip
        lookupProcedure(name, arity, gd.modules[ld.modules_source])
    else
        lookupProcedureToDefine(gd, ld, name, arity, gd.modules[ld.modules_source])
    end
    proc === nothing && return false
    def = proc.definition

    if !skip && state.currentSource !== nothing
        sf0 = state.currentSource::SourceFile{T}
        if _impl_any_defined(def)
            if !redefineProcedure(gd, ld, proc, sf0, Int(DISCONTIGUOUS_STYLE))
                printMessage(ld, :error, ld.exception_term)
                PL_clear_exception(ld)
                skip = true
            end
        end
        skip || addProcedureSourceFile(sf0, proc)
    end
    loadPredicateFlags(ld, state, def, skip)
    b = qlf_clause_code(gd.modules[def.module_], skip)   # the `tmp_buffer` of every clause of this record

    while true
        c = Qgetc(fd)
        if c == Int('X')
            return true
        elseif c == Int('L')
            loadInclude(ld, state, skip)
        elseif c == Int('C')                            # next clause
            empty!(b.codes)                             # emptyBuffer(&buf)
            empty!(b.literals)
            empty!(b.procedures)
            b.ctx = gd.modules[def.module_]
            b.body_context = false
            b.has_dicts = 0
            init_rlabels(b.lstate)
            clause = Clause{T}(                          # the three vectors are the scratch ones until the clause is copied out
                def, gen_t(0), gen_t(0), clsize_t(0), clsize_t(0), UInt32(0), b.codes,
                b.literals, b.procedures, UInt32(0), UInt32(0), UInt32(0),
                clsize_t(0)                             # clause->shared_base = 0
            )
            clause.line_no = qlfGetUInt32(fd)

            of = _xr_word2ptr(SourceFile{T}, state, loadXR(ld, state))
            state.read_error && return _qlf_bad_clause(ld, state, b)
            sf = _xr_word2ptr(SourceFile{T}, state, loadXR(ld, state))
            (state.read_error || (sf === nothing) != (of === nothing)) &&
                return _qlf_bad_clause(ld, state, b)
            clause.owner_no = UInt32(of === nothing ? 0 : of.index)
            clause.source_no = UInt32(sf === nothing ? 0 : sf.index)
            # registering a skipped clause lets endConsult() delete the definition of the module that was kept
            if !skip && of !== nothing && of !== csf
                sf !== nothing && addProcedureSourceFile(sf, proc)
                csf = of
            end

            clause.prolog_vars = clsize_t(qlfGetUInt32(fd))     # (clsize_t) qlfGetUInt32(fd): no (unsigned short) cast at the target
            clause.variables = clsize_t(qlfGetUInt32(fd))
            loadClauseFlags(state, clause, skip)

            while true
                op = qlfGetUInt32(fd)
                (fd.flags & (SIO_FERR | SIO_FEOF)) != 0 &&
                    return _qlf_bad_clause(ld, state, b)
                done = _qlf_instruction!(ld, state, b, op)
                done === nothing && return _qlf_bad_clause(ld, state, b)
                done && break
            end
            exit_rlabels(b.lstate)

            if b.body_context && !skip
                clause.flags |= CL_BODY_CONTEXT         # set(clause, CL_BODY_CONTEXT)
                set(def, P_MFCONTEXT)
            end

            if !skip
                clause.codes = copy(b.codes)             # memcpy: the clause owns its vectors
                clause.literals = copy(b.literals)
                clause.procedures = copy(b.procedures)
                register_clause_symbols(gd, clause, false, ld)
                # ATOMIC_ADD(&def->module->code_size, csize + SIZEOF_CREF_CLAUSE), in bytes: 8 a position
                ATOMIC_ADD(
                    gd.modules[def.module_], Val(:code_size),
                    8 * (sizeofClause(length(clause.codes)) + SIZEOF_CREF_CLAUSE)
                )
                if b.has_dicts != 0                     # the key order is the atom order of this process
                    resortDictsInClause(ld, clause) || outOfCore()
                end
                csf !== nothing && (csf.current_procedure = proc)
                # Take source references only for a complete, installed clause.
                countNewClause(gd, clause)
                assertProcedureSource(gd, ld, csf, proc, clause)
            end
        else
            return qlfLoadError(ld, state)
        end
    end
end

# PORT: pl-qlf.c loadImport
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:1771-1779)
"Read an import record of the state file (the procedure and the import flags) and, unless `skip`, import its definition into the source module (pl-qlf.c)."
function loadImport(ld::PL_local_data{T}, state::wic_state{T}, skip::Bool)::Bool where {T}
    gd = _query_gd(ld)
    proc = _xr_word2ptr(Procedure{T}, state, loadXR(ld, state))
    flags = Int(qlfGetInt32(state.wicFd::IOSTREAM))
    (proc === nothing || Sferror(state.wicFd::IOSTREAM) != 0) &&
        return qlfError(ld, state, "Invalid QLF import")

    if !skip
        return importDefinitionModule(
            gd, ld, gd.modules[ld.modules_source], proc.definition, flags
        )
    end

    return true
end

# PORT: pl-qlf.c atomFileContentHash
# (pl-qlf.c:1906-1918)
# DIVERGES: the text is the atom's UTF-8 text converted to `REP_FN` (`_fn_string`); a blob and the reserved `[]` have no text and give 0, as
# `get_atom_text` failing does.
"The content hash of the file the atom `name` names, 0 if it cannot be read (pl-qlf.c)."
function atomFileContentHash(name::T)::UInt64 where {T}
    isTextAtom(name) || return UInt64(0)                # get_atom_text(name, &text)
    fn = _fn_string(String(sym_text(name)))             # PL_mb_text(&text, REP_FN)
    return fn === nothing ? UInt64(0) : fileContentHash(fn)
end

# PORT: pl-qlf.c qlfSaveFileHash
# (pl-qlf.c:1921-1925)
"Write the content hash of the file `name` to the state file as an Int64 (pl-qlf.c)."
function qlfSaveFileHash(state::wic_state, name::T)::Nothing where {T}
    qlfPutInt64(reinterpret(Int64, atomFileContentHash(name)), state.wicFd::IOSTREAM)
    return nothing
end

# PORT: pl-qlf.c qlfActivateSource
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:1953-1972)
# DIVERGES: `qlfLoadSource` returns the fields it reads, so there is no `struct sourceFile` to fill; no `PL_unregister_atom` (no
# reference is taken on the name, a term value; `lookupSourceFile` takes the file's own); `lookupSourceFile` is given the database.
"Read a source entry of the state file and make its source file the current one, `startConsult`ed unless this is the boot session (pl-qlf.c)."
function qlfActivateSource(ld::PL_local_data{T}, state::wic_state{T})::Bool where {T}
    gd = _query_gd(ld)
    src = qlfLoadSource(ld, state)
    src === nothing && return false
    (name, mtime, system, isfile) = src

    sf = lookupSourceFile(gd, name, true)::SourceFile{T}
    state.currentSource = sf
    sf.mtime = mtime
    sf.system = system
    sf.isfile = isfile

    if gd.bootsession                                       # (**)
        sf.count += 1
    else
        return startConsult(gd, ld, sf)
    end

    return true
end

# PORT: pl-qlf.c loadModuleProperties
# SYNC: 11.1.4 abf0a5006
# SYNC: 11.1.4 0944232a5
# (pl-qlf.c:1975-2034)
# DIVERGES: the module `m` is the source module as the caller passes it; `addNewHTableWP(LD->modules.source->public, f, proc)` is
# `exportProcedure` (the key is new, as `addNew` needs); the warning text is the one `warning` formats.
"Read the module properties of the state file (`C` class, `S` super, `E` export) up to the `X` that ends them and give them to `m`; unless `skip` (pl-qlf.c)."
function loadModuleProperties(
    ld::PL_local_data{T}, state::wic_state{T}, m::module_t{T}, skip::Bool
)::Bool where {T}
    gd = _query_gd(ld)
    fd = state.wicFd::IOSTREAM

    skip || clearSupersModule(gd, m)

    while true
        c = Qgetc(fd)

        if c == Int('C')
            cname = _qlf_xr_atom(ld, state)                 # word2atom(loadXR(state))
            cname === nothing && return false

            skip || (m.class = cname)

            continue
        elseif c == Int('S')
            sname = _qlf_xr_atom(ld, state)
            sname === nothing && return false
            s = lookupModule(gd, sname)

            skip || addSuperModule(gd, ld, m, s, 'Z')

            continue
        elseif c == Int('E')
            f = loadXR(ld, state)                           # (functor_t)loadXR(state)
            (isFunctor(f) && arityFunctor(ld.functors, f) <= MAXARITY) ||
                return qlfError(ld, state, "Invalid QLF export")
            fname = _atom_value(ld, nameFunctor(ld.functors, f))
            farity = Int(arityFunctor(ld.functors, f))

            if !skip
                src = gd.modules[ld.modules_source]
                proc = lookupProcedure(fname, farity, src)

                exportProcedure(src, proc)                  # addNewHTableWP(LD->modules.source->public, f, proc)
                csrc = state.currentSource
                if csrc !== nothing
                    exportProcedureSource(csrc, m, proc)
                end
            else
                if !haskey(m.public_, (sym_key(fname), farity))
                    _qlf_missing_export(ld, state, m.atom, fname, farity)
                end
            end

            continue
        elseif c == Int('X')
            break
        else
            return qlfLoadError(ld, state)
        end
    end

    return true
end

# ORIGINAL: `printMessage(ATOM_error, PL_FUNCTOR_CHARS, "qlf", 1, PL_FUNCTOR_CHARS, "module_conflict", 3, ...)` of
# `loadPart` (11.1.4, 0944232a5): the term is built with term references.
"Print the message `qlf(module_conflict(File, Module, Other))` as an error; what that raises is cleared."
function _qlf_module_conflict(
    ld::PL_local_data{T}, state::wic_state{T}, mname::T, other::T
)::Nothing where {T}
    m = _message_term(
        ld, :qlf,
        _message_term(
            ld, :module_conflict, _qlf_file_atom(ld, state), _err_atom(ld, mname),
            _err_atom(ld, other)
        )
    )
    (m != 0 && printMessage(ld, :error, m)) || PL_clear_exception(ld)
    return nothing
end

# ORIGINAL: `printMessage(ATOM_error, PL_FUNCTOR_CHARS, "qlf", 1, PL_FUNCTOR_CHARS, "missing_export", 3, ...)` of
# `loadModuleProperties` (11.1.4, 0944232a5): the term is built with term references.
"Print the message `qlf(missing_export(File, Module, Name/Arity))` as an error; what that raises is cleared."
function _qlf_missing_export(
    ld::PL_local_data{T}, state::wic_state{T}, mname::T, name::T, arity::Int
)::Nothing where {T}
    a = PL_new_term_ref(ld)
    if a != 0 && PL_unify_int64(ld, a, arity)
        pi = _message_term(ld, :/, _err_atom(ld, name), a)
        m = _message_term(
            ld, :qlf,
            _message_term(
                ld, :missing_export, _qlf_file_atom(ld, state), _err_atom(ld, mname), pi
            )
        )
        (m != 0 && printMessage(ld, :error, m)) || PL_clear_exception(ld)
    end
    return nothing
end

# ORIGINAL: `PL_CHARS, state->wicFile ? state->wicFile : "<stream>"` of the two messages above.
"A term reference with the state file's name as an atom, `<stream>` without one."
function _qlf_file_atom(ld::PL_local_data{T}, state::wic_state{T})::term_t where {T}
    f = state.wicFile
    t = PL_new_term_ref(ld)
    (t != 0 && PL_put_atom_chars(ld, t, codeunits(f === nothing ? "<stream>" : f))) ||
        return 0
    return t
end

# PORT: pl-qlf.c loadPart
# SYNC: 11.1.4 abf0a5006
# SYNC: 11.1.4 0944232a5
# (pl-qlf.c:2036-2130)
# DIVERGES: the out-parameter `Module *module` is `module_ref`, a `Ref` of the module or `nothing` (the caller passes `nothing` for NULL);
# `LD->modules.source` is `ld.modules_source`, a module index; `debugstatus.styleCheck` is `ld.debugstatus_styleCheck` and
# `LD->prolog_flag.access_level` `ld.prolog_flag_access_level`; `declareModule` takes `nothing` for NULL_ATOM; `module->file` is
# the source file's index (0: none); the `DEBUG` output is left out; `qlfLoadError` ends the process (`fatalError`).
"Load one `Q` part of the state file (a module or a source file), its statements up to the `X` that ends it; the module of a `M` part goes to `module_ref` (pl-qlf.c)."
function loadPart(
    ld::PL_local_data{T}, state::wic_state{T},
    module_ref::Union{Nothing, Base.RefValue{Union{Nothing, module_t{T}}}}, skip::Bool
)::Bool where {T}
    gd = _query_gd(ld)
    fd = state.wicFd::IOSTREAM
    om = ld.modules_source
    of = state.currentSource
    stchk = ld.debugstatus_styleCheck
    alevel = ld.prolog_flag_access_level

    rc = false

    c0 = Qgetc(fd)
    ok = true                                               # false is C's `goto out`
    if c0 == Int('M')
        mname = _qlf_xr_atom(ld, state)                     # word2atom(loadXR(state))
        c = Qgetc(fd)
        mname === nothing && return false

        if c == Int('-')
            ld.modules_source = lookupModule(gd, mname).index  # TBD: clear module?
        elseif c == Int('F')
            qlfActivateSource(ld, state) || return false
            line = Int(qlfGetInt32(fd))
            if Sferror(fd) != 0
                qlfLoadError(ld, state)
                ok = false
            else
                m = lookupModule(gd, mname)
                cs = state.currentSource::SourceFile{T}
                if m.file != 0 && m.file != cs.index
                    _qlf_module_conflict(ld, state, m.atom, gd.files_array[m.file].name)
                    skip = true
                    ld.modules_source = m.index
                else
                    ok = declareModule(gd, ld, mname, nothing, nothing, cs, line, false)
                end

                if ok && module_ref !== nothing
                    module_ref[] = gd.modules[ld.modules_source]
                end
            end
        else
            return qlfLoadError(ld, state)
        end

        ok = ok &&
             loadModuleProperties(ld, state, gd.modules[ld.modules_source], skip)
    elseif c0 == Int('F')
        qlfActivateSource(ld, state) || return false

        if module_ref !== nothing
            module_ref[] = nothing
        end
    else
        return qlfLoadError(ld, state)
    end

    if ok
        rc = true
        while (c = Qgetc(fd)) != Int('X')
            if !loadStatement(ld, state, c, skip) && (state.read_error || Sferror(fd) != 0)
                rc = false
                break
            end
        end
    end
    # out:
    if !gd.bootsession
        rc && runInitialization(gd, ld, state.currentSource)
        csrc = state.currentSource
        if csrc !== nothing && !endConsult(gd, ld, csrc)
            rc = false
        end
    end
    ld.modules_source = om
    state.currentSource = of
    ld.debugstatus_styleCheck = stchk
    setAccessLevel!(ld, alevel)

    return rc
end

# PORT: pl-qlf.c loadInModule
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:2132-2153)
# DIVERGES: `LD->modules.source` is `ld.modules_source`, a module index.
"Load the statements of an `M` record (a part in the module the record names) up to its `X` (pl-qlf.c)."
function loadInModule(ld::PL_local_data{T}, state::wic_state{T}, skip::Bool)::Bool where {T}
    fd = state.wicFd::IOSTREAM
    mname = _qlf_xr_atom(ld, state)                         # word2atom(loadXR(state))
    mname === nothing && return false
    om = ld.modules_source

    ld.modules_source = lookupModule(_query_gd(ld), mname).index

    while true
        c = Qgetc(fd)

        if c == Int('X')
            ld.modules_source = om
            return true
        else
            if !loadStatement(ld, state, c, skip) &&
                (state.read_error || Sferror(fd) != 0)
                ld.modules_source = om
                return false
            end
        end
    end
end

# PORT: pl-qlf.c loadStatement
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:1069-1150)
# DIVERGES: `source_file_name` and `source_line_no` are `ld.read_source.file` (`nothing`: NULL_ATOM) and `ld.read_source.position.lineno`;
# `PL_open_foreign_frame` cannot fail; `PL_FUNCTOR_CHARS "goal_failed" 2` is the message term built by unifications; the `DEBUG`
# output is left out; `qlfLoadError` ends the process (`fatalError`), and the load fails where the halt seam returns.
"Load the statement of the state file that starts with the code `c`: predicate, import, include, directive, part or module (pl-qlf.c)."
function loadStatement(
    ld::PL_local_data{T}, state::wic_state{T}, c::Int, skip::Bool
)::Bool where {T}
    gd = _query_gd(ld)
    fd = state.wicFd::IOSTREAM

    if c == Int('P')
        return loadPredicate(ld, state, skip)
    elseif c == Int('O')
        mname = _qlf_xr_atom(ld, state)                     # word2atom(loadXR(state))
        mname === nothing && return false
        om = ld.modules_source

        ld.modules_source = lookupModule(gd, mname).index
        rval = loadPredicate(ld, state, skip)
        ld.modules_source = om

        return rval
    elseif c == Int('I')
        return loadImport(ld, state, skip)
    elseif c == Int('L')
        return loadInclude(ld, state, skip)
    elseif c == Int('D')
        cid = PL_open_foreign_frame(ld)
        goal = PL_new_term_ref(ld)
        osf = ld.read_source.file
        oln = ld.read_source.position.lineno

        cs = state.currentSource
        ld.read_source.file = cs !== nothing ? cs.name : nothing
        ld.read_source.position.lineno = Int(qlfGetInt32(fd))

        if goal == 0 || !loadQlfTerm(ld, state, goal)
            PL_discard_foreign_frame(ld, cid)
            ld.read_source.file = osf
            ld.read_source.position.lineno = oln
            return qlfError(ld, state, "Invalid QLF directive")
        end
        if !skip
            if !callProlog(gd, ld, MODULE_user(gd).index, goal, PL_Q_NODEBUG)
                msg = PL_new_term_ref(ld)
                a = PL_new_term_ref(ld)

                (
                    PL_unify_functor(ld, msg, mk_sym(T, :goal_failed), 2) &&
                    _PL_get_arg(ld, 1, msg, a) &&
                    PL_unify_atom(ld, a, mk_sym(T, :directive)) &&
                    _PL_get_arg(ld, 2, msg, a) && PL_unify(ld, a, goal) &&
                    printMessage(ld, :warning, msg)
                ) || PL_clear_exception(ld)
            end
        end
        PL_discard_foreign_frame(ld, cid)

        ld.read_source.file = osf
        ld.read_source.position.lineno = oln

        return true
    elseif c == Int('Q')
        state.load_nesting += 1
        rc = loadPart(ld, state, nothing, skip)
        state.load_nesting -= 1

        return rc
    elseif c == Int('M')
        return loadInModule(ld, state, skip)
    else
        return qlfLoadError(ld, state)
    end
end

# PORT: pl-qlf.c loadWicFd
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:1029-1067)
# DIVERGES: `systemDefaults.home` is `gd.defaults_home`; `GET_LD` is the argument `ld`; the `W` entry reads
# its string twice, as upstream does (the first, `store_string`d and dropped); the code `X` ends the `switch` and the loop goes on, as upstream's.
"Load the state file `state` reads: check its magic and version, then its statements up to the trailer `T` or the end of the file (pl-qlf.c)."
function loadWicFd(ld::PL_local_data{T}, state::wic_state{T})::Bool where {T}
    fd = state.wicFd::IOSTREAM

    if !qlfIsCompatible(ld, state, saveMagic) ||
        !pushPathTranslation(ld, state, _query_gd(ld).defaults_home, PATH_ISDIR)
        return false
    end

    while true
        c = Qgetc(fd)

        if c == EOF || c == Int('T')                        # trailer
            popPathTranslation(ld, state)
            return true
        elseif c == Int('W')
            first_ = qlfGetString(ld, fd, false)            # store_string(qlfGetString(fd, NULL))
            name = first_ === nothing ? nothing : qlfGetString(ld, fd, false)
            if name === nothing
                popPathTranslation(ld, state)
                return qlfError(ld, state, "Invalid WIC file name")
            end
            loadWicFile(ld, String(copy(name)))
            continue
        elseif c == Int('X')
            continue
        else
            if !loadStatement(ld, state, c, false) && state.read_error
                popPathTranslation(ld, state)
                return false
            end
            continue
        end
    end
end

# PORT: pl-qlf.c loadWicFromStream
# (pl-qlf.c:996-1010)
# DIVERGES: `ld` is an argument; the state is a fresh `wic_state{T}()` (the `memset`).
"Load the intermediate code state from the stream `fd`; `rcpath` is the ZIP file name (pl-qlf.c)."
function loadWicFromStream(
    ld::PL_local_data{T}, rcpath::String, fd::IOSTREAM
)::Bool where {T}
    state = wic_state{T}()
    state.wicFd = fd
    state.wicFile = rcpath

    pushXrIdTable(state)
    rval = loadWicFd(ld, state)
    popXrIdTable(ld, state)

    return rval
end

# PORT: pl-qlf.c loadWicFile
# (pl-qlf.c:1012-1027)
# DIVERGES: `Sopen_file` answers the stream and the error number; `warning` is given the database and the formatted text.
"Load the state file `file` (pl-qlf.c)."
function loadWicFile(ld::PL_local_data{T}, file::String)::Bool where {T}
    fd, errno = Sopen_file(file, "rbr")             # "rb" TRACK_POS

    if fd === nothing
        warning(_query_gd(ld), ld, "Cannot open Quick Load File $file: $(OsError(errno))")
        return false
    end

    rval = loadWicFromStream(ld, file, fd)
    Sclose(fd, ld)

    return rval
end

# PORT: pl-qlf.c qlfLoad
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:3935-3977)
# DIVERGES: `GET_LD` is the argument `ld`; the out-parameter `Module *module` is `module_ref` (as `loadPart`'s); `fileNameStream` is the kernel's
# (the database's table of stream names) and the atom's text is its `sym_text` (a symbol: `get_atom_text` cannot fail), converted to `REP_FN` by `_fn_string`,
# `store_string` is the `String` itself; `AbsoluteFile` takes `ld` and answers a `String` or `nothing`; `qlfLoadIncludes(state, false)` answers
# `Nothing` (upstream: void); `Sdprintf` is `_qlf_Sdprintf!`.
"Load the QLF data from the stream of `state`: check the magic, version and VM signature, the path translation, the includes, then the part; the module it defines goes to `module_ref` (pl-qlf.c)."
function qlfLoad(
    ld::PL_local_data{T}, state::wic_state{T},
    module_ref::Union{Nothing, Base.RefValue{Union{Nothing, module_t{T}}}}
)::Bool where {T}
    fd = state.wicFd::IOSTREAM
    absloadname = nothing
    file = fileNameStream(_query_gd(ld), fd)

    if file !== nothing
        isTextAtom(file) || return false                # get_atom_text(file, &text)
        wf = _fn_string(String(sym_text(file)))         # PL_mb_text(&text, REP_FN)
        wf === nothing && return false
        state.wicFile = wf
        absloadname = AbsoluteFile(ld, wf)
        absloadname === nothing && return false
    end

    qlfIsCompatible(ld, state, qlfMagic) || return false

    if !pushPathTranslation(ld, state, absloadname, 0)
        popPathTranslation(ld, state)
        return false
    end

    pushXrIdTable(state)
    rval = qlfLoadIncludes(ld, state, false) && loadPart(ld, state, module_ref, false)
    popXrIdTable(ld, state)
    popPathTranslation(ld, state)

    if state.invalid_wide_chars != 0        # TODO: Should no longer be needed
        _qlf_Sdprintf!(
            ld,
            "WARNING: $(state.invalid_wide_chars) wide characters could not be represented as UCS-2\n"
        )
    end

    return rval
end

# PORT: pl-qlf.c closePredicateWic
# (pl-qlf.c:3114-3121)
"End the predicate being written in the state file with `X` and forget it (pl-qlf.c)."
function closePredicateWic(state::wic_state)::Nothing
    if state.currentPred !== nothing
        Sputc(Int('X'), state.wicFd::IOSTREAM)
        state.currentPred = nothing
    end
    return nothing
end

# PORT: pl-qlf.c initXR
# (pl-qlf.c:2423-2430)
# DIVERGES: the table has no `free_symbol`: `freeXRSymbol` gives no reference back.
"Start the writer's XR administration: no current predicate or source, an empty table of 256 buckets, ids from 0 (pl-qlf.c)."
function initXR(state::wic_state)::Nothing
    state.currentPred = nothing
    state.currentSource = nothing
    state.savedXRTable = newHTable(256)
    state.savedXRTableId = 0
    return nothing
end

# PORT: pl-qlf.c destroyXR
# (pl-qlf.c:2433-2441)
# DIVERGES: `ld` is an argument (its atom table); the entries of the identifier map are released here (`freeMapping`), not by the table's hook.
"End the writer's XR administration: destroy the saved XR table, and the identifier map if there is one (pl-qlf.c)."
function destroyXR(ld::PL_local_data, state::wic_state)::Nothing
    destroyHTable(state.savedXRTable::Table)
    state.savedXRTable = nothing
    idm = state.idMap
    if idm !== nothing
        e = newTableEnum(idm)
        while true
            more, name, value = advanceTableEnum(e)
            more || break
            freeMapping(ld.atoms, name, value)              # t->free_symbol on every entry
        end
        freeTableEnum(e)
        destroyHTable(idm)
        state.idMap = nothing
    end
    return nothing
end

# PORT: pl-qlf.c initSourceMarks
# (pl-qlf.c:3276-3282)
"Start recording the locations of the sources written to the state file: none yet (pl-qlf.c)."
function initSourceMarks(state::wic_state)::Nothing
    state.has_source_marks = true
    state.source_mark_head = nothing
    state.source_mark_tail = nothing
    return nothing
end

# PORT: pl-qlf.c vm_wlabel as vm_wlabel
# DIVERGES: `address` (a `Code` pointer) is a 1-based position in the code of the clause, 0 for NULL.
"One label of a clause being saved (pl-qlf.c `struct vm_wlabel`): the code position it stands at and its id."
mutable struct vm_wlabel
    address::Int                                    # Code address
    id::UInt32
end

# PORT: pl-qlf.c vm_wlabel_state as vm_wlabel_state
# DIVERGES: the `tmp_buffer` of labels is a vector; `current` is a `vm_wlabel` of its own (a mutable struct: `&state->current` is a reference).
"The labels of the clause being saved (pl-qlf.c `struct vm_wlabel_state`)."
mutable struct vm_wlabel_state
    buf::Vector{vm_wlabel}
    current::vm_wlabel
    next_id::UInt32
end

"A label state of no labels."
vm_wlabel_state() = vm_wlabel_state(vm_wlabel[], vm_wlabel(0, UInt32(0)), UInt32(0))

# PORT: pl-qlf.c init_rlabels
# (pl-qlf.c:1335-1339)
"Start collecting the labels of a clause being loaded (pl-qlf.c)."
function init_rlabels(state::vm_rlabel_state)::Nothing
    empty!(state.buf)                               # initBuffer(&state->buf)
    return nothing
end

# PORT: pl-qlf.c exit_rlabels
# (pl-qlf.c:1340-1344)
"Drop the labels of a clause being loaded (pl-qlf.c)."
function exit_rlabels(state::vm_rlabel_state)::Nothing
    empty!(state.buf)                               # discardBuffer(&state->buf)
    return nothing
end

# PORT: pl-qlf.c push_rlabel
# (pl-qlf.c:1345-1359)
# DIVERGES: the buffer is a vector and `memmove` is `insert!`: the new label goes before the first one (from the top) that has an id
# not smaller, so the buffer stays in DESCENDING order of ids, the most recently pushed of equal ids nearest the top.
"Record the jump at `offset` waiting for the label `id`, in the buffer ordered by descending id, with the state's `soi` (pl-qlf.c)."
function push_rlabel(state::vm_rlabel_state, id::UInt32, offset::Int)::Nothing
    prev = length(state.buf) + 1
    while prev > 1 && id > state.buf[prev - 1].id
        prev -= 1
    end
    insert!(state.buf, prev, vm_rlabel(offset, state.soi, id))
    return nothing
end

# PORT: pl-qlf.c resolve_rlabel
# SYNC: 11.1.4 abf0a5006
# (pl-qlf.c:1360-1405)
# DIVERGES: `base` is the clause's `Vector{code}` (1-based; the offsets of `vm_rlabel` stay upstream's 0-based entry counts, so the code at offset `o`
# is `base[o + 1]`); `stepPC` is `1 + codeTable(op).arguments` (every kernel instruction has fixed operand words), so the jump written is a distance in
# the KERNEL's words; the `clause` argument (the debug message's) and the DEBUG output are dropped; `top`/`bottom` are indexes in the vector, `memmove`
# of the tail is `append!` of its copy. An entry the loop resolves stays in the buffer unless a larger id lies below it (upstream's loop does not
# shrink the buffer when it ends without one): kept as is.
"Patch every jump waiting for the label `id` with the distance from the end of its instruction to the current instruction start `state.soi` (pl-qlf.c)."
function resolve_rlabel(state::vm_rlabel_state, id::UInt32, base::Vector{code})::Bool
    buf = state.buf
    copy = 0                                        # size_t copy = 0
    t = length(buf)                                 # --top

    while t >= 1                                    # top >= bottom
        e = buf[t]
        if e.id < id
            copy += 1
        elseif e.id == id
            pc = e.soi + 1 + codeTable(base[e.soi + 1]).arguments       # pc = stepPC(&base[top->soi])
            base[e.offset + 1] == code(id) || return false
            jmp = state.soi - pc                    # &base[state->soi] - pc
            base[e.offset + 1] = reinterpret(code, Int64(jmp))
        else                                        # top->id > id
            if copy > 0
                moved = buf[(end - copy + 1):end]   # memmove(top, cptop - copy, cpsize)
                resize!(buf, t)
                append!(buf, moved)
            else
                resize!(buf, t)                     # state->buf.top = top
            end
            break
        end
        t -= 1
    end

    return true
end

# PORT: pl-qlf.c init_wlabels
# (pl-qlf.c:2762-2768)
"Start collecting the labels of a clause being saved: none, the current one at no address, ids from 1 (pl-qlf.c)."
function init_wlabels(state::vm_wlabel_state)::Nothing
    empty!(state.buf)                               # initBuffer(&state->buf)
    state.current.address = 0                       # NULL
    state.next_id = 0
    return nothing
end

# PORT: pl-qlf.c exit_wlabels
# (pl-qlf.c:2769-2774)
# DIVERGES: the `assert` is an `@assert`: the buffer must be empty, every label having been resolved.
"End the labels of a clause being saved: the buffer must be empty (pl-qlf.c)."
function exit_wlabels(state::vm_wlabel_state)::Nothing
    @assert isempty(state.buf)                      # assert(entriesBuffer(&state->buf, vm_wlabel) == 0)
    empty!(state.buf)                               # discardBuffer(&state->buf)
    return nothing
end

# PORT: pl-qlf.c get_id
# (pl-qlf.c:4388-4413)
# DIVERGES: the id is the atom (`T`), or the functor `(name, arity)` that `PL_get_functor` gives; the answer is `nothing` where upstream
# is `false`. As upstream, a `Module:Goal` is looked up (`GP_FINDHERE|GP_EXISTENCE_ERROR`, its existence error raised) and then its id is
# the functor `:/2`, the procedure's definition `*id` being overwritten by `*id = f` that follows the inner `if`.
"The identifier `t` names for `'\$map_id'/2`: an atom, or the functor of a compound (an existing `M:Head`: the functor `:/2`); a type error otherwise (pl-qlf.c)."
function get_id(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, T, Tuple{T, Int}} where {T}
    a = PL_get_atom(ld, t)
    a !== nothing && return a

    f = PL_get_functor(ld, t)
    if f !== nothing
        if PL_is_functor(ld, t, mk_sym(T, :(:)), 2)             # f == FUNCTOR_colon2
            proc = get_procedure(gd, ld, t, GP_FINDHERE | GP_EXISTENCE_ERROR)
            proc === nothing && return nothing                  # *id = proc->definition, overwritten below
        end
        return f
    end

    PL_type_error(ld, "identifier", t)
    return nothing
end

# PORT: pl-qlf.c runInitialization
# (pl-qlf.c:1746-1765)
# DIVERGES: the database and the local data are arguments; the procedure is looked up in `system` on each call (`_PL_predicate` caches it
# in `GD->procedures.drun_initialization2`).
"Call `system:'\$run_initialization'(File, [])` for the source file `sf` (`nothing`: NULL, false); the call's answer (pl-qlf.c)."
function runInitialization(
    gd::PL_global_data{T}, ld::PL_local_data{T}, sf::Union{Nothing, SourceFile{T}}
)::Bool where {T}
    rc = false

    if sf !== nothing
        fid = PL_open_foreign_frame(ld)
        av = PL_new_term_refs(ld, 2)
        pred = lookupProcedure(
            mk_sym(T, Symbol("\$run_initialization")), 2, MODULE_system(gd)
        )

        PL_put_atom(ld, av, sf.name)
        PL_put_nil(ld, av + 1)
        rc = PL_call_predicate(gd, ld, MODULE_system(gd), PL_Q_NORMAL, pred, av)

        PL_discard_foreign_frame(ld, fid)
    end

    return rc
end

# ── the writer's side of the XR table, the source marks and the trailer (QLFB; pl-qlf.c:2408-2523, 2578-2590, 3200-3321, 3981-3995) ─────
# The codes of the XR entries are the ones the reader (`loadXRc`) of another line of this port holds; the same names and values.

# (pl-qlf.c:199-213)
# PORT: pl-qlf.c XR_REF
"The codes of the XR (cross reference) entries a state file holds: a reference to an earlier entry, `[]`, the list functor's name, ... (pl-qlf.c)."
const XR_REF = 0
# PORT: pl-qlf.c XR_NIL
const XR_NIL = 1
# PORT: pl-qlf.c XR_CONS
const XR_CONS = 2
# PORT: pl-qlf.c XR_ATOM
const XR_ATOM = 3
# PORT: pl-qlf.c XR_FUNCTOR
const XR_FUNCTOR = 4
# PORT: pl-qlf.c XR_PRED
const XR_PRED = 5
# PORT: pl-qlf.c XR_INT
const XR_INT = 6
# PORT: pl-qlf.c XR_FLOAT
const XR_FLOAT = 7
# PORT: pl-qlf.c XR_STRING
const XR_STRING = 8
# PORT: pl-qlf.c XR_FILE
const XR_FILE = 9
# PORT: pl-qlf.c XR_MODULE
const XR_MODULE = 10
# PORT: pl-qlf.c XR_BLOB
const XR_BLOB = 11
# PORT: pl-qlf.c XR_BLOB_TYPE
const XR_BLOB_TYPE = 12
# PORT: pl-qlf.c XR_STRING_UTF8
const XR_STRING_UTF8 = 13
# PORT: pl-qlf.c XR_NULL
const XR_NULL = 14

# PORT: pl-qlf.c freeXRSymbol
# (pl-qlf.c:2408-2420)
# DIVERGES: the body is empty and `initXR` makes the table without this hook. The test is `isAtom` of the key with bit 0 cleared; the key of an
# atom is its word (`savedXRConstant`), whose tag TAG_ATOM (5) has bit 0 set, so the cleared word has the tag 4 and the test is false for
# every key: the reference `savedXRConstant` took stays.
"Release one entry (`name` -> `value`) of the saved XR table: no key passes the test, so nothing is released (pl-qlf.c)."
function freeXRSymbol(name::UInt64, value::UInt64)::Nothing
    return nothing
end

# ORIGINAL (QLFB): upstream's key of a pointer in `savedXRTable` is the pointer, 4-byte aligned, so a constant (an atom or a functor word,
# `w&0x3 != 0`) cannot conflict. A Julia object has no address: its key is its `objectid` shifted two bits left, which leaves the two low bits
# zero as an aligned pointer's are.
"The key under which the pointer-like object `p` is saved in the XR table."
_xr_pointer_key(p)::UInt64 = (objectid(p) % UInt64) << 2

"The type of `XRNullPointer`: no field, one value."
struct XRNullPointerType end

# PORT: pl-qlf.c XRNullPointer
# (`static int XRNullPointer = 0`, pl-qlf.c:2511)
# DIVERGES: a `static int` is an address of mutable storage; module-level state is forbidden here (test/test_lint_globals.jl), and the key of a
# NULL needs only an object of its own identity: the one value of an empty immutable type (`XRNullPointerType`, above).
"The object whose key stands for a NULL pointer in the saved XR table (pl-qlf.c `XRNullPointer`)."
const XRNullPointer = XRNullPointerType()

# PORT: pl-qlf.c savedXR
# (pl-qlf.c:2459-2477)
# DIVERGES: `ld` is an argument (`DECL_LD`, `addNewHTable`'s warning goes to its messages); `xr` is its table key, the `void *` of
# `ptr2key(xr)`: for a pointer `_xr_pointer_key`, for a constant its word (`savedXRConstant`).
"If the key `key` was saved before, write a reference to its entry and return true; else give it the next id and return false (pl-qlf.c)."
function savedXR(ld::PL_local_data{T}, state::wic_state, key::UInt64)::Bool where {T}
    tbl = state.savedXRTable::Table{Nothing, Nothing}
    id = lookupHTable(tbl, key) % UInt32            # (uint32_t) lookupHTable(...)

    if id != 0
        fd = state.wicFd::IOSTREAM

        Sputc(XR_REF, fd)
        qlfPutUInt32(id, fd)

        return true
    else
        state.savedXRTableId += 1
        id = state.savedXRTableId % UInt32          # dubious cast
        addNewHTable(ld, tbl, key, UInt64(id))
    end

    return false
end

# PORT: pl-qlf.c savedXRConstant
# (pl-qlf.c:2480-2503)
# DIVERGES: `w` is the word of an atom or a functor (`tag(w) == TAG_ATOM` and `w&0x3 != 0` are asserted by the caller's word); a new atom
# is registered after `savedXR` added it, and keeps that reference (`freeXRSymbol`).
# af9e2e7e makes the key `w|0x1` (:2500) and asserts the tag alone; TAG_ATOM is 5, bit 0 is set in every such word, so the key is `w` itself.
"`savedXR` of the constant word `w` (an atom or a functor), as upstream's table key (pl-qlf.c)."
function savedXRConstant(ld::PL_local_data{T}, state::wic_state, w::UInt64)::Bool where {T}
    (w & 0x3) != 0 || error("savedXRConstant: a constant cannot conflict with a pointer")
    saved = savedXR(ld, state, w)
    !saved && isAtomW(w) && PL_register_atom(ld.atoms, w, ld)  # a new entry: PL_register_atom(word2atom(w))
    return saved
end

# PORT: pl-qlf.c savedXRPointer
# (pl-qlf.c:2513-2522)
# DIVERGES: `p` is an object (`nothing`: NULL), its key `_xr_pointer_key`; a NULL is saved as `XRNullPointer`, as upstream.
"`savedXR` of the pointer-like object `p`; NULL is saved as the address of `XRNullPointer` (pl-qlf.c)."
function savedXRPointer(ld::PL_local_data{T}, state::wic_state, p)::Bool where {T}
    p === nothing && return savedXR(ld, state, _xr_pointer_key(XRNullPointer))
    return savedXR(ld, state, _xr_pointer_key(p))
end

# PORT: pl-qlf.c saveXRBlobType
# (pl-qlf.c:2578-2590)
# DIVERGES: `PL_blob_t` is an immutable value here (src/SWI-Prolog.jl), so its key is the `objectid` of its flags and name.
"Save the blob type `type` in the state file: a reference when saved before, else `XR_BLOB_TYPE` and its name (pl-qlf.c)."
function saveXRBlobType(
    ld::PL_local_data{T}, state::wic_state, type::PL_blob_t
)::Nothing where {T}
    fd = state.wicFd::IOSTREAM

    savedXRPointer(ld, state, type) && return nothing

    Sputc(XR_BLOB_TYPE, fd)
    qlfPutString(type.name, STR_NOLEN, fd)
    return nothing
end

# PORT: pl-qlf.c sourceMark
# SYNC: 11.1.4 f3321f88d
# (pl-qlf.c:3285-3300)
"Record the stream position of the source being written as the next source mark, if marks are kept (pl-qlf.c)."
function sourceMark(state::wic_state)::Nothing
    if state.has_source_marks
        pm = source_mark(Stell64(state.wicFd::IOSTREAM), nothing)
        tail = state.source_mark_tail

        if tail !== nothing
            tail.next = pm
            state.source_mark_tail = pm
        else
            state.source_mark_tail = pm
            state.source_mark_head = pm
        end
    end
    return nothing
end

# PORT: pl-qlf.c writeSourceMarks
# SYNC: 11.1.4 f3321f88d
# (pl-qlf.c:3303-3321)
# DIVERGES: the marks are not freed (`freeHeap`); the list is dropped when the head is cleared.
# The trailer holds unsigned four-byte offsets: a mark that does not fit raises `representation_error(qlf_source_mark)`.
"Write the source marks, each as a 4-byte unsigned integer, and then their count; false when a mark does not fit or a write failed; the list is emptied (pl-qlf.c)."
function writeSourceMarks(ld::PL_local_data{T}, state::wic_state{T})::Bool where {T}
    n = 0
    pm = state.source_mark_head
    fd = state.wicFd::IOSTREAM
    rc = Sferror(fd) == 0

    while pm !== nothing
        pn = pm.next

        if rc &&
            (pm.file_index < 0 || pm.file_index > typemax(UInt32) || n == typemax(Int32))
            rc = PL_representation_error(ld, "qlf_source_mark")
        end
        rc && (rc = qlfPut4BytesInt(pm.file_index % UInt32, fd))
        n += 1
        pm = pn
    end
    state.source_mark_head = nothing
    state.source_mark_tail = nothing

    return rc && qlfPut4BytesInt(n % UInt32, fd)
end

# PORT: pl-qlf.c writeWicTrailer
# (pl-qlf.c:3199-3216)
# DIVERGES: `remove_string(state->wicFile)` frees a copy; the name is a `String` here, so the field is only cleared. `ld` is an
# argument (`destroyXR`).
"End a saved state: close the predicate, `X`, destroy the XR administration, `T`, and forget the stream and the file name (pl-qlf.c)."
function writeWicTrailer(ld::PL_local_data, state::wic_state)::Bool
    fd = state.wicFd::IOSTREAM

    closePredicateWic(state)
    Sputc(Int('X'), fd)
    destroyXR(ld, state)
    Sputc(Int('T'), fd)

    state.wicFd = nothing
    if state.wicFile !== nothing
        state.wicFile = nothing
    end

    return true
end

# PORT: pl-qlf.c qlfSaveFileName
# (pl-qlf.c:3980-3993)
# DIVERGES: the text of the atom is its UTF-8 `String` (`PL_mb_text(&text, REP_UTF8)` leaves the text with the BYTE length of its UTF-8 form,
# pl-text.c:1169); a blob has no text (`get_atom_text` fails): nothing is written. No `PL_STRINGS_MARK`: the text is not on a buffer stack.
"Write the file name `name` to the state file as a length-prefixed UTF-8 string (pl-qlf.c)."
function qlfSaveFileName(state::wic_state, name::T)::Bool where {T}
    is_blob(name) && return true
    text = sym_text(name)

    qlfPutString(text, UInt(ncodeunits(text)), state.wicFd::IOSTREAM)
    return true
end

# ── the save side of the XR table and of terms, the labels, the GMP numbers (QLFB7a; pl-qlf.c:2313-2871, pl-fli.c:951) ─────────────────
# The words are the reader's (`loadXRc`): an atom word, a functor word, a tagged integer or a value-table word; a pointer is `_xr_pointer_key`'s.

# PORT: pl-qlf.c putAtom
# (pl-qlf.c:2313-2352)
# DIVERGES: `ld` is an argument; `w` is the atom word; `PL_find_blob_type("text")` is `text_atom`. The `save` hook takes the local data
# first and is called through `Base.invokelatest` (a function held in a field); `Sdprintf` writes to `Serror(ld)`.
"Write the atom or blob `w` (mapped through the state's `idMap` when it has an entry): `XR_ATOM` and its text, or `XR_BLOB`, its type and its data (pl-qlf.c)."
function putAtom(ld::PL_local_data{T}, state::wic_state, w::UInt64)::Nothing where {T}
    fd = state.wicFd::IOSTREAM

    idm = state.idMap
    if idm !== nothing
        mapped = lookupHTable(idm, w)
        if mapped != 0
            @assert isAtomW(mapped)
            w = mapped
        end
    end

    a = atomValue(ld.atoms, w)
    if a.type != text_atom
        Sputc(XR_BLOB, fd)
        saveXRBlobType(ld, state, a.type)
        save = a.type.save
        if save !== nothing
            if !(Base.invokelatest(save, ld, w, fd)::Bool)     # (*a->type->save)(a->atom, fd)
                ex = PL_exception(ld, 0)
                if ex != 0                          # see (*) upstream: the error goes on the stream
                    Sset_exception(ld, fd, ex)
                    PL_clear_exception(ld)
                else
                    Sdprintf(
                        Serror(ld)::IOSTREAM, "Blob save hook for type %s failed\n",
                        a.type.name
                    )
                    Sseterr(fd, SIO_FERR, "Failed to save blob")
                end
            end
        else
            qlfPutString(a.name, UInt(a.length), fd)
        end
    else
        Sputc(XR_ATOM, fd)
        qlfPutString(a.name, UInt(a.length), fd)
    end
    return nothing
end

# PORT: pl-qlf.c saveXR
# (pl-qlf.c:2525-2574)
# DIVERGES: `ld` is an argument; a number or a string is a value-table word, read as its value (`_value_term`; a term type that tags no integer
# holds even a small one there: `_untagged_int`, within the tagged range as `isTaggedInt` is), a string is `XR_STRING` when all its code points
# fit a byte (`getCharsString`: ISO Latin-1 bytes) else `XR_STRING_UTF8`; `ATOM_dot` is the symbol of the list constructor as `loadXRc` makes it;
# upstream's `assert(0)` (a big integer, a rational, a functor word, a non-text compound) is a Julia `error`.
"Write the XR entry of the word `xr`: a tagged integer, a float, a string, `[]`, the list constructor, a reference to an entry saved before, or the new atom (pl-qlf.c)."
function saveXR(ld::PL_local_data{T}, state::wic_state, xr::UInt64)::Nothing where {T}
    fd = state.wicFd::IOSTREAM

    if isTaggedIntW(xr)
        Sputc(XR_INT, fd)
        qlfPutInt64(valInt(xr), fd)
        return nothing
    elseif !isAtomW(xr) && !isFunctor(xr)           # a value-table word
        i = _untagged_int(ld, xr)
        if i !== nothing && PLMINTAGGEDINT <= i <= PLMAXTAGGEDINT
            Sputc(XR_INT, fd)
            qlfPutInt64(i, fd)
            return nothing
        end

        v = _value_term(ld, xr)
        nk = number_kind(v)
        if nk == NUM_FLOAT
            Sputc(XR_FLOAT, fd)
            qlfPutDouble(float_value(v), fd)
            return nothing
        elseif nk == NUM_STRING
            cps = UInt32[UInt32(c) for c in string_value(v)]

            if all(<=(UInt32(0xff)), cps)
                Sputc(XR_STRING, fd)
                qlfPutString(UInt8[UInt8(c) for c in cps], UInt(length(cps)), fd)
            else
                Sputc(XR_STRING_UTF8, fd)
                qlfPutStringW(cps, UInt(length(cps)), fd)
            end
            return nothing
        end
        error(
            "saveXR: assertion failed (a word that is no tagged integer, float, string or atom): $xr"
        )  # assert(0)
    end

    if xr == ld.atom_nil_w
        Sputc(XR_NIL, fd)
        return nothing
    end
    if xr == ATOM_dot
        Sputc(XR_CONS, fd)
        return nothing
    end

    savedXRConstant(ld, state, xr) && return nothing

    if isAtomW(xr)
        putAtom(ld, state, xr)
        return nothing
    end

    error("saveXR: assertion failed (not an atom): $xr")                                              # assert(0)
end

# PORT: pl-qlf.c saveXRModule
# (pl-qlf.c:2592-2608)
# DIVERGES: `m` is a `module_t` or `nothing` (NULL); the name is its symbol's atom word (`m.atom`).
"Write the XR entry of the module `m`: `XR_NULL`, a reference to an entry saved before, or `XR_MODULE` and its name (pl-qlf.c)."
function saveXRModule(
    ld::PL_local_data{T}, state::wic_state, m::Union{Nothing, module_t{T}}
)::Nothing where {T}
    fd = state.wicFd::IOSTREAM

    if m === nothing
        Sputc(XR_NULL, fd)
        return nothing
    end

    savedXRPointer(ld, state, m) && return nothing

    Sputc(XR_MODULE, fd)
    saveXR(ld, state, _atom_word!(ld, m.atom))
    return nothing
end

# PORT: pl-qlf.c saveXRFunctor
# (pl-qlf.c:2613-2633)
# DIVERGES: `ld` is an argument (its functor table); `f` is the functor word.
"Write the XR entry of the functor `f` (mapped through the state's `idMap`): a reference to an entry saved before, or `XR_FUNCTOR`, its name and its arity (pl-qlf.c)."
function saveXRFunctor(ld::PL_local_data{T}, state::wic_state, f::UInt64)::Nothing where {T}
    fd = state.wicFd::IOSTREAM

    savedXRConstant(ld, state, f) && return nothing

    idm = state.idMap
    if idm !== nothing
        mapped = lookupHTable(idm, f)
        mapped != 0 && (f = mapped)
    end

    Sputc(XR_FUNCTOR, fd)
    saveXR(ld, state, nameFunctor(ld.functors, f))
    qlfPutInt64(Int64(arityFunctor(ld.functors, f)), fd)
    return nothing
end

# PORT: pl-qlf.c saveXRProc
# (pl-qlf.c:2638-2649)
# DIVERGES: the functor of the definition is looked up by its name and arity (`lookupFunctorDef`); its module is the index `module_` in the
# database's module table (0: NULL).
"Write the XR entry of the procedure `p`: a reference to an entry saved before, or `XR_PRED`, its functor and its module (pl-qlf.c)."
function saveXRProc(
    ld::PL_local_data{T}, state::wic_state, p::Procedure{T}
)::Nothing where {T}
    fd = state.wicFd::IOSTREAM

    savedXRPointer(ld, state, p) && return nothing

    def = p.definition
    Sputc(XR_PRED, fd)
    saveXRFunctor(
        ld, state, lookupFunctorDef(ld.functors, _atom_word!(ld, def.name), def.arity)
    )
    saveXRModule(ld, state, def.module_ == 0 ? nothing : _query_gd(ld).modules[def.module_])
    return nothing
end

# PORT: pl-qlf.c saveXRSourceFile
# (pl-qlf.c:2661-2679)
# DIVERGES: `f` is a `SourceFile` or `nothing` (NULL).
"Write the XR entry of the source file `f`: a reference to an entry saved before, or `XR_FILE`, its status, name and modification time; `-` for none (pl-qlf.c)."
function saveXRSourceFile(
    ld::PL_local_data{T}, state::wic_state, f::Union{Nothing, SourceFile{T}}
)::Nothing where {T}
    fd = state.wicFd::IOSTREAM

    savedXRPointer(ld, state, f) && return nothing

    Sputc(XR_FILE, fd)

    if f !== nothing
        Sputc(src_file_status(f), fd)
        saveXR(ld, state, _atom_word!(ld, f.name))
        qlfPutDouble(f.mtime, fd)
    else
        Sputc(Int('-'), fd)
    end
    return nothing
end

# PORT: pl-qlf.c do_save_qlf_term
# (pl-qlf.c:2685-2710)
# DIVERGES: `t` is a term reference (upstream: a `Word`), dereferenced on the cells (`_deref_loc`); the arguments are visited through one fresh
# term reference per compound (`_PL_get_arg`); `FUNCTOR_dvard1` is the compound `'$VAR$'/1` (its name's atom word and arity 1), its argument a
# tagged integer; a `$expr/n` compound of the kernel has no upstream counterpart and is an `error`, as is a variable (`assert(isAtomic(*t))`).
"Write the term `t` refers to: `v` and the number of a `'\$VAR\$'(N)`, `t`, the functor and the arguments of a compound, else the XR entry of the atomic (pl-qlf.c)."
function do_save_qlf_term(
    ld::PL_local_data{T}, state::wic_state, t::term_t
)::Nothing where {T}
    fd = state.wicFd::IOSTREAM
    k, w, _ = _deref_loc(ld, -(t + 1))

    if k == DU_WORD && _is_gcompound(w)
        f = ld.gstack[valPtr(w)]
        fname = nameFunctor(ld.functors, f)
        fname == ld.atom_dexpr &&
            error("do_save_qlf_term: a \$expr compound has no saved form")
        arity = arityFunctor(ld.functors, f)

        if arity == 1 && fname == _atom_word!(ld, mk_sym(T, Symbol("\$VAR\$")))     # f == FUNCTOR_dvard1
            c = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, t, c)
            ka, wa, _ = _deref_loc(ld, -(c + 1))
            (ka == DU_VALUE && isTaggedIntW(wa)) ||
                error("do_save_qlf_term: the argument of \$VAR\$/1 is no tagged integer")
            id = valInt(wa) % Int32                 # (int)valInt(argTerm(*t, 0))

            Sputc(Int('v'), fd)
            qlfPutInt64(Int64(id), fd)
        else
            c = PL_new_term_ref(ld)

            Sputc(Int('t'), fd)
            saveXRFunctor(ld, state, f)
            for n in 1:arity
                _PL_get_arg(ld, n, t, c)
                do_save_qlf_term(ld, state, c)
            end
        end
    else
        (k == DU_WORD || k == DU_VALUE) ||
            error("do_save_qlf_term: assertion failed (not atomic)")                # assert(isAtomic(*t))
        saveXR(ld, state, w)
    end
    return nothing
end

# PORT: pl-qlf.c saveQlfTerm
# (pl-qlf.c:2715-2745)
# DIVERGES: the `DEBUG` output is left out; `options.functor` is the name of `FUNCTOR_dvard1`, `'\$VAR\$'` (see `nv_options`); the foreign frame is
# opened and discarded around the numbering, as upstream, which undoes the bindings of `numberVars`.
"Write the term `t` to the state file: the number of its variables (`numberVars` with `'\$VAR\$'/1`), then the term; the bindings are undone (pl-qlf.c)."
function saveQlfTerm(ld::PL_local_data{T}, state::wic_state, t::term_t)::Bool where {T}
    fd = state.wicFd::IOSTREAM
    rc = true
    cid = PL_open_foreign_frame(ld)

    options = nv_options{T}(mk_sym(T, Symbol("\$VAR\$")), 0, AV_SKIP, 0, true)
    nvars = numberVars(ld, t, options, 0)

    if nvars != NV_ERROR
        qlfPutInt64(Int64(nvars), fd)
        do_save_qlf_term(ld, state, t)
    else
        rc = false
    end

    PL_discard_foreign_frame(ld, cid)

    return rc
end

# PORT: pl-qlf.c push_wlabel
# (pl-qlf.c:2777-2823)
# DIVERGES: `to` is a 1-based position in the code (0: NULL); the `clause` argument and the `DEBUG` output are dropped; the buffer is a vector, kept
# in the order of the C's (`memmove` is `insert!`), and `addBuffer(&buf, current)` pushes a COPY (the `vm_wlabel` is a mutable struct); the answer is the
# label itself (`&state->current` or an entry of the buffer: a reference).
"Record a label at the code position `to` and answer it: the current label, or a new one before the buffered labels of lower position (pl-qlf.c)."
function push_wlabel(state::vm_wlabel_state, to::Int)::vm_wlabel
    cur = state.current

    if cur.address != 0
        if to == cur.address
            return cur
        elseif to < cur.address
            push!(state.buf, vm_wlabel(cur.address, cur.id))
            cur.address = to
            state.next_id += UInt32(1)
            cur.id = state.next_id
            return cur
        else
            buf = state.buf
            prev = length(buf) + 1                  # top

            while prev > 1 && to > buf[prev - 1].address
                prev -= 1
            end
            if prev > 1 && buf[prev - 1].address == to
                return buf[prev - 1]
            else
                state.next_id += UInt32(1)
                insert!(buf, prev, vm_wlabel(to, state.next_id))
                return buf[prev]
            end
        end
    else
        cur.address = to
        state.next_id += UInt32(1)
        cur.id = state.next_id
        return cur
    end
end

# PORT: pl-qlf.c emit_wlabels
# (pl-qlf.c:2826-2836)
# DIVERGES: `here` is a 1-based position in the code; `state->current = popBuffer(...)` copies the popped entry's fields into `current`, which stays the
# same object (a label `push_wlabel` answered may alias it).
"Write a `V_LABEL` and its id for every label standing at the code position `here` (pl-qlf.c)."
function emit_wlabels(state::vm_wlabel_state, here::Int, fd::IOSTREAM)::Nothing
    cur = state.current

    while cur.address == here
        qlfPutUInt32(UInt32(V_LABEL), fd)
        qlfPutUInt32(cur.id, fd)

        if !isempty(state.buf)
            e = pop!(state.buf)
            cur.address = e.address
            cur.id = e.id
        else
            cur.address = 0
        end
    end
    return nothing
end

# PORT: pl-qlf.c put_mpz_size
# (pl-qlf.c:2841-2852)
# DIVERGES: the number is a `BigInt`; `mpz_sizeinbase(mpz, 2)` is `ndigits(abs(mpz), base=2)` (1 for 0, as GMP's); the size is the answer (`*szp`).
"Write the header of the GMP number `mpz`: its size in bytes, negative for a negative number; answer the size (pl-qlf.c)."
function put_mpz_size(fd::IOSTREAM, mpz::BigInt)::Int
    size = (ndigits(abs(mpz); base=2) + 7) ÷ 8
    hdrsize = mpz < 0 ? -size : size

    qlfPutInt64(Int64(hdrsize), fd)
    return size
end

# PORT: pl-qlf.c put_mpz_bits
# (pl-qlf.c:2855-2871)
# DIVERGES: `mpz_export(buf, &count, 1, 1, 1, 0, mpz)` is the big-endian bytes of the absolute value, none for 0 (`count == 0`, so the `assert` fails for
# 0 as the C's does); no buffer is allocated.
"Write the `size` bytes of the absolute value of the GMP number `mpz`, most significant first (pl-qlf.c)."
function put_mpz_bits(fd::IOSTREAM, mpz::BigInt, size::Int)::Nothing
    a = abs(mpz)
    bytes = UInt8[]

    if !iszero(a)
        hex = string(a; base=16)
        isodd(length(hex)) && (hex = "0" * hex)
        bytes = hex2bytes(hex)
    end
    @assert length(bytes) == size                   # assert(count == size)
    for b in bytes
        Sputc(Int(b), fd)
    end
    return nothing
end

# ── the save side of a clause (QLFB8a; pl-qlf.c:2888-3108) ─────────────────────────────────────────────────────────────────────────────
# DIVERGES (the inverse of the loader's operand builders above; audit D-0408 item 2): the kernel DOES hold what the save side walks: a `Clause`'s
# `codes` (the kernel's opcodes and operand words, `1 + codeTable(op).arguments` words an instruction), `literals` and `procedures`, built by `pl-comp.jl`
# and by `loadPredicate`. The saver names each instruction by the pin's number (`_KERNEL_PIN_OPS`, the inverse of `_PIN_KERNEL_OPS`) and writes each
# operand from the kernel's word as `_qlf_operand!` reads it back: a literal operand is the literal's word (`_word_of!`) for `CA1_DATA`, the float,
# string or GMP number of the literal for `CA1_FLOAT`/`CA1_STRING`/`CA1_MPZ`/`CA1_MPQ`; a call's procedure, a module and a functor are the XR entries of
# `clause.procedures[i]`, `gd.modules[i]` and `functor_operand_word`; a jump is the label of its target (`push_wlabel`). As the loader:
# a kernel instruction with no number in the pin (`_KERNEL_PIN_OPS` -1) is an `error`, and so is a `CA1_FOREIGN`, `CA1_CLAUSEREF`
# or `CA1_TRIE_NODE` operand (upstream's `fatalError` default case).

# ORIGINAL (QLFB8a): the pin's number (0-based, `_PIN_VMI_NAMES`) of the instruction `name`, -1 if the pin has none.
"The number the pin's state file gives the instruction `name` (0-based, pl-vmi.c order), -1 for an instruction the pin has none of."
function _pin_number(name::Symbol)::Int
    for i in 1:length(_PIN_VMI_NAMES)
        _PIN_VMI_NAMES[i] === name && return i - 1
    end
    return -1
end

# ORIGINAL (QLFB8a): for each kernel opcode (index + 1), the pin's number of the instruction of that name, -1 for one the pin has none of.
const _KERNEL_PIN_OPS = ntuple(i -> _pin_number(_CODE_TABLE[i].name), length(_CODE_TABLE))

# ORIGINAL (QLFB8a): the pin's number of the kernel opcode `kop`; -1 if the pin has none (or `kop` is no instruction).
"The pin's number of the kernel's opcode `kop`, -1 if the pin's state file has no such instruction."
function _kernel_pin_op(kop::code)::Int
    kop < length(_KERNEL_PIN_OPS) || return -1
    return _KERNEL_PIN_OPS[Int(kop) + 1]
end

# ORIGINAL (QLFB8a): the integer of a literal that is a big or small integer, as a `BigInt` (the `H_MPZ`/`B_MPZ` literal `_qlf_put_integer!` makes).
"The value of the integer `lit` as a `BigInt`."
function _qlf_literal_bigint(lit)::BigInt
    number_kind(lit) == NUM_INTEGER ||
        error("a CA1_MPZ operand whose literal is no integer")
    return integer_is_int64(lit) ? BigInt(int64_value(lit)) : bigint_value(lit)
end

# ORIGINAL (QLFB8a): the writer of a `CA1_STRING` operand, the inverse of `_qlf_string_operand`. Upstream decides `B` or `W` by the string's storage
# (`*s == 'B'`); the kernel's literal has no storage, so a string whose code points are all below 0x100 is `B`: its length counts the marker byte and its
# bytes are the ISO Latin-1 text; any other string is `W`, the number of code points, the marker and the code points in UTF-8 (the stream's encoding set and
# restored as upstream does).
"Write the string operand `s` of a state file: its length, the marker `B` or `W`, and the text (pl-qlf.c `CA1_STRING`)."
function _qlf_put_string_operand(fd::IOSTREAM, s::AbstractString)::Nothing
    cps = Int[Int(c) for c in s]

    if all(<=(0xff), cps)
        qlfPutInt64(Int64(length(cps) + 1), fd)                 # the length counts the marker
        Sputc(Int('B'), fd)
        for c in cps
            Sputc(c, fd)
        end
    else
        oenc = fd.encoding
        qlfPutInt64(Int64(length(cps)), fd)
        Sputc(Int('W'), fd)
        fd.encoding = ENC_UTF8
        try
            for c in cps
                Sputcode(c, fd)
            end
        finally
            fd.encoding = oenc
        end
    end
    return nothing
end

# PORT: pl-qlf.c saveWicClause as _qlf_save_operand!
# (the operand loop of saveWicClause, pl-qlf.c:2974-3104)
# DIVERGES: see the block above; `name` is the instruction (the kernel's name for the pin's), `pc` the 1-based position of its first word in `clause.codes`
# (upstream's `si`), `w` the operand word, `nargs` the instruction's word count after the opcode (`stepPC(si) = si + 1 + arguments`). `CA1_PROC` and
# `CA1_LPROC` take the procedure at the 1-based index `w` of `clause.procedures`; `CA1_LPROC` writes the functor of its definition; `CA1_MODULE` the module at
# index `w` of the database's module table (0: NULL); `CA1_FUNC` the functor word the packed operand holds (`functor_operand_word`), of `T_FUNCTOR` and
# `T_TRY_FUNCTOR` the operand itself; `CA1_AFUNC` the functor
# of the 0-based arithmetic function `w` (`functorArithFunction`); `CA1_DATA` the XR word of the literal (an atom word for `H_ATOM`, `B_ATOM`, `L_ATOM`, `T_ATOM`, `T_TRY_ATOM`:
# the literal of the packed operand, or the operand itself where it is the atom word of a compiled trie), a literal that is neither atom nor value (an opaque `NUM_OTHER`) is an `error` from `saveXR`; `CA1_JUMP` the label
# of the target position `pc + 1 + nargs + w` (the loader's `resolve_rlabel` distance); `CA1_INTEGER` the 64-bit integer (of a tagged word its value,
# `_qlf_tagged_integer`); `CA1_VAR`/`CA1_FVAR`/`CA1_CHP` the slot number (`VARNUM`, upstream's `VAR_OFFSET`); the GMP numbers via `put_mpz_size`/`put_mpz_bits`.
"Write the operand word `w` of kind `kind` of the instruction `name` at position `pc` of `clause` to the state file (pl-qlf.c)."
function _qlf_save_operand!(
    ld::PL_local_data{T}, state::wic_state{T}, clause::Clause{T}, lstate::vm_wlabel_state,
    name::Symbol, kind::UInt8, w::code, pc::Int,
    nargs::Int, n::Int
)::Nothing where {T}
    fd = state.wicFd::IOSTREAM
    gd = _query_gd(ld)

    if kind == CA1_PROC
        saveXRProc(ld, state, clause.procedures[Int(w)])
    elseif kind == CA1_LPROC
        def = clause.procedures[Int(w)].definition
        saveXRFunctor(
            ld, state, lookupFunctorDef(ld.functors, _atom_word!(ld, def.name), def.arity)
        )
    elseif kind == CA1_MODULE
        saveXRModule(ld, state, w == 0 ? nothing : gd.modules[Int(w)])
    elseif kind == CA1_FUNC
        trie_op = name === :T_FUNCTOR || name === :T_TRY_FUNCTOR
        saveXRFunctor(ld, state, trie_op ? word(w) : functor_operand_word(w))
    elseif kind == CA1_AFUNC
        (aname, aarity) = functorArithFunction(Int(w))
        saveXRFunctor(
            ld,
            state,
            lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, aname)), aarity)
        )
    elseif kind == CA1_DATA && (name === :T_ATOM || name === :T_TRY_ATOM) && (w >> 32) == 0
        saveXR(ld, state, word(w))                              # a compiled trie's: the atom word itself (`_trie_atom_word`)
    elseif kind == CA1_DATA
        lit =
            if (
                name === :H_ATOM || name === :B_ATOM || name === :L_ATOM ||
                name === :T_ATOM || name === :T_TRY_ATOM
            )
                atom_literal(w)
            else
                Int(w)
            end
        saveXR(ld, state, _word_of!(ld, clause.literals[lit]))
    elseif kind == CA1_JUMP
        lbl = push_wlabel(lstate, pc + 1 + nargs + Int(reinterpret(Int64, w)))
        qlfPutUInt32(lbl.id, fd)
    elseif kind == CA1_INTEGER
        qlfPutInt64(_qlf_tagged_integer(name) ? valInt(w) : reinterpret(Int64, w), fd)
    elseif kind == CA1_VAR || kind == CA1_FVAR || kind == CA1_CHP
        qlfPutInt64(Int64(VARNUM(w)), fd)
    elseif kind == CA1_WORD
        qlfPutInt64(reinterpret(Int64, w), fd)                  # bp = code_get_word(bp, &w); qlfPutInt64((sword)w, fd)
    elseif kind == CA1_FLOAT
        qlfPutDouble(float_value(clause.literals[Int(w)]), fd)
    elseif kind == CA1_STRING
        _qlf_put_string_operand(fd, string_value(clause.literals[Int(w)]))
    elseif kind == CA1_MPZ
        x = _qlf_literal_bigint(clause.literals[Int(w)])
        sz = put_mpz_size(fd, x)
        put_mpz_bits(fd, x, sz)
    elseif kind == CA1_MPQ
        q = rational_value(clause.literals[Int(w)])
        num_size = put_mpz_size(fd, numerator(q))
        den_size = put_mpz_size(fd, denominator(q))
        put_mpz_bits(fd, numerator(q), num_size)
        put_mpz_bits(fd, denominator(q), den_size)
    else                                                        # CA1_FOREIGN, CA1_CLAUSEREF, CA1_TRIE_NODE, ...
        fatalError_noreturn(ld, "No support for VM argtype $kind (arg $(n - 1) of $name)")
    end

    return nothing
end

# PORT: pl-qlf.c saveWicClause as _qlf_save_instruction!
# (the instruction loop of saveWicClause, pl-qlf.c:2927-2972)
# DIVERGES: see the block above; the instruction is at the 1-based position `pc` of the clause's code, its number the pin's (`_KERNEL_PIN_OPS`); the
# small-integer instructions (`H_SMALLINT`, `B_SMALLINT`, `A_INTEGER`) are the pseudo ops `V_H_INTEGER`, `V_B_INTEGER`, `V_A_INTEGER` with the value
# (`CODES_PER_WORD` is 1: as in the C, the `*W` forms are not folded in and go by their `CA1_WORD` operand); the instruction must take as many words as the table says and as many operands as it
# has argument kinds. Answers the position of the next instruction.
# DIVERGES: upstream reads the word with a plain `decode(*bp++)`, so a break-point writes `D_BREAK` to the file; here `fetchop` reads the
# instruction the break-point replaced: a saved clause must not hold a break word, which no table entry would resolve after a load
# (pinned by test/core_lang/test_s13brk7_swipl.jl: the same bytes with and without a break-point).
"Write the instruction at position `pc` of `clause` (its label records first, then its pin number and operands); answer the position after it (pl-qlf.c)."
function _qlf_save_instruction!(
    ld::PL_local_data{T}, state::wic_state{T}, clause::Clause{T}, lstate::vm_wlabel_state,
    pc::Int
)::Int where {T}
    fd = state.wicFd::IOSTREAM
    kop = fetchop(_query_gd(ld), clause.codes, pc)
    info = codeTable(kop)
    name = info.name
    nargs = info.arguments

    emit_wlabels(lstate, pc, fd)                                # emit_wlabels(&lstate, si, fd)
    pc + nargs <= length(clause.codes) ||
        error(
            "the clause ends inside the instruction $name at word $pc (code size $(length(clause.codes)))"
        )

    if name === :H_SMALLINT || name === :B_SMALLINT
        qlfPutUInt32(UInt32(name === :H_SMALLINT ? V_H_INTEGER : V_B_INTEGER), fd)
        qlfPutInt64(valInt(clause.codes[pc + 1]), fd)           # the operand is the tagged word (`consInt`)
        return pc + 1 + nargs
    elseif name === :A_INTEGER
        qlfPutUInt32(UInt32(V_A_INTEGER), fd)
        qlfPutInt64(reinterpret(Int64, clause.codes[pc + 1]), fd)
        return pc + 1 + nargs
    end

    num = _kernel_pin_op(kop)
    num >= 0 ||
        error("the kernel's instruction $name has no number in the state file of the pin")
    qlfPutUInt32(UInt32(num), fd)                               # qlfPutUInt32(op, fd)

    n = 0
    for k in 1:length(info.argtype)
        kind = info.argtype[k]
        kind == 0x00 && break
        n += 1
        _qlf_save_operand!(
            ld, state, clause, lstate, name, kind, clause.codes[pc + k], pc, nargs, k
        )
    end
    n == nargs || error("the operands of $name are $n kinds, the table says $nargs words")

    return pc + 1 + nargs
end

# PORT: pl-qlf.c saveWicClause
# (pl-qlf.c:2901-3108)
# DIVERGES: the clause is a `Clause` of the kernel (the instruction and operand loops above write its `codes`, `literals` and `procedures`), its owner and
# source files are the database's `indexToSourceFile` of `owner_no` and `source_no` (`nothing` for NULL, as for an obfuscated state); `GET_LD` is the
# argument `ld`; `lstate` is a `vm_wlabel_state`; the `DEBUG` lines are dropped; `(uint32_t)` casts are `UInt32`. The loop runs over the code positions
# 1 to `length(clause.codes)` (`ep = bp + code_size`), a label whose target is the end of the code is left out, as upstream's.
"Write the clause `clause` to the state file: the record `C`, its line, owner and source files, variable counts, flags, and its instructions (pl-qlf.c)."
function saveWicClause(
    ld::PL_local_data{T}, state::wic_state{T}, clause::Clause{T}
)::Nothing where {T}
    gd = _query_gd(ld)
    fd = state.wicFd::IOSTREAM
    obf = state.obfuscate != 0

    Sputc(Int('C'), fd)
    qlfPutUInt32(obf ? UInt32(0) : UInt32(clause.line_no), fd)
    saveXRSourceFile(ld, state, obf ? nothing : indexToSourceFile(gd, clause.owner_no))
    saveXRSourceFile(ld, state, obf ? nothing : indexToSourceFile(gd, clause.source_no))
    qlfPutUInt32(UInt32(clause.prolog_vars), fd)
    qlfPutUInt32(UInt32(clause.variables), fd)
    qlfPutUInt32(clauseFlags(clause), fd)
    (clause.flags & CL_SHARED_SLOTS) != 0 && qlfPutUInt32(UInt32(clause.shared_base), fd)

    lstate = vm_wlabel_state()
    init_wlabels(lstate)

    pc = 1
    while pc <= length(clause.codes)
        pc = _qlf_save_instruction!(ld, state, clause, lstate, pc)
    end

    exit_wlabels(lstate)
    return nothing
end

# ── the predicate record and the header of a state file being written (QLFB8b; pl-qlf.c:3144-3196) ─────────────────────────────────────

# PORT: pl-qlf.c openPredicateWic
# (pl-qlf.c:3145-3167)
# DIVERGES: `GET_LD` is the argument `ld`; `def->module` is the index `def.module_` in the database's module table and `LD->modules.source` the index
# `ld.modules_source`; the module's name is the atom word of `m.atom`; the functor of the definition is looked up by its name and arity
# (`lookupFunctorDef`, as `saveXRProc`); `sclass` is the class atom (`ATOM_development` from `addClauseWic`), compared by `predicateFlags`. A definition
# with no module (`module_` 0) is an `error`: upstream's `def->module` is never NULL.
"Start the record of the predicate `def` in the state file unless it is the current one: `P` (in the source module) or `O` and the module, its functor and its flags (pl-qlf.c)."
function openPredicateWic(
    ld::PL_local_data{T}, state::wic_state{T}, def::Definition{T}, sclass::T
)::Nothing where {T}
    if state.currentPred !== def
        fd = state.wicFd::IOSTREAM
        mode = predicateFlags(def, sclass)

        closePredicateWic(state)
        state.currentPred = def

        def.module_ == 0 && error(
            "openPredicateWic: the definition of $(_message_text(def.name))/$(def.arity) has no module"
        )
        if def.module_ != ld.modules_source
            Sputc(Int('O'), fd)
            saveXR(ld, state, _atom_word!(ld, _query_gd(ld).modules[def.module_].atom))
        else
            Sputc(Int('P'), fd)
        end

        saveXRFunctor(
            ld, state, lookupFunctorDef(ld.functors, _atom_word!(ld, def.name), def.arity)
        )
        qlfPutUInt32(mode, fd)
    end
    return nothing
end

# PORT: pl-qlf.c writeWicHeader
# (pl-qlf.c:3180-3196)
# DIVERGES: `systemDefaults.home` is `gd.defaults_home` (`nothing` for NULL: the text `<no home>`); `GET_LD` is an argument for that database.
# Answers true as upstream's `succeed`.
"Write the header of the state file: the magic, the save version, the VM signature and the home directory, and start the XR administration (pl-qlf.c)."
function writeWicHeader(ld::PL_local_data{T}, state::wic_state{T})::Bool where {T}
    fd = state.wicFd::IOSTREAM
    home = _query_gd(ld).defaults_home

    putMagic(saveMagic, fd)
    qlfPutInt64(Int64(PL_QLF_VERSION), fd)
    qlfPutInt64(Int64(VM_SIGNATURE), fd)
    if home !== nothing
        qlfPutString(home, STR_NOLEN, fd)
    else
        qlfPutString("<no home>", STR_NOLEN, fd)
    end

    initXR(state)
    return true
end

# ── opening and closing a state file being written (QLFB8c; pl-qlf.c:3736-3797) ───────────────────────────────────────────────────────

# PORT: pl-qlf.c qlfOpen
# (pl-qlf.c:3737-3774)
# DIVERGES: `ld` is an argument (the file name and the permission error need it); the answer is the new `wic_state` or `nothing` (NULL, with the
# exception raised); `PL_get_file_name(file, &name, 0)` and `AbsoluteFile` are the kernel's (a `String` or `nothing`); `Sopen_file(name, "wbr")` answers
# `(stream, errno)`; `store_string` is the `String` itself; `memset` is `wic_state{T}()`. The state becomes `ld.qlf_write_state` in `'\$qlf_open'/1`
# (QLFB11), where the shell predicates write into it; the boot compiler (`compileFile`) calls the stateless `addClauseWic` (LD2).
"Open the state file named by `file` for writing: the stream, the XR administration, the source marks, the magic, version, VM signature and the absolute file name (pl-qlf.c)."
function qlfOpen(ld::PL_local_data{T}, file::term_t)::Union{Nothing, wic_state{T}} where {T}
    name = PL_get_file_name(ld, file, 0)
    name === nothing && return nothing
    absname = AbsoluteFile(ld, name)
    absname === nothing && return nothing

    (out, _) = Sopen_file(name, "wbr")              # "wb" TRACK_POS
    if out === nothing
        PL_error(ld, "", 0, "", ERR_PERMISSION, mk_sym(T, :write), mk_sym(T, :file), file)
        return nothing
    end

    state = wic_state{T}()
    state.wicFile = name
    state.mkWicFile = name
    state.wicFd = out
    initXR(state)
    initSourceMarks(state)

    putMagic(qlfMagic, out)
    qlfPutInt64(Int64(PL_QLF_VERSION), out)
    qlfPutInt64(Int64(VM_SIGNATURE), out)

    qlfPutString(absname, STR_NOLEN, out)

    return state
end

# PORT: pl-qlf.c qlfClose
# SYNC: 11.1.4 f3321f88d
# (pl-qlf.c:3776-3797)
# DIVERGES: `remove_string` and `freeHeap` have nothing to release; the answer is `Sclose(fd) == 0`. Since QLFB11 `ld.qlf_write_state` is typed, so
# the parent becomes the compiler's state again as upstream's `LD->qlf.write_state = state->parent`.
"Close the state file being written: the open predicate, the source marks, the stream and the XR administration; true when the stream closed without error (pl-qlf.c)."
function qlfClose(ld::PL_local_data{T}, state::wic_state{T})::Bool where {T}
    closePredicateWic(state)
    marks = writeSourceMarks(ld, state)
    if !marks && Sferror(state.wicFd::IOSTREAM) != 0 && ld.exception_term == 0
        reportStreamError(ld, state.wicFd::IOSTREAM)
    end
    rc = Sclose(state.wicFd::IOSTREAM, ld)
    state.wicFd = nothing
    if (!marks || rc != 0) && ld.exception_term == 0
        qlfError(ld, state, "Cannot write QLF file")
    end
    state.wicFile = nothing
    state.mkWicFile = nothing
    destroyXR(ld, state)

    ld.qlf_write_state = state.parent               # LD->qlf.write_state = state->parent

    return marks && rc == 0
end

# PORT: pl-qlf.c qlfSaveSource
# (pl-qlf.c:3996-4009)
# DIVERGES: `src_file_status` answers the status byte as an `Int`; the name and its hash are written from the file's name atom.
"Write the entry `F` of the source file `f` (its name, content hash, modification time and status) and make it the current source (pl-qlf.c)."
function qlfSaveSource(state::wic_state{T}, f::SourceFile{T})::Bool where {T}
    fd = state.wicFd::IOSTREAM

    sourceMark(state)
    Sputc(Int('F'), fd)
    qlfSaveFileName(state, f.name)
    qlfSaveFileHash(state, f.name)
    qlfPutDouble(f.mtime, fd)
    Sputc(src_file_status(f), fd)
    state.currentSource = f

    return true
end

# ── the parts of a state file being written (QLFB8c; pl-qlf.c:4011-4098) ──────────────────────────────────────────────────────────────

# PORT: pl-qlf.c qlfStartModule
# (pl-qlf.c:4013-4055)
# DIVERGES: `GET_LD` is the argument `ld`; the module's name and class are atom words (`m.atom`, `m.class`); its file is the database's source file at the
# index `m.file` (0: NULL, `indexToSourceFile`); its supers are indexes in the module table; the public table is walked by
# `_public_in_order` (src/pl-modul.jl), so the `E` records may still differ in order from swipl's where a functor's word does (a state file
# loads the same: `loadModuleProperties` reads them as a set); each functor is looked up by the predicate's
# name and arity (`lookupFunctorDef`). The `DEBUG` lines are dropped.
"Start a module in the state file: `Q`, `M`, the name, its source file and line (or `-`), its class, its supers and the functors it exports, then `X` (pl-qlf.c)."
function qlfStartModule(
    ld::PL_local_data{T}, state::wic_state{T}, m::module_t{T}
)::Bool where {T}
    gd = _query_gd(ld)
    fd = state.wicFd::IOSTREAM

    closePredicateWic(state)
    Sputc(Int('Q'), fd)
    Sputc(Int('M'), fd)
    saveXR(ld, state, _atom_word!(ld, m.atom))

    f = m.file == 0 ? nothing : indexToSourceFile(gd, m.file)
    if f !== nothing
        qlfSaveSource(state, f)
        qlfPutInt64(Int64(m.line_no), fd)
    else
        Sputc(Int('-'), fd)
    end

    Sputc(Int('C'), fd)
    saveXR(ld, state, _atom_word!(ld, m.class))
    for s in (@atomic :acquire m.supers)
        Sputc(Int('S'), fd)
        saveXR(ld, state, _atom_word!(ld, gd.modules[s].atom))
    end

    for proc in _public_in_order(gd, ld, m)
        def = proc.definition

        Sputc(Int('E'), fd)
        saveXRFunctor(
            ld, state, lookupFunctorDef(ld.functors, _atom_word!(ld, def.name), def.arity)
        )
    end

    Sputc(Int('X'), fd)

    return true
end

# PORT: pl-qlf.c qlfStartSubModule
# (pl-qlf.c:4057-4067)
# DIVERGES: `GET_LD` is the argument `ld`.
"Start a sub-module part in the state file: `M` and the module's name (pl-qlf.c)."
function qlfStartSubModule(
    ld::PL_local_data{T}, state::wic_state{T}, m::module_t{T}
)::Bool where {T}
    fd = state.wicFd::IOSTREAM

    closePredicateWic(state)
    Sputc(Int('M'), fd)
    saveXR(ld, state, _atom_word!(ld, m.atom))

    return true
end

# PORT: pl-qlf.c qlfStartFile
# (pl-qlf.c:4069-4079)
"Start the part of the source file `f` in the state file: `Q` and the source entry (pl-qlf.c)."
function qlfStartFile(state::wic_state{T}, f::SourceFile{T})::Bool where {T}
    fd = state.wicFd::IOSTREAM

    closePredicateWic(state)
    Sputc(Int('Q'), fd)
    qlfSaveSource(state, f)

    return true
end

# PORT: pl-qlf.c qlfEndPart
# (pl-qlf.c:4081-4090)
"End the current part of the state file: close the open predicate and write `X` (pl-qlf.c)."
function qlfEndPart(state::wic_state)::Bool
    fd = state.wicFd::IOSTREAM

    closePredicateWic(state)
    Sputc(Int('X'), fd)

    return true
end
