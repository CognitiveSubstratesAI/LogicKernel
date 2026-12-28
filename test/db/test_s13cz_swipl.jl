# ORIGINAL: S13CZ — pl-load.c (src/pl-load.jl) at the pin: the objects `open_shared_object/2` cannot open, a function name holding a NUL, a handle
# closed twice, and the refusal of objects that need swipl's C interface. The answers of the first testset are swipl's and are asked of swipl again
# when it is on PATH, but for n01 and n03: 10.1.21 refuses a name with a 0 code (the rows are swipl 11.1.0's), an older swipl cuts it there. The
# second testset is HAND-WRITTEN: swipl provides the interface those objects need, so it opens them; this system does not (DIVERGES in
# `open_shared_object`). The objects are compiled here with `cc`; without it those rows are skipped.
# NOT RUN when written (edit-only): every expectation on the kernel is UNVERIFIED.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CZ = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _CZ_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)
const _CZ_CC = Sys.which("cc")
# `r(Goal, L)`: true, false, the message of the `shared_object(open, Msg)` error, or the formal term of another error
const _CZ_HEAD = raw"""
r(G, L) :- catch(( call(G) -> L = true ; L = false ), error(E, _),
    ( E = shared_object(open, M) -> L = M ; format(atom(L), "~q", [E]) )).
"""
const _CZ_ROWS = raw"""
t(n01, L) :- r((open_shared_object('libc.so.6', H), call_shared_object_function(H, "rand\0\x")), L).
t(n02, L) :- r((open_shared_object('libc.so.6', H), call_shared_object_function(H, "")), L).
t(n03, L) :- r((open_shared_object('libc.so.6', H), call_shared_object_function(H, "\0\rand")), L).
t(n04, L) :- r((open_shared_object('libc.so.6', H), close_shared_object(H), \+ close_shared_object(H)), L).
"""
"The goal `user:t(name, L)`, `L` a variable."
function _cz_goal(::Type{T}, name::String)::T where {T}
    g = LK.mk_expr(
        T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
    )
    return LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
