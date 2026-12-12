# UPSTREAM: swipl-devel src/pl-proc.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-proc.h @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-util.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-index.c @ 18168e629eab
# UPSTREAM: swipl-devel src/pl-tabling.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-proc.c: ported (b94d7de5 commit 3, 38281d6b commit 2, ea1b569b backport).
# pl-util.c here (the third UPSTREAM header, since OPEN-ROWS-1b; its PORT markers since CLAPROC2): `predicateName` (pl-util.c:137) as `_autoload_predicate_name`, `isUserSystemPredicate` (pl-util.c:295) and `clauseNo` (pl-util.c:262); the other functions of pl-util.c are not in this file.
# PREDICATES AND THEIR CLAUSE LISTS — SWI-Prolog's pl-proc.c, as far as the clause database goes:
# allocating a predicate (`lookupProcedure`); the checks `assert_term` (src/pl-comp.jl) makes
# before it compiles a clause (`get_head_functor`, `checkModifySystemProc`, since V9c); adding a
# clause (`assertDefinition!`, which stamps it with a new generation of the database); retracting one (`retract_clause!`, which only sets
# its erased generation — the LOGICAL UPDATE VIEW: an enumeration started earlier still sees it);
# clause garbage collection, which unlinks erased clauses once no generation in use can see them
# (`pl_garbage_collect_clauses!`, `cleanDefinition!`, the dirty-definition records `ddi_*`); and
# the predicates `retract/1` and `retractall/1`.
#
# The database is a `PL_global_data` (`gd`, upstream's GD) and a `PL_local_data` (`ld`, LD),
# passed explicitly (src/pl-global.jl).
#
# UNIFICATION is not ported yet (the `unify` subsystem). Where `retract/1` and `retractall/1`
# unify a clause with their argument (`decompile`, `decompileHead`), the caller passes that test
# as a function; their control flow — the enumeration, the generations, the retracting — is
# upstream's. Answers go to a SINK, the kernel's model of nondeterminism: called per answer, it
# returns false to cut. Since NF2, `retract/1` is registered as upstream's NON-DETERMINISTIC foreign
# predicate (`pl_retract1_va`, its state in a pool, docs/architecture.md "Non-deterministic built-ins");
# the sink `pl_retract!` stays for its Julia callers until they are re-pointed (audit D-0136 Q3).
#
# NOT PORTED: reload (the `fromfile` use of `removeClausesPredicate!`), transactions, update
# events, the clause GC thread and its trigger (`considerClauseGC`: clause GC runs when
# `pl_garbage_collect_clauses!` is called), memory accounting and reclamation (the garbage
# collector's), statistics and the debug checks.

# PORT: pl-proc.c resetProcedure as _userpred
# DIVERGES: only `bool userpred = stringAtom(def->functor->name)[0] != '$'`: the name is a symbol; an empty name text is a user predicate (C reads its terminating NUL).
"Whether a predicate named `name` is a user predicate: its name text does not start with `\$` (pl-proc.c resetProcedure, pl-ext.c registerBuiltins)."
function _userpred(name::T)::Bool where {T}
    return sym_first_byte(name) != UInt8('$')
end

# PORT: pl-proc.c lookupProcedure
# DIVERGES: the functor is its parts: the name symbol `name` and the arity (there is no functor
# table); the procedure table is keyed by the name's `sym_key`. No `resetProcedure` call: its effect on a NEW
# procedure is written inline: the debugger's `TRACE_ME` for a predicate whose name does not start with `$` (`_userpred`),
# and `SUPERVISOR(virgin)`, which the new definition starts with. No
# program-space limit, statistics or lock: there are no threads, so the table cannot gain the
# functor between the lookup and the add.
"""
    lookupProcedure(name, arity, m) -> Procedure{T}

The procedure `name/arity` (`name` a symbol) of module `m`: the one in its procedure table, or a new
one with a new predicate — no clauses, flags 0, its per-argument information allocated (zeroed) when
it has arguments, its supervisor `S_VIRGIN` — added to the table (pl-proc.c).
"""
function lookupProcedure(name::T, arity::Int, m::module_t{T})::Procedure{T} where {T}
    key = sym_key(name)
    proc = get(m.procedures, (key, arity), nothing)
    proc === nothing || return proc
    clauses = ClauseList{T}()
    if arity > 0
        clauses.args = [arg_info() for _ in 1:arity]
    else
        clauses.args = nothing
    end
    cd = m.code_data
    def = Definition{T}(
        key, arity, clauses, _userpred(name) ? TRACE_ME : UInt64(0), name, cd.virgin,
        ClauseRef{T}[], cd, 0, m.index, 1   # def->shared = 1
    )
    proc = Procedure{T}(def, UInt32(0), UInt32(0))
    m.procedures[(key, arity)] = proc
    return proc
end

# PORT: pl-proc.c isCurrentProcedure
# DIVERGES: the functor is its name's `sym_key` and its arity.
"The procedure `name/arity` of module `m`, or `nothing` if `m` has none (pl-proc.c)."
function isCurrentProcedure(
    name::UInt64, arity::Int, m::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    return get(m.procedures, (name, arity), nothing)
end

# PORT: pl-proc.c isStaticSystemProcedure
# DIVERGES: the functor is its name's `sym_key` and its arity, the `system` module is `gd`'s and `ld` an argument
# (`SYSTEM_MODE`, R2 LB2); the `system` module always exists (`MODULE_system`).
"""
The `system` module's procedure `name/arity` in the database `gd` if it is static and locked — a
built-in — or `nothing` (pl-proc.c).
"""
function isStaticSystemProcedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::UInt64, arity::Int
)::Union{Nothing, Procedure{T}} where {T}
    SYSTEM_MODE(ld) && return nothing                   # !SYSTEM_MODE && …
    proc = isCurrentProcedure(name, arity, MODULE_system(gd))
    if proc !== nothing && (proc.definition.flags & P_LOCKED) != 0 &&
        (proc.definition.flags & P_DYNAMIC) == 0
        return proc
    end
    return nothing
end

# PORT: pl-proc.c checkModifySystemProc
# DIVERGES: the functor is its name's `sym_key` and its arity; the database `gd` and the local data
# `ld` are arguments (upstream: GD and LD).
"""
    checkModifySystemProc(gd, ld, name, arity) -> Bool

False, with `permission_error(modify, static_procedure, Name/Arity)` raised, when `name/arity` is
an ISO built-in of the database `gd`; true otherwise (pl-proc.c).
"""
function checkModifySystemProc(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::UInt64, arity::Int
)::Bool where {T}
    proc = isStaticSystemProcedure(gd, ld, name, arity)
    if proc !== nothing && (proc.definition.flags & P_ISO) != 0
        return PL_error(ld, ERR_MODIFY_STATIC_PROC, proc)
    end
    return true
end

# PORT: pl-proc.c getDefinitionProc
# DIVERGES: the database `gd` is an argument; the functor is the definition's name key and arity, its module
# an index into `gd`'s table.
"The procedure of `def`'s functor in `def`'s module (pl-proc.c); asserted to exist."
function getDefinitionProc(
    gd::PL_global_data{T}, def::Definition{T}
)::Procedure{T} where {T}
    proc = isCurrentProcedure(def.functor_name, def.arity, gd.modules[def.module_])
    @assert proc !== nothing "getDefinitionProc: no procedure"
    return proc
end

# PORT: pl-proc.c get_head_functor
# DIVERGES: the functor is returned as its parts — the name and the arity, arity -1 (name `[]`) for
# upstream's false — where upstream writes a `functor_t` (as `PL_get_functor` gives it). A compound
# named by a term that is no symbol (`$expr/n`, the kernel's) has no functor (`PL_get_functor`).
"""
    get_head_functor(ld, head, how) -> (name, arity)

The functor of the clause head in term reference `head` — arity -1 when it has none, the arity is
past `MAXARITY`, or the name is no callable atom: then `type_error(callable, Head)` or
`representation_error(max_procedure_arity)` is raised, unless `how` has `GP_TYPE_QUIET` (pl-proc.c).
"""
function get_head_functor(
    ld::PL_local_data{T}, head::term_t, how::Int
)::Tuple{T, Int} where {T}
    fd = PL_get_functor(ld, head)
    if fd === nothing                                           # !PL_get_functor(head, fdef)
        if (how & GP_TYPE_QUIET) == 0
            PL_error(ld, ERR_TYPE, mk_sym(T, :callable), head)
        end
        return (mk_nil(T), -1)
    end
    name, arity = fd                                            # fd = valueFunctor(*fdef)
    if arity > MAXARITY
        if (how & GP_TYPE_QUIET) == 0
            PL_error(
                ld, "", 0, "limit is $MAXARITY, request = $arity", ERR_REPRESENTATION,
                mk_sym(T, :max_procedure_arity)
            )
        end
        return (mk_nil(T), -1)
    end
    if !isCallableAtom(name)
        if (how & GP_TYPE_QUIET) == 0
            PL_error(ld, ERR_TYPE, mk_sym(T, :callable), head)
        end
        return (mk_nil(T), -1)
    end
    return (name, arity)
end

# PORT: pl-proc.c hasClausesDefinition
# DIVERGES: no `acquire_def`/`release_def` around the walk — with no threads, clause GC cannot run
# during it. DIVERGES (representation): global field standing in for LD->reload.generation, owner TH1 (the function has the database
# only: `gd.reload_generation`, written by `startReconsultFile`). The `P_FOREIGN|P_THREAD_LOCAL` test is upstream's: a built-in is foreign since V5a2, so
# it has no clauses here, as upstream; the shared definition of a thread-local predicate answers `nothing`: its clauses are
# the thread's instance's (since THR-T15 a caller that wants them passes `getProcDefinition(gd, ld, proc)`).
"""
The first clause reference of `def` whose clause is visible in the current generation of the
database `gd` — the first clause at all for a static predicate not registered as dirty — or
`nothing` (pl-proc.c).
"""
function hasClausesDefinition(
    gd::PL_global_data{T}, def::Definition{T}
)::Union{Nothing, ClauseRef{T}} where {T}
    if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0 &&
        def.impl_clauses.first_clause !== nothing
        if (def.flags & P_DIRTYREG) == 0 && (def.flags & P_DYNAMIC) == 0 &&
            gd.reload_generation == GEN_INVALID
            return def.impl_clauses.first_clause
        else
            generation = global_generation(gd)
            c = def.impl_clauses.first_clause
            while c !== nothing
                cl = c.clause::Clause{T}
                visibleClauseCNT(cl, generation, gd.reload_generation) && break
                c = c.next
            end
            return c
        end
    end
    return nothing
end

# PORT: pl-proc.c isDefinedProcedure
"""
Whether `proc` is defined in the database `gd`: a flag in `PROC_DEFINED` (dynamic, multifile, …)
or a visible clause (pl-proc.c).
"""
function isDefinedProcedure(gd::PL_global_data{T}, proc::Procedure{T})::Bool where {T}
    def = proc.definition
    (def.flags & PROC_DEFINED) != 0 && return true
    return hasClausesDefinition(gd, def) !== nothing
end

# From pl-incl.h `impl.any.defined`: the first word of the definition's implementation — the
# clause list's first clause, or the foreign function — upstream's test "has a body at all".
"Whether `def` has an implementation: a clause, or a foreign function (pl-incl.h `impl.any.defined`)."
_impl_any_defined(def::Definition)::Bool =
    def.impl_foreign_function != 0 || def.impl_clauses.first_clause !== nothing

# PORT: pl-proc.c isDefinedOrAutoloadProcedure
"Whether `proc` is defined, or marked for autoloading, in the database `gd` (pl-proc.c)."
function isDefinedOrAutoloadProcedure(
    gd::PL_global_data{T}, proc::Procedure{T}
)::Bool where {T}
    def = proc.definition
    (def.flags & (PROC_DEFINED | P_AUTOLOAD)) != 0 && return true
    return hasClausesDefinition(gd, def) !== nothing
end

