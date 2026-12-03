# ORIGINAL: a differential of atoms that hold the character 0 against swipl (pl-text.c textToAtom, pl-prims.c compareAtoms, pl-write.c putQuoted); test/core_text/test_char_type_swipl.jl's harness
# test/core_text/test_atom_nul_swipl.jl — NUL-ATOM-1: atoms whose text holds the character 0, through a PROGRAM (the pattern of
# test/core_text/test_char_type_swipl.jl): test_atom_nul_swipl.pl holds the rows, each a predicate `tN(R)`; the kernel consults the
# program and enumerates every solution of every tN/1, and its lines are compared with test_atom_nul_swipl.out — swipl 10.1.20's own,
# printed by the driver below (`ok`, then one line per row: its name and every solution). When `swipl` is on PATH the .out is checked
# against a live run as well, so it cannot go stale.
#   * the kernel kept the character 0 out of its atoms (a Julia Symbol cannot hold it: `Symbol("a\0b")` throws); since NUL-ATOM-1 the
#     atom's text goes into its Symbol with each 0 as the two bytes `C0 80` (src/term_interface.jl `_sym_encode_text`), and `sym_text`,
#     `sym_first_byte`, `compareAtoms` and `show` read it back. DIVERGES(representation, Julia forces it; invisible at the Prolog level):
#     the rows below are the proof. Path to close: a term type whose atom value is not a Symbol (Phase 2).
#   * every row fails without the change: the kernel's line for it is a refusal (`jlerr NotPortedError ...`) or, for the order rows, the
#     byte order of the encoded names (`C0` above every ASCII character). The rows are NOT hand-written answers: swipl's own.
#   * rows t44-t51: U+00C0 against the character 0 (D-1201 (1)); t52-t55: a variable named `_` + the character 0 (AT1-V1, D-1201 (2)): swipl
#     refuses to READ such a name (syntax_error(illegal_character)), so the rows go through `$variable_names` and `$record_clause/3`.
#   * UNTESTED when written (NUL-ATOM-1, edit-only): the .out is swipl's, the kernel's side was never run.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(::Type{T}, x) where {T} = lk_sym(T, Symbol(x))

_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
"A term as the driver's `enc/1` writes it: `V<i>` by first occurrence, atoms and functors by their TEXT's codes (the decoded text: a 0 is the code 0)."
function enc(t::T, seen::Vector{UInt64}=UInt64[])::String where {T}
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        is_blob(t) && return "stream"
        return is_nil(t) ? "nil" : "a" * _codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _NA_PL = joinpath(@__DIR__, "test_atom_nul_swipl.pl")
const _NA_OUT = joinpath(@__DIR__, "test_atom_nul_swipl.out")

# the rows' names, in the order of the program
_na_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_NA_PL, String))])

"""
The kernel's lines: `ok` (the program loaded), then each row's name and solutions. A FRESH engine per row, so a Julia exception out of one
row (a refusal is a `NotPortedError`) is that row's line, `jlerr <type>`, and the rows after it still run.
"""
function kernel_lines(
    ::Type{T}, path::String, names::Vector{String}
)::Vector{String} where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * enc(ball::T)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_tls(T, name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        sols = String[]
        rld = LK.PL_local_data{T}(gd)
        try
            fid = LK.PL_open_foreign_frame(rld)
            a = LK.PL_new_term_refs(rld, 1)
            LK.putSlotValue!(rld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), LK.PutVarMap())
            qid = LK.PL_open_query(
                gd, rld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
            )
            n = 0
            while (n += 1) <= 100
                rc = LK.PL_next_solution(gd, rld, qid)
                if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                    push!(sols, enc(mk_expr(T, T[_tls(T, name), lk_answers(rld, (a:a)...)...])))
                    rc == LK.PL_S_LAST && break
                elseif rc == LK.PL_S_EXCEPTION
                    push!(sols, "exception")
                    break
                else
                    break
                end
            end
            LK.PL_close_query(rld, qid)
            LK.PL_close_foreign_frame(rld, fid)
        catch e
            sols = [
                "jlerr $(nameof(typeof(e)))" * (e isa LK.NotPortedError ? " $(e.what)" : "")
            ]
        end
        push!(out, "$name" * join(" " .* sols))
    end
    return out
