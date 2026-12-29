# ORIGINAL: G1-E's own rows (GCPLAN1, evidence/G1E/handoff.md): the room the stacks' spares and `statistics/2` measure
# (pl-alloc.c enableSpareStack, pl-setup.c trim_stack and set_stack_limit, pl-incl.h roomStack) against swipl 10.1.20 at the
# pin 18168e62. Written edit-only: the first measured run decides every row.
#   * w1-w13 (white box, a FRESH engine each): the global stack's callers (allocGlobalNoShift, has_emergency_space_global,
#     _dict_overflow, ensureGlobalSpace) test the modelled room `_globalMax(ld) - gTop`; the spares are released and
#     reserved again by that room (global) and `_trailMax(ld) - length(trail)` (trail), not by the stack limit; `_room_stack`
#     is `size - used` per stack; `_stacks_size` is set_stack_limit's sum of the three sizes.
#   * o1-o13 (Prolog, a FRESH kernel engine and a FRESH swipl process per row): the clauses and pins are
#     evidence/G1E/oracle_rows.pl.txt and oracle_rows.txt (swipl 10.1.20, each row run twice, identical). Differences to
#     the plan: o3 (2 MB, a 20000 pairs dict) answers v(7), not resource_error; o4 answers same(0,0), not grew; the rows are
#     library-free (`mk/2` and `pairs/2` for numlist and findall).
#   * `_GE_KNOWN_DIFF` is EMPTY: a row whose kernel answer differs gets its exact answer pinned there with the reason (the
#     rule for tests that knowingly differ), never a loosened comparison. o2 needs the kernel's collector to drop a void
#     list; o4 compares `global_shifts` (`grow_stacks!` ticks it when the modelled size changes).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — built on the term layer; every term type, per file: src/pl-alloc.jl, src/pl-setup.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"A fresh engine's local data (every white-box row starts from one)."
_ge_ld() = _RDB().ld

"Set the trail's modelled size so that `_trailMax(ld) - length(ld.trail) == room`."
function _ge_trail_room!(ld, room::Int)::Nothing
    ld.trail_size = length(ld.trail) + room + 1 + ld.trail_spare - LK.STACK_NALLOC_SLACK
    @assert LK._trailMax(ld) - length(ld.trail) == room
    return nothing
end

"Put `gTop` so that `_globalMax(ld) - gTop == room` (the spare as it is now)."
function _ge_global_room!(ld, room::Int)::Nothing
    ld.gTop = LK._globalMax(ld) - room
    @assert LK._globalMax(ld) - ld.gTop == room
    return nothing
end

@testset "G1-E w1-w2: allocGlobalNoShift takes only what the model holds" begin
    ld = _ge_ld()
    top0 = ld.gTop
    room = LK._globalMax(ld) - top0
    @test room > 0
    size0 = ld.global_size
    @test LK.allocGlobalNoShift(ld, room) == top0 + 1               # w1
    @test ld.global_size == size0
    @test ld.gTop == top0 + room
    ld = _ge_ld()                                                    # w2
    top0 = ld.gTop
    room = LK._globalMax(ld) - top0
    size0 = ld.global_size
    shifts0 = ld.shift_status.global_shifts
    for processing in (false, true)
        ld.exception_processing = processing
        @test LK.allocGlobalNoShift(ld, room + 1) == 0
        @test ld.global_size == size0
        @test ld.shift_status.global_shifts == shifts0
        @test ld.exception_term == 0
        @test ld.gTop == top0
    end
end

@testset "G1-E w3-w5: has_emergency_space_global lends from the spare" begin
    ld = _ge_ld()                                                    # w3
    room = LK._globalMax(ld) - ld.gTop
    s0 = ld.global_spare
    @test s0 > 1
    @test LK.has_emergency_space_global(ld, room)
    @test ld.global_spare == s0
    ld = _ge_ld()                                                    # w4
    room = LK._globalMax(ld) - ld.gTop
    s0 = ld.global_spare
    m0 = LK._globalMax(ld)
    @test LK.has_emergency_space_global(ld, room + 1)
    @test ld.global_spare == s0 - 1
    @test LK._globalMax(ld) == m0 + 1
    ld = _ge_ld()                                                    # w5
    room = LK._globalMax(ld) - ld.gTop
    s0 = ld.global_spare
    @test !LK.has_emergency_space_global(ld, room + s0)
    @test ld.global_spare == s0
end

