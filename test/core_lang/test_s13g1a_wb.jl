# ORIGINAL: S13G1A — `pl_garbage_collect_atoms` (pl-atom.c:1418-1477 at the pin 18168e629eab, src/pl-fli.jl) on every term type:
#   * an atom nothing holds goes, and the same atom held by one holder stays: the stacks, a findall bag, the thread's queue, a queue of the
#     table, a trie, a record, an engine at rest, the atom being unregistered; every case also drops an atom, so none passes when nothing runs;
#   * the hook, the flags `gc_active`, the counters and the statistics keys, the messages of `trace_gc`;
#   * the known difference: a blob that is no text stays (step B1). A second local data of one record is marked (S13GCLIFT3);
#   * programs that collect and go on using their atoms, in the check mode (`atoms.check_freed`). Every goal of `_G1_PROGRAM` is true in swipl
#     (10.1.20, `swipl -g` on the same text).
# The rest is not visible from Prolog, so the expected values are read from the C code.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — pl_garbage_collect_atoms and its holders: src/pl-fli.jl, src/pl-atom.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _G1T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _g1_new()
    gd = LK.PL_global_data{_G1T}()
    ld = LK.PL_local_data{_G1T}(gd)
    ld.GD = gd
    return gd, ld
end

_g1_sym(name::String) = lk_sym(_G1T, Symbol(name))
_g1_rec(ld, w) = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))

"The word of a new atom named `name` that has no reference; its symbol is recorded."
function _g1_atom(ld, name::String)::UInt64
    w = LK._atom_word!(ld, _g1_sym(name))
    @test LK.indexAtom(w) >= ld.atoms.builtin
    @test LK.ATOM_REF_COUNT(@atomic _g1_rec(ld, w).references) == 0
    return w
end

"Whether the atom of the word `w` is still the one named `name`."
function _g1_alive(ld, w::UInt64, name::String)::Bool
    a = _g1_rec(ld, w)
    LK.ATOM_IS_VALID(@atomic a.references) || return false
    return String(a.name[1:(a.length)]) == name             # without the padding of lookupBlob
end

"The engine unregisters no atom: the word it looked up last is not protected any more (`markAtomsOnStacks` marks it)."
_g1_unprotect!(ld) = (@atomic ld.atoms_unregistering = 0; nothing)

"The words of the atoms above the built-ins that are valid and whose type has a `release` (`has`) or none."
function _g1_words(atoms, has::Bool)::Vector{UInt64}
    out = UInt64[]
    for i in (atoms.builtin):((@atomic atoms.highest) - 1)
        a = LK.fetchAtomArray(atoms, i)
        LK.ATOM_IS_VALID(@atomic a.references) || continue
        (a.type.release !== nothing) === has && push!(out, a.atom)
    end
    return out
end

"A term reference to the atom `name`; the engine is not left unregistering it."
function _g1_ref(ld, name::String)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, _g1_sym(name))
    @atomic ld.atoms_unregistering = 0
    return t
end

"Make `t` name another atom: the holder under test is the only one left."
function _g1_forget!(ld, t)
    LK.PL_put_atom(ld, t, _g1_sym("[]"))
    @atomic ld.atoms_unregistering = 0
    return nothing
end

"One collection: it answers true and leaves both flags false."
function _g1_collect!(gd, ld)
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test !(@atomic gd.atoms.gc_active) && !ld.atoms_gc_active
    return nothing
end

