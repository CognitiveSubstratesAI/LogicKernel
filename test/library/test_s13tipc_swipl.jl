# ORIGINAL: library(tipc/tipc) (packages/tipc/tipc.pl over tipc.jl). First half: a differential against swipl 11.1.0 —
# one program (test_s13tipc_swipl.pl: rows t(Name, Line)) compared with test_s13tipc_swipl.out. Second half: white box,
# the answers after a socket exists. A host without the TIPC module cannot open a TIPC socket, so a UDP descriptor is
# wrapped as one; only answers decided before the descriptor is used (and `nonblock`, `close`) are asked.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S13TI = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _S13TI_PL = joinpath(@__DIR__, "test_s13tipc_swipl.pl")
const _S13TI_OUT = joinpath(@__DIR__, "test_s13tipc_swipl.out")
const _S13TI_NROWS = 26

"Can this host open an AF_TIPC (30) socket? The .out was written on a host that cannot."
function _s13ti_has_tipc()::Bool
    fd = ccall(:socket, Cint, (Cint, Cint, Cint), 30, 2, 0)
    fd < 0 && return false
    ccall(:close, Cint, (Cint,), fd)
    return true
end

"The kernel's lines `NAME ANSWER` of the rows."
function _s13ti_kernel(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _S13TI_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for i in 1:_S13TI_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        n = 0
        for a in LK.query_answers(ld, q)
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

@testset "S13TIPC: library(tipc/tipc) == swipl's answers (the .out), through a program" begin
    want = readlines(_S13TI_OUT)
    # non-vacuity: every row answered, all of them errors
    @test length(want) == _S13TI_NROWS
    @test count(contains(" ex("), want) == _S13TI_NROWS
    got = _s13ti_kernel(_S13TI)
    @test length(got) == _S13TI_NROWS
    if _s13ti_has_tipc()
        # rows 1-4 open and close a socket; row 8 opens one and cannot unify it with `x`
        for i in 1:4
            want[i] = "t0$i yes(ok)"
        end
        @test startswith(get(got, 8, ""), "t08 ex(uninstantiation_error(x)")
        want[8] = get(got, 8, "")
    end
    for i in 1:_S13TI_NROWS
        g = get(got, i, "(none)")
        g == want[i] || println(stderr, "  kernel: ", g, "\n  want:   ", want[i])
    end
    @test got == want
end

# ── white box ─────────────────────────────────────────────────────────────────────────────────────

_s13ti_ctx(::LK.PL_local_data{T}) where {T} =
    LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)

_s13ti_put!(ld::LK.PL_local_data{T}, t, x::Symbol) where {T} =
    LK.PL_put_atom(ld, t, lk_sym(T, x))
_s13ti_put!(ld, t, x::Int) = LK.PL_put_int64(ld, t, x)
_s13ti_put!(ld, t, x::Float64) = LK.PL_put_float(ld, t, x)
function _s13ti_put!(ld, t, x::Tuple)
    n = length(x) - 1
    args = LK.PL_new_term_refs(ld, n)
    for i in 1:n
        _s13ti_put!(ld, args + i - 1, x[i + 1])
    end
    return LK.PL_cons_functor_v(ld, t, LK._err_functor(ld, x[1], n), args)
end

"A UDP descriptor wrapped as a TIPC socket, unified with a new term reference: its handle."
function _s13ti_socket(ld)
    fd = ccall(:socket, Cint, (Cint, Cint, Cint), 2, 2, 0)      # AF_INET, SOCK_DGRAM
    @test fd >= 0
    h = LK.PL_new_term_refs(ld, 3)
    @test LK.tipc_unify_socket(ld, h, LK.allocSocket(fd, LK.AF_TIPC))
    return h
end

"Call `f` on the handle and the argument terms: `true`, `false`, or `(Error, Expected)` of the error raised."
function _s13ti_call(ld, f, h, args...)
    for (i, x) in enumerate(args)
        _s13ti_put!(ld, h + i, x)
    end
    rc = f(ld, h, length(args) + 1, _s13ti_ctx(ld))
    if LK.PL_exception(ld, 0) != 0
        e = LK.child(lk_answer(ld, LK.PL_exception(ld, 0)), 2)
        LK.PL_clear_exception(ld)
        return (LK.sym_text(LK.child(e, 1)), LK.sym_text(LK.child(e, 2)))
    end
    return rc == LK.FTRUE
end