end

# the driver swipl runs to print its lines (the .out is its output)
const DRIVER = raw"""
enc(T) :- enc(T, [], _).
enc(V, S0, S) :- var(V), !, ( vidx(S0, V, 0, I) -> S = S0 ; length(S0, I), append(S0, [V], S) ), format("V~w", [I]).
enc(T, S, S) :- T == [], !, write(nil).
enc(T, S, S) :- atom(T), !, atom_codes(T, Cs), format("a~w", [Cs]).
enc(T, S, S) :- string(T), !, string_codes(T, Cs), format("s~w", [Cs]).
enc(T, S, S) :- integer(T), !, format("i~w", [T]).
enc(T, S, S) :- rational(T, N, D), !, format("q~wr~w", [N, D]).
enc(T, S, S) :- float(T), !, format("f~w", [T]).
enc(T, S0, S) :- compound_name_arity(T, N, A),
    ( N == [] -> write('c[]') ; atom_codes(N, Cs), format("c~w", [Cs]) ),
    format("/~w(", [A]), encargs(1, A, T, S0, S), write(')').
encargs(I, A, _, S, S) :- I > A, !.
encargs(I, A, T, S0, S) :- arg(I, T, X), enc(X, S0, S1), ( I < A -> write(',') ; true ),
    I1 is I+1, encargs(I1, A, T, S1, S).
vidx([X|_], V, I, I) :- X == V, !.
vidx([_|Xs], V, I0, I) :- I1 is I0+1, vidx(Xs, V, I1, I).
fz_pred(N) :-
    format("~w", [N]), functor(G, N, 1),
    catch(findnsols(100, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
"""
function swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        withenv("LC_ALL" => "C") do
            read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
        end
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# a code list holding the code 0 (a row's answer that holds the character 0)
_has0(l::String) = occursin(r"[\[,]0[\],]", l)
# a code list holding the code 192 (U+00C0: stored `C3 80`, where the character 0 is `C0 80`)
_has192(l::String) = occursin(r"[\[,]192[\],]", l)

@testset "NUL-ATOM-1: atoms holding the character 0 == swipl's answers (the .out), through a program" begin
    names = _na_names()
    expected = String.(readlines(_NA_OUT))
    # not a vacuous agreement: the .out has a line per row, every row answers, and the rows' evidence is in it
    @test length(names) == 55
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    @test all(l -> !endswith(l, " "), expected)                               # every row has at least one answer
    @test !any(l -> occursin("exception", l) || occursin("jlerr", l), expected)   # swipl accepts every row
    @test count(_has0, expected) >= 25                                   # the character 0 is in the answers
    @test count(l -> occursin("c[45]/2(", l), expected) >= 20                 # the order rows and pairs
    t29 = expected[findfirst(startswith("t29 "), expected)]
    @test occursin("a[60])", t29) && occursin("a[62])", t29) && occursin("a[61])", t29)   # `<`, `>` and `=` all occur
    # NUL-ATOM-1d (D-1201 (1)): the character U+00C0 against the character 0 (`C0` is a kernel atom's first byte ONLY inside `C0 80`:
    # compareAtoms' loop relies on it). Both sides non-empty, one extractor: the rows hold code 192 AND code 0, in both orders
    @test count(_has192, expected) >= 8 && count(l -> _has192(l) && _has0(l), expected) >= 8
    t44 = expected[findfirst(startswith("t44 "), expected)]
    @test occursin("a[0],a[192])", t44) && occursin("a[192],a[0])", t44) && occursin("a[192],a[192])", t44)
    @test occursin("a[60])", t44) && occursin("a[62])", t44) && occursin("a[61])", t44)
    # AT1-V1 (D-1201 (2)): swipl's compiler warnings for a variable named by `_` + the character 0: anonymous (no branch singleton, a
    # multiton one when it occurs twice); the controls (`Y`, `_a`) are the other two answers. A warning is in t52 and t54, none in t53, t55
    @test occursin("c[98,114,97,110,99,104", expected[findfirst(startswith("t52 "), expected)])
    @test endswith(expected[findfirst(startswith("t53 "), expected)], "(nil)")
    @test occursin("c[109,117,108,116,105,116,111,110]/1(V0)", expected[findfirst(startswith("t54 "), expected)])
    @test endswith(expected[findfirst(startswith("t55 "), expected)], "(nil)")

    kl = kernel_lines(_TL, _NA_PL, names)
    @test length(kl) == length(expected)
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, expected[i])
    end
    @test !any(l -> occursin("jlerr", l), kl)                                 # no refusal, no Julia exception
    @test count(_has0, kl) == count(_has0, expected)                          # one extractor: the same rows hold the code 0
    @test count(_has192, kl) == count(_has192, expected)                      # ... and the code 192

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "NUL-ATOM DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        @test swipl_lines(_NA_PL, names) == expected                          # the .out is swipl's, still
    end
