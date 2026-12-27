# ORIGINAL: white-box rows for mutants no test caught in CI (lists LANED7, LANED6, LANED2, LB7C, LEFTROWS18): no swipl-devel counterpart.
# test/files/test_s13mut12.jl: each testset names its mutants. No row can wait for ever or end the process under its mutant: a stream that has
# nothing more has a time limit, a process end is recorded (`gd.halt_exit = false`) and is an answer here.
# Expected values: swipl 10.1.20, asked with the goal in the comment of the row; else the C of the pin, with its line.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _M12 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database, its local data and an open foreign frame; a process end is recorded and raises."
function _m12_new()
    gd = LK.PL_global_data{_M12}()
    ld = LK.PL_local_data{_M12}(gd)
    ld.GD = gd
    gd.halt_exit = false
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"The answer of `f()`; a process end that `f` asks for is an answer too."
function _m12_try(f)
    try
        return f()
    catch e
        e isa LK.ProcessEnded || rethrow()
        return "ended: " * e.msg
    end
end

"The name of the pending exception's formal term, which is taken away; `none` without one."
function _m12_error(ld)::String
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return "none"
    name = sym_text(child(child(lk_answer(ld, ex), 2), 1))
    LK.PL_clear_exception(ld)
    return name
end

"The first call of a predicate."
_m12_ctx() = LK.foreign_context{_M12}(LK.FRG_FIRST_CALL, UInt(0), nothing)

"`f(s)` on an input stream that has read nothing yet: `text` is there, no more comes, no end of file, a limit of 0.3 s."
function _m12_quiet(f, text::String)
    p = Base.Pipe()
    Base.link_pipe!(p; reader_supports_async=true, writer_supports_async=true)
    try
        write(p.in, text)
        s = LK.Snew(
            LK.Sjulia_io(p.out, false), LK.SIO_INPUT | LK.SIO_FBUF | LK.SIO_TEXT,
            LK.Siofunctions
        )
        s.encoding = LK.ENC_UTF8
        s.timeout = 300                                         # ms
        return f(s)
    finally
        close(p)
    end
end

"`peek_string(S, len, X)`: the status, the text of X, the error, the size of the buffer after it."
function _m12_peek(text::String, len::Int)
    _, ld = _m12_new()
    return _m12_quiet(text) do s
        t = LK.PL_new_term_refs(ld, 3)
        @test LK.PL_unify_stream(ld, t, s)
        LK.PL_put_integer(ld, t + 1, len)
        rc = LK.pl_peek_string3_va(ld, t, 3, _m12_ctx()) == LK.FTRUE
        x = lk_answer(ld, t + 2)
        return rc, kind(x) === GND ? String(lk_value(x)) : "_", _m12_error(ld), s.bufsize
    end
end

# open(pipe('printf abcdef; exec sleep 2'),read,S), set_stream(S,timeout(0.3)), peek_string(S,6,X): X = "abcdef" at once
@testset "peek_string/3 does not ask for more than Len characters (LD7-1)" begin
    @test _m12_peek("abcdef", 6)[1:3] == (true, "abcdef", "none")
end

# the same with peek_string(S,50,X): timeout_error(read,S)
@testset "peek_string/3 reports the error of the stream (LD7-5)" begin
    @test _m12_peek("abcdef", 50)[1:3] == (false, "_", "timeout_error")
end

# open(pipe('yes | head -c 4096; exec sleep 2'),read,S), set_stream(S,timeout(0.3)), peek_string(S,5000,X): timeout_error(read,S), then
# stream_property(S,buffer_size(8192)). Without the second buffer the full one is asked again, for ever if there were no limit.
@testset "peek_string/3 doubles a full buffer (LD7-2)" begin
    @test _m12_peek("y\n"^2048, 5000) == (false, "_", "timeout_error", 8192)
end

