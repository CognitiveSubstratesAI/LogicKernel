# ORIGINAL: S13OPCHK — reading and writing decide fast that an atom is no operator (pl-op.c `op_names`, swipl-devel ed5a27d60): no answer changes.
#   * The rows of test_s13opchk_swipl.pl, consulted by the kernel, against swipl 11.1.0's answers, captured in test_s13opchk_swipl.out
#     (af9e2e7e: `swipl -q -f none -F none -g go,halt test_s13opchk_swipl.pl`). Each question is asked twice. They run in order.
#   * White box, where no Prolog row can tell: that the set is asked before the tables (`maybeOperatorName`), when a bit is set, that nothing
#     but `PL_cleanup` clears one (`cleanupOperators`), and that a copied database has a set of its own.
# Upstream has no test or bench file for the change; its operator tests are tests/core_text/test_op.pl.
# NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the set's index is made from the term type's `sym_key`: src/pl-op.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"The answer of row `id`, as `answer_atom/2` gives it; `raised` or `failed` when it gives none."
function _oc_row(gd, ld, id::String)::String
    proc = LK.isCurrentProcedure(LK.sym_key(_rs("answer_atom")), 2, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 2)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, _rs(id), pvm)
    LK.putSlotValue!(ld, a + 2, _rv(1), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    out = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        sym_text(lk_answer(ld, a + 1))
    elseif rc == LK.PL_S_EXCEPTION
        "raised"
    else
        "failed"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_discard_foreign_frame(ld, fid)
    return out
end

@testset "s13opchk rows == swipl 11.1.0" begin
    expected = readlines(joinpath(@__DIR__, "test_s13opchk_swipl.out"))
    @test length(expected) == 21
    gd = LK.PL_global_data{_R}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_R}(gd)
    ld.GD = gd
    # a copy, so that nothing is written next to the test file
    f = joinpath(realpath(mktempdir()), "s13opchk.pl")
    write(f, read(joinpath(@__DIR__, "test_s13opchk_swipl.pl"), String))
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    for line in expected
        id, answer = split(line, ' '; limit=2)
        @test "$id $(_oc_row(gd, ld, String(id)))" == "$id $answer"
    end
end

_oc_words(gd) = UInt32[@atomic(gd.op_names.words[i]) for i in 1:length(gd.op_names.words)]
_oc_maybe(gd, name) = LK.maybeOperatorName(gd, LK.sym_key(_rs(name)))
_oc_infix(gd, m, name) = LK.currentOperator(gd, m, _rs(name), LK.OP_INFIX)
_oc_def!(gd, m, name, priority) =
    LK.defOperator!(gd, nothing, m, _rs(name), LK.OP_XFX, Int16(priority), true)
_oc_bit(gd, name) = LK._operator_name_bit(LK.sym_key(_rs(name)))
# the word of the name's bit, and whether the bit after it is set
_oc_word(gd, name) = _oc_words(gd)[_oc_bit(gd, name) ÷ LK.OP_NAME_WBITS + 1]
function _oc_next(gd, name)
    b = (_oc_bit(gd, name) + 1) % LK.OP_NAME_BITS
    return _oc_words(gd)[b ÷ LK.OP_NAME_WBITS + 1] &
           (UInt32(1) << (b % LK.OP_NAME_WBITS)) != 0
end
# a name whose bit is clear in `gd`: which names share a bit differs from one process to the next
_oc_fresh(gd, base) = first(n for n in ("$base$i" for i in 1:10_000) if !_oc_maybe(gd, n))

@testset "op_names: the bits of the operators, and only theirs" begin
    gd = LK.PL_global_data{_R}()
    @test length(gd.op_names.words) == 128                  # 4096 bits
    names = Set{UInt64}()
    for m in gd.modules, key in keys(m.operators)
        push!(names, key)
    end
    @test length(names) > 50
    @test all(key -> LK.maybeOperatorName(gd, key), names)
    # no more bits than names: a set that is full, or not the names', saves nothing
    n = sum(count_ones, _oc_words(gd))
    @test 40 < n <= length(names)
    @test all(key -> 0 <= LK._operator_name_bit(key) < LK.OP_NAME_BITS, names)
end

