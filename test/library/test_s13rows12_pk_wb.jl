# ORIGINAL: white-box rows for mutants of the packages no test caught (the drawn lists on the twelfth upload): no swipl-devel counterpart.
# test/library/test_s13rows12_pk_wb.jl: each testset names its mutants (their lists: tools/mutants). A wait has a signal pending, so no row
# can wait for ever under its mutant. Expected values are read from the C.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "pk_tests_runner.jl"))
const _P12 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "a call on a descriptor that is no socket does not wait (S13CIFIX22-3, S13STUCK-10)" begin
    gd = LK.PL_global_data{_P12}()
    ld = LK.PL_local_data{_P12}(gd)
    ld.GD = gd
    sock(fd) = LK.plsocket(
        1, fd, 0, LK.AF_INET, nothing, nothing, LK.word(0), nothing, C_NULL
    )
    fds, pair = zeros(Cint, 2), zeros(Cint, 2)
    @test ccall(:pipe, Cint, (Ptr{Cint},), fds) == 0
    @test ccall(:socketpair, Cint, (Cint, Cint, Cint, Ptr{Cint}), 1, 1, 0, pair) == 0
    @atomic ld.gc.sig_pending |= LK.SIGMASK_MASK(10)
    @test !LK.nbio_ready(ld, sock(pair[1]), LK._POLLIN)     # the control: a socket without input is waited for
    @test LK.nbio_ready(ld, sock(fds[1]), LK._POLLIN)       # an empty pipe: recv(2) says ENOTSOCK at once
    @atomic ld.gc.sig_pending = UInt64(0)
    foreach(fd -> ccall(:close, Cint, (Cint,), fd), (fds..., pair...))
end

# Caught only where libossp-uuid.so.16 is not on the system (CI's), where the object of uuid.c could not load either
@testset "open_shared_object/2 of uuid asks for libossp-uuid (S13CIFIX25-1)" begin
    linked = Base.Libc.Libdl.dlopen(LK._OSSP_UUID; throw_error=false) !== nothing
    path = joinpath(mktempdir(), "rows12_uuid.pl")
    write(
        path,
        "o(A) :- catch(( open_shared_object(uuid, _), A = loaded ), error(shared_object(open, _), _), A = missing).\n"
    )
    gd = LK.PL_global_data{_P12}()
    ld = LK.PL_local_data{_P12}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    @test st === :ok && ball === nothing
    for (want, n) in
        ((linked ? "loaded" : "missing", 1), (linked ? "missing" : "loaded", 0))
        g = LK.mk_expr(_P12, _P12[lk_sym(_P12, :o), lk_sym(_P12, Symbol(want))])
        q = LK.mk_expr(_P12, _P12[lk_sym(_P12, Symbol(":")), lk_sym(_P12, :user), g])
        @test count(_ -> true, LK.query_answers(ld, q)) == n
    end
end

# One start of a program: test_desktop.pl, whose rows these are, starts ten
Sys.iswindows() ||
    @testset "a program a test starts runs on the reference type and says so (S13CHILDTYPE-1, -2)" begin
        mktempdir() do dir
            exe = pk_prolog_executable(dir)
            @test success(pipeline(`$exe -g halt`; stdout=devnull, stderr=stderr))
            want = string(
                nameof(LK.Term{Union{Int64, Float64, String, BigInt, Rational{BigInt}}})
            )
            @test pk_child_types(dir) == [want]
        end
    end

# jpl.c jni_set_default_jvm_opts_plc: strdup of the atom's characters. The options are read where they are kept: an atom made of one with a 0
# byte ends there and looks right.
@testset "a default JVM option ends at the 0 byte (S13FCLASS-2)" begin
    gd = LK.PL_global_data{_P12}()
    ld = LK.PL_local_data{_P12}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    a, e = LK.PL_new_term_refs(ld, 2), LK.PL_new_term_ref(ld)
    @test LK.PL_put_int64_api(ld, a, 1)
    LK.PL_put_nil(ld, a + 1)
    @test LK.PL_unify_atom_chars(ld, e, codeunits("-Xrs\0rest"))
    @test LK.PL_cons_list(ld, a + 1, e, a + 1)
    ctx = LK.foreign_context{_P12}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.jni_set_default_jvm_opts_plc(ld, a, 2, ctx) == LK.FTRUE
    @test gd.jpl.jvm_dia == ["-Xrs"]
end

