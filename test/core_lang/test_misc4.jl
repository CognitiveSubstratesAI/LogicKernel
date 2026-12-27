# ORIGINAL: no upstream test file names these functions; the memory plumbing of pl-gmp.c (mp_alloc, mp_free, mp_realloc, mp_cleanup, cleanupGMP), pl-indirect.c (clean_block, bump_ref, allocate_indirect_block) and pl-proc.c (acquire_clause, release_clause, freeClauseRef, lingerClauseRef, gcClauseRefs) is internal, and Julia's memory replaces it (declared equivalent, evidence/MISC4/handoff.md). The Prolog-level rows pin swipl 10.1.20's answers (evidence/MISC4/probe_misc4.out); the white-box rows are LK-only (swipl cannot show an indirect table).
# test/core_lang/test_misc4.jl - MISC4: the TEST ROW of each declared-equivalent name MISC3 left open (D-1443: construct + one test row), on the code as it is (no function was written):
#   * pl-gmp.c mp_cleanup, mp_free (src/pl-gmp.jl: a BigInt is Julia's): t_bigraise (a 3**5000 intermediate of an evaluation that raised, pl-gmp.c:337-346 `mp_cleanup` frees what `AR_CLEANUP` finds;
#     the next evaluation of the same size is not affected) and t_bigmany (300 big intermediates, a `garbage_collect`, the sums of the answers: `mp_free` pl-gmp.c:224-265 hands every one back);
#   * pl-proc.c gcClauseRefs, lingerClauseRef (activePredicate, pl-proc.c:1239-1325): a predicate an enumeration is standing on keeps the erased clause that the enumeration can still see while
#     garbage_collect_clauses/0 runs inside it (t_gc_inside, the kernel's `markPredicatesInEnvironments!` / `ddi_is_garbage`, src/pl-proc.jl:1102-1125 and :1198-1223);
#   * pl-proc.c acquire_clause, release_clause, freeClauseRef (pl-proc.c:1202-1250): a clause reference the program holds keeps its clause: `clause_property(Ref, erased)` answers after the retract
#     and the collection (t_ref_held), the live reference is not erased (t_ref_live);
#   * pl-indirect.c clean_block, bump_ref, allocate_indirect_block (src/pl-trie.jl `intern_indirect`, `destroy_indirect_table`, `trie_intern_indirect`): the handles of an indirect table run 1, 2, 3 ...
#     with no gap over 2100 values (the blocks of 1, 2, 4, 8 ... entries `allocate_indirect_block` makes, pl-indirect.c:243-257), a value interned again answers its handle (`bump_ref`, :229-241), a table that
#     was destroyed starts over at index 1 with none of the old values (`clean_block` :127-136, `destroy_indirect_table`, `new_indirect_table` sets `highest = 1`).
#   * pl-gmp.c mp_alloc, mp_realloc (the `max_integer_size` tripwire, `gmp_check_size`) wait for wip/threads-j1, cleanupGMP for wip/gmplic1 (`gd.gmp_initialised`): no row here.
# The program is consulted by the kernel's loader (evidence/MISC4/probe_misc4_prog.pl), the cases `t_<name>(R)` asked for every answer (at most 50); swipl's driver (evidence/MISC4/probe_misc4.pl)
# prints the same lines. With `swipl` on PATH the live answers are compared too.
# UNVERIFIED on the kernel (nothing was compiled or run when this file was written): every kernel answer and every white-box row; the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE - indirects, big numbers and clause references (src/pl-trie.jl, src/pl-proc.jl), built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _M4 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_m4s(x) = lk_sym(_M4, Symbol(x))

"A term as the driver's `enc/1` writes it: `_` for a variable, atoms and numbers as `write/1`, a compound as `name(args)`."
function _m4_enc(t::_M4)::String
    k = kind(t)
    if k === VAR
        return "_"
    elseif k === SYM
        return is_nil(t) ? "[]" : sym_text(t)
    elseif k === GND
        return string(lk_value(t))
    end
    h = child(t, 1)
    return (is_nil(h) ? "[]" : sym_text(h)) * "(" *
           join([_m4_enc(child(t, i)) for i in 2:nchildren(t)], ",") * ")"
