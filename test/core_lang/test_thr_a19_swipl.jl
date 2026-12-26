# ORIGINAL: LK-ONLY — the signals to the collector thread, the clause collector's thread statistics and the affinity list of THR-A19 (pl-thread.c at swipl-devel 18168e62, pl-os.c CpuCount). Expected values from swipl 10.1.20 (queried: `thread_create(true, I, [affinity(L)])`): `[a]` raises `type_error(integer, a)`, `[-1]` and `[0, -3]` `domain_error(not_less_than_zero, N)`, `[]` `domain_error(cpu_affinity, [])`, an element past the CPU count `existence_error(cpu, N)`, `foo` and `[0|foo]` `type_error(list, foo)`, an unbound list and `[0|_]` `instantiation_error`, a cyclic list `type_error(list, L)`, `[0, 0, 1]` succeeds. The request word, the pending bit of a virtual signal and the thread statistics are fields that no Prolog goal reads: those rows are hand-written from the C code (each testset names its functions and lines).
# allow-new-artifact: THR-A19, the test of signalGCThread, isSignalledGCThread, cgc_thread_stats, get_cpuset, set_affinity and CpuCount (pl-thread.c, pl-os.c)
# test/core_lang/test_thr_a19_swipl.jl — what THR-A19 added, checked on the code (pin 18168e62):
#   * `CpuCount` (pl-os.c:381), `cgc_stats` (pl-incl.h:1585);
#   * `signalGCThread` (7371), `isSignalledGCThread` (7388);
#   * `cgc_thread_stats` (8412);
#   * `get_cpuset` (2340), `set_affinity` (2381).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/os/pl-os.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a database with an engine whose `GD` is set (as test/core_lang/test_thr_a18_swipl.jl)
function _gd_ld()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    return gd, ld
end

_sym(name::Symbol) = LK.mk_sym(_P, name)

function _ref_atom(ld, name::Symbol)::Int
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, _sym(name))
    return t
end
function _ref_int(ld, n::Int)::Int
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, t, n)
    return t
end
_ref_var(ld)::Int = LK.PL_new_term_ref(ld)

# a term reference holding the list of `xs` with the tail term reference `tail` (a fresh `[]` when none)
function _ref_list(ld, xs::Vector{Int}; tail::Int=0)::Int
    l = LK.PL_new_term_ref(ld)
    if tail == 0
        LK.PL_put_nil(ld, l)
    else
        LK.PL_put_term(ld, l, tail)
    end
    for x in reverse(xs)
        h = _ref_int(ld, x)
        LK.PL_cons_list(ld, l, h, l)
    end
    return l
end

# the cyclic list `L = [0|L]`
function _ref_cyclic(ld)::Int
    x = _ref_var(ld)
    h = _ref_int(ld, 0)
    cell = LK.PL_new_term_ref(ld)
    LK.PL_cons_list(ld, cell, h, x)
    @test LK.PL_unify(ld, x, cell)
    return cell
end