# nonblockio.c connect: EINTR. The server has room for one connection, so that a later one waits; a signal is pending all the time.
Sys.islinux() && @testset "a signal ends the wait of connect (S13FCLASS-6)" begin
    gd = LK.PL_global_data{_P12}()
    ld = LK.PL_local_data{_P12}(gd)
    ld.GD = gd
    tcp() = ccall(:socket, Cint, (Cint, Cint, Cint), LK.AF_INET, LK.SOCK_STREAM, 0)
    addr = zeros(UInt8, 16)
    addr[1] = LK.AF_INET % UInt8
    addr[5:8] = [127, 0, 0, 1]
    server = tcp()
    @test ccall(:bind, Cint, (Cint, Ptr{UInt8}, Cuint), server, addr, 16) == 0
    @test ccall(:listen, Cint, (Cint, Cint), server, 0) == 0
    ccall(:getsockname, Cint, (Cint, Ptr{UInt8}, Ref{Cuint}), server, addr, Ref{Cuint}(16))
    @atomic ld.gc.sig_pending |= LK.SIGMASK_MASK(10)
    fds = Cint[tcp() for _ in 1:8]
    rcs = Int[LK._connect_wait(ld, fd, addr) for fd in fds]
    @atomic ld.gc.sig_pending = UInt64(0)
    @test rcs[1] == 0 && rcs[end] == Libc.EINTR
    foreach(fd -> ccall(:close, Cint, (Cint,), fd), (fds..., server))
end

# stream_range.c install_stream_range: PL_register_foreign(.., PL_FA_META, "+-:"). http_stream.pl has a directive with the same words, so the
# library itself cannot show it: the predicate is installed in `user` here.
@testset "stream_range_open/3 is installed as a meta-predicate (S13RUN2-8)" begin
    path = joinpath(mktempdir(), "rows12_range.pl")
    write(
        path,
        "meta :- predicate_property(user:stream_range_open(_,_,_), meta_predicate(H)), H == stream_range_open(+,-,:).\n"
    )
    gd = LK.PL_global_data{_P12}()
    ld = LK.PL_local_data{_P12}(gd)
    ld.GD = gd
    st, ball = LK.load_file!(gd, ld, path)
    @test st === :ok && ball === nothing
    LK.install_stream_range(gd, ld, LK.MODULE_user(gd))
    q = LK.mk_expr(
        _P12, _P12[lk_sym(_P12, Symbol(":")), lk_sym(_P12, :user), lk_sym(_P12, :meta)]
    )
    @test count(_ -> true, LK.query_answers(ld, q)) == 1
end

# bsd-crypt.c des_setkey: `mask = ~0x03030303`, "only the low half of a key schedule entry is masked". Upstream's cipher uses each byte as an offset into SPTAB,
# so a padding bit would move the read; ours shifts them out (bsd_des_cipher), so the schedule is asked, not the text of crypt/2.
@testset "a key schedule entry has no padding bits (S13CLIBC CB-4)" begin
    for key in (0xfefefefefefefefe, 0x6865737361700000, 0x0123456789abcdef)
        KS = LK.bsd_des_setkey(key)
        @test length(KS) == 16 && any(!=(0), KS)
        @test all(k -> k & 0x03030303 == 0, KS)
    end
end

# nonblockio.c nbio_recvfrom: `if ( (flags & MSG_DONTWAIT) == 0 && !wait_socket(socket) )`. The wait calls the dispatch hook while the stream has no input; the
# hook sends a byte, so no call can wait for ever. Without a hook, or without an input stream, `wait_socket` returns at once and shows nothing.
Sys.islinux() &&
    @testset "a receive that must not wait runs no event hook (S13DIVCLIB4 DF-N7)" begin
        gd = LK.PL_global_data{_P12}()
        ld = LK.PL_local_data{_P12}(gd)
        ld.GD = gd
        LK.PL_open_foreign_frame(ld)
        pair = zeros(Cint, 2)
        @test ccall(:socketpair, Cint, (Cint, Cint, Cint, Ptr{Cint}), 1, 1, 0, pair) == 0
        s = LK.allocSocket(pair[1], LK.AF_TIPC)
        h = LK.PL_new_term_refs(ld, 3)
        @test LK.tipc_unify_socket(ld, h, s)
        ctx = LK.foreign_context{_P12}(LK.FRG_FIRST_CALL, UInt(0), nothing)
        @test LK.tipc_open_socket3_va(ld, h, 3, ctx) == LK.FTRUE
        @test s.input isa LK.IOSTREAM && (s.flags & LK.PLSOCK_DISPATCH) != 0
        calls = Ref(0)
        hook = @cfunction(
            $(
                function (::LK.IOSTREAM)
                    calls[] += 1
                    ccall(
                        :write,
                        Cssize_t,
                        (Cint, Ptr{UInt8}, Csize_t),
                        pair[2],
                        UInt8[0x61],
                        1
                    )
                    return Cint(0)
                end
            ), Cint, (Ref{LK.IOSTREAM},)
        )
        from, len = zeros(UInt8, 16), Ref{Cuint}(16)
        receive(flags) = LK.nbio_recvfrom(ld, s, zeros(UInt8, 8), from, len; flags)
        GC.@preserve hook begin
            LK.PL_dispatch_hook(gd, Base.unsafe_convert(Ptr{Cvoid}, hook))
            @test receive(LK.MSG_DONTWAIT) == -1 && Libc.errno() == Libc.EAGAIN
            @test calls[] == 0
            calls[] == 0 && @test receive(Cint(0)) == 1 && calls[] == 1     # the control: a receive that waits runs the hook
            LK.PL_dispatch_hook(gd, C_NULL)
        end
        ccall(:close, Cint, (Cint,), pair[2])
    end