end

const _M4_PROGRAM = raw"""
% MISC4: the program of test/core_lang/test_misc4.jl (= evidence/MISC4/probe_misc4_prog.pl). Each t_*(R) is asked for every answer (at most 50).
:- dynamic q/1, qe/1, qr/1, qk/1.
q(1). q(2). q(3).
qe(1). qe(2). qe(3). qe(4).
qr(1). qr(2).
% pl-gmp.c mp_cleanup, mp_free: a big intermediate of an evaluation that raised is dropped; the next evaluation is not affected.
t_bigraise(R) :-
    catch(( _ is 3**5000 + a ), error(type_error(T, V), _), true),
    X is 3**5000, M is X mod 1000000007,
    R = r(T, V, M).
t_bigmany(R) :-
    findall(M, ( between(1, 300, I), E is 200+I, X is 5**E, M is X mod 1009 ), Ms),
    garbage_collect,
    sum_list(Ms, S),
    length(Ms, N),
    Y is 5**250, W is Y mod 1009,
    R = r(N, S, W).
% pl-proc.c gcClauseRefs (activePredicate), lingerClauseRef: a predicate an enumeration is standing on keeps the erased clause it can still see
% while garbage_collect_clauses/0 runs inside the enumeration; the next call does not see it.
t_gc_inside(R) :-
    findall(X, ( q(X), ( X == 1 -> retract(q(2)), garbage_collect_clauses ; true ) ), L),
    findall(Y, q(Y), L2),
    garbage_collect_clauses,
    findall(Z, q(Z), L3),
    R = r(L, L2, L3).
% pl-proc.c acquire_clause, release_clause, freeClauseRef: a clause reference held by the program keeps the erased clause: erased/1 still answers.
t_ref_held(R) :-
    assertz(qk(7), Ref),
    retract(qk(7)),
    garbage_collect_clauses,
    ( clause_property(Ref, erased) -> E = yes ; E = no ),
    ( clause(qk(_), true, Ref) -> C = yes ; C = no ),
    R = r(E, C).
t_ref_live(R) :-
    assertz(qk(8), Ref),
    garbage_collect_clauses,
    ( clause_property(Ref, erased) -> E = yes ; E = no ),
    ( clause(qk(X), true, Ref) -> C = X ; C = no ),
    retractall(qk(_)),
    garbage_collect_clauses,
    ( clause_property(Ref, erased) -> E2 = yes ; E2 = no ),
    R = r(E, C, E2).
"""

const _M4_NAMES = ["t_bigraise", "t_bigmany", "t_gc_inside", "t_ref_held", "t_ref_live"]

# swipl 10.1.20 (evidence/MISC4/probe_misc4.out)
const _M4_PINNED = String[
    "ok",
    "t_bigraise t_bigraise(r(evaluable,/(a,0),22443616))",
    "t_bigmany t_bigmany(r(300,149485,565))",
    "t_gc_inside t_gc_inside(r([|](1,[|](2,[|](3,[]))),[|](1,[|](3,[])),[|](1,[|](3,[]))))",
    "t_ref_held t_ref_held(r(yes,no))",
    "t_ref_live t_ref_live(r(no,8,yes))"
]

const _M4_DRIVER = raw"""
% MISC4: swipl 10.1.20's answers for the program of test/core_lang/test_misc4.jl (same driver as test_misc2.jl).
enc(T) :- var(T), !, write('_').
enc(T) :- atomic(T), !, write(T).
enc(T) :- compound_name_arguments(T, N, As), write(N), write('('), encs(As), write(')').
encs([]) :- !.
encs([A]) :- !, enc(A).
encs([A|As]) :- enc(A), write(','), encs(As).
fz_pred(N) :-
    format("~w", [N]), functor(G, N, 1),
    catch(findnsols(50, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
:- dynamic here/1.
:- prolog_load_context(directory, D), assertz(here(D)).
:- initialization((here(D), atom_concat(D, '/probe_misc4_prog.pl', F),
                   fz_run(F, [t_bigraise, t_bigmany, t_gc_inside, t_ref_held, t_ref_live]), halt)).
"""