@testset "G1-E w6: _dict_overflow" begin
    ld = _ge_ld()
    room = LK._globalMax(ld) - ld.gTop
    # the vector may be shorter than the modelled size: room in both (hasStackSpace)
    @test !LK._dict_overflow(ld, min(room, length(ld.gstack) - ld.gTop), true)
    @test LK._dict_overflow(ld, room + 1, true)
    @test !LK._dict_overflow(ld, room + 1, false)
    ld.gc_force = true
    @test LK._dict_overflow(ld, room, true)
    @test !LK._dict_overflow(ld, room, false)
end

@testset "G1-E w7: ensureGlobalSpace grows past an overshoot" begin
    ld = _ge_ld()
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop + 10)
    @test ld.gTop > LK._globalMax(ld)
    @test !LK.hasStackSpace(ld, 0)
    size0 = LK._sizeStackP(ld, :global)
    @test LK.ensureGlobalSpace(ld, 0)
    @test LK._sizeStackP(ld, :global) > size0
    @test ld.exception_term == 0
end

@testset "G1-E w8: ensureGlobalSpace raises when the limit refuses the growth" begin
    ld = _ge_ld()
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop + 10)
    @test ld.gTop > LK._globalMax(ld)
    size0 = LK._sizeStackP(ld, :global)
    ld.stacks_limit = 1
    @test !LK.ensureGlobalSpace(ld, 0)
    @test ld.exception_term != 0
    @test LK._sizeStackP(ld, :global) == size0
    LK.PL_clear_exception(ld)
    @test ld.exception_term == 0
end

@testset "G1-E w9: enableSpareStack releases by the modelled room" begin
    ld = _ge_ld()                                                    # global
    def = ld.global_def_spare
    @test ld.global_spare == def
    @test !LK.enableSpareStack_global!(ld, false)                    # room large
    @test ld.global_spare == def
    _ge_global_room!(ld, def)                                        # room == def_spare
    @test !LK.enableSpareStack_global!(ld, false)
    @test ld.global_spare == def
    m0 = LK._globalMax(ld)
    ld.gTop = m0 - (def - 1)                                         # room def_spare - 1
    @test LK.enableSpareStack_global!(ld, false)
    @test ld.global_spare == 0
    @test LK._globalMax(ld) == m0 + def
    ld = _ge_ld()
    @test LK.enableSpareStack_global!(ld, true)                      # always, room large
    @test ld.global_spare == 0
    ld = _ge_ld()                                                    # trail
    def = ld.trail_def_spare
    @test ld.trail_spare == def
    _ge_trail_room!(ld, def)
    @test !LK.enableSpareStack_trail!(ld, false)
    @test ld.trail_spare == def
    _ge_trail_room!(ld, def - 1)
    @test LK.enableSpareStack_trail!(ld, false)
    @test ld.trail_spare == 0
    ld = _ge_ld()
    @test LK.enableSpareStack_trail!(ld, true)
    @test ld.trail_spare == 0
end

@testset "G1-E w10: trim_stack_global! reserves as far as the room allows" begin
    for (room, want) in ((100_000, 512), (5, 5), (0, 0), (-3, 0))
        ld = _ge_ld()
        ld.global_spare = 0
        @test ld.global_def_spare == 512
        _ge_global_room!(ld, room)
        LK.trim_stack_global!(ld)
        @test ld.global_spare == want
    end
end

@testset "G1-E w11: trim_stack_trail! reserves as far as the room allows" begin
    for (room, want) in ((100_000, 256), (5, 5), (0, 0), (-3, 0))
        ld = _ge_ld()
        ld.trail_spare = 0
        @test ld.trail_def_spare == 256
        _ge_trail_room!(ld, room)
        LK.trim_stack_trail!(ld)
        @test ld.trail_spare == want
    end
end

@testset "G1-E w12-w13: _room_stack is size - used; _stacks_size is their sum" begin
    ld = _ge_ld()
    for which in (:global, :local, :trail)
        @test LK._room_stack(ld, which) + LK._used_stack(ld, which) ==
            LK._size_stack(ld, which)
        @test LK._room_stack(ld, which) > 0
    end
    @test LK._stacks_size(ld) ==
        sum(LK._size_stack(ld, w) for w in (:global, :local, :trail))
    LK.allocGlobalCells!(ld, LK._globalMax(ld) - ld.gTop + 10)       # w12: past the model
    @test ld.gTop > LK._globalMax(ld)
    @test LK._room_stack(ld, :global) == 0
    @test LK._stacks_size(ld) ==
        sum(LK._size_stack(ld, w) for w in (:global, :local, :trail))
end

