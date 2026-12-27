# ORIGINAL: NEXT3's rows - pl-debug.c's two PRED_IMPLs `pl_prolog_debug` (prolog_debug/1) and `pl_prolog_nodebug` (prolog_nodebug/1) of
# swipl-devel 18168e629eab (the pin, pl-debug.c:416-425): each is `return prolog_debug(A1, true)` / `(A1, false)`, the worker src/pl-debug.jl
# `prolog_debug` that test_misc1_swipl.jl already drives with the flag as an argument. These rows go through the two wrappers, so a wrapper
# that passes the wrong flag, the wrong database or the wrong term is told.
# test/core_lang/test_next3.jl - where swipl 10.1.20 can answer, the expected value is ITS answer (run 2026-12-14, one goal per row,
# `catch(G, error(E, _), write(E))`): prolog_debug(msg_vmi), prolog_nodebug(msg_vmi), prolog_debug("MSG_CUT"), prolog_nodebug("MSG_CUT"),
# prolog_nodebug('^msg_vmi') succeed; prolog_debug(foo) and prolog_nodebug(foo) -> domain_error(debug_topic, foo); an unbound topic (both)
# -> instantiation_error; prolog_nodebug(3) -> type_error(string, 3); prolog_nodebug('') -> domain_error(debug_topic, '').
# swipl cannot show the bits or the level a call sets (GD->debug_topics, GD->debug_level; debugging/1 reads the unrelated `debugging/3` database
# of library(debug)), so those rows are hand-written from pl-debug.c: GD->debug_topics holds the code of a topic (MSG_VMI 10, MSG_CUT 40),
# a number sets the level whatever the flag, `^` inverts the flag, a trailing `*` is a prefix.
# Both are registered, as swipl registers them (`PL_predicates_from_debug` in pl-ext.jl); test_debugpreds_swipl.jl calls them from Prolog.
# Mutation-tested by tools/mutants/NEXT3D.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL - the topics ride the term layer only through the term references and PL_error: src/pl-debug.jl, src/pl-error.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _N3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"The formal of the pending `error(Formal, _)` as text, `nothing` where no exception is pending."
function _n3_error(ld)::Union{Nothing, String}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    return _n3_show(child(lk_answer(ld, ex), 2))
end

"A term as `name(arg,...)` text: symbols by name, ground values by `string`."
function _n3_show(x)::String
    k = kind(x)
    k === SYM && return String(lk_name(x))
    k === GND && return string(lk_value(x))
    k === EXPR || return "?"
    args = String[_n3_show(child(x, i)) for i in 2:nchildren(x)]
    return String(lk_name(child(x, 1))) * "(" * join(args, ",") * ")"
end

"Put `v` into a new term reference: an atom named `v`, a string, an integer, or (any other `how`) leave the variable."
function _n3_ref(::Type{T}, ld, how::Symbol, v) where {T}
    t = LK.PL_new_term_ref(ld)
    if how === :atom
        LK.PL_put_atom(ld, t, lk_sym(T, Symbol(v)))
    elseif how === :string
        LK.PL_put_string_chars(ld, t, Vector{UInt8}(v))
    elseif how === :int
        LK.PL_put_integer(ld, t, v)
    end
    return t
end

"`f(ld, ref, 1, ctx)` (one of the two wrappers) on a topic of the kind `how` holding `v`: `(result, formal text or nothing)`; the exception is cleared."
function _n3_call(f, ::Type{T}, ld, how::Symbol, v) where {T}
    LK.PL_clear_exception(ld)
    ctx = LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    rc = f(ld, _n3_ref(T, ld, how, v), 1, ctx)
    @test rc === LK.FTRUE || rc === LK.FFALSE
    err = _n3_error(ld)
    LK.PL_clear_exception(ld)
    return (rc === LK.FTRUE, err)
end

"The codes whose bit is set in the database `gd`, as a sorted vector."
_n3_codes(gd)::Vector{Int} = Int[c for c in gd.debug_topics]                   # a BitSet iterates in order

function _n3_engine(::Type{T}) where {T}
    gd = LK.setupProlog(T)
    gd.halt_exit = false
    ld = LK.PL_local_data{T}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

@testset "NEXT3: pl_prolog_debug switches a topic on, pl_prolog_nodebug switches it off" begin
    gd, ld = _n3_engine(_N3)
    on(how, v) = _n3_call(LK.pl_prolog_debug1_va, _N3, ld, how, v)
    off(how, v) = _n3_call(LK.pl_prolog_nodebug1_va, _N3, ld, how, v)
    @test on(:atom, "msg_vmi") === (true, nothing)                         # swipl: prolog_debug(msg_vmi) succeeds
    @test _n3_codes(gd) == [10]                                              # MSG_VMI is code 10 (pl-debug.h)
    @test off(:atom, "msg_vmi") === (true, nothing)                        # swipl: prolog_nodebug(msg_vmi) succeeds
    @test isempty(_n3_codes(gd))
    @test off(:atom, "msg_cut") === (true, nothing)                        # switching off what was never on: succeeds, bit stays clear
    @test isempty(_n3_codes(gd))
    @test on(:string, "MSG_CUT") === (true, nothing)                       # swipl: prolog_debug("MSG_CUT") succeeds; a string is a topic
    @test _n3_codes(gd) == [40]
    @test on(:atom, "msg_vmi") === (true, nothing)
    @test _n3_codes(gd) == [10, 40]                                          # the two topics are independent bits
    @test off(:string, "MSG_CUT") === (true, nothing)                      # swipl: prolog_nodebug("MSG_CUT") succeeds
    @test _n3_codes(gd) == [10]
    @test gd.debug_level == 0                                                # a topic name never sets the level