"`copy_stream_data(in, out, len)`: its answer and the error."
function _m12_copy(ld, in, out, len::Int)
    t = LK.PL_new_term_refs(ld, 3)
    @test LK.PL_unify_stream(ld, t, in) && LK.PL_unify_stream(ld, t + 1, out)
    LK.PL_put_integer(ld, t + 2, len)
    rc = LK.pl_copy_stream_data3_va(ld, t, 3, _m12_ctx()) == LK.FTRUE
    return rc, _m12_error(ld)
end

"A memory stream to write to, and its text so far."
function _m12_out()
    buf, size = Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0)
    s = LK.Sopenmem(buf, size, "w")
    s.encoding = LK.ENC_UTF8
    return s, () -> (LK.Sflush(s); String(buf[][1:size[]]))
end

# open_string("abcdef",I), with_output_to(string(R),(current_output(O),copy_stream_data(I,O,3))): R = "abc"
@testset "copy_stream_data/3 copies Len characters and leaves the rest (LD7-8)" begin
    _, ld = _m12_new()
    out, text = _m12_out()
    in = LK.Sopen_string(Vector{UInt8}("abcdef"), 6, "r")
    @test _m12_copy(ld, in, out, 3) == (true, "none")
    @test text() == "abc"
    @test LK.Sgetcode(in) == Int('d')
end

# open(pipe('printf abcdef; exec sleep 2'),read,S), set_stream(S,timeout(0.3)), open_null_stream(O), copy_stream_data(S,O,9): timeout_error(read,S)
@testset "copy_stream_data/3 reports the error of the input (LD7-10)" begin
    _, ld = _m12_new()
    out, text = _m12_out()
    @test _m12_quiet(s -> _m12_copy(ld, s, out, 9), "abcdef") == (false, "timeout_error")
    @test text() == "abcdef"
end

# open('/dev/full',write,S,[buffer(false)]), open_string("abcdef",I), copy_stream_data(I,S,3): it does not succeed
@testset "copy_stream_data/3 reports the error of the output (LD7-11)" begin
    _, ld = _m12_new()
    out, _ = LK.Sopen_file("/dev/full", "w")
    @test out isa LK.IOSTREAM
    LK.Ssetbuffer(out, nothing, 0)
    out.flags = (out.flags & ~(LK.SIO_FBUF | LK.SIO_LBUF)) | LK.SIO_NBUF
    in = LK.Sopen_string(Vector{UInt8}("abcdef"), 6, "r")
    @test !_m12_copy(ld, in, out, 3)[1]
end

# pl-file.c:6353-6451, the PRED_DEF table. The table is asked itself, and the database booted from it.
@testset "protocol/1 is in the table of pl-file.c and in the system module (LD7-24)" begin
    defs = [e for e in LK.PL_predicates_from_file if e.predicate_name == "protocol"]
    @test [(e.arity, e.function_) for e in defs] == [(1, LK.pl_protocol1_va)]
    gd, _ = _m12_new()
    key = LK.sym_key(lk_sym(_M12, :protocol))
    proc = LK.isCurrentProcedure(key, 1, LK.MODULE_system(gd))
    @test proc !== nothing && LK.isDefinedProcedure(gd, proc)
end

"Stream functions whose control function answers SIO_GETSIZE with a negative size and no error."
struct _M12Sized <: LK.AbstractSfilter end
function LK.Sfilter_control(::_M12Sized, op::Int, arg)::Int
    op == LK.SIO_GETSIZE || return -1
    arg[] = Int64(-1)
    return 0
end

# pl-stream.c:2021, Ssize returns what the control function of a foreign stream answers; pl-file.c:6262-6278, a negative size without an
# error of the stream is permission_error(reposition, stream, S). Every other negative size comes with an error of the stream.
@testset "\$size_stream/2 without a size is a permission error to reposition (LD6-8)" begin
    _, ld = _m12_new()
    s = LK.Snew(_M12Sized(), LK.SIO_INPUT | LK.SIO_FBUF, LK.Sfilterfunctions)
    t = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_unify_stream(ld, t, s)
    @test LK.pl_size_stream2_va(ld, t, 2, _m12_ctx()) == LK.FFALSE
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    formal = child(lk_answer(ld, ex), 2)
    @test [sym_text(child(formal, i)) for i in 1:3] ==
        ["permission_error", "reposition", "stream"]
    LK.PL_clear_exception(ld)