# PORT: pl-proc.c visibleProcedure
# DIVERGES: the functor is its parts (name, arity); the database `gd` is an argument and the super
# modules are indices into its module table.
"The defined procedure `name/arity` visible in module `m`: its own, else the first its super modules see (pl-proc.c)."
function visibleProcedure(
    gd::PL_global_data{T}, name::T, arity::Int, m::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    while true
        p = isCurrentProcedure(sym_key(name), arity, m)
        p !== nothing && isDefinedOrAutoloadProcedure(gd, p) && return p
        supers = m.supers
        isempty(supers) && return nothing
        last = length(supers)
        for i in 1:(last - 1)
            r = visibleProcedure(gd, name, arity, gd.modules[supers[i]])
            r !== nothing && return r
        end
        m = gd.modules[supers[last]]                    # goto next: the last super in the loop
    end
end

# PORT: pl-proc.c resolveProcedure
# DIVERGES: the functor is its parts (name, arity); the database `gd` is an argument.
"""
    resolveProcedure(gd, name, arity, m) -> Procedure

The procedure a dynamic call to `name/arity` in `m` runs: the visible one, else an undefined one
created in `m` (pl-proc.c).
"""
function resolveProcedure(
    gd::PL_global_data{T}, name::T, arity::Int, m::module_t{T}
)::Procedure{T} where {T}
    proc = visibleProcedure(gd, name, arity, m)
    proc !== nothing && return proc
    return lookupProcedure(name, arity, m)
end

# PORT: pl-proc.c shareDefinition
# DIVERGES: no atomic increment (no threads); the assert is upstream's.
"One more procedure shares the definition `def` (pl-proc.c)."
function shareDefinition(def::Definition)::Nothing
    def.shared += 1
    @assert def.shared > 0
    return nothing
end

# PORT: pl-proc.c unshareDefinition
# DIVERGES: no atomic decrement (no threads). The caller's `lingerDefinition`/`destroyDefinition` of a definition
# nothing shares any more is Julia's garbage collector.
"One procedure less shares the definition `def`; the number still sharing it (pl-proc.c)."
function unshareDefinition(def::Definition)::Int
    def.shared -= 1
    return def.shared
end

# PORT: pl-proc.c importDefinitionModule
# (pl-proc.c:344-380; used by pl-qlf.c `loadImport`)
# DIVERGES: the database `gd` and the local data `ld` are arguments; the functor is the definition's name key and arity, the module
# `m` a `module_t`; a procedure made here has `source_no` 0 and the flags `flags`; a definition nothing shares any more is
# left to Julia's garbage collector (`lingerDefinition`); no lock. `predicateName(def)` is `_autoload_predicate_name`.
"""
Import the definition `def` into the module `m` with the procedure flags `flags` (pl-proc.c): a procedure of `m` that has no
definition yet takes `def`; one that is defined is left, with a warning unless the import is weak; none makes a new procedure.
"""
function importDefinitionModule(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, def::Definition{T},
    flags::Int
)::Bool where {T}
    key = (def.functor_name, def.arity)
    rc = true
    proc = get(m.procedures, key, nothing)             # lookupHTableWP(m->procedures, functor)

    if proc !== nothing
        if proc.definition !== def
            if !isDefinedProcedure(gd, proc)
                odef = proc.definition

                shareDefinition(def)
                proc.definition = def
                unshareDefinition(odef)                 # == 0: lingerDefinition(odef), the garbage collector's
            else
                if (UInt32(flags) & PROC_WEAK) == 0
                    rc = warning(
                        gd, ld,
                        "Failed to import $(_autoload_predicate_name(gd, def)) into $(sym_text(m.atom))"
                    )
                end
            end
        end
    else
        shareDefinition(def)
        m.procedures[key] = Procedure{T}(def, UInt32(flags), UInt32(0))
    end

    return rc
end

# PORT: pl-proc.c autoImport
# DIVERGES: the functor is its parts; the database `gd` is an argument and the super modules are
# indices into its module table. The definition replaced in `m`'s procedure is unshared (MOD5a), and left to
# Julia's garbage collector where upstream frees or lingers it; no lock (no threads).
"""
    autoImport(gd, name, arity, m) -> Definition, or nothing

The definition of `name/arity` visible in module `m`: `m`'s own if it is defined, else a super
module's — LINKED into `m`'s procedure, created if needed — or `nothing` (pl-proc.c).
"""
function autoImport(
    gd::PL_global_data{T}, name::T, arity::Int, m::module_t{T}
)::Union{Nothing, Definition{T}} where {T}
    proc = isCurrentProcedure(sym_key(name), arity, m)
    if proc !== nothing                                 # Defined: no problem
        isDefinedProcedure(gd, proc) && return proc.definition
        (proc.definition.flags & P_AUTOLOAD) != 0 && return nothing
    end
    def::Union{Nothing, Definition{T}} = nothing
    for s in m.supers
        def = autoImport(gd, name, arity, gd.modules[s])
        def !== nothing && break                        # goto found
    end
    def === nothing && return nothing
    if proc === nothing                                 # Create header if not there
        proc = lookupProcedure(name, arity, m)
    end
    if proc.definition !== def                          # Nope, we must link the def
        odef = proc.definition
        shareDefinition(def)
        proc.definition = def
        unshareDefinition(odef)                         # == 0: unallocDefinition/lingerDefinition: the GC's
    end
    return def
end

# PORT: pl-util.c isUserSystemPredicate
# (pl-util.c:295 at the pin 18168e62: `static bool isUserSystemPredicate(Definition def)`)
# DIVERGES: the database `gd` is an argument (upstream's `GD`), and `def->functor->functor` is the pair (name, arity) of the definition.
"True when `def` is a system predicate exported to the public module `user` (pl-util.c): locked, and not during the final data cleanup."
function isUserSystemPredicate(gd::PL_global_data{T}, def::Definition{T})::Bool where {T}
    return (def.flags & P_LOCKED) != 0 &&                               # ison(def, P_LOCKED)
           gd.halt_cleaning != CLN_DATA &&                               # GD->halt.cleaning != CLN_DATA
           isCurrentProcedure(sym_key(def.name), def.arity, MODULE_user(gd)) !== nothing
end

# PORT: pl-util.c predicateName as _autoload_predicate_name
# (AUTOLOAD1 A3; pl-util.c:137 at the pin 18168e62; pl-util.c is the third of this file's UPSTREAM headers)
# DIVERGES: the name is `_autoload_predicate_name` (a Julia name for a C name that returns a `char *` from `buffer_string`) and the
# result a `String`. The text of a predicate in a message, `name/arity`, prefixed by `module:` unless the module is `user` or the
# predicate is a user-visible system predicate (`isUserSystemPredicate`); the names are summarised by `atom_summary(.., 50)` as upstream
# (src/pl-modul.jl), and the prefix is `(nil):` when the module is NULL (`def.module_ == 0`) or `GD->halt.cleaning == CLN_DATA`. Upstream's
# `!def` answer `"(nil)"` is not written (a `Definition` here is never missing). Used by `test_autoload_loop` and `trapUndefined`.
# MEMORY: the text is a fresh `String`, upstream's is a `BUF_STACK` buffer that the next call may reuse (and a `char tmp[650]` of 50
# characters of up to 6 bytes each, which the `String` has no limit to); under a second thread each call has its own, and no GC moves it.
"The text `[module:]name/arity` of `def` in a message (pl-util.c `predicateName`)."
function _autoload_predicate_name(
    gd::PL_global_data{T}, def::Definition{T}
)::String where {T}
    user = MODULE_user(gd)
    prefix = ""
    if def.module_ != user.index && !isUserSystemPredicate(gd, def)
        if def.module_ != 0 && gd.halt_cleaning != CLN_DATA     # if ( def->module && GD->halt.cleaning != CLN_DATA )
            prefix = string(atom_summary(gd.modules[def.module_].atom, 50), ":")
        else
            prefix = "(nil):"                                   # strcpy(e, "(nil)"); *e++ = ':'
        end
    end
    return string(prefix, atom_summary(def.name, 50), "/", def.arity)
end

# PORT: pl-util.c clauseNo
# (pl-util.c:262 at the pin 18168e62: "the clause index of the given clause at the given generation; the current generation if `gen` is 0")
# DIVERGES: THREAD/MEMORY: upstream brackets the walk with `acquire_def(def)` / `release_def(def)`, which keep the definition's clause
# list from being reclaimed under a concurrent `cleanDefinition`; this port takes no such reference (as `hasClausesDefinition` above,
# and `acquire_def` is not ported): a second thread that retracts a clause of `def` and runs the clause GC (`pl_garbage_collect_clauses!`)
# during the walk may unlink a clause the walk is about to read. Under GC: no term or stack is touched. The local data `ld` is an
# argument (upstream's `GET_LD`); `visibleClause(ld, ..)` reads the reload generation and the transaction from it.
"The 1-based index of clause `cl` in its predicate's clause list, counting the clauses visible in generation `gen` (the current one for 0); -1 if it is not among them (pl-util.c)."
function clauseNo(ld::PL_local_data{T}, cl::Clause{T}, gen::gen_t)::Int where {T}
    def = cl.predicate::Definition{T}
    if gen == 0
        gen = global_generation(ld.GD::PL_global_data{T})       # gen = global_generation()
    end
    i = 1
    cref = def.impl_clauses.first_clause
    while cref !== nothing
        c = cref.clause::Clause{T}
        if visibleClause(ld, c, gen)
            if c === cl
                return i
            end
        end
        i += 1
        cref = cref.next
    end
    return -1
end

# PORT: pl-proc.c test_autoload_loop
# DIVERGES: the chain `LD->autoload.nesting` is a vector, the innermost LAST (A2 of AUTOLOAD1), so the walks go from its end;
# `gd` is an argument (for the names in the messages). The messages are not written to a stream: upstream's `Sdprintf` is
# collected on `ld.messages` as the boot loop's are (`_qlf_Sdprintf!`, src/pl-qlf.jl; the kernel has no stream-side
# `Sdprintf`; print_message/2's messages are not collected there since LB4 b2, a test reads those through a `user:message_hook/3` collector). As upstream, `LD->autoload.loop` is only set here, never cleared here (upstream clears it in `resetProlog`; since R2 TOP1 src/pl-pro.jl `resetProlog` does).
"""
    test_autoload_loop(gd, ld, def) -> Bool

False, with the loop reported, if the autoloader is already loading `def` (pl-proc.c); true otherwise.
"""
function test_autoload_loop(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Bool where {T}
    nesting = ld.autoload_nesting
    for i in length(nesting):-1:1
        if nesting[i] === def
            ld.autoload_loop = def
            _qlf_Sdprintf!(ld, "ERROR: autoload loop:\n")
            _qlf_Sdprintf!(ld, string("ERROR:   ", _autoload_predicate_name(gd, def), "\n"))
            for j in length(nesting):-1:1
                _qlf_Sdprintf!(
                    ld, string("ERROR:   ", _autoload_predicate_name(gd, nesting[j]), "\n")
                )
                nesting[j] === def && break
            end
            return false
        end
    end
    return true
end

# PORT: pl-proc.c autoLoader
# `GD->procedures.undefinterc4` is not cached: the table is searched on each call.
# DIVERGES: `gd`, `ld` are arguments; the chain is a vector (A2); the answer is `nothing` for `ATOM_nil`.
"""
    autoLoader(gd, ld, def) -> atom, or nothing

Call `system:'\$undefined_procedure'(Module, Name, Arity, Action)` for `def` in a query of its own, with the autoloader's
input context and `def` on the nesting; the atom `Action` it answers, or `nothing` (upstream's `ATOM_nil`) (pl-proc.c).
"""
function autoLoader(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Union{Nothing, T} where {T}
    answer::Union{Nothing, T} = nothing
    hook = lookupProcedure(mk_sym(T, Symbol("\$undefined_procedure")), 4, MODULE_system(gd))

    cid = PL_open_foreign_frame(ld)
    cid == 0 && return answer
    argv = PL_new_term_refs(ld, 4)
    PL_put_atom(ld, argv, gd.modules[def.module_].atom)
    PL_put_atom(ld, argv + 1, def.name)
    PL_put_integer(ld, argv + 2, def.arity)

    push_input_context(ld, mk_sym(T, :autoload))
    push!(ld.autoload_nesting, def)
    qid = PL_open_query(
        gd, ld, MODULE_system(gd), PL_Q_NODEBUG | PL_Q_PASS_EXCEPTION, hook, argv
    )
    if qid != 0
        if PL_next_solution(gd, ld, qid) != 0
            answer = PL_get_atom(ld, argv + 3)
        end
        PL_close_query(ld, qid)
    elseif PL_exception(ld, 0) != 0
        PL_clear_exception(ld)
    end
    pop!(ld.autoload_nesting)
    pop_input_context(ld)
    PL_discard_foreign_frame(ld, cid)
    return answer
end

# PORT: pl-proc.c trapUndefined
# DIVERGES: the database `gd` is an argument; the module is the definition's index into its table. The
# local data `ld` is an argument as upstream's `DECL_LD` (A1 of AUTOLOAD1): the autoloader's query runs on it.
# DIVERGES: the code after `retry:` is a `while true` loop (Julia has no `goto`): `goto retry` is the next round, `goto error` a
# `break`. The module and the functor of `def` are fixed through the retries, as upstream's `module` and `functor`.
# The autoloader branch is `test_autoload_loop` and `autoLoader` above.
# DIVERGES (representation only, as the other fatal errors of the kernel: sysError ends the process, the kernel raises a
# Julia error naming the predicate; audit D-0387 item 3, Q3): an undefined predicate during `gd.bootsession` is upstream's
# `sysError("Undefined predicate: ...")` (pl-proc.c:3051-3053, swipl-devel cbf4e189; :3027 skips the autoloader in the boot session), here an `error(...)`.
"""
    trapUndefined(gd, ld, def) -> Definition

Resolve the undefined `def`: a definition `autoImport` finds through its module's supers; else, with the `autoload`
flag and outside the boot session, the autoloader's `'\$undefined_procedure'/4` (`autoLoader`: `fail` returns `def`,
`error` goes to the supervisor, `retry` goes round again once, a second `retry` is reported by `warning`); else
`def` itself, its supervisor `S_UNDEF` unless it is defined otherwise or its module's `unknown`
flag is `fail` (pl-proc.c).
"""
function trapUndefined(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::Definition{T} where {T}
    m = gd.modules[def.module_]
    name = def.name
    arity = def.arity
    retry_times = 0
    while true                                          # retry:
        newdef = autoImport(gd, name, arity, m)         # Auto import
        newdef !== nothing && return newdef
        if (def.flags & PROC_DEFINED) != 0 || getUnknownModule(gd, m) == UNKNOWN_FAIL
            return def                                  # Pred/Module does not want to trap
        end
        if truePrologFlag(ld, PLFLAG_AUTOLOAD) && !gd.bootsession   # Trap via exception/3
            test_autoload_loop(gd, ld, def) || return def
            answer = autoLoader(gd, ld, def)
            def = lookupProcedure(name, arity, m).definition        # lookupDefinition(functor, module)
            if answer !== nothing
                key = sym_key(answer)
                key == sym_key(mk_sym(T, :fail)) && return def
                key == sym_key(mk_sym(T, :error)) && break          # goto error
                if key == sym_key(mk_sym(T, :retry))
                    if retry_times != 0                 # retry_times++
                        text = string(                  # PL_thread_self() is 1: one thread
                            "[Thread 1]: exception handler failed to define ",
                            _autoload_predicate_name(gd, def), "\n"
                        )
                        warning(gd, ld, text)           # pl-init.c warning()
                        return def
                    end
                    retry_times += 1
                    continue                            # goto retry
                end
            end
        end
        break
    end
    # error:
    if gd.bootsession                                   # pl-proc.c:3051: sysError("Undefined predicate: %s", ...)
        error("Undefined predicate during the boot session: $(m.atom):$(name)/$(arity)")
    end
    createUndefSupervisor(def)                          # No one wants to intercept
    return def
end

# PORT: pl-proc.c setDynamicDefinition
# DIVERGES: no lock (no threads), and the form without `ld` is `_setDynamicDefinition!` (below): it does not read `protect_static_code`
# (it has no flags to read), so making a static predicate with clauses dynamic is allowed, as in a default swipl.
# `setDynamicDefinition_unlocked!` is the form with `ld` that reads the flag.
"""
    setDynamicDefinition!(def, isdyn) -> Bool

Make `def` dynamic (`:- dynamic`) or static: set or clear `P_DYNAMIC` and `P_TRANSACT`
(pl-proc.c). Returns true.
"""
function setDynamicDefinition!(def::Definition, isdyn::Bool)::Bool
    return _setDynamicDefinition!(nothing, def, isdyn)
end

# PORT: pl-proc.c setDynamicDefinition
# DIVERGES: the method with the database (TAB1 TB5): a wrapped (tabled) predicate keeps its wrapper and resets the wrapped supervisor
# (`freeCodesDefinition!` with `gd`); the method without it raises a named error for a wrapped predicate. The callers that have the
# database use this one.
"As `setDynamicDefinition!(def, isdyn)`, for a database: a wrapped predicate is reset by `freeCodesDefinition!(gd, ...)` (pl-proc.c)."
function setDynamicDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, isdyn::Bool
)::Bool where {T}
    return _setDynamicDefinition!(gd, def, isdyn)
end

# PORT: pl-proc.c setDynamicDefinition_unlocked as setDynamicDefinition_unlocked!
# DIVERGES: `GET_LD` is the argument `ld` and the database `gd` is one too; no lock is taken by the caller (no threads), as
# `setDynamicDefinition!` (above). Nothing else: the `protect_static_code` branch is upstream's (pl-proc.c:3770-3773), the error
# `PL_error(NULL, 0, NULL, ERR_MODIFY_STATIC_PREDICATE, def)` is `PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")` (src/pl-error.jl).
# The callers that have `ld` and `gd` may use it instead of `setDynamicDefinition!(gd, def, isdyn)`; none does yet.
"""
    setDynamicDefinition_unlocked!(gd, ld, def, isdyn) -> Bool

Make `def` dynamic (`isdyn`) or static: set or clear `P_DYNAMIC` and `P_TRANSACT`, then reset the supervisor. Making a static
predicate that has clauses dynamic is a `permission_error(modify, static_procedure, PI)` while the flag `protect_static_code` is
true (pl-proc.c).
"""
function setDynamicDefinition_unlocked!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, isdyn::Bool
)::Bool where {T}
    if (isdyn && (def.flags & P_DYNAMIC) != 0) || (!isdyn && (def.flags & P_DYNAMIC) == 0)
        return true
    end
    if isdyn                                            # static --> dynamic
        if truePrologFlag(ld, PLFLAG_PROTECT_STATIC_CODE) &&
            hasClausesDefinition(gd, def) !== nothing
            return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")
        end
        def.flags |= P_DYNAMIC | P_TRANSACT
        freeCodesDefinition!(gd, def, true)             # reset to S_VIRGIN
    else                                                # dynamic --> static
        def.flags &= ~(P_DYNAMIC | P_TRANSACT)
        freeCodesDefinition!(gd, def, true)             # reset to S_VIRGIN
    end
    return true
end

# ORIGINAL (TAB1 TB5): the body of both `setDynamicDefinition!` methods; `gd === nothing` selects the 2-argument `freeCodesDefinition!`.
function _setDynamicDefinition!(
    gd::Union{Nothing, PL_global_data{T}}, def::Definition{T}, isdyn::Bool
)::Bool where {T}
    if (isdyn && (def.flags & P_DYNAMIC) != 0) || (!isdyn && (def.flags & P_DYNAMIC) == 0)
        return true
    end
    if isdyn                                            # static --> dynamic
        def.flags |= P_DYNAMIC | P_TRANSACT
    else                                                # dynamic --> static
        def.flags &= ~(P_DYNAMIC | P_TRANSACT)
    end
    if gd === nothing
        freeCodesDefinition!(def, true)                 # reset to S_VIRGIN
    else
        freeCodesDefinition!(gd, def, true)             # reset to S_VIRGIN
    end
    return true
end

# PORT: pl-proc.c newClauseRef
"A clause reference to `clause` with index key `key` (pl-proc.c)."
newClauseRef(clause::Clause{T}, key::word) where {T} =
    ClauseRef{T}(nothing, key, clause, nothing)

# PORT: pl-proc.c setLastModifiedPredicate as setLastModifiedPredicate!
# (pl-proc.c:1336-1355 at the pin) DIVERGES: the form with `ld` and `flags` is upstream's: a generation of the transaction's space
# (`>= GEN_TRANSACTION_BASE`) is recorded in the transaction (`transaction_set_last_modified`); the form without them is for a
# generation of the global space only, and wakes no waiting thread (it has no `ld`: its callers are the tests' database builders,
# where no thread waits). The module's rise is a plain compare-and-store (upstream: a CAS loop). The wakeup of the form with `ld`
# is upstream's `wakeupThreads(def, flags)` for a dynamic predicate (THR-A29).
"Record that a clause of `def` was added or erased at generation `gen`: `def.last_modified` is `gen` and the module's `last_modified` rises to it (pl-proc.c)."
function setLastModifiedPredicate!(
    gd::PL_global_data{T}, def::Definition{T}, gen::gen_t
)::Nothing where {T}
    m = gd.modules[def.module_]
    def.last_modified = gen                             # def->last_modified = gen
    if m.last_modified < gen
        m.last_modified = gen
    end
    return nothing
end
function setLastModifiedPredicate!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, gen::gen_t,
    flags::UInt32
)::Nothing where {T}
    if gen < GEN_TRANSACTION_BASE
        setLastModifiedPredicate!(gd, def, gen)
        if (def.flags & P_DYNAMIC) != 0                 # if ( ison(def, P_DYNAMIC) ) wakeupThreads(def, flags)
            wakeupThreads(gd, ld, def, flags)
        end
    else
        transaction_set_last_modified(ld, def, gen, flags)
    end
    return nothing
end

# PORT: pl-proc.c add_ssu_clause
# DIVERGES: `ld` is an argument, where upstream's `PL_error` reaches LD (since SSU1).
"""
    add_ssu_clause(ld, def, clause) -> Bool

The first clause of `def` decides whether it is an SSU predicate (`P_SSU_DET`): `clause`, an SSU
clause (`=>`, `?=>`) or not, may be added only to a predicate of its kind, or to one without
clauses, whose kind it then sets; otherwise `permission_error(assert, procedure, PI)` is raised
and false returned (pl-proc.c:1351-1369).
"""
function add_ssu_clause(
    ld::PL_local_data{T}, def::Definition{T}, clause::Clause{T}
)::Bool where {T}
    if (clause.flags & (SSU_COMMIT_CLAUSE | SSU_CHOICE_CLAUSE)) != 0
        if (def.flags & P_SSU_DET) == 0
            if def.impl_clauses.number_of_clauses == 0
                def.flags |= P_SSU_DET
            else
                return PL_error(ld, ERR_PERMISSION_SSU_DEF, def)
            end
        end
    else
        if (def.flags & P_SSU_DET) != 0
            if def.impl_clauses.number_of_clauses == 0
                def.flags &= ~P_SSU_DET
            else
                return PL_error(ld, ERR_PERMISSION_SSU_DEF, def)
            end
        end
    end
    return true
end

# PORT: pl-proc.c freeClause
# (swipl-devel cbf4e189, src/pl-proc.c:1760-1769, with `unallocClause`, :1727-1743)
# DIVERGES: the RELEASE part only. A clause's memory and its atom references are Julia's; the statistics are not kept (see
# `pl-prims.jl`, Y1); a clause that has a blob (DBREF_CLAUSE) is left alone, where upstream sets DBREF_ERASED_CLAUSE and lets
# the blob's release call `unallocClause` (the kernel's blobs are freed by Julia's GC, which releases nothing). What stays is the
# source-file references `assert_term!` took (`source_no`, `owner_no`): they are given back here, so that the acquire/release
# pairs of the reload (`copy_clause_source`, `keep_clause`) stay balanced. Wiring this into clause reclamation is LB6b.
"Release the source-file references of a clause that is not used (pl-proc.c `freeClause`)."
function freeClause!(gd::PL_global_data{T}, c::Clause{T})::Nothing where {T}
    (c.flags & DBREF_CLAUSE) != 0 && return nothing
    if c.source_no != 0                             # set by assert_term()
        c.owner_no != c.source_no && releaseSourceFileNo(gd, c.owner_no)
        releaseSourceFileNo(gd, c.source_no)
    end
    return nothing
end

# PORT: pl-proc.c assertDefinition
# DIVERGES: no transactions; the predicate's update event is raised (EV1); `nothing` is upstream's NULL (since SSU1: `add_ssu_clause`
# refused the clause, its error raised, or, since EV1, a listener of the predicate raised: the clause is left to Julia's
# garbage collector, upstream's `freeClause`), and `ld` is an argument, where upstream's `PL_error` reaches LD. A caller that
# selects clauses outside the VM (clause/2, retract/1, the index tests) runs `reconsiderIndexes!` and
# `update_primary_index!` itself before the next call of a static predicate, as the VM's `S_VIRGIN`
# does through `setDefaultSupervisor`.
"""
    assertDefinition!(gd, ld, def, clause, where_) -> ClauseRef, or nothing

Add `clause` to predicate `def` — at its start (`CL_START`), its end (`CL_END`) or before the
clause reference `where_` — keyed on the primary index, add it to the predicate's indexes, and
make it visible from a new generation of the database on (pl-proc.c). `nothing`, with
`permission_error(assert, procedure, PI)` raised in `ld` and nothing changed, when the clause would
mix SSU and normal clauses in `def` (`add_ssu_clause`).
"""
function assertDefinition!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}
)::Union{Nothing, ClauseRef{T}} where {T}
    add_ssu_clause(ld, def, clause) || return nothing         # freeClause(clause); return NULL
    return _assertDefinition!(gd, ld, def, clause, where_)
end

# DIVERGES (no upstream function): a caller without local data — the tests' database builders —
# adds a clause that is not SSU to a predicate that is not SSU (asserted), where `add_ssu_clause`
# cannot raise; the rest is `assertDefinition`'s.
"""
    assertDefinition!(gd, def, clause, where_) -> ClauseRef

`assertDefinition!` for a normal clause of a predicate that holds no SSU clauses (asserted), with
no local data to raise an error in.
"""
function assertDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}
)::ClauseRef{T} where {T}
    @assert (clause.flags & CLAUSE_SSU_FLAGS) == 0 && (def.flags & P_SSU_DET) == 0
    return _assertDefinition!(gd, def, clause, where_)
end

# DIVERGES (no upstream function): without local data no listener of the predicate is called (the tests' database builders).
function _assertDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}
)::ClauseRef{T} where {T}
    return _assertDefinition!(gd, nothing, def, clause, where_)::ClauseRef{T}
end

# From pl-proc.c assertDefinition (pl-proc.c:1409-1489): everything after `add_ssu_clause`.
# The update event (pl-proc.c:1472-1478) is raised when `ld` is given and `def` has listeners: a veto (a listener that
# raised) takes the clause out again and returns `nothing`.
"`assertDefinition`'s body after `add_ssu_clause`: link `clause` into `def` at `where_` (pl-proc.c)."
function _assertDefinition!(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, def::Definition{T},
    clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}
)::Union{Nothing, ClauseRef{T}} where {T}
    key = argKey(Code(clause, 1), Int(def.impl_clauses.primary_index))
    cref = newClauseRef(clause, key)
    clause.generation_created =
        ld === nothing ? max_generation(def) : max_generation(ld, def)   # invisible while it is linked in
    clause.generation_erased = gen_t(1)
    cl = def.impl_clauses
    if cl.last_clause === nothing
        cl.first_clause = cl.last_clause = cref
    elseif where_ === CL_START || where_ === cl.first_clause
        cref.next = cl.first_clause
        cl.first_clause = cref
    elseif where_ === CL_END
        last = cl.last_clause::ClauseRef{T}
        last.next = cref
        cl.last_clause = cref
    else                                # insert before
        cr = cl.first_clause
        while cr !== nothing
            if cr.next === where_
                cref.next = where_::ClauseRef{T}
                cr.next = cref
                break
            end
            cr = cr.next
        end
        @assert cr !== nothing
    end
    cl.number_of_clauses += 1
    if (clause.flags & UNIT_CLAUSE) == 0
        cl.number_of_rules += 1
    end
    if (def.flags & (P_DYNAMIC | P_LOCKED_SUPERVISOR)) == 0     # see (*) above
        freeCodesDefinition!(gd, def, true)
    end
    addClauseToIndexes!(def, clause, where_)
    if ld !== nothing && ld.transaction.generation != 0 && (def.flags & P_TRANSACT) != 0
        tr = ld.transaction
        if tr.generation < tr.gen_max
            tr.generation += 1
            clause.generation_created = tr.generation
            clause.generation_erased = max_generation(ld, def)
        else
            PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :transaction_generations))   # PL_representation_error("transaction_generations")
            retractClauseDefinition!(gd, ld, def, clause, false)      # goto error
            return nothing
        end
    else
        gd._generation += 1                             # PL_LOCK(L_GENERATION)
        clause.generation_created = gd._generation
        clause.generation_erased =
            ld === nothing ? max_generation(def) : max_generation(ld, def)
    end
    if ld === nothing
        setLastModifiedPredicate!(gd, def, clause.generation_created)   # setLastModifiedPredicate(def, …created, TWF_ASSERT)
        return cref
    end
    if def.events !== nothing && (ld.transaction.flags & TR_BULK) == 0 &&   # def->events && !(LD->transaction.flags&TR_BULK)
        !predicate_update_event(
            gd,
            ld,
            def,
            mk_sym(T, where_ === CL_START ? :asserta : :assertz),
            clause,
            UInt32(0)
        )
        retractClauseDefinition!(gd, ld, def, clause, false)          # error: retractClauseDefinition(def, clause, false)
        return nothing
    end
    setLastModifiedPredicate!(gd, ld, def, clause.generation_created, TWF_ASSERT)
    if ld.transaction.generation != 0 &&
        clause.generation_created >= ld.transaction.gen_base
        transaction_assert_clause(ld, clause, where_)
    end
    return cref
end

# PORT: pl-proc.c assertProcedure as assertProcedure!
# DIVERGES: the database `gd` is an argument (upstream: GD), and the local data `ld` (since SSU1:
# `assertDefinition!` may raise); `getProcDefinition(proc)` since THR-T15 (the calling thread's instance of a thread-local predicate).
"Add `clause` to procedure `proc` at `where_` (pl-proc.c): see [`assertDefinition!`](@ref); `nothing` when refused."
assertProcedure!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, clause::Clause{T},
    where_::Union{Int, ClauseRef{T}}
) where {T} = assertDefinition!(gd, ld, getProcDefinition(gd, ld, proc), clause, where_)

# PORT: pl-proc.c retract_clause
# DIVERGES: no statistics or incremental-tabling notification. The break-points of the clause are cleared with
# `clearBreakPointsClause` (pl-proc.c:1704, BRK1) when there is local data to run the listeners in. `ld` is `nothing` where there is
# no local data (the tests' database builders, `retractClauseDefinition!` without `ld`): then no transaction runs, no break-point is
# cleared and `setLastModifiedPredicate!` takes the global generation. The transaction branch (pl-proc.c:1652-1664) gives the clause its erase generation from the transaction's
# space for a predicate with P_TRANSACT; `GEN_TR_DISCARD_ASSERT` (a discarded transaction's clause) does not set the last-modified
# mark (pl-proc.c:1701).
"""
    retract_clause!(gd, ld, clause, generation) -> Bool

Retract `clause`: it becomes invisible from `generation` on — or, given 0, from a new generation
of the database (the transaction's, inside one). False when it was already retracted (pl-proc.c).
"""
function retract_clause!(
    gd::PL_global_data{T}, ld::Union{Nothing, PL_local_data{T}}, clause::Clause{T},
    generation::gen_t
)::Bool where {T}
    def = clause.predicate
    if generation != 0
        if clause.generation_erased > generation
            clause.generation_erased = generation
        end
    elseif ld !== nothing && ld.transaction.generation != 0 && (def.flags & P_TRANSACT) != 0
        tr = ld.transaction
        if tr.generation < tr.gen_max
            if clause.generation_erased >= tr.generation
                tr.generation += 1
                clause.generation_erased = tr.generation
            end
        else
            return PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :transaction_generations))
        end
    else
        if clause.generation_erased >= gd._generation  # PL_LOCK(L_GENERATION)
            egen = gd._generation + 1
            clause.generation_erased = egen
            gd._generation = egen
        end
    end
    if (clause.flags & CL_ERASED) != 0
        return false
    end
    clause.flags |= CL_ERASED
    deleteActiveClauseFromIndexes!(def, clause)        # just updates "dirtyness"
    def.impl_clauses.number_of_clauses -= 0x00000001
    def.impl_clauses.erased_clauses += 1
    if (clause.flags & UNIT_CLAUSE) == 0
        def.impl_clauses.number_of_rules -= 0x00000001
    end
    registerDirtyDefinition!(gd, def)
    if generation != GEN_TR_DISCARD_ASSERT
        if ld === nothing
            setLastModifiedPredicate!(gd, def, clause.generation_erased)      # …, TWF_RETRACT
        else
            setLastModifiedPredicate!(gd, ld, def, clause.generation_erased, TWF_RETRACT)
        end
    end
    ld === nothing && return true                       # DIVERGES: no local data, no listener to run (see above)
    return clearBreakPointsClause(gd, ld, clause) >= 0  # -1: a listener of the event `retract` raised
