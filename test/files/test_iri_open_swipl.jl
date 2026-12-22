# ORIGINAL: a differential of the IRI_OPEN answer of the IRI hook (pl-file.c call_iri_hook, openStream; pl-stream.c Sopen_iri_or_file;
# pl-qlf.c open_qlf_file) against swipl at the pin
# test/files/test_iri_open_swipl.jl — open/3,4, consult/1 and load_files/2 on an IRI (`foo://x`): test_iri_open_swipl.pl registers a handler of
# the scheme `foo` whose `open(Mode, Options)` answer is a string stream or a temporary file, and holds the rows `tN(R)`: reading, an alias,
# writing and appending, a failing and a throwing handler, answers that are no stream, an unknown scheme, the stream's file name, a `type` option,
# an output stream, what the handler saw, and the loader on an IRI. The kernel's lines are compared with `_IRI_EXPECTED`, swipl 10.1.20's own; when
# `swipl` is on PATH the same program is run live as well. The white-box rows call the two functions no predicate reaches.
# UNVERIFIED on the kernel: gate decides
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _IT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _IRI_PL = joinpath(@__DIR__, "test_iri_open_swipl.pl")
const _IRI_ROWS = 21

# the answer printed as `write_term(T, [quoted(true), ignore_ops(true)])` prints it (atoms of the rows need no quotes)
function _iri_pr(t)::String
    k = kind(t)
    if k === SYM
        return is_nil(t) ? "[]" : sym_text(t)
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "\"" * String(v) * "\""
        return string(v)
    elseif k === VAR
        return "_"
    end
    return _iri_pr(child(t, 1)) * "(" *
           join([_iri_pr(child(t, i)) for i in 2:nchildren(t)], ",") * ")"
end

# the row `name`/1 on the loaded program: its first answer printed, `none` / `exception` when it has none / raises
function _iri_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_IT, Symbol(name))), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "$name undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_IT, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    out = "$name none"
    try
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            out = "$name " * _iri_pr(lk_answers(ld, a)[1])
        elseif rc == LK.PL_S_EXCEPTION
            out = "$name exception"
        end
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
    return out
end

# swipl 10.1.20 (the pin's build), `swipl -q` on the driver below, the lines of stdout
const _IRI_EXPECTED = String[
    "t1 yes(hello)",
    "t2 yes(hello)",
    "t3 yes(abc)",
    "t4 yes(x)",
    "t5 ex(existence_error(source_sink,\"foo://fail\"))",
    "t6 ball(oops)",
    "t7 ex(existence_error(stream,\"abc\"))",
    "t8 ex(domain_error(stream,7))",
    "t9 ex(instantiation_error)",
    "t10 ex(existence_error(iri_scheme,\"bar\"))",
    "t11 yes(\"foo://x\")",
    "t12 yes(-(104,text))",
    "t13 yes(x)",
    "t14 -(open(read,none),\"foo://x\")",
    "t15 -(open(read,alias(iri_a)),\"foo://x\")",
    "t16 -(open(write,none),\"foo://w\")",
    "t17 -(open(append,type(text)),\"foo://ap\")",
    "t18 -(open(read,none),\"foo://fail\")",
    "t19 yes(-(2,a))",
    "t20 yes(2)",
    "t21 yes(x)"
]

@testset "iri_hook IRI_OPEN: open/3,4, consult/1 and load_files/2 on an IRI (pl-file.c openStream)" begin
    gd = LK.PL_global_data{_IT}()
    ld = LK.PL_local_data{_IT}(gd)
    st, _ = LK.load_file!(gd, ld, _IRI_PL)
    @test st === :ok
    got = String[_iri_row(gd, ld, "t$i") for i in 1:_IRI_ROWS]
    @test length(got) == length(_IRI_EXPECTED) == _IRI_ROWS
    for i in eachindex(got)
        @test (i, got[i]) == (i, _IRI_EXPECTED[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "iri_open DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the pinned lines were checked)."
    else
        drv = raw"""
pr(T) :- write_term(T, [quoted(true), ignore_ops(true)]).
run(N) :- atom_concat(t, N, Name), G =.. [Name, R], format("~w ", [Name]),
    ( catch(findall(R, G, Rs), _, Rs = [exception]) -> true ; Rs = [none] ),
    forall(member(X, Rs), (pr(X), write(' '))), nl.
"""
        live = mktempdir() do d
            f = joinpath(d, "drv.pl")
            write(
                f,
                drv *
                ":- initialization((consult('$(_IRI_PL)'), forall(between(1, $(_IRI_ROWS), N), run(N)), halt)).\n"
            )
            read(pipeline(`$swipl -q $f`; stdin=devnull, stderr=devnull), String)
        end
        @test String[rstrip(l) for l in split(chomp(live), '\n'; keepempty=false)] ==
            _IRI_EXPECTED
    end
end

@testset "iri_hook IRI_OPEN: Sopen_iri_or_file (pl-stream.c) and open_qlf_file (pl-qlf.c) on an IRI" begin
    gd = LK.PL_global_data{_IT}()
    ld = LK.PL_local_data{_IT}(gd)
    st, _ = LK.load_file!(gd, ld, _IRI_PL)
    @test st === :ok
    ld.GD = gd                                                  # a query sets it; these rows call the functions themselves
    l0 = ld.lTop
    s, errno = LK.Sopen_iri_or_file(ld, "foo://x", "r")
    @test s isa LK.IOSTREAM && errno == 0
    @test (s.flags & LK.SIO_TEXT) != 0
    s, errno = LK.Sopen_iri_or_file(ld, "foo://x", "rb")          # 'b': binary, octets, POSIX newline
    @test (s.flags & LK.SIO_TEXT) == 0
    @test s.encoding == LK.ENC_OCTET && s.newline == LK.SIO_NL_POSIX
    @test LK.Sopen_iri_or_file(ld, "foo://fail", "r") == (nothing, 0)
    q = LK.open_qlf_file(ld, "foo://x")                           # binary whatever the hook answered
    @test q isa LK.IOSTREAM
    @test (q.flags & LK.SIO_INPUT) != 0                          # opened for reading
    @test (q.flags & LK.SIO_TEXT) == 0 && q.encoding == LK.ENC_OCTET
    @test LK.open_qlf_file(ld, "foo://fail") === nothing          # no error of its own
    @test LK.PL_exception(ld, 0) == 0
    @test ld.lTop == l0
end