end

# the representation itself: an atom's text holds the character 0 as `C0 80` in its Symbol. Judge: the TEXT.
@testset "NUL-ATOM-1: the codec, the term interface and the display on the term type under test" begin
    nul(s) = lk_sym(_TL, LK._sym_of_text(s))
    a = nul("a\0b")
    @test sym_text(a) == "a\0b" && length(sym_text(a)) == 3
    @test sym_first_byte(nul("\0b")) == 0x00 && sym_first_byte(a) == UInt8('a')
    @test lk_atom_text(a) == "'a\\0\\b'"                                      # swipl reads `\0\` as the character 0
    @test sym_key(a) == sym_key(nul("a\0b")) && sym_key(a) != sym_key(lk_sym(_TL, :ab))
    @test lk_eq(a, nul("a\0b")) && !lk_eq(a, lk_sym(_TL, :ab)) && !lk_eq(a, nul("a\0c"))
    # `show` of the reference type's term prints the TEXT (`show` of a Symbol holding `C0 80` throws InvalidCharError)
    if a isa LK.Term
        @test sprint(show, a) == "a\0b"
        @test sprint(show, mk_expr(_TL, [lk_sym(_TL, :f), a])) == "(f a\0b)"
    end
    # the order of atoms on the Symbols (the hot function): 0 below every character, above the end of the text
    S(s) = LK._sym_of_text(s)
    for (x, y, want) in (
        ("\0", "a", -1), ("a\0", "ab", -1), ("a\0", "a\x01", -1), ("\0", "\u0080", -1), ("a\0", "a", 1),
        ("a\0b", "a\0c", -1), ("\0", "", 1), ("a\0b", "a\0b", 0), ("\x01", "\0", 1), ("a", "a\0", -1),
        ("\0\0", "\0", 1), ("ကhello\0world", "ကhello", 1), ("ab", "a\0", 1)
    )
        @test sign(LK.compareAtoms(S(x), S(y))) == want
        @test sign(LK.compareAtoms(S(y), S(x))) == -want
    end
    # the codec: a text without the character 0 is its own Symbol name (no escape, no copy); with it, no 0 reaches the Symbol
    for s in ("", "a", "é", "\U0001D11E", "a b")
        @test LK._sym_encode_text(s) === s && LK._sym_decode_text(s) === s
    end
    for s in ("\0", "a\0b", "\0\0", "\0a\0")
        e = LK._sym_encode_text(s)
        @test !occursin('\0', e) && 0xc0 in codeunits(e) && LK._sym_decode_text(e) == s
        @test String(LK._sym_of_text(s)) == e                                 # a Symbol holds it (no ArgumentError)
    end
    @test_throws ArgumentError Symbol("a\0b")                                 # the platform's refusal, which the escape works around
end