@testset "an atom nothing holds goes, its symbol with it; the counters" begin
    gd, ld = _g1_new()
    atoms = gd.atoms
    @test (atoms.gc, atoms.collected, atoms.gc_time) == (0, 0, 0.0)
    w = _g1_atom(ld, "s13g1a_dropped")
    held = _g1_atom(ld, "s13g1a_referenced")
    LK.register_atom(atoms, _g1_rec(ld, held))
    i = LK.indexAtom(w)
    @test LK.atomSymbol(gd.atom_symbols, i) !== nothing
    n = @atomic atoms.statistics_atoms
    g = @atomic atoms.freed_generation
    _g1_collect!(gd, ld)
    @test !_g1_alive(ld, w, "s13g1a_dropped")
    @test LK.atomSymbol(gd.atom_symbols, i) === nothing
    @test _g1_alive(ld, held, "s13g1a_referenced")
    @test atoms.gc == 1 && atoms.collected >= 1 && atoms.gc_time >= 0.0
    @test (@atomic atoms.statistics_atoms) == n - atoms.collected
    @test (@atomic atoms.freed_generation) == g + 1
    # a second one has nothing to free
    c = atoms.collected
    _g1_collect!(gd, ld)
    @test atoms.gc == 2 && atoms.collected == c
    # the name gives an atom again
    @test _g1_alive(ld, _g1_atom(ld, "s13g1a_dropped"), "s13g1a_dropped")
end

"With `hold!(gd, ld, name, w)` holding the atom `name` a collection keeps it, and frees another one."
function _g1_holds(hold!, name::String)
    gd, ld = _g1_new()
    w = _g1_atom(ld, name)
    loose = _g1_atom(ld, name * "_loose")
    _g1_unprotect!(ld)
    keep = hold!(gd, ld, name, w)
    GC.@preserve keep _g1_collect!(gd, ld)
    @test _g1_alive(ld, w, name)
    @test !_g1_alive(ld, loose, name * "_loose")
    return gd, ld, w, keep
end

"The record of the atom `name` with the flags `flags`; no term reference names the atom after."
function _g1_record(ld, name::String, flags)
    t = _g1_ref(ld, name)
    r = LK.compileTermToHeap(ld, t, flags)
    _g1_forget!(ld, t)
    return r
end

@testset "one holder keeps an atom: $(what)" for (what, hold!) in (
    ("local stack", (gd, ld, name, w) -> _g1_ref(ld, name)),
    ("global stack", (gd, ld, name, w) -> begin
        p = LK.allocGlobalCells!(ld, 1)
        ld.gstack[p] = w
        p
    end),
    (
        "the atom being unregistered",
        (gd, ld, name, w) -> (@atomic ld.atoms_unregistering = w)
    ),
    ("findall bag",
        (gd, ld, name, w) -> begin
            r = _g1_record(ld, name, LK.R_NOLOCK)
            push!(ld.bags, LK.findall_bag{_G1T}(LK.FINDALL_MAGIC, false, 0, 1, 0, [r]))
            r
        end),
    ("the thread's own queue",
        (gd, ld, name, w) -> begin
            q = LK.message_queue{_G1T}()
            LK.init_message_queue!(q, 0)
            t = _g1_ref(ld, name)
            m = LK.create_thread_message(ld, t)
            @test LK.queue_message!(ld, q, m, nothing, nothing) == 1
            _g1_forget!(ld, t)
            ld.thread_messages = q
            q
        end),
    ("a queue of the table",
        (gd, ld, name, w) -> begin
            q = LK.unlocked_message_queue_create(ld, LK.PL_new_term_ref(ld), 0)
            t = _g1_ref(ld, name)
            m = LK.create_thread_message(ld, t)
            @test LK.queue_message!(ld, q, m, nothing, nothing) == 1
            _g1_forget!(ld, t)
            q
        end),
    ("a record with references", (gd, ld, name, w) -> _g1_record(ld, name, UInt32(0)))
)
    _g1_holds(hold!, "s13g1a_held")
end

@testset "the keys of a trie, in its chunks and outside them, stay" begin
    gd, ld = _g1_new()
    tr = LK.trie_create(_G1T)
    names = ["s13g1a_key_$(i)" for i in 1:12]
    words = [_g1_atom(ld, s) for s in names]
    for w in words
        LK.insert_child(tr, 1, w, ld)
    end
    @test gd.trie_chunks.chunks !== nothing                         # some keys are in a chunk
    loose = _g1_atom(ld, "s13g1a_no_key")
    _g1_unprotect!(ld)
    _g1_collect!(gd, ld)
    @test all(_g1_alive(ld, w, s) for (w, s) in zip(words, names))
    @test !_g1_alive(ld, loose, "s13g1a_no_key")