# the formal part of the pending exception as texts, the exception cleared (nothing: none pending); an integer child is "int:N", another non-atom child "<other>".
# The formal is read through term references, child by child: `lk_answer` of the whole exception would export the culprit, and the culprit
# of type_error(list, L) may be a cyclic list (`export_cells`: a cyclic term has no value). Only an atomic child is exported.
function _formal(ld)::Union{Nothing, Vector{String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    fref = LK.PL_new_term_ref(ld)
    @assert LK._PL_get_arg(ld, 1, ex, fref)                     # error(Formal, Context): the formal
    out = String[]
    if LK.PL_is_atomic(ld, fref) || LK.PL_get_nil(ld, fref)
        push!(out, LK.sym_text(lk_answer(ld, fref)))
    else
        name, arity = LK.PL_get_name_arity(ld, fref)::Tuple{_P, Int}
        push!(out, LK.sym_text(name))
        for i in 1:arity
            cref = LK.PL_new_term_ref(ld)
            @assert LK._PL_get_arg(ld, i, fref, cref)
            push!(
                out,
                if LK.PL_is_atomic(ld, cref) || LK.PL_get_nil(ld, cref)      # `[]` is atomic; named in case its word is no atom's
                    c = lk_answer(ld, cref)
                    if LK.kind(c) === LK.SYM && !LK.is_blob(c)
                        LK.sym_text(c)
                    elseif LK.kind(c) === LK.GND && lk_value(c) isa Integer
                        "int:" * string(lk_value(c))
                    else
                        "<other>"
                    end
                else
                    "<other>"                                   # a compound, a variable, a cyclic term: never exported
                end
            )
        end
    end
    LK.PL_clear_exception(ld)
    return out
end

_pending(ld, sig) = LK.pendingGcSignal(ld, sig)
_alerted(ld) = ((@atomic ld.alerted) & LK.ALERT_SIGNAL) != 0

@testset "THR-A19 r01: CpuCount and cgc_stats (pl-os.c:381-390, pl-incl.h:1585-1590)" begin
    n = LK.CpuCount()
    @test n isa Int && n >= 1
    @test n == Sys.CPU_THREADS                           # sysconf(_SC_NPROCESSORS_ONLN)
    s = LK.cgc_stats()
    @test (s.threads, s.local_size, s.dirty_pred_clauses, s.erased_skipped) == (0, 0, 0, 0)
    s2 = LK.cgc_stats(1, 2, 3, 4)
    @test (s2.threads, s2.local_size, s2.dirty_pred_clauses, s2.erased_skipped) ==
        (1, 2, 3, 4)
    s2.local_size += 5
    @test s2.local_size == 7 && s.local_size == 0
end

@testset "THR-A19 r02: signalGCThread (pl-thread.c:7371-7385)" begin
    # the flag `gc_thread` cleared (setupProlog sets it, pl-init.c): the signal is raised in this engine, nothing is asked of a thread
    gd, ld = _gd_ld()
    ts = gd.thread
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_GCTHREAD)
    @test !LK.truePrologFlag(ld, LK.PLFLAG_GCTHREAD)
    @test !_pending(ld, LK.SIG_ATOM_GC) && !_alerted(ld)
    @test LK.signalGCThread(ld, LK.SIG_ATOM_GC) === true
    @test _pending(ld, LK.SIG_ATOM_GC) && _alerted(ld)
    @test !_pending(ld, LK.SIG_CLAUSE_GC) && !_pending(ld, LK.SIG_GC)
    @test ts.gc_requests == 0 && !ts.gc_initialized     # GCthread() was not called
    # a flag on and a collector thread that is named by `gc_id`: the request word takes the signal, nothing is raised
    gd2, ld2 = _gd_ld()
    t2 = gd2.thread
    LK.setPrologFlagMask!(ld2, LK.PLFLAG_GCTHREAD)
    @test LK.truePrologFlag(ld2, LK.PLFLAG_GCTHREAD)
    t2.gc_id = 2
    @test LK.signalGCThread(ld2, LK.SIG_CLAUSE_GC) === true
    @test t2.gc_requests == LK.GCREQUEST_CGC
    @test !_pending(ld2, LK.SIG_CLAUSE_GC) && !_alerted(ld2)
    @test LK.signalGCThread(ld2, LK.SIG_PLABORT) === true
    @test t2.gc_requests == (LK.GCREQUEST_CGC | LK.GCREQUEST_ABORT)
    @test !_pending(ld2, LK.SIG_PLABORT)
    # `signalGCThreadCond` asserts for a signal that is no collector request (`gc_sig_request`'s `assert(0)`)
    @test_throws AssertionError LK.signalGCThread(ld2, LK.SIG_GC)
    @test !_pending(ld2, LK.SIG_GC)
    # while the boot session compiles the signal is raised here, the thread is not asked
    gd3, ld3 = _gd_ld()
    LK.setPrologFlagMask!(ld3, LK.PLFLAG_GCTHREAD)
    gd3.thread.gc_id = 2
    gd3.bootsession = true
    @test LK.signalGCThread(ld3, LK.SIG_ATOM_GC) === true
    @test gd3.thread.gc_requests == 0 && _pending(ld3, LK.SIG_ATOM_GC)
    # the flag off with a collector thread: raised here
    gd4, ld4 = _gd_ld()
    LK.clearPrologFlagMask!(ld4, LK.PLFLAG_GCTHREAD)
    gd4.thread.gc_id = 2
    @test LK.signalGCThread(ld4, LK.SIG_ATOM_GC) === true
    @test gd4.thread.gc_requests == 0 && _pending(ld4, LK.SIG_ATOM_GC)
    # the flag on and no collector thread: the one GCthread() starts fails to attach (threads are off), so the signal is raised here;
    # a signal that is no collector request is raised as well (the request word is not consulted when tid <= 0)
    gd5, ld5 = _gd_ld()
    gd5.thread_enabled = false
    LK.setPrologFlagMask!(ld5, LK.PLFLAG_GCTHREAD)
    @test LK.signalGCThread(ld5, LK.SIG_ATOM_GC) === true
    @test gd5.thread.gc_initialized && gd5.thread.gc_requests == 0
    @test _pending(ld5, LK.SIG_ATOM_GC) && _alerted(ld5)
    @test LK.signalGCThread(ld5, LK.SIG_GC) === true
    @test _pending(ld5, LK.SIG_GC)
end

@testset "THR-A19 r03: isSignalledGCThread (pl-thread.c:7388-7397)" begin
    # no collector thread runs: the pending bit of this engine answers
    gd, ld = _gd_ld()
    @test LK.gc_running(gd) == 0
    for sig in (LK.SIG_ATOM_GC, LK.SIG_CLAUSE_GC, LK.SIG_PLABORT, LK.SIG_GC)
        @test LK.isSignalledGCThread(ld, sig) === false
    end
    LK.raiseSignal(ld, LK.SIG_PLABORT)
    @test LK.isSignalledGCThread(ld, LK.SIG_PLABORT) === true
    @test LK.isSignalledGCThread(ld, LK.SIG_ATOM_GC) === false
    LK.raiseSignal(ld, LK.SIG_GC)
    @test LK.isSignalledGCThread(ld, LK.SIG_GC) === true
    # a request word that is set does not count while no collector thread runs
    gd.thread.gc_requests = 7
    @test LK.isSignalledGCThread(ld, LK.SIG_ATOM_GC) === false
    # a collector thread runs: the request word answers, the pending bit of this engine does not
    gd2, ld2 = _gd_ld()
    t2 = gd2.thread
    i2 = LK.alloc_thread(gd2)
    i2.status = LK.PL_THREAD_RUNNING
    t2.gc_id = 2
    @test LK.gc_running(gd2) == 2
    @test LK.isSignalledGCThread(ld2, LK.SIG_ATOM_GC) === false
    LK.raiseSignal(ld2, LK.SIG_ATOM_GC)
    @test LK.isSignalledGCThread(ld2, LK.SIG_ATOM_GC) === false       # pending here, not requested
    t2.gc_requests = LK.GCREQUEST_CGC
    @test LK.isSignalledGCThread(ld2, LK.SIG_CLAUSE_GC) === true
    @test LK.isSignalledGCThread(ld2, LK.SIG_ATOM_GC) === false
    @test LK.isSignalledGCThread(ld2, LK.SIG_PLABORT) === false
    t2.gc_requests = LK.GCREQUEST_AGC | LK.GCREQUEST_ABORT
    @test LK.isSignalledGCThread(ld2, LK.SIG_ATOM_GC) === true
    @test LK.isSignalledGCThread(ld2, LK.SIG_PLABORT) === true
    @test LK.isSignalledGCThread(ld2, LK.SIG_CLAUSE_GC) === false
    # `gc_sig_request`'s `assert(0)` for a signal that is no collector request
    @test_throws AssertionError LK.isSignalledGCThread(ld2, LK.SIG_GC)
    # the collector thread ended: back to the pending bit
    i2.status = LK.PL_THREAD_EXITED
    @test LK.isSignalledGCThread(ld2, LK.SIG_ATOM_GC) === true        # raised above
    @test LK.isSignalledGCThread(ld2, LK.SIG_CLAUSE_GC) === false     # in the request word only
    # signalGCThread and isSignalledGCThread agree through the request word
    gd3, ld3 = _gd_ld()
    i3 = LK.alloc_thread(gd3)
    i3.status = LK.PL_THREAD_RUNNING
    gd3.thread.gc_id = 2
    LK.setPrologFlagMask!(ld3, LK.PLFLAG_GCTHREAD)
    @test LK.isSignalledGCThread(ld3, LK.SIG_ATOM_GC) === false
    @test LK.signalGCThread(ld3, LK.SIG_ATOM_GC) === true
    @test LK.isSignalledGCThread(ld3, LK.SIG_ATOM_GC) === true
    @test LK.isSignalledGCThread(ld3, LK.SIG_CLAUSE_GC) === false
end

@testset "THR-A19 r04: cgc_thread_stats (pl-thread.c:8412-8445)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    main = ts.infos[1]
    @test main.thread_data === nothing && ld.thread_info === main
    # a thread whose local stack is empty is not counted
    ld.lTop = 0
    s = LK.cgc_stats()
    @test LK.cgc_thread_stats(ld, s) === true
    @test (s.threads, s.local_size) == (0, 0)
    # the engine's own record has no local data of its own: the caller's `ld` is its local data (8 bytes a position)
    ld.lTop = 3
    s = LK.cgc_stats()
    @test LK.cgc_thread_stats(ld, s) === true
    @test (s.threads, s.local_size) == (1, 24)
    # a second thread adds its stack, a third with an empty stack and a fourth without local data add nothing
    i2 = LK.alloc_thread(gd)
    i3 = LK.alloc_thread(gd)
    i4 = LK.alloc_thread(gd)
    @atomic i2.thread_data.magic = LK.LD_MAGIC  # started: `initialise_thread`
    @atomic i3.thread_data.magic = LK.LD_MAGIC
    i2.thread_data.lTop = 5
    i3.thread_data.lTop = 0
    i4.thread_data = nothing
    s = LK.cgc_stats()
    @test LK.cgc_thread_stats(ld, s) === true
    @test (s.threads, s.local_size) == (2, 24 + 40)
    @test s.dirty_pred_clauses == 0 && s.erased_skipped == 0
    # the sums accumulate, the members that this function does not touch stay
    s.dirty_pred_clauses = 11
    s.erased_skipped = 13
    @test LK.cgc_thread_stats(ld, s) === true
    @test (s.threads, s.local_size, s.dirty_pred_clauses, s.erased_skipped) ==
        (4, 128, 11, 13)
    # the sizes are read, not cached
    i4.thread_data = ld
    s = LK.cgc_stats()
    @test LK.cgc_thread_stats(ld, s) === true
    @test (s.threads, s.local_size) == (3, 24 + 40 + 24)
    i4.thread_data = nothing
    # a freed slot is skipped
    LK.free_thread_info(gd, i3)
    @test ts.infos[3] === nothing
    s = LK.cgc_stats()
    @test LK.cgc_thread_stats(ld, s) === true
    @test (s.threads, s.local_size) == (2, 64)
    # erased_skipped: the sum of `clauses_erased_skipped` over the threads with a non-empty local stack (pl-thread.c:8372, inside `ltop > lbase`)
    ld.clauses_erased_skipped = 5
    i2.thread_data.clauses_erased_skipped = 7
    s = LK.cgc_stats()
    @test LK.cgc_thread_stats(ld, s) === true
    @test s.erased_skipped == 12
    i2.thread_data.lTop = 0                     # an empty stack: its count is not added
    s = LK.cgc_stats()
    @test LK.cgc_thread_stats(ld, s) === true
    @test s.erased_skipped == 5
    i2.thread_data.lTop = 5
    i2.thread_data.clauses_erased_skipped = 0
    ld.clauses_erased_skipped = 0
    # clause GC active: false, after the first thread's contribution (the test is at the end of each turn)
    @atomic gd.clauses_cgc_active = true
    s = LK.cgc_stats()
    @test LK.cgc_thread_stats(ld, s) === false
    @test (s.threads, s.local_size) == (1, 24)
    @atomic gd.clauses_cgc_active = false
    # a database with no thread beyond the main one and an empty stack
    gd2, ld2 = _gd_ld()
    ld2.lTop = 0
    s = LK.cgc_stats()
    @test LK.cgc_thread_stats(ld2, s) === true
    @test (s.threads, s.local_size) == (0, 0)
end

@testset "THR-A19 r05: get_cpuset (pl-thread.c:2340-2371), swipl 10.1.20 for the errors" begin
    gd, ld = _gd_ld()
    n = LK.CpuCount()
    # a list of CPUs: the set
    @test LK.get_cpuset(ld, _ref_list(ld, [0])) == BitSet([0])
    @test _formal(ld) === nothing
    @test LK.get_cpuset(ld, _ref_list(ld, [0, 0])) == BitSet([0])
    @test LK.get_cpuset(ld, _ref_list(ld, [n - 1, 0])) == BitSet([0, n - 1])
    @test LK.get_cpuset(ld, _ref_list(ld, [0, n - 1])) isa BitSet
    @test _formal(ld) === nothing
    # a long acyclic list passes the cyclic test at the 101st element
    @test LK.get_cpuset(ld, _ref_list(ld, zeros(Int, 150))) == BitSet([0])
    @test LK.get_cpuset(ld, _ref_list(ld, zeros(Int, 101))) == BitSet([0])
    @test LK.get_cpuset(ld, _ref_list(ld, zeros(Int, 100))) == BitSet([0])
    @test _formal(ld) === nothing
    # not an integer: type_error(integer, a)
    a = _ref_atom(ld, :a)
    lst = LK.PL_new_term_ref(ld)
    LK.PL_cons_list(ld, lst, a, _ref_list(ld, Int[]))
    @test LK.get_cpuset(ld, lst) === nothing
    @test _formal(ld) == ["type_error", "integer", "a"]
    # a negative CPU: domain_error(not_less_than_zero, -1), in first and later position
    @test LK.get_cpuset(ld, _ref_list(ld, [-1])) === nothing
    @test _formal(ld) == ["domain_error", "not_less_than_zero", "int:-1"]
    @test LK.get_cpuset(ld, _ref_list(ld, [0, -3])) === nothing
    @test _formal(ld) == ["domain_error", "not_less_than_zero", "int:-3"]
    # a CPU that does not exist: existence_error(cpu, N); the count itself is the first that does not
    @test LK.get_cpuset(ld, _ref_list(ld, [n])) === nothing
    @test _formal(ld) == ["existence_error", "cpu", "int:$n"]
    @test LK.get_cpuset(ld, _ref_list(ld, [100000])) === nothing
    @test _formal(ld) == ["existence_error", "cpu", "int:100000"]
    @test LK.get_cpuset(ld, _ref_list(ld, [0, 100000, -1])) === nothing
    @test _formal(ld) == ["existence_error", "cpu", "int:100000"]            # 100000 first, as swipl
    # not a list: type_error(list, foo), also as the tail; an unbound list or tail is an instantiation error
    @test LK.get_cpuset(ld, _ref_atom(ld, :foo)) === nothing
    @test _formal(ld) == ["type_error", "list", "foo"]
    @test LK.get_cpuset(ld, _ref_list(ld, [0]; tail=_ref_atom(ld, :foo))) === nothing
    @test _formal(ld) == ["type_error", "list", "foo"]
    @test LK.get_cpuset(ld, _ref_var(ld)) === nothing
    @test _formal(ld) == ["instantiation_error"]
    @test LK.get_cpuset(ld, _ref_list(ld, [0]; tail=_ref_var(ld))) === nothing
    @test _formal(ld) == ["instantiation_error"]
    # the empty list: domain_error(cpu_affinity, [])
    @test LK.get_cpuset(ld, _ref_list(ld, Int[])) === nothing
    @test _formal(ld) == ["domain_error", "cpu_affinity", "[]"]
    # a cyclic list: type_error(list, L) when the check at the 101st element finds it
    @test LK.get_cpuset(ld, _ref_cyclic(ld)) === nothing
    @test _formal(ld) == ["type_error", "list", "<other>"]
end

@testset "THR-A19 r06: set_affinity (pl-thread.c:2381-2392)" begin
    gd, ld = _gd_ld()
    n = LK.CpuCount()
    @test LK.set_affinity(ld, _ref_list(ld, [0])) === 0
    @test _formal(ld) === nothing
    @test LK.set_affinity(ld, _ref_list(ld, [0, n - 1])) === 0
    # EINVAL (22), the exception stays for the caller
    @test LK.set_affinity(ld, _ref_list(ld, Int[])) === 22
    @test _formal(ld) == ["domain_error", "cpu_affinity", "[]"]
    @test LK.set_affinity(ld, _ref_list(ld, [n])) === 22
    @test _formal(ld) == ["existence_error", "cpu", "int:$n"]
    @test LK.set_affinity(ld, _ref_atom(ld, :foo)) === 22
    @test _formal(ld) == ["type_error", "list", "foo"]
    @test LK.set_affinity(ld, _ref_list(ld, [-1])) === 22
    @test _formal(ld) == ["domain_error", "not_less_than_zero", "int:-1"]
end
