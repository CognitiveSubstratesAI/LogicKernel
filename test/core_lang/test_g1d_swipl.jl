# ORIGINAL: G1-D's own rows (GCPLAN1, evidence/GCPLAN1/plan.md section 3.1 and 6): the OBSERVABLE group of pl-gc.c (nextStackSize /
# new_stack_size / needStack / f_ensureStackSpace, ported in src/pl-gc.jl and src/pl-alloc.jl) against swipl 10.1.20 at the pin 18168e62.
#   * Every swipl answer is PINNED from `swipl -g main -t halt` (10.1.20, one scratch program with these exact clauses, run once; the
#     derivations are in plan.md section 3.1); with `swipl` on PATH the live answers are compared with the pins too.
#   * The rows compare FORMS (a power of two after an offset, "back to the initial size"), not the byte counts that follow each system's
#     allocation of frames and cells, except gp2's 20344 which is `nextStackSizeAbove(3856 + 8328 + 12424) - 12424 = 32768 - 12424`
#     (hand-derived from pl-gc.c:5221-5285 with swipl's spare 1553 and min_free 1041 words).
#   * The offsets are the allocator's (src/pl-gc.jl `STACK_NALLOC_SLACK`, src/pl-prims.jl `_size_stack`): local `2^k - 12424`, global
#     `2^k - 32`, trail `2^k + 2024` bytes. Since G1-D every row is expected to equal swipl's, so `_GP_KNOWN_DIFF` is EMPTY. The first
#     measured run decides: a row that differs gets its exact kernel answer pinned there with the reason (the rule for tests that knowingly
#     differ), never a loosened comparison. gp2 needs the kernel's `lTop` after `dl(5000)` to stay below 1502 positions over the initial
#     size's room to give 20344.
#   * gp3/gp4/gp5 agreed before G1-D (pl-gcdriver.jl `PLFLAG_GC` test; one collection per `garbage_collect`; `stack_shifts` read
#     through `swi_statistics` keys): they guard against a regression by the port.
#   * G1-D4/D5 (the last two testsets): white-box rows on the global stack's callers (allocGlobalNoShift, _dict_overflow,
#     has_emergency_space_global, makeMoreStackSpace, ensureGlobalSpace past the model) and Prolog rows gp8-gp12 whose terms grow the
#     stack through the retry loops, pinned from swipl 10.1.20. Written edit-only: the first measured run decides them.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

_gp_stat(key::String, r::_R) = _rf("statistics", _rs(key), r)
"`( Cond -> R = Yes ; R = No )`"
_gp_if(c::_R, r::_R, yes::_R, no::_R) =
    _rf(";", _rf("->", c, _rf("=", r, yes)), _rf("=", r, no))