end
"`retract_clause!` without local data: no transaction (pl-proc.c)."
function retract_clause!(
    gd::PL_global_data{T}, clause::Clause{T}, generation::gen_t
)::Bool where {T}
    return retract_clause!(gd, nothing, clause, generation)
end

# PORT: pl-proc.c retractClauseDefinition
# DIVERGES: the database and the local data are arguments (the break-points are cleared in `retract_clause!`). The method without `ld` raises no
# update event (`notify` is kept for the signature: the tests' database builders, which have no local data).
"Retract `clause` of `def` (pl-proc.c) without telling the listeners of `def`."
retractClauseDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, clause::Clause{T}, notify::Bool
) where {T} = retract_clause!(gd, nothing, clause, gen_t(0))

# PORT: pl-proc.c retractClauseDefinition
# DIVERGES: as above; the update event (pl-proc.c:1706-1712) is raised, with `ld` to run the listeners in, unless the transaction is
# a bulk one (TR_BULK); inside a transaction (P_TRANSACT) the retract is first offered to `transaction_retract_clause` (pl-proc.c:1714-1721).
"Retract `clause` of `def` (pl-proc.c): erase/1, retract/1 and retractall/1 come through here; false when a listener raised."
function retractClauseDefinition!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, clause::Clause{T},
    notify::Bool
)::Bool where {T}
    if def.events !== nothing && notify && (ld.transaction.flags & TR_BULK) == 0 &&
        !predicate_update_event(gd, ld, def, mk_sym(T, :retract), clause, UInt32(0))
        return false
    end

    if ld.transaction.generation != 0 && (def.flags & P_TRANSACT) != 0
        rc = transaction_retract_clause(gd, ld, clause)
        if rc == 1
            return true
        end
        if rc < 0
            return false
        end
    end
    return retract_clause!(gd, ld, clause, gen_t(0))
end

# PORT: pl-proc.c find_prev
"The clause reference before `cref` in `def`'s clause list; `prev` is the likely one (pl-proc.c)."
function find_prev(
    def::Definition{T}, prev::Union{Nothing, ClauseRef{T}}, cref::ClauseRef{T}
)::Union{Nothing, ClauseRef{T}} where {T}
    if (prev === nothing && def.impl_clauses.first_clause === cref) ||
        (prev !== nothing && prev.next === cref)
        return prev
    end
    p = def.impl_clauses.first_clause
    while p !== nothing
        if p.next === cref
            return p
        end
        p = p.next
    end
    @assert false "find_prev: clause reference not in the clause list"
    return nothing
end

# PORT: pl-proc.c announceErasedClause
"Tell the listeners of the `erase` event that `clause` is going (pl-proc.c): false when a listener raised."
function announceErasedClause(
    gd::PL_global_data{T}, ld::PL_local_data{T}, clause::Clause{T}
)::Bool where {T}
    return callEventHook(gd, ld, PLEV_ERASED_CLAUSE, clause)
end

# PORT: pl-proc.c cleanDefinition
# DIVERGES: no transactions (`tr_starts`); the `erase` event (`announceErasedClause`) is raised when `gd` and `ld` are
# given (EV1), `rcp` (upstream's `bool *`) a `Ref`; the method without them is the tests' (no listeners), and the
# unlinked references are left to the garbage collector (upstream lingers them and frees what no
# one uses, `free_lingering`) — an unlinked reference keeps its `next`, so an enumeration standing on
# it continues. No `LOCKDEF` (no threads) and no `rcp` result; the caller sets `cgc_active`, which
# upstream asserts.
"""
Unlink from `def`'s clause list every erased clause no generation in use can see, then clean its
indexes; the number removed (pl-proc.c).
"""
function cleanDefinition!(
    gd::Union{Nothing, PL_global_data{T}}, ld::Union{Nothing, PL_local_data{T}},
    def::Definition{T},
    ddi::dirty_def_info{T}, start::gen_t, rcp::Base.RefValue{Bool}
)::Int where {T}
    removed = 0
    if mustCleanDefinition(def) && (ddi.flags & DDI_MARKING) != 0
        prev::Union{Nothing, ClauseRef{T}} = nothing
        cref = def.impl_clauses.first_clause
        while cref !== nothing && def.impl_clauses.erased_clauses != 0
            cl = cref.clause::Clause{T}
            if (cl.flags & CL_ERASED) != 0 && ddi_is_garbage(ddi, start, cl)
                if gd !== nothing && ld !== nothing && !announceErasedClause(gd, ld, cl)
                    rcp[] = false                       # *rcp = false
                end
                prev = find_prev(def, prev, cref)
                if prev === nothing
                    def.impl_clauses.first_clause = cref.next
                    if cref.next === nothing
                        def.impl_clauses.last_clause = nothing
                    end
                else
                    prev.next = cref.next
                    if cref.next === nothing
                        def.impl_clauses.last_clause = prev
                    end
                end
                removed += 1
                def.impl_clauses.erased_clauses -= 1
            else
                prev = cref
            end
            cref = cref.next
        end
        if removed != 0
            cleanClauseIndexes!(def, def.impl_clauses, ddi, start)
        end
    end
    return removed
end

# DIVERGES (no upstream function): the tests' call: no `erase` event and no result.
function cleanDefinition!(
    def::Definition{T}, ddi::dirty_def_info{T}, start::gen_t
)::Int where {T}
    return cleanDefinition!(nothing, nothing, def, ddi, start, Ref(true))
end

# PORT: pl-proc.c mustCleanDefinition
"True when `def` has erased clauses to collect (pl-proc.c)."
mustCleanDefinition(def::definition)::Bool = def.impl_clauses.erased_clauses > 0

# ── dirty definition info (pl-proc.c) ───────────────────────────────────────────────────────────
# A clause can be collected if it is invisible in all registered access generations. Up to
# PROC_DIRTY_GENS generations are kept one by one; beyond, the record keeps their interval.

# PORT: pl-proc.c ddi_new
"A dirty-definition record for `def`, not yet marking (pl-proc.c)."
ddi_new(def::Definition{T}) where {T} =
    dirty_def_info{T}(0x0000, 0x0000, def, zeros(gen_t, PROC_DIRTY_GENS))

# PORT: pl-proc.c ddi_reset
"Start marking: no access generations recorded (pl-proc.c)."
function ddi_reset!(ddi::dirty_def_info)::Nothing
    ddi.count = 0x0000
    ddi.flags = DDI_MARKING
    return nothing
end

# PORT: pl-proc.c ddi_contains_gen
"True when access generation `access` is already recorded (pl-proc.c)."
function ddi_contains_gen(ddi::dirty_def_info, access::gen_t)::Bool
    if (ddi.flags & DDI_INTERVALS) == 0
        for i in 1:Int(ddi.count)
            if ddi.access[i] == access
                return true
            end
        end
    else
        i = 1
        while i <= Int(ddi.count)
            f = ddi.access[i]
            t = ddi.access[i + 1]
            i += 2
            if access >= f && access <= t
                return true
            end
        end
    end
    return false
end

# PORT: pl-proc.c ddi_to_intervals
"Collapse the recorded generations and `access` into one interval (pl-proc.c)."
function ddi_to_intervals!(ddi::dirty_def_info, access::gen_t)::Nothing
    min = access
    max = access
    for i in 1:Int(ddi.count)
        a = ddi.access[i]
        if a < min
            min = a
        end
        if a > max
            max = a
        end
    end
    ddi.access[1] = min
    ddi.access[2] = max
    ddi.count = 0x0002
    ddi.flags |= DDI_INTERVALS
    return nothing
end

# PORT: pl-proc.c ddi_interval_add_access_gen
"Widen the recorded interval to include `access` (pl-proc.c)."
function ddi_interval_add_access_gen!(ddi::dirty_def_info, access::gen_t)::Nothing
    if access < ddi.access[1]
        ddi.access[1] = access
    end
    if access > ddi.access[2]
        ddi.access[2] = access
    end
    return nothing
end

# PORT: pl-proc.c ddi_add_access_gen
"Record that the predicate is accessed in generation `access`, while marking (pl-proc.c)."
function ddi_add_access_gen!(ddi::dirty_def_info, access::gen_t)::Nothing
    if (ddi.flags & DDI_MARKING) != 0
        if !ddi_contains_gen(ddi, access)
            if (ddi.flags & DDI_INTERVALS) == 0
                if ddi.count < PROC_DIRTY_GENS
                    ddi.count += 0x0001
                    ddi.access[ddi.count] = access
                else
                    ddi_to_intervals!(ddi, access)
                end
            else
                ddi_interval_add_access_gen!(ddi, access)
            end
        end
    end
    return nothing
end

# PORT: pl-proc.c ddi_is_garbage
# DIVERGES: no transactions, so no `tr_starts`: a clause erased at or after `start` is never
# garbage.
"""
True when erased clause `cl` can be collected: erased before clause GC started, and invisible in
every generation the predicate is accessed in (pl-proc.c).
"""
function ddi_is_garbage(ddi::dirty_def_info, start::gen_t, cl::clause)::Bool
    @assert (ddi.flags & DDI_MARKING) != 0
    if cl.generation_erased >= start
        return false
    end
    if (ddi.flags & DDI_INTERVALS) == 0
        for i in 1:Int(ddi.count)
            if GLOBALLY_VISIBLE_CLAUSE(cl, ddi.access[i])
                return false
            end
        end
    else
        @assert ddi.count == 2
        f = ddi.access[1]
        t = ddi.access[2]
        if !(cl.generation_erased < f || cl.generation_created > t)
            return false
        end
    end
    return true
end

# PORT: pl-proc.c ddi_oldest_generation
"The oldest generation the predicate is accessed in; `GEN_MAX` when none (pl-proc.c)."
function ddi_oldest_generation(ddi::dirty_def_info)::gen_t
    oldest = GEN_MAX
    if (ddi.flags & DDI_INTERVALS) == 0
        for i in 1:Int(ddi.count)
            if ddi.access[i] < oldest
                oldest = ddi.access[i]
            end
        end
    else
        i = 1
        while i <= Int(ddi.count)
            f = ddi.access[i]
            if f < oldest
                oldest = f
            end
            i += 2
        end
    end
    return oldest
end

# PORT: pl-proc.c registerDirtyDefinition
# DIVERGES: no clause-GC thread to signal (`considerClauseGC`) — clause GC runs when
# `pl_garbage_collect_clauses!` is called; no dirty-clause statistics.
"Register `def` as having erased clauses (pl-proc.c)."
function registerDirtyDefinition!(
    gd::PL_global_data{T}, def::Definition{T}
)::Nothing where {T}
    if (def.flags & P_DIRTYREG) == 0
        ddi = ddi_new(def)
        if get!(gd.procedures_dirty, def, ddi) === ddi
            def.flags |= P_DIRTYREG
        end
    end
    return nothing
end

# PORT: pl-proc.c unregisterDirtyDefinition
"Forget that `def` has erased clauses (pl-proc.c)."
function unregisterDirtyDefinition!(
    gd::PL_global_data{T}, def::Definition{T}
)::Nothing where {T}
    if haskey(gd.procedures_dirty, def)
        delete!(gd.procedures_dirty, def)
        def.flags &= ~P_DIRTYREG
    end
    return nothing
end

# PORT: pl-proc.c maybeUnregisterDirtyDefinition
# DIVERGES: no erased predicates to destroy (abolish is not ported).
"Unregister `def` when clause GC left it no erased clauses (pl-proc.c)."
function maybeUnregisterDirtyDefinition!(
    gd::PL_global_data{T}, def::Definition{T}
)::Nothing where {T}
    if (def.flags & P_DIRTYREG) != 0 && def.impl_clauses.erased_clauses == 0
        unregisterDirtyDefinition!(gd, def)
    end
    return nothing
end

# PORT: pl-proc.c pl_garbage_collect_clauses
# DIVERGES: false when a listener of the `erase` event raised (`cleanDefinition`'s `rcp`); no messages, statistics, transactions or lingering references; the predicates a
# running enumeration accesses are those it registered with `pushPredicateAccessObj!`.
"""
    pl_garbage_collect_clauses!(gd, ld) -> Bool

`garbage_collect_clauses/0`: collect every erased clause no generation in use can see — erased
before clause GC started, and invisible to every enumeration still running (pl-proc.c).
"""
function pl_garbage_collect_clauses!(
    gd::PL_global_data{T}, ld::PL_local_data{T}
)::Bool where {T}
    rc = true
    if !isempty(gd.procedures_dirty) && !gd.clauses_cgc_active
        gd.clauses_cgc_active = true
        start_gen = global_generation(gd)
        for ddi in values(gd.procedures_dirty)
            ddi_reset!(ddi)                             # see (*)
        end
        markPredicatesInEnvironments!(ld, gd)
        rcp = Ref(true)                                 # `&rc` of cleanDefinition()
        for (def, ddi) in collect(gd.procedures_dirty)  # maybeUnregister… deletes entries
            if (def.flags & P_FOREIGN) == 0 && def.impl_clauses.erased_clauses > 0
                cleanDefinition!(gd, ld, def, ddi, start_gen, rcp)
            end
            maybeUnregisterDirtyDefinition!(gd, def)
        end
        rc = rcp[]
        gd.clauses_cgc_active = false
    end
    return rc
end

# PORT: pl-proc.c resetProcedure
# DIVERGES: no statistics (`GD->clauses.dirty`); the tabling attributes are cleared and the update listeners destroyed
# (EV1). Upstream's
# `def->impl.any.defined` (the union member overlaying the first clause or the foreign function) is the first clause or
# the foreign function index.
"Reset `proc`'s definition to a pristine one but for `SPY_ME` and `P_DIRTYREG`; `isnew`: drop the indexes at once (pl-proc.c)."
function resetProcedure!(proc::Procedure{T}, isnew::Bool)::Nothing where {T}
    return _resetProcedure!(nothing, proc, isnew)
end

# PORT: pl-proc.c resetProcedure
# DIVERGES: the method with the database (TAB1 TB5), see `setDynamicDefinition!`: a wrapped (tabled) predicate is reset by
# `freeCodesDefinition!(gd, ...)`; the method without it raises a named error for one.
"As `resetProcedure!(proc, isnew)`, for a database (pl-proc.c)."
function resetProcedure!(
    gd::PL_global_data{T}, proc::Procedure{T}, isnew::Bool
)::Nothing where {T}
    return _resetProcedure!(gd, proc, isnew)
end

# ORIGINAL (TAB1 TB5): the body of both `resetProcedure!` methods; `gd === nothing` selects the 2-argument `freeCodesDefinition!`.
function _resetProcedure!(
    gd::Union{Nothing, PL_global_data{T}}, proc::Procedure{T}, isnew::Bool
)::Nothing where {T}
    def = proc.definition
    defined = def.impl_clauses.first_clause !== nothing || def.impl_foreign_function != 0
    if (def.flags & P_DYNAMIC) != 0 || !defined
        isnew = true
    end
    def.flags &= (SPY_ME | P_DIRTYREG)                  # flags0 ^ (flags0 & ~(SPY_ME|P_DIRTYREG))
    _userpred(def.name) && (def.flags |= TRACE_ME)      # if ( userpred ) flags |= TRACE_ME
    def.impl_clauses.number_of_clauses = 0x00000000
    destroy_event_list!(def)                            # if ( def->events ) destroy_event_list(&def->events) (EV1)
    def.tabling === nothing || tbl_reset_tabling_attributes!(def)   # if ( def->tabling ) tbl_reset_tabling_attributes(def)
    deleteIndexes!(def, def.impl_clauses, isnew)
    if gd === nothing
        freeCodesDefinition!(def, !isnew)
    else
        freeCodesDefinition!(gd, def, !isnew)
    end
    return nothing
end

# PORT: pl-proc.c removeClausesPredicate
# DIVERGES: no threads, statistics (`erased_size`, `erased`, `dirty`, `code_size`), debug registration (`registerRetracted`)
# or final-cleanup branch (`CLN_DATA`); the database `gd` is an argument.
"Mark every clause of `def` that comes from source file `sfindex` (0: any) erased; the number marked (pl-proc.c)."
function removeClausesPredicate!(
    gd::PL_global_data{T}, def::Definition{T}, sfindex::Integer, fromfile::Bool
)::Int where {T}
    (def.flags & P_THREAD_LOCAL) != 0 && return 0
    deleted = 0
    update = global_generation(gd) + 1
    c = def.impl_clauses.first_clause
    while c !== nothing
        cl = c.clause::Clause{T}
        next = c.next
        if (sfindex == 0 || sfindex == cl.owner_no) &&
            (!fromfile || cl.line_no > 0) &&
            (cl.flags & CL_ERASED) == 0
            cl.flags |= CL_ERASED
            cl.generation_erased = update
            deleted += 1
            def.impl_clauses.number_of_clauses -= 0x00000001
            def.impl_clauses.erased_clauses += 1
            if (cl.flags & UNIT_CLAUSE) == 0
                def.impl_clauses.number_of_rules -= 0x00000001
            end
            deleteActiveClauseFromIndexes!(def, cl)
        end
        c = next
    end
    gd._generation = update
    deleted > 0 && registerDirtyDefinition!(gd, def)
    return deleted
end

# PORT: pl-proc.c reconsultFinalizePredicate
# (swipl-devel 18168e62, src/pl-proc.c:1914-1976)
# DIVERGES: no threads or locks (`PL_LOCK(L_GENERATION)`, `acquire_def`), no statistics (`code_size`, `erased_size`, `erased`, `dirty`), no
# `registerRetracted` and no `clearBreakPointsClause` (no debugger registry, as `removeClausesPredicate!`), no debug messages; the database
# and the local data are arguments (`setLastModifiedPredicate!` takes `ld`).
"Finalize a reloaded predicate: the clauses the reload left at its magic generation are erased and the new ones created, at one new generation (pl-proc.c)."
function reconsultFinalizePredicate(
    gd::PL_global_data{T}, ld::PL_local_data{T}, rl::sf_reload{T}, def::Definition{T},
    r::p_reload{T}
)::Nothing where {T}
    if (r.flags & P_MODIFIED) != 0
        deleted = 0
        added = 0

        update = global_generation(gd) + gen_t(1)
        cref = def.impl_clauses.first_clause
        while cref !== nothing
            cl = cref.clause::Clause{T}

            if cl.generation_erased == rl.reload_gen && (cl.flags & CL_ERASED) == 0
                cl.flags |= CL_ERASED
                cl.generation_erased = update
                deleted += 1
                def.impl_clauses.number_of_clauses -= 0x00000001
                def.impl_clauses.erased_clauses += 1
                if (cl.flags & UNIT_CLAUSE) == 0
                    def.impl_clauses.number_of_rules -= 0x00000001
                end
                deleteActiveClauseFromIndexes!(def, cl)
            elseif cl.generation_created == rl.reload_gen
                cl.generation_created = update
                added += 1
            end
            cref = cref.next
        end
        gd._generation = update

        if added != 0 || deleted != 0
            flags = UInt32(0)
            added != 0 && (flags |= TWF_ASSERT)
            deleted != 0 && (flags |= TWF_RETRACT)
            setLastModifiedPredicate!(gd, ld, def, update, flags)
        end

        deleted != 0 && registerDirtyDefinition!(gd, def)
        def.flags &= ~P_MODIFIED
    end
    return nothing
end

# PORT: pl-proc.c abolishProcedure
# DIVERGES: no locks, statistics or code-size accounting, no `lingerDefinition` (Julia's garbage collector); the fresh
# definition of an imported link has `shared` 1, as upstream's `newDefinition` (b94d7de5; it was 0, a definition another
# module imported then lost its sharer's count); `proc`'s module is given as `m`.
"Abolish `proc` of module `m`: an imported link is removed, a foreign predicate made normal, else its clauses erased (pl-proc.c)."
function abolishProcedure!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, m::module_t{T}
)::Bool where {T}
    def = proc.definition
    if def.module_ != m.index                           # imported predicate; remove link
        clauses = ClauseList{T}()
        if def.arity > 0
            clauses.args = [arg_info() for _ in 1:(def.arity)]
        else
            clauses.args = nothing
        end
        cd = m.code_data
        ndef = Definition{T}(
            def.functor_name, def.arity, clauses, UInt64(0), def.name, cd.virgin,
            ClauseRef{T}[], cd, 0, m.index, 1           # newDefinition: shared 1
        )
        proc.definition = ndef
        resetProcedure!(gd, proc, true)
        unshareDefinition(def)
    elseif (def.flags & P_FOREIGN) != 0                 # foreign: make normal
        def.impl_clauses.first_clause = nothing
        def.impl_clauses.last_clause = nothing
        def.impl_foreign_function = 0                   # (the union member of `first_clause`)
        resetProcedure!(gd, proc, true)
    elseif (def.flags & P_THREAD_LOCAL) != 0
        return PL_error(
            ld, ERR_PERMISSION_PROC, mk_sym(T, :modify),
            mk_sym(T, :thread_local_procedure), proc
        )
    else                                                # normal Prolog procedure
        removeClausesPredicate!(gd, def, 0, false)
        setDynamicDefinition!(gd, def, false)
        resetProcedure!(gd, proc, false)
    end
    return true
end

