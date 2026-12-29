# ORIGINAL: white-box rows for mutants of S13CLIT, S13CX, S13DIVSTR10, -11, -13, S13FATAL1, S13GCT4, S13GETS6 and S13THFL (tools/mutants): no
# swipl-devel counterpart. test/core_lang/test_s13mut15.jl: no database is booted (`setupProlog`) and no file is loaded, so that a row is
# decided in seconds, also under a fault that keeps every index incomplete. Expected values: swipl 10.1.20 where the row says so, else the C at
# 18168e629eab with its line.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
const _M15 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine without a boot: `(gd, ld)` with the foreign frame open."
function _m15_engine()
    gd = LK.setupProlog(_M15)
    ld = LK.PL_local_data{_M15}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"The arguments `ts` in term references that follow each other: the first one."
function _m15_args(ld, ts::_M15...)::Int
    t0 = LK.PL_new_term_refs(ld, length(ts))
    for (i, t) in enumerate(ts)
        LK.putSlotValue!(ld, t0 + i, t, LK.PutVarMap())
    end
    return t0
end
_m15_e(f::Symbol, xs::_M15...) = mk_expr(_M15, _M15[lk_sym(_M15, f), xs...])
_m15_ctx() = LK.foreign_context{_M15}(LK.FRG_FIRST_CALL, UInt(0), nothing)

"The dynamic predicate `name/1` of `user`."
function _m15_proc(gd, name::Symbol)
    proc = LK.lookupProcedure(lk_sym(_M15, name), 1, LK.MODULE_user(gd))
    LK.setDynamicDefinition!(gd, proc.definition, true)
    return proc
end

"The fact `name(arg)` of `proc`, compiled and not added."
function _m15_clause(gd, ld, proc, name::Symbol, arg::Symbol)
    return LK.compileClause(
        gd, ld, _m15_e(name, lk_sym(_M15, arg)), nothing, proc, LK.MODULE_user(gd)
    )
end

"Add the fact `name(arg)` to `proc`: the clause."
function _m15_fact!(gd, ld, proc, name::Symbol, arg::Symbol)
    clause = _m15_clause(gd, ld, proc, name, arg)
    @test LK.assertProcedure!(gd, ld, proc, clause, LK.CL_END) !== nothing
    return clause
end

"The reference count of the atom `name`, without the flags of the word (the lookup's own reference is not counted)."
function _m15_refs(gd, name::Symbol)
    w = LK._uncounted_atom_word!(gd.atoms, gd.atom_symbols, lk_sym(_M15, name))
    return LK.ATOM_REF_COUNT(
        @atomic LK.fetchAtomArray(gd.atoms, LK.indexAtom(w)).references
    )
end

# pl-proc.c freeClause -> forAtomsInClause(clause, unregister_atom_clause): each atom of the clause once. Another clause holds the atom in every
# row, so a second release takes a reference that is not the clause's.
@testset "freeClause! gives each atom back once (S13CLIT-free-twice)" begin
    gd, ld = _m15_engine()
    proc = _m15_proc(gd, :s13m15_f)
    _m15_fact!(gd, ld, proc, :s13m15_f, :s13m15_fa)
    clause = _m15_clause(gd, ld, proc, :s13m15_f, :s13m15_fa)
    @test _m15_refs(gd, :s13m15_fa) == 2
    LK.freeClause!(gd, clause, ld)
    @test _m15_refs(gd, :s13m15_fa) == 1
end

@testset "clause GC frees a clause once (S13CLIT-gc-double)" begin
    gd, ld = _m15_engine()
    proc = _m15_proc(gd, :s13m15_g)
    clause = _m15_fact!(gd, ld, proc, :s13m15_g, :s13m15_ga)
    _m15_fact!(gd, ld, proc, :s13m15_g, :s13m15_ga)
    @test _m15_refs(gd, :s13m15_ga) == 2
    @test LK.retractClauseDefinition!(gd, ld, proc.definition, clause, false)
    @atomic gd._generation += 1         # a clause erased in the current generation is not garbage
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test proc.definition.impl_clauses.erased_clauses == 0
    @test _m15_refs(gd, :s13m15_ga) == 1
end

