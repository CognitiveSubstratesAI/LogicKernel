# ORIGINAL: white-box cases of S13FCLASS (fault classes looked for in the whole tree): no swipl-devel counterpart.
# test/foreign/test_s13fclass_wb.jl: an atom's `char *` ends at its first 0 byte, and the atom keeps its own bytes; the end-of-file code -1 is no
# character. NOT RUN: written edit-only
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _FCL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _fcl_env()
    gd = LK.PL_global_data{_FCL}()
    return gd, LK.PL_local_data{_FCL}(gd)
end

function _fcl_atom(ld, s::String)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom_chars(ld, t, codeunits(s))
    return t
end

@testset "S13FCLASS: a char * of an atom is a copy without the 0 byte" begin
    gd, ld = _fcl_env()
    t = _fcl_atom(ld, "java/lang/String")
    s = LK.jni_term_to_charP(gd.jpl, ld, t)
    @test s == codeunits("java/lang/String")
    @test String(s) == "java/lang/String"               # empties `s`: it must not be the atom's own vector
    @test LK._atom_cstring(ld, t) == "java/lang/String"
    @test LK.jni_term_to_charP(gd.jpl, ld, LK.PL_new_term_ref(ld)) === nothing

    @test LK._ffi_atom_string(ld, _fcl_atom(ld, "no_ex")) == "no_ex"
    @test LK._ffi_atom_string(ld, LK.PL_new_term_ref(ld)) === nothing
end

@testset "S13FCLASS: the name of a service reaches getservbyname" begin
    gd, ld = _fcl_env()
    fid = LK.PL_open_foreign_frame(ld)
    @test LK.nbio_get_port(ld, _fcl_atom(ld, "s13fclass-none")) === nothing     # existence_error(service, _)
    @test ld.exception_term != 0
    formal, arg = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    LK._PL_get_arg(ld, 1, ld.exception_term, formal)
    @test LK.PL_is_functor(ld, formal, lk_sym(_FCL, :existence_error), 2)
    LK._PL_get_arg(ld, 1, formal, arg)
    @test LK._atom_cstring(ld, arg) == "service"
    LK.PL_clear_exception(ld)
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "S13FCLASS: the flag system_cacert_filename is read up to its 0 byte" begin
    gd, ld = _fcl_env()
    LK.setPrologFlag(gd, "system_cacert_filename", LK.FT_ATOM, "/nonexistent/s13fclass.pem")
    @test LK.system_cacert_filename(gd, ld) == codeunits("/nonexistent/s13fclass.pem")
end

# swipl 10.1.20: of the classes below code_type(-1, X) holds for end_of_file only
@testset "S13FCLASS: the code -1 is end_of_file and in no other class" begin
    gd, ld = _fcl_env()
    for c in (
        :alpha, :csym, :csymf, :graph, :print, :punct, :space, :end_of_line, :lower, :upper,
        :newline, :period, :quote, :paren, :white, :cntrl, :digit, :ascii, :decimal,
        :prolog_symbol, :prolog_var_start, :end_of_file
    )
        g = LK.mk_expr(
            _FCL, _FCL[lk_sym(_FCL, :code_type), LK.mk_gnd(_FCL, -1), lk_sym(_FCL, c)]
        )
        @test (c, length(LK.query_answers(ld, g))) == (c, c === :end_of_file ? 1 : 0)
    end
end

# an IPv4 socket of this machine (127.0.0.1, port 0: one the system picks) with its address
function _fcl_socket()
    fd = ccall(:socket, Cint, (Cint, Cint, Cint), LK.AF_INET, LK.SOCK_STREAM, 0)
    addr = zeros(UInt8, 16)
    addr[1] = LK.AF_INET % UInt8
    addr[5:8] = [127, 0, 0, 1]
    return fd, addr
end

_fcl_blocks(fd) =
    (@ccall fcntl(fd::Cint, LK.F_GETFL::Cint; Cint(0)::Cint)::Cint) & LK.O_NONBLOCK == 0

