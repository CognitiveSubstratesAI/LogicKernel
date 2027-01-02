# ORIGINAL: (S13REST1) the small functions of the packages' C files that had no function of their own here: the text buffers of quote.c,
# redis4pl.c, json.c, ntriples.c and turtle.c, process.c's environment buffer and stack check, time.c's set of threads, nonblockio.c's
# start and end. White box: they are static functions, no predicate shows one alone. NOT RUN when written (edit-only step).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _R1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "S13REST1: text buffers of the packages" begin
    # sgml/quote.c: used_buf counts bytes, also of the wide buffer
    b = LK.init_buf(UInt8[0x01])
    @test isempty(b)
    @test LK.add_char_buf(b, UInt8('a')) && LK.add_str_buf(b, "&lt;")
    @test String(copy(b)) == "a&lt;" && LK.used_buf(b) == 5
    w = LK.init_buf(UInt32[1])
    @test isempty(w)
    @test LK.add_char_bufW(w, Int(0x1f600)) && LK.add_str_bufW(w, "&#9;")
    @test w == UInt32[0x1f600, UInt32('&'), UInt32('#'), UInt32('9'), UInt32(';')] &&
        LK.used_buf(w) == 20
    # redis4pl.c
    cb = UInt8[]
    @test LK.add_byte_charbuf(cb, 0x141) && cb == UInt8[0x41]       # *cb->here++ = c: a char
    LK.empty_charbuf(cb)
    @test isempty(cb)
    # json.c
    t = UInt8[]
    @test LK.put_byte(t, Int(0x141)) == 0 && t == UInt8[0x41]            # (char)c
    @test LK.get_wchar(UInt32[65, 0x1f600], 1) == (2, 65)
    @test LK.get_wchar(UInt32[65, 0x1f600], 2) == (3, 0x1f600)
    # ntriples.c, turtle.c
    for (init, add, size) in (
        (LK.nt_initBuf, LK.nt_addBuf, LK.nt_bufSize),
        (LK.ttl_initBuf, LK.ttl_addBuf, LK.ttl_bufSize)
    )
        s = UInt32[7]
        init(s)
        @test size(s) == 0
        @test add(s, Int(0x1f600)) && add(s, 65) && size(s) == 2 && s == UInt32[0x1f600, 65]
    end
end

@testset "S13REST1: process.c, time.c, nonblockio.c, bdb4pl.c [$(nameof(_R1))]" begin
    gd = LK.PL_global_data{_R1}()
    ld = LK.PL_local_data{_R1}(gd)
    eb = Vector{UInt8}[]
    @test LK.add_ecbuf(eb, Vector{UInt8}("A=1")) && LK.add_ecbuf(eb, Vector{UInt8}("B=")) &&
        length(eb) == 2
    t1 = LK.PL_new_term_ref(ld)
    @test LK.ensure_stack_resources(ld, 10)
    @test LK.PL_new_term_ref(ld) == t1 + 1                          # PL_discard_foreign_frame: the references are gone
    v = BitSet()
    @test !LK.is_set(v, 3) && LK.set_bit(v, 3) && LK.is_set(v, 3) && !LK.is_set(v, 4)
    LK.uninstall_time(gd, ld)
    @test @atomic gd.time_schedule.stop
    @test LK.nbio_debug(5) == 0 && LK.nbio_debug(-1) == 5 && LK.nbio_debug(0) == 5
    @test LK.nbio_init("socket") && LK.nbio_cleanup() == 0 &&
        LK.uninstall_socket() === nothing
    @test LK.uninstall_bdb4pl(gd, ld) === nothing                   # no default environment was opened
    # bdb4pl.c:848-870 (S13LAST): one transaction stack for a thread, dropped when the thread ends
    ld.GD = gd
    st = LK.my_tr_stack(ld)
    @test isempty(st) && LK.my_tr_stack(ld) === st && LK.current_transaction(ld) == C_NULL
    push!(st, LK.bdb_transaction_rec(Ptr{Cvoid}(8), gd.bdb.default_env))
    @test LK.current_transaction(ld) == Ptr{Cvoid}(8)
    @test LK.free_transaction_stack(gd, ld, nothing) === nothing
    @test LK.current_transaction(ld) == C_NULL && isempty(gd.bdb.transactions)
end

