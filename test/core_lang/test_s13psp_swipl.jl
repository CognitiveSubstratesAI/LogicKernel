# ORIGINAL: a module's program space (pl-comp.c compileClause, pl-proc.c, pl-modul.c set_module) against swipl 11.1.0.
# test_s13psp_swipl.pl is consulted by the kernel; every row's answer is compared with swipl's, captured in
# test_s13psp_swipl.out (`swipl -q -f none -F none -g "go,halt" test_s13psp_swipl.pl`). The rows run in order. Byte
# counts are compared by relations only: a structure's size and a clause's code are each system's own.
# The testsets after it are white-box, for the sites no Prolog row reaches.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(x) = lk_sym(_TL, Symbol(x))

function _consult(text::String)
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    f = joinpath(mktempdir(), "p.pl")
    write(f, text)
    st, _ = LK.load_file!(gd, ld, f)
    return gd, ld, st, f
end

# the single answer of `name/1` of `user`, as text
function _row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_tls(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_TL, LK.fresh_var_keys!(1)), pvm)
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

@testset "program space == swipl, through a program" begin
    expected = readlines(joinpath(@__DIR__, "test_s13psp_swipl.out"))
    @test length(expected) == 11
    gd, ld, st, _ = _consult(read(joinpath(@__DIR__, "test_s13psp_swipl.pl"), String))
    @test st === :ok
    for line in expected
        name, answer = split(line, ' '; limit=2)
        @test "$name $(_row(gd, ld, String(name)))" == "$name $answer"
    end
end

# WHITE BOX. swipl 10.1.20 answers, for `user`'s program_size over a consulted file of facts rc(1), rc(2), rc(3)
# (each 112 bytes): 5984, then 5872 after the file is rewritten to rc(1) and consulted again (-1 clause: two erased,
# the newly compiled rc(1) counted and dropped), 5984 for the same file again (+1), 6208 for rc(1), rc(2) (+2).
@testset "a consulted file's clauses count; a reconsult counts as swipl's does (pl-srcfile.c)" begin
    gd, ld, st, f = _consult("rc(1).\nrc(2).\nrc(3).\n")
    @test st === :ok
    m = LK.MODULE_user(gd)
    clause = 8 * (LK.sizeofClause(3) + LK.SIZEOF_CREF_CLAUSE)
    function reload(text)
        before = m.code_size
        write(f, text)
        @test LK.load_file!(gd, ld, f)[1] === :ok
        return m.code_size - before
    end
    @test reload("rc(1).\n") == -clause
    @test reload("rc(1).\n") == clause
    @test reload("rc(1).\nrc(2).\n") == 2 * clause
end

# pl-proc.c destroyDefinition: the definition's size and, through removeClausesPredicate, its clauses'
@testset "destroyDefinition gives back the definition and its clauses" begin
    gd, ld, st, _ = _consult("dd(1).\ndd(2).\n")
    @test st === :ok
    m = LK.MODULE_user(gd)
    proc = LK.isCurrentProcedure(sym_key(_tls("dd")), 1, m)
    before = m.code_size
    LK.destroyDefinition!(gd, proc.definition)
    @test m.code_size - before ==
        -(LK.SIZEOF_DEFINITION + 2 * 8 * (LK.sizeofClause(3) + LK.SIZEOF_CREF_CLAUSE))
end

# pl-thread.c localiseDefinition adds the definition; pl-wam.c destroyLocalDefinition destroys it (destroyDefinition)
@testset "a thread's definition of a thread-local predicate is counted until the thread ends" begin
    gd, ld, st, _ = _consult(":- thread_local tl/1.\n")
    @test st === :ok
    m = LK.MODULE_user(gd)
    proc = LK.isCurrentProcedure(sym_key(_tls("tl")), 1, m)
    LK.cleanupLocalDefinitions(gd, ld)      # the load made an instance of user:thread_message_hook/3, which counts in `user` too
    before = m.code_size
    local_def = LK.getProcDefinition(gd, ld, proc)
    @test local_def !== proc.definition
    @test m.code_size - before == LK.SIZEOF_DEFINITION
    cl = LK.compileClause(
        gd, ld, mk_expr(_TL, _TL[_tls("tl"), lk_gnd(_TL, 1)]), nothing, proc, m
    )
    LK.assertDefinition!(gd, local_def, cl::LK.Clause{_TL}, LK.CL_END)
    LK.cleanupLocalDefinitions(gd, ld)
    @test m.code_size == before
end
