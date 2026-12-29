# ORIGINAL: white-box rows for mutants no test caught (the drawn lists on the twelfth upload): no swipl-devel counterpart.
# test/core_lang/test_s13rows12_wb.jl: each testset names its mutants (their lists: tools/mutants). No row can wait for ever or end the
# process under its mutant: a wait has a signal pending, a process end is recorded (`gd.halt_exit = false`) and raises.
# Expected values are read from the C of the pin: a Prolog program sees none of these states.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _R12 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database, its local data and an open foreign frame; a process end is recorded and raises."
function _r12_new(program::String="")
    gd = LK.PL_global_data{_R12}()
    ld = LK.PL_local_data{_R12}(gd)
    ld.GD = gd
    gd.halt_exit = false
    if !isempty(program)
        path = joinpath(mktempdir(), "rows12.pl")
        write(path, program)
        st, ball = LK.load_file!(gd, ld, path)
        @test st === :ok && ball === nothing
    end
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"The definition of `name/arity` in `user`."
_r12_def(gd, name::Symbol, arity::Int) =
    LK.isCurrentProcedure(LK.sym_key(lk_sym(_R12, name)), arity, LK.MODULE_user(gd)).definition

"The references of the atom of the word `w`."
_r12_refs(ld, w) =
    LK.ATOM_REF_COUNT(@atomic LK.fetchAtomArray(ld.atoms, LK.indexAtom(w)).references)

"One atom collection; the words above the top of the local stack, which the scan reads too, are emptied first."
function _r12_collect!(gd, ld)
    @atomic ld.atoms_unregistering = 0
    fill!(view(ld.slots, (ld.lTop + 1):length(ld.slots)), LK.word(0))
    @test LK.pl_garbage_collect_atoms(gd, ld) === true
    return nothing
end

"The number of answers of `user:Goal`."
function _r12_count(ld, goal)::Int
    q = LK.mk_expr(_R12, _R12[lk_sym(_R12, Symbol(":")), lk_sym(_R12, :user), goal])
    return count(_ -> true, LK.query_answers(ld, q))
end

@testset "_position_list makes room for its reference (S13CIFIX14-1)" begin
    _, ld = _r12_new()
    refs = (LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld))
    for (i, r) in enumerate(refs)
        LK.PL_put_int64(ld, r, i)
    end
    while ld.lTop < ld.lMax
        LK.PL_new_term_ref(ld)
    end
    lmax = ld.lMax
    l = LK._position_list(ld, refs)
    @test l != 0 && ld.lMax > lmax && ld.lTop <= ld.lMax
    head, tail = LK.PL_new_term_ref(ld), LK.PL_copy_term_ref(ld, l)
    for i in 1:2
        @test LK.PL_get_list(ld, tail, head, tail) && LK.PL_get_integer(ld, head) == i
    end
    @test LK.PL_get_nil(ld, tail)
end

@testset "use_foreign_library/2 answers as use_foreign_library/1" begin
    _, ld = _r12_new("""
    u1 :- use_foreign_library(foreign(double_metaphone)).
    u2 :- use_foreign_library(foreign(porter_stem), []).
    """)
    @test _r12_count(ld, lk_sym(_R12, :u1)) == 1
    @test _r12_count(ld, lk_sym(_R12, :u2)) == 1
end

# The wrapper's body names no closure and a predicate of arity 0 makes no functor `Closure/N`, which would count the closure too: the
# supervisor alone holds it (pl-wrap.c: `PL_register_atom(aref)`).
@testset "a wrapper supervisor counts its closure (S13BLOBREL BR-C4)" begin
    gd, ld = _r12_new("""
    :- use_module(library(prolog_wrap)).
    p.
    p.
    :- wrap_predicate(p, rows12, _, true).
    un :- unwrap_predicate(p/0, rows12).
    """)
    def = _r12_def(gd, :p, 0)
    at = findfirst(==(LK.S_CALLWRAPPER), def.codes)
    @test at !== nothing
    w = def.codes[at + 2]
    @test _r12_count(ld, lk_sym(_R12, :p)) == 1             # the wrapper's one answer
    _r12_collect!(gd, ld)
    @test _r12_refs(ld, w) == 1
    @test LK.closure_of_word(gd, w) !== nothing
    @test _r12_count(ld, lk_sym(_R12, :un)) == 1
    @test _r12_count(ld, lk_sym(_R12, :p)) == 2             # the clauses again