end

@testset "NEXT3: the inverted flag (^), the prefix (*) and the numbers go through the flag of the wrapper" begin
    gd, ld = _n3_engine(_N3)
    on(how, v) = _n3_call(LK.pl_prolog_debug1_va, _N3, ld, how, v)
    off(how, v) = _n3_call(LK.pl_prolog_nodebug1_va, _N3, ld, how, v)
    @test off(:atom, "^msg_vmi") === (true, nothing)                       # swipl: prolog_nodebug('^msg_vmi') succeeds; false inverted: set
    @test _n3_codes(gd) == [10]
    @test on(:atom, "^msg_vmi") === (true, nothing)                        # true inverted: cleared
    @test isempty(_n3_codes(gd))
    msg = sort(unique(c for (c, n) in LK._DEBUG_TOPICS if startswith(n, "MSG_")))
    @test length(msg) > 100                                                   # both sides of the comparison below non-empty
    @test on(:atom, "MSG_*") === (true, nothing)
    @test _n3_codes(gd) == msg
    @test off(:atom, "MSG_*") === (true, nothing)                         # the same prefix, the other wrapper: every bit cleared
    @test isempty(_n3_codes(gd))
    @test on(:atom, "5") === (true, nothing) && gd.debug_level == 5          # a number is a level
    @test off(:atom, "3") === (true, nothing) && gd.debug_level == 3         # ... whatever the flag: nodebug sets it too
    @test off(:atom, "-5") === (true, nothing) && gd.debug_level == -5
    @test isempty(_n3_codes(gd))                                              # a level sets no bit
end

@testset "NEXT3: an unknown topic, a wrong type, an unbound topic: the same error from both wrappers, the state untouched" begin
    gd, ld = _n3_engine(_N3)
    for f in (LK.pl_prolog_debug1_va, LK.pl_prolog_nodebug1_va)
        c(how, v) = _n3_call(f, _N3, ld, how, v)
        @test c(:atom, "foo") === (false, "domain_error(debug_topic,foo)")  # swipl: domain_error(debug_topic, foo), both predicates
        @test c(:string, "foo") === (false, "domain_error(debug_topic,foo)")
        @test c(:atom, "") === (false, "domain_error(debug_topic,)")        # swipl: domain_error(debug_topic, '')
        @test c(:atom, "7x") === (false, "domain_error(debug_topic,7x)")
        @test c(:int, 3) === (false, "type_error(string,3)")                 # swipl: prolog_nodebug(3) -> type_error(string, 3)
        @test c(:var, nothing) === (false, "instantiation_error")           # swipl: both -> instantiation_error
        @test gd.debug_level == 0 && isempty(_n3_codes(gd))
    end
end

@testset "NEXT3: the wrappers work on the database of the engine they are given, not on another" begin
    gda, lda = _n3_engine(_N3)
    gdb, ldb = _n3_engine(_N3)
    on(ld, v) = _n3_call(LK.pl_prolog_debug1_va, _N3, ld, :atom, v)
    off(ld, v) = _n3_call(LK.pl_prolog_nodebug1_va, _N3, ld, :atom, v)
    @test on(lda, "MSG_CUT") === (true, nothing)
    @test _n3_codes(gda) == [40]
    @test isempty(gdb.debug_topics) && gdb.debug_level == 0                 # the other database is not touched
    @test off(ldb, "MSG_VMI") === (true, nothing)
    @test _n3_codes(gda) == [40] && isempty(_n3_codes(gdb))
    @test off(lda, "MSG_CUT") === (true, nothing)
    @test isempty(_n3_codes(gda))
    # each wrapper agrees with the worker it calls (the flag fixed by the predicate)
    @test LK.prolog_debug(lda, _n3_ref(_N3, lda, :atom, "MSG_CUT"), true) === LK.FTRUE &&
        _n3_codes(gda) == [40]
    @test off(lda, "MSG_CUT") === (true, nothing) && isempty(_n3_codes(gda))
end

@testset "NEXT3: PL_predicates_from_debug is pl-debug.c's table (BeginPredDefs(debug), pl-debug.c:443-446), registered once" begin
    t = LK.PL_predicates_from_debug
    @test length(t) == 2
    @test (t[1].predicate_name, t[1].arity, t[1].function_, t[1].flags) ==
        ("prolog_debug", 1, LK.pl_prolog_debug1_va, LK.PL_FA_VARARGS)
    @test (t[2].predicate_name, t[2].arity, t[2].function_, t[2].flags) ==
        ("prolog_nodebug", 1, LK.pl_prolog_nodebug1_va, LK.PL_FA_VARARGS)
    @test length(LK._PRED_TABLES) > 10                                        # the registered tables are there to be compared with
    @test count(x -> x === t, LK._PRED_TABLES) == 1
end