end

@testset "the chunks of a trie that was cleared during a collection are freed after it" begin
    gd, ld = _g1_new()
    tr = LK.trie_create(_G1T)
    for i in 1:12
        LK.insert_child(tr, 1, _g1_atom(ld, "s13g1a_zombie_$(i)"), ld)
    end
    l = gd.trie_chunks
    @atomic gd.atoms.gc_active = true
    LK.trie_clear_nodes(gd, tr)
    @atomic gd.atoms.gc_active = false
    @test l.zombies !== nothing && l.chunks !== nothing
    _g1_collect!(gd, ld)
    @test l.zombies === nothing && l.chunks === nothing
end

@testset "a blob that is no text and whose type has no release is freed as a text atom is (pl-atom.c:1231-1243)" begin
    gd, ld = _g1_new()
    b = LK.PL_new_blob(
        ld, UInt8[7, 8, 9], 3, LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "s13g1a_blob")
    )
    w = LK.blob_handle(b)
    LK.PL_unregister_atom(gd.atoms, w, ld)
    @atomic ld.atoms_unregistering = 0
    @test LK.ATOM_REF_COUNT(@atomic _g1_rec(ld, w).references) == 0
    loose = _g1_atom(ld, "s13g1a_beside_blob")
    @test LK._agc_may_free(gd.atoms, w) && LK._agc_may_free(gd.atoms, loose)
    _g1_unprotect!(ld)
    _g1_collect!(gd, ld)
    a = _g1_rec(ld, w)
    @test !(LK.ATOM_IS_VALID(@atomic a.references) && a.type.name == "s13g1a_blob")
    @test !_g1_alive(ld, loose, "s13g1a_beside_blob")
end

const _G1_ASKED = UInt64[]
_g1_keep(w::UInt64)::Cint = (push!(_G1_ASKED, w); Cint(0))
_g1_free(w::UInt64)::Cint = (push!(_G1_ASKED, w); Cint(1))
_g1_throw(::UInt64)::Cint = error("s13g1a: the hook fails")

@testset "PL_agc_hook: 0 keeps the atom, another answer frees it; a hook that throws" begin
    gd, ld = _g1_new()
    atoms = gd.atoms
    keep = @cfunction(_g1_keep, Cint, (UInt64,))
    free = @cfunction(_g1_free, Cint, (UInt64,))
    w = _g1_atom(ld, "s13g1a_hooked")
    _g1_unprotect!(ld)
    # The hook is asked about the atoms whose type has no `release` only (pl-atom.c:1231-1243, `else if`): a blob nothing refers to, as the
    # clause references the boot leaves, goes by its own `release` whatever the hook answers.
    plain, released = _g1_words(atoms, false), _g1_words(atoms, true)
    @test LK.PL_agc_hook(atoms, keep) == C_NULL
    empty!(_G1_ASKED)
    _g1_collect!(gd, ld)
    @test w in _G1_ASKED && _g1_alive(ld, w, "s13g1a_hooked")
    @test _G1_ASKED ⊆ plain && allunique(_G1_ASKED)
    @test _g1_words(atoms, false) == plain                          # everything the hook was asked about was kept
    left = _g1_words(atoms, true)
    @test atoms.gc == 1 && atoms.collected == length(released) - length(left)
    c = atoms.collected
    @test LK.PL_agc_hook(atoms, free) == keep
    empty!(_G1_ASKED)
    _g1_collect!(gd, ld)
    @test w in _G1_ASKED && !_g1_alive(ld, w, "s13g1a_hooked")
    @test _g1_words(atoms, false) == setdiff(plain, _G1_ASKED)
    @test atoms.collected - c ==
        length(_G1_ASKED) + length(left) - length(_g1_words(atoms, true))
    @test LK.PL_agc_hook(atoms, C_NULL) == free

    # a hook that throws keeps its atom: the collection is made, no flag stays set and no lock held
    gd, ld = _g1_new()
    w = _g1_atom(ld, "s13g1a_hook_throws")
    _g1_unprotect!(ld)
    plain, released = _g1_words(gd.atoms, false), _g1_words(gd.atoms, true)
    LK.PL_agc_hook(gd.atoms, @cfunction(_g1_throw, Cint, (UInt64,)))
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test _g1_alive(ld, w, "s13g1a_hook_throws")
    @test !(@atomic gd.atoms.gc_active) && !ld.atoms_gc_active
    @test _g1_words(gd.atoms, false) == plain
    @test gd.atoms.gc == 1 &&
        gd.atoms.collected == length(released) - length(_g1_words(gd.atoms, true))
    @test lk_lock_free(gd, LK.L_REHASH_ATOMS)
