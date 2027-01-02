# ORIGINAL: the precompile workload — PrecompileTools runs it while LogicKernel precompiles, so a fresh process starts with the hot paths compiled; swipl-devel is C and has no JIT to warm.
#
# MEASURED before it (2026-10-03, three fresh processes, a quiet machine): `using LogicKernel` took
# 0.02 s, then ~10 s (10.0–13.3) went to JIT these hot paths at their first call — in EVERY fresh
# process. The workload pays that once, at precompile time, for every later process: CI, the test
# runner, a fresh clone.
#
# SMALL AND REPRESENTATIVE (user, 2026-10-03): the hot paths on `DefaultTerm` only — nothing
# test-only, no other term implementation. Since T1 `DefaultTerm` has the payload the test files ask for, so they run on
# this code; its number types need no step of their own (src/default_term.jl splits a value's type inside each method, so
# compiling the method compiles every branch). A developer can switch it off for one checkout, so an edit
# to src/ does not pay it at every precompile: `tools/warm.sh workload off` (PrecompileTools'
# `precompile_workload` preference, in the gitignored LocalPreferences.toml). CI and fresh clones
# keep it.
using PrecompileTools: @compile_workload

"""
The hot paths on `DefaultTerm`, once each: terms, the standard order, unification, `=@=`, the term
hashes, numbers by kind, the clause database (assert, call through the index, retract), the local
stack, and a query through the VM's run loop — one very large function, so the workload is where a
fresh process stops paying for it (V4a). Nothing test-only, no other term implementation (user,
2026-10-03).
"""
function _precompile_workload()::Nothing
    T = DefaultTerm
    a, b, nil = mk_sym(T, :a), mk_sym(T, :b), mk_nil(T)
    one, half, s = mk_gnd(T, 1), mk_gnd(T, 1.5), mk_gnd(T, "s")
    x, y = mk_var(T, UInt64(1)), mk_var(T, UInt64(2))
    f, cons = mk_sym(T, :f), mk_sym(T, Symbol("[|]"))
    l = mk_expr(T, T[cons, one, mk_expr(T, T[cons, s, nil])])
    t1 = mk_expr(T, T[f, a, x, l, half])
    t2 = mk_expr(T, T[f, y, b, l, half])
    compareStandard(t1, t2)
    compareStandard(t1, t2, true)
    gd = setupProlog(T)                         # unbooted (LB4 b2-1): the workload neither boots nor fills the template registry
    ld = PL_local_data{T}(gd)
    u = PL_new_term_refs(ld, 2)                 # unification on the cells: `=`, then under the
    vm = PutVarMap()                            # `occurs_check` flag (unify_with_occurs_check/2)
    putSlotValue!(ld, u + 1, t1, vm)
    putSlotValue!(ld, u + 2, t2, vm)
    m = Mark(ld)
    PL_unify(ld, u, u + 1)
    Undo!(ld, m)
    ld.prolog_flag_occurs_check = OCCURS_CHECK_TRUE
    PL_unify(ld, u, u + 1)
    ld.prolog_flag_occurs_check = OCCURS_CHECK_FALSE
    Undo!(ld, m)
    PL_reset_term_refs(ld, u)
    is_variant_ptr(t1, t2)
    pl_variant_sha1(t1)
    pl_variant_hash(t1)
    pl_term_hash(mk_expr(T, T[f, a, one]))
    number_kind(one) === NUM_INTEGER && int64_value(one)
    number_kind(half) === NUM_FLOAT && float_value(half)
    user = MODULE_user(gd)
    proc = lookupProcedure(mk_sym(T, :p), 2, user)
    def = proc.definition
    setDynamicDefinition!(gd, def, true)
    for i in 1:20
        h = mk_expr(T, T[mk_sym(T, :p), mk_gnd(T, i), i % 2 == 0 ? a : nil])
        assertDefinition!(                      # a fact into a fresh predicate: never refused
            gd, ld, def, compileClause(gd, ld, h, nothing, proc, user)::Clause{T}, CL_END
        )::ClauseRef{T}
    end
    lookupBodyProcedure(gd, mk_expr(T, T[mk_sym(T, :p), x, a]), user)
    # a rule (V2): q(X, Y) :- p(X, a), p(Y, X) — a call, and a last call with its LCO block
    q = lookupProcedure(mk_sym(T, :q), 2, user)
    body = mk_expr(
        T,
        T[
            mk_sym(T, Symbol(",")), mk_expr(T, T[mk_sym(T, :p), x, a]),
            mk_expr(T, T[mk_sym(T, :p), y, x])
        ]
    )
    compileClause(gd, ld, mk_expr(T, T[mk_sym(T, :q), x, y]), body, q, user)
    goal = PL_new_term_ref(ld)                  # clause/2, retract/1: the head in a term reference
    putSlotValue!(ld, goal + 1, mk_expr(T, T[mk_sym(T, :p), mk_gnd(T, 7), x]))
    pl_clause!(gd, ld, def, goal, _ -> true)
    putSlotValue!(ld, goal + 1, mk_expr(T, T[mk_sym(T, :p), x, nil]))
    pl_retract!(gd, ld, def, goal, _ -> false)
    PL_reset_term_refs(ld, goal)
    # the local stack (V3): a frame, a choice point, a foreign frame with term references
    fr = pushFrame!(ld, ld.lTop)
    ld.lTop = argFrameP(ld.frames[fr].base, 2)
    newChoice(ld, CHP_CLAUSE, fr)
    fid = PL_open_foreign_frame(ld)
    r = PL_new_term_refs(ld, 2)
    PL_put_term(ld, r, r + 1)
    PL_close_foreign_frame(ld, fid)
    ld.BFR = 0
    lowerLTop!(ld, ld.frames[fr].base)
    # a query (V4a): p(7, X) through the run loop, every answer
    fid = PL_open_foreign_frame(ld)
    args = PL_new_term_refs(ld, 2)
    setSlotValue!(ld, args + 1, mk_gnd(T, 7))                   # term reference args + 0
    qid = PL_open_query(gd, ld, nothing, PL_Q_NORMAL | PL_Q_EXT_STATUS, proc, args)
    rc = PL_next_solution(gd, ld, qid)
    while rc == PL_S_TRUE
        rc = PL_next_solution(gd, ld, qid)
    end
    PL_close_query(ld, qid)
    PL_close_foreign_frame(ld, fid)
    return nothing