end

@testset "a released record reference has no number (S13BLOBREL BR-R2)" begin
    gd, ld = _r12_new()
    k = LK._atom_word!(ld, lk_sym(_R12, :rows12_key))
    t, v = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.PL_put_int64_api(ld, v, 1) && LK.PL_record_az(ld, k, v, t, LK.RECORDZ)
    r = LK.recref_record(gd, LK.PL_get_atom(ld, t))
    n = r.serial
    @test n != 0 && gd.record_refs[n] === r
    LK.PL_put_nil(ld, t)
    _r12_collect!(gd, ld)
    @test gd.record_refs[n] === nothing && r.record !== nothing
    @test r.serial == 0
end

# pl-vmi.c S_THREAD_LOCAL: `setFramePredicate(FR, DEF)` with the thread's own definition
@testset "the frame of a thread-local call names the thread's definition (S13BRK2-V2)" begin
    gd, ld = _r12_new("""
    :- thread_local tl/1.
    q(X) :- tl(X), true.
    fill :- assertz(tl(1)), assertz(tl(2)).
    """)
    @test _r12_count(ld, lk_sym(_R12, :fill)) == 1
    def = _r12_def(gd, :tl, 1)
    own = LK.localDefinition(gd, ld, def)
    @test own !== def
    a = LK.PL_new_term_ref(ld)
    proc = LK.isCurrentProcedure(LK.sym_key(lk_sym(_R12, :q)), 1, LK.MODULE_user(gd))
    qid = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, a)
    @test LK.PL_next_solution(gd, ld, qid) != 0
    @test LK.PL_get_integer(ld, a) == 1                     # the frame of tl/1 stays: it has a second clause
    preds = [f.predicate for f in ld.frames if f.predicate === def || f.predicate === own]
    @test preds == [own]
    LK.PL_close_query(ld, qid)
end

@testset "a read of a pipe's writing end answers EBADF (S13CIFIX16-2)" begin
    p = Base.Pipe()
    Base.link_pipe!(p; reader_supports_async=true, writer_supports_async=true)
    @test p.in isa Base.PipeEndpoint && isopen(p.in) && !isreadable(p.in)
    h = LK.Sjulia_io(p.in, false)
    Base.Libc.errno(0)
    @test LK.Sread_julia_io(h, zeros(UInt8, 8), 1, 8) == -1
    @test Base.Libc.errno() == Base.Libc.EBADF
    close(p.in)
    close(p.out)
end

# A signal is pending, so that a wait ends with EINTR here
@testset "a read of a descriptor open for writing only is not waited for (S13CIFIX24-1)" begin
    _, ld = _r12_new()
    fds = zeros(Cint, 2)
    @test ccall(:pipe, Cint, (Ptr{Cint},), fds) == 0
    r, _ = LK.Sfdopen(Int(fds[1]), "r")
    w, _ = LK.Sfdopen(Int(fds[2]), "r")
    r.ld = w.ld = ld
    await(s, fd) = LK.S__await_fd(LK.S__julia_io(s), fd, LK._POLLIN, s)
    @atomic ld.gc.sig_pending |= LK.SIGMASK_MASK(10)
    @test await(r, fds[1]) == -1                            # the control: the other end does wait
    @test await(w, fds[2]) == 0
    @atomic ld.gc.sig_pending = UInt64(0)
    LK.Sclose(w)
    LK.Sclose(r)
end

"Run `f(t)` with a reference on the local stack that no foreign frame counts, as an argument of the running frame is none."
function _r12_uncounted(f, ld; close::Bool=true)
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    fr = ld.fliframes[LK.fliFrameOfFid(ld, fid)]
    fr.size = 0
    f(t)
    fr.size = 1
    close && LK.PL_close_foreign_frame(ld, fid)
    return nothing
end