# PORT: pl-proc.c retract as pl_retract
# DIVERGES: the predicate is given (no module lookup); `retract(Head)` only — its body is `true`, so
# only facts answer (a rule's body is V9's `decompile`); an SSU clause is no fact, so it never answers
# (upstream's `CLAUSE_SSU_FLAGS` test, a bare head's flags being `UNIT_CLAUSE`; since SSU1) — so the clause is
# unified by its head (`decompileHead!`; upstream `decompile`, whose body side is `true` here). Each
# answer — the retracted clause — is a call of `sink(clause)::Bool` (false to cut) with the bindings
# in place in `ld`, undone when it returns: SWI's foreign frame is rewound after a failed attempt and
# its bindings are undone by backtracking after an answer.
"""
    pl_retract!(gd, ld, def, head, sink)

`retract/1` on dynamic predicate `def` with argument head `head` (pl-proc.c). In the generation
it starts in, unify `head` with each clause in turn; retract each that unifies and call
`sink(clause)` while the bindings hold. A clause someone else retracted first is skipped, and the
enumeration moves to the current generation.
"""
function pl_retract!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, head::term_t, sink::S
)::Nothing where {T, S}
    if (def.flags & P_FOREIGN) != 0
        error("retract/1: permission_error(modify, static_procedure)")
    end
    if (def.flags & P_DYNAMIC) == 0
        if def.impl_clauses.number_of_clauses > 0       # isDefinedProcedure(proc)
            error("retract/1: permission_error(modify, static_procedure)")
        end
        def.flags |= P_DYNAMIC                          # setDynamicDefinition(def, true)
        return nothing                                  # no clauses
    end
    dref = pushPredicateAccessObj!(ld, gd, def)
    popped = false
    try
        gen = dref.generation                           # setGenerationFrameVal()
        chp = ClauseChoice{T}(nothing, word(0))
        cref = firstClause!(ld, _head_argv(ld, def, head), gen, def, chp)
        first_call = true                               # CTX_CNTRL == FRG_FIRST_CALL
        while cref !== nothing
            clause = cref.clause::Clause{T}
            m = Mark(ld)                                # PL_open_foreign_frame()
            try
                # retract(Head) is retract((Head :- true)): a rule's body is not `true`
                if (clause.flags & UNIT_CLAUSE) != 0 && decompileHead!(ld, clause, head)
                    if retractClauseDefinition!(gd, ld, def, clause, true) || !first_call
                        if chp.cref === nothing         # deterministic last one
                            popPredicateAccess!(ld, def)
                            popped = true
                            sink(clause)
                            return nothing
                        end
                        sink(clause) || return nothing  # FRG_CUTTED
                        first_call = false              # FRG_REDO
                    else
                        gen = setGenerationFrame(gd, ld, def)
                    end
                end
                ld.exception_term != 0 && return nothing   # if ( PL_exception(0) ) break
            finally
                Undo!(ld, m)                            # PL_rewind_foreign_frame(fid)
            end
            cref = nextClause!(ld, chp, _head_argv(ld, def, head), gen, def)
        end
    finally
        popped || popPredicateAccess!(ld, def)
    end
    return nothing
end

# PORT: pl-proc.c allVars
# DIVERGES: on the cells — distinct unbound argument cells after `_deref_loc`, a set of positions
# where upstream marks each variable and unmarks them after; a head that is not a compound (an
# atom) has no argument, so `true`.
"True when every argument of the head term reference `head` is a distinct unbound variable (pl-proc.c)."
function allVars(ld::PL_local_data{T}, head::term_t)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(head + 1))
    (k == DU_WORD && _is_gcompound(w)) || return true
    q = valPtr(w)
    seen = Set{Int}()
    for i in 1:arityFunctor(ld.functors, ld.gstack[q])
        ka, _, p = _deref_loc(ld, q + i)
        if ka != DU_CELL || p in seen
            return false
        end
        push!(seen, p)
    end
    return true
end

# PORT: pl-proc.c retractall as pl_retractall
# DIVERGES: the predicate is given (no module lookup). The update events are upstream's (pl-proc.c:3308, :3397): `start` before,
# `end` after unless the call returned early (no first clause, or the last of the clause choice). A clause is unified by its
# head (`decompileHead!`) and the bindings are undone before the next (`PL_rewind_foreign_frame`).
"""
    pl_retractall!(gd, ld, def, head) -> Bool

`retractall/1` on predicate `def` (pl-proc.c): retract every clause visible in the generation it
starts in whose head unifies with `head` — all of them, without unifying, when every argument of
`head` is a distinct variable. Leaves no binding behind. `false` when an exception is pending (an
occurs-check error from a head), which stops it.
"""
function pl_retractall!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, head::term_t
)::Bool where {T}
    if (def.flags & P_FOREIGN) != 0
        error("retractall/1: permission_error(modify, static_procedure)")
    end
    if (def.flags & P_DYNAMIC) == 0
        if def.impl_clauses.number_of_clauses > 0       # isDefinedProcedure(proc)
            error("retractall/1: permission_error(modify, static_procedure)")
        end
        def.flags |= P_DYNAMIC                          # setDynamicDefinition(def, true)
        return true                                     # nothing to retract
    end
    if def.events !== nothing && !retractall_event(gd, ld, def, head, :start)   # retractall_event(def, thehead, FUNCTOR_start1)
        return false
    end
    allvars = allVars(ld, head)
    rc = true
    send = true                                         # false at upstream's `return true` exits: no `end` event
    dref = pushPredicateAccessObj!(ld, gd, def)
    try
        gen = dref.generation
        if allvars
            cref = def.impl_clauses.first_clause
            while cref !== nothing
                cl = cref.clause::Clause{T}
                if visibleClauseCNT(ld, cl, gen)
                    if !retractClauseDefinition!(gd, ld, def, cl, true)
                        ld.exception_term != 0 && break    # if ( PL_exception(0) ) break
                    end
                end
                cref = cref.next
            end
            rc = ld.exception_term == 0                 # ignore plain failures, keep an exception
        else
            chp = ClauseChoice{T}(nothing, word(0))
            cref = firstClause!(ld, _head_argv(ld, def, head), gen, def, chp)
            cref === nothing && (send = false)          # return true
            while cref !== nothing
                cl = cref.clause::Clause{T}
                m = Mark(ld)
                stop = false
                try
                    if decompileHead!(ld, cl, head)
                        if !retractClauseDefinition!(gd, ld, def, cl, true)
                            stop = ld.exception_term != 0   # if ( PL_exception(0) ) break
                            stop && (rc = false)            # rc = retractClauseDefinition(...)
                        end
                    elseif ld.exception_term != 0
                        rc = false                      # rc = false; break
                        stop = true
                    end
                finally
                    Undo!(ld, m)                        # PL_rewind_foreign_frame(fid)
                end
                stop && break
                if chp.cref === nothing
                    send = false                        # return true
                    break
                end
                cref = nextClause!(ld, chp, _head_argv(ld, def, head), gen, def)
            end
        end
    finally
        popPredicateAccess!(ld, def)
    end
    if rc && send && def.events !== nothing
        rc = retractall_event(gd, ld, def, head, :end)  # rc = retractall_event(def, thehead, FUNCTOR_end1)
    end
    return rc
end

# PORT: pl-proc.h mode_arg_is_unbound
"True when argument `arg0` (0-based) of `def` has mode `-` (pl-proc.h)."
mode_arg_is_unbound(def::definition, arg0::Int)::Bool =
    (def.impl_clauses.args::Vector{arg_info})[arg0 + 1].meta == MA_VAR

# ── defining a predicate from a file (pl-proc.c), since R1f ─────────────────────────────────────

# PORT: pl-proc.c overruleImportedProcedure
# DIVERGES: the database `gd` is an argument; a module is an index into its table. A weak (implicit) import is overruled as
# upstream does (pl-proc.c:515-529): the `ignored_weak_import` warning under the flag `warn_override_implicit_import`, then
# `abolishProcedure!` of the link in `target`; `'$import'(PI, weak)` (MOD5a, pl-modul.jl `import_`) makes a weak import and reaches it.
"""
May `target` define `proc` — its own, or an import it may overrule (pl-proc.c)? Raises
`permission_error(redefine, built_in_procedure | imported_procedure, PI)` when not.
"""
function overruleImportedProcedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, target::module_t{T}
)::Bool where {T}
    def = proc.definition                   # we do *not* want a thread-local version
    if (def.flags & P_AUTOLOAD) != 0
        return PL_error(
            ld, ERR_PERMISSION_PROC, mk_sym(T, :redefine), mk_sym(T, :imported_procedure),
            proc
        )
    end
    def.module_ == target.index && return true
    if (gd.modules[def.module_].flags & M_SYSTEM) != 0
        return PL_error(
            ld, ERR_PERMISSION_PROC, mk_sym(T, :redefine), mk_sym(T, :built_in_procedure),
            proc
        )
    elseif (proc.flags & PROC_WEAK) != 0
        if truePrologFlag(ld, PLFLAG_WARN_OVERRIDE_IMPLICIT_IMPORT)
            pi = new_term_ref(ld)
            unify_definition(gd, ld, MODULE_user(gd), pi, def, 0, GP_NAMEARITY) ||
                return false                        # PL_unify_predicate(pi, proc, GP_NAMEARITY)
            printMessage(
                ld, :warning,
                _message_term(ld, :ignored_weak_import, _err_atom(ld, target.atom), pi)
            ) || return false
        end
        return abolishProcedure!(gd, ld, proc, target)
    end
    return PL_error(
        ld, ERR_PERMISSION_PROC, mk_sym(T, :redefine), mk_sym(T, :imported_procedure), proc
    )
end

# `Name/Arity` of `def` in a new term reference, as `PL_unify_term`'s `_PL_PREDICATE_INDICATOR` makes it
# (`unify_definition`, GP_HIDESYSTEM; on the cells since f3b-4).
function _redefine_indicator(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}
)::term_t where {T}
    t = new_term_ref(ld)
    unify_definition(gd, ld, MODULE_user(gd), t, def, 0, GP_HIDESYSTEM | GP_NAMEARITY)
    return t
end


# PORT: pl-proc.c redefineProcedure
# DIVERGES: the database `gd` is an argument; the warnings go to `printMessage`. A definition another file — or C — made is abolished (`abolishProcedure!`: a second file defining a
# predicate, a foreign predicate redefined) after its warning; for a thread-local predicate that is the
# `thread_local_procedure` permission error of abolishProcedure (since LB2, now by `abolishProcedure!` itself).
"""
`proc` is about to get a clause from the source file `sf`, which owns the definition: warn of a
discontiguous predicate or a redefinition, as the style checks ask (pl-proc.c). True to go on.
"""
function redefineProcedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, proc::Procedure{T}, sf::SourceFile{T},
    suppress::Int
)::Bool where {T}
    def = proc.definition

    if (def.flags & P_FOREIGN) != 0
        # first call printMessage() so we can provide info about the old definition
        printMessage(                               # PL_FUNCTOR_CHARS, "redefined_procedure", 2,
            ld, :warning,                           #   PL_CHARS, "foreign", _PL_PREDICATE_INDICATOR
            _message_term(
                ld, :redefined_procedure, _err_atom(ld, mk_sym(T, :foreign)),
                _redefine_indicator(gd, ld, def)
            )
        ) || return false
        # ... then abolish
        return abolishProcedure!(gd, ld, proc, gd.modules[def.module_])
    elseif (def.flags & P_MULTIFILE) == 0
        def = getLocalProcDefinition(gd, ld, def)   # the calling thread's instance (THR-T15): its definition has P_THREAD_LOCAL cleared (pl-proc.c:8102)
        first = hasClausesDefinition(gd, def)
        first === nothing && return true            # (*) see above

        cl = first.clause::Clause{T}
        if cl.owner_no == sf.index
            sf.reload !== nothing && !reloadHasClauses(sf, proc) && return true      # (**) see above
            if ((ld.debugstatus_styleCheck & ~suppress) & DISCONTIGUOUS_STYLE) != 0 &&
                (def.flags & P_DISCONTIGUOUS) == 0 && sf.current_procedure !== nothing
                cur = (sf.current_procedure::Procedure{T}).definition
                printMessage(                       # PL_FUNCTOR_CHARS, "discontiguous", 2,
                    ld, :warning,                   #   _PL_PREDICATE_INDICATOR ×2
                    _message_term(
                        ld, :discontiguous, _redefine_indicator(gd, ld, def),
                        _redefine_indicator(gd, ld, cur)
                    )
                ) || return false
            end
        elseif !hasProcedureSourceFile(sf, proc)
            printMessage(                           # PL_FUNCTOR_CHARS, "redefined_procedure", 2,
                ld, :warning,                       #   PL_CHARS, "static", _PL_PREDICATE_INDICATOR
                _message_term(
                    ld, :redefined_procedure, _err_atom(ld, mk_sym(T, :static)),
                    _redefine_indicator(gd, ld, def)
                )
            ) || return false
            # again, _after_ the printMessage()
            # pl-proc.c:4014 (`ison(def, P_THREAD_LOCAL)` -> ERR_MODIFY_THREAD_LOCAL_PROC) is dead upstream: `def` is the local
            # definition there, which has P_THREAD_LOCAL cleared (pl-proc.c:8102); measured on swipl 10.1.19: the warning
            # `Redefined static procedure`, then abolishProcedure()'s permission_error (pl-proc.c:1537), here `abolishProcedure!`'s.
            return abolishProcedure!(gd, ld, proc, gd.modules[def.module_])
        end
    end
    return true
end

# PORT: pl-proc.c lookupProcedureToDefine
# DIVERGES: the functor is its parts (name, arity); the database `gd` is an argument.
"The procedure `name/arity` of `m` to give a definition, or `nothing` with the error raised (pl-proc.c)."
function lookupProcedureToDefine(
    gd::PL_global_data{T}, ld::PL_local_data{T}, name::T, arity::Int, m::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    proc = isCurrentProcedure(sym_key(name), arity, m)
    if proc !== nothing
        overruleImportedProcedure(gd, ld, proc, m) || return nothing
        return proc
    end
    checkModifySystemProc(gd, ld, sym_key(name), arity) &&
        return lookupProcedure(name, arity, m)
    return nothing
end

# PORT: pl-proc.c patt_masks
"The predicate attributes `'\$set_predicate_attribute'/3` sets, by name (pl-proc.c)."
const patt_masks = (
    (:dynamic, P_DYNAMIC), (:transact, P_TRANSACT), (:multifile, P_MULTIFILE),
    (:locked, P_LOCKED), (:system, P_LOCKED), (:spy, SPY_ME), (:trace, TRACE_ME),
    (:hide_childs, HIDE_CHILDS), (:transparent, P_TRANSPARENT),
    (:discontiguous, P_DISCONTIGUOUS), (:volatile, P_VOLATILE),
    (:thread_local, P_THREAD_LOCAL),
    (:noprofile, P_NOPROFILE), (:iso, P_ISO), (:public, P_PUBLIC),
    (:non_terminal, P_NON_TERMINAL), (:quasi_quotation_syntax, P_QUASI_QUOTATION_SYNTAX),
    (:clausable, P_CLAUSABLE), (:autoload, P_AUTOLOAD), (:ssu, P_SSU_DET), (:det, P_DET),
    (:sig_atomic, P_SIG_ATOMIC)
)

# PORT: pl-proc.c attribute_mask
# DIVERGES: the key is an atom term; the domain error's culprit is put in a new term reference.
"The mask of the predicate attribute `key`, or 0 with `domain_error(predicate_property, Key)` (pl-proc.c)."
function attribute_mask(ld::PL_local_data{T}, key::T)::UInt64 where {T}
    for (k, mask) in patt_masks
        sym_key(key) == sym_key(mk_sym(T, k)) && return mask
    end
    t = PL_new_term_ref(ld)
    setSlotValue!(ld, t + 1, key)
    PL_domain_error(ld, "predicate_property", t)
    return UInt64(0)
end

# PORT: pl-proc.c get_bool_or_int_ex
# DIVERGES: returns the value, or `nothing` with the error raised, where upstream writes it
# through `val`.
"`true`/`on`/1 → 1, `false`/`off`/0 → 0; else `nothing` with `type_error(bool, T)` (pl-proc.c)."
function get_bool_or_int_ex(ld::PL_local_data{T}, t::term_t)::Union{Nothing, Int} where {T}
    b = PL_get_bool(ld, t)
    b === nothing || return Int(b)                  # if ( PL_get_bool(t, val) ) return true
    v = PL_get_integer(ld, t)
    v !== nothing && (v & ~1) == 0 && return v      # accept 0 and 1
    b = PL_get_bool_ex(ld, t)                       # generate an error
    return b === nothing ? nothing : Int(b)
end

# PORT: pl-proc.c get_module as get_module_how
# DIVERGES: the database and the local data are arguments; `mname` is the qualifier's atom WORD (0: none, as
# `stripModuleName_cells` gives it); the module is returned, `contextModule(environment_frame)` an index into
# `gd`'s table. `lookupModule` (a `GP_CREATE`/`GP_DEFINE` qualifier) creates the module, `isCurrentModule` (the
# others) never does.
"The module `get_procedure` looks in: the qualifier `mname` names (created for `GP_CREATE`/`GP_DEFINE`), else the context module (pl-proc.c)."
function get_module_how(
    gd::PL_global_data{T}, ld::PL_local_data{T}, mname::word, how::Int
)::module_t{T} where {T}
    if mname != 0
        hm = how & GP_HOW_MASK
        if hm == GP_CREATE || hm == GP_DEFINE
            return lookupModule(gd, _atom_value(ld, mname))
        elseif hm == GP_FIND || hm == GP_FINDHERE || hm == GP_RESOLVE
            m = isCurrentModule(gd.modules, _atom_value(ld, mname))
            return m === nothing ? MODULE_user(gd) : m
        end
    end
    if ld.environment_frame != 0                        # environment_frame ? contextModule(…) : MODULE_user
        return gd.modules[contextModule(gd, ld, ld.environment_frame)]
    end
    return MODULE_user(gd)
end

# PORT: pl-proc.c get_procedure
# DIVERGES: the procedure is returned (`nothing`: false, with the error raised where upstream raises one), where upstream
# writes it through `proc`; the functor is its parts (`get_head_functor`, `get_functor`: `(name, arity)`); `h` (upstream's
# `term_t h`, since MOD4; 0: none) receives the plain term. The split `get_procedure_*` functions below are kept for their
# callers (they take the context module, or no `h`, as arguments); this is every mode of the C function: `GP_FIND`,
# `GP_FINDHERE`, `GP_CREATE`, `GP_DEFINE`, `GP_RESOLVE`, with or without `GP_NAMEARITY`, `GP_TYPE_QUIET`, `GP_EXISTENCE_ERROR`.
"The procedure the term `descr` (`M:Head` or, with `GP_NAMEARITY`, `M:Name/Arity`) names, found or made as `how` says; the plain term into `h` (pl-proc.c)."
function get_procedure(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, how::Int, h::term_t=0
)::Union{Nothing, Procedure{T}} where {T}
    if (how & GP_NAMEARITY) != 0
        name, arity, mi = get_functor(
            gd, ld, descr, 0, h, GF_PROCEDURE | (how & GP_TYPE_QUIET)
        )
        arity < 0 && return nothing
        m = gd.modules[mi]
    else
        head = PL_new_term_ref(ld)
        ok, loc, mname = stripModuleName_cells(ld, -(descr + 1))    # stripModuleName(valTermRef(descr), &mname)
        ok || return nothing
        _slot_link_loc!(ld, head + 1, loc)                          # *valTermRef(head) = linkValNoG(p)
        m = get_module_how(gd, ld, mname, how)
        h != 0 && PL_put_term(ld, h, head)                          # if ( h ) PL_put_term(h, head)
        name, arity = get_head_functor(ld, head, how)
        arity < 0 && return nothing
    end

    hm = how & GP_HOW_MASK
    if hm == GP_CREATE
        return lookupBodyProcedure(gd, name, arity, m)
    elseif hm == GP_DEFINE
        return lookupProcedureToDefine(gd, ld, name, arity, m)      # nothing: the permission error is raised
    elseif hm == GP_RESOLVE
        return resolveProcedure(gd, name, arity, m)                 # creates an undefined one: no notfound
    end
    p = if hm == GP_FINDHERE
        isCurrentProcedure(sym_key(name), arity, m)
    elseif hm == GP_FIND
        visibleProcedure(gd, name, arity, m)
    else
        error("get_procedure: unknown mode $hm (assert(0) upstream)")
    end
    p !== nothing && return p
    if (how & GP_EXISTENCE_ERROR) != 0                              # notfound:
        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :procedure), descr)
    end
    return nothing
end

# PORT: pl-proc.c get_procedure as get_procedure_findhere
# (the `GP_FINDHERE` path, without `GP_NAMEARITY`, and get_module)
# DIVERGES: `contextModule(environment_frame)`, the module an unqualified term is looked up in, is an
# argument (`context`): it is not ported, and the one caller (`'$source_file'/2`) is not transparent, so
# its context is `system`. A `Module:` qualifier names an existing module, else `user` (get_module's
# `GP_FINDHERE` case: no module is created). The procedure is returned, or `nothing` (a failure, or
# an error raised in `ld`); `h` is not returned.
"The procedure the head `M:Head` in `descr` names, looked up in that module only (pl-proc.c `GP_FINDHERE`)."
function get_procedure_findhere(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, context::module_t{T}
)::Union{Nothing, Procedure{T}} where {T}
    ok, rc, nm = stripModuleName_cells(ld, -(descr + 1))    # stripModuleName(valTermRef(descr), &mname)
    ok || return nothing
    head = PL_new_term_ref(ld)
    _slot_link_loc!(ld, head + 1, rc)                       # *valTermRef(head) = linkValNoG(p)
    if nm != 0                                              # get_module(mname, GP_FINDHERE)
        m = isCurrentModule(gd.modules, _atom_value(ld, nm))
        m === nothing && (m = MODULE_user(gd))
    else
        m = context
    end
    name, arity = get_head_functor(ld, head, 0)
    arity < 0 && return nothing
    return isCurrentProcedure(sym_key(name), arity, m)      # isCurrentProcedure(fdef, m)
end