end

# ORIGINAL: what a start of the command `swipl` runs, so that a fresh process finds it compiled (measured 2026-12-28 before it:
# 56.8 s a start, 48.5 s of them compiling). `_start_swipl`'s own steps, `_swipl_engine` and `main`, on a program in a temporary
# directory: consult, read, write, queries, errors with their messages, the `-g` goal and the halt. No signal handler, no terminal,
# the exit seam off, and the three standard streams are buffers, so nothing reaches the process that compiles. Afterwards the
# process-wide state of the package is as before (`_WorkloadState`): the package image keeps what a module constant holds.
"""
    _precompile_start() -> Nothing

Start the kernel once as `bin/swipl -q -f none -F none -g start_workload -t halt FILE` does, with buffers for the standard streams
and the exit seam off; raise when the program did not run to its end. Nothing where the home directory is not built.
"""
function _precompile_start()::Nothing
    isfile(joinpath(_plhome(), "boot", "init.pl")) || return nothing
    program = """
    p(1). p(2). p(3).
    t(f(X, Y, "a string", 'A b', [1, 2.5, X | Y], a + b * -c, {d})).
    start_workload :-
        findall(X, p(X), L0), msort(L0, L), format("~w ~a ~d ~q ~p~n", [L, abc, 3, 'A', x]),
        read(T0), writeq(T0), nl, t(T), print(T), nl, write_canonical(T), nl, portray_clause(T),
        term_to_atom(T, A), atom_to_term(A, T2, _), T2 =@= T,
        atom_codes(C, "xyz"), atom_length(C, N), atom_concat(C, N, CN), upcase_atom(CN, _),
        number_codes(Num, "42"), Big is 2 ** 70 + Num, F is sqrt(Big) / 3, format("~a ~w ~2f~n", [C, Big, F]),
        string_concat("ab", "cd", S), sub_atom(abcd, 1, 2, _, _), atomic_list_concat(Parts, ',', 'a,b'),
        length(Parts, 2), member(b, Parts), !, maplist([E, E2]>>(E2 is E + 1), L, L2), sum_list(L2, _),
        forall(between(1, 100, I), I > 0), assertz(r(S)), r(_), retract(r(_)),
        nb_setval(k, v), nb_getval(k, v), sort(0, @>=, L, _), list_to_assoc([a-1], As), get_assoc(a, As, _),
        with_output_to(string(Out), writeq('$VAR'(1))), string_length(Out, _), atom_string(Atom, Out), atom(Atom),
        catch(no_such_predicate(Atom), Error, true), print_message(error, Error),
        catch(atom_length(_, _), Error2, true), print_message(error, Error2),
        % the SGML parser of packages/sgml: swipl's is compiled C, ours would be compiled by Julia at a process's first load_html/3
        % (S13DOCSLOW: 50 s of the 52 s of a first call, so of loading library(pldoc/doc_man) with its HTML quasi quotations)
        load_html(string("<p>a <b>b</b></p>"), Dom, []), Dom \\== [],
        write('workload done'), nl.
    """
    state = _WorkloadState()
    try
        mktempdir() do dir
            file = joinpath(dir, "workload.pl")
            write(file, program)
            argv = String[
                "swipl", "-q", "-f", "none", "-F", "none", "--no-packs", "-g",
                "start_workload",
                "-g", "atom_length(_, _)", "-t", "halt", file
            ]
            gd, ld = _swipl_engine(argv, joinpath(dirname(@__DIR__), "bin", "swipl"))
            gd.halt_exit = false
            output, errors = IOBuffer(), IOBuffer()
            set_standard_stream!(ld, SNO_USER_INPUT, IOBuffer("hello(World, World).\n"))
            set_standard_stream!(ld, SNO_USER_OUTPUT, output)
            set_standard_stream!(ld, SNO_USER_ERROR, errors)
            status = main(gd, ld, argv; os_signals=false)
            text = String(take!(output))
            occursin("workload done", text) || error(
                "precompile workload: the start ended with status $status before its end:\n",
                text, String(take!(errors))
            )
        end
        keep_boot_state!(DefaultTerm)                           # the booted database stays in the package image
    finally
        _restore!(state)
    end
    return nothing