# pow2(P) :- P > 0, Q is P /\ (P-1), Q =:= 0.
# dl(0) :- !.   dl(N) :- N1 is N-1, dl(N1), true.
# mk(0, []) :- !.   mk(N, [N|T]) :- N1 is N-1, mk(N1, T).
# gp1(R) :- statistics(local,L), statistics(global,G), statistics(trail,T), P1 is L+12424, P2 is G+32, P3 is T-2024,
#           ( pow2(P1), pow2(P2), pow2(P3) -> R = pow2 ; R = other(L,G,T) ).
# gp2(R) :- dl(5000), statistics(local,L0), trim_stacks, statistics(local,L),
#           ( L0 > L, L =:= 20344 -> R = back_to_initial ; R = other(L0,L) ).
# gp3(R) :- set_prolog_flag(gc,false), statistics(garbage_collection,[C0|_]), garbage_collect, statistics(garbage_collection,[C1|_]),
#           set_prolog_flag(gc,true), ( C1 == C0 -> R = same(C0) ; R = ticked(C0,C1) ).
# gp4(R) :- statistics(garbage_collection,[C0|_]), garbage_collect, statistics(garbage_collection,[C1|_]), D is C1-C0, R = d(D).
# gp5(R) :- mk(20000,_), statistics(stack_shifts,[G,L,_]), statistics(global_shifts,G1), statistics(local_shifts,L1),
#           ( G == G1, L == L1 -> R = agree ; R = differ(G,G1,L,L1) ).
# gp6(R) :- dl(1000), statistics(local,L), P is L+12424, ( pow2(P) -> R = pow2 ; R = other(L) ).
# gp7(R) :- set_prolog_flag(gc,false), mk(200000,Keep), Keep=[_|_], statistics(global,G), P is G+32,
#           ( pow2(P) -> R = pow2 ; R = other(G) ), set_prolog_flag(gc,true).
# (gp3 and gp7 leave the flag `gc` true again; the rows run in order in ONE database/engine, so gp1 is the first and reads the fresh sizes.)
const _GP_CLAUSES = Tuple{_R, Union{Nothing, _R}}[
    (_rf("pow2", _rv(1)),
        _rconj(_rf(">", _rv(1), _rg(0)),
            _rf("is", _rv(2), _rf("/\\", _rv(1), _rf("-", _rv(1), _rg(1)))),
            _rf("=:=", _rv(2), _rg(0)))),
    (_rf("dl", _rg(0)), _rs("!")),
    (_rf("dl", _rv(1)),
        _rconj(_rf("is", _rv(2), _rf("-", _rv(1), _rg(1))), _rf("dl", _rv(2)), _rs("true"))
    ),
    (_rf("mk", _rg(0), _rnil()), _rs("!")),
    (_rf("mk", _rv(1), _rcons(_rv(1), _rv(2))),
        _rconj(_rf("is", _rv(3), _rf("-", _rv(1), _rg(1))), _rf("mk", _rv(3), _rv(2)))),
    # gp1: L=2 G=3 T=4 P1=5 P2=6 P3=7 R=1
    (_rf("gp1", _rv(1)),
        _rconj(_gp_stat("local", _rv(2)), _gp_stat("global", _rv(3)),
            _gp_stat("trail", _rv(4)),
            _rf("is", _rv(5), _rf("+", _rv(2), _rg(12424))),
            _rf("is", _rv(6), _rf("+", _rv(3), _rg(32))),
            _rf("is", _rv(7), _rf("-", _rv(4), _rg(2024))),
            _gp_if(_rconj(_rf("pow2", _rv(5)), _rf("pow2", _rv(6)), _rf("pow2", _rv(7))),
                _rv(1), _rs("pow2"), _rf("other", _rv(2), _rv(3), _rv(4))))),
    # gp2: L0=2 L=3
    (_rf("gp2", _rv(1)),
        _rconj(_rf("dl", _rg(5000)), _gp_stat("local", _rv(2)), _rs("trim_stacks"),
            _gp_stat("local", _rv(3)),
            _gp_if(_rconj(_rf(">", _rv(2), _rv(3)), _rf("=:=", _rv(3), _rg(20344))),
                _rv(1), _rs("back_to_initial"), _rf("other", _rv(2), _rv(3))))),
    # gp3: C0=2 C1=4 (the list heads through `statistics(garbage_collection, [C|_])`)
    (_rf("gp3", _rv(1)),
        _rconj(_rf("set_prolog_flag", _rs("gc"), _rs("false")),
            _gp_stat("garbage_collection", _rcons(_rv(2), _rv(3))), _rs("garbage_collect"),
            _gp_stat("garbage_collection", _rcons(_rv(4), _rv(5))),
            _rf("set_prolog_flag", _rs("gc"), _rs("true")),
            _gp_if(
                _rf("==", _rv(4), _rv(2)),
                _rv(1),
                _rf("same", _rv(2)),
                _rf("ticked", _rv(2), _rv(4))
            ))),
    # gp4: C0=2 C1=4 D=6
    (_rf("gp4", _rv(1)),
        _rconj(_gp_stat("garbage_collection", _rcons(_rv(2), _rv(3))),
            _rs("garbage_collect"),
            _gp_stat("garbage_collection", _rcons(_rv(4), _rv(5))),
            _rf("is", _rv(6), _rf("-", _rv(4), _rv(2))), _rf("=", _rv(1), _rf("d", _rv(6)))
        )),
    # gp5: G=2 L=3 G1=4 L1=5
    (_rf("gp5", _rv(1)),
        _rconj(_rf("mk", _rg(20000), _rv(6)),
            _gp_stat("stack_shifts", _rlist(_rv(2), _rv(3), _rv(7))),
            _gp_stat("global_shifts", _rv(4)), _gp_stat("local_shifts", _rv(5)),
            _gp_if(_rconj(_rf("==", _rv(2), _rv(4)), _rf("==", _rv(3), _rv(5))),
                _rv(1), _rs("agree"), _rf("differ", _rv(2), _rv(4), _rv(3), _rv(5))))),
    # gp6: L=2 P=3
    (_rf("gp6", _rv(1)),
        _rconj(_rf("dl", _rg(1000)), _gp_stat("local", _rv(2)),
            _rf("is", _rv(3), _rf("+", _rv(2), _rg(12424))),
            _gp_if(_rf("pow2", _rv(3)), _rv(1), _rs("pow2"), _rf("other", _rv(2))))),
    # gp7: Keep=2 G=3 P=4
    (_rf("gp7", _rv(1)),
        _rconj(_rf("set_prolog_flag", _rs("gc"), _rs("false")),
            _rf("mk", _rg(200000), _rv(2)),
            _rf("=", _rv(2), _rcons(_rv(5), _rv(6))), _gp_stat("global", _rv(3)),
            _rf("is", _rv(4), _rf("+", _rv(3), _rg(32))),
            _gp_if(_rf("pow2", _rv(4)), _rv(1), _rs("pow2"), _rf("other", _rv(3))),
            _rf("set_prolog_flag", _rs("gc"), _rs("true"))))
]
const _GP_GOALS = _R[_rf("gp$n", _rv(1)) for n in 1:7]
# swipl 10.1.20 at the pin 18168e62 (plan.md section 6; one run of the scratch program with these clauses)
const _GP_SWIPL = String["gp1(pow2) det", "end", "gp2(back_to_initial) det", "end",
    "gp3(same(0)) det", "end",
    "gp4(d(1)) det", "end", "gp5(agree) det", "end", "gp6(pow2) det", "end",
    "gp7(pow2) det", "end"]
