# ORIGINAL: no upstream test file names these functions; the pl-supervisor.c block allocation names, pl-indirect.c `rehash_indirect_table`, and the memory plumbing of pl-gmp.c, pl-indirect.c and pl-proc.c (declared equivalent by Julia's memory, see evidence/MISC2/handoff.md) are internal. The Prolog-level rows pin swipl 10.1.20's answers (big numbers, tries of many indirects, the logical update view across retract and garbage_collect_clauses/0); the white-box rows are LK-only (swipl cannot show a code block or a bucket table).
# test/core_lang/test_misc2.jl — MISC2: pl-supervisor.c `allocCodes`, `freeCodesMem`, `freeCodes`, `free_codes_ptr`, `copyCodes`, `freeSupervisor` (src/pl-supervisor.jl);
# pl-indirect.c `rehash_indirect_table` (src/pl-trie.jl); and the observable behaviour that replaces pl-gmp.c `mp_alloc`/`mp_free`/`mp_realloc`/`mp_cleanup`/`cleanupGMP`,
# pl-indirect.c `clean_block`/`bump_ref`/`allocate_indirect_block`, pl-proc.c `acquire_clause`/`release_clause`/`freeClauseRef`/`lingerClauseRef`/`gcClauseRefs`/`considerClauseGC`.
#   * A PROGRAM consulted by the kernel's loader (evidence/MISC2/probe_misc2_prog.pl), the cases `t_<name>(R)` asked for every answer (at most 50); swipl's driver
#     (evidence/MISC2/probe_misc2.pl) prints the same lines. The pins are swipl 10.1.20's (evidence/MISC2/probe_misc2.out); with `swipl` on PATH the live answers are compared too.
#   * MISC3: the clause GC counters (pl-proc.c pl_garbage_collect_clauses: `GD->clauses.cgc_count|cgc_reclaimed|cgc_time`, read by statistics/2 as `cgc`, `cgc_gained`,
#     `cgc_time`, `clause_garbage_collection`): the row t_cgc_count (swipl 10.1.20's pin) and the white-box lines after the t_* rows.
#   * UNVERIFIED on the kernel (nothing was compiled when this file was written): every kernel answer and every white-box row; the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — supervisors, indirects, big numbers and clause references (src/pl-supervisor.jl, src/pl-trie.jl), built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _MS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_mss(x) = lk_sym(_MS, Symbol(x))

"A term as the driver's `enc/1` writes it: `_` for a variable, atoms and numbers as `write/1`, a compound as `name(args)`."
function _ms_enc(t::_MS)::String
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
           join([_ms_enc(child(t, i)) for i in 2:nchildren(t)], ",") * ")"
end