# nonblockio.c's `DEBUG` lines. swipl writes them to the standard error of the process; the texts are those of the C, with the
# id of the record for its address.
@testset "S13DIVCLIB4: the debug lines of nonblockio.c, a closed record [$(nameof(_R1))]" begin
    ld = LK.PL_local_data{_R1}(LK.PL_global_data{_R1}())
    data = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    size = Ref(0)
    err = LK.Sopenmem(ld, data, size, "w")
    old = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = err
    ld.S__iob[LK.SNO_USER_ERROR + 1] = err
    hex(n) = "0x" * string(n; base=16)
    me = LK.PL_thread_self(ld)
    addr = zeros(UInt8, 16)                                         # struct sockaddr_in: 127.0.0.1, any port
    addr[1] = 0x02
    addr[5] = 127
    addr[8] = 1
    want = String[]
    try
        quiet = LK.nbio_socket(ld, LK.AF_INET, LK.SOCK_STREAM, Cint(0))     # level 0: no line
        @test LK.closeSocket(quiet, ld) == 0
        LK.nbio_debug(3)
        master = LK.nbio_socket(ld, LK.AF_INET, LK.SOCK_STREAM, Cint(0))
        push!(want, "[$me]: allocSocket($(master.socket)) --> $(hex(master.id))")
        @test LK.nbio_bind(ld, master, addr) == 0
        @test LK.nbio_listen(ld, master, 5) == 0
        len = Ref{Cuint}(16)
        @test ccall(
            :getsockname, Cint, (Cint, Ptr{UInt8}, Ref{Cuint}), master.socket, addr, len
        ) == 0
        client = LK.nbio_socket(ld, LK.AF_INET, LK.SOCK_STREAM, Cint(0))
        push!(want, "[$me]: allocSocket($(client.socket)) --> $(hex(client.id))")
        @test LK.nbio_connect(ld, client, addr) == 0
        slave = LK.nbio_accept(ld, master, zeros(UInt8, 16))
        @test slave isa LK.plsocket
        fd = slave.socket
        push!(want, "[$me] calling accept($(master.socket))")
        push!(want, "[$me] accept($(master.socket)) --> $fd")
        push!(want, "[$me]: allocSocket($fd) --> $(hex(slave.id))")

        @test LK.nbio_close_input(slave, ld) == 0                   # it has no stream: only the line
        push!(want, "[$me]: nbio_close_input($(hex(slave.id)), flags=$(hex(slave.flags)))")
        @test LK.nbio_close_output(slave, ld) == 0
        push!(want, "[$me]: nbio_close_output($(hex(slave.id)), flags=$(hex(slave.flags)))")
        @test LK.closeSocket(slave, ld) == 0
        push!(want, "Closing $(hex(slave.id)) ($fd)")
        push!(want, "closeSocket($(hex(slave.id))=$fd): closesocket() returned 0")
        @test LK.closeSocket(slave, ld) == -1                       # closed
        push!(want, "Closing $(hex(slave.id)) (-1)")
        push!(want, "OOPS: closeSocket($(hex(slave.id))) s->magic = 953827117")

        LK.nbio_debug(1)
        @test LK.need_retry(ld, 4) && LK.need_retry(ld, 11) && !LK.need_retry(ld, 22)
        push!(want, "need_retry(4): " * Libc.strerror(4))
        push!(want, "need_retry(11): " * Libc.strerror(11))
        @test LK.closeSocket(client, ld) == 0                       # a line of level 2: none
        @test LK.closeSocket(master) == 0
    finally
        LK.nbio_debug(0)
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
        LK.Sclose(err, ld)
    end
    lines = split(String(data[][1:size[]]), '\n'; keepempty=false)
    # `need_retry` of `nbio_connect` and `nbio_accept` may have a line of its own when a signal comes in
    filter!(l -> !startswith(l, "need_retry(") || l in want, lines)
    @test lines == want

    shut = LK.nbio_socket(ld, LK.AF_INET, LK.SOCK_STREAM, Cint(0))
    @test LK.nbio_closesocket(ld, shut) == 0
    for f in (LK.closeSocket, LK.nbio_close_input, LK.nbio_close_output)
        rc, errno = f(shut), Libc.errno()
        @test rc == -1 && errno == 22                               # EINVAL
    end
    @test LK.nbio_closesocket(ld, shut) == -1
end

@testset "S13PKGFIXC: redis4pl.c protocol_error leaves a stream's own error (redis 7d9f58d)" begin
    gd = LK.PL_global_data{_R1}()
    ld = LK.PL_local_data{_R1}(gd)
    s = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(UInt8[0x2b]), Ref(1), "r")
    @test !LK.protocol_error(ld, s, "unexpected_eof")
    @test LK.PL_exception(ld, 0) != 0                   # a protocol error
    LK.PL_clear_exception(ld)
    s.flags |= LK.SIO_FERR
    @test !LK.protocol_error(ld, s, "unexpected_eof")
    @test LK.PL_exception(ld, 0) == 0                   # left to PL_release_stream
    s.flags &= ~LK.SIO_FERR
    LK.Sclose(s)
end
