# ORIGINAL: S13DIVPROC — the clause garbage collection and the reload of pl-proc.c (pin 18168e629eab, src/pl-proc.jl):
#   * `ddi_is_garbage` with the generations of the running transactions (`tr_starts`, pl-proc.c:2487-2524) and `GEN_TRMAX` (pl-incl.h:1283);
#     `cleanDefinition!` gives them on;
#   * the messages `cgc(start)` and `cgc(done(Removed, Bytes, Pending, Time))` of `trace_gc` (pl-proc.c:2704-2712, :2753-2763);
#   * `removeClausesPredicate!` at the final cleanup (pl-proc.c:1620-1630);
#   * `reconsultFinalizePredicate` clears the break-points of the clauses it erases (pl-proc.c:1938).
# Every goal of `_DP_PROGRAM` is true in swipl 10.1.20 (`swipl -g` on the same text). The rest is not visible from Prolog: its expected
# values are read from the C code.
# NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the clause GC and the reload: src/pl-proc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _DP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _DP_PROGRAM = raw"""
:- dynamic s13dp_ev/2, s13dp_msg/1, s13dp_c/1, s13dp_final/1.
:- multifile user:message_hook/3.
:- dynamic user:message_hook/3.
user:message_hook(cgc(M), K, _) :- assertz(s13dp_msg(K-M)).
s13dp_final(1). s13dp_final(2). s13dp_final(3).
s13dp_reload(Src) :- open_string(Src, In), load_files('s13dp_break.pl', [stream(In)]), close(In).
s13dp_cb(A, C, PC) :- ( clause(H, _, C) -> true ; H = gone ), assertz(s13dp_ev(A, H-PC)).

g_reload_break :-
    s13dp_reload("s13bq(1).\ns13bq(X) :- s13bz(X), s13bz(X).\ns13bq(3).\ns13bz(2).\n"),
    nth_clause(s13bq(_), 2, Ref), '$break_at'(Ref, 0, true), '$current_break'(Ref, 0),
    prolog_listen(break, s13dp_cb),
    s13dp_reload("s13bq(1).\ns13bq(3).\ns13bz(2).\n"),
    prolog_unlisten(break, s13dp_cb),
    findall(A-X, s13dp_ev(A, X), [retract-(gone-0)]),
    findall(X, s13bq(X), [1, 3]), \+ '$current_break'(Ref, _).
g_reload_break_same_text :-
    s13dp_reload("s13br(1).\ns13br(X) :- s13bz(X), s13bz(X).\ns13bz(2).\n"),
    retractall(s13dp_ev(_, _)),
    nth_clause(s13br(_), 2, Ref), '$break_at'(Ref, 0, true),
    prolog_listen(break, s13dp_cb),
    s13dp_reload("s13br(X) :- s13bz(X), s13bz(X).\ns13bz(2).\n"),
    prolog_unlisten(break, s13dp_cb),
    findall(A-X, s13dp_ev(A, X), [retract-(gone-0)]),
    findall(X, s13br(X), [2]), \+ '$current_break'(_, _).
g_messages :-
    retractall(s13dp_msg(_)), assertz(s13dp_c(1)), assertz(s13dp_c(2)), assertz(s13dp_c(3)),
    retract(s13dp_c(1)), retract(s13dp_c(2)), assertz(s13dp_c(4)),
    set_prolog_flag(trace_gc, true), garbage_collect_clauses,
    set_prolog_flag(trace_gc, false), garbage_collect_clauses,
    findall(M, s13dp_msg(M), [informational-start, informational-done(N, Bytes, Pending, Time)]),
    integer(N), N >= 2, integer(Bytes), Bytes > 0, integer(Pending), Pending >= 0,
    float(Time), Time >= 0.0.
