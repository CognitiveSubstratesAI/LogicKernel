# ORIGINAL: LK-ONLY — S13PIN8: lines of C that changed between 18168e629eab and af9e2e7e and were not in our code.
# allow-new-artifact: S13PIN8, the rows of the lines it added
# test/core_lang/test_s13pin8_swipl.jl
#   * pl-vmi.c B_UNIFY_VV: with occurs_check false the two variables are unified in place first. test_s13pin8_swipl.pl holds the rows
#     t<N>(R); the values below are swipl 11.1.0's for that file. A row fails when the first unification runs under another flag (t4,
#     t5), does not see a goal to wake (t3) or takes a failure for success (t2, t7).
#   * pl-gc.c setStartOfVMI and walk_and_mark: `H_SMALLINTW` is a head constant for both walks. No swipl value: the instruction is not
#     executed where a word is one code, so the row reads the walk itself.
# Written without a run: the first run is the gate's.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P8 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_p8s(x) = lk_sym(_P8, Symbol(x))

"The term `t` as canonical text, a variable as `_`."
function _p8_text(t::_P8)::String
    k = kind(t)
    k === VAR && return "_"
    k === SYM && return is_nil(t) ? "[]" : sym_text(t)
    k === GND && return string(lk_value(t))
    return sym_text(child(t, 1)) * "(" *
           join([_p8_text(child(t, i)) for i in 2:nchildren(t)], ",") * ")"
end

"The answers of `name(R)`, as text; `exception` ends the list."
function _p8_row(gd, ld, name::String)::Vector{String}
    proc = LK.isCurrentProcedure(sym_key(_p8s(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return String["undefined"]
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_P8, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    try
        for _ in 1:10
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(sols, _p8_text(only(lk_answers(ld, (a:a)...))))
                rc == LK.PL_S_LAST && break
            else
                rc == LK.PL_S_EXCEPTION && push!(sols, "exception")
                break
            end
        end
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
    return sols
end

# swipl 11.1.0: findall(R, t<N>(R), L) for test_s13pin8_swipl.pl
const _P8_ROWS = [
    "t1" => ["cyclic"], "t2" => ["no"], "t3" => ["woken(1)"], "t4" => ["no"],
    "t5" => ["occurs_check"], "t6" => ["r(a,b)"], "t7" => ["unbound"]
]

@testset "S13PIN8 unify: the body unification of two variables, under each occurs_check" begin
    gd = LK.PL_global_data{_P8}()
    ld = LK.PL_local_data{_P8}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13pin8_swipl.pl"))
    @test st === :ok

    # the clause under test is the instruction under test
    uv = LK.isCurrentProcedure(sym_key(_p8s("uv")), 2, LK.MODULE_user(gd))
    @test uv !== nothing &&
        LK.B_UNIFY_VV in uv.definition.impl_clauses.first_clause.clause.codes

    for (name, answers) in _P8_ROWS
        @testset "$name" begin
            @test _p8_row(gd, ld, name) == answers
        end
    end
end

@testset "S13PIN8 walk: H_SMALLINTW is a head constant" begin
    gd = LK.PL_global_data{_P8}()
    base = 100
    first_arg = LK.argFrameP(base, 0)
    for (op, args) in ((LK.H_SMALLINTW, 1), (LK.H_SMALLINT, 1), (LK.H_VOID, 1))
        codes = if op == LK.H_VOID
            LK.code[op, LK.I_EXITFACT]
        else
            LK.code[op, LK.code(LK.consInt(5)), LK.I_EXITFACT]
        end
        vm = LK.vm_state()
        vm.pc = length(codes) + 1                       # inside the last instruction
        vm.argp = first_arg
        LK.gc_walk_start_of_vmi!(gd, vm, codes, base)
        @test vm.pc_start_vmi == length(codes)
        @test vm.argp == first_arg + args               # one argument read
    end
end