"The one answer of `user:Goal(X)` over `program`, as `print/1` writes it."
function _p12_answer(program::String, name::Symbol)
    path = joinpath(mktempdir(), "rows12_answer.pl")
    write(path, program)
    gd = LK.PL_global_data{_P12}()
    ld = LK.PL_local_data{_P12}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    @test st === :ok && ball === nothing
    g = LK.mk_expr(_P12, _P12[lk_sym(_P12, name), lk_var(_P12, UInt64(1))])
    q = LK.mk_expr(_P12, _P12[lk_sym(_P12, Symbol(":")), lk_sym(_P12, :user), g])
    return [LK.sym_text(LK.child(LK.child(a, 3), 2)) for a in LK.query_answers(ld, q)]
end

# process.c already_in_env. The rows of test_s13cproc_swipl.pl add names the parent does not have, or ask a shell, which takes one of the two; env(1)
# prints what it was given. swipl 10.1.20: ['ROWS12_ENV=new'].
Sys.isunix() &&
    @testset "environment/1 replaces a name of the parent (S13DIVCLIB4 DF-P3)" begin
        program = """
        :- use_module(library(process)).
        :- use_module(library(readutil)).
        env(L) :- process_create('/usr/bin/env', [], [environment(['ROWS12_ENV'=new]), stdout(pipe(O))]),
            read_stream_to_codes(O, Cs), close(O), atom_codes(A, Cs), atomic_list_concat(Ps, '\\n', A),
            findall(P, ( member(P, Ps), sub_atom(P, 0, _, _, 'ROWS12_ENV=') ), Ls), term_to_atom(Ls, L).
        """
        withenv("ROWS12_ENV" => "old") do
            @test _p12_answer(program, :env) == ["['ROWS12_ENV=new']"]
        end
    end

# rdf_db.c addSubPropertyOf: invalidate_is_leaf(db, super, q, true). The rows before ask the super property only after its first sub property is there, so no
# record that it is a leaf was made. swipl (its semweb library) answers [] and then [s].
@testset "a property asked before its first sub property is asked again (S13JOINCK-J16)" begin
    program = """
    :- use_module(library(semweb/rdf_db)).
    leaf(L) :- rdf_assert(s, sub, o), rdf_assert(s2, super, o2),
        findall(X, rdf_has(X, super, o), A), rdf_assert(sub, rdfs:subPropertyOf, super),
        findall(X, rdf_has(X, super, o), B), term_to_atom(A-B, L).
    """
    @test _p12_answer(program, :leaf) == ["[]-[s]"]
end

# pcre4pl.c load_pcre: PL_unify_blob's atom comes from the engine's reserved slots (pl-atom.c reserveAtom). The `data` argument itself is not seen: the blob
# type has no acquire hook.
@testset "load_pcre makes its blob in the engine that loads (S13JOINCK-J13)" begin
    gd = LK.PL_global_data{_P12}()
    ld = LK.PL_local_data{_P12}(gd)
    ld.GD = gd
    st = LK.wic_state{_P12}()
    bufp, sizep = Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    st.wicFd = w
    LK.initXR(st)
    ld.qlf_write_state = st
    @test LK.re_save_fields(ld, LK.re_init_data("a(b)c"), w)
    ld.qlf_write_state = nothing
    LK.Sflush(w)
    bytes = copy(bufp[][1:sizep[]])
    LK.Sclose(w)
    st = LK.wic_state{_P12}()
    r = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(bytes), Ref(length(bytes)), "r")
    st.wicFd = r
    st.saved_version = LK.PL_QLF_VERSION
    st.wicFile = "x.qlf"
    st.load_state = LK.qlf_state{_P12}("", "", false, nothing, nothing)
    LK.pushXrIdTable(st)
    ld.qlf_read_state = st
    a = LK.load_pcre(ld, r)
    ld.qlf_read_state = nothing
    LK.Sclose(r)
    @test a != 0 && LK.re_of_blob(ld, a).pattern == "a(b)c"
    reserved = ld.atoms_reserved
    @test reserved.next > 0 && LK.indexAtom(a) == reserved.index[reserved.next]
end
