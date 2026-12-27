# ORIGINAL: a differential of open_null_stream/1 (pl-file.c) against swipl at the pin; no swipl-devel counterpart.
# test/files/test_nullstream_swipl.jl — the pattern of test_expand_user_swipl.jl: test_nullstream_swipl.pl holds the rows `tN(R)`; the kernel
# consults it and runs every row once, in order, and its lines are compared with `_NS_EXPECTED`, swipl 10.1.20-1-g18168e629's own
# (`LC_ALL=C swipl -q`). With `swipl` on PATH the same program is run live too.
# UNVERIFIED on the kernel: gate decides
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _NST = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _NS_PL = joinpath(@__DIR__, "test_nullstream_swipl.pl")
const _NS_ROWS = 9

# the answer printed as `write_term(T, [quoted(false), ignore_ops(true)])` prints it
function _ns_pr(t)::String
    k = kind(t)
    if k === SYM
        return is_nil(t) ? "[]" : sym_text(t)
    elseif k === GND
        return string(lk_value(t))
    elseif k === VAR
        return "_"
    end
    return _ns_pr(child(t, 1)) * "(" *
           join([_ns_pr(child(t, i)) for i in 2:nchildren(t)], ",") * ")"
end

# the row `name`/1 on the loaded program: its first answer printed, `none` / `exception` when it has none / raises
function _ns_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_NST, Symbol(name))), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "$name undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_NST, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    out = "$name none"
    try
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            out = "$name " * _ns_pr(lk_answers(ld, a)[1])
        elseif rc == LK.PL_S_EXCEPTION
            out = "$name exception"
        end
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
    return out
end

const _NS_EXPECTED = String[
    "t1 -(2,3)",
    "t2 utf8",
    "t3 write",
    "t4 false",
    "t5 -(read,stream)",
    "t6 uninstantiation_error(foo)",
    "t7 10",
    "t8 sought",
    "t9 stream"
]

@testset "open_null_stream/1 as swipl's (t1-t9)" begin
    gd = LK.PL_global_data{_NST}()
    ld = LK.PL_local_data{_NST}(gd)
    st, _ = LK.load_file!(gd, ld, _NS_PL)
    @test st === :ok
    got = String[_ns_row(gd, ld, "t$i") for i in 1:_NS_ROWS]
    @test length(got) == length(_NS_EXPECTED) == _NS_ROWS
    for i in eachindex(got)
        @test (i, got[i]) == (i, _NS_EXPECTED[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "open_null_stream DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the pinned lines were checked)."
    else
        drv = raw"""
pr(T) :- write_term(T, [quoted(false), ignore_ops(true)]).
run(N) :- atom_concat(t, N, Name), G =.. [Name, R], format("~w ", [Name]),
( catch(findall(R, G, Rs), _, Rs = [exception]) -> true ; Rs = [none] ),
forall(member(X, Rs), (pr(X), write(' '))), nl.
"""
        live = mktempdir() do d
            f = joinpath(d, "drv.pl")
            write(
                f,
                drv *
                ":- initialization((consult('$(_NS_PL)'), forall(between(1, $(_NS_ROWS), N), run(N)), halt)).\n"
            )
            read(pipeline(`$swipl -q $f`; stdin=devnull, stderr=devnull), String)
        end
        @test String[rstrip(l) for l in split(chomp(live), '\n'; keepempty=false)] ==
            _NS_EXPECTED
    end
end
