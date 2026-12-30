# ORIGINAL: a differential of library(uuid) (packages/clib/uuid.pl) against swipl at the pin, and `ossp_uuid/2`
# (packages/clib/uuid.c) against RFC 4122's name-based values
# test/library/test_s13cuuid_swipl.jl — uuid/1,2, is_uuid/1 and uuid_property/2 through ONE program
# (test_s13cuuid_swipl.pl: rows t(Name, Line)), the kernel's lines compared with test_s13cuuid_swipl.out, written from
# swipl 10.1.20. The pin's swipl has no `ossp_uuid/2`: its rows are expected from Python's `uuid.uuid3`/`uuid5`
# (deterministic) and, for the errors, from the C text; they need libossp-uuid.so.16.
# NOT RUN when written (edit-only, S13CSTRI): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "child_run.jl"))
const _UU = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _UU_PL = joinpath(@__DIR__, "test_s13cuuid_swipl.pl")
const _UU_OUT = joinpath(@__DIR__, "test_s13cuuid_swipl.out")
const _UU_NROWS = 21
const _UU_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)

# what swipl runs over the same program
const _UU_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( between(1, 21, I), format(atom(N), "t~|~`0t~d~2+", [I]) ),
           ( findall(L, t(N, L), Ls), Ls \== []
           -> forall(member(L, Ls), format("~w ~w~n", [N, L]))
           ;  format("~w NOROW~n", [N]) )).
"""

"Whether this system has the library uuid.c is linked with."
const _UU_OSSP =
    Base.Libc.Libdl.dlopen("libossp-uuid.so.16"; throw_error=false) !== nothing

"Load the program into a fresh database: its engine."
function _uu_load(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _UU_PL)
    @test st === :ok && ball === nothing
    return ld
end

"The goal `M:P`."
_uu_qualified(::Type{T}, m::Symbol, g::T) where {T} =
    LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, m), g])

"The kernel's lines `NAME ANSWER` of the rows."
function _uu_kernel(::Type{T}) where {T}
    ld = _uu_load(T)
    lines = String[]
    for i in 1:_UU_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        n = 0
        for a in LK.query_answers(ld, _uu_qualified(T, :user, g))
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines
end

"Print the lines that differ, whole, then require the two equal."
function _uu_same(got::Vector{String}, want::Vector{String})
    for i in 1:max(length(got), length(want))
        g = get(got, i, "(none)")
        w = get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
end

@testset "S13CSTRI: library(uuid) == swipl's answers (the .out), through a program" begin
    want = readlines(_UU_OUT)
    # non-vacuity: every row answered, successes, failures and errors among them
    @test length(want) == _UU_NROWS && !any(endswith("NOROW"), want)
    @test count(contains(" yes("), want) == 11 && count(endswith(" no"), want) == 8
    @test count(contains(" ex("), want) == 2
    got = _uu_kernel(_UU)
    # The pin's swipl has no OSSP uuid, and rows t01-t08 make a uuid: with libossp-uuid.so.16 on this system library(uuid) calls
    # ossp_uuid/2 for them, so that the rows of the other build do not apply; the rows below do. Without it all rows do.
    if _UU_OSSP
        @test_skip "libossp-uuid.so.16 is on this system: rows t01-t08 are of a swipl without it"
        @test got[8] == "t08 yes(x)"
        _uu_same(got[9:end], want[9:end])
    else
        _uu_same(got, want)
    end
end

# uuid.pl:67 catches the error of a foreign library that does not load. Upstream that is dlopen's, for the object is linked with
# libossp-uuid (glibc names the library that is missing); so ossp_uuid/2 is defined exactly where that library is.
@testset "S13CIFIX25: foreign(uuid) loads exactly where libossp-uuid does" begin
    path = joinpath(mktempdir(), "ossp_load.pl")
    write(
        path,
        """