g_no_messages :- retractall(s13dp_msg(_)), garbage_collect_clauses, \+ s13dp_msg(_).
s13dp_dirty :- assertz(s13dp_c(9)), retract(s13dp_c(9)).
"""

function _dp_new()
    gd = LK.PL_global_data{_DP}()
    ld = LK.PL_local_data{_DP}(gd)
    ld.GD = gd
    f = joinpath(mktempdir(), "s13divproc.pl")
    write(f, _DP_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    return gd, ld
end

_dp_proc(gd, name::Symbol, arity::Int) =
    LK.isCurrentProcedure(LK.sym_key(lk_sym(_DP, name)), arity, LK.MODULE_user(gd))

"Whether the goal `name` of the program is true (false also for an exception)."
function _dp_true(gd, ld, name::Symbol)::Bool
    proc = _dp_proc(gd, name, 0)
    proc === nothing && error("no predicate $name")
    fid = LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_ref(ld)
    rc = LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc
end

"The clauses `def` lists, erased ones included."
function _dp_clauses(def)::Vector{LK.Clause{_DP}}
    out = LK.Clause{_DP}[]
    c = def.impl_clauses.first_clause
    while c !== nothing
        push!(out, c.clause)
        c = c.next
    end
    return out
end

const _DP_GOALS = [Symbol(m.captures[1]) for m in eachmatch(r"^(g_\w+) :-"m, _DP_PROGRAM)]

@testset "programs: the break-points of a reload, the messages of trace_gc" begin
    @test length(_DP_GOALS) == 4
    gd, ld = _dp_new()
    for g in _DP_GOALS
        @test (g, _dp_true(gd, ld, g)) == (g, true)
        # the delay of the events is closed and the lock is free again
        @test (g, ld.event_delay_nesting, ld.event_buffered) == (g, 0, nothing)
        @test (g, gd.mutexes[LK.L_GENERATION + 1].lock_count) == (g, 0)
        @test (g, @atomic gd.clauses_cgc_active) == (g, false)
    end
end

@testset "trace_gc inside print_message: the collection runs and prints nothing (pl-proc.c:2701)" begin
    gd, ld = _dp_new()
    messages() = _dp_proc(gd, :s13dp_msg, 1).definition.impl_clauses.number_of_clauses
    LK.setPrologFlagMask!(ld, LK.PLFLAG_TRACE_GC)
    # each collection needs an erased clause: the one before leaves no dirty predicate since 10.1.21 (161f7223c), and then nothing runs
    @test _dp_true(gd, ld, :s13dp_dirty)
    n = gd.clauses_cgc_count
    ld.in_print_message = 1
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test (gd.clauses_cgc_count, messages()) == (n + 1, 0)
    ld.in_print_message = 0
    @test _dp_true(gd, ld, :s13dp_dirty)
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test (gd.clauses_cgc_count, messages()) == (n + 2, 2)      # cgc(start) and cgc(done(...))
    @test !(@atomic gd.clauses_cgc_active)
end

@testset "GEN_TRMAX: the last generation of a transaction (pl-incl.h:1283)" begin
    base = LK.GEN_TRANSACTION_BASE + 3 * LK.GEN_TRANSACTION_SIZE
    @test LK.GEN_TRMAX(base) == base + LK.GEN_TRANSACTION_SIZE - 1
    @test LK.GEN_TRMAX(base + 17) == base + LK.GEN_TRANSACTION_SIZE - 1
    @test LK.GEN_TRMAX(LK.GEN_TRMAX(base)) == LK.GEN_TRMAX(base)
end

@testset "ddi_is_garbage: a clause a transaction erased (pl-proc.c:2487-2524)" begin
    gd, _ = _dp_new()
    def = _dp_proc(gd, :s13dp_final, 1).definition
    cl = _dp_clauses(def)[1]
    ddi = LK.ddi_new(def)
    LK.ddi_reset!(ddi)
    start = LK.gen_t(100)
    base = LK.GEN_TRANSACTION_BASE + 2 * LK.GEN_TRANSACTION_SIZE
    other = LK.GEN_TRANSACTION_BASE + 5 * LK.GEN_TRANSACTION_SIZE
    garbage(tr) = LK.ddi_is_garbage(ddi, start, tr, cl)
    none = LK.gen_t[]

    # erased globally: at `start` or before it, whatever runs (pl-proc.c:3570, 161f7223c; 10.1.20 kept one erased at `start`)
    cl.generation_created = 5
    for erased in (99, 100)
        cl.generation_erased = erased
        @test garbage(nothing) && garbage(none) && garbage([base + 1])
    end
    cl.generation_erased = 101
    @test !garbage(nothing) && !garbage(none) && !garbage([base + 1])

    # erased by a transaction: not while no transaction is named; not when a running one is at or before it in its own space
    cl.generation_created = base + 2
    cl.generation_erased = base + 7
    @test !garbage(nothing) && !garbage(none)
    @test !garbage([base + 7]) && !garbage([base + 1])
    @test garbage([base + 8])                               # the transaction is past it
    @test garbage([other + 1])                              # another transaction's space
    @test !garbage([other + 1, base + 7]) && !garbage([base + 7, other + 1])
    # the last generation of the space is outside it, as upstream (`<`)
    cl.generation_erased = LK.GEN_TRMAX(base)
    @test garbage([base + 1])
    cl.generation_erased = LK.GEN_TRMAX(base) - 1
    @test !garbage([base + 1])

    # an access generation that sees it still keeps it
    cl.generation_erased = base + 7
    LK.ddi_add_access_gen!(ddi, base + 3)
    @test !garbage([base + 8])
    LK.ddi_reset!(ddi)
    LK.ddi_add_access_gen!(ddi, base + 8)
    @test garbage([base + 8])
    # the form without the transactions is the one with none
    @test LK.ddi_is_garbage(ddi, start, cl) === garbage(nothing) === false
end

@testset "cleanDefinition!: the transactions' generations reach ddi_is_garbage" begin
    gd, ld = _dp_new()
    def = _dp_proc(gd, :s13dp_final, 1).definition
    base = LK.GEN_TRANSACTION_BASE + 2 * LK.GEN_TRANSACTION_SIZE
    @test length(_dp_clauses(def)) == 3
    cl = _dp_clauses(def)[2]
    @test LK.retract_clause!(gd, ld, cl, LK.gen_t(0))
    cl.generation_created = base + 2                        # as if a transaction had made and erased it
    cl.generation_erased = base + 7
    ddi = LK.ddi_new(def)
    LK.ddi_reset!(ddi)
    start = LK.global_generation(gd)
    ok = Ref(true)
    @test LK.cleanDefinition!(gd, ld, def, ddi, start, LK.gen_t[base + 5], ok) == 0
    @test length(_dp_clauses(def)) == 3
    @test LK.cleanDefinition!(gd, ld, def, ddi, start, LK.gen_t[], ok) == 0
    @test length(_dp_clauses(def)) == 3
    @test LK.cleanDefinition!(gd, ld, def, ddi, start, LK.gen_t[base + 8], ok) == 1
    @test length(_dp_clauses(def)) == 2 && ok[]
end

@testset "removeClausesPredicate!: the final cleanup releases every clause and empties the list" begin
    gd, ld = _dp_new()
    def = _dp_proc(gd, :s13dp_final, 1).definition
    cls = _dp_clauses(def)
    @test length(cls) == 3
    sf = cls[1].source_no
    @test sf > 0 && all(c -> c.source_no == sf, cls)
    cls[2].flags |= LK.DBREF_CLAUSE                         # a clause a reference names: its symbol releases it
    generation = LK.global_generation(gd)
    gd.halt_cleaning = LK.CLN_DATA
    try
        @test LK.removeClausesPredicate!(gd, ld, def, 0, false) == 0
    finally
        gd.halt_cleaning = LK.CLN_NORMAL
    end
    @test def.impl_clauses.first_clause === nothing &&
        def.impl_clauses.last_clause === nothing
    @test all(c -> (c.flags & LK.CL_ERASED) != 0, cls)
    @test [(c.flags & LK.DBREF_ERASED_CLAUSE) != 0 for c in cls] == [false, true, false]
    @test LK.global_generation(gd) == generation            # no new generation, unlike the normal form
    # a thread-local predicate is left alone, before the stage is looked at
    def2 = _dp_proc(gd, :s13dp_c, 1).definition
    @test LK.removeClausesPredicate!(gd, ld, def2, 0, false) == 0
end

@testset "a destroyed temporary module gives its procedures back (pl-modul.c destroyTemporaryModule, 11.1.0 77c3148da)" begin
    gd, ld = _dp_new()
    @atomic gd.modules.gc_sync.gc_level = LK.GC_CODE_MODULE
    user = LK.MODULE_user(gd)
    # a new temporary module, as set_module/1 makes it
    function temporary(name)
        LK.PL_LOCK(gd, LK.L_MODULE)
        m = try
            LK._lookupTemporaryModule!(
                gd.modules, gd.code_data, name, gd.options.traditional, gd.atoms,
                gd.atom_symbols
            )
        finally
            LK.PL_UNLOCK(gd, LK.L_MODULE)
        end
        m.class = lk_sym(_DP, :temporary)
        return m
    end
    n = LK._statistics_modules(gd)
    name = lk_sym(_DP, :s13dp_tmp)
    m = temporary(name)
    @test LK._statistics_modules(gd) == n + 1
    own = LK.lookupProcedure(lk_sym(_DP, :own), 1, m)
    @test (@atomic m.definitions) == 1

    # a second reference keeps the module until it goes
    @test LK.acquireModule(gd, name) === m && (@atomic m.gc_references) == 1
    LK.acquireModulePtr(gd, m)
    @test (@atomic m.gc_references) == 2
    @test LK.destroyTemporaryModule(gd, ld, m)
    @test (@atomic m.gc_references) == 2 && !isempty(m.procedures)     # abolished; procedure GC takes the procedure
    @test (@atomic own.flags) & (LK.PROC_PINNED | LK.PROC_VOLATILE) == LK.PROC_VOLATILE
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test isempty(m.procedures) && (@atomic m.definitions) == 0
    @test LK.findModule(gd.modules, name) === m && LK._statistics_modules(gd) == n + 1
    LK.releaseModule(gd, ld, m)
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test LK.findModule(gd.modules, name) === m && (@atomic m.gc_references) == 1
    LK.releaseModule(gd, ld, m)
    @test (@atomic m.gc_references) == 0 && LK._statistics_modules(gd) == n + 1
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test LK.findModule(gd.modules, name) === nothing && LK._statistics_modules(gd) == n
    @test LK.acquireModule(gd, name) === nothing
    @test isempty(m.public_) && isempty(m.operators) && isempty(@atomic m.supers)

    # a definition another module imported stays, and with it its procedure and its module
    name2 = lk_sym(_DP, :s13dp_tmp2)
    m2 = temporary(name2)
    shared = LK.lookupProcedure(lk_sym(_DP, :shared), 1, m2).definition
    @test LK.importDefinitionModule(gd, ld, user, shared, 0)
    @test shared.shared == 2
    @test LK.destroyTemporaryModule(gd, ld, m2)
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test LK.findModule(gd.modules, name2) === m2 && (@atomic m2.definitions) == 1
    @test shared.shared == 2 && shared.module_ == m2.index
    @test _dp_proc(gd, :shared, 1).definition === shared
    @test gd.mutexes[LK.L_MODULE + 1].lock_count == 0
end

@testset "a permanent module is not counted or released (pl-modul.c isPermanentModule)" begin
    gd, ld = _dp_new()
    m = LK.lookupModule(gd, lk_sym(_DP, :s13dp_user_class))
    @test LK.acquireModule(gd, lk_sym(_DP, :s13dp_user_class)) === m &&
        (@atomic m.gc_references) == 0
    LK.acquireModulePtr(gd, m)
    LK.releaseModule(gd, ld, m)
    @test (@atomic m.gc_references) == 0 && (@atomic m.gc_flags) & LK.MG_DESTROY == 0
end