# PORT: pl-proc.c set_predicate_attribute as pl_set_predicate_attribute3_va
# (PRED_IMPL("$set_predicate_attribute", 3, set_predicate_attribute, PL_FA_TRANSPARENT))
# DIVERGES: `spy` is refused (it needs `GP_RESOLVE`); `ReadingSource` is `LD->read_source`'s file and line (src/pl-modul.jl), `MODULE_parse` the source
# module while reading, else the typein module.
"`'\$set_predicate_attribute'(:Head, +Key, +Value)` (pl-proc.c): set a predicate attribute."
function pl_set_predicate_attribute3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    pred, what, value = PL__t0, PL__t0 + 1, PL__t0 + 2

    key = PL_get_atom_ex(ld, what)
    key === nothing && return FFALSE
    if _tbl_is_predicate_attribute(T, sym_key(key))     # if ( tbl_is_predicate_attribute(key) )
        proc = get_procedure(gd, ld, pred, GP_DEFINE | GP_NAMEARITY)
        proc === nothing && return FFALSE
        return tbl_set_predicate_attribute(ld, proc.definition, key, value) ? FTRUE : FFALSE
    end
    val = get_bool_or_int_ex(ld, value)
    val === nothing && return FFALSE
    att = attribute_mask(ld, key)
    att == 0 && return FFALSE

    (att & SPY_ME) != 0 &&
        throw(NotPortedError{T}(key, "spy points (GP_RESOLVE)", "the debugger"))
    proc = get_procedure(gd, ld, pred, GP_DEFINE | GP_NAMEARITY)
    proc === nothing && return FFALSE
    def = proc.definition

    reading = ReadingSource(ld)
    mparse = MODULE_parse(ld)
    if reading && mparse == def.module_
        sf = lookupSourceFile(gd, ld.read_source.file::T, true)::SourceFile{T}
        rc = setAttrProcedureSource(gd, ld, sf, proc, att, val == 1)
        releaseSourceFile(sf)
        return rc ? FTRUE : FFALSE
    else
        return setAttrDefinition(ld, def, att, val == 1) ? FTRUE : FFALSE
    end
end

# PORT: pl-proc.c get_clause_attribute as pl_get_clause_attribute3_va
# (PRED_IMPL("$get_clause_attribute", 3, get_clause_attribute, 0))
# DIVERGES: `size` is `8 * sizeofClause(length(codes))` bytes — upstream's `offsetof(struct clause, codes[n])` formula over the
# KERNEL's code words (pl-incl.jl: 64 bytes of fields + 8 per word), so the number differs from swipl's whenever the kernel
# compiles a clause to a different number of words. An erased reference is NOT refused (`PL_get_clref` rc -1), only a
# non-reference is (`type_error(db_reference, T)`); `erased` asks the visibility in the environment frame's generation.
"`'\$get_clause_attribute'(+Ref, +Attribute, -Value)` (pl-proc.c): `line_count`, `file`, `owner`, `size`, `fact`, `erased`, `predicate_indicator` or `module` of a clause."
function pl_get_clause_attribute3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    ref, att, value = PL__t0, PL__t0 + 1, PL__t0 + 2

    rc, clause = PL_get_clref(gd, ld, ref)
    rc == 0 && return FFALSE                                # !PL_get_clref(ref, &clause): the error is raised
    clause = clause::Clause{T}
    a = PL_get_atom_ex(ld, att)
    a === nothing && return FFALSE
    k = sym_key(a)

    if k == sym_key(mk_sym(T, :line_count))
        clause.line_no != 0 &&
            return PL_unify_integer(ld, value, Int(clause.line_no)) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :file))
        sf = indexToSourceFile(gd, clause.source_no)
        sf !== nothing && return PL_unify_atom(ld, value, sf.name) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :owner))
        sf = indexToSourceFile(gd, clause.owner_no)
        sf !== nothing && return PL_unify_atom(ld, value, sf.name) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :size))
        return if PL_unify_integer(ld, value, 8 * sizeofClause(length(clause.codes)))
            FTRUE
        else
            FFALSE
        end
    elseif k == sym_key(mk_sym(T, :fact))
        return PL_unify_bool(ld, value, (clause.flags & UNIT_CLAUSE) != 0) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :erased))
        gen = generationFrame(ld.frames[ld.environment_frame])
        return PL_unify_bool(ld, value, !visibleClause(ld, clause, gen)) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :predicate_indicator))
        unify_definition(
            gd, ld, MODULE_user(gd), value, clause.predicate, 0, GP_QUALIFY | GP_NAMEARITY
        ) && return FTRUE
    elseif k == sym_key(mk_sym(T, :module))
        return if PL_unify_atom(ld, value, gd.modules[clauseBodyContext(clause)].atom)
            FTRUE
        else
            FFALSE
        end
    end
    return FFALSE
end

# PORT: pl-proc.c setThreadLocalDefinition
# (pl-proc.c:3797-3838 at the pin, the `O_ENGINES` branch; THR-T15, audit D-1271 decision R12 (a): per-thread definitions are always on.
#     LOCKDEF(def);
#     if ( (val && ison(def, P_THREAD_LOCAL)) || (!val && isoff(def, P_THREAD_LOCAL)) )
#     { UNLOCKDEF(def); return true; }
#     if ( val )                                 /* static --> local */
#     { if ( def->impl.clauses.first_clause )
#       { UNLOCKDEF(def); return PL_error(NULL, 0, NULL, ERR_MODIFY_STATIC_PREDICATE, def); }
#       def->impl.local.local = new_ldef_vector();
#       MEMORY_RELEASE();
#       set(def, P_DYNAMIC|P_TRANSACT|P_VOLATILE|P_THREAD_LOCAL);
#       def->codes = SUPERVISOR(thread_local);
#       UNLOCKDEF(def); return true;
#     } else                                     /* local --> static */
#     { UNLOCKDEF(def);
#       return PL_error(NULL, 0, "predicate is thread-local", ERR_MODIFY_STATIC_PREDICATE, def); }  )
# DIVERGES: `ld` stays an argument (the refusal raises through it), no lock (`LOCKDEF`/`UNLOCKDEF`; one definition is switched by one thread
# at a time here, as `setDynamicDefinition!`). `def->impl.local.local` is the field `local_` (its own field, the union of upstream's `impl`
# is not kept), so the first-clause test precedes the vector as upstream's does. `def->codes = SUPERVISOR(thread_local)` is replaced by
# `freeCodesDefinition!` (reset to `S_VIRGIN`): the kernel has no `S_THREAD_LOCAL` supervisor yet (it is a run-loop label of src/pl-wam.jl, engine
# core: see evidence/THR-T15/handoff.md "blocked on engine core"), so a call that reaches the VM through `proc.definition` reads this shared
# definition (flags `P_THREAD_LOCAL`, no clauses) until that label is ported; the callers that go through `getProcDefinition`/`getLocalProcDefinition`
# read the thread's own instance. The ENGINES=OFF branch (`setDynamicDefinition(def, val)`, then `P_VOLATILE|P_THREAD_LOCAL`) and the shared
# clause list as the thread's own are gone (THR-T14's DIVERGES lists replaced: the rows `tl13`-`tl19` of test/db/test_thread_local_off_swipl.jl
# answer as swipl 10.1.20 does).
"Make `def` thread-local (`val`: refused with a clause in its list) or refuse to make a thread-local predicate static; the per-thread vector is `new_ldef_vector` (pl-proc.c, the `O_ENGINES` branch)."
function setThreadLocalDefinition!(
    ld::PL_local_data{T}, def::Definition{T}, val::Bool
)::Bool where {T}
    if (val && (def.flags & P_THREAD_LOCAL) != 0) ||
        (!val && (def.flags & P_THREAD_LOCAL) == 0)
        return true
    end
    if val                                              # static --> local
        if def.impl_clauses.first_clause !== nothing
            return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")
        end
        def.local_ = new_ldef_vector(T)
        def.flags |= P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL
        freeCodesDefinition!(_query_gd(ld), def, true)  # def->codes = SUPERVISOR(thread_local): reset to S_VIRGIN
        return true
    else                                                # local --> static
        return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "predicate is thread-local")
    end
end

# PORT: pl-proc.c setClausableDefinition
# DIVERGES: `ld` and the database `gd` are arguments (upstream reads `LD`); the refusal is `PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")`
# (upstream's `ERR_MODIFY_STATIC_PREDICATE` carries no message).
"Set (`val`) or clear `P_CLAUSABLE` on `def`; setting it on a predicate with clauses is refused under `protect_static_code` (pl-proc.c)."
function setClausableDefinition!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, val::Bool
)::Bool where {T}
    if val
        if truePrologFlag(ld, PLFLAG_PROTECT_STATIC_CODE) &&
            hasClausesDefinition(gd, def) !== nothing
            return PL_error(ld, ERR_MODIFY_STATIC_PROC, def, "")
        end
        def.flags |= P_CLAUSABLE
    else
        def.flags &= ~P_CLAUSABLE
    end
    return true
end

# PORT: pl-proc.c setDetDefinition
# DIVERGES: the database `gd` is an argument (`freeCodesDefinition!` resets a wrapped predicate through its closure).
"Set (`isdet`) or clear `P_DET` on `def`; either way the supervisor is reset to `S_VIRGIN`, so the next call chains `S_DET` in or out (pl-proc.c)."
function setDetDefinition!(
    gd::PL_global_data{T}, def::Definition{T}, isdet::Bool
)::Bool where {T}
    if (isdet && (def.flags & P_DET) != 0) || (!isdet && (def.flags & P_DET) == 0)
        return true
    end
    if isdet                                        # nondet --> det
        def.flags |= P_DET
        freeCodesDefinition!(gd, def, true)         # reset to S_VIRGIN
    else                                            # det --> nondet
        def.flags &= ~P_DET
        freeCodesDefinition!(gd, def, true)         # reset to S_VIRGIN
    end
    return true
end

# PORT: pl-proc.c setAttrDefinition
# DIVERGES: `ld` is an argument (the thread-local setter raises).
"Set (or clear) attribute `attr` of `def` (pl-proc.c)."
function setAttrDefinition(
    ld::PL_local_data{T}, def::Definition{T}, attr::UInt64, val::Bool
)::Bool where {T}
    attr == P_DYNAMIC && return setDynamicDefinition!(_query_gd(ld), def, val)
    attr == P_THREAD_LOCAL && return setThreadLocalDefinition!(ld, def, val)
    attr == P_CLAUSABLE && return setClausableDefinition!(_query_gd(ld), ld, def, val)
    attr == P_DET && return setDetDefinition!(_query_gd(ld), def, val)
    if val
        def.flags |= attr
    else
        def.flags &= ~attr
    end
    return true
end

# ── meta-predicate declarations (pl-proc.c:1992-2122 at the pin), since MOD4 ─────────────────────
# PORT: pl-proc.c isTransparentMetamask
"Whether the argument masks `args` make `def` transparent — an argument `0..9`, `:`, `^` or `//` (pl-proc.c)."
function isTransparentMetamask(def::Definition{T}, args::Vector{arg_info})::Bool where {T}
    arity = def.arity                               # size_t i, arity = def->functor->arity
    transparent = false
    for i in 0:(arity - 1)
        transparent && break                        # i<arity && !transparent
        ma = args[i + 1].meta
        if MA_NEEDS_TRANSPARENT(ma)
            transparent = true
            break
        end
    end
    return transparent
end

# PORT: pl-proc.c setMetapredicateMask
# DIVERGES: the masks are `def.impl_clauses.args` (upstream's `def->impl.any.args`, the union's common
# field: `lookupProcedure` allocates it for every predicate with arguments).
"Give `def` the argument masks `args`: `P_META`, and `P_TRANSPARENT` as `isTransparentMetamask` says (pl-proc.c)."
function setMetapredicateMask(def::Definition{T}, args::Vector{arg_info})::Nothing where {T}
    arity = def.arity
    if arity > 0
        dargs = def.impl_clauses.args::Vector{arg_info}
        for i in 0:(arity - 1)
            dargs[i + 1].meta = args[i + 1].meta    # def->impl.any.args[i].meta = args[i].meta
        end
    end
    if isTransparentMetamask(def, args)
        def.flags |= P_TRANSPARENT                  # set(def, P_TRANSPARENT)
    else
        def.flags &= ~P_TRANSPARENT                 # clear(def, P_TRANSPARENT)
    end
    def.flags |= P_META                             # set(def, P_META)
    return nothing
end

# PORT: pl-proc.c clear_meta_declaration
# (swipl-devel cbf4e189, src/pl-proc.c:2235-2242)
# DIVERGES: the masks are `def.impl_clauses.args` (see `setMetapredicateMask`).
"Remove the meta-predicate declaration of `def`: every argument `MA_ANY`, `P_META` and `P_TRANSPARENT` cleared (pl-proc.c)."
function clear_meta_declaration(def::Definition{T})::Nothing where {T}
    if def.arity > 0
        dargs = def.impl_clauses.args::Vector{arg_info}
        for i in 1:def.arity
            dargs[i].meta = MA_ANY
        end
    end
    def.flags &= ~(P_META | P_TRANSPARENT)
    return nothing
end

# PORT: pl-proc.c meta_declaration
# (swipl-devel cbf4e189, src/pl-proc.c:2025-2089; since R2 LB4 b2 the `ReadingSource` branch is upstream's,
# `setMetapredicateSource` of src/pl-srcfile.jl: the first boot runs init.pl's `:- meta_predicate` directives)
# DIVERGES: the masks are a vector, where upstream's are on the C stack.
"Declare the meta-argument (`ismeta`) or mode masks of the predicate `spec` names (pl-proc.c)."
function meta_declaration(
    gd::PL_global_data{T}, ld::PL_local_data{T}, spec::term_t, ismeta::Bool
)::Bool where {T}
    head = PL_new_term_ref(ld)
    arg = PL_new_term_ref(ld)
    proc = get_procedure(gd, ld, spec, GP_DEFINE, head)
    proc === nothing && return false
    na = PL_get_name_arity(ld, head)
    na === nothing && return false
    name, arity = na
    args = [arg_info() for _ in 1:arity]            # arg_info args[arity]
    for i in 0:(arity - 1)
        _PL_get_arg(ld, i + 1, head, arg)
        if ismeta && PL_is_integer(ld, arg)
            e = PL_cvt_i_uint(ld, arg)
            e === nothing && return false
            e > 9 && return PL_domain_error(ld, "meta_argument_specifier", arg)
            args[i + 1].meta = UInt8(e & 0xf)       # args[i].meta = e&0xf
        elseif (ma = PL_get_atom(ld, arg)) !== nothing
            mk = sym_key(ma)
            m = if mk == sym_key(mk_sym(T, :+))
                MA_NONVAR
            elseif mk == sym_key(mk_sym(T, :-))
                MA_VAR
            elseif mk == sym_key(mk_sym(T, :?))
                MA_ANY
            elseif !ismeta
                return PL_domain_error(ld, "mode", arg)
            elseif mk == sym_key(mk_sym(T, :*))
                MA_ANY                              # `*` mapped to ?
            elseif mk == sym_key(mk_sym(T, :(:)))
                MA_META
            elseif mk == sym_key(mk_sym(T, :^))
                MA_HAT
            elseif mk == sym_key(mk_sym(T, Symbol("//")))
                MA_DCG
            else
                return PL_domain_error(ld, "meta_argument_specifier", arg)
            end
            args[i + 1].meta = m & 0x0f             # args[i].meta = m&0xf
        elseif ismeta
            return PL_type_error(ld, "meta_argument_specifier", arg)
        else
            return PL_type_error(ld, "mode", arg)
        end
    end

    rc = if ReadingSource(ld)
        sf = lookupSourceFile(gd, ld.read_source.file::T, true)::SourceFile{T}   # lookupSourceFile(source_file_name, true)
        r = setMetapredicateSource(gd, ld, sf, proc, args)
        releaseSourceFile(sf)
        r
    else
        setMetapredicateMask(proc.definition, args)
        true
    end
    PL_reset_term_refs(ld, head)
    return rc
end

# PORT: pl-proc.c meta_predicate
"Declare each `,`-separated specification of `spec` (pl-proc.c)."
function meta_predicate(
    gd::PL_global_data{T}, ld::PL_local_data{T}, spec::term_t, ismeta::Bool
)::Bool where {T}
    tail = PL_copy_term_ref(ld, spec)
    head = PL_new_term_ref(ld)
    while PL_is_functor(ld, tail, mk_sym(T, Symbol(",")), 2)    # PL_is_functor(tail, FUNCTOR_comma2)
        _PL_get_arg(ld, 1, tail, head)
        meta_declaration(gd, ld, head, ismeta) || return false
        _PL_get_arg(ld, 2, tail, tail)
    end
    meta_declaration(gd, ld, tail, ismeta) || return false
    return true
end

# PORT: pl-proc.c meta_predicate as pl_meta_predicate1_va
# (PRED_IMPL("meta_predicate", 1, meta_predicate, PL_FA_TRANSPARENT))
"`meta_predicate(:Spec)` (pl-proc.c): declare meta-predicates."
function pl_meta_predicate1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return meta_predicate(_query_gd(ld), ld, PL__t0, true) ? FTRUE : FFALSE
end

# PORT: pl-proc.c mode as pl_mode1_va
# (PRED_IMPL("mode", 1, mode, PL_FA_TRANSPARENT))
"`mode(:Spec)` (pl-proc.c): declare argument modes (`+`, `-`, `?`)."
function pl_mode1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    return meta_predicate(_query_gd(ld), ld, PL__t0, false) ? FTRUE : FFALSE
end

# PORT: pl-proc.c PL_meta_predicate
# (pl-proc.c:2173-2231 at the pin, since MOD4)
# DIVERGES: `fatalError` is a Julia `error` (a boot-time table mistake, never a Prolog error); the spec is
# a `String` read by byte, as upstream's `const unsigned char *`.
"Declare the meta-argument masks of `proc` from the C spec string `spec_s` (`\"+0\"`, `\":?\"`, …) (pl-proc.c)."
function PL_meta_predicate(proc::Procedure{T}, spec_s::String)::Bool where {T}
    def = proc.definition
    arity = def.arity
    transparent = false
    s = codeunits(spec_s)
    j = 1                                           # const unsigned char *s = spec_s
    for i in 0:(arity - 1)
        spec_c = j <= length(s) ? s[j] : 0x00       # int spec_c = *s
        spec = if spec_c == UInt8('+')
            MA_NONVAR
        elseif spec_c == UInt8('-')
            MA_VAR
        elseif spec_c == UInt8('?')
            MA_ANY
        elseif spec_c == UInt8(':')
            MA_META
        elseif spec_c == UInt8('^')
            MA_HAT
        elseif spec_c == UInt8('/') && j + 1 <= length(s) && s[j + 1] == UInt8('/')
            j += 1                                  # s++
            MA_DCG
        elseif UInt8('0') <= spec_c <= UInt8('9')
            UInt8(spec_c - UInt8('0'))
        else                                        # invalid:
            error("Invalid meta-argument for $(def.name)/$(arity): $(spec_s)")   # fatalError(…)
        end
        (def.impl_clauses.args::Vector{arg_info})[i + 1].meta = spec & 0x0f   # def->impl.any.args[i].meta
        MA_NEEDS_TRANSPARENT(spec) && (transparent = true)
        j += 1                                      # i++, s++
    end
    if transparent
        def.flags |= P_TRANSPARENT                  # set(def, P_TRANSPARENT)
    else
        def.flags &= ~P_TRANSPARENT                 # clear(def, P_TRANSPARENT)
    end
    def.flags |= P_META                             # set(def, P_META)
    return true
end

# PORT: pl-proc.c get_procedure as get_procedure_create
# (the `GP_CREATE` case, as retractall/1 asks it; the `GP_DEFINE` case above is the other port)
# DIVERGES: `GP_CREATE` only, as a function of its own (the generic `get_procedure` above does the same with `GP_CREATE`); the term stripped of its
# module (`PL_strip_module`, which puts the plain head in `h`), its functor from the head (`get_head_functor`: the
# `callable` type error) and `lookupBodyProcedure` in that module. A qualifier naming no module creates it
# (`PL_strip_module` -> `stripModule_cells`, since MOD1).
"The procedure the head term `descr` (`M:Head`) names, found or created for a body to call (pl-proc.c); `h` holds the plain head."
function get_procedure_create(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, h::term_t
)::Union{Nothing, Procedure{T}} where {T}
    head = PL_new_term_ref(ld)
    ok, m = PL_strip_module(gd, ld, descr, 0, head)
    ok || return nothing
    PL_put_term(ld, h, head)                            # if ( h ) PL_put_term(h, head)
    name, arity = get_head_functor(ld, head, 0)
    arity < 0 && return nothing
    return lookupBodyProcedure(gd, name, arity, gd.modules[m])
end

# PORT: pl-proc.c get_procedure as get_procedure_find
# (the `GP_FIND` case, as clause/2 asks it: `get_procedure(head, &proc, 0, GP_FIND)`)
# DIVERGES: `GP_FIND` without `GP_NAMEARITY`, no `h` and no `GP_EXISTENCE_ERROR`, as a function of its own
# (the generic `get_procedure` above does the same). The term is stripped of its qualifiers (`stripModuleName_cells`) and
# `get_module`'s `GP_FIND` case is inlined: the module a qualifier names if it is current (`isCurrentModule`:
# none is created), else `user`; no qualifier, the context module (since MOD2; pl-proc.c:727-728). Not found:
# `nothing` with no error, as upstream's `notfound` without `GP_EXISTENCE_ERROR`.
"The defined procedure the head term `descr` (`M:Head`) names, as seen from its module, or `nothing` (pl-proc.c)."
function get_procedure_find(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t
)::Union{Nothing, Procedure{T}} where {T}
    head = PL_new_term_ref(ld)
    ok, loc, mname = stripModuleName_cells(ld, -(descr + 1))  # stripModuleName(valTermRef(descr), &mname)
    ok || return nothing
    _slot_link_loc!(ld, head + 1, loc)                  # *valTermRef(head) = linkValNoG(p)
    m = MODULE_user(gd)                                 # get_module(mname, GP_FIND)
    if mname != 0
        cm = isCurrentModule(gd.modules, _atom_value(ld, mname))
        if cm !== nothing                               # isCurrentModule(mname), else MODULE_user
            m = cm
        end
    elseif ld.environment_frame != 0                    # environment_frame ? contextModule(…) : user
        m = gd.modules[contextModule(gd, ld, ld.environment_frame)]
    end
    name, arity = get_head_functor(ld, head, GP_FIND)
    arity < 0 && return nothing
    return visibleProcedure(gd, name, arity, m)         # GP_FIND: found -> out; else notfound