@testset "S13TIPC: the answers once a socket exists (white box)" begin
    gd = LK.PL_global_data{_S13TI}()
    ld = LK.PL_local_data{_S13TI}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    h = _s13ti_socket(ld)

    setopt(o) = _s13ti_call(ld, LK.pl_tipc_setopt2_va, h, o)
    @test setopt((:importance, :foo)) ==
        ("domain_error", "low, medium, high, or critical")
    @test setopt((:importance, 1)) == ("type_error", "atom")
    @test setopt((:dest_droppable, :x)) == ("type_error", "bool")
    @test setopt((:src_droppable, :x)) == ("type_error", "bool")
    @test setopt((:conn_timeout, -1.0)) == ("domain_error", "timeout")
    @test setopt((:conn_timeout, :x)) == ("type_error", "float")
    @test setopt((:nodelay, :x)) == ("type_error", "bool")
    @test setopt(:foo) == ("domain_error", "socket_option")
    @test setopt(1) == ("domain_error", "socket_option")
    @test setopt(:nonblock) === true

    name = (:name, 1, 2, 3)
    bind(a, s) = _s13ti_call(ld, LK.pl_tipc_bind3_va, h, a, s)
    @test bind(name, 1) == ("domain_error", "scope/1")
    @test bind(name, :x) == ("type_error", "scoping option")
    @test bind(name, (:scope, 1)) == ("domain_error", "atom")
    @test bind(name, (:scope, :foo)) == ("domain_error", "node, cluster, or zone")
    @test bind(name, (:scope, :all)) == ("domain_error", "node, cluster, or zone")
    @test bind(:foo, (:scope, :zone)) == ("type_error", "tipc address")

    @test _s13ti_call(ld, LK.tipc_listen2_va, h, :x) == ("type_error", "integer")

    close() = _s13ti_call(ld, LK.tipc_close_socket1_va, h)
    @test close() === true
    @test close() == ("existence_error", "tipc_socket")
end

# ── the bytes of the C structures, and subscriptions (white box) ──────────────────────────────────
# No swipl answers these: `tipc_socket/2` raises socket_error(eafnosupport, _) on a host without the TIPC module. The
# bytes are those a C program (gcc, <linux/tipc.h>, little endian) prints for the structures tipc.c fills; the event
# terms are those of the `PL_unify_term` calls of tipc.c `pl_tipc_receive_subscr_event`. The peer of an AF_UNIX
# datagram socket pair stands for the topology server.

"A connected AF_UNIX datagram pair, one end wrapped as a TIPC socket: its handle (of 5 references) and the other end."
function _s13ti_pair(ld)
    fds = Cint[-1, -1]
    @test ccall(:socketpair, Cint, (Cint, Cint, Cint, Ptr{Cint}), 1, 2, 0, fds) == 0
    h = LK.PL_new_term_refs(ld, 5)
    @test LK.tipc_unify_socket(ld, h, LK.allocSocket(fds[1], LK.AF_TIPC))
    return (h, fds[2])
end

"A new term reference holding the term `x` (see `_s13ti_put!`)."
function _s13ti_new(ld, x)
    t = LK.PL_new_term_refs(ld, 1)
    _s13ti_put!(ld, t, x)
    return t
end

_s13ti_send(fd, bytes::Vector{UInt8}) =
    ccall(:send, Cssize_t, (Cint, Ptr{UInt8}, Csize_t, Cint), fd, bytes, length(bytes), 0)

@testset "S13TIPC: nbio_get_tipc fills the bytes of struct sockaddr_tipc" begin
    gd = LK.PL_global_data{_S13TI}()
    ld = LK.PL_local_data{_S13TI}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    # the scope byte (offset 3) and the bytes past the address are not written
    function bytes_of(x)
        sa = fill(0xaa, 16)
        ok = LK.nbio_get_tipc(ld, _s13ti_new(ld, x), sa)
        return (ok, bytes2hex(sa))
    end
    a, b, c = 0x01020304, 0x11223344, 0xf1f2f3f4
    @test bytes_of((:port_id, Int(a), -2)) == (true, "1e0003aa04030201feffffffaaaaaaaa")
    seq = (true, "1e0001aa0403020144332211f4f3f2f1")
    @test bytes_of((:name, Int(a), Int(b), Int(c))) ==
        (true, "1e0002aa0403020144332211f4f3f2f1")
    @test bytes_of((:name_seq, Int(a), Int(b), Int(c))) == seq
    @test bytes_of((:mcast, Int(a), Int(b), Int(c))) == seq
    @test bytes_of((:port_id, 1, :x))[1] == false
    @test bytes_of((:name_seq, 1, 2, :x))[1] == false
    @test bytes_of(:foo)[1] == false

    # and back: unify_tipc_address reads the same bytes; clib.h's `IntArg` is `PL_INTEGER, (long)(i)`: no `__u32` is negative
    function term_of(hex, x)
        t = LK.PL_new_term_refs(ld, 1)
        @test LK.unify_tipc_address(ld, t, hex2bytes(hex))
        return LK.PL_compare(ld, t, _s13ti_new(ld, x)) == 0
    end
    @test term_of("1e00030004030201feffffff00000000", (:port_id, Int(a), 4294967294))
    @test term_of(
        "1e0002000403020144332211f4f3f2f1", (:name, Int(a), Int(b), Int(c))
    )
    @test term_of(
        "1e0001000403020144332211f4f3f2f1", (:name_seq, Int(a), Int(b), Int(c))
    )