@testset "a recorded term goes to a reference no foreign frame counts (S13CIFIX5-1, S13CIFIX17-5)" begin
    _, other = _r12_new()                                   # the control: a checked call refuses it (it ends this engine's use)
    @test LK.validateAPI(other)
    _r12_uncounted(
        t -> @test_throws(LK.ProcessEnded, LK.PL_is_compound(other, t)), other; close=false
    )
    _, ld = _r12_new()
    v, gen, ret = (LK.PL_new_term_ref(ld) for _ in 1:3)
    @test LK.PL_put_int64_api(ld, v, 7)
    f = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, lk_sym(_R12, :ret)), 1)
    @test LK.PL_cons_functor_v(ld, ret, f, v)
    rec = LK.PL_record(ld, ret)
    _r12_uncounted(ld) do t
        @test LK._tbl_recorded(ld, rec, t)                  # pl-tabling.c:76: put_fastheap checks no handle
        @test LK.generalise_answer_substitution(ld, t, gen) # isTerm(*p), no check of the handle either
    end
    @test LK.PL_is_functor(ld, gen, lk_sym(_R12, :ret), 1)
    LK.PL_erase(ld, rec)
end

# pl-init.c:2209: the header starts with TWO line ends, after the line end of the line before it; a search for the two alone is not enough
@testset "the first stack header of a report has two line ends in front (INIT2b-A10)" begin
    gd, ld = _r12_new()
    bufp, sizep = Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    old = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    try
        LK.printCrashContext(gd, ld, "ROWS12")
    finally
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = ld.S__iob[LK.SNO_USER_ERROR + 1] = old
    end
    LK.Sclose(s)
    out = String(bufp[]::Vector{UInt8})
    @test occursin(
        r"\nThread: [^\n]*\n([^\n]+\n)?\n\nPROLOG STACK \(without arguments\):\n", out
    )
end

# The rows of test_flag_encoding_swipl.jl run on the task's own engine, where a stream made without `ld` takes the same flag; here the task
# is attached to another engine, whose flag is `accept`, or to none.
@testset "a new stream takes unicode_atoms from the engine that runs (S13CU-10, -11, -12)" begin
    before = LK.GLOBAL_LD()
    gd, ld = _r12_new()
    _, other = _r12_new()
    ld.unicode_atoms = LK.S_UATOMS_REJECT
    other.unicode_atoms = LK.S_UATOMS_ACCEPT
    ctx = LK.foreign_context{_R12}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    try
        for slot in (other, nothing)
            LK.TLD_set_LD(slot)
            t = LK.PL_new_term_ref(ld)
            @test LK.pl_open_null_stream1_va(ld, t, 1, ctx) == LK.FTRUE
            s = LK.PL_get_stream_handle(ld, t)
            @test s.unicode_atoms === LK.S_UATOMS_REJECT
            LK.releaseStream(s)
            LK.Sclose(s, ld)

            a = LK.PL_new_term_refs(ld, 4)
            @test LK.PL_unify_atom_chars(ld, a, UInt8[]) &&
                LK.PL_unify_atom_chars(ld, a + 1, codeunits("text"))
            @test LK.pl_tmp_file_stream4_va(ld, a, 4, ctx) == LK.FTRUE
            s = LK.PL_get_stream_handle(ld, a + 3)
            @test s.unicode_atoms === LK.S_UATOMS_REJECT
            LK.releaseStream(s)
            LK.Sclose(s, ld)

            to = LK.PL_new_term_ref(ld)                     # string(_), as with_output_to/2 gets it
            @test LK.PL_unify_functor(ld, to, lk_sym(_R12, :string), 1)
            redir = LK.redir_context()
            @test LK.setupOutputRedirect(ld, to, redir, false)
            @test redir.stream.unicode_atoms === LK.S_UATOMS_REJECT
            LK.discardOutputRedirect(ld, redir)
        end
    finally
        LK.TLD_set_LD(before)
    end
end

