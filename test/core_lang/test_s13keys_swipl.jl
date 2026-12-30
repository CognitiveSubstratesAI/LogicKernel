# ORIGINAL: S13KEYS - the keys inside a predicate (statistics/2, prolog flags, the property predicates) are answered from the counter or the
# field the C reads, against swipl 11.1.0 (af9e2e7e). Each test_s13keys_<table>.pl is consulted by the kernel, every one in a new database; each
# row's answer is compared with swipl's, captured in the .out beside it (`swipl -q -f none -F none -g "go,halt" test_s13keys_<table>.pl`).
# The oracle on the path may be 10.1.20 still: no live comparison.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _KY = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_kys(x) = lk_sym(_KY, Symbol(x))

# the single answer of `name/1` of `user`, as text
function _ky_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_kys(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_KY, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    out = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        t = only(lk_answers(ld, (a:a)...))
        kind(t) === SYM ? sym_text(t) : "not an atom"
    elseif rc == LK.PL_S_EXCEPTION
        "exception"
    else
        "failed"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

function _ky_table(table::String, rows::Int)
    gd = LK.PL_global_data{_KY}()
    ld = LK.PL_local_data{_KY}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13keys_$table.pl"))
    @test st === :ok
    expected = readlines(joinpath(@__DIR__, "test_s13keys_$table.out"))
    @test length(expected) == rows
    for line in expected
        name, answer = split(line, ' '; limit=2)
        @test "$name $(_ky_row(gd, ld, String(name)))" == "$name $answer"
    end
    # as swipl does at its halt: the next term type's database gives the same names again, and t_open_create leaves a file without permissions
    LK.RemoveTemporaryFiles(gd)
    return gd
end

@testset "statistics/2: the counters go up and down where swipl's do" begin
    gd = _ky_table("stat", 24)
    # the predicates are the definitions: those of the modules and the instances of thread-local ones
    @test (@atomic gd.modules.gc_sync.statistics_predicates) >=
        sum(m -> (@atomic m.definitions), gd.modules; init=0)
end

@testset "'\$get_clause_attribute'/3 and the keys of set_stream/2: value, wrong value, effect" begin
    _ky_table("sset", 37)
end

@testset "an undefined predicate asks the exception hook again: last call, pending signal, debugger" begin
    _ky_table("undef", 6)
end

@testset "the properties and options of threads, engines, queues and mutexes" begin
    _ky_table("thr", 30)
end

@testset "operator types, source file properties, zip options and entries, blob types" begin
    _ky_table("misc", 21)
end

@testset "the options of open/4, close/2, write_term/2, read_term/2 and the directives of format/2" begin
    _ky_table("io", 32)
end

@testset "the setters of the Prolog flags: every value, a wrong atom, a wrong type, an unbound value" begin
    _ky_table("flags", 20)
end