# pl-proc.c assertDefinition: `if ( !(add_ssu_clause(def, clause)) ) { freeClause(clause); return NULL; }`
@testset "a clause refused for mixing SSU and normal clauses is freed once (S13CLIT-ssu-double)" begin
    gd, ld = _m15_engine()
    proc = _m15_proc(gd, :s13m15_s)
    _m15_fact!(gd, ld, proc, :s13m15_s, :s13m15_sa)
    clause = _m15_clause(gd, ld, proc, :s13m15_s, :s13m15_sa)
    clause.flags |= LK.SSU_COMMIT_CLAUSE                    # Head => Body
    @test _m15_refs(gd, :s13m15_sa) == 2
    @test LK.assertDefinition!(gd, ld, proc.definition, clause, LK.CL_END) === nothing
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    @test _m15_refs(gd, :s13m15_sa) == 1
end

# pl-wam.c destroyLocalDefinition -> pl-proc.c destroyDefinition: the instance is registered as dirty and clause GC frees its clauses. The trunk's row
# S13CLIT-threadlocal-double has no line here: rows TGH-3 to TGH-5 of tools/mutants/S13TGTHOLD.py.
@testset "a destroyed thread-local instance leaves its clauses to clause GC, which frees them once" begin
    gd, ld = _m15_engine()
    _m15_fact!(gd, ld, _m15_proc(gd, :s13m15_h), :s13m15_h, :s13m15_ta)
    proc = _m15_proc(gd, :s13m15_t)
    def = proc.definition
    def.flags |= LK.P_THREAD_LOCAL
    def.local_ === nothing && (def.local_ = LK.new_ldef_vector(_M15))
    _m15_fact!(gd, ld, proc, :s13m15_t, :s13m15_ta)
    @test _m15_refs(gd, :s13m15_ta) == 2
    LK.destroyLocalDefinition(gd, def, ld.thread_info.pl_tid)
    @test _m15_refs(gd, :s13m15_ta) == 2
    @atomic gd._generation += 1         # a clause erased in the current generation is not garbage
    @test LK.pl_garbage_collect_clauses!(gd, ld)
    @test _m15_refs(gd, :s13m15_ta) == 1
end

# pl-proc.c:3790 setThreadLocalDefinition, pl-wam.c getLocalProcDefinition. The files of these functions go on to rows with two threads, which wait
# for ever when either is wrong; here nothing waits.
@testset "thread_local sets its flags, and the definition of the calling thread is its own instance" begin
    gd, ld = _m15_engine()
    def = _m15_proc(gd, :s13m15_tl).definition
    @test LK.setThreadLocalDefinition!(ld, def, true)
    @test def.flags & LK.P_THREAD_LOCAL != 0 && def.flags & LK.P_DYNAMIC != 0
    @test LK.getLocalProcDefinition(gd, ld, def) !== def
end

# pl-thread.c:3644 thread_signal/2: the record of a queued goal lives until the goal ran (the file of the THR-T10 rows has a thread that waits for its
# signal before it comes to this)
@testset "a queued signal's goal holds its atoms" begin
    gd, ld = _m15_engine()
    me = mk_gnd(_M15, Int(ld.thread_info.pl_tid))
    t = _m15_args(ld, me, _m15_e(:atom, lk_sym(_M15, :s13m15_sig)))
    held = _m15_refs(gd, :s13m15_sig)                        # the terms on the stack may hold it too
    @test LK.pl_thread_signal2_va(ld, t, 2, _m15_ctx()) == LK.FTRUE
    @test ld.thread_sig_head !== nothing && _m15_refs(gd, :s13m15_sig) == held + 1
end

# pl-proc.c copy_predicate_clauses: `forAtomsInClause(copy, register_atom_clause)`
@testset "copy_predicate_clauses/2: the copy holds its own reference (S13CLIT-copy-no-register)" begin
    gd, ld = _m15_engine()
    _m15_fact!(gd, ld, _m15_proc(gd, :s13m15_c), :s13m15_c, :s13m15_ca)
    _m15_proc(gd, :s13m15_d)
    @test _m15_refs(gd, :s13m15_ca) == 1
    x = mk_gnd(_M15, 1)
    t = _m15_args(ld, _m15_e(:s13m15_c, x), _m15_e(:s13m15_d, x))
    @test LK.pl_copy_predicate_clauses2_va(ld, t, 2, _m15_ctx()) == LK.FTRUE
    @test _m15_refs(gd, :s13m15_ca) == 2
end