# pl-init.c PL_cleanup: `debugmode(false, NULL)`, "avoid recursive tracing". `query_loop` starts with `resetTracer`, which ends the mode without a
# word, so the message alone shows the call: swipl 10.1.20 with this hook prints it for `debug, halt` and not for `halt`.
@testset "PL_cleanup ends the debug mode with its message (S13CLEAN1-P5)" begin
    for on in (true, false)
        gd, ld = _r12_new("""
        :- multifile user:message_hook/3.
        :- dynamic m/1.
        user:message_hook(debug_mode(B), silent, _) :- assertz(m(B)), fail.
        off :- m(false).
        """)
        on && @test LK.debugmode(ld, true, nothing, UInt32(0)) && ld.debugstatus_debugging
        @test _r12_count(ld, lk_sym(_R12, :off)) == 0
        @test LK.PL_cleanup(gd, ld, Int(LK.PL_CLEANUP_NO_RECLAIM_MEMORY)) ==
            LK.PL_CLEANUP_SUCCESS
        @test !ld.debugstatus_debugging
        @test _r12_count(ld, lk_sym(_R12, :off)) == (on ? 1 : 0)
    end
end

# pl-setup.c init_stack: `s->min_free = 256*sizeof(word)`, whatever `prolog_stack_property/2` had set before
@testset "allocStacks starts min_free again (S13DIVGC-F5)" begin
    _, ld = _r12_new()
    stacks = (ld.gc.global_policy, ld.gc.trail_policy)
    foreach(s -> s.min_free = 7777, stacks)
    LK.freeStacks!(ld)
    @test LK.allocStacks!(ld)
    @test all(s -> s.min_free == LK.STACK_MIN_FREE, stacks)
end

# pl-trace.c debugmode: `validUserStreams() && printMessage(ATOM_silent, …)`
@testset "debugmode without user streams answers false (S13DIVGC-T5)" begin
    _, ld = _r12_new()
    streams = copy(ld.IO_streams)
    @test LK.debugmode(ld, true, nothing, UInt32(0))        # the control: with them it is true
    fill!(ld.IO_streams, nothing)
    @test !LK.debugmode(ld, false, nothing, UInt32(0))
    @test !ld.debugstatus_debugging
    copyto!(ld.IO_streams, streams)
end

# pl-thread.c get_thread: the alias of an engine that has ended stays in the table while another thread may have its id
@testset "the alias of an ended engine names no thread (S13DIVTHR-9)" begin
    gd, ld = _r12_new()
    self = gd.thread.infos[1]
    h = LK.create_thread_handle(gd, self)
    @test h.alias !== nothing && h.engine_id == 1           # `main`
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, t, h.alias) !== false &&
        LK.get_thread(ld, t, false) === self
    h.info = nothing                                        # as free_thread_info leaves the handle of an ended engine
    @test LK.get_thread(ld, t, false) === nothing
    h.info = self
end

"The kind of the pending `error(existence_error(Kind, _), _)`, which is then cleared."
function _r12_existence(ld)::String
    formal, a = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0 && LK._PL_get_arg(ld, 1, ex, formal)
    @test LK.PL_is_functor(ld, formal, lk_sym(_R12, :existence_error), 2)
    LK._PL_get_arg(ld, 1, formal, a)
    kind = sym_text(LK.PL_get_atom(ld, a))
    LK.PL_clear_exception(ld)
    return kind
end

# No thread is started: a message to one that found no queue would leave the test waiting for it
@testset "the queue a thread's blob names, and none for an ended thread's (S13DIVTHR-10, -11)" begin
    gd, ld = _r12_new()
    info = gd.thread.infos[1]
    h = LK.create_thread_handle(gd, info)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_atom(ld, t, h.symbol)
    @test LK.get_message_queue_unlocked(ld, t) === gd.thread.main_messages
    h.info = nothing                                        # as free_thread_info leaves the handle of an ended thread
    @test LK.get_message_queue_unlocked(ld, t) === nothing
    @test _r12_existence(ld) == "thread"                    # PL_existence_error("thread", t), not a message_queue
    h.info = info
end