if Sys.islinux()
    @testset "S13FCLASS: a signal ends the wait of connect, a second call goes on with it" begin
        gd, ld = _fcl_env()
        server, addr = _fcl_socket()
        @test ccall(:bind, Cint, (Cint, Ptr{UInt8}, Cuint), server, addr, 16) == 0
        len = Ref{Cuint}(16)
        ccall(:getsockname, Cint, (Cint, Ptr{UInt8}, Ref{Cuint}), server, addr, len)
        first_fd, _ = _fcl_socket()
        @test LK._connect_wait(ld, first_fd, addr) == Libc.ECONNREFUSED     # nobody listens yet
        @test _fcl_blocks(first_fd)
        ccall(:close, Cint, (Cint,), first_fd)

        # a queue of one: the connections after it wait
        @test ccall(:listen, Cint, (Cint, Cint), server, 0) == 0
        sig = LK.SIGMASK_MASK(10)
        @atomic ld.gc.sig_pending |= sig
        fds = Cint[]
        rcs = Int[]
        while length(fds) < 8 && !(Libc.EINTR in rcs)
            fd, _ = _fcl_socket()
            push!(fds, fd)
            push!(rcs, LK._connect_wait(ld, fd, addr))
        end
        @test rcs[1] == 0 && rcs[end] == Libc.EINTR
        @test all(_fcl_blocks, fds)
        @atomic ld.gc.sig_pending &= ~sig
        waiting = @async LK._connect_wait(ld, fds[end], addr)   # (on this very Julia thread)
        sleep(0.1)
        @test !istaskdone(waiting)
        for _ in 1:(length(fds) - 1)
            fd = ccall(
                :accept, Cint, (Cint, Ptr{Cvoid}, Ptr{Cvoid}), server, C_NULL, C_NULL
            )
            ccall(:close, Cint, (Cint,), fd)
        end
        @test timedwait(() -> istaskdone(waiting), 30.0) === :ok
        istaskdone(waiting) && @test fetch(waiting) == 0
        foreach(fd -> ccall(:close, Cint, (Cint,), fd), [fds; server])
    end

    @testset "S13FCLASS: a write to a process pipe waits for room without its Julia thread" begin
        gd, ld = _fcl_env()
        ends = zeros(Cint, 2)
        @test ccall(:pipe, Cint, (Ptr{Cint},), ends) == 0
        pc = LK.process_context{_FCL}(
            LK.PROCESS_MAGIC, Cint(0), 1, Cint[ends[2], -1, -1], lk_sym(_FCL, :none),
            C_NULL, nothing
        )
        p = LK.Sprocess_pipe{_FCL}(pc, 0, ld)
        data = zeros(UInt8, 10_000)
        @test LK.Sfilter_write(p, data, 1, 10_000) == 4096      # the caller writes the rest
        @test LK.Sfilter_write(p, data, 1, 10) == 10
        fds = [LK._PollFd(ends[2], LK._POLLOUT, Cshort(0))]
        room() = ccall(:poll, Cint, (Ptr{Cvoid}, Culong, Cint), fds, 1, 0) == 1
        while room()
            LK.Sfilter_write(p, data, 1, 4096)
        end
        writer = @async LK.Sfilter_write(p, data, 1, 100)       # (on this very Julia thread)
        sleep(0.1)
        @test !istaskdone(writer)
        buf = zeros(UInt8, 1 << 20)
        ccall(:read, Cssize_t, (Cint, Ptr{UInt8}, Csize_t), ends[1], buf, length(buf))
        @test timedwait(() -> istaskdone(writer), 30.0) === :ok
        istaskdone(writer) && @test fetch(writer) == 100
        foreach(fd -> ccall(:close, Cint, (Cint,), fd), ends)
    end
end

@testset "S13FCLASS: a catcher unified at the end of the local stack grows it" begin
    gd, ld = _fcl_env()
    fid = LK.PL_open_foreign_frame(ld)
    catcher = LK.PL_new_term_ref(ld)
    while ld.lTop < ld.lMax
        LK.PL_new_term_ref(ld)
    end
    lmax = ld.lMax
    @test LK.unify_finished(ld, catcher, LK.FINISH_EXCEPT)
    @test LK.PL_is_functor(ld, catcher, lk_sym(_FCL, :exception), 1)
    @test ld.lMax > lmax && ld.lTop <= ld.lMax
    LK.PL_close_foreign_frame(ld, fid)
end

# the rows PL_FA_NONDETERMINISTIC of the packages' registrations at 18168e629eab (PL_register_foreign, PRED_IMPL, odbc.c's NDET, janus.c's REGISTER);
# in the src tables name, arity and flags of all rows were compared with the PRED_DEF and FRG rows: no difference
const _FCL_NDET = Set([
    ("bdb_del", 3), ("bdb_enum", 3), ("bdb_get", 3), ("certificate_field", 2),
    ("enum_map_str_str", 4), ("in_table", 3), ("int_info", 2), ("int_info2", 2),
    ("malloc_property", 1), ("odbc_column", 3), ("odbc_execute", 3),
    ("odbc_foreign_key", 4),
    ("odbc_get_connection", 2), ("odbc_primary_key", 3), ("odbc_query", 4),
    ("odbc_tables", 2), ("odbc_types", 3), ("order_table_mapping", 3), ("py_iter", 2),
    ("py_iter", 3), ("py_with_gil", 1), ("range_cpp", 3), ("range_ffi", 3),
    ("range_ffialloc", 3),
    ("rdf", 3), ("rdf", 4), ("rdf_current_literal", 1), ("rdf_current_predicate", 1),
    ("rdf_graph_", 2), ("rdf_has", 3), ("rdf_has", 4), ("rdf_predicate_property_", 2),
    ("rdf_reachable", 3), ("rdf_reachable", 5), ("rdf_resource", 1),
    ("rdf_statistics_", 1), ("re_config_choice", 1), ("table_start_of_record", 4),
    ("unicode_name", 2),
    ("\$member_chain", 2)                                        # xpce: swipl/interface.c:483-484
])

@testset "S13FCLASS: the non-deterministic predicates of the packages are the C's" begin
    entries = LK._FOREIGN_VA[(LK._N_BUILTIN_VA + 1):end]
    ndet = Set([
        (String(e.predicate_name), e.arity) for
        e in entries if (e.flags & LK.PL_FA_NONDETERMINISTIC) != 0
    ])
    @test ("in_table", 3) in ndet
    @test setdiff(ndet, _FCL_NDET) == Set{Tuple{String, Int}}()
    all_rows = Set([(String(e.predicate_name), e.arity) for e in entries])
    @test setdiff(intersect(_FCL_NDET, all_rows), ndet) == Set{Tuple{String, Int}}()
end