end

# tmp_file(x,F), open(F,write,S), close(S), see(F), see(user), seeing(X): X = user
@testset "see(user) takes the input back from a file (LD2-6)" begin
    _, ld = _m12_new()
    path = joinpath(mktempdir(), "see.txt")
    write(path, "a. b. ")
    t = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, t, lk_sym(_M12, Symbol(path)))
    LK.PL_put_atom(ld, t + 1, lk_sym(_M12, :user))
    @test LK.pl_see(ld, t)
    @test LK.Scurin(ld) !== LK.Suser_input(ld)
    @test LK.pl_see(ld, t + 1)
    @test LK.Scurin(ld) === LK.Suser_input(ld)
end

"`PL_initialise_tail!` with the option `set!` makes, `goal` of the system module being its `body`/0: the recorded halts."
function _m12_halts(set!, goal::Symbol, body::Symbol)
    gd, ld = _m12_new()
    system = LK.MODULE_system(gd)
    proc(name) = LK.isCurrentProcedure(LK.sym_key(lk_sym(_M12, name)), 0, system)
    proc(goal).definition = proc(body).definition
    set!(gd.options)
    @test !LK.PL_initialise_tail!(gd, ld)
    return gd.halt_exited
end

# pl-init.c:1672-1680: `int status = prologToplevel(PL_new_atom("$compile")) ? 0 : 1; PL_halt(status); fail;`. The library's '$compile'
# ends in halt/0 itself, so its own runs do not reach that PL_halt; one that only succeeds or fails does.
@testset "-c halts with the status of \$compile (LB7C-5)" begin
    @test _m12_halts(o -> o.compile = true, Symbol("\$compile"), Symbol("true")) == [0]
    @test _m12_halts(o -> o.compile = true, Symbol("\$compile"), :fail) == [1]
end

# the same place: a halt in '$config' (toplevel.pl:1168, `halt(1)`) is the end of the process, PL_halt(status) is not reached.
# A halt that raises is no success of the query, so a second one would record the status 1.
@testset "a halt inside \$config is the only one (LB7C-8)" begin
    @test _m12_halts(o -> o.config = "sh", Symbol("\$config"), :halt) == [0]
end

# pl-wam.c:3269-3277: `if ( qf->magic == QID_MAGIC ) return consTermRef(argFrameP(&qf->frame, 0));`
@testset "PL_query_arguments answers for an open query (LEFTROWS18-Q1)" begin
    gd, ld = _m12_new()
    proc = LK.isCurrentProcedure(LK.sym_key(lk_sym(_M12, :atom)), 1, LK.MODULE_system(gd))
    a = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_atom(ld, a, lk_sym(_M12, :abc))
    qid = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NORMAL, proc, a)
    r = _m12_try(() -> LK.PL_query_arguments(ld, qid))
    @test r == qid + LK.QF_FRAME + LK.SIZEOF_LOCALFRAME
    r isa Int && r > 0 && @test sym_text(lk_answer(ld, r)) == "abc"
    LK.PL_cut_query(ld, qid)
end

# pl-wam.c:378, PL_open_signal_foreign_frame: `fr->parent = fli_context; ... fli_context = fr;`. The frame is not closed: without the
# second assignment closing it ends the process.
@testset "PL_open_signal_foreign_frame makes its frame the current one (LEFTROWS18-S7)" begin
    _, ld = _m12_new()
    before = ld.fli_context
    @test LK.PL_open_signal_foreign_frame(ld, true) != 0
    @test ld.fli_context != before
    @test ld.fliframes[ld.fli_context].parent == before
end