end

# ORIGINAL: the process-wide bindings of tools/lint_globals.jl's allowlist that a start can write.
"The process-wide state of the package before the precompile workload's start (`_restore!` puts it back)."
struct _WorkloadState
    var_counter::UInt64
    close_hooks::Int
    ansi_locale_ready::Bool
    qq_next::Int
    sp_encoding::UInt32
    sgml_parsers::Vector{Int}                                   # the SGML parser's process-wide tables (packages/sgml)
    sgml_dtds::Vector{Int}
    sgml_first_item::Union{Nothing, catalogue_item}             # catalog.c's statics
    sgml_last_item::Union{Nothing, catalogue_item}
    sgml_catalog::Union{Nothing, catalog_file}
    sgml_catalog_done::Bool
end
_WorkloadState() = _WorkloadState(
    _KERNEL_VAR_COUNTER[], length(close_hooks), _ANSI_LOCALE_READY[], _QQ_NEXT[],
    _sp_encoding[], sort!(collect(Int, keys(_SGML_PARSERS))),
    sort!(collect(Int, keys(_SGML_DTDS))), _SGML_FIRST_ITEM[], _SGML_LAST_ITEM[],
    _SGML_CATALOG[], _SGML_CATALOG_DONE[]
)

"Put the process-wide state back to `state`, and forget the booted templates."
function _restore!(state::_WorkloadState)::Nothing
    reset_gd_templates!()
    _KERNEL_VAR_COUNTER[] = state.var_counter
    resize!(close_hooks, state.close_hooks)
    _ANSI_LOCALE_READY[] = state.ansi_locale_ready
    _QQ_NEXT[] = state.qq_next
    _sp_encoding[] = state.sp_encoding
    filter!(kv -> first(kv) in state.sgml_parsers, _SGML_PARSERS)   # a handle is an address of this process: not for the image
    filter!(kv -> first(kv) in state.sgml_dtds, _SGML_DTDS)
    _SGML_FIRST_ITEM[] = state.sgml_first_item
    _SGML_LAST_ITEM[] = state.sgml_last_item
    _SGML_CATALOG[] = state.sgml_catalog
    _SGML_CATALOG_DONE[] = state.sgml_catalog_done
    return nothing
end

@compile_workload begin
    _precompile_workload()
    try
        _precompile_start()
    catch err                                                   # a start that fails costs the time it would have saved, not the package
        err isa InterruptException && rethrow()
        @warn "LogicKernel: the precompile workload's start did not reach its end; a first start compiles more" exception =
            err
    end
    precompile(start_swipl, (Vector{String}, String))
    precompile(_exit_await_threads, ())                             # S13HALT2: Julia's exit calls it, no code of the kernel does
    precompile(_await_thread_tasks, (Vector{PL_global_data}, Float64))
    # S13START4 (`--trace-compile` of `bin/swipl -g halt`, 1 January 2027: four methods, 244 ms): what bin/swipl's `-e` line and
    # `start_swipl`'s `invokelatest` run, which the workload does not call, and Julia's own exit, compiled again once this package is loaded
    precompile(_start_swipl, (Vector{String}, String))
    precompile(getindex, (Vector{String}, UnitRange{Int}))
    precompile(lastindex, (Vector{String},))
    precompile(Base._atexit, (Int32,))
end