end

# PORT: pl-proc.c get_procedure as get_procedure_resolve
# (the `GP_RESOLVE` case without `GP_NAMEARITY`, as `tbl_variant_table` asks it: `get_procedure(variant, &proc, 0,
# GP_RESOLVE|GP_EXISTENCE_ERROR)`; pl-proc.c:741-805 at the pin)
# DIVERGES: as `get_procedure_find`: `get_module`'s `GP_RESOLVE` rule is its `GP_FIND` rule (a qualifier names its module if it is
# current, else `user`; none: the context module of the environment frame); the procedure is returned, or `nothing` with an error
# raised in `ld` (the type error of a non-callable); no `h`. `GP_EXISTENCE_ERROR` never fires: `resolveProcedure` creates an
# undefined procedure when none is visible, as upstream's `GP_RESOLVE` case does.
"The procedure a dynamic call to the head term `descr` (`M:Head`) runs, created undefined when none is visible, or `nothing` (pl-proc.c)."
function get_procedure_resolve(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t
)::Union{Nothing, Procedure{T}} where {T}
    head = PL_new_term_ref(ld)
    ok, loc, mname = stripModuleName_cells(ld, -(descr + 1))  # stripModuleName(valTermRef(descr), &mname)
    ok || return nothing
    _slot_link_loc!(ld, head + 1, loc)                  # *valTermRef(head) = linkValNoG(p)
    m = MODULE_user(gd)                                 # get_module(mname, GP_RESOLVE)
    if mname != 0
        cm = isCurrentModule(gd.modules, _atom_value(ld, mname))
        cm !== nothing && (m = cm)
    elseif ld.environment_frame != 0                    # environment_frame ? contextModule(…) : user
        m = gd.modules[contextModule(gd, ld, ld.environment_frame)]
    end
    name, arity = get_head_functor(ld, head, GP_RESOLVE)
    arity < 0 && return nothing
    return resolveProcedure(gd, name, arity, m)         # case GP_RESOLVE
end

# PORT: pl-proc.c get_functor as get_functor_procedure
# (the body of `get_functor` after the module is stripped; `how` as upstream's: `GF_PROCEDURE`, `GF_NAMEARITY`)
# DIVERGES: returns `(name, arity)`, arity -1 with the error raised where upstream returns false and writes `fdef`; no `h`.
# `GP_TYPE_QUIET` in `how` (since W1-SRC2: `get_procedure` passes it on) raises no `type_error(predicate_indicator, Head)`.
"The `(name, arity)` of `Name/Arity`, `Name//Arity` (+2) or, without `GF_NAMEARITY`, a head in `head`, else arity -1 with an error raised (pl-proc.c)."
function get_functor_procedure(
    ld::PL_local_data{T}, head::term_t, how::Int=GF_PROCEDURE
)::Tuple{T, Int} where {T}
    dcgpi = false
    if PL_is_functor(ld, head, mk_sym(T, :/), 2) ||
        (dcgpi = PL_is_functor(ld, head, mk_sym(T, :(//)), 2))
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, head, a)
        name = PL_get_atom_ex(ld, a)                    # PL_get_atom_ex(a, &name)
        name === nothing && return (mk_nil(T), -1)
        _PL_get_arg(ld, 2, head, a)
        arity = PL_get_integer_ex(ld, a)                # get_arity: PL_get_integer_ex
        arity === nothing && return (mk_nil(T), -1)
        if arity < 0
            PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), a)
            return (mk_nil(T), -1)
        end
        arity += dcgpi ? 2 : 0
        if (how & GF_PROCEDURE) != 0 && arity > MAXARITY    # maxarity: (how&GF_PROCEDURE) ? MAXARITY : -1
            PL_error(
                ld, "", 0, "limit is $MAXARITY, request = $arity", ERR_REPRESENTATION,
                mk_sym(T, :max_procedure_arity)
            )
            return (mk_nil(T), -1)
        end
        return (name, arity)
    end
    fd = (how & GF_NAMEARITY) == 0 ? PL_get_functor(ld, head) : nothing   # !(how&GF_NAMEARITY) && PL_get_functor(head, fdef)
    if fd === nothing
        (how & GP_TYPE_QUIET) == 0 &&           # if ( how & GP_TYPE_QUIET ) return false
            PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), head)
        return (mk_nil(T), -1)
    end
    return (fd[1], fd[2])
end

# PORT: pl-proc.c get_functor
# DIVERGES: returns `(name, arity, m)` - arity -1 with the error raised for upstream's false; the module is an
# index into `gd`'s table, passed in (0 for upstream's NULL: the context module, `PL_strip_module`'s rule) and
# returned; `h` (0: none) receives the plain term as upstream's. `GP_TYPE_QUIET` in `how` is `get_functor_procedure`'s.
"The `(name, arity, m)` of the `M:Name/Arity` (or head) in `descr`; `GP_NOT_QUALIFIED` leaves `m` and the term as given (pl-proc.c)."
function get_functor(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, m::Int, h::term_t, how::Int
)::Tuple{T, Int, Int} where {T}
    head = descr
    if (how & GP_NOT_QUALIFIED) == 0
        head = PL_new_term_ref(ld)
        ok, m = PL_strip_module(gd, ld, descr, m, head)     # PL_strip_module(descr, m, head)
        ok || return (mk_nil(T), -1, m)
    end
    name, arity = get_functor_procedure(ld, head, how)
    arity < 0 && return (name, -1, m)
    h != 0 && PL_put_term(ld, h, head)                  # if ( h ) PL_put_term(h, head)
    return (name, arity, m)
end

# PORT: pl-proc.c get_procedure as get_procedure_namearity
# (the `GP_NAMEARITY` case with `GP_FIND` or `GP_FINDHERE`, optionally `GP_EXISTENCE_ERROR`: `'$end_aux'/2` and compile_predicates/1)
# DIVERGES: `contextModule` is an argument (`context`, an unqualified term's module; both callers: `system` for the non-transparent
# `'$end_aux'/2`, `user` for the transparent compile_predicates/1, whose caller's context is not ported); `get_functor`'s
# `PL_strip_module` is the kernel's (a qualifier names its module, which `lookupModule` creates, as upstream: measured). The procedure
# is returned, or `nothing` (a failure or an error raised in `ld`). The existence error's culprit is `descr` itself.
"The procedure the `M:Name/Arity` (or head) in `descr` names, per `how` (`GP_FIND`/`GP_FINDHERE`, `GP_EXISTENCE_ERROR`), or `nothing` (pl-proc.c)."
function get_procedure_namearity(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, context::module_t{T},
    how::Int
)::Union{Nothing, Procedure{T}} where {T}
    head = PL_new_term_ref(ld)
    ok, mi = PL_strip_module(gd, ld, descr, context.index, head)   # PL_strip_module(descr, m, head)
    ok || return nothing
    name, arity = get_functor_procedure(ld, head)
    arity < 0 && return nothing
    m = gd.modules[mi]
    p = if (how & GP_HOW_MASK) == GP_FINDHERE
        isCurrentProcedure(sym_key(name), arity, m)
    else
        visibleProcedure(gd, name, arity, m)
    end
    if p === nothing && (how & GP_EXISTENCE_ERROR) != 0
        PL_error(ld, ERR_EXISTENCE, mk_sym(T, :procedure), descr)
    end
    return p
end

# PORT: pl-proc.c get_procedure as get_procedure_find_namearity
# (`get_procedure(A2, &proc, 0, GP_NAMEARITY)`, GP_FIND being 0, as `'$end_aux'/2` asks it)
"The procedure the `M:Name/Arity` (or head) in `descr` names, as visible from its module, or `nothing` (pl-proc.c)."
get_procedure_find_namearity(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t, context::module_t{T}
) where {T} = get_procedure_namearity(gd, ld, descr, context, GP_FIND | GP_NAMEARITY)

# PORT: pl-proc.c get_procedure as get_procedure_resolve_namearity
# (`get_procedure(type, &proc, 0, GP_RESOLVE|GP_NAMEARITY)`, as `get_event_listp` asks it; pl-proc.c:733-790)
# DIVERGES: the procedure is returned, or `nothing` (a failure or an error raised in `ld`); `h` is 0; `get_functor`'s module
# rule is `PL_strip_module`'s (an unqualified term gets the context module, `user` outside a frame). An undefined procedure is
# CREATED in the module (`resolveProcedure`), as upstream: a listener may be registered before the predicate exists.
"The procedure a dynamic call to the `M:Name/Arity` (or head) in `descr` runs, created undefined when none is visible, or `nothing` (pl-proc.c)."
function get_procedure_resolve_namearity(
    gd::PL_global_data{T}, ld::PL_local_data{T}, descr::term_t
)::Union{Nothing, Procedure{T}} where {T}
    name, arity, mi = get_functor(gd, ld, descr, 0, 0, GF_PROCEDURE)    # get_functor(descr, &fdef, &m, h, GF_PROCEDURE)
    arity < 0 && return nothing
    return resolveProcedure(gd, name, arity, gd.modules[mi])            # case GP_RESOLVE
end

# ── retract/1, a non-deterministic foreign predicate (pl-proc.c; NF2, docs/architecture.md) ─────────────
# PORT: pl-proc.c alloc_retract_context as alloc_retract_context!
# DIVERGES: the heap copy is a record of the local data's pool (`ld.retract_contexts`, design D3) and the
# result is its index — the `REDO_PTR` context `PL_retry_address` encodes — where upstream's is the address.
# `*ctx = *ctx0` copies field by field (the record's `chp` is its own).
"Copy the first call's context `ctx0` into a record of retract/1's pool; the record's index (pl-proc.c)."
function alloc_retract_context!(
    ld::PL_local_data{T}, ctx0::retract_context{T}
)::Int where {T}
    k = alloc_foreign_state!(ld.retract_contexts)      # allocForeignState(sizeof(*ctx))
    ctx = ld.retract_contexts.states[k]
    ctx.def = ctx0.def                                  # *ctx = *ctx0
    ctx.chp.cref = ctx0.chp.cref
    ctx.chp.key = ctx0.chp.key
    ctx.allocated = true
    return k
end

# PORT: pl-proc.c free_retract_context as free_retract_context!
# DIVERGES: the context is its record and its pool index `k` (0 for the first call's buffer, which is not
# `allocated`). `leaveDefinition` is a no-op upstream (pl-incl.h:1348).
"Release retract/1's context `ctx` (index `k`): pop its predicate access, free its record if it is one (pl-proc.c)."
function free_retract_context!(
    ld::PL_local_data{T}, ctx::retract_context{T}, k::Int
)::Nothing where {T}
    popPredicateAccess!(ld, ctx.def::Definition{T})
    # leaveDefinition(ctx->def): (void)0 upstream
    if ctx.allocated
        free_foreign_state!(ld.retract_contexts, k)     # freeForeignState(ctx, sizeof(*ctx))
    end
    return nothing
end

# PORT: pl-proc.c retract as pl_retract1_va
# The pin cbf4e189 plus upstream fix ea1b569bd (BP2, a named backport): `cl` takes the SSU neck of the flags.
# (PRED_IMPL("retract", 1, retract, PL_FA_TRANSPARENT|PL_FA_NONDETERMINISTIC|PL_FA_ISO))
# DIVERGES: the context is a record of `ld.retract_contexts`, its index the `REDO_PTR` context (design D3);
# `ctxbuf`, upstream's C-stack buffer, is the local data's scratch record `ld.retract_ctxbuf` (no Prolog
# runs during a call, so it is never in use twice), and `ctx === ctxbuf` is upstream's `ctx == &ctxbuf`.
# THE CLAUSE TERM IS ITS TWO SIDES (`decompile!`'s convention): upstream builds `cl` — the head when the
# body is `true`, else `Head :- Body` — and `decompile(clause, cl)`; a bare head matches a FACT only
# (`decompile` fails a rule against a term that is no `:-/2`, pl-comp.c:6308), so it is
# `UNIT_CLAUSE && decompileHead!`, and `Head :- Body` is `decompile!(clause, head, body)` (a fact's body
# unifies with `true`, pl-comp.c:6293-6302) of a fact or of a clause whose neck is `:-` (upstream's
# `PL_unify_functor(term, clause_functor(clause))`, pl-comp.c:6308, against the neck of the call's flags — the
# rebuilt `:-/2` until upstream's fix ea1b569bd, which gives `cl` the neck its SSU flags name:
# `retract((H => B))` removes an SSU clause); `cl` itself is not built. Upstream's `CLAUSE_SSU_FLAGS` test
# (pl-proc.c) is written as is (since SSU1). The functor and its
# `type_error(callable, Head)` are `get_head_functor`'s (the kernel's `PL_get_functor` takes any word;
# the callable test is upstream's `PL_get_functor`'s). `argv` is the head's argument cells
# (`_head_argv`), read where a search reads it. `protectCRef`/`unprotectCRef` are `(void)0` upstream
# without `O_DEBUG` (pl-proc.c:83-88); no `DEBUG` lines.
"`retract(+Clause)` (pl-proc.c): retract a clause that unifies with `Clause`, one per answer, on backtracking the next."
function pl_retract1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    term = PL__t0
    ctxbuf = ld.retract_ctxbuf
    pool = ld.retract_contexts

    if PL_foreign_control(PL__ctx) == FRG_CUTTED
        k = PL_foreign_context_address(PL__ctx)          # ctx = CTX_PTR
        ctx = pool.states[k]
        # unprotectCRef(ctx->chp.cref): (void)0
        free_retract_context!(ld, ctx, k)
        return FTRUE
    end

    gd = _query_gd(ld)
    fr = ld.environment_frame
    m = 0                                               # Module m = NULL
    cl = PL_new_term_ref(ld)
    head = PL_new_term_ref(ld)
    body = PL_new_term_ref(ld)

    ok, m = PL_strip_module_ex(gd, ld, term, m, cl)
    ok || return FFALSE
    ok, m, flags = get_head_and_body_clause(gd, ld, cl, head, body, m)
    ok || return FFALSE
    bk, bw, _ = _deref_loc(ld, -(body + 1))
    # !(flags&CLAUSE_SSU_FLAGS) && PL_get_atom(body, &b) && b == ATOM_true: `cl` is the head, else `Neck(Head, Body)`
    cl_is_head =
        (flags & CLAUSE_SSU_FLAGS) == 0 && bk == DU_WORD &&
        bw == _atom_word!(ld, mk_sym(T, Symbol("true")))

    if PL_foreign_control(PL__ctx) == FRG_FIRST_CALL
        name, arity = get_head_functor(ld, head, 0)     # PL_get_functor(head, &fd), else ERR_TYPE callable
        arity < 0 && return FFALSE
        fd = sym_key(name)
        proc = isCurrentProcedure(fd, arity, gd.modules[m])
        if proc === nothing
            checkModifySystemProc(gd, ld, fd, arity)
            return FFALSE
        end

        def = getProcDefinition(gd, ld, proc)

        if (def.flags & P_FOREIGN) != 0
            return PL_error(ld, ERR_MODIFY_STATIC_PROC, proc) ? FTRUE : FFALSE
        end
        if (def.flags & P_DYNAMIC) == 0
            if isDefinedProcedure(gd, proc)
                return PL_error(ld, ERR_MODIFY_STATIC_PROC, proc) ? FTRUE : FFALSE
            end
            setDynamicDefinition!(gd, def, true)        # implicit
            return FFALSE                               # no clauses
        end

        # enterDefinition(def): (void)0 upstream
        dref = pushPredicateAccessObj!(ld, gd, def)
        # The frame's generation is the access object's, as upstream stores it (pl-proc.c:3179-3180), whatever generation the
        # frame took at the call (audit D-0713 (3): no assert that the two are equal).
        ld.frames[fr].generation = dref.generation      # setGenerationFrameVal(environment_frame, dref->generation)
        ctxbuf.chp.cref = nothing
        ctxbuf.chp.key = word(0)
        cref = firstClause!(
            ld, _head_argv(ld, def, head), generationFrame(ld.frames[fr]), def, ctxbuf.chp
        )
        if cref === nothing
            popPredicateAccess!(ld, def)
            # leaveDefinition(def): (void)0
            return FFALSE
        end

        ctx = ctxbuf
        ctx.def = def
        ctx.allocated = false
        k = 0
    else
        k = PL_foreign_context_address(PL__ctx)          # ctx = CTX_PTR
        ctx = pool.states[k]
        def = ctx.def::Definition{T}
        # unprotectCRef(ctx->chp.cref): (void)0
        cref = nextClause!(
            ld, ctx.chp, _head_argv(ld, def, head), generationFrame(ld.frames[fr]), def
        )
    end

    fid = PL_open_foreign_frame(ld)
    if fid == 0
        free_retract_context!(ld, ctx, k)
        return FFALSE
    end

    while cref !== nothing
        clause = cref.clause::Clause{T}

        # (clause->flags&CLAUSE_SSU_FLAGS) == (flags&CLAUSE_SSU_FLAGS) && decompile(clause, cl, 0)
        # decompile's PL_unify_functor(term, clause_functor(clause)) against the neck of the call's flags; a fact
        # (UNIT_CLAUSE) matches only `Head :- true`
        neck_ok =
            if (clause.flags & UNIT_CLAUSE) != 0
                (flags & CLAUSE_SSU_FLAGS) == 0
            else
                clause_functor(ld, clause.flags) == clause_functor(ld, flags)
            end
        matched =
            (clause.flags & CLAUSE_SSU_FLAGS) == (flags & CLAUSE_SSU_FLAGS) && if cl_is_head
                (clause.flags & UNIT_CLAUSE) != 0 && decompileHead!(ld, clause, head)
            else
                neck_ok && decompile!(ld, clause, head, body)
            end
        if matched
            if retractClauseDefinition!(gd, ld, def, clause, true) ||
                PL_foreign_control(PL__ctx) != FRG_FIRST_CALL
                if ctx.chp.cref === nothing             # deterministic last one
                    free_retract_context!(ld, ctx, k)
                    PL_close_foreign_frame(ld, fid)
                    return FTRUE
                end

                if ctx === ctxbuf                       # non-determinisic; save state
                    k = alloc_retract_context!(ld, ctx)
                    ctx = pool.states[k]
                end

                # protectCRef(ctx->chp.cref): (void)0
                PL_close_foreign_frame(ld, fid)
                return PL_retry_address(k)              # ForeignRedoPtr(ctx)
            else
                setGenerationFrame(gd, ld, fr)          # the first clause was retracted meanwhile
            end
        end

        PL_exception(ld, 0) != 0 && break

        PL_rewind_foreign_frame(ld, fid)
        cref = nextClause!(
            ld, ctx.chp, _head_argv(ld, def, head), generationFrame(ld.frames[fr]), def
        )
    end

    PL_close_foreign_frame(ld, fid)
    free_retract_context!(ld, ctx, k)
    return FFALSE
end

# PORT: pl-proc.c retractall as pl_retractall1_va
# (PRED_IMPL("retractall", 1, retractall, PL_FA_NONDETERMINISTIC|PL_FA_ISO))
# DIVERGES: registered as a deterministic variadic built-in (the body never leaves a choice point; upstream's
# NONDETERMINISTIC flag only gives it a foreign frame); the work is `pl_retractall!` below (its permission checks are
# the ones here, done first with the Prolog error); the update events are `pl_retractall!`'s. Kept deterministic after
# NF1 (audit D-0136 Q6: representation only). RE-CHECK: a `prolog_current_frame/1` or `prolog_current_choice/1` row
# around retractall/1 that differs from swipl ports the NONDETERMINISTIC flag.
"`retractall(+Head)`: retract every clause whose head unifies with `Head`, creating the predicate dynamic if it is new (pl-proc.c)."
function pl_retractall1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    head = PL__t0
    thehead = PL_new_term_ref(ld)
    proc = get_procedure_create(gd, ld, head, thehead)
    proc === nothing && return FFALSE
    def = getProcDefinition(gd, ld, proc)                           # THR-T15: the calling thread's instance
    if (def.flags & P_FOREIGN) != 0
        PL_error(ld, ERR_MODIFY_STATIC_PROC, proc)
        return FFALSE
    end
    if (def.flags & P_DYNAMIC) == 0
        if isDefinedProcedure(gd, proc)
            PL_error(ld, ERR_MODIFY_STATIC_PROC, proc)
            return FFALSE
        end
        return setDynamicDefinition!(gd, def, true) ? FTRUE : FFALSE  # nothing to retract
    end
    return pl_retractall!(gd, ld, def, thehead) ? FTRUE : FFALSE
end

# PORT: pl-proc.c get_arity
# DIVERGES: returns the arity, or `nothing` with the error raised, where upstream writes it through `arity`.
"The arity in `t` plus `extra` (an integer not below 0, at most `maxarity` unless that is negative), or `nothing` with an error raised (pl-proc.c)."
function get_arity(
    ld::PL_local_data{T}, t::term_t, extra::Int, maxarity::Int
)::Union{Nothing, Int} where {T}
    a = PL_get_integer_ex(ld, t)
    a === nothing && return nothing
    if a < 0
        PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), t)
        return nothing
    end
    a += extra
    if maxarity >= 0 && a > maxarity
        PL_error(
            ld, "", 0, "limit is $maxarity, request = $a", ERR_REPRESENTATION,
            mk_sym(T, :max_procedure_arity)
        )
        return nothing
    end
    return a
end

# PORT: pl-proc.c do_abolish
# DIVERGES: the functor is its parts; `isCurrentFunctor` (no functor, so no procedure: success) is the lookup of the
# procedure itself, `checkModifySystemProc` of a name that has no functor having nothing to refuse.
"Abolish the procedure `atom`/`arity` of module `m` (pl-proc.c)."
function do_abolish(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}, atom::term_t, arity::term_t
)::foreign_t where {T}
    name = PL_get_atom_ex(ld, atom)
    name === nothing && return FFALSE
    a = get_arity(ld, arity, 0, MAXARITY)
    a === nothing && return FFALSE

    checkModifySystemProc(gd, ld, sym_key(name), a) || return FFALSE
    proc = isCurrentProcedure(sym_key(name), a, m)
    proc === nothing && return FTRUE

    if truePrologFlag(ld, PLFLAG_ISO) && (proc.definition.flags & P_DYNAMIC) == 0
        PL_error(ld, ERR_MODIFY_STATIC_PROC, proc)
        return FFALSE
    end

    return abolishProcedure!(gd, ld, proc, m) ? FTRUE : FFALSE