end

@testset "a call that does nothing: one runs already, the system is cleaning up; no foreign frame while one runs" begin
    gd, ld = _g1_new()
    w = _g1_atom(ld, "s13g1a_waits")
    @atomic gd.atoms.gc_active = true
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test (@atomic gd.atoms.gc_active) && gd.atoms.gc == 0                    # the flag is the other call's
    @atomic gd.atoms.gc_active = false
    old = gd.halt_cleaning
    gd.halt_cleaning = LK.CLN_NORMAL + 1
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    @test gd.atoms.gc == 0 && _g1_alive(ld, w, "s13g1a_waits")
    gd.halt_cleaning = old

    ld.atoms_gc_active = true
    @test LK.PL_open_foreign_frame(ld) == 0                         # pl-wam.c PL_open_foreign_frame
    ld.atoms_gc_active = false
    fid = LK.PL_open_foreign_frame(ld)
    @test fid != 0
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "a second local data of the main thread's record is marked, named by the record or not (S13GCLIFT3)" begin
    # upstream has one local data per thread. The host made this one with the constructor, not with `PL_create_engine`: it shares the record
    # of `ld`, which does not name it; `gd.thread.host_engines` does.
    gd, ld = _g1_new()
    second = LK.PL_local_data{_G1T}(gd)
    second.GD = gd
    info = ld.thread_info
    @test second.thread_info === info && info.thread_data === nothing
    w = _g1_atom(ld, "s13g1a_second")
    _g1_unprotect!(ld)                                              # the cell of `second` is the only holder
    p = LK.allocGlobalCells!(second, 1)
    second.gstack[p] = w
    _g1_collect!(gd, ld)
    @test _g1_alive(ld, w, "s13g1a_second")
    info.thread_data = second                                       # named by the record as well
    _g1_collect!(gd, ld)
    @test _g1_alive(ld, w, "s13g1a_second")
    info.thread_data = nothing
    second.gstack[p] = LK.word(0)                                   # nothing holds it: it goes
    _g1_collect!(gd, ld)
    @test !_g1_alive(ld, w, "s13g1a_second")
end

@testset "the default margin is swipl's 10000; with the margin 0 no collection is wanted" begin
    gd, _ = _g1_new()
    @test gd.atoms.margin == 10000                                  # do_init_atoms (pl-atom.c)
    gd.atoms.margin = 0
    @atomic gd.atoms.unregistered = 1_000_000
    @test !LK.AGC_wanted(gd.atoms) && !LK.considerAGC(gd.atoms)
end

# ── programs: each goal collects and then uses what it holds ────────────────────────────────────────────────────────────────────────