# The Prolog rows (clauses as evidence/G1E/oracle_rows.pl.txt):
# mk(0, []) :- !.   mk(N, [N|T]) :- N1 is N-1, mk(N1, T).
# pairs([], []).   pairs([K|Ks], [K-K|Ps]) :- pairs(Ks, Ps).
# o1(R) :- set_prolog_flag(stack_limit, 2000000), mk(50000, L), length(L, N), R = n(N).
# o2(R) :- set_prolog_flag(stack_limit, 2000000), mk(1000000, _), R = done.
# o3(R) :- set_prolog_flag(stack_limit, 2000000), mk(20000, L), pairs(L, Ps),
#          dict_pairs(D, t, Ps), get_dict(7, D, V), R = v(V).
# o4(R) :- statistics(global_shifts, S0), mk(60000, _), statistics(global_shifts, S1),
#          ( S1 > S0 -> R = grew ; R = same(S0, S1) ).
# o5(R) :- set_prolog_flag(stack_limit, 8000000), mk(60000, L), pairs(L, Ps),
#          dict_pairs(D, t, Ps), get_dict(7, D, V), R = v(V).
# o6(R) :- set_prolog_flag(stack_limit, 2000000), mk(500000, L), length(L, N), R = n(N).
# o7(R) :- set_prolog_flag(stack_limit, 100000), current_prolog_flag(stack_limit, X),
#          R = x(X).
# o8(R) :- statistics(global_stack, [U, F]), statistics(global, S),
#          ( U+F =:= S -> R = sum ; R = other(U, F, S) ).
# o9 / o10: the same with trail and trail, local_stack and local.
# o11(R) :- set_prolog_flag(stack_limit, 60000), current_prolog_flag(stack_limit, X),
#           R = x(X).
# o12(R) :- set_prolog_flag(stack_limit, 90000), current_prolog_flag(stack_limit, X),
#           R = x(X).
# o13(R) :- statistics(local, L), statistics(global, G), statistics(trail, T), S is L+G+T,
#           set_prolog_flag(stack_limit, S), current_prolog_flag(stack_limit, X),
#           ( X =:= S -> R = same ; R = x(X, S) ).
_ge_stat(key::String, r::_R) = _rf("statistics", _rs(key), r)
"`( Cond -> R = Yes ; R = No )`"
_ge_if(c::_R, r::_R, yes::_R, no::_R) =
    _rf(";", _rf("->", c, _rf("=", r, yes)), _rf("=", r, no))
_ge_limit(n::Int) = _rf("set_prolog_flag", _rs("stack_limit"), _rg(n))
# R=1 U=2 F=3 S=4
"`statistics(Key, [U, F]), statistics(Whole, S), ( U+F =:= S -> R = sum ; R = other(..) )`"
_ge_sum_body(key::String, whole::String)::_R = _rconj(
    _ge_stat(key, _rlist(_rv(2), _rv(3))), _ge_stat(whole, _rv(4)),
    _ge_if(_rf("=:=", _rf("+", _rv(2), _rv(3)), _rv(4)), _rv(1), _rs("sum"),
        _rf("other", _rv(2), _rv(3), _rv(4))))
"`set_prolog_flag(stack_limit, N), current_prolog_flag(stack_limit, X), R = x(X)`"
_ge_flag_body(n::Int) = _rconj(_ge_limit(n),
    _rf("current_prolog_flag", _rs("stack_limit"), _rv(2)),
    _rf("=", _rv(1), _rf("x", _rv(2))))
# R=1 L=2 Ps=3 D=4 V=5
"`set_prolog_flag(stack_limit, N), mk(M, L), pairs(L, Ps), dict_pairs(D, t, Ps), ...`"
_ge_dict_body(n::Int, m::Int) = _rconj(_ge_limit(n), _rf("mk", _rg(m), _rv(2)),
    _rf("pairs", _rv(2), _rv(3)), _rf("dict_pairs", _rv(4), _rs("t"), _rv(3)),
    _rf("get_dict", _rg(7), _rv(4), _rv(5)), _rf("=", _rv(1), _rf("v", _rv(5))))
# R=1 L=2 N=3
_ge_len_body(n::Int, m::Int) = _rconj(_ge_limit(n), _rf("mk", _rg(m), _rv(2)),
    _rf("length", _rv(2), _rv(3)), _rf("=", _rv(1), _rf("n", _rv(3))))