end

# PORT: pl-proc.c pl_abolish
# (FRG("abolish", 2, pl_abolish, META), pl-ext.c:126)
# DIVERGES: the database is the query's (`_query_gd`); the module an index into its table.
"`abolish(:Name, +Arity)`: abolish the predicate `Name/Arity` (pl-proc.c)."
function pl_abolish(
    ld::PL_local_data{T}, name::term_t, arity::term_t
)::foreign_t where {T}
    gd = _query_gd(ld)
    plain = PL_new_term_ref(ld)
    ok, m = PL_strip_module(gd, ld, name, 0, plain)     # PL_strip_module(name, &m, name)
    ok || return FFALSE
    return do_abolish(gd, ld, gd.modules[m], plain, arity)
end

# PORT: pl-proc.c pl_abolish1
# (FRG("abolish", 1, pl_abolish1, META|ISO), pl-ext.c:125)
# DIVERGES: as pl_abolish.
"`abolish(:PredicateIndicator)`: abolish the predicate `Name/Arity` (pl-proc.c)."
function pl_abolish1(ld::PL_local_data{T}, spec::term_t)::foreign_t where {T}
    gd = _query_gd(ld)
    name = PL_new_term_ref(ld)
    arity = PL_new_term_ref(ld)
    plain = PL_new_term_ref(ld)

    ok, m = PL_strip_module(gd, ld, spec, 0, plain)     # PL_strip_module(spec, &m, spec)
    ok || return FFALSE

    if !PL_is_functor(ld, plain, mk_sym(T, :/), 2)
        PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), plain)
        return FFALSE
    end

    _PL_get_arg(ld, 1, plain, name)
    _PL_get_arg(ld, 2, plain, arity)

    return do_abolish(gd, ld, gd.modules[m], name, arity)
end

# PORT: pl-proc.c pl_garbage_collect_clauses as pl_garbage_collect_clauses0
# (FRG("garbage_collect_clauses", 0, pl_garbage_collect_clauses, 0), pl-ext.c:171)
# DIVERGES: the database is the query's (`_query_gd`); `pl_garbage_collect_clauses!` is the Julia function.
"`garbage_collect_clauses`: collect the erased clauses nothing can see (pl-proc.c)."
pl_garbage_collect_clauses0(ld::PL_local_data{T}) where {T} =
    pl_garbage_collect_clauses!(_query_gd(ld), ld) ? FTRUE : FFALSE

# Upstream: pl-fli.c PL_strip_module_flags, as PL_strip_module_nocreate
# DIVERGES: `PL_strip_module_flags` with `SM_NOCREATE`; as `PL_strip_module` (the module an index into `gd`'s table, returned; `m` is NULL on entry) with the flag fixed to
# `SM_NOCREATE` (pl-modul.c `stripModule`, 823-828): a qualifier naming no existing module makes the strip FAIL.
"""
    PL_strip_module_nocreate(gd, ld, raw, plain) -> (ok, m)

Put the term in `raw`, stripped of its atom `Module:` qualifiers, into `plain`, and return the module they name, which must
exist; with no qualifier the context module (pl-fli.c, pl-modul.c).
"""
function PL_strip_module_nocreate(
    gd::PL_global_data{T}, ld::PL_local_data{T}, raw::term_t, plain::term_t
)::Tuple{Bool, Int} where {T}
    k, w, q = _deref_loc(ld, -(raw + 1))                    # p = valTermRef(raw); deRef(p)
    if _is_colon2_word(ld, k, w)                            # hasFunctor(*p, FUNCTOR_colon2)
        ok, rc, nm = stripModuleName_cells(ld, -(raw + 1))  # stripModule(p, m, flags)
        ok || return (false, 0)
        m = 0
        if nm != 0                                          # if ( mname )
            mm = isCurrentModule(gd.modules, _atom_value(ld, nm))   # SM_NOCREATE: isCurrentModule(mname)
            mm === nothing && return (false, 0)             # return NULL
            m = mm.index
        elseif ld.environment_frame != 0
            m = contextModule(gd, ld, ld.environment_frame)
        else
            m = MODULE_user(gd).index
        end
        _slot_link_loc!(ld, plain + 1, rc)                  # setHandle(plain, linkValI(p))
        return (true, m)
    end
    m = if ld.environment_frame != 0                        # *m = environment_frame ? contextModule(…) : MODULE_user
        contextModule(gd, ld, ld.environment_frame)
    else
        MODULE_user(gd).index
    end
    raw != plain && _slot_link_loc!(ld, plain + 1, (k, w, q))
    return (true, m)
end

# ORIGINAL: PL_get_functor of a term that is a compound or a text atom; a number or a string has no functor (upstream's
# `PL_get_functor` fails for them: its `isTerm` and `isTextAtom` tests; the kernel's reads an atom word of any non-compound word).
"The `(name, arity)` of the compound or text atom `t` holds, else `nothing` (pl-fli.c `PL_get_functor`)."
function _cp_get_functor(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Tuple{T, Int}} where {T}
    (PL_is_compound(ld, t) || PL_is_atom(ld, t)) || return nothing
    return PL_get_functor(ld, t)
end

# PORT: pl-proc.c pl_current_predicate
# (FRG("\$c_current_predicate", 2, pl_current_predicate, NDET|META), pl-ext.c:132)
# DIVERGES: the state is a record of the local data's pool (`ld.cur_pred_enums`), its index the `REDO_PTR` context; the
# procedures are the keys of the module's table at the first call, in its order (upstream's hash order), each looked up again
# when its turn comes (one removed meanwhile is skipped). The database is the query's (`_query_gd`).
"`\$c_current_predicate(?Name, :Head)`: the predicates of a module, one per answer (pl-proc.c)."
function pl_current_predicate(
    ld::PL_local_data{T}, name::term_t, spec::term_t, ctx::control_t{T}
)::foreign_t where {T}
    pool = ld.cur_pred_enums
    ctl = PL_foreign_control(ctx)
    if ctl == FRG_CUTTED                                    # e = ForeignContextPtr(h); freeTableEnum(e)
        free_foreign_state!(pool, PL_foreign_context_address(ctx))
        return FTRUE
    end

    gd = _query_gd(ld)
    functor = PL_new_term_ref(ld)
    ok, mi = PL_strip_module_nocreate(gd, ld, spec, functor)
    ok || return FFALSE
    m = gd.modules[mi]

    n = PL_get_atom(ld, name)
    if n === nothing
        PL_is_variable(ld, name) || return FFALSE           # n = NULL_ATOM
    end
    f = _cp_get_functor(ld, functor)
    if f === nothing
        PL_is_variable(ld, functor) || return FFALSE        # f = 0
    end

    if ctl == FRG_FIRST_CALL
        if f !== nothing
            isCurrentProcedure(sym_key(f[1]), f[2], m) === nothing && return FFALSE
            return PL_unify_atom(ld, name, f[1]) ? FTRUE : FFALSE   # PL_unify_atom(name, nameFunctor(f))
        end
        idx = alloc_foreign_state!(pool)                    # e = newTableEnumWP(m->procedures)
        e = pool.states[idx]
        resize!(e.keys, 0)
        append!(e.keys, keys(m.procedures))
        e.next = 1
    else                                                    # FRG_REDO: e = ForeignContextPtr(h)
        idx = PL_foreign_context_address(ctx)
        e = pool.states[idx]
    end

    while e.next <= length(e.keys)                          # advanceTableEnum(e, NULL, &tv)
        key = e.keys[e.next]
        e.next += 1
        proc = get(m.procedures, key, nothing)
        proc === nothing && continue
        fname = proc.definition.name                        # fdef->name
        (n !== nothing && sym_key(n) != sym_key(fname)) && continue
        PL_unify_atom(ld, name, fname) || continue
        PL_unify_functor(ld, functor, fname, proc.definition.arity) || continue
        return PL_retry_address(idx)                        # ForeignRedoPtr(e)
    end

    free_foreign_state!(pool, idx)                          # freeTableEnum(e)
    return FFALSE
end

# ORIGINAL (PR1): the `clean:` label of pl-proc.c `current_predicate`, on a pool record: the table and module enumerations,
# the acquired module, and the state itself. Every exit of the kernel's function after the record is made passes here.
"Free what the `cur_enum` at index `idx` of `ld.cur_enums` holds, and the record itself."
function _cur_enum_clean!(
    gd::PL_global_data{T}, ld::PL_local_data{T}, idx::Int
)::Nothing where {T}
    pool = ld.cur_enums
    e = pool.states[idx]
    e.emod != 0 && freeModuleEnum(gd, ld, e.emod)           # if ( e->emod ) freeModuleEnum(e->emod)
    if e.module_ != 0 && e.macq                             # if ( e->module && e->macq ) releaseModule(e->module)
        releaseModule(gd, ld, gd.modules[e.module_])
    end
    free_foreign_state!(pool, idx)                          # freeForeignState(e, sizeof(*e))
    return nothing
end

# PORT: pl-proc.c current_predicate as pl_current_predicate1_va
# (PRED_IMPL("current_predicate", 1, current_predicate, PL_FA_TRANSPARENT|PL_FA_NONDETERMINISTIC|PL_FA_ISO))
# DIVERGES: the state is a record of the local data's pool (`ld.cur_enums`), its index the `REDO_PTR` context, made at the
# start of the module set-up (upstream builds `e0` on the C stack and copies it at the end) and freed at every exit that follows
# (upstream's `return false` after a first `advanceModuleEnum` or `acquireModule` that finds no module returns before its
# `clean:`; here the module enumeration is freed); the procedure table is the keys at the moment a module's turn comes, in its
# order (upstream's hash order), each looked up again when its turn comes. The database is the query's (`_query_gd`); the
# modules are indices into its table.
"`current_predicate(:PredicateIndicator)`: the predicates that are defined and visible, one per answer (pl-proc.c)."
function pl_current_predicate1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    pool = ld.cur_enums
    ctl = PL_foreign_control(PL__ctx)
    gd = _query_gd(ld)
    spec = PL__t0
    mt = 0                                                  # term_t mt = 0: module-term
    nt = 0                                                  # name-term
    at = 0                                                  # arity-term
    aextra = 0

    if ctl != FRG_CUTTED
        pi = PL_copy_term_ref(ld, spec)
        nt = PL_new_term_ref(ld)
        at = PL_new_term_ref(ld)

        colon = mk_sym(T, :(:))
        while PL_is_functor(ld, pi, colon, 2)
            mt == 0 && (mt = PL_new_term_ref(ld))
            _PL_get_arg(ld, 1, pi, mt)
            _PL_get_arg(ld, 2, pi, pi)
        end

        if PL_is_functor(ld, pi, mk_sym(T, :/), 2)
            _PL_get_arg(ld, 1, pi, nt)
            _PL_get_arg(ld, 2, pi, at)
        elseif PL_is_functor(ld, pi, mk_sym(T, Symbol("//")), 2)
            _PL_get_arg(ld, 1, pi, nt)
            _PL_get_arg(ld, 2, pi, at)
            aextra = 2
        elseif PL_is_variable(ld, pi)
            a = PL_new_term_ref(ld)
            fdiv = lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :/)), 2)
            (a != 0 && PL_cons_functor(ld, a, fdiv, nt, at) && PL_unify(ld, pi, a)) ||
                return FFALSE
        else
            PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), spec)
            return FFALSE
        end
    end

    if ctl == FRG_FIRST_CALL
        ename = PL_get_atom(ld, nt)
        if ename === nothing && !PL_is_variable(ld, nt)
            PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), spec)
            return FFALSE
        end
        earity = PL_get_integer(ld, at)
        if earity !== nothing
            if earity < 0
                PL_error(ld, ERR_DOMAIN, mk_sym(T, :not_less_than_zero), at)
                return FFALSE
            end
            earity += aextra
        else
            if !PL_is_variable(ld, at)
                PL_error(ld, ERR_TYPE, mk_sym(T, :predicate_indicator), spec)
                return FFALSE
            end
            earity = -1
        end

        idx = alloc_foreign_state!(pool)                    # e = allocForeignState; every field is set again
        e = pool.states[idx]
        e.name = ename
        e.arity = earity
        e.has_functor = ename !== nothing && earity >= 0    # e->functor = PL_new_functor(e->name, e->arity)
        e.macq = false
        e.module_ = 0
        e.super = 0
        e.has_epred = false
        resize!(e.epred_keys, 0)
        e.epred_next = 1
        e.emod = 0

        if mt != 0
            if PL_is_variable(ld, mt)
                e.emod = newModuleEnum(ld, 0)
                mm = advanceModuleEnum(gd, ld, ld.module_enums.states[e.emod])
                if mm === nothing
                    _cur_enum_clean!(gd, ld, idx)
                    return FFALSE
                end
                e.module_ = mm.index
            else
                mname = PL_get_atom_ex(ld, mt)
                mm = mname === nothing ? nothing : acquireModule(gd, mname)
                if mm === nothing
                    _cur_enum_clean!(gd, ld, idx)
                    return FFALSE
                end
                e.module_ = mm.index
                e.macq = true
            end
        else
            e.module_ = if ld.environment_frame != 0
                contextModule(gd, ld, ld.environment_frame)
            else
                MODULE_user(gd).index
            end
            e.super = e.module_
        end

        if e.has_functor
            if e.emod == 0                                  # fully specified
                rval =
                    visibleProcedure(gd, e.name::T, e.arity, gd.modules[e.module_]) !==
                    nothing
                _cur_enum_clean!(gd, ld, idx)
                return rval ? FTRUE : FFALSE
            end
        else
            e.has_epred = true                              # e->epred = newTableEnumWP(e->module->procedures)
            append!(e.epred_keys, keys(gd.modules[e.module_].procedures))
        end
    elseif ctl == FRG_REDO
        idx = PL_foreign_context_address(PL__ctx)           # e = CTX_PTR
        e = pool.states[idx]
    else                                                    # FRG_CUTTED
        _cur_enum_clean!(gd, ld, PL_foreign_context_address(PL__ctx))
        return FTRUE
    end

    system = sym_key(mk_sym(T, :system))
    while true
        mod = gd.modules[e.module_]
        if e.has_functor                                    # _M:foo/2
            if visibleProcedure(gd, e.name::T, e.arity, mod) !== nothing
                PL_unify_atom(ld, mt, mod.atom)

                mm = advanceModuleEnum(gd, ld, ld.module_enums.states[e.emod])
                if mm !== nothing
                    e.module_ = mm.index
                    return PL_retry_address(idx)            # ForeignRedoPtr(e)
                else
                    _cur_enum_clean!(gd, ld, idx)
                    return FTRUE
                end
            end
        else
            # e->epred enumerates the table of `e->super` once the walk moved to a super module (else of `e->module`)
            tmod = e.super != 0 ? gd.modules[e.super] : mod
            while e.epred_next <= length(e.epred_keys)      # advanceTableEnum(e->epred, &tk, &tv)
                proc = get(tmod.procedures, e.epred_keys[e.epred_next], nothing)
                e.epred_next += 1
                proc === nothing && continue
                fdname = proc.definition.name               # fd = valueFunctor(f)
                fdarity = proc.definition.arity

                if (e.name === nothing || sym_key(e.name::T) == sym_key(fdname)) &&
                    (e.arity < 0 || e.arity == fdarity) &&
                    fdarity >= aextra &&
                    isDefinedProcedure(gd, proc)
                    mt != 0 && PL_unify_atom(ld, mt, mod.atom)
                    e.name === nothing && PL_unify_atom(ld, nt, fdname)
                    e.arity < 0 && PL_unify_integer(ld, at, fdarity - aextra)

                    return PL_retry_address(idx)            # ForeignRedoPtr(e)
                end
            end
        end

        if e.emod != 0                                      # enumerate all modules
            mm = advanceModuleEnum(gd, ld, ld.module_enums.states[e.emod])
            while mm !== nothing                            # skip hidden modules
                (SYSTEM_MODE(ld) || mm.name == system || sym_key(mm.class) != system) &&
                    break
                mm = advanceModuleEnum(gd, ld, ld.module_enums.states[e.emod])
            end
            if mm !== nothing
                e.super = e.module_ = mm.index
            else
                break
            end
        elseif !e.has_functor && e.super != 0 && !isempty(gd.modules[e.super].supers)
            e.super = gd.modules[e.super].supers[1]         # advance to user-modules
        # TBD upstream: handle multiple supers
        else
            break                                           # finished all modules
        end

        if !e.has_functor
            resize!(e.epred_keys, 0)                        # freeTableEnum; newTableEnumWP(e->super->procedures)
            append!(e.epred_keys, keys(gd.modules[e.super].procedures))
            e.epred_next = 1
        end
    end

    _cur_enum_clean!(gd, ld, idx)
    return FFALSE
end

# PORT: pl-proc.c unify_meta_argument
# DIVERGES: the database's atoms are terms of the type `T` (`mk_sym`); `ld` is an argument.
"Unify argument `i` (from 0) of the term `head` with the meta-argument specifier of `def`'s argument `i` (pl-proc.c)."
function unify_meta_argument(
    ld::PL_local_data{T}, head::term_t, def::Definition{T}, i::Int
)::Bool where {T}
    arg = PL_new_term_ref(ld)
    m = (def.impl_clauses.args::Vector{arg_info})[i + 1].meta

    _PL_get_arg(ld, i + 1, head, arg)
    if m < 10
        return PL_unify_integer(ld, arg, Int(m))
    else
        a = if m == MA_META
            Symbol(":")
        elseif m == MA_VAR
            Symbol("-")
        elseif m == MA_ANY
            Symbol("?")
        elseif m == MA_NONVAR
            Symbol("+")
        elseif m == MA_HAT
            Symbol("^")
        elseif m == MA_DCG
            Symbol("//")
        else
            error("unify_meta_argument: meta specifier $m")      # assert(0)
        end
        return PL_unify_atom(ld, arg, mk_sym(T, a))
    end
end

# PORT: pl-proc.c unify_meta_pattern
"Unify `head` with the meta-predicate pattern of `proc`, e.g. `maplist(2, ?, ?)` (pl-proc.c)."
function unify_meta_pattern(
    ld::PL_local_data{T}, proc::Procedure{T}, head::term_t
)::Bool where {T}
    def = proc.definition
    if PL_unify_functor(ld, head, def.name, def.arity)
        for i in 0:(def.arity - 1)
            unify_meta_argument(ld, head, def, i) || return false
        end
        return true
    end
    return false
end

# PORT: pl-proc.c num_visible_clauses
# DIVERGES: the database is an argument and `rules` is `key == ATOM_number_of_rules`. DIVERGES (representation): global field standing in for
# LD->reload.generation, owner TH1 (`gd.reload_generation`: the function has the database only).
"The number of clauses (or of rules) of `def` the current generation sees (pl-proc.c)."
function num_visible_clauses(
    gd::PL_global_data{T}, def::Definition{T}, rules::Bool
)::Int where {T}
    count = Int(
        rules ? def.impl_clauses.number_of_rules : def.impl_clauses.number_of_clauses
    )

    if count > 0 && (gd.reload_generation != GEN_INVALID || (def.flags & P_DYNAMIC) != 0)
        gen = current_generation(gd, def)

        count = 0
        c = def.impl_clauses.first_clause
        while c !== nothing
            cl = c.clause::Clause{T}
            if !(rules && (cl.flags & UNIT_CLAUSE) != 0) &&
                visibleClause(cl, gen, gd.reload_generation)
                count += 1
            end
            c = c.next
        end
    end

    return count
end
"`num_visible_clauses` for the local data `ld`: the transaction's generation inside a transaction (pl-proc.c)."
function num_visible_clauses(
    gd::PL_global_data{T}, ld::PL_local_data{T}, def::Definition{T}, rules::Bool
)::Int where {T}
    count = Int(
        rules ? def.impl_clauses.number_of_rules : def.impl_clauses.number_of_clauses
    )

    if count > 0 && (gd.reload_generation != GEN_INVALID || (def.flags & P_DYNAMIC) != 0)
        gen = current_generation(gd, ld, def)

        count = 0
        c = def.impl_clauses.first_clause
        while c !== nothing
            cl = c.clause::Clause{T}
            if !(rules && (cl.flags & UNIT_CLAUSE) != 0) && visibleClause(ld, cl, gen)
                count += 1
            end
            c = c.next
        end
    end

    return count
end

# PORT: pl-proc.c sizeof_predicate
# DIVERGES: the kernel's own count, not upstream's byte count (`sizeof(*def)` and the C structs of the supervisor and the
# clause indexes, which no Julia value has): the supervisor's code words and each clause as `module_code_size` counts it,
# 8 bytes a word (pl-proc.c:3547-3566 sums the same parts).
"The size in bytes of `def` as the kernel counts it (pl-proc.c)."
function sizeof_predicate(def::Definition{T})::Int where {T}
    size = 8 * length(def.codes)                            # sizeof_supervisor(def->codes)
    if (def.flags & P_FOREIGN) == 0
        c = def.impl_clauses.first_clause
        while c !== nothing
            cl = c.clause::Clause{T}
            size += 8 * (sizeofClause(length(cl.codes)) + SIZEOF_CREF_CLAUSE)
            c = c.next
        end
    end
    return size
end

# ORIGINAL (PIN1, D-0447 item 4): upstream keeps `GD->clauses.erased_size` as a running total (ATOMIC_ADD/SUB at erase and at
# `release_clause`) and has no function that sums it; the kernel keeps no global total, so this is the per-definition piece
# of `_statistics_erased`: each erased clause still in the list as `sizeof_predicate` counts a clause, 8 bytes a word.
"The size in bytes of the erased clauses `def` still lists, those clause GC has not yet unlinked (pl-proc.c)."
function sizeof_erased_clauses(def::Definition{T})::Int where {T}
    size = 0
    c = def.impl_clauses.first_clause
    while c !== nothing
        cl = c.clause::Clause{T}
        if (cl.flags & CL_ERASED) != 0
            size += 8 * (sizeofClause(length(cl.codes)) + SIZEOF_CREF_CLAUSE)
        end
        c = c.next
    end
    return size