# the rows whose kernel answer knowingly differs from swipl's, by the exact answer (empty: G1-D ported the sizes; see the header)
const _GP_KNOWN_DIFF = Dict{String, String}()
# the must-fail arm (white box, a fresh engine): the three sizes sit EXACTLY at their offsets from a power of two, and one word less
# is not one, so `pow2/1` in gp1/gp6/gp7 can answer `other` (a size off by a word, or the old vector lengths, would)
_gp_pow2(p::Int)::Bool = p > 0 && (p & (p - 1)) == 0
const _GP_OFFSETS = ((:local, 12424), (:global, 32), (:trail, -2024))

@testset "G1-D: stack sizes follow nextStackSize; GC counters" begin
    kl = _rlines(_rdb(_GP_CLAUSES), _GP_GOALS)
    @test length(kl) == length(_GP_SWIPL) == 14
    # rows that agreed before G1-D: gp3, gp4, gp5 (lines 5-10 of the 14)
    @test kl[5:10] == _GP_SWIPL[5:10]
    # every row equals swipl's; only a row named in _GP_KNOWN_DIFF may differ, and then by exactly the pinned answer
    for (i, id) in enumerate(("gp1", "gp2", "gp3", "gp4", "gp5", "gp6", "gp7"))
        got = kl[2i - 1]
        want = get(_GP_KNOWN_DIFF, id, _GP_SWIPL[2i - 1])
        @test got == want
    end
    fresh = _rdb(_GP_CLAUSES).ld
    for (which, off) in _GP_OFFSETS
        sz = LK._size_stack(fresh, which)
        @test _gp_pow2(sz + off)
        @test !_gp_pow2(sz + off - 8)
    end
    if !_R_SWIPL
        @info "G1-D DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the pinned table was checked)."
    else
        sl = _rswipl(_GP_CLAUSES, _GP_GOALS)
        @test !isempty(sl)
        @test sl == _GP_SWIPL
    end
end

# G1-D4/D5 (white box, a fresh engine): the global stack's callers test the modelled size `_globalMax` (upstream's `gMax`), and a
# GLOBAL_OVERFLOW grows the stack. `room` is what fits under the model; every row restores what it altered.
@testset "G1-D4: allocGlobalNoShift, _dict_overflow, has_emergency_space, makeMoreStackSpace, ensureGlobalSpace(0)" begin
    ld = _RDB().ld
    top0 = ld.gTop
    room = LK._globalMax(ld) - top0
    @test room > 0
    ep = ld.exception_processing
    # (1) pl-alloc.c:821 `if ( gTop+n > gMax ) return NULL;`: no growth, and no exception arm (the spare is makeMoreStackSpace's)
    ld.exception_processing = true
    @test LK.allocGlobalNoShift(ld, room + 1) == 0
    ld.exception_processing = false
    @test LK.allocGlobalNoShift(ld, room + 1) == 0
    @test ld.gTop == top0
    @test LK.allocGlobalNoShift(ld, room) == top0 + 1
    @test ld.gTop == top0 + room
    ld.gTop = top0
    ld.exception_processing = ep
    # (2) pl-dict.c:382 `gTop+1+arity+2*size > gMax` on the first pass (`gc` true), or G1-GC's forced collection
    @test !LK._dict_overflow(ld, min(room, length(ld.gstack) - ld.gTop), true)
    @test LK._dict_overflow(ld, room + 1, true)
    @test !LK._dict_overflow(ld, room + 1, false)
    gf = ld.gc_force
    ld.gc_force = true
    @test LK._dict_overflow(ld, 0, true)
    ld.gc_force = gf
    # (3) pl-fli.c:4880-4894 `lacking = top + needed - max`: none lacking; lacking == spare refused; lacking < spare taken from it
    s0 = ld.global_spare
    m0 = LK._globalMax(ld)
    @test s0 > 1
    @test LK.has_emergency_space_global(ld, room)
    @test ld.global_spare == s0
    @test !LK.has_emergency_space_global(ld, room + s0)
    @test ld.global_spare == s0
    @test LK.has_emergency_space_global(ld, room + 1)
    @test ld.global_spare == s0 - 1
    @test LK._globalMax(ld) == m0 + 1
    ld.global_spare = s0
    # (5) pl-gc.c:4622-4672: a GLOBAL_OVERFLOW grows the global stack (g = 1), nothing raised
    sz0 = LK._sizeStackP(ld, :global)
    @test LK.makeMoreStackSpace(ld, LK.GLOBAL_OVERFLOW, LK.ALLOW_SHIFT)
    @test LK._sizeStackP(ld, :global) > sz0
    @test ld.exception_term == 0
    # (D5) the kernel's unchecked cells put gTop past the model: a 0-cell request grows the stack past gTop, nothing raised
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop + 10)
    @test ld.gTop > LK._globalMax(ld)
    @test LK.ensureGlobalSpace(ld, 0)
    @test ld.gTop <= LK._globalMax(ld)
    @test ld.exception_term == 0