# pl-thread.c pl_thread_statistics: `info->has_tid ? ThreadCPUTime(info, CPU_USER) : 0.0`. The main thread has used time for certain; one
# that has done next to nothing reads 0.0 either way (the count is in clock ticks).
@testset "an engine on no thread has no user time (S13DIVTHR3-11)" begin
    gd, first = _r12_new()
    other = LK.PL_local_data{_R12}(gd)
    other.GD = gd
    ctx = LK.foreign_context{_R12}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    info = gd.thread.infos[1]
    @test info.has_tid
    # `first` asks for the record of `other`: an engine reads its own clock without looking at the record
    data = info.thread_data
    info.thread_data = other
    for on in (true, false)
        info.has_tid = on
        a = LK.PL_new_term_refs(first, 3)
        @test LK.PL_unify_atom_chars(first, a, codeunits("main")) &&
            LK.PL_unify_atom_chars(first, a + 1, codeunits("cputime"))
        @test LK.pl_thread_statistics3_va(first, a, 3, ctx) == LK.FTRUE
        @test (LK.PL_get_float(first, a + 2) > 0.0) == on
    end
    info.has_tid = true
    info.thread_data = data
end

# pl-wam.c dbg_discardChoicesAfter (PushVal, PopVal): the cleanup goal's collection moves the ball down, and what the goal writes afterwards
# lies over the place the ball had; without new data the old copy still reads well. swipl 10.1.20 prints x(f(a,b)).
@testset "the pending ball is read where a collection has put it (S13DIVWAM-18)" begin
    _, ld = _r12_new("""
    g :- catch(g2, E, true), E == x(f(a,b)).
    g2 :- numlist(1, 1000, L), length(L, _), g3.
    g3 :- setup_call_cleanup(true, member(_, [1,2]), g4), throw(x(f(a,b))).
    g4 :- catch(throw(y), _, true), garbage_collect, numlist(1, 2000, L), length(L, _).
    """)
    n = ld.gc.stats.totals.collections
    @test _r12_count(ld, lk_sym(_R12, :g)) == 1
    @test ld.gc.stats.totals.collections > n
end

"The registration row of `name/arity` in `table`."
_r12_row(table::Tuple, name::String, arity::Int) =
    only(e for e in table if e.predicate_name == name && e.arity == arity)

# The rows of the C: pl-ext.c:119 `FRG("current_functor", 2, pl_current_functor, NDET)`, pl-trace.c:2919 `PRED_DEF("prolog_choice_attribute", 3,
# prolog_choice_attribute, 0)`, pl-thread.c:9493 `PRED_DEF("thread_property", 2, thread_property, NDET|PL_FA_ISO)`
@testset "three registration rows name their function and flags (S13DK-1, -4, -5)" begin
    r = _r12_row(LK.foreigns, "current_functor", 2)
    @test r.function_ === LK.pl_current_functor && r.flags == LK.PL_FA_NONDETERMINISTIC
    r = _r12_row(LK.PL_predicates_from_trace, "prolog_choice_attribute", 3)
    @test r.function_ === LK.pl_prolog_choice_attribute3_va && r.flags == LK.PL_FA_VARARGS
    r = _r12_row(LK.PL_predicates_from_thread, "thread_property", 2)
    @test r.function_ === LK.pl_thread_property2_va
    @test r.flags == (LK.PL_FA_VARARGS | LK.PL_FA_NONDETERMINISTIC | LK.PL_FA_ISO)
end

# pl-tabling.c update_delay_list: `if ( !isNil(*tail) ) return PL_type_error("delay_list", ...)`
@testset "a delay list that is no list is refused (S13CIFIX4-1)" begin
    gd, ld = _r12_new()
    atrie = LK.trie_create(_R12)
    LK.trie_serial!(gd, atrie)
    wl = LK.new_worklist(ld, atrie)
    wl.predicate = gd.procedures_trie_gen_compiled2.definition::LK.Definition{_R12}
    wl.executing = true
    v, answer, delays = (LK.PL_new_term_ref(ld) for _ in 1:3)
    @test LK.PL_put_atom(ld, v, lk_sym(_R12, :rows12_answer)) !== false
    f = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, lk_sym(_R12, :ret)), 1)
    @test LK.PL_cons_functor_v(ld, answer, f, v)
    LK.PL_put_atom(ld, delays, lk_sym(_R12, :rows12_no_list))
    @test LK.tbl_add_answer(ld, wl, answer, delays) == 0
    formal, a = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0 && LK._PL_get_arg(ld, 1, ex, formal)
    @test LK.PL_is_functor(ld, formal, lk_sym(_R12, :type_error), 2)
    LK._PL_get_arg(ld, 1, formal, a)
    @test sym_text(LK.PL_get_atom(ld, a)) == "delay_list"