"An engine that closes unreferenced streams in the atom collector, and the text its `user_error` takes."
function _m15_agc_engine()
    gd, ld = _m15_engine()
    errio = IOBuffer()
    serr = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, errio)
    LK.setPrologFlagMask!(ld, LK.PLFLAG_AGC_CLOSE_STREAMS)
    return gd, ld, serr, errio
end
_m15_open(dir, name, mode) = first(LK.Sopen_file(joinpath(dir, name), mode))::LK.IOSTREAM

# pl-file.c release_stream_ref (:787): the read side first, then the write side; gc_close_stream prints the blob, `<stream>(Read,Write)`
@testset "the release slot reads the pair as (read, write) (S13CX-3)" begin
    gd, ld, serr, errio = _m15_agc_engine()
    dir = mktempdir()
    write(joinpath(dir, "in"), "x")
    in, out = _m15_open(dir, "in", "r"), _m15_open(dir, "out", "w")
    r, w = LK.getStreamContext(ld, in), LK.getStreamContext(ld, out)
    @test r != w
    a = LK.blob_handle(LK._stream_blob_term(ld, LK.stream_ref(r, w)))
    @test in.references[] == 1 && out.references[] == 1
    @test LK.release_stream_ref(ld, a)
    @test in.magic != LK.SIO_MAGIC && out.magic != LK.SIO_MAGIC
    LK.Sflush(serr)
    line = "WARNING: AGC: closed <stream>(0x$(string(r; base=16)),0x$(string(w; base=16)))\n"
    @test String(take!(errio)) == line^2
end

# pl-file.c gc_close_stream (:772-781): Slock(Serror), the text, Sunlock(Serror). The atom collector goes on after an exception of a release slot,
# so the slot is called here directly: `Sunlock` of a stream that is not locked is an AssertionError.
@testset "the collector's warning locks user_error (S13GETS6-3)" begin
    gd, ld, serr, errio = _m15_agc_engine()
    out = _m15_open(mktempdir(), "out", "w")
    n = LK.getStreamContext(ld, out)
    a = LK.blob_handle(LK._stream_blob_term(ld, LK.stream_ref(0, n)))
    refs = serr.references[]
    done = try
        LK.release_stream_ref(ld, a)
    catch e
        e isa AssertionError || rethrow()
        false
    end
    @test done
    @test serr.locks == 0 && serr.references[] == refs
    LK.Sflush(serr)
    @test String(take!(errio)) == "WARNING: AGC: closed <stream>(0x$(string(n; base=16)))\n"
end

# pl-file.c restoreStandardStream takes the element of S__iob, which upstream is static. Here a host can close it, and it is made again; a stream
# closed with no engine registered runs no close hook (`freeStream` would have made it again), so its entry is still the closed one.
@testset "a closed process stream is not put back (DIVSTR10-P2)" begin
    gd, ld = _m15_engine()
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer("x"))
    old = LK.process_stream(ld, LK.SNO_USER_INPUT)
    @test LK.restoreStandardStream(ld, LK.SNO_USER_INPUT) === old
    old.magic = LK.SIO_CMAGIC                               # what S__close leaves
    new = LK.restoreStandardStream(ld, LK.SNO_USER_INPUT)
    @test new !== old && new.magic == LK.SIO_MAGIC
    @test LK.process_stream(ld, LK.SNO_USER_INPUT) === new
end

# pl-file.c dieIO: destroyHTablePP(streamContext) frees the context of every stream, its alias names with it; closeFiles leaves out a stream another
# thread has locked (tryGetStream), so that stream's names are there until then.
@testset "dieIO forgets the alias of a stream it could not close (DIVSTR11-S2)" begin
    gd, ld = _m15_engine()
    for sno in (LK.SNO_USER_INPUT, LK.SNO_USER_OUTPUT, LK.SNO_USER_ERROR)
        LK.set_standard_stream!(ld, sno, IOBuffer())
    end
    s = _m15_open(mktempdir(), "locked", "w")
    LK.aliasStream(ld, gd, s, lk_sym(_M15, :s13m15_alias))
    n = s.context
    @test haskey(gd.stream_alias_names, n)
    @test fetch(@async LK.Slock(s)) == 0
    LK.dieIO(ld)
    @test s.magic == LK.SIO_MAGIC                           # not closed
    @test isempty(gd.stream_alias_names)
end