:- use_module(library(shlib)).
s(A) :- catch(( load_foreign_library(foreign(uuid)), A = loaded ), error(shared_object(Op, Msg), _), what(Op, Msg, A)).
d(A) :- catch(( m25:'\$activate_static_extension'(uuid), A = loaded ), error(shared_object(Op, Msg), _), what(Op, Msg, A)).
what(open, Msg, missing) :- sub_atom(Msg, 0, _, _, 'libossp-uuid.so.16: cannot open').
"""
    )
    gd = LK.PL_global_data{_UU}()
    ld = LK.PL_local_data{_UU}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    @test st === :ok && ball === nothing
    for f in (:s, :d)
        g = LK.mk_expr(_UU, _UU[lk_sym(_UU, f), lk_var(_UU, UInt64(1))])
        got = [
            LK.sym_text(LK.child(LK.child(a, 3), 2)) for
            a in LK.query_answers(ld, _uu_qualified(_UU, :user, g))
        ]
        @test got == [_UU_OSSP ? "loaded" : "missing"]
    end
end

@testset "S13CSTRI uuid oracle: swipl prints the .out again" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too
    @test length(readlines(_UU_OUT)) == _UU_NROWS
    if _UU_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_s13cuuid_swipl.out)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _UU_DRIVER)
        cmd = `$(_UU_SWIPL) -f none -q -g main -t halt $drv -- $(_UU_PL)`
        live = String.(
            split(chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n')
        )
        want = readlines(_UU_OUT)
        @test want[4] == "t04 yes(4)"
        _uu_same(live, want)
    end
end

# `ossp_uuid/2`, loaded by name. The values of versions 3 and 5 of the name `abc` are Python's
# `uuid.uuid3/uuid5(uuid.NAMESPACE_*, "abc")`; the errors are those of uuid.c's text (no oracle has them).
const _UU_NAMED = (
    ("dns(abc)", "5bd670ce-29c8-3369-a8a1-10ce44c7259e"),
    ("dns(abc), version(5)", "6cb8e707-0fc5-5f55-88d4-d4fed43e64a8"),
    ("url(abc)", "874a8cb4-4e91-3055-a476-3d3e2ffe375f"),
    ("oid(abc)", "5557cd36-6b67-38ac-83fe-825f5905fc15"),
    ("x500(abc), version(3)", "589392cb-93e1-392c-a846-367c45ed1ecc"),
    ("dns(abc), format(integer)", "122073187107961797828640834553953854878"),
    ("version(1), dns(abc)", "5bd670ce-29c8-3369-a8a1-10ce44c7259e"),
    # 11.0.4 (swipl-devel packages/clib fc16309): any text. The first two are the values of dns(abc), the last is upstream's test_uuid.pl v5_utf8
    ("dns(\"abc\")", "5bd670ce-29c8-3369-a8a1-10ce44c7259e"),
    ("dns([a,b,c]), version(5)", "6cb8e707-0fc5-5f55-88d4-d4fed43e64a8"),
    (
        "version(5), url(\"https://example.org/caf\\u00e9\")",
        "277a1537-6be0-5f8f-a54f-e346dcd07e4e"
    )
)
const _UU_ERRORS = (
    ("version(6)", "domain_error(uuid_version,6)"),
    ("version(a)", "type_error(integer,a)"),
    ("format(text)", "domain_error(uuid_format,text)"),
    ("format(1)", "type_error(atom,1)"),
    ("dns(1)", "type_error(string,1)"),              # 11.0.4 (fc16309): CVT_STRING is among the flags; 11.1.0: type_error(atom,1)
    ("version(3)", "existence_error(uuid_context,[version(3)])")
)

@testset "S13CSTRI: ossp_uuid/2 (uuid.c) through use_foreign_library/1" begin
    if !_UU_OSSP
        # without the library nothing defines ossp_uuid/2: swipl 10.1.20 (no foreign(uuid) either) raises this error
        path = joinpath(mktempdir(), "no_ossp.pl")
        write(
            path,
            "x(L) :- catch((ossp_uuid(_, []), F = yes), error(F, _), true), format(atom(L), \"~q\", [F]).\n"
        )
        gd = LK.PL_global_data{_UU}()
        ld = LK.PL_local_data{_UU}(gd)
        st, ball = LK.load_file!(gd, ld, path)
        @test st === :ok && ball === nothing
        g = LK.mk_expr(_UU, _UU[lk_sym(_UU, :x), lk_var(_UU, UInt64(1))])
        got = [
            LK.sym_text(LK.child(LK.child(a, 3), 2)) for
            a in LK.query_answers(ld, _uu_qualified(_UU, :user, g))
        ]
        @test got == ["existence_error(procedure,ossp_uuid/2)"]
        @test_skip "libossp-uuid.so.16 not on this system"
    else
        prog = IOBuffer()
        println(prog, ":- use_foreign_library(foreign(uuid)).")
        println(prog, "w(G, L) :- catch((G -> R = R0 ; R = no), error(F, _), R = F), !,")
        println(prog, "    format(atom(L), \"~q\", [R]).")
        for (i, (opts, _)) in enumerate(_UU_NAMED)
            println(prog, "n(c$i, L) :- catch(ossp_uuid(U, [$opts]), E, true),")
            println(prog, "    format(atom(L), \"~w\", [U-E]).")
        end
        for (i, (opts, _)) in enumerate(_UU_ERRORS)
            println(
                prog,
                "e(c$i, L) :- catch((ossp_uuid(_, [$opts]), R = yes), error(R, _), true),"
            )
            println(prog, "    format(atom(L), \"~q\", [R]).")
        end
        for (i, v) in enumerate((1, 4))
            println(prog, "v(c$i, L) :- ossp_uuid(U, [version($v)]), atom_length(U, N),")
            println(
                prog, "    sub_atom(U, 14, 1, _, V), format(atom(L), \"~w-~w\", [N, V])."
            )
        end
        path = joinpath(mktempdir(), "ossp.pl")
        write(path, String(take!(prog)))
        gd = LK.PL_global_data{_UU}()
        ld = LK.PL_local_data{_UU}(gd)
        st, ball = LK.load_file!(gd, ld, path)
        @test st === :ok && ball === nothing
        answer(f, i) = begin
            g = LK.mk_expr(
                _UU,
                _UU[lk_sym(_UU, f), lk_sym(_UU, Symbol("c", i)), lk_var(_UU, UInt64(1))]
            )
            got = String[
                LK.sym_text(LK.child(LK.child(a, 3), 3)) for
                a in LK.query_answers(ld, _uu_qualified(_UU, :user, g))
            ]
            join(got, ";")
        end
        for (i, (_, want)) in enumerate(_UU_NAMED)
            @test startswith(answer(:n, i), want * "-_")
        end
        for (i, (_, want)) in enumerate(_UU_ERRORS)
            @test answer(:e, i) == want
        end
        @test answer(:v, 1) == "36-1"
        @test answer(:v, 2) == "36-4"
    end
end

# The machines of the CI have no libossp-uuid, so the testset above asks nothing of uuid.c there. A stand-in of the library with its
# soname, loaded before every other in a child program, answers with what uuid.c asked of it: "MODE NAMESPACE NAME" as the text
# form, the format's number as the integer form. MODE is <ossp/uuid.h>'s: 1 V1, 2 V3, 4 V4, 8 V5, 16 MC. Expected from uuid.c.
const _UU_STAND_IN = raw"""
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
typedef struct { unsigned mode; char ns[32]; char name[64]; } uuid_t;
int uuid_create(uuid_t **u) { *u = calloc(1, sizeof(uuid_t)); return 0; }
int uuid_destroy(uuid_t *u) { free(u); return 0; }
int uuid_load(uuid_t *u, const char *name) { snprintf(u->ns, sizeof(u->ns), "%s", name); return 0; }
int uuid_make(uuid_t *u, unsigned mode, ...)
{ u->mode = mode;
  if (mode & (2|8)) { va_list ap; va_start(ap, mode); uuid_t *ns = va_arg(ap, uuid_t *);
    snprintf(u->ns, sizeof(u->ns), "%s", ns->ns); snprintf(u->name, sizeof(u->name), "%s", va_arg(ap, const char *)); va_end(ap); }
  return 0; }