function _m4_file()::String
    f = joinpath(mktempdir(), "misc4.pl")
    write(f, _M4_PROGRAM)
    return f
end

function _m4_load(path::String)
    gd = LK.PL_global_data{_M4}()
    ld = LK.PL_local_data{_M4}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    return gd, ld, (st === :ok ? "ok" : "exc " * _m4_enc(ball::_M4))
end

"The driver's line for `pred/1` (every answer, at most 50)."
function _m4_ask(gd, ld, pred::String)::String
    proc = LK.isCurrentProcedure(sym_key(_m4s(pred)), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "$pred undefined"
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_M4, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    n = 0
    while (n += 1) <= 50
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            push!(
                sols, _m4_enc(mk_expr(_M4, _M4[_m4s(pred), lk_answers(ld, (a:a)...)...]))
            )
            rc == LK.PL_S_LAST && break
        elseif rc == LK.PL_S_EXCEPTION
            push!(sols, "exception")
            break
        else
            break
        end
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return pred * join(" " .* sols)
end

"The kernel's lines (`ok` first) after consulting the program, and the database."
function _m4_kernel()
    gd, ld, st = _m4_load(_m4_file())
    out = [st]
    for name in _M4_NAMES
        push!(out, _m4_ask(gd, ld, name))
    end
    return out, gd, ld
end

"The answer part of a line (`t_id t_id(...)`): the same extractor for the kernel's lines and for the pins."
_m4_ans(line::String)::String = String(split(line, " "; limit=2)[2])

@testset "big numbers dropped, clause references held, enumeration vs clause GC answer as swipl's (t_* rows)" begin
    kl, gd, ld = _m4_kernel()
    @test length(kl) == length(_M4_PINNED) == length(_M4_NAMES) + 1
    for (k, p) in zip(kl, _M4_PINNED)
        k == p || println(stderr, "  ours  ", k, "\n  swipl ", p)
        @test k == p
    end
    # the comparison can fail: one pinned line altered must not equal the kernel's lines
    bad = copy(_M4_PINNED)
    bad[4] *= "x"
    @test kl != bad
    # both sides non-empty, through ONE extractor: every case has exactly one answer line here
    ours_ans = [_m4_ans(l) for l in kl[2:end]]
    pins_ans = [_m4_ans(l) for l in _M4_PINNED[2:end]]
    @test length(ours_ans) == length(pins_ans) == length(_M4_NAMES)
    @test all(!isempty, ours_ans) && all(!isempty, pins_ans)
    @test !any(==("exception"), ours_ans)
    # pl_garbage_collect_clauses!'s counters: t_gc_inside ran two collections with an erased clause on the predicate (the first inside the
    # enumeration, the second after it), t_ref_held and t_ref_live one each with one to remove; the clause t_gc_inside erased is reclaimed
    # by the second (pl-proc.c gcClauseRefs frees what no enumeration can see)
    @test gd.clauses_cgc_count >= 3
    @test gd.clauses_cgc_reclaimed >= 2
end

@testset "the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "MISC4 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
        # without swipl the pins are all there is: the load line `ok`, then one line per case, in order
        @test _M4_PINNED[1] == "ok"
        @test [first(split(l, " ")) for l in _M4_PINNED[2:end]] == _M4_NAMES
    else
        out = mktempdir() do d
            prog = joinpath(d, "probe_misc4_prog.pl")
            write(prog, _M4_PROGRAM)
            f = joinpath(d, "probe_misc4.pl")
            write(f, _M4_DRIVER)
            read(
                pipeline(
                    addenv(`swipl -q $f`, "LC_ALL" => "C"); stdin=devnull, stderr=devnull
                ),
                String
            )
        end
        @test String.(split(chomp(out), '\n'; keepempty=false)) == _M4_PINNED
    end
end

@testset "pl-indirect.c allocate_indirect_block, bump_ref: the handles of an indirect table run 1, 2, 3 ... with no gap" begin
    T = _M4
    tab = LK.new_indirect_table(T)
    n = 2100                                       # past the blocks of 1, 2, 4 ... 1024 entries: 2^11 > 2100 > 2^10
    vals = T[lk_gnd(T, i + 0.5) for i in 1:n]
    hs = [LK.intern_indirect(tab, v, true) for v in vals]
    @test length(unique(hs)) == n
    @test [Int(LK.valTagged(h)) for h in hs] == collect(1:n)            # index = highest++ (reserve_indirect), one per new value
    @test all(LK.tagex(h) == LK.TAGEX_INDIRECT_FLOAT for h in hs)        # create_indirect: the tagex of the indirect it was made from
    @test length(tab.values) == n
    # bump_ref: a value that is there answers its handle and makes no new entry, at every block boundary
    for i in (1, 2, 3, 4, 7, 8, 9, 255, 256, 257, 1023, 1024, 1025, n)
        @test LK.intern_indirect(tab, vals[i], true) == hs[i]
        @test LK.intern_indirect(tab, vals[i], false) == hs[i]
    end
    @test length(tab.values) == n
    # a value that is not there answers 0 and makes no entry; with `create` it gets the next index
    new = lk_gnd(T, 123456789.25)
    @test LK.intern_indirect(tab, new, false) == 0
    @test length(tab.values) == n
    h = LK.intern_indirect(tab, new, true)
    @test Int(LK.valTagged(h)) == n + 1 && length(tab.values) == n + 1
    @test lk_value(LK.extern_indirect(tab, h)) == 123456789.25
    @test lk_value(LK.extern_indirect(tab, hs[1025])) == 1025.5
    # one table keeps floats, big integers and strings apart by their tagex, and numbers them in one sequence
    t2 = LK.new_indirect_table(T)
    hf = LK.intern_indirect(t2, lk_gnd(T, 2.5), true)
    hb = LK.intern_indirect(t2, lk_gnd(T, BigInt(2)^80), true)
    hstr = LK.intern_indirect(t2, lk_gnd(T, "abc"), true)
    @test [Int(LK.valTagged(x)) for x in (hf, hb, hstr)] == [1, 2, 3]
    @test LK.tagex(hf) == LK.TAGEX_INDIRECT_FLOAT
    @test LK.tagex(hb) == LK.TAGEX_INDIRECT_INT
    @test LK.tagex(hstr) == LK.TAGEX_INDIRECT_STRING
end

@testset "pl-indirect.c clean_block, destroy_indirect_table: a destroyed table starts over" begin
    T = _M4
    tr = LK.trie_create(T)
    a = lk_gnd(T, 1.5)
    b = lk_gnd(T, 2.5)
    @test tr.indirects === nothing
    @test LK.trie_intern_indirect(tr, a, false) == 0                    # nothing is made when `add` is false
    @test tr.indirects === nothing
    ha = LK.trie_intern_indirect(tr, a, true)
    hb = LK.trie_intern_indirect(tr, b, true)
    @test Int(LK.valTagged(ha)) == 1 && Int(LK.valTagged(hb)) == 2
    @test LK.trie_intern_indirect(tr, a, true) == ha                    # the same table every time (bump_ref's answer)
    @test LK.trie_intern_indirect(tr, b, false) == hb
    @test tr.indirects !== nothing && length(tr.indirects.values) == 2
    @test LK.destroy_indirect_table(tr) === nothing
    @test tr.indirects === nothing                                      # clean_block: the values of the old table are gone
    @test LK.trie_intern_indirect(tr, a, false) == 0                    # ... and none is found
    h2 = LK.trie_intern_indirect(tr, b, true)                           # a fresh table: highest = 1 again
    @test Int(LK.valTagged(h2)) == 1
    @test LK.destroy_indirect_table(tr) === nothing
    @test LK.destroy_indirect_table(tr) === nothing                     # destroying a trie without a table is allowed
    @test tr.indirects === nothing
end