# swipl 10.1.20: open(pipe('sleep 3; echo x'), read, S, [bom(false)]), wait_for_input([S], L, -0.5) gives L = [] at once. The command writes after three
# seconds, which ends a wait that should not be.
@testset "wait_for_input/3 with a negative float does not wait (DIVSTR13-W2)" begin
    gd, ld = _m15_engine()
    s, _ = LK.Sopen_pipe("sleep 3; echo x", "r")
    h, l = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.PL_unify_stream(ld, h, s)
    @test LK.PL_put_nil(ld, l) && LK.PL_cons_list(ld, l, h, l)
    t = LK.PL_new_term_refs(ld, 3)
    @test LK.PL_put_term(ld, t, l)
    @test LK.PL_put_float(ld, t + 2, -0.5)
    @test LK.pl_wait_for_input3_va(ld, t, 3, _m15_ctx()) == LK.FTRUE
    @test LK.PL_get_nil(ld, t + 1)
    LK.Sclose(s)
end

struct _M15Exit <: Exception
    status::Int
end

# src/pl-init.jl `ProcessEnded`: a task with no engine raises the report; upstream's fatalError ends the process, where a library must not end its host's.
# `exit` of an Int is a method of this row's while `f` runs, so that an end of the process is an answer.
@testset "fatalError in a task with no engine does not end the process (S13FATAL1-no-engine)" begin
    Core.eval(Base, :(exit(n::Int) = throw($_M15Exit(n))))
    try
        for f in (() -> LK.fatalError("alone"), () -> LK.fatalError(nothing, "alone"))
            text = Base.invokelatest(no_engine_text, f)
            @test startswith(text, "[FATAL ERROR: at ")
            @test endswith(text, "\n\talone]")
        end
    finally
        Base.delete_method(which(exit, (Int,)))
    end
    @test which(exit, (Int,)).sig === Tuple{typeof(exit), Any}
end

"An index on argument 1 with no bucket, realised and `incomplete` or not."
function _m15_index(incomplete::Bool)
    args = ntuple(i -> LK.iarg_t(i == 1 ? 1 : 0), LK.MAX_MULTI_INDEX)
    return LK.ClauseIndex{_M15}(
        UInt32(2), UInt32(0), UInt32(0), UInt32(0), UInt32(0), false, incomplete, false,
        false, false, args, LK._TOP_POSITION, 0.0f0, LK.gen_t(0), 0,
        LK.ClauseBucket{_M15}[]
    )
end

# pl-index.c completed_index: `ci->incomplete = false; pthread_cond_broadcast()`. No program runs after it here: a call that takes an index would wait for ever.
@testset "completed_index! makes the index complete (S13GCT4-C2)" begin
    gd, _ = _m15_engine()
    ci = _m15_index(true)
    LK.completed_index!(gd, ci)
    @test !ci.incomplete
end

# pl-index.c wait_for_index: `if ( ci->incomplete ) pthread_cond_wait()`
@testset "wait_for_index! does not wait for a complete index (S13GCT4-W2)" begin
    gd, _ = _m15_engine()
    clist = _m15_proc(gd, :s13m15_w).definition.impl_clauses
    ci = _m15_index(false)
    waiter = Threads.@spawn LK.wait_for_index!(gd, ci, clist, nothing)
    @test timedwait(() -> istaskdone(waiter), 20) === :ok
    ts = gd.thread                                          # let a waiter go that should not be one
    lock(() -> notify(ts.index_cond), ts.index_mutex)
    @test timedwait(() -> istaskdone(waiter), 20) === :ok
end

# pl-prologflag.c:2621-2623: gc_thread is `!GD->options.nothreads && truePrologFlag(PLFLAG_GCTHREAD)`. The flag's own value and the mask a new engine
# copies are asked here: current_prolog_flag/2 reads the running engine's mask, which the next line of the kernel clears by itself.
@testset "--no-threads: the flag gc_thread is false for a later engine too (S13THFL-9)" begin
    gd, ld = _m15_engine()
    @test LK.truePrologFlag(LK.PL_local_data{_M15}(gd), LK.PLFLAG_GCTHREAD)
    gd.options.nothreads = true
    LK.apply_options_to_flags!(gd, ld)
    @test !LK.truePrologFlag(ld, LK.PLFLAG_GCTHREAD)
    @test !LK.truePrologFlag(LK.PL_local_data{_M15}(gd), LK.PLFLAG_GCTHREAD)
end