end

# pl-trace.c debugmode: `if ( set && ld == LD )`: only the calling engine sends the message; pl-thread.c set_thread_class hands the caller down.
# The messages are counted, so that no row needs an engine whose printing ends the process.
@testset "another engine's debug mode is set without a message (S13ENGR-3, -6)" begin
    gd, ld = _r12_new("""
    :- multifile user:message_hook/3.
    :- dynamic m/1.
    user:message_hook(debug_mode(B), silent, _) :- assertz(m(B)), fail.
    on :- m(true).
    off :- m(false).
    """)
    info = LK.alloc_thread(gd)
    info.status = LK.PL_THREAD_RUNNING
    other = LK.PL_local_data{_R12}(gd)
    other.GD = gd
    info.thread_data = other
    other.thread_info = info
    LK.PL_open_foreign_frame(other)
    messages() = (_r12_count(ld, lk_sym(_R12, :on)), _r12_count(ld, lk_sym(_R12, :off)))
    @test LK.debugmode(other, true, nothing, UInt32(0), ld) && other.debugstatus_debugging
    @test messages() == (0, 0)
    @test LK.debugmode(other, false, nothing, UInt32(0))    # the control: its own call does send it
    @test messages() == (0, 1)
    class = lk_sym(_R12, :rows12_class)
    gd.thread.debug_classes[LK.sym_key(class)] = true
    @test LK.set_thread_class(ld, info, other, class) && other.debugstatus_debugging
    @test messages() == (0, 1)
end

# pl-thread.c destroyLocalDefinitions: `acquire_ldata(info)`. Before a thread is made the record of thread 1 names no engine; it is the caller's.
@testset "a destroyed thread-local predicate leaves the main engine's chain (S13ODD-1)" begin
    gd, ld = _r12_new(":- thread_local tl/1.\n")
    def = _r12_def(gd, :tl, 1)
    @test LK.localDefinition(gd, ld, def) !== def
    @test gd.thread.infos[1].thread_data === nothing
    @test ld.thread_local_definitions.definition === def
    LK.destroyLocalDefinitions(gd, ld, def)
    @test def.local_ === nothing
    @test ld.thread_local_definitions.definition === nothing
end

# pl-mutex.c mutexCreate: `ref->mutex = m`. Nothing else is done with the mutex: one without its record ends the process at its next use.
@testset "a new mutex is entered in the registry (S13QREFS QR-5)" begin
    gd, ld = _r12_new()
    m = LK.mutexCreate(ld, nothing)
    @test gd.thread.mutex_refs[m.serial] === m
end

# pl-file.c pl_see, do_tell: `PL_UNLOCK(L_SEETELL)`. No other thread asks for the mutex without a time limit here: one that waited for a mutex
# that is kept would wait for ever.
@testset "see/1 and tell/1 give L_SEETELL back (S13RECLK RK-12, -13)" for (io, name) in (
    (:in, "see"), (:out, "tell")
)
    gd, ld = _r12_new()
    @test lk_lock_free(gd, LK.L_SEETELL)
    t = LK.PL_new_term_ref(ld)
    s = LK.Sopen_string(Vector{UInt8}("a"), 1, io === :in ? "r" : "w")
    @test LK.PL_unify_stream(ld, t, s)
    a = LK.PL_get_atom(ld, t)
    @test (io === :in ? LK.pl_see(ld, t) : LK.do_tell(ld, t, lk_sym(_R12, :write)))
    @test (io === :in ? LK.Scurin(ld) : LK.Scurout(ld)) === s
    @test lk_lock_free(gd, LK.L_SEETELL)
end

# pl-thread.c freePrologThread: an exception an exit hook leaves is printed, then `PL_clear_exception`
@testset "the exception of an exit hook does not stay in the thread (S13THX TX-8)" begin
    gd, ld = _r12_new()
    raised = Ref(0)
    fn =
        (g, l, c) -> (
            raised[] += 1;
            LK.PL_type_error(l, "rows12_hook", LK.PL_new_term_ref(l));
            nothing
        )
    @test LK.PL_thread_at_exit(gd, ld, fn, :global, true)
    info = LK.alloc_thread(gd)
    e = info.thread_data
    e.GD = gd
    @atomic e.magic = LK.LD_MAGIC                           # started: `initialise_thread`
    info.status = LK.PL_THREAD_RUNNING
    LK.freePrologThread!(gd, e)
    @test raised[] == 1 && !info.in_exit_hooks
    @test e.exception_term == 0
