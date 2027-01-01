# ORIGINAL: (S13DIVHTTP2) white-box: what the streams of packages/http hold and give back, and the engine their callbacks
# run in. The counts are the C's own (websocket.c 137, 270 and 654; cgi_stream.c 171-173 and 338-341 @ 0070431d9b4c):
# Prolog cannot ask for them.
# test/library/test_s13divhttp_wb.jl
# NOT RUN when written (edit-only): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _HW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _HW_PL = raw"""
:- use_foreign_library(foreign(http_stream)).
:- websocket:use_foreign_library(foreign(websocket)).
:- dynamic st/1.
% not named `hook`: that atom is built in, and PL_register_atom counts no built-in atom (pl-atom.c:1596)
s13dh_hook(_, _).
out(S) :- open(lk_s13divhttp_wb, write, S, [type(binary)]).
keep(S) :- assertz(st(S)).
done :- retract(st(S)), close(S).
ws_new :- out(O), websocket:ws_open(O, W, [subprotocol(s13dh_one)]), keep(W).
ws_two :- st(W), websocket:ws_set(W, subprotocol, s13dh_two).
ws_tmo :- st(W), set_stream(W, timeout(2)).
ws_same :- st(W), websocket:ws_set(W, subprotocol, s13dh_two).
ws_bound :- out(O), catch(websocket:ws_open(O, x, [subprotocol(s13dh_one)]), _, true), close(O).
cgi_new :- out(O), cgi_open(O, S, s13dh_hook, [request([method(get), a(s13dh_req)])]),
    set_stream(S, alias(s13dh_cgi)), keep(S).