const _MS_PROGRAM = raw"""
% MISC2: the program of test/core_lang/test_misc2.jl. Each t_*(R) is asked for every answer (at most 50).
:- dynamic lu/1, cg/1, cgx/1.
lu(1). lu(2). lu(3).
ms_three(1). ms_three(2). ms_three(3).
cg(1). cg(2). cg(3). cg(4).
cgx(1). cgx(2). cgx(3). cgx(4).
% pl-gmp.c mp_alloc, mp_free, mp_realloc, mp_cleanup, cleanupGMP: big numbers grow, shrink and are dropped.
t_bigpow(R) :- X is 3**5000, R is X mod 1000000007.
t_bigmul(R) :- X is 7**3000, Y is 11**2000, Z is X*Y, R is Z mod 998244353.
t_bigdiv(R) :- X is 10**400 + 12345, Y is X // 10**200, R is Y mod 1000003.
t_biggrow(R) :- findall(N, (between(1, 6, I), E is I*1000, N is (2**E) mod 1000007), R).
t_bigcmp(R) :- X is 2**3000, Y is X+1, ( X < Y -> R = lt ; R = ge ).
t_rat(R) :- X is 1 rdiv 3 + 2 rdiv 7, N is numerator(X), D is denominator(X), R = r(N, D).
% pl-indirect.c clean_block, bump_ref, allocate_indirect_block, rehash_indirect_table: many indirects in one trie.
t_trie_floats(R) :-
    trie_new(T),
    findall(I, ( between(1, 2000, I), F is I+0.5, trie_insert(T, F, I) ), Is),
    length(Is, NI),
    trie_lookup(T, 1000.5, V),
    findall(K, trie_gen(T, K, _), Ks), length(Ks, NK),
    ( trie_insert(T, 3.5, 3) -> Dup = yes ; Dup = no ),
    R = r(NI, V, NK, Dup).
t_trie_big(R) :-
    trie_new(T),
    findall(I, ( between(1, 1500, I), K is 2**70+I, trie_insert(T, K, I) ), Is),
    length(Is, NI),
    K2 is 2**70+777, trie_lookup(T, K2, V),
    findall(K, trie_gen(T, K, _), Ks), length(Ks, NK),
    R = r(NI, V, NK).
% pl-proc.c acquire_clause, release_clause, freeClauseRef, lingerClauseRef, gcClauseRefs, considerClauseGC: an enumeration
% keeps seeing the clause a retract erased, the next call does not; garbage_collect_clauses/0 alters neither.
t_lu(R) :-
    findall(X, ( lu(X), ( X == 1 -> retract(lu(2)) ; true ) ), L),
    findall(Y, lu(Y), L2),
    garbage_collect_clauses,
    findall(Z, lu(Z), L3),
    R = r(L, L2, L3).
t_lu_add(R) :-
    findall(X, ( lu(X), ( X == 1 -> assertz(lu(9)) ; true ) ), L),
    findall(Y, lu(Y), L2),
    R = r(L, L2).
t_cgc(R) :-
    findall(X, ( cg(X), ( X == 2 -> retractall(cg(_)) ; true ) ), L),
    garbage_collect_clauses,
    findall(Y, cg(Y), L2),
    assertz(cg(5)),
    garbage_collect_clauses,
    findall(Z, cg(Z), L3),
    R = r(L, L2, L3).
% pl-proc.c pl_garbage_collect_clauses (the counters, `GD->clauses.cgc_count|cgc_reclaimed|cgc_time`), considerClauseGC (the trigger: the explicit call is the only one here):
% one explicit collection of a predicate with erased clauses counts once; statistics/2 reads it three ways.
ms_rm :- retractall(cgx(_)).
t_cgc_count(R) :-
    garbage_collect_clauses,
    statistics(cgc, C0), statistics(cgc_gained, G0), statistics(cgc_time, T0),
    ms_rm,
    garbage_collect_clauses,
    statistics(cgc, C1), statistics(cgc_gained, G1), statistics(cgc_time, T1),
    statistics(clause_garbage_collection, [N, Re, Ms]),
    Dc is C1-C0, Dg is G1-G0,
    ( Dg >= 1 -> G = yes ; G = no ),
    ( T1 >= T0 -> T = yes ; T = no ),
    ( N == C1, Re == G1, integer(Ms) -> K = yes ; K = no ),
    R = r(Dc, G, T, K).
"""

const _MS_NAMES = [
    "t_bigpow",
    "t_bigmul",
    "t_bigdiv",
    "t_biggrow",
    "t_bigcmp",
    "t_rat",
    "t_trie_floats",
    "t_trie_big",
    "t_lu",
    "t_lu_add",
    "t_cgc",
    "t_cgc_count"
]

# swipl 10.1.20 (evidence/MISC2/probe_misc2.out)
const _MS_PINNED = String[
    "ok",
    "t_bigpow t_bigpow(22443616)",
    "t_bigmul t_bigmul(303778029)",
    "t_bigdiv t_bigdiv(614529)",
    "t_biggrow t_biggrow([|](783922,[|](400381,[|](277227,[|](823040,[|](646522,[|](271551,[])))))))",
    "t_bigcmp t_bigcmp(lt)",
    "t_rat t_rat(r(13,21))",
    "t_trie_floats t_trie_floats(r(2000,1000,2000,no))",
    "t_trie_big t_trie_big(r(1500,777,1500))",
    "t_lu t_lu(r([|](1,[|](2,[|](3,[]))),[|](1,[|](3,[])),[|](1,[|](3,[]))))",
    "t_lu_add t_lu_add(r([|](1,[|](3,[])),[|](1,[|](3,[|](9,[])))))",
    "t_cgc t_cgc(r([|](1,[|](2,[|](3,[|](4,[])))),[],[|](5,[])))",
    "t_cgc_count t_cgc_count(r(1,yes,yes,yes))"
]

const _MS_DRIVER = raw"""
% MISC2: swipl 10.1.20's answers for the program of test/core_lang/test_misc2.jl (same driver as test_det_ssu_swipl.jl).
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
:- initialization((here(D), atom_concat(D, '/probe_misc2_prog.pl', F),
                   fz_run(F, [t_bigpow, t_bigmul, t_bigdiv, t_biggrow, t_bigcmp, t_rat, t_trie_floats, t_trie_big, t_lu, t_lu_add, t_cgc, t_cgc_count]), halt)).
"""

function _ms_file()::String
    f = joinpath(mktempdir(), "misc2.pl")
    write(f, _MS_PROGRAM)
    return f
end

function _ms_load(path::String)
    gd = LK.PL_global_data{_MS}()
    ld = LK.PL_local_data{_MS}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    return gd, ld, (st === :ok ? "ok" : "exc " * _ms_enc(ball::_MS))
end