end
"The kernel's answers of the rows `names` of the program `rows` (written to `dir`), `NAME => L`."
function _cz_kernel(
    ::Type{T}, dir::String, rows::String, names::Vector{String}
)::Vector{Pair{String, String}} where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    f = joinpath(dir, "rows.pl")
    write(f, _CZ_HEAD * rows)
    st, ball = LK.load_file!(gd, ld, f)
    @test st === :ok && ball === nothing
    got = Pair{String, String}[]
    for name in names
        n = 0
        for a in LK.query_answers(ld, _cz_goal(T, name))
            n += 1
            push!(got, name => LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(got, name => "NOROW")
    end
    return got
end
"swipl's answers of the rows of the program `rows` (written to `dir`), `NAME => L`."
function _cz_swipl(dir::String, rows::String)::Vector{Pair{String, String}}
    prog = joinpath(dir, "swi_rows.pl")
    write(prog, _CZ_HEAD * rows)
    drv = joinpath(dir, "drv.pl")
    write(
        drv,
        raw"""
main :- current_prolog_flag(argv, Av), last(Av, P), consult(P),
    forall(t(N, L), format("~w ~w~n", [N, L])).
"""
    )
    cmd = `$(_CZ_SWIPL) -f none -q -g main -t halt $drv -- $prog`
    lines = split(chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n')
    return [
        String(split(l, ' '; limit=2)[1]) => String(split(l, ' '; limit=2)[2]) for
        l in lines
    ]
end
@testset "S13CZ: files that are no shared object, a NUL in a function name, close twice == swipl" begin
    mktempdir() do tmp
        d = realpath(tmp)
        text = joinpath(d, "text.so")
        write(
            text,
            "this file is plain text and no shared object; long enough for a header\n"^2
        )
        rows =
            _CZ_ROWS *
            "t(f01, L) :- r(open_shared_object('$text', _), L).\n" *
            "t(f02, L) :- r(open_shared_object('$d', _), L).\n"
        names = ["n01", "n02", "n03", "n04", "f01", "f02"]
        want = [
            "n01" => "representation_error(nul_terminated_string(\"rand\\0\\x\"))",
            "n02" => "false",
            "n03" => "representation_error(nul_terminated_string(\"\\0\\rand\"))",
            "n04" => "true",
            "f01" => "$text: invalid ELF header",
            "f02" => "$d: cannot read file data: Is a directory"
        ]
        @test _cz_kernel(_CZ, d, rows, names) == want
        if _CZ_SWIPL === nothing
            @test_skip "swipl not on PATH"
        else
            @test _cz_swipl(d, rows) == want
        end
    end
end
@testset "S13CZ: objects that need swipl's C interface are refused at open (hand-written)" begin
    if _CZ_CC === nothing
        @test_skip "no C compiler on PATH: no object to open"
    else
        mktempdir() do tmp
            d = realpath(tmp)
            function so(name::String, code::String)::String
                c = joinpath(d, name * ".c")
                out = joinpath(d, name * ".so")
                write(c, code)
                run(`$(_CZ_CC) -shared -fPIC -o $out $c`)
                return out
            end
            need = so(
                "need",
                "extern int PL_warning(const char *fmt, ...);\n" *
                "void install_lk(void)\n{ PL_warning(\"x\");\n}\n"
            )
            brings = so(
                "brings", "int PL_register_foreign_in_module(void)\n{ return 0;\n}\n"
            )
            plain = so("plain", "void install_lk(void)\n{\n}\n")
            # the rows run in order in one database: a refused object takes no handle, so p01 gets 1
            rows =
                "t(u01, L) :- r(open_shared_object('$need', _), L).\n" *
                "t(u02, L) :- r(open_shared_object('$need', _, [now(false), resolve(lazy)]), L).\n" *
                "t(u03, L) :- r(open_shared_object('$brings', _), L).\n" *
                "t(p01, L) :- r((open_shared_object('$plain', H), H == 1, " *
                "call_shared_object_function(H, install_lk)), L).\n"
            missing_msg = "$need: undefined symbol: PL_warning"
            @test _cz_kernel(_CZ, d, rows, ["u01", "u02", "u03", "p01"]) == [
                "u01" => missing_msg,
                "u02" => missing_msg,
                "u03" => "$brings: needs swipl's C interface, which this system does not provide",
                "p01" => "true"
            ]
        end
    end
end
@testset "S13CZ: an unresolvable function is refused at open under every binding option" begin
    if _CZ_CC === nothing
        @test_skip "no C compiler on PATH: no object to open"
    else
        mktempdir() do tmp
            d = realpath(tmp)
            c = joinpath(d, "lazy.c")
            out = joinpath(d, "lazy.so")
            write(
                c,
                "extern int lk_no_such_function(void);\n" *
                "int install_lk(void)\n{ return lk_no_such_function();\n}\n"
            )
            run(`$(_CZ_CC) -shared -fPIC -o $out $c`)
            # `now(true)` comes first: once an object is loaded, a later open does not rebind it
            rows =
                "t(l01, L) :- r(open_shared_object('$out', _, [now(true)]), L).\n" *
                "t(l02, L) :- r(open_shared_object('$out', _), L).\n" *
                "t(l03, L) :- r(open_shared_object('$out', _, [now(false)]), L).\n" *
                "t(l04, L) :- r(open_shared_object('$out', _, [resolve(lazy)]), L).\n"
            names = ["l01", "l02", "l03", "l04"]
            refused = "$out: undefined symbol: lk_no_such_function"
            # DIVERGES (`open_shared_object`, src/pl-load.jl): swipl answers `true` for l02-l04
            @test _cz_kernel(_CZ, d, rows, names) == [n => refused for n in names]
            if _CZ_SWIPL === nothing
                @test_skip "swipl not on PATH"
            else
                @test _cz_swipl(d, rows) ==
                    ["l01" => refused, "l02" => "true", "l03" => "true", "l04" => "true"]
            end
        end
    end
end
