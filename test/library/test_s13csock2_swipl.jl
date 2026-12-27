# ORIGINAL: a differential of library(socket)'s foreign predicates (packages/clib/socket.c, sockcommon.c, the TCP/IPv4
# calls of nonblockio.c) against swipl at the pin
# test/library/test_s13csock2_swipl.jl — creation, options, addresses, errors, datagrams, AF_UNIX, IPv6, host names,
# the loading of prolog_server.pl, udp_broadcast.pl and streampool.pl, and round trips over the loopback through ONE
# program (test_s13csock2_swipl.pl: rows t(Name, Line)), the kernel's lines compared with test_s13csock2_swipl.out,
# written from swipl 10.1.20. The known differences are pinned below.
# NOT RUN when written (edit-only, S13CSOCK2): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SK = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SK_PL = joinpath(@__DIR__, "test_s13csock2_swipl.pl")
const _SK_OUT = joinpath(@__DIR__, "test_s13csock2_swipl.out")
const _SK_NROWS = 72
const _SK_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _SK_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 72, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Load the program into a fresh database: its engine."
function _sk_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _SK_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_sk_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _sk_kernel(::Type{T}) where {T}
    ld = _sk_load(T)
    lines = String[]
    for i in 1:_SK_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _sk_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _sk_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13CSOCK2: socket.c's predicates == swipl's answers (the .out), through a program" begin
    want = readlines(_SK_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _SK_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" yes("), want) == 35
    @test count(contains(" ex("), want) == 37
    _sk_same(_sk_kernel(_SK), want)
end

@testset "S13CSOCK2 oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_SK_OUT)) == _SK_NROWS
    if _SK_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13csock2_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _SK_DRIVER)
        cmd = `$(_SK_SWIPL) -f none -q -g main -t halt $drv -- $(_SK_PL)`
        live = String.(
            split(chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n')
        )
        _sk_same(live, readlines(_SK_OUT))
    end
end

"The lines of the single goal `socket:(G)`, `G` given as Prolog text in a `r/3` call."
function _sk_line(::Type{T}, goal::String; gd=LK.PL_global_data{T}()) where {T}
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _SK_PL)
    @test st === :ok && ball === nothing
    path = joinpath(mktempdir(), "q.pl")
    write(path, "q(L) :- r(($goal), ok, L).\n")
    st, ball = LK.load_file!(gd, ld, path)
    @test st === :ok && ball === nothing
    g = LK.mk_expr(T, T[lk_sym(T, :q), lk_var(T, UInt64(1))])
    return String[
        LK.sym_text(LK.child(LK.child(a, 3), 2)) for
        a in LK.query_answers(ld, _sk_qualified(T, :user, g))
    ]
end

# KNOWN DIFFERENCE: swipl 10.1.20 ends the goal with an API error on an unknown domain or type of
# '$host_address'/3, and its reverse lookup answers a name for an address it never was given (it looks up the bytes of
# a local pointer). DIVERGES (4) of packages/clib/socket.jl.
@testset "S13CSK3: host_address/3 where swipl has no defined answer" begin
    @test _sk_line(_SK, "host_address(x, _, [domain(foo)])") ==
        ["ex(domain_error(socket_domain,foo),context(socket:'\$host_address'/3,A))"]
    @test _sk_line(_SK, "host_address(x, _, [type(foo)])") ==
        ["ex(domain_error(socket_type,foo),context(socket:'\$host_address'/3,A))"]
    # /etc/hosts of a Linux machine
    @test _sk_line(_SK, "host_address(H, ip(127,0,0,1), []), H == localhost") ==
        ["yes(ok)"]
end

# socket.c:556 `unify_address` asserts on an IPv6 sender; the kernel calls `__assert_fail`, which with `halt_exit`
# false records 128+SIGABRT and lets the call fail.
@testset "S13CSK3: a datagram received on an IPv6 socket is the assertion of unify_address" begin
    gd = LK.PL_global_data{_SK}()
    gd.halt_exit = false
    @test _sk_line(
        _SK,
        "socket_create(S, [domain(inet6), type(dgram)]), tcp_bind(S, '::1':P), " *
        "udp_send(S, x, '::1':P, []), udp_receive(S, _, _, [])";
        gd=gd
    ) == ["no"]
    @test gd.halt_exited == [128 + 6]
end

# swipl 10.1.20: sending on an IPv6 datagram socket, to a host name, to an `ip/8` address, and the two errors of an
# IPv4 destination.
@testset "S13CSK3: sending on an IPv6 datagram socket" begin
    u6 = "socket_create(S, [domain(inet6), type(dgram)])"
    @test _sk_line(
        _SK,
        "socket_create(R, [domain(inet6), type(dgram)]), tcp_bind(R, '::1':P), $u6, " *
        "udp_send(S, x, '::1':P, [])"
    ) == ["yes(ok)"]
    @test _sk_line(_SK, "$u6, udp_send(S, x, ip(0,0,0,0,0,0,0,1):9, [])") == ["yes(ok)"]
    @test _sk_line(_SK, "$u6, udp_send(S, x, '127.0.0.1':9, [])") == [
        "ex(socket_error('ERROR_-9','Address family for hostname not supported'),A)"
    ]
    @test _sk_line(_SK, "$u6, udp_send(S, x, ip(1,2,3,4):9, [])") ==
        ["ex(domain_error(ip6,ip(1,2,3,4)),context(socket:udp_send/4,A))"]
end