const _G1_PROGRAM = raw"""
:- dynamic s13g1a_fact/1, s13g1a_message/1, s13g1a_shared/1.
:- multifile user:message_hook/3.
:- dynamic user:message_hook/3.
user:message_hook(agc(M), informational, _) :- assertz(s13g1a_message(M)).

mem(X, [X|_]).
mem(X, [_|T]) :- mem(X, T).

mk(N, A) :- atom_concat(s13g1a_tmp_, N, A).
same(N, A) :- atom_concat(s13g1a_tmp_, N, B), A == B.
% since 11.1.0 (67b81104a) an atom that only its thread knows is not the collector's: a clause makes it shared, clause GC lets it go
mk_shared(N) :- mk(N, A), assertz(s13g1a_shared(A)), retract(s13g1a_shared(A)).

% how many atoms this goal's collection gains depends on no other collection running first: with a margin of 500 one starts by
% itself among the 500 atoms, and swipl 11.1.0 then gains 0 here too (in some runs). So the goal sets a margin of its own.
g_dropped :-
    current_prolog_flag(agc_margin, M0), set_prolog_flag(agc_margin, 1000000),
    forall(between(1, 500, N), mk_shared(N)), garbage_collect_clauses,
    statistics(agc_gained, G0), statistics(agc, C0),
    garbage_collect_atoms,
    statistics(agc_gained, G1), statistics(agc, C1),
    G1-G0 >= 400, C1 > C0,
    statistics(agc_time, T), float(T), T >= 0.0,
    statistics(atom_garbage_collection, [C2|_]), C2 == C1,
    set_prolog_flag(agc_margin, M0).
g_stack :- mk(a1, A), garbage_collect_atoms, same(a1, A).
g_term :- mk(a2, A), X = f(A, [A, g(A)]), garbage_collect_atoms, X = f(B, [B, g(B)]), same(a2, B).
g_name :- mk(a3, A), functor(X, A, 3), garbage_collect_atoms, functor(X, B, 3), same(a3, B).
g_meta :- mk(a4, A), G = ( garbage_collect_atoms, same(a4, A) ), call(G).
g_findall :-
    findall(A, ( mem(N, [b1, b2]), mk(N, A), garbage_collect_atoms ), [X, Y]),
    garbage_collect_atoms, same(b1, X), same(b2, Y).
g_fact :-
    mk(c1, A), assertz(s13g1a_fact(A)), assertz(( s13g1a_fact(X) :- X = h(A) )), fail.
g_fact :-
    garbage_collect_atoms, findall(X, s13g1a_fact(X), [A, h(B)]), same(c1, A), same(c1, B).
g_record :- mk(d1, A), recordz(s13g1a_key, r(A)), fail.
g_record :- garbage_collect_atoms, recorded(s13g1a_key, r(A), R), same(d1, A), erase(R).
g_record_key :- mk(d2, K), recordz(K, one), fail.
g_record_key :- garbage_collect_atoms, mk(d2, K), recorded(K, X), X == one.
g_global :- mk(e1, A), nb_setval(s13g1a_var, v(A)), fail.
g_global :- garbage_collect_atoms, nb_getval(s13g1a_var, v(A)), same(e1, A).
g_global_key :- mk(e2, K), nb_setval(K, 42), fail.
g_global_key :- garbage_collect_atoms, mk(e2, K), nb_getval(K, V), V == 42.
g_flag :- mk(f1, K), flag(K, _, 7), fail.
g_flag :- garbage_collect_atoms, mk(f1, K), flag(K, V, V), V == 7.
g_op :- mk(f2, Op), op(700, xfx, Op), fail.
g_op :- garbage_collect_atoms, mk(f2, Op), current_op(P, xfx, Op), P == 700.
g_ball :- catch(( mk(h1, A), throw(ball(A)) ), ball(B), ( garbage_collect_atoms, same(h1, B) )).
g_cleanup :-
    mk(h2, A),
    setup_call_cleanup(true, garbage_collect_atoms, ( same(h2, A), nb_setval(s13g1a_done, yes) )),
    nb_getval(s13g1a_done, D), D == yes.
g_choice :-
    mk(i1, A), ( mem(X, [1, 2]), garbage_collect_atoms, X == 2 ), same(i1, A).
g_destructive :- mk(j1, A), T = t(x), setarg(1, T, A), garbage_collect_atoms, arg(1, T, B), same(j1, B).
g_attribute :- mk(k1, A), put_attr(X, s13g1a, A), garbage_collect_atoms, get_attr(X, s13g1a, B), same(k1, B).
g_read :- term_to_atom(T, 's13g1a_read(s13g1a_word, X, X)'), garbage_collect_atoms,
    T = s13g1a_read(W, _, _), atom_length(W, 11).
g_new_after :-
    mk(l1, A), garbage_collect_atoms, forall(between(1000, 1500, N), mk(N, _)), same(l1, A).
g_messages :-
    retractall(s13g1a_message(_)),
    forall(between(2001, 2500, N), mk_shared(N)), garbage_collect_clauses,
    set_prolog_flag(trace_gc, true), garbage_collect_atoms,
    set_prolog_flag(trace_gc, false), garbage_collect_atoms,
    findall(M, s13g1a_message(M), [start, done(C, R, T)]),
    integer(C), C > 0, integer(R), R > 0, float(T).
"""