end

# swipl 11.1.0: `stream_pair(user_input, A, B)` binds A only, `stream_pair(Alias, A, B)` of an output stream B only.
@testset "stream_pair/3 of an alias gives its stream the right side (LANED4 LD4-11)" begin
    file = joinpath(mktempdir(), "sp.txt")
    gd, ld = _r12_new(
        """
sp_in :- open('$file', read, S, [alias(sp_i)]), stream_pair(sp_i, A, B), close(S), A == S, var(B).
sp_out :- open('$file', write, S, [alias(sp_o)]), stream_pair(sp_o, A, B), close(S), B == S, var(A).
"""
    )
    @test _r12_count(ld, lk_sym(_R12, :sp_out)) == 1
    @test _r12_count(ld, lk_sym(_R12, :sp_in)) == 1
end

# pl-proc.c maybeUnregisterDirtyDefinition: `if ( ison(def, P_DIRTYREG) && def->impl.clauses.erased_clauses == 0 && ( ison(def, P_DYNAMIC) ||
# no_older_goal(def, ddi) ) )`: the predicate is dynamic, so no goal is asked for.
@testset "a predicate with an erased clause stays registered as dirty (MISC4-G3)" begin
    gd, ld = _r12_new(":- dynamic r12d/1.\nr12d(1).\nr12d(2).\n")
    def = _r12_def(gd, :r12d, 1)
    LK.registerDirtyDefinition!(gd, def)
    @test (def.flags & LK.P_DIRTYREG) != 0
    ddi = LK.ddi_new(def)
    LK.ddi_reset!(ddi)
    old = def.impl_clauses.erased_clauses
    def.impl_clauses.erased_clauses = 1
    LK.maybeUnregisterDirtyDefinition!(gd, def, ddi, ld)
    @test (def.flags & LK.P_DIRTYREG) != 0
    def.impl_clauses.erased_clauses = 0
    LK.maybeUnregisterDirtyDefinition!(gd, def, ddi, ld)
    @test (def.flags & LK.P_DIRTYREG) == 0
    @test old == 0
end

# pl-option.c get_optval, OPT_LOCALE: `if ( !getLocaleEx(val, &l) ) return false`: scanning stops there, an error of a later option is not raised over it.
@testset "an unknown locale ends the reading of the options (DIVSTR4-L1)" begin
    gd, ld = _r12_new()
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, lk_sym(_R12, :r12_no_locale))
    @test LK.get_optval(ld, LK.PL_option_t(:locale, LK.OPT_LOCALE), t) === (false, nothing)
    @test ld.exception_term != 0
    LK.PL_clear_exception(ld)
end

# pl-vmi.c B_UNIFY_FIRSTVAR: setVar(*ARGP). Under occurs_check(true) the two sides go through unify(), which reads the slot: the frame of
# r12fill/6 left numbers in the place of r12uf/1's variables. swipl 11.1.0: true, X = f(1).
@testset "a first variable is empty before its unification with a compound (S13LV6-A5)" begin
    gd, ld = _r12_new(
        """
r12fill(_, _, _, _, _, _).
r12uf(R) :- X = f(R), r12is(X, R).
r12is(f(R), R).
r12run :- r12fill(1, 2, 3, 4, 5, 6), r12uf(1).
r12occ :- set_prolog_flag(occurs_check, true), ( r12run -> true ; set_prolog_flag(occurs_check, false), fail ), set_prolog_flag(occurs_check, false).
"""
    )
    @test LK.B_UNIFY_FIRSTVAR in
        _r12_def(gd, :r12uf, 1).impl_clauses.first_clause.clause.codes
    @test _r12_count(ld, lk_sym(_R12, :r12run)) == 1
    @test _r12_count(ld, lk_sym(_R12, :r12occ)) == 1
end