end

# G1-D4 (Prolog): terms far past the modelled global size (8 rounds kept alive, each 100000 list cells or 20000 shared subterms)
# GROW the stack in copy_term/2 (copy_term_refs), throw/1 (copy_exception's retry), '$factorize_term'/3 (its for(;;)), trie_gen/2
# (trie_gen_raw) and trie_term/2 (unify_trie_term); before G1-D4 each raised resource_error past the one limit or not at all.
# Each goal runs on a FRESH engine (the earlier rows' growths would leave room). Answers FROM swipl 10.1.20 (one run of a scratch
# program with these clauses and the `r/1` driver, 2026-12-11):
# mk(0, []) :- !.   mk(N, [N|T]) :- N1 is N-1, mk(N1, T).
# ct(0, A, A) :- !.   ct(N, A, O) :- length(L, 100000), copy_term(L, C), N1 is N-1, ct(N1, [C|A], O).
# gp8(R) :- ct(8, [], O), O = [C|_], length(C, Len), length(O, K), R = n(K, Len).
# bt(0, A, A) :- !.   bt(N, A, O) :- mk(100000, L), catch(throw(b(L)), b(B), true), N1 is N-1, bt(N1, [B|A], O).
# gp9(R) :- bt(8, [], O), O = [B|_], length(B, Len), length(O, K), R = n(K, Len).
# pr(0, []) :- !.   pr(N, [T,T|R]) :- T = s(N), N1 is N-1, pr(N1, R).
# fz(0, A, A) :- !.   fz(N, A, O) :- pr(20000, L), '$factorize_term'(L, _, S), length(S, K), N1 is N-1, fz(N1, [K|A], O).
# gp10(R) :- fz(8, [], R).
# gp11(R) :- trie_new(T), mk(100000, L), trie_insert(T, k(L)), trie_gen(T, k(K)), length(K, Len), R = len(Len).
# gp12(R) :- trie_new(T), mk(100000, L), trie_insert(T, k(L), v, H), trie_term(H, k(K)), length(K, Len), R = len(Len).
const _GP_BIG_CLAUSES = Tuple{_R, Union{Nothing, _R}}[
    (_rf("mk", _rg(0), _rnil()), _rs("!")),
    (_rf("mk", _rv(1), _rcons(_rv(1), _rv(2))),
        _rconj(_rf("is", _rv(3), _rf("-", _rv(1), _rg(1))), _rf("mk", _rv(3), _rv(2)))),
    # ct: N=1 A=2 O=3 L=4 C=5 N1=6
    (_rf("ct", _rg(0), _rv(1), _rv(1)), _rs("!")),
    (_rf("ct", _rv(1), _rv(2), _rv(3)),
        _rconj(_rf("length", _rv(4), _rg(100000)), _rf("copy_term", _rv(4), _rv(5)),
            _rf("is", _rv(6), _rf("-", _rv(1), _rg(1))),
            _rf("ct", _rv(6), _rcons(_rv(5), _rv(2)), _rv(3)))),
    # gp8: R=1 O=2 C=3 Len=5 K=6
    (_rf("gp8", _rv(1)),
        _rconj(_rf("ct", _rg(8), _rnil(), _rv(2)), _rf("=", _rv(2), _rcons(_rv(3), _rv(4))),
            _rf("length", _rv(3), _rv(5)), _rf("length", _rv(2), _rv(6)),
            _rf("=", _rv(1), _rf("n", _rv(6), _rv(5))))),
    # bt: N=1 A=2 O=3 L=4 B=5 N1=6
    (_rf("bt", _rg(0), _rv(1), _rv(1)), _rs("!")),
    (_rf("bt", _rv(1), _rv(2), _rv(3)),
        _rconj(_rf("mk", _rg(100000), _rv(4)),
            _rf("catch", _rf("throw", _rf("b", _rv(4))), _rf("b", _rv(5)), _rs("true")),
            _rf("is", _rv(6), _rf("-", _rv(1), _rg(1))),
            _rf("bt", _rv(6), _rcons(_rv(5), _rv(2)), _rv(3)))),
    # gp9: R=1 O=2 B=3 Len=5 K=6
    (_rf("gp9", _rv(1)),
        _rconj(_rf("bt", _rg(8), _rnil(), _rv(2)), _rf("=", _rv(2), _rcons(_rv(3), _rv(4))),
            _rf("length", _rv(3), _rv(5)), _rf("length", _rv(2), _rv(6)),
            _rf("=", _rv(1), _rf("n", _rv(6), _rv(5))))),
    # pr: N=1 T=2 R=3 N1=4
    (_rf("pr", _rg(0), _rnil()), _rs("!")),
    (_rf("pr", _rv(1), _rcons(_rv(2), _rcons(_rv(2), _rv(3)))),
        _rconj(_rf("=", _rv(2), _rf("s", _rv(1))),
            _rf("is", _rv(4), _rf("-", _rv(1), _rg(1))),
            _rf("pr", _rv(4), _rv(3)))),
    # fz: N=1 A=2 O=3 L=4 _=5 S=6 K=7 N1=8
    (_rf("fz", _rg(0), _rv(1), _rv(1)), _rs("!")),
    (_rf("fz", _rv(1), _rv(2), _rv(3)),
        _rconj(_rf("pr", _rg(20000), _rv(4)),
            _rf("\$factorize_term", _rv(4), _rv(5), _rv(6)),
            _rf("length", _rv(6), _rv(7)), _rf("is", _rv(8), _rf("-", _rv(1), _rg(1))),
            _rf("fz", _rv(8), _rcons(_rv(7), _rv(2)), _rv(3)))),
    (_rf("gp10", _rv(1)), _rf("fz", _rg(8), _rnil(), _rv(1))),
    # gp11: R=1 T=2 L=3 K=4 Len=5
    (_rf("gp11", _rv(1)),
        _rconj(_rf("trie_new", _rv(2)), _rf("mk", _rg(100000), _rv(3)),
            _rf("trie_insert", _rv(2), _rf("k", _rv(3))),
            _rf("trie_gen", _rv(2), _rf("k", _rv(4))), _rf("length", _rv(4), _rv(5)),
            _rf("=", _rv(1), _rf("len", _rv(5))))),
    # gp12: R=1 T=2 L=3 H=4 K=5 Len=6
    (_rf("gp12", _rv(1)),
        _rconj(_rf("trie_new", _rv(2)), _rf("mk", _rg(100000), _rv(3)),
            _rf("trie_insert", _rv(2), _rf("k", _rv(3)), _rs("v"), _rv(4)),
            _rf("trie_term", _rv(4), _rf("k", _rv(5))), _rf("length", _rv(5), _rv(6)),
            _rf("=", _rv(1), _rf("len", _rv(6)))))
]
const _GP_BIG_GOALS = _R[_rf("gp$n", _rv(1)) for n in 8:12]
const _GP_BIG_SWIPL = String["gp8(n(8,100000)) det", "end", "gp9(n(8,100000)) det", "end",
    "gp10([20000,20000,20000,20000,20000,20000,20000,20000]) det", "end",
    "gp11(len(100000)) det", "end", "gp12(len(100000)) det", "end"]

@testset "G1-D4: copy_term, throw, '\$factorize_term', trie_gen, trie_term grow past the modelled global size" begin
    kl = String[]
    for g in _GP_BIG_GOALS
        append!(kl, _rlines(_rdb(_GP_BIG_CLAUSES), _R[g]))
    end
    @test kl == _GP_BIG_SWIPL
    if _R_SWIPL
        @test _rswipl(_GP_BIG_CLAUSES, _GP_BIG_GOALS) == _GP_BIG_SWIPL
    end
end
