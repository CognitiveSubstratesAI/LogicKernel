# ORIGINAL: S13CLEAN1's gate (pl-init.c:1935-2110 PL_cleanup with and without the memory reclaim, pl-setup.c freePrologLocalData).
# test/core_lang/test_s13clean1_swipl.jl
#   * The answers of `PL_cleanup` are the C library's (swipl 10.1.20, 18168e629eab), asked with a C program that embeds it (evidence/S13CLEAN1/handoff.md
#     has the text): PL_cleanup(3) answers 1 and PL_is_initialised is 0 after it; PL_cleanup(3|0x10000) answers 1, the system stays initialised and a
#     second call answers -2; a call from a PL_on_halt function answers -2; with at_halt(cancel_halt(no)) PL_cleanup(3) answers 0 and does so again,
#     with 0x20000 it answers 1. No Prolog text reaches PL_cleanup, so there is no live differential for these rows.
#   * A second PL_cleanup(3) after a reclaim ends the C process abnormally: the kernel's PL_CLEANUP_RECURSIVE there is its own (src/pl-init.jl, DIVERGES 5).
#   * The order of the at_halt/1 hooks is swipl's: at_halt(print the list), at_halt(assertz(h(1))), at_halt(assertz(h(2))), halt(5) prints [2,1], exit 5.
# UNVERIFIED on the kernel: gate decides.
using Test, LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "rules_common.jl"))

"A fresh database whose halts are recorded, never carried out."
function _cdb()::_RDB
    db = _RDB()
    db.gd.halt_exit = false
    return db
end

"The answers of `goal` in `db`, each as text."
_ctexts(db::_RDB, goal::_R)::Vector{String} = String[a[1] for a in _rcall(db, goal)]
_clen(db::_RDB) = _ctexts(db, _rf("atom_length", _rs("abc"), _rv(1)))
_cveto(db::_RDB) = _rcall(db, _rf("at_halt", _rf("cancel_halt", _rs("no"))))

const _C_NOMEM = LK.PL_CLEANUP_NO_RECLAIM_MEMORY

@testset "PL_cleanup with the memory reclaim: SUCCESS, the database is empty, another one goes on" begin
    other = _cdb()                                          # made before
    before = _clen(other)
    @test length(before) == 1
    db = _cdb()
    gd, ld = db.gd, db.ld
    _rcall(db, _rf("assertz", _rf("s13clean", _rg(Int64(1)))))
    _rcall(db, _rf("flag", _rs("s13clean"), _rv(1), _rg(Int64(7))))
    _rcall(db, _rf("recordz", _rs("s13clean"), _rs("a")))
    _rcall(db, _rf("nb_setval", _rs("s13clean"), _rs("a")))
    _rcall(db, _rf("mutex_create", _rs("s13clean_m")))
    _rcall(db, _rf("message_queue_create", _rs("s13clean_q")))
    # each table holds something before, or its emptiness after says nothing
    @test !isempty(gd.modules.modules) && !isempty(gd.flags_table)
    @test !isempty(gd.record_lists) && !isempty(ld.gvar_nb_vars)
    @test !isempty(gd.prolog_flag.entries) && !isempty(gd.files_table)
    @test gd.thread.queue_table !== nothing && gd.thread.mutex_table !== nothing
    @test gd.functors.table.buckets != 0 && gd.locale.default_locale !== nothing

    @test LK.PL_cleanup(gd, ld, 3) == LK.PL_CLEANUP_SUCCESS

    @test isempty(gd.modules.modules)                       # cleanupModules
    @test isempty(gd.procedures_dirty)                      # cleanupProcedures
    @test isempty(gd.prolog_flag.entries)                   # cleanupPrologFlags
    @test isempty(gd.flags_table)                           # cleanupFlags
    @test isempty(gd.record_lists)                          # cleanupRecords
    @test isempty(gd.files_table)                           # cleanupSourceFiles
    @test gd.locale.default_locale === nothing && isempty(gd.locale.table)      # cleanupLocale
    @test gd.thread.queue_table === nothing && gd.thread.mutex_table === nothing    # cleanupThreads
    @test (@atomic gd.atoms.table).buckets == 0             # cleanupAtoms
    @test gd.functors.table.buckets == 0                    # cleanupFunctors
    @test isempty(gd.stream_table) && !ld.IO_initialised    # dieIO
    @test isempty(gd.os_dir_table) && gd.paths_CWDdir == "" # cleanupOs
    @test isempty(ld.slots) && isempty(ld.trail)            # freeStacks
    @test isempty(ld.gvar_nb_vars) && isempty(ld.arith_numbers)     # freePrologLocalData
    @test !gd.initialised && !gd.thread_enabled             # the memset
    @test isempty(gd.clause_refs) && isempty(gd.record_refs)

    @test LK.PL_cleanup(gd, ld, 3) == LK.PL_CLEANUP_RECURSIVE
    @test LK.PL_cleanup(gd, ld, 3 | _C_NOMEM) == LK.PL_CLEANUP_RECURSIVE
    @test isempty(gd.halt_exited)                           # PL_cleanup never ends the process

    # the state of another database, and of one made afterwards, is its own
    @test _clen(other) == before
    @test isempty(_ctexts(other, _rf("recorded", _rs("s13clean"), _rv(1))))
    @test _clen(_cdb()) == before
end