end

@testset "S13TIPC: tipc_subscribe/5 sends struct tipc_subscr" begin
    gd = LK.PL_global_data{_S13TI}()
    ld = LK.PL_local_data{_S13TI}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    h, peer = _s13ti_pair(ld)
    subscribe(args...) = _s13ti_call(ld, LK.pl_tipc_subscribe5_va, h, args...)
    function sent(args...)
        @test subscribe(args...) === true
        buf = zeros(UInt8, 64)
        n = ccall(
            :recv, Cssize_t, (Cint, Ptr{UInt8}, Csize_t, Cint), peer, buf, 64, 0x40
        )
        return bytes2hex(buf[1:max(n, 0)])
    end
    seq = (:name_seq, Int(0x01020304), Int(0x11223344), Int(0xf1f2f3f4))
    @test sent(seq, 5000, 1, :abcdefghij) ==
        "0102030411223344f1f2f3f400001388000000016162636465666768"
    @test sent(seq, 5000, 2, :ab) ==
        "0102030411223344f1f2f3f400001388000000026162000000000000"
    old = LK.tipc_version[]
    try
        LK.tipc_version[] = 1
        @test sent(seq, 5000, 1, :ab) ==
            "0403020144332211f4f3f2f188130000010000006162000000000000"
    finally
        LK.tipc_version[] = old
    end

    @test subscribe((:name, 1, 2, 3), 1, 1, :h) == ("domain_error", "name_seq/3")
    @test subscribe(seq, :x, 1, :h) == ("domain_error", "integer")
    @test subscribe(seq, 1, :x, :h) == ("domain_error", "integer")
    @test subscribe(:foo, 1, 1, :h) == ("type_error", "tipc address")

    ccall(:close, Cint, (Cint,), peer)          # the send now fails
    @test subscribe(seq, 1, 1, :h) == ("socket_error", "econnrefused")
    @test _s13ti_call(ld, LK.tipc_close_socket1_va, h) === true
end

@testset "S13TIPC: tipc_receive_subscr_event/2 reads struct tipc_event" begin
    gd = LK.PL_global_data{_S13TI}()
    ld = LK.PL_local_data{_S13TI}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    h, peer = _s13ti_pair(ld)
    # the event of the datagram `hex`: `true` when it unifies with `want`, `false` when the predicate fails
    function receive(hex, want)
        bytes = hex2bytes(hex)
        @test _s13ti_send(peer, bytes) == length(bytes)
        data = LK.PL_new_term_refs(ld, 2)       # the handle's copy and the free `Event`
        LK.PL_put_term(ld, data, h)
        rc = LK.pl_tipc_receive_subscr_event2_va(ld, data, 2, _s13ti_ctx(ld))
        @test LK.PL_exception(ld, 0) == 0
        rc == LK.FTRUE || return false
        return LK.PL_compare(ld, data + 1, _s13ti_new(ld, want)) == 0
    end
    event(e) = (
        :tipc_event, e, (:name_seq, 100, 5, 9), (:name_seq, 100, 287454020, 4059231220),
        (:port_id, 7, 4294967294)
    )
    # tipc_version 2: every field in network order
    v2(n) =
        "0000000$(n)11223344f1f2f3f400000007fffffffe" *
        "00000064000000050000000900001388000000020000000000000000"
    v1(n) =
        "0$(n)00000044332211f4f3f2f107000000feffffff" *
        "64000000050000000900000088130000020000000000000000000000"
    old = LK.tipc_version[]
    try
        for (version, ev) in ((2, v2), (1, v1))
            LK.tipc_version[] = version
            @test receive(ev(1), event(:published))
            @test receive(ev(2), event(:withdrawn))
            @test receive(ev(3), :subscr_timeout)
            @test receive(ev(4), :subscr_timeout) == false
        end
    finally
        LK.tipc_version[] = old
    end
    @test receive(v1(1)[1:(end - 2)], event(:published)) == false   # 47 bytes: not an event
    ccall(:close, Cint, (Cint,), peer)
    @test _s13ti_call(ld, LK.tipc_close_socket1_va, h) === true
end