function _ms_def(gd, name::String, arity::Int=1)
    proc = LK.isCurrentProcedure(sym_key(_mss(name)), arity, LK.MODULE_user(gd))
    @assert proc !== nothing
    return proc.definition
end

"The driver's line for `pred/1` (every answer, at most 50)."
function _ms_ask(gd, ld, pred::String)::String
    proc = LK.isCurrentProcedure(sym_key(_mss(pred)), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "$pred undefined"
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_MS, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    n = 0
    while (n += 1) <= 50
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            push!(
                sols, _ms_enc(mk_expr(_MS, _MS[_mss(pred), lk_answers(ld, (a:a)...)...]))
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
function _ms_kernel()
    gd, ld, st = _ms_load(_ms_file())
    out = [st]
    for name in _MS_NAMES
        push!(out, _ms_ask(gd, ld, name))
    end
    return out, gd, ld
end

"The answer part of a line (`t_id t_id(...)`): the same extractor for the kernel's lines and for the pins."
_ms_ans(line::String)::String = String(split(line, " "; limit=2)[2])

@testset "big numbers, tries of many indirects, the logical update view answer as swipl's (t_* rows)" begin
    kl, gd, ld = _ms_kernel()
    @test length(kl) == length(_MS_PINNED) == length(_MS_NAMES) + 1
    for (k, p) in zip(kl, _MS_PINNED)
        k == p || println(stderr, "  ours  ", k, "\n  swipl ", p)
        @test k == p
    end
    # the comparison can fail: one pinned line altered must not equal the kernel's lines
    bad = copy(_MS_PINNED)
    bad[3] *= "x"
    @test kl != bad
    # both sides non-empty, through ONE extractor: every case has exactly one answer line here
    ours_ans = [_ms_ans(l) for l in kl[2:end]]
    pins_ans = [_ms_ans(l) for l in _MS_PINNED[2:end]]
    @test length(ours_ans) == length(pins_ans) == length(_MS_NAMES)
    @test all(!isempty, ours_ans) && all(!isempty, pins_ans)
    @test !any(==("exception"), ours_ans)
    # pl_garbage_collect_clauses!'s counters (GD->clauses.cgc_count|cgc_reclaimed|cgc_time): the rows ran at least three
    # collections with erased clauses to remove (t_lu, t_cgc's first, t_cgc_count's second), whose time adds up
    @test gd.clauses_cgc_count >= 3
    @test gd.clauses_cgc_reclaimed >= 1
    @test gd.clauses_cgc_time > 0.0
end

@testset "the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "MISC2 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
        # without swipl the pins are all there is: the load line `ok`, then one line per case, in order
        @test _MS_PINNED[1] == "ok"
        @test [first(split(l, " ")) for l in _MS_PINNED[2:end]] == _MS_NAMES
    else
        out = mktempdir() do d
            prog = joinpath(d, "probe_misc2_prog.pl")
            write(prog, _MS_PROGRAM)
            f = joinpath(d, "probe_misc2.pl")
            write(f, _MS_DRIVER)
            read(
                pipeline(
                    addenv(`swipl -q $f`, "LC_ALL" => "C"); stdin=devnull, stderr=devnull
                ),
                String
            )
        end
        @test String.(split(chomp(out), '\n'; keepempty=false)) == _MS_PINNED
    end
end

@testset "allocCodes, copyCodes (pl-supervisor.c)" begin
    c = LK.allocCodes(3)
    @test c isa Vector{LK.code} && length(c) == 3 && all(==(LK.code(0)), c)
    @test isempty(LK.allocCodes(0))
    @test !(LK.allocCodes(2) === LK.allocCodes(2))                      # a new block each time
    dest = LK.code[9, 9, 9, 9, 9]
    src = LK.code[1, 2, 3, 4]
    @test LK.copyCodes(dest, src, 3) === nothing
    @test dest == LK.code[1, 2, 3, 9, 9]                                # the first `count` words only
    @test src == LK.code[1, 2, 3, 4]                                    # the source is not altered
    @test LK.copyCodes(dest, LK.code[7, 8], 0) === nothing
    @test dest == LK.code[1, 2, 3, 9, 9]                                # count 0 copies nothing
    d2 = LK.allocCodes(4)
    LK.copyCodes(d2, src, 4)
    @test d2 == src && !(d2 === src)                                    # the block `chainPredicateSupervisor` fills from a buffer
end

@testset "freeCodes, freeCodesMem, free_codes_ptr, freeSupervisor (pl-supervisor.c)" begin
    gd, ld, st = _ms_load(_ms_file())
    @test st == "ok"
    blk = LK.code[LK.S_TRUSTME, LK.code(1)]
    @test LK.freeCodesMem(blk) === nothing
    @test LK.freeCodes(blk) === nothing
    @test LK.free_codes_ptr(blk) === nothing
    @test blk == LK.code[LK.S_TRUSTME, LK.code(1)]                      # memory is Julia's: the vector is left as it was
    three = _ms_def(gd, "ms_three")
    @test LK.setDefaultSupervisor(gd, three)
    cd = three.code_data
    # a shared block is never freed, lingered or not; any other block is freed or lingered, the block left as it was
    shared = cd.staticp
    @test LK.freeSupervisor(three, shared, false) === nothing
    @test LK.freeSupervisor(three, shared, true) === nothing
    @test shared == LK.code[LK.S_STATIC, LK.I_EXIT]
    copyblk = copy(shared)
    @test LK.freeSupervisor(three, copyblk, false) === nothing
    @test LK.freeSupervisor(three, copyblk, true) === nothing
    @test copyblk == LK.code[LK.S_STATIC, LK.I_EXIT]
    # freeCodesDefinition! reaches it: the predicate is back on the shared S_VIRGIN block, and the next call installs the supervisor again
    @test three.codes !== cd.virgin
    @test LK.freeCodesDefinition!(three, false) === nothing
    @test three.codes === cd.virgin
    @test LK.setDefaultSupervisor(gd, three)
    @test three.codes !== cd.virgin
    @test LK.freeCodesDefinition!(three, true) === nothing
    @test three.codes === cd.virgin
    @test cd.virgin == LK.code[LK.S_VIRGIN, LK.I_EXIT]                  # the shared block is untouched by all of it
end

@testset "rehash_indirect_table: the same buckets again (pl-indirect.c)" begin
    T = _MS
    tab = LK.new_indirect_table(T)
    vals = T[lk_gnd(T, i + 0.5) for i in 1:60]
    append!(vals, T[lk_gnd(T, BigInt(2)^70 + i) for i in 1:30])
    append!(vals, T[lk_gnd(T, "s" * string(i)) for i in 1:30])
    hs = [LK.intern_indirect(tab, v, true) for v in vals]
    @test length(unique(hs)) == length(vals) == 120
    b0 = Dict(k => copy(v) for (k, v) in tab.buckets)
    w0 = copy(tab.wild)
    vs0 = copy(tab.values)
    @test !isempty(b0) && sum(length, values(b0)) + length(w0) == 120   # every value is in exactly one place
    @test LK.rehash_indirect_table(tab) === nothing
    @test Dict(k => v for (k, v) in tab.buckets) == b0                  # a rehash of a table in order alters nothing
    @test tab.wild == w0
    # the values are the same objects (`==` on a vector of terms is refused by a term type that compares only through the interface)
    @test length(tab.values) == length(vs0) && all(splat(===), zip(tab.values, vs0))
    # a table whose buckets were lost is found again by it, with the same handles
    empty!(tab.buckets)
    empty!(tab.wild)
    @test LK.intern_indirect(tab, vals[5], false) == 0                  # no bucket, so a float is not found
    @test LK.rehash_indirect_table(tab) === nothing
    @test Dict(k => v for (k, v) in tab.buckets) == b0 && tab.wild == w0
    for (v, h) in zip(vals, hs)
        @test LK.intern_indirect(tab, v, false) == h
        @test LK.intern_indirect(tab, v, true) == h                     # no second copy of a value that is there
    end
    @test length(tab.values) == 120
    @test LK.intern_indirect(tab, lk_gnd(T, 123456.5), false) == 0      # a value that is not there stays not there
    # a stale wildcard list is dropped by it, as the stale buckets are
    push!(tab.wild, 999)
    @test LK.rehash_indirect_table(tab) === nothing
    @test tab.wild == w0 && Dict(k => v for (k, v) in tab.buckets) == b0
    # an empty table
    e = LK.new_indirect_table(T)
    @test LK.rehash_indirect_table(e) === nothing
    @test isempty(e.buckets) && isempty(e.wild) && isempty(e.values)
end

@testset "pl-gmp.c PL_put_number / PL_get_number of a number far past the tagged range (API_STUB, mp_alloc names)" begin
    gd = LK.PL_global_data{_MS}()
    ld = LK.PL_local_data{_MS}(gd)
    big = BigInt(3)^3000
    n = LK.number()
    n.type = LK.V_MPZ
    n.mpz = big
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_number(ld, t, n) === true
    m = LK.number()
    @test LK.PL_get_number(ld, t, m)
    @test m.type === LK.V_MPZ && m.mpz == big                           # read back by value
    m2 = LK.number()
    @test LK.PL_get_number(ld, t, m2) && m2.mpz == big
    @test big % 1000000007 == 581669083                                 # swipl 10.1.20: X is 3**3000, Y is X mod 1000000007
end