# pl-init.c:2039 calls cleanupTabling() between cleanupEvents() and cleanupAtoms(): pl-tabling.c:12717-12737
@testset "PL_cleanup with the memory reclaim frees the shared tables, without it they stay" begin
    for (status, left) in ((3, false), (3 | _C_NOMEM, true))
        db = _cdb()
        gd, ld = db.gd, db.ld
        mktempdir() do d
            f = joinpath(d, "s13clean_sh.pl")
            write(
                f, ":- table s13clean_sh/1 as shared.\ns13clean_sh(1).\ns13clean_sh(2).\n"
            )
            @test LK.load_file!(gd, ld, f)[1] === :ok
        end
        @test length(_ctexts(db, _rf("s13clean_sh", _rv(1)))) == 2
        # registered here as pl-tabling.c `register_waiting` leaves it: a slot per thread
        push!(gd.tabling_waiting, nothing)
        vt = gd.tries[gd.tabling_variant_table]
        @test gd.tabling_variant_table != 0 &&
            (@atomic :acquire gd.tabling_node_pool) !== nothing
        @test vt.magic == LK.TRIE_MAGIC

        @test LK.PL_cleanup(gd, ld, status) == LK.PL_CLEANUP_SUCCESS

        @test (gd.tabling_variant_table != 0) == left
        @test ((@atomic :acquire gd.tabling_node_pool) !== nothing) == left
        @test !isempty(gd.tabling_waiting) == left
        @test (vt.magic == LK.TRIE_MAGIC) == left
        left || @test gd.tabling_start_nodes === nothing
    end
end

@testset "PL_cleanup without the reclaim: the database stays, a second call is RECURSIVE" begin
    db = _cdb()
    gd, ld = db.gd, db.ld
    n = length(gd.modules.modules)
    @test n > 0
    @test LK.PL_cleanup(gd, ld, 3 | _C_NOMEM) == LK.PL_CLEANUP_SUCCESS
    @test gd.halt_cleaning == LK.CLN_DATA
    @test length(gd.modules.modules) == n && (@atomic gd.atoms.table).buckets != 0
    @test LK.PL_cleanup(gd, ld, 3 | _C_NOMEM) == LK.PL_CLEANUP_RECURSIVE
    # DIVERGES 2: with the exit seam off the streams stay open, a halt inside a query returns to it
    @test ld.IO_initialised && !isempty(ld.slots)
    @test length(_clen(db)) == 1
end

@testset "PL_cleanup: cancel_halt/1 vetoes also a clean-up that asks for the memory, and nothing is freed" begin
    db = _cdb()
    gd, ld = db.gd, db.ld
    _cveto(db)
    @test LK.PL_cleanup(gd, ld, 3) == LK.PL_CLEANUP_CANCELED
    @test gd.halt_cleaning == LK.CLN_NORMAL && gd.halt_cancelled == 1
    @test LK.PL_cleanup(gd, ld, 3) == LK.PL_CLEANUP_CANCELED        # and again
    @test gd.halt_cancelled == 2
    @test length(_clen(db)) == 1
    @test LK.PL_cleanup(gd, ld, 3 | LK.PL_CLEANUP_NO_CANCEL) == LK.PL_CLEANUP_SUCCESS
    @test isempty(gd.modules.modules)
end

@testset "PL_cleanup: the at_halt/1 hooks run last registered first, equal swipl's [2,1]" begin
    db = _cdb()
    for i in 1:2
        _rcall(
            db,
            _rf(
                "at_halt", _rf("assertz", _rf(":", _rs("user"), _rf("s13h", _rg(Int64(i)))))
            )
        )
    end
    @test LK.PL_cleanup(db.gd, db.ld, 5 | _C_NOMEM) == LK.PL_CLEANUP_SUCCESS
    @test _ctexts(db, _rf("s13h", _rv(1))) == ["s13h(2)", "s13h(1)"]
end

@testset "PL_cleanup: debug mode is switched off, L_INIT is free again" begin
    db = _cdb()
    gd, ld = db.gd, db.ld
    gd.thread_enabled = true                                # PL_LOCK takes a mutex only then
    LK.debugmode(ld, true, nothing, UInt32(0))
    @test ld.debugstatus_debugging
    @test LK.PL_cleanup(gd, ld, 0 | _C_NOMEM) == LK.PL_CLEANUP_SUCCESS
    @test !ld.debugstatus_debugging
    # another task gets the lock: the clean-up has released it
    t = Threads.@spawn (LK.PL_LOCK(gd, LK.L_INIT); LK.PL_UNLOCK(gd, LK.L_INIT))
    @test timedwait(() -> istaskdone(t), 20.0) === :ok && !istaskfailed(t)
end

@testset "freePrologLocalData!: the buffers, global variables, bags and the arithmetic state go" begin
    db = _cdb()
    ld = db.ld
    _rcall(db, _rf("nb_setval", _rs("s13clean"), _rs("a")))
    @test !isempty(ld.gvar_nb_vars)
    push!(ld.cycle_vstack, 1)
    LK.freePrologLocalData!(ld)
    @test isempty(ld.gvar_nb_vars) && isempty(ld.bags)
    @test isempty(ld.cycle_vstack) && isempty(ld.arith_numbers) && ld.arith_top == 0
    @test isempty(ld.predicate_references) && ld.thread_waiting_for === nothing
    @test ld.tabling.node_pool === nothing
end