"The head `oN(R)` with `body`."
_ge_row(n::Int, body::_R) = (_rf("o$n", _rv(1)), body)
const _GE_CLAUSES = Tuple{_R, Union{Nothing, _R}}[
    (_rf("mk", _rg(0), _rnil()), _rs("!")),
    (_rf("mk", _rv(1), _rcons(_rv(1), _rv(2))),
        _rconj(_rf("is", _rv(3), _rf("-", _rv(1), _rg(1))), _rf("mk", _rv(3), _rv(2)))),
    (_rf("pairs", _rnil(), _rnil()), nothing),
    (_rf("pairs", _rcons(_rv(1), _rv(2)), _rcons(_rf("-", _rv(1), _rv(1)), _rv(3))),
        _rf("pairs", _rv(2), _rv(3))),
    _ge_row(1, _ge_len_body(2_000_000, 50_000)),
    _ge_row(
        2,
        _rconj(_ge_limit(2_000_000), _rf("mk", _rg(1_000_000), _rv(2)),
            _rf("=", _rv(1), _rs("done")))
    ),
    _ge_row(3, _ge_dict_body(2_000_000, 20_000)),
    # o4: S0=2 S1=3
    _ge_row(
        4,
        _rconj(_ge_stat("global_shifts", _rv(2)), _rf("mk", _rg(60_000), _rv(4)),
            _ge_stat("global_shifts", _rv(3)),
            _ge_if(_rf(">", _rv(3), _rv(2)), _rv(1), _rs("grew"),
                _rf("same", _rv(2), _rv(3))))
    ),
    _ge_row(5, _ge_dict_body(8_000_000, 60_000)),
    _ge_row(6, _ge_len_body(2_000_000, 500_000)),
    _ge_row(7, _ge_flag_body(100_000)),
    _ge_row(8, _ge_sum_body("global_stack", "global")),
    _ge_row(9, _ge_sum_body("trail", "trail")),
    _ge_row(10, _ge_sum_body("local_stack", "local")),
    _ge_row(11, _ge_flag_body(60_000)),
    _ge_row(12, _ge_flag_body(90_000)),
    # o13: R=1 L=2 G=3 T=4 S=5 X=6
    _ge_row(
        13,
        _rconj(_ge_stat("local", _rv(2)), _ge_stat("global", _rv(3)),
            _ge_stat("trail", _rv(4)),
            _rf("is", _rv(5), _rf("+", _rf("+", _rv(2), _rv(3)), _rv(4))),
            _rf("set_prolog_flag", _rs("stack_limit"), _rv(5)),
            _rf("current_prolog_flag", _rs("stack_limit"), _rv(6)),
            _ge_if(
                _rf("=:=", _rv(6), _rv(5)), _rv(1), _rs("same"), _rf("x", _rv(6), _rv(5))
            ))
    )
]
const _GE_GOALS = _R[_rf("o$n", _rv(1)) for n in 1:13]
_ge_pin(s::String) = String[s, "end"]
# swipl 11.1.0 (af9e2e7e), a fresh process per row; o2 and o4 were `done` and `same(0,0)` at 10.1.20 (evidence/G1E/oracle_rows.txt)
const _GE_SWIPL = Vector{String}[
    _ge_pin("o1(n(50000)) det"),
    _ge_pin("exception(resource_error(stack)) det"), _ge_pin("o3(v(7)) det"),
    _ge_pin("o4(grew) det"), _ge_pin("o5(v(7)) det"),
    _ge_pin("exception(resource_error(stack)) det"), _ge_pin("o7(x(100000)) det"),
    _ge_pin("o8(sum) det"), _ge_pin("o9(sum) det"), _ge_pin("o10(sum) det"),
    _ge_pin("exception(permission_error(limit,stacks,60000)) det"),
    _ge_pin("o12(x(90000)) det"), _ge_pin("o13(same) det")
]
# the rows whose kernel answer knowingly differs from swipl's, by the exact answer (empty)
const _GE_KNOWN_DIFF = Dict{String, Vector{String}}()

@testset "G1-E o1-o13: the stack limit, the room and the sizes (fresh engine per row)" begin
    @test length(_GE_GOALS) == length(_GE_SWIPL) == 13
    for (i, g) in enumerate(_GE_GOALS)
        id = "o$i"
        want = get(_GE_KNOWN_DIFF, id, _GE_SWIPL[i])
        @test _rlines(_rdb(_GE_CLAUSES), _R[g]) == want
    end
    if !_R_SWIPL
        @info "G1-E DIFFERENTIAL NOT RUN LIVE: no `swipl` on PATH (the pinned table was checked)."
    else
        for (i, g) in enumerate(_GE_GOALS)
            sl = _rswipl(_GE_CLAUSES, _R[g])
            @test !isempty(sl)
            @test sl == _GE_SWIPL[i]
        end
    end
end