"A database with `_G1_PROGRAM` loaded, the check mode on or off."
function _g1_program(check::Bool)
    gd, ld = _g1_new()
    gd.atoms.check_freed = check
    f = joinpath(mktempdir(), "s13g1a.pl")
    write(f, _G1_PROGRAM)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    return gd, ld
end

"Whether the goal `name` of the program is true (false also for an exception)."
function _g1_true(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(
        LK.sym_key(LK.mk_sym(_G1T, Symbol(name))), 0, LK.MODULE_user(gd)
    )
    proc === nothing && error("no predicate $name")
    fid = LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_ref(ld)
    rc = LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc
end

const _G1_GOALS = [m.captures[1] for m in eachmatch(r"^(g_\w+) :-"m, _G1_PROGRAM)] |> unique

@testset "programs use their atoms after a collection, check mode $(check)" for check in
                                                                                (
    true, false
)
    @test length(_G1_GOALS) == 21
    gd, ld = _g1_program(check)
    for g in _G1_GOALS
        n = gd.atoms.gc
        @test (g, _g1_true(gd, ld, String(g))) == (g, true)
        @test (g, gd.atoms.gc > n) == (g, true)                     # it did collect
    end
end

@testset "an engine at rest is marked, and one attached to a thread that runs" begin
    gd, ld = _g1_program(false)
    w = _g1_atom(ld, "s13g1a_of_engine")
    LK.TLD_set_LD(nothing)                                          # the calling task has no engine attached (test_thra24_swipl.jl)
    e = LK.PL_create_engine(ld)
    @test e !== nothing && e !== ld
    info = e.thread_info
    @test info.status == LK.PL_THREAD_RUNNING && !info.has_tid
    p = LK.allocGlobalCells!(e, 1)
    e.gstack[p] = w
    @test !info.is_engine && info.open_count == 1                   # only `engine_create` sets `is_engine`, as upstream
    loose = _g1_atom(ld, "s13g1a_of_nobody")
    _g1_atom(ld, "s13g1a_last")                                     # the last one looked up is protected
    _g1_collect!(gd, ld)
    @test _g1_alive(ld, w, "s13g1a_of_engine")
    @test !_g1_alive(ld, loose, "s13g1a_of_nobody")

    # the same record attached to a thread, one of `engine_create`, one in its exit hooks: marked as well
    info.has_tid = true
    for (is_engine, status, hooks) in (
        (false, LK.PL_THREAD_RUNNING, false), (true, LK.PL_THREAD_RUNNING, false),
        (false, LK.PL_THREAD_SUCCEEDED, true)
    )
        info.is_engine = is_engine
        info.status = status
        info.in_exit_hooks = hooks
        loose = _g1_atom(ld, "s13g1a_of_nobody")
        _g1_atom(ld, "s13g1a_last")
        _g1_collect!(gd, ld)
        @test _g1_alive(ld, w, "s13g1a_of_engine")
        @test !_g1_alive(ld, loose, "s13g1a_of_nobody")
    end

    # one that has ended is passed over: its stacks hold nothing
    info.in_exit_hooks = false
    _g1_collect!(gd, ld)
    @test !_g1_alive(ld, w, "s13g1a_of_engine")
    e.gstack[p] = LK.word(0)
    info.status = LK.PL_THREAD_RUNNING
    info.has_tid = false
    LK.TLD_set_LD(nothing)
end