int uuid_export(uuid_t *u, int fmt, void **ptr, size_t *len)
{ if (fmt == 2) snprintf(*ptr, *len, "%d", fmt); else snprintf(*ptr, *len, "%u %s %s", u->mode, u->ns, u->name); return 0; }
char *uuid_error(int rc) { return "none"; }
"""
const _UU_STAND_IN_ROWS = (
    ("plain", "", "'1  '"),
    ("v2", "version(2)", "'16  '"),
    ("v4", "version(4)", "'4  '"),
    ("dns", "dns(abc)", "'2 ns:DNS abc'"),
    ("url", "url(abc)", "'2 ns:URL abc'"),
    ("oid", "oid(abc)", "'2 ns:OID abc'"),
    ("x500", "x500(abc)", "'2 ns:X500 abc'"),
    ("v3", "version(3),dns(abc)", "'2 ns:DNS abc'"),
    ("v5", "version(5),dns(abc)", "'8 ns:DNS abc'"),
    # any text, as UTF-8 (11.0.4, fc16309); the name comes back byte for byte as ISO Latin-1
    ("string", "dns(\"abc\")", "'2 ns:DNS abc'"),
    ("codes", "url([97,98,99])", "'2 ns:URL abc'"),
    ("utf8", "url(\"caf\\u00e9\")", "'2 ns:URL caf\u00c3\u00a9'"),
    ("no_text", "dns(1)", "type_error(string,1)"),
    ("integer", "version(4),format(integer)", "2"),
    ("no_version", "version(6)", "domain_error(uuid_version,6)"),
    ("no_format", "format(text)", "domain_error(uuid_format,text)"),
    ("no_context", "version(3)", "existence_error(uuid_context,[version(3)])")
)

@testset "ossp_uuid/2 over a stand-in of libossp-uuid: what uuid.c asks of the library (S13CSTRI UU rows)" begin
    dir = mktempdir()
    src, so = joinpath(dir, "stand_in.c"), joinpath(dir, "libossp-uuid.so.16")
    write(src, _UU_STAND_IN)
    run(`cc -shared -fPIC -Wl,-soname,libossp-uuid.so.16 -o $so $src`)
    child = joinpath(@__DIR__, "s13cuuid_stand_in.jl")
    rows = ["$n=$o" for (n, o, _) in _UU_STAND_IN_ROWS]
    cmd = addenv(
        `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$(Base.active_project()) $child $rows`,
        "LD_PRELOAD" => so, "LOGICKERNEL_TERM" => "reference"       # uuid.c is the same for each: no second kernel is compiled
    )
    got = String.(split(chomp(lk_read_child("test_s13cuuid_swipl", cmd)), '\n'))
    _uu_same(got, ["$n $w" for (n, _, w) in _UU_STAND_IN_ROWS])
end