end

# PORT: pl-proc.c get_predicate_attribute as pl_get_predicate_attribute3_va
# (PRED_IMPL("$get_predicate_attribute", 3, get_predicate_attribute, PL_FA_TRANSPARENT))
# DIVERGES: `indexed` is refused by name (`NotPortedError`: its value is a Prolog dict per index and dicts are NOT PORTED);
# `last_modified_generation` is `def.last_modified` (pl-proc.c:3690-3699; since THR-A29, `setLastModifiedPredicate!` writes it); `size` is `sizeof_predicate`, the kernel's own count (pl-proc.c:3657-3659);
# `erased_clause_space` is `sizeof_erased_clauses`, the kernel's own bytes (swipl: 112 a clause);
# the tabling keys (`tbl_is_predicate_attribute`) are `tbl_get_predicate_attribute`'s (src/pl-tabling.jl), which fails for a
# definition without `tabling` properties, as upstream does; the `P_TRANSACT` branch (3639-3641) is left to a transactions step.
# Since THR-T15 `number_of_clauses`, `last_modified_generation`, `number_of_rules`, `size` and `erased_clauses`/`erased_clause_space` read
# `getProcDefinition(proc)` (the thread's instance of a thread-local predicate), as upstream does; the other keys read the shared definition.
"`'\$get_predicate_attribute'(:Head, +Key, -Value)`: a property of the predicate `Head` names (pl-proc.c)."
function pl_get_predicate_attribute3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    pred, what, value = PL__t0, PL__t0 + 1, PL__t0 + 2
    head = PL_new_term_ref(ld)

    ok, mi = PL_strip_module(gd, ld, pred, 0, head)
    ok || return FFALSE
    module_ = gd.modules[mi]
    fd = _cp_get_functor(ld, head)
    fd === nothing && return FFALSE
    proc = visibleProcedure(gd, fd[1], fd[2], module_)
    if proc === nothing
        proc = isCurrentProcedure(sym_key(fd[1]), fd[2], module_)
        proc === nothing && return FFALSE
    end
    def = proc.definition

    key = PL_get_atom(ld, what)
    if key === nothing
        PL_error(ld, ERR_TYPE, mk_sym(T, :atom), what)
        return FFALSE
    end
    k = sym_key(key)
    clist = def.impl_clauses

    if k == sym_key(mk_sym(T, :imported))
        module_.index == def.module_ && return FFALSE
        return PL_unify_atom(ld, value, gd.modules[def.module_].atom) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :indexed))
        throw(
            NotPortedError{T}(key, "indexed(L): the Prolog dict of an index property", "R3")
        )
    elseif k == sym_key(mk_sym(T, :meta_predicate))
        (def.flags & P_META) == 0 && return FFALSE
        return unify_meta_pattern(ld, proc, value) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :exported))
        return if PL_unify_integer(ld, value, isPublicModule(module_, proc) ? 1 : 0)
            FTRUE
        else
            FFALSE
        end
    elseif k == sym_key(mk_sym(T, :defined))
        d = isDefinedProcedure(gd, proc) ? 1 : 0
        return PL_unify_integer(ld, value, d) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :line_count)) || k == sym_key(mk_sym(T, :file))
        rc = false
        if (def.flags & (P_FOREIGN | P_THREAD_LOCAL)) == 0
            if clist.first_clause !== nothing
                clause = clist.first_clause.clause::Clause{T}
                line = Int(clause.line_no)
                if line != 0
                    if k == sym_key(mk_sym(T, :line_count))
                        rc = PL_unify_integer(ld, value, line)
                    else
                        sf = indexToSourceFile(gd, clause.source_no)
                        sf === nothing || (rc = PL_unify_atom(ld, value, sf.name))
                    end
                end
            end
        end
        return rc ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :foreign))
        return if PL_unify_integer(ld, value, (def.flags & P_FOREIGN) != 0 ? 1 : 0)
            FTRUE
        else
            FFALSE
        end
    elseif k == sym_key(mk_sym(T, :number_of_clauses))
        (def.flags & P_FOREIGN) != 0 && return FFALSE
        def = getProcDefinition(gd, ld, proc)                   # THR-T15: the calling thread's instance
        num_clauses = num_visible_clauses(gd, ld, def, false)
        num_clauses == 0 && (def.flags & P_DYNAMIC) == 0 && return FFALSE
        return PL_unify_int64(ld, value, num_clauses) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :last_modified_generation))
        (def.flags & P_FOREIGN) != 0 && return FFALSE
        def = getProcDefinition(gd, ld, proc)
        g = if (def.flags & P_TRANSACT) != 0 && ld.transaction.generation != 0     # pl-proc.c:3696-3697
            Int(
                transaction_last_modified_predicate(ld, def, def.last_modified)
            )
        else
            Int(def.last_modified)
        end
        return PL_unify_int64(ld, value, g) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :number_of_rules))
        (def.flags & P_FOREIGN) != 0 && return FFALSE
        def = getProcDefinition(gd, ld, proc)
        def.impl_clauses.number_of_clauses == 0 && (def.flags & P_DYNAMIC) == 0 &&
            return FFALSE
        return if PL_unify_integer(ld, value, num_visible_clauses(gd, ld, def, true))
            FTRUE
        else
            FFALSE
        end
    elseif k == sym_key(mk_sym(T, :size))
        def = getProcDefinition(gd, ld, proc)
        return PL_unify_integer(ld, value, sizeof_predicate(def)) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :erased_clauses)) ||
        k == sym_key(mk_sym(T, :erased_clause_space))
        (def.flags & P_FOREIGN) != 0 && return FFALSE
        def = getProcDefinition(gd, ld, proc)
        clist = def.impl_clauses
        clist.erased_clauses == 0 && return FFALSE
        if k == sym_key(mk_sym(T, :erased_clauses))
            return PL_unify_int64(ld, value, Int(clist.erased_clauses)) ? FTRUE : FFALSE
        end
        return PL_unify_int64(ld, value, sizeof_erased_clauses(def)) ? FTRUE : FFALSE
    elseif k == sym_key(mk_sym(T, :primary_index))
        clist.pindex_verified || update_primary_index!(def, gd.reload_generation)
        if !clist.unindexed
            return if PL_unify_integer(ld, value, Int(clist.primary_index) + 1)
                FTRUE
            else
                FFALSE
            end
        end
        return FFALSE
    elseif _tbl_is_predicate_attribute(T, k)
        return tbl_get_predicate_attribute(ld, def, key, value) ? FTRUE : FFALSE
    else
        att = attribute_mask(ld, key)
        att == 0 && return FFALSE
        return PL_unify_integer(ld, value, (def.flags & att) != 0 ? 1 : 0) ? FTRUE : FFALSE
    end
end

# PORT: pl-tabling.c tbl_is_predicate_attribute as _tbl_is_predicate_attribute
# (pl-tabling.c:11494-11508 at the pin, declared in pl-tabling.h)
# DIVERGES: the key is the atom's `sym_key` (a `UInt64`) and the term type comes first, `mk_sym` interns the eleven names; the
# eleven attributes and the answer are those of upstream's `||` chain.
"Whether `k` (an atom's `sym_key`) is a tabling attribute of a predicate (pl-tabling.c)."
function _tbl_is_predicate_attribute(::Type{T}, k::UInt64)::Bool where {T}
    return k in (
        sym_key(mk_sym(T, :abstract)), sym_key(mk_sym(T, :subgoal_abstract)),
        sym_key(mk_sym(T, :answer_abstract)), sym_key(mk_sym(T, :max_answers)),
        sym_key(mk_sym(T, :monotonic)), sym_key(mk_sym(T, :incremental)),
        sym_key(mk_sym(T, :tshared)), sym_key(mk_sym(T, :opaque)),
        sym_key(mk_sym(T, :lazy)),
        sym_key(mk_sym(T, :tabled)), sym_key(mk_sym(T, :tabled_variant))
    )
end

# PORT: pl-proc.c get_predicate_attribute as _predicate_number_of_clauses
# (swipl-devel cbf4e189, src/pl-proc.c:3648-3657, the ATOM_number_of_clauses branch of PRED_IMPL
# `'$get_predicate_attribute'`/3 :3577)
# DIVERGES: that one key, as a function of the definition (the T1 reader of src/boot_image.jl calls it); the predicate
# itself is not registered here.
"The `number_of_clauses` attribute of `def`, or `nothing` where upstream's attribute fails (pl-proc.c:3648-3658)."
function _predicate_number_of_clauses(
    gd::PL_global_data{T}, def::Definition{T}
)::Union{Nothing, Int} where {T}
    (def.flags & P_FOREIGN) != 0 && return nothing
    n = num_visible_clauses(gd, def, false)
    (n == 0 && (def.flags & P_DYNAMIC) == 0) && return nothing
    return n
end

# PORT: pl-index.c $set_candidate_indexes as pl_set_candidate_indexes2_va
# (PRED_IMPL("$set_candidate_indexes", 2, set_candidate_indexes, PL_FA_TRANSPARENT); pl-index.c:3538-3553 at the pin)
# UNREGISTERED: no `PL_extension` row (the boot-image pin step adds it); here and not in src/pl-index.jl because
# `PL_local_data` is defined after that file. `set_candidate_indexes!` takes no lock (no threads).
# DIVERGES: when `Max` is negative upstream names `A3` in `PL_domain_error` — a term reference past the two arguments of
# this predicate (swipl 10.1.20 raises an API error there); the culprit here is `A2`, the `Max` given.
# DIVERGES: a foreign definition's clause list is its (empty) `impl_clauses` here; upstream reads the `impl` union of such a
# definition as a clause list (swipl 10.1.20 stops with a fatal error on `'$set_candidate_indexes'(write/1, 10)`).
"`'\$set_candidate_indexes'(:PI, +Max)` (pl-index.c): set at most `Max` candidate indexes of the predicate, realised on first use."
function pl_set_candidate_indexes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2 = PL__t0, PL__t0 + 1
    proc = get_procedure(gd, ld, A1, GP_RESOLVE | GP_NAMEARITY)     # get_procedure(A1, &proc, 0, GP_RESOLVE|GP_NAMEARITY)
    proc === nothing && return FFALSE
    def = proc.definition
    maxn = PL_get_integer_ex(ld, A2)
    maxn === nothing && return FFALSE
    if maxn < 0
        PL_domain_error(ld, "not_less_than_zero", A2)       # (A3 upstream: see the DIVERGES above)
        return FFALSE
    end
    return set_candidate_indexes!(def, def.impl_clauses, maxn, true) ? FTRUE : FFALSE
end

# PORT: pl-index.c init_dict_keys
# DIVERGES: upstream fills the static atom globals `i_keys[4]`, `i_tag_hash_info` and `i_tag_arg_info` once (`if ( !i_tag_arg_info )`); the
# atoms are terms of the term type here (`mk_sym(T, name)`, interned by name), so they are made on each call and returned, the keys
# `speedup, ln_buckets, list, arguments` in `keys` as `i_keys[0..3]`. Under a second thread: nothing is shared, each call builds its own
# values (upstream's one-time fill is a benign race on equal atoms). Under GC: the atoms' lifetime belongs to the term layer; upstream's
# atoms are never unregistered, here nothing is registered until PL_put_dict's `_atom_word!`.
"The atoms `\$candidate_indexes/3` builds its dicts with: `(keys, hash_info, arg_info)` (pl-index.c)."
function init_dict_keys(::Type{T}) where {T}
    keys = T[
        mk_sym(T, :speedup), mk_sym(T, :ln_buckets), mk_sym(T, :list), mk_sym(T, :arguments)
    ]
    return (keys=keys, hash_info=mk_sym(T, :hash_info), arg_info=mk_sym(T, :arg_info))
end

# PORT: pl-index.c put_args
"Make term reference `t` hold the list of the leading non-zero arguments in `args` (pl-index.c)."
function put_args(
    ld::PL_local_data{T}, t::term_t, args::NTuple{MAX_MULTI_INDEX, iarg_t}
)::Bool where {T}
    n = 0                                                   # for(ep=args; ep-args < MAX_MULTI_INDEX && *ep; ep++)
    while n < MAX_MULTI_INDEX && args[n + 1] != 0
        n += 1
    end
    PL_put_nil(ld, t)
    el = PL_new_term_ref(ld)
    el == 0 && return false
    while n > 0                                             # while( ep > args ) { ep--; ...
        (PL_put_integer(ld, el, Int(args[n])) && PL_cons_list(ld, t, el, t)) || return false
        n -= 1
    end
    PL_reset_term_refs(ld, el)

    return true
end

# PORT: pl-index.c put_hints
# DIVERGES: `hints->speedup` is a `Float32` here, widened by `Float64(..)` as the C `float` is to `double` in PL_put_float.
"Make term reference `t` hold `hash_info{speedup:S, ln_buckets:L, list:B, arguments:Args}` for `hints` (pl-index.c)."
function put_hints(ld::PL_local_data{T}, t::term_t, hints::hash_hints)::Bool where {T}
    ks = init_dict_keys(T)
    values = PL_new_term_refs(ld, 4)
    rc = (
        values != 0 &&
        PL_put_float(ld, values + 0, Float64(hints.speedup)) &&
        PL_put_integer(ld, values + 1, Int(hints.ln_buckets)) &&
        PL_put_bool(ld, values + 2, hints.list) &&
        put_args(ld, values + 3, hints.args) &&
        PL_put_dict(ld, t, ks.hash_info, 4, ks.keys, values)
    )
    if rc
        PL_reset_term_refs(ld, values)
    end

    return rc
end

# PORT: pl-index.c $candidate_indexes as pl_candidate_indexes3_va
# (PRED_IMPL("$candidate_indexes", 3, candidate_indexes, PL_FA_TRANSPARENT); pl-index.c:3608-3655 at the pin)
# UNREGISTERED: no `PL_extension` row (the boot-image pin step adds it); here, as `pl_set_candidate_indexes2_va`, because
# `PL_local_data` is defined after src/pl-index.jl.
# DIVERGES: upstream `malloc`s the `max` hints and `free`s them on every path (`PL_no_memory()` when `malloc` fails); here a Julia
# vector, no allocation failure. Under a second thread: the vector is local to the call, nothing is shared; the predicate takes no lock
# (no threads), as upstream's does not. Under GC: the vector's lifetime belongs to the GC; nothing is freed by hand.
# DIVERGES: a foreign definition's clause list is its (empty) `impl_clauses` here; upstream reads the `impl` union of such a
# definition as a clause list (as for `$set_candidate_indexes`).
"`'\$candidate_indexes'(:PI, -Indexes, +Max)` (pl-index.c): the list of at most `Max` `hash_info` dicts `candidate_indexes!` would pick, best first."
function pl_candidate_indexes3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    proc = get_procedure(gd, ld, A1, GP_RESOLVE | GP_NAMEARITY)     # get_procedure(A1, &proc, 0, GP_RESOLVE|GP_NAMEARITY)
    proc === nothing && return FFALSE
    maxn = PL_get_integer_ex(ld, A3)
    maxn === nothing && return FFALSE
    if maxn < 0
        PL_domain_error(ld, "not_less_than_zero", A3)
        return FFALSE
    end

    hints = [hash_hints() for _ in 1:maxn]                  # malloc(sizeof(*hints)*max)
    def = proc.definition
    ac = def.arity > MAXINDEXARG ? MAXINDEXARG : def.arity
    ctx = index_context{T}(
        gen_t(0), def, nothing, 0, _TOP_POSITION, false, GEN_INVALID, nothing
    )   # as in set_candidate_indexes!
    _, n = candidate_indexes!(ac, def.impl_clauses, hints, maxn, ctx)

    tail = PL_copy_term_ref(ld, A2)
    head = PL_new_term_ref(ld)
    tmp = PL_new_term_ref(ld)

    rc = true
    for i in 1:n
        if !put_hints(ld, tmp, hints[i]) ||
            !PL_unify_list(ld, tail, head, tail) ||
            !PL_unify(ld, head, tmp)
            rc = false
            break
        end
    end
    rc = rc && PL_unify_nil(ld, tail)

    return rc ? FTRUE : FFALSE
end

# PORT: pl-proc.c local_definitions as pl_local_definitions2_va
# (PRED_IMPL("$local_definitions", 2, local_definitions, PL_FA_TRANSPARENT), pl-proc.c:4232-4290 at the pin; O_ENGINES; THR-T14)
# DIVERGES: the block walk reads the atomic slots of `local_definitions` (src/pl-incl.jl); `PL_unify_term(pair, PL_FUNCTOR, FUNCTOR_minus2, ...)` is
# `_message_term` and `PL_unify`; a predicate that has no `local_` vector (every predicate until THR-T15) answers `[]`.
"`'\$local_definitions'(:Head, -List)`: `ThreadId-ClauseCount` for every thread that has a localised instance of the thread-local predicate `Head` with clauses (pl-proc.c)."
function pl_local_definitions2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)
    head = PL_new_term_ref(ld)

    ok, mi = PL_strip_module(gd, ld, A1, 0, head)
    ok || return FFALSE
    module_ = gd.modules[mi]
    fd = _cp_get_functor(ld, head)
    fd === nothing && return FFALSE
    proc = visibleProcedure(gd, fd[1], fd[2], module_)
    if proc === nothing
        proc = isCurrentProcedure(sym_key(fd[1]), fd[2], module_)
        proc === nothing && return FFALSE
    end
    def = proc.definition
    (def.flags & P_THREAD_LOCAL) == 0 && return FFALSE

    tit = PL_new_term_ref(ld)
    pair = PL_new_term_ref(ld)
    list = PL_copy_term_ref(ld, A2)

    ldefs = def.local_
    if ldefs !== nothing
        for b in 0:(MAX_BLOCKS - 1)
            d0 = @atomic :acquire ldefs.blocks[b + 1].v
            d0 === nothing && continue
            bs = 1 << b
            for tid in bs:(2 * bs - 1)
                d0[tid - bs + 1] === nothing && continue
                rc = true
                PL_LOCK(gd, L_THREAD)
                ldef = d0[tid - bs + 1]
                if ldef !== nothing
                    cc = Int(ldef.impl_clauses.number_of_clauses)
                    if cc != 0 && (rc = PL_unify_list(ld, list, pair, list))
                        info = gd.thread.infos[tid]::PL_thread_info{T}
                        rc =
                            PL_put_variable(ld, tit) && unify_thread_id(ld, tit, info) &&
                            PL_unify(ld, pair, _message_term(ld, :-, tit, _err_int(ld, cc)))
                    end
                end
                PL_UNLOCK(gd, L_THREAD)
                rc || return FFALSE
            end
        end
    end
    return PL_unify_nil(ld, list) ? FTRUE : FFALSE
end

# PORT: pl-proc.c cgc_params as pl_cgc_params6_va
# (PRED_IMPL("$cgc_params", 6, cgc_params, 0); pl-proc.c:2333-2343 at the pin 18168e62)
# DIVERGES: the three factors are `gd.clauses_cgc_space_factor` / `_stack_factor` / `_clause_factor` (upstream: `GD->clauses.cgc_*`,
# set by pl-setup.c:180-182). Nothing reads them yet: the clause GC runs when `pl_garbage_collect_clauses!` is called (no
# `considerClauseGC` trigger). As upstream the new values are stored one by one as they are read: a type error in A5 leaves A4's
# value stored. `PL_get_integer_ex` raises `representation_error(int)` beyond 32 bits, as upstream's `int *`.
"`'\$cgc_params'(-OldSpace, -OldStack, -OldClause, +NewSpace, +NewStack, +NewClause)` (pl-proc.c): query and set the clause GC parameters."
function pl_cgc_params6_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    PL_unify_integer(ld, PL__t0, gd.clauses_cgc_space_factor) || return FFALSE
    PL_unify_float(ld, PL__t0 + 1, gd.clauses_cgc_stack_factor) || return FFALSE
    PL_unify_float(ld, PL__t0 + 2, gd.clauses_cgc_clause_factor) || return FFALSE
    v = PL_get_integer_ex(ld, PL__t0 + 3)
    v === nothing && return FFALSE
    gd.clauses_cgc_space_factor = v
    f = PL_get_float_ex(ld, PL__t0 + 4)
    f === nothing && return FFALSE
    gd.clauses_cgc_stack_factor = f
    f = PL_get_float_ex(ld, PL__t0 + 5)
    f === nothing && return FFALSE
    gd.clauses_cgc_clause_factor = f
    return FTRUE
end

# PORT: pl-proc.c BeginPredDefs as PL_predicates_from_proc
# DIVERGES: the entries of the predicates the kernel has ported; `PRED_DEF` ors in `PL_FA_VARARGS`.
"pl-proc.c's registration table (`BeginPredDefs(proc)`): the ported entries."
const PL_predicates_from_proc = (
    PL_extension("retractall", 1, pl_retractall1_va, PL_FA_ISO | PL_FA_VARARGS),
    PL_extension(
        "\$set_predicate_attribute", 3, pl_set_predicate_attribute3_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(                                   # (pl-proc.c:4369, since PR1)
        "\$get_predicate_attribute", 3, pl_get_predicate_attribute3_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension(                                   # (pl-proc.c:4372, since MOD4)
        "meta_predicate", 1, pl_meta_predicate1_va, PL_FA_TRANSPARENT | PL_FA_VARARGS
    ),
    PL_extension("mode", 1, pl_mode1_va, PL_FA_TRANSPARENT | PL_FA_VARARGS),  # (pl-proc.c:4373)
    PL_extension("\$get_clause_attribute", 3, pl_get_clause_attribute3_va, PL_FA_VARARGS),
    PL_extension("\$cgc_params", 6, pl_cgc_params6_va, PL_FA_VARARGS),  # (pl-proc.c:4422)
    PL_extension(
        "retract", 1, pl_retract1_va,
        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension(
        "current_predicate", 1, pl_current_predicate1_va,
        PL_FA_TRANSPARENT | PL_FA_NONDETERMINISTIC | PL_FA_ISO | PL_FA_VARARGS
    ),
    PL_extension(                                   # (pl-proc.c:4232, O_ENGINES; since THR-T14)
        "\$local_definitions", 2, pl_local_definitions2_va,
        PL_FA_TRANSPARENT | PL_FA_VARARGS
    )
)