cgi_req :- st(S), cgi_set(S, request(s13dh_req2)).
cgi_hdr :- st(S), cgi_set(S, header(h(s13dh_hdr))).
cgi_hdr2 :- st(S), cgi_set(S, header(none)).
cgi_bad :- st(S), catch(cgi_set(S, transfer_encoding(1)), error(type_error(atom, 1), _), true).
cgi_good :- st(S), catch(cgi_set(S, transfer_encoding(none)), _, true).
"""

"A fresh database with the program: its global and local data."
function _hw_db()
    gd = LK.PL_global_data{_HW}()
    ld = LK.PL_local_data{_HW}(gd)
    file = joinpath(mktempdir(), "wb.pl")
    write(file, _HW_PL)
    st, ball = LK.load_file!(gd, ld, file)
    @test st === :ok && ball === nothing
    return gd, ld
end

"The goal `user:Name` succeeds once."
function _hw_run(ld, name::Symbol)::Bool
    q = LK.mk_expr(
        _HW, _HW[lk_sym(_HW, Symbol(":")), lk_sym(_HW, :user), lk_sym(_HW, name)]
    )
    return length(LK.query_answers(ld, q)) == 1
end

"The reference count of the atom `name` (the engine's own lookup reference included)."
function _hw_count(ld, name::Symbol)::Int
    w = LK._atom_word!(ld, lk_sym(_HW, name))
    return Int(LK.ATOM_REF_COUNT(@atomic LK.atomValue(ld.atoms, w).references))
end

@testset "websocket.c: a stream holds its subprotocol ($LK_TERM_IMPL)" begin
    cd(mktempdir()) do
        _, ld = _hw_db()
        n1, n2 = _hw_count(ld, :s13dh_one), _hw_count(ld, :s13dh_two)
        @test _hw_run(ld, :ws_new)                              # ws_open: PL_register_atom(subprotocol)
        @test (_hw_count(ld, :s13dh_one), _hw_count(ld, :s13dh_two)) == (n1 + 1, n2)
        @test _hw_run(ld, :ws_two)                              # ws_set: the new one taken, the old one dropped
        @test (_hw_count(ld, :s13dh_one), _hw_count(ld, :s13dh_two)) == (n1, n2 + 1)
        @test _hw_run(ld, :ws_same)                             # the same atom again: one reference
        @test _hw_count(ld, :s13dh_two) == n2 + 1
        @test _hw_run(ld, :done)                                # ws_close: free_ws_context
        @test (_hw_count(ld, :s13dh_one), _hw_count(ld, :s13dh_two)) == (n1, n2)
        @test _hw_run(ld, :ws_bound)                            # ws_open's `error:` closes the stream it made
        @test _hw_count(ld, :s13dh_one) == n1
    end
end

# websocket.c push_timeout/pop_timeout: a timeout of the websocket stream applies to the reading from its parent
@testset "websocket.c: the stream's timeout is the parent's while it is read ($LK_TERM_IMPL)" begin
    cd(mktempdir()) do
        gd, ld = _hw_db()
        @test _hw_run(ld, :ws_new)
        ws = only(
            s for s in gd.stream_table if
            s !== nothing && s.filter !== nothing && s.filter[] isa LK.ws_context
        )
        ctx = ws.filter[]
        ctx.stream.timeout = 7000
        @test ws.timeout < 0                                     # none set: the parent keeps its own
        old = LK.push_timeout(ctx)
        @test (old, ctx.stream.timeout) == (7000, 7000)
        LK.pop_timeout(ctx, old)
        @test _hw_run(ld, :ws_tmo)
        @test (ws.timeout, ctx.stream.timeout) == (2000, 2000)   # set_stream/2 gives it to the whole chain (pl-stream.c Sset_timeout)
        ctx.stream.timeout = 7000                                # the parent's own, set later
        old = LK.push_timeout(ctx)
        @test (old, ctx.stream.timeout) == (7000, 2000)          # milliseconds
        LK.pop_timeout(ctx, old)
        @test ctx.stream.timeout == 7000
        @test _hw_run(ld, :done)
    end
end

@testset "cgi_stream.c: a stream holds its records ($LK_TERM_IMPL)" begin
    cd(mktempdir()) do
        _, ld = _hw_db()
        names = (:s13dh_req, :s13dh_req2, :s13dh_hdr)
        counts() = _hw_count.(Ref(ld), names)
        n = counts()
        hook = _hw_count(ld, :s13dh_hook)
        @test _hw_run(ld, :cgi_new)                             # the records of the hook and the request
        @test counts() == n .+ (1, 0, 0)
        @test _hw_count(ld, :s13dh_hook) == hook + 1
        @test _hw_run(ld, :cgi_req)                             # set_term: the old record is erased
        @test counts() == n .+ (0, 1, 0)
        @test _hw_run(ld, :cgi_hdr)
        @test counts() == n .+ (0, 1, 1)
        @test _hw_run(ld, :cgi_hdr2)
        @test counts() == n .+ (0, 1, 0)
        @test _hw_run(ld, :done)                                # free_cgi_context: the three records
        @test counts() == n
        @test _hw_count(ld, :s13dh_hook) == hook
    end
end

"Whether the CGI stream of the program is locked, and the acquire and release of this question itself."
function _hw_locked(ld)::Bool
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, lk_sym(_HW, :s13dh_cgi))
    s = LK.PL_get_stream_handle(ld, t)::LK.IOSTREAM
    LK.PL_release_stream(ld, s)
    return islocked((s.mutex::LK.recursiveMutex).lock)
end

# cgi_stream.c cgi_set: every error is a `goto out` (upstream 10.1.21).
@testset "cgi_set/2 with a bad encoding releases the stream ($LK_TERM_IMPL)" begin
    cd(mktempdir()) do
        _, ld = _hw_db()
        @test _hw_run(ld, :cgi_new)
        @test !_hw_locked(ld)
        @test _hw_run(ld, :cgi_good)
        @test !_hw_locked(ld)
        @test _hw_run(ld, :cgi_bad)
        @test !_hw_locked(ld)
        @test _hw_run(ld, :done)
    end
end

@testset "the engine a callback runs in ($LK_TERM_IMPL)" begin
    gd = LK.PL_global_data{_HW}()
    ld = LK.PL_local_data{_HW}(gd)
    other = LK.alloc_thread(gd).thread_data::LK.PL_local_data{_HW}
    stranger = LK.PL_local_data{_HW}(LK.PL_global_data{_HW}())
    old = LK.GLOBAL_LD()
    try
        LK.TLD_set_LD(nothing)
        @test LK._callback_ld(gd, ld) === ld                    # the main thread opened the stream
        @test LK._callback_ld(gd, other) === other              # the main engine is not known yet
        LK._set_main_engine!(gd, ld)
        @test LK._callback_ld(gd, other) === ld                 # the main thread, a stream of another
        LK.TLD_set_LD(other)
        @test LK._callback_ld(gd, ld) === other                 # the other thread, a stream of the main one
        @test LK._callback_ld(gd, other) === other
        LK.TLD_set_LD(stranger)
        @test LK._callback_ld(gd, ld) === ld                    # an engine of another database
    finally
        LK.TLD_set_LD(old)
    end
end

"Run `f()` with `user_error` of `ld` on a memory stream: its value and the text written."
function _hw_err(f, ld)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    old = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    v = try
        f()
    finally
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
    end
    LK.Sflush(s)
    b = bufp[]
    text = b === nothing ? "" : String(b[1:sizep[]])
    LK.Sclose(s)
    return v, text
end

@testset "cgi_control and ws_control: a dead handle is EINVAL ($LK_TERM_IMPL)" begin
    gd = LK.PL_global_data{_HW}()
    ld = LK.PL_local_data{_HW}(gd)
    parent() = LK.Sopenmem(
        Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), "w"
    )::LK.IOSTREAM

    ctx = LK.alloc_cgi_context(gd, ld, parent())
    @test LK.Sfilter_control(ctx, LK.SIO_FLUSHOUTPUT, nothing) == 0
    ctx.magic = UInt32(0)
    Libc.errno(0)
    v, text = _hw_err(ld) do
        (LK.Sfilter_control(ctx, LK.SIO_FLUSHOUTPUT, nothing), Libc.errno())
    end
    @test v == (-1, Libc.EINVAL)
    @test text == ""                                            # debuglevel 0
    gd.http_debuglevel = 1
    v, text = _hw_err(ld) do
        LK.Sfilter_control(ctx, LK.SIO_FLUSHOUTPUT, nothing)
    end
    @test v == -1
    @test text == "OOPS: cgi_control($(LK.SIO_FLUSHOUTPUT)): invalid handle\n"
    gd.http_debuglevel = 0

    ctx = LK.alloc_cgi_context(gd, ld, parent())                # the original stream is closed
    ctx.stream.magic = LK.SIO_CMAGIC
    @test LK.Sfilter_control(ctx, LK.SIO_FLUSHOUTPUT, nothing) == -1

    w = LK.alloc_ws_context(gd, ld, parent(), lk_sym(_HW, :null))
    @test LK.Sfilter_control(w, LK.SIO_FLUSHOUTPUT, nothing) == 0
    # a memory stream refuses a change of encoding (pl-stream.c Scontrol_memfile)
    @test LK.Sfilter_control(w, LK.SIO_SETENCODING, Ref(LK.ENC_UTF8)) == -1
    w.magic = Int32(0)
    Libc.errno(0)
    @test LK.Sfilter_control(w, LK.SIO_FLUSHOUTPUT, nothing) == -1
    @test Libc.errno() == Libc.EINVAL
end