@testset "a bit is set with the first operator of the name and stays" begin
    db = _RDB()
    gd, ld, user = db.gd, db.ld, db.user
    name = _oc_fresh(gd, "s13oc")
    @test _oc_infix(gd, user, name) == (false, 0x00, Int16(0))
    @test LK.priorityOperator(gd, user, _rs(name)) == 0
    @test !_oc_maybe(gd, name)                              # a question sets nothing
    before = _oc_words(gd)
    @test _oc_def!(gd, user, name, -1)                      # inherits already: no entry is made
    @test _oc_words(gd) == before
    m = LK.lookupModule(gd, _rs("s13oc_m"))
    @test _oc_def!(gd, m, name, 700)
    @test _oc_maybe(gd, name)
    @test sum(count_ones, _oc_words(gd)) == sum(count_ones, before) + 1
    @test _oc_words(gd) .& before == before                 # the others' bits are as they were
    @test _oc_infix(gd, m, name) == (true, LK.OP_XFX, Int16(700))
    @test !_oc_infix(gd, user, name)[1]                     # a set bit is no answer: the tables are
    with = _oc_words(gd)
    # nothing that takes an operator away clears a bit: another module may define the name
    @test _oc_def!(gd, user, name, 200)
    @test _oc_def!(gd, m, name, 0) && _oc_words(gd) == with
    LK.clearOperatorsModule(gd, m)
    @test _oc_words(gd) == with
    LK.unallocModule(gd, ld, m)
    @test _oc_words(gd) == with
    @test _oc_infix(gd, user, name) == (true, LK.OP_XFX, Int16(200))
end

@testset "a module's name leaves the other names of its word" begin
    db = _RDB()
    gd = db.gd
    name = first(
        n for
        n in ("s13ow$i" for i in 1:10_000) if !_oc_maybe(gd, n) && _oc_word(gd, n) != 0
    )
    before = _oc_words(gd)
    @test _oc_def!(gd, LK.lookupModule(gd, _rs("s13ow_m")), name, 700)
    @test _oc_maybe(gd, name)
    @test _oc_words(gd) .& before == before
end

@testset "a collected module leaves the bits" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    m = LK.lookupModule(gd, _rs("s13oc_gone"))
    name = _oc_fresh(gd, "s13og")
    @test _oc_def!(gd, m, name, 700) && _oc_def!(gd, db.user, name, 200)
    with = _oc_words(gd)
    LK.destroyVolatileModule(gd, ld, m)
    @test isempty(m.operators) && _oc_words(gd) == with
    @test _oc_infix(gd, db.user, name) == (true, LK.OP_XFX, Int16(200))
end

@testset "currentOperator and priorityOperator ask the set before the tables" begin
    db = _RDB()
    gd, user = db.gd, db.user
    # the bit after the name's is clear: a question that reads it answers no
    name = first(
        n for n in ("s13ocf$i" for i in 1:10_000) if !_oc_maybe(gd, n) && !_oc_next(gd, n)
    )
    @test _oc_def!(gd, user, name, 700)
    key = LK.sym_key(_rs(name))
    @test _oc_infix(gd, user, name)[1]
    @test LK.priorityOperator(gd, user, _rs(name)) == 700
    LK.cleanupOperators(gd)                                 # only the set: the entry is still in the table
    @test all(iszero, _oc_words(gd))
    @test LK.visibleOperator(gd, user, key, LK.OP_INFIX) !== nothing
    @test !_oc_infix(gd, user, name)[1]                 # so the table was not searched
    @test LK.priorityOperator(gd, user, _rs(name)) == 0
    LK.addOperatorName(gd, key)
    @test _oc_infix(gd, user, name) == (true, LK.OP_XFX, Int16(700))
    @test LK.priorityOperator(gd, user, _rs(name)) == 700
end

@testset "threads that enter names lose none" begin
    gd = LK.PL_global_data{_R}()
    LK.cleanupOperators(gd)
    keys_ = UInt64[LK.sym_key(_rs("s13ocp$i")) for i in 1:2000]
    @sync for k in 1:4
        Threads.@spawn foreach(i -> LK.addOperatorName(gd, keys_[i]), k:4:2000)
    end
    @test all(key -> LK.maybeOperatorName(gd, key), keys_)
    @test sum(count_ones, _oc_words(gd)) == length(Set(LK._operator_name_bit.(keys_)))
end

@testset "a copied database has its own set" begin
    gd = LK.PL_global_data{_R}()
    c = LK.copy_global_data(gd)
    @test _oc_words(c) == _oc_words(gd) && !all(iszero, _oc_words(c))
    @test c.op_names.words !== gd.op_names.words
    name = _oc_fresh(gd, "s13occ")
    @test _oc_def!(c, LK.MODULE_user(c), name, 700)
    @test _oc_infix(c, nothing, name)[1] && !_oc_maybe(gd, name)
    LK.cleanupOperators(c)
    @test _oc_infix(gd, nothing, "is") == (true, LK.OP_XFX, Int16(700))
end

@testset "PL_cleanup empties the set where it reclaims the memory" begin
    db = _RDB()
    @test !all(iszero, _oc_words(db.gd))
    @test LK.PL_cleanup(db.gd, db.ld, 3) == LK.PL_CLEANUP_SUCCESS
    @test all(iszero, _oc_words(db.gd))
end
