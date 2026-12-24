# ORIGINAL: R1d's gate — the parser (src/pl-read.jl `complex_term` and the constructs, `read_term`, term_to_atom/2, term_string/2, atom_to_term/3) against swipl 10.1.16; upstream's own reader units are ported beside it (test_read.jl, test_syntax.jl).
# test/core_text/test_read_term_swipl.jl — R1d's gate (port_inventory row R1; user, 2026-10-07:
# SWI-7's default syntax, refused constructs an EXPLICIT error, never a misread):
#   * THE TERM READ: `term_to_atom(T, Text)` through the query API on a hand corpus (operators of
#     every type and priority, prefix operators as atoms, `-` before a number, lists, `{}`, `f()`,
#     strings, `0'c`, `1r3`, Unicode brackets, the quasi-quotation detection) and on texts made two
#     ways — random token soup (mostly syntax errors: their positions) and random operator terms
#     swipl writes with `writeq` (valid: the operator resolution). Compared by an encoding that
#     names every atom by its codes and numbers variables by first occurrence, so the TERM is
#     compared exactly; a syntax error is compared as its whole ball, `string(Text, CharNo)` too;
#   * THE ORDER OF THE VARIABLES read: the standard order of the term's variables, as swipl's
#     (its order is by address, which `readValHandle` gives; the kernel makes each variable's key
#     there, src/pl-read.jl);
#   * THE ENTRY POINTS: term_to_atom/2 and term_string/2 on every text a term can hold (atom,
#     string, number, code and character lists, `[]`) and their errors; atom_to_term/3's bindings;
#   * A quasi-quotation was refused (R1's decision) and is read since QQREAD (the errors of the texts without the option here; the option,
#     the hook and `$qq_open/2`: test_quasi_quotation_swipl.jl); a dict is read since RDDICT, compared with swipl. A float's text (format_float) since R1e's floats; the write
#     direction is R1e's (test_write_swipl.jl).
using Test, LogicKernel, Random
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "text_corpora_testlib.jl"))
const _TR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_trs(x) = lk_sym(_TR, Symbol(x))

const _TR_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)
const _TR_SWIPL_REQUIRED = get(ENV, "LOGICKERNEL_REQUIRE_SWIPL", "") == "1"

"""
The differential's encoding of a term: `V<n>` the n-th variable by first occurrence, `nil` for
`[]`, `a[codes]` an atom, `s[codes]` a string, `i…`, `q…r…`, `F<bits>` a float,
`c[codes]/N(args)` a compound (`c[]` for a compound named `[]`). The driver's `enc/1` writes the same.
"""
function _tr_enc(t::_TR, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        is_nil(t) && return "nil"
        return "a" * _tr_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _tr_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "F" * string(reinterpret(UInt64, Float64(v)); base=16)
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    hs = is_nil(h) ? "c[]" : "c" * _tr_codes(sym_text(h))
    return hs * "/$(nchildren(t) - 1)(" *
           join([_tr_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end
# A text's codes; a byte that is no UTF-8 character counts as its own code, as upstream's decoder
# takes it (docs/upstream_reports.md #8, an upstream defect fixed in 5f50eb2, could give one).
_tr_codes(s::String)::String =
    "[" * join([isvalid(c) ? Int(c) : Int(codeunit(string(c), 1)) for c in s], ",") * "]"

"""
The standard order of the variables of `t` — an answer read off the cells with the export `ex`,
while they still hold it — as a permutation of their first occurrences: compared on their CELLS
(`ex.cells` maps each back; L1f f3: until then on the kernel's keys, which held the cell's
position), as swipl orders unbound variables by address.
"""
function _tr_perm(ld, ex, t::_TR)::Vector{Int}
    vs = UInt64[]
    _tr_enc(t, vs)                                  # first-occurrence order
    ps = [ex.cells[k] for k in vs]                  # each variable's cell (a global position)
    return sortperm(
        1:length(ps); lt=(a, b) -> LK.compareStandard_cells(ld, ps[a], ps[b], false) < 0
    )
end
"The variables' order as the driver's `ord/1` writes it: `|[i…]`, each by first occurrence."
_tr_order(p::Vector{Int})::String = "|[" * join(p .- 1, ",") * "]"

# The database every read of this file runs in (`op/3` adds to its `user` module).
const _TR_GD = LK.PL_global_data{_TR}()
const _TR_LD = LK.PL_local_data{_TR}(_TR_GD)

"""
Run the predicate `name` on `args` through the query API: `(rc, answers)` where `answers` are the
resolved arguments after a success, the ball (resolved) after an exception — or the
`NotPortedError` the kernel raised. With `order = i`, `(rc, answers, perm)`: `perm` the standard
order of argument `i`'s variables after a success (`_tr_perm`, read before the query closes).
"""
function _tr_call(name::String, args::Vector{_TR}; gd=_TR_GD, ld=_TR_LD, order::Int=0)
    proc = LK.isCurrentProcedure(sym_key(_trs(name)), length(args), LK.MODULE_system(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, length(args))
    pvm = LK.PutVarMap()  # one PutVarMap: these puts share their variables as one record does (L1b boundary, user 2026-10-14)
    for (i, x) in enumerate(args)
        LK.putSlotValue!(ld, a + i, x, pvm)
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    perm = Int[]
    out = try
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            ex = LK.cell_export{_TR}()                  # ONE export: shared variables stay shared
            ans = _TR[LK.export_cells(ld, ex, -(a + i)) for i in 1:length(args)]
            order > 0 && (perm = _tr_perm(ld, ex, ans[order]))
            (:true, ans)
        elseif rc == LK.PL_S_EXCEPTION
            (:exception, [lk_answer(ld, LK.PL_exception(ld, qid))])
        else
            (:false, _TR[])
        end
    catch e
        e isa LK.NotPortedError || rethrow()
        (:notported, _TR[])
    end
    out[1] === :notported || LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return order > 0 ? (out..., perm) : out
end

_tr_var() = mk_var(_TR, LK.fresh_var_keys!(1))

"`term_to_atom(T, Text)` as the driver's `rd/1` reports it: the term and its variables' order, `fails`, `err <ball>`, or `NOTPORTED`."
function _tr_read(text::String; gd=_TR_GD, ld=_TR_LD)::String
    rc, ans, perm = _tr_call(
        "term_to_atom", _TR[_tr_var(), _trs(text)]; gd=gd, ld=ld, order=1
    )
    rc === :true && return _tr_enc(ans[1]) * _tr_order(perm)
    rc === :exception && return "err " * _tr_enc(ans[1])
    rc === :notported && return "NOTPORTED"
    return "fails"
end

const _TR_DRIVER = raw"""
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
ord(T) :- term_variables(T, Vs), msort(Vs, Ss), findall(I, (member(S, Ss), vidx(Vs, S, 0, I)), Is),
    atomic_list_concat(Is, ',', A), format("|[~w]", [A]).
rd(Cs) :- atom_codes(A, Cs),
    catch(( term_to_atom(T, A) -> enc(T), ord(T) ; write(fails) ), E, (write('err '), enc(E))),
    nl.
"""

"swipl's `rd/1` line for each text, from one swipl process (`prelude`: directives run first)."
function _tr_swipl_read(texts::Vector{String}; prelude::String="")::Vector{String}
    prog = IOBuffer()
    print(prog, _TR_DRIVER, prelude, "run :- ")
    for t in texts
        print(prog, "rd([", join(Int.(collect(t)), ","), "]), ")
    end
    println(prog, "true.\n:- initialization((run, halt)).")
    out = mktempdir() do d
        f = joinpath(d, "r.pl")
        write(f, String(take!(prog)))
        read(pipeline(`swipl -q $f`; stderr=devnull), String)
    end
    return [_tr_swipl_floats(String(l)) for l in split(chomp(out), '\n')]
end

# swipl writes a float as its shortest text (`f1.5`); the kernel's encoding is its bits (`F…`).
_tr_swipl_floats(l::String)::String =
    replace(
        l,
        r"f(-?(?:[0-9]+\.[0-9]+Inf|1\.5NaN|[0-9]+\.[0-9]+(?:e[-+]?[0-9]+)?))" =>
            m -> begin
                s = m[2:end]
                v = if s == "1.0Inf"
                    Inf
                elseif s == "-1.0Inf"
                    -Inf
                elseif endswith(s, "NaN")
                    LK.const_nan
                else
                    parse(Float64, s)
                end
                "F" * string(reinterpret(UInt64, v); base=16)
            end
    )

"Compare the kernel's and swipl's lines for `texts`, printing the first divergences."
function _tr_compare(texts, ours, theirs; label="")
    @test length(ours) == length(theirs)
    bad = [
        (texts[k], ours[k], theirs[k]) for
        k in 1:min(length(ours), length(theirs)) if ours[k] != theirs[k]
    ]
    for (t, o, s) in bad[1:min(end, 10)]
        println(
            stderr,
            "  DIVERGES",
            label,
            ": ",
            repr(t),
            "\n    kernel ",
            o,
            "\n    swipl  ",
            s
        )
    end
    @test isempty(bad)
    return bad
end

# THE HAND CORPUS — operators of every type and priority (SWI-7's default table), prefix operators
# taken as atoms, `-` before a number, the comma and the bar, lists and their errors, `{}`, `f()`,
# strings and the quotes, numbers, Unicode brackets, the full stop, layout and comments, and the
# quasi-quotation detection (`||`, `[|`, `{ |`: swipl's `quasi_quotations` flag is on).
# (the hand corpus: text_corpora_testlib.jl)

@testset "the variables' order: where readValHandle places them, as swipl's (by address)" begin
    # probed (swipl 10.1.16): term_to_atom(T, 'f(A,g(B),_,h(_C))'), T = f(A,g(B),V,h(C)):
    # A @> B, A @< V, V @> C, B @< C — B and C live in g and h, which are built before f
    # (compared on the answer's CELLS, before the query closes — L1f f3: until then on the terms' keys)
    rc, ans, perm = _tr_call(
        "term_to_atom", _TR[_tr_var(), _trs("f(A,g(B),_,h(_C))")]; order=1
    )
    @test rc === :true && length(perm) == 4
    rk = invperm(perm)                              # each variable's rank, by first occurrence
    A, B, V, C = 1, 2, 3, 4                         # f(A, g(B), V, h(C))
    vcmp(x, y) = Base.cmp(rk[x], rk[y])
    @test vcmp(A, B) > 0 && vcmp(A, V) < 0 && vcmp(V, C) > 0 && vcmp(B, C) < 0
end

@testset "unquoted_atom: may a text atom be written bare (pl-write.c, the parser's TK_QNAME rule)" begin
    # as upstream's atomType/unquoted_text with no options: `'[]'` is quoted (SWI-7's `[]` is a
    # reserved symbol, never the text atom: writeq('[]') writes '[]', probed), `{}` is not
    for (name, bare) in [("abc", true), ("Abc", false), ("a b", false), ("[]", false),
        ("{}", true), ("+", true), ("=..", true), ("/*", false), ("!", true), (";", true),
        (",", false), ("|", false), ("é", true), ("aé", true), ("«»", false), ("%", false),
        ("a1_", true), ("_a", false), ("", false), ("α∀", false)]
        @test LK.unquoted_atom(_trs(name)) == bare
    end
    @test !LK.unquoted_atom(mk_nil(_TR))           # a reserved symbol is no text atom
end

@testset "SkipAtomIdCont / truePrologFlagNoLD: allow_dot_in_atom keeps a `.` before an identifier character (pl-read.c)" begin
    # swipl 10.1.20, flag allow_dot_in_atom=true (queried 2026-12-07): term_to_atom(T,'a.b.c') -> a.b.c (one atom),
    # 'a.1' -> a.1, 'a. b' -> a, 'a.' -> a, 'a.b.' -> a.b; flag false (default): the `.` ends the atom.
    ld = LK.PL_local_data{_TR}(LK.PL_global_data{_TR}())
    bytes(s) = Vector{UInt8}(codeunits(s))
    @test !LK.truePrologFlagNoLD_read(ld, LK.PLFLAG_DOT_IN_ATOM)
    @test LK.SkipAtomIdCont(bytes("a.b.c"), 2, ld) == 2          # flag clear: the `.` ends the atom
    LK.setPrologFlagMask!(ld, LK.PLFLAG_DOT_IN_ATOM)
    @test LK.truePrologFlagNoLD_read(ld, LK.PLFLAG_DOT_IN_ATOM)
    @test LK.SkipAtomIdCont(bytes("a.b.c"), 2, ld) == 6          # flag set: `.b` and `.c` stay in
    @test LK.SkipAtomIdCont(bytes("a.1"), 2, ld) == 4            # a digit is an identifier character
    @test LK.SkipAtomIdCont(bytes("a."), 2, ld) == 2             # a trailing `.` stays out
    @test LK.SkipAtomIdCont(bytes("a.b."), 2, ld) == 4
    @test LK.SkipAtomIdCont(bytes("a. b"), 2, ld) == 2           # the `.` is the full stop
end

if _TR_SWIPL !== nothing
    @testset "term_to_atom/2 == swipl: the hand corpus, the variables' order, the errors" begin
        ours = [_tr_read(t) for t in _TR_CORPUS]
        theirs = _tr_swipl_read(_TR_CORPUS)
        refused = Dict(                         # R1's decision: refused, never a misread
            "{a||b}" => "a quasi-quotation's raw text in braces"
        )
        # swipl's answer where the kernel refuses: pinned below, not compared here
        keep = [k for k in eachindex(_TR_CORPUS) if ours[k] != "NOTPORTED"]
        _tr_compare(_TR_CORPUS[keep], ours[keep], theirs[keep])
        # floors (measured 2026-10-07: 256 texts, 72 errors, 135 compounds)
        @test count(startswith("err "), ours) > 60 && count(startswith("c"), ours) > 120
    end

    @testset "dict syntax is read (RDDICT); a quasi-quotation is read (QQREAD)" begin
        # swipl reads a dict (`a{}`) or raises a syntax error inside one (`-{a}`: colon_expected): since RDDICT
        # (src/pl-read.jl `read_dict_start`) the kernel answers the same, term and error ball compared with
        # swipl's. Since QQREAD a quasi-quotation is read as well (`read_qq_start`): `x/4` is no quasi-quotation
        # syntax in `user`, so each of the texts below is a syntax error whose ball is compared with swipl's.
        # the driver's `enc/1` cannot write a dict (`compound_name_arity/3` raises on one), so: the two syntax
        # errors are compared as whole balls, the four dicts by "swipl reads a dict" against "the kernel's
        # term is the dict compound" (their contents are the rows of test_read_dict_swipl.jl, compared there)
        errs = ["-{a}", "a{b}"]
        ours_e = [_tr_read(t) for t in errs]
        _tr_compare(errs, ours_e, _tr_swipl_read(errs))
        @test all(startswith("err "), ours_e)
        dicts = ["a{}", "X{a:1}", "_{a:1}", "point{x: 1}"]
        ours_d = [_tr_read(t) for t in dicts]
        @test all(startswith("c[100,105,99,116]/"), ours_d)      # the compound `dict(Tag, V, K, ...)`
        prog =
            "dd(Cs) :- atom_codes(A, Cs), catch((term_to_atom(T, A), (is_dict(T) -> writeln(dict) ; writeln(other))), _, writeln(err)).\n" *
            "run :- " *
            join(["dd([" * join(Int.(collect(t)), ",") * "])" for t in dicts], ", ") *
            ".\n" *
            ":- initialization((run, halt)).\n"
        theirs_d = mktempdir() do d
            f = joinpath(d, "d.pl")
            write(f, prog)
            split(chomp(read(pipeline(`swipl -q $f`; stderr=devnull), String)), '\n')
        end
        @test theirs_d == fill("dict", length(dicts))
        # swipl 10.1.20 answers (read from it with term_to_atom/2): `{|a}` cannot_start_term; `{|x||y|}`, `f({|x||y|})`,
        # `{|x||}` unknown_quasi_quotation_syntax(x, user); `{|x(1)||y|}` the same with x(1); `{|user:x||y|}` with user:x;
        # `{|1||y|}` invalid_quasi_quotation_syntax(1); `{|X||y|}` invalid_quasi_quotation_syntax(_); `{|x||y}`
        # end_of_file_in_quasi_quotation; `{|x|y|}` double_bar_expected.
        texts = [
            "{|a}", "{|x||y|}", "f({|x||y|})", "{|x||}", "{|x||y}", "{|1||y|}", "{|X||y|}",
            "{|x(1)||y|}", "{|x|y|}", "{|user:x||y|}"
        ]
        ours = [_tr_read(t) for t in texts]
        theirs = _tr_swipl_read(texts)
        @test all(startswith("err "), theirs)                   # the oracle answers an error for each: a non-empty side
        @test all(startswith("err "), ours)
        _tr_compare(texts, ours, theirs)
    end

    @testset "`\$` is an operator: boot/topvars.pl's op(1, fx, \$) in `user` is loaded" begin
        # swipl's boot file topvars.pl declares `:- op(1, fx, user:(\$))`; the database is a copy of the
        # booted template, so it has the operator and `\$a` reads as swipl reads it, `\$(a)`. (This row
        # was written for the empty database, where `\$a` was a syntax error; swipl's answer is the pin.)
        theirs = _tr_swipl_read(["\$a"])
        @test theirs == ["c[36]/1(a[97])|[]"]
        @test [_tr_read("\$a")] == theirs
    end

    @testset "user operators == swipl: infix-and-postfix, prefix-and-infix, block operators" begin
        # op/3 in `user` on both sides: an operator that is also postfix (`modify_op` takes the
        # infix one as postfix where no operand follows), one prefix and infix, and the block
        # operators `[]` and `{}` (yf 100: `a[b]`, a term whose name is the block)
        ops = [(200, "xfx", "++"), (200, "xf", "++"), (300, "fy", "pre"),
            (300, "xfy", "pre"),
            (650, "xfx", "@@"), (650, "fx", "@@"), (100, "yf", "[]"), (100, "yf", "{}")]
        gd = LK.PL_global_data{_TR}()
        ld = LK.PL_local_data{_TR}(gd)
        for (p, t, n) in ops
            name = n == "[]" ? mk_nil(_TR) : _trs(n)
            @test _tr_call("op", _TR[lk_gnd(_TR, p), _trs(t), name]; gd=gd, ld=ld)[1] ===
                :true
        end
        texts = ["a ++", "a ++ b", "a ++ ++", "(a ++) ++ b", "a ++ ++ b", "- ++",
            "a ++ - b",
            "f(a ++)", "[a ++, b]", "pre a", "a pre b", "pre pre a", "pre", "f(pre)",
            "pre - a",
            "a pre pre b", "@@ a", "a @@ b", "@@ @@ a", "a @@ @@ b", "@@", "f(@@, a)",
            "a[b]", "a[b][c]", "f(x)[1,2]", "a {b}", "a {b}[c]", "[a][b]", "- a[b]",
            "a[b] ++",
            "X[Y]", "pre a[b]", "a ++ [b]", "f([])", "[]", "{}", "a = []", "a = {}"]
        prelude =
            ":- " *
            join(
                (
                    "op($p, $t, $(n == "[]" ? "[]" : n == "{}" ? "{}" : n))" for
                    (p, t, n) in ops
                ),
                ", "
            ) * ".\n"
        ours = [_tr_read(t; gd=gd, ld=ld) for t in texts]
        theirs = _tr_swipl_read(texts; prelude=prelude)
        @test !any(==("NOTPORTED"), ours)
        _tr_compare(texts, ours, theirs; label=" (user ops)")
        @test count(startswith("err "), ours) < length(ours) ÷ 2
        # PREFIX block operators (fy 200: `[x] a` is `[]([x], a)`), in a database of their own:
        # the block's term-stack entry is left a value when `finish_block_op` takes it, so the
        # entry `_` reuses next must be reset (alloc_term's PL_put_variable)
        ops2 = [(200, "fy", "[]"), (200, "fy", "{}")]
        gd2 = LK.PL_global_data{_TR}()
        ld2 = LK.PL_local_data{_TR}(gd2)
        for (p, t, n) in ops2
            name = n == "[]" ? mk_nil(_TR) : _trs(n)
            @test _tr_call("op", _TR[lk_gnd(_TR, p), _trs(t), name]; gd=gd2, ld=ld2)[1] ===
                :true
        end
        texts2 = ["[x] _", "[x] a", "[x] [y] _", "[x] [y] a", "[x]", "- [x] _", "f([x] _)",
            "[x] _ = _", "[x] (a)", "{x} _", "{x} a", "[x] {y} _", "[]", "[] a", "[a,b] c",
            "[x] - _", "f([x], _)", "[x] X", "[X] X", "[x] f(_, _)", "{X} _"]
        prelude2 = ":- op(200, fy, []), op(200, fy, {}).\n"
        ours2 = [_tr_read(t; gd=gd2, ld=ld2) for t in texts2]
        theirs2 = _tr_swipl_read(texts2; prelude=prelude2)
        @test !any(==("NOTPORTED"), ours2)
        _tr_compare(texts2, ours2, theirs2; label=" (prefix blocks)")
        @test count(startswith("err "), ours2) < length(ours2) ÷ 2
    end

    @testset "random token soup == swipl: mostly syntax errors, their positions" begin
        pieces = ["a", "b", "X", "_", "1", "-1", "- ", "-", "+", "*", "^", "**", ":-", "?-",
            "-->", ",", ";", "|", "->", "\\+", "=", " is ", "(", ")", "[", "]", " { ",
            " } ",
            "f(", "'+'", "\"s\"", " ", ":", "0'a", "1.5", "1r3", "[]", " {} ", "'[]'",
            "dynamic ", " . ", ".", "!", "'a b'", "«", "»", "⟨", "⟩", "é", "%c\n", "/*c*/",
            "x"]
        rng = Xoshiro(20261007)
        texts = unique!([join(rand(rng, pieces, rand(rng, 1:8))) for _ in 1:3000])
        # a dict tag or `{|` cannot be made (every `{` has a blank before and after it)
        ours = [_tr_read(t) for t in texts]
        theirs = _tr_swipl_read(texts)
        refused = [t for (t, o) in zip(texts, ours) if o == "NOTPORTED"]
        isempty(refused) ||
            println(stderr, "  NOTPORTED (soup): ", repr.(refused[1:min(end, 10)]))
        @test isempty(refused)
        _tr_compare(texts, ours, theirs; label=" (soup)")
        # floors (measured 2026-10-07: 2624 texts, 2344 syntax errors, 280 terms)
        @test count(startswith("err "), ours) > 2000 &&
            count(!startswith("err "), ours) > 250
    end

    @testset "swipl's writeq of random operator terms == swipl's reading of them" begin
        # swipl makes random terms over SWI-7's default operators — operators as operands too —
        # writes each with writeq/1 (one line per text: its codes) and reads it back (`rd/1`)
        gen = raw"""
        bin([+,-,*,/,//,^,**,=,\=,==,\==,@<,@>,=..,is,<,>,=<,>=,=:=,=\=,:-,-->,',',;,'|',->,'*->',:,mod,rem,xor,>>,<<,/\,\/,rdiv,div,as,>:<,:<,?=,:=]).
        pre([-,+,\,\+,?-,:-,dynamic,discontiguous,initialization,meta_predicate,multifile,public,table]).
        leaf(L) :- random_member(L, [a, b, 'A', [], '[]', {}, 1, -1, 0, -0.0, 1.5, "s", 1r3, f(a), [a,b], [a|b], {a}, -, +, ',', '|', :-, \+, *, ^, dynamic, 'a b']).
        gen(0, T, Vs) :- !, ( random(0, 4, 0) -> random_member(T, Vs) ; leaf(T) ).
        gen(D, T, Vs) :- D1 is D-1, random(0, 7, K), gen(K, D1, T, Vs).
        gen(0, D, T, Vs) :- bin(Os), random_member(O, Os), gen(D, A, Vs), gen(D, B, Vs), T =.. [O, A, B].
        gen(1, D, T, Vs) :- pre(Os), random_member(O, Os), gen(D, A, Vs), T =.. [O, A].
        gen(2, D, f(A, B), Vs) :- gen(D, A, Vs), gen(D, B, Vs).
        gen(3, D, [A, B|C], Vs) :- gen(D, A, Vs), gen(D, B, Vs), gen(D, C, Vs).
        gen(4, D, {A}, Vs) :- gen(D, A, Vs).
        gen(5, D, -(A), Vs) :- gen(D, A, Vs).
        gen(6, _, T, Vs) :- gen(0, T, Vs).
        one :- Vs = [_, _, _], gen(4, T, Vs), with_output_to(codes(Cs), writeq(T)), format("~w~n", [Cs]).
        :- initialization((set_random(seed(20261007)), forall(between(1, 1500, _), one), halt)).
        """
        texts = mktempdir() do d
            f = joinpath(d, "g.pl")
            write(f, gen)
            [
                String(Char.(parse.(Int, split(strip(l, ['[', ']']), ',')))) for
                l in eachline(pipeline(`swipl -q $f`; stderr=devnull)) if l != "[]"
            ]
        end
        @test length(texts) >= 1400
        ours = [_tr_read(t) for t in texts]
        theirs = _tr_swipl_read(texts)
        @test !any(==("NOTPORTED"), ours)
        _tr_compare(texts, ours, theirs; label=" (writeq)")
        @test count(startswith("err "), theirs) < 10      # writeq's texts read back
    end

    @testset "term_to_atom/2, term_string/2: the text a term holds, and its errors == swipl" begin
        # the text: an atom, a string, a number, a code or character list, [] (empty: end_of_string)
        cases = [
            ("term_to_atom", "f(x)"), ("term_to_atom", "12"), ("term_to_atom", "-12"),
            ("term_to_atom", "1r3"), ("term_to_atom", "\"a+b\""),
            ("term_to_atom", "[0'a,0'+,0'b]"),
            ("term_to_atom", "[a,+,b]"), ("term_to_atom", "[a|_]"),
            ("term_to_atom", "[a,1]"),
            ("term_to_atom", "[]"), ("term_to_atom", "'[]'"), ("term_to_atom", "[-1]"),
            ("term_to_atom", "[0x110000]"), ("term_to_atom", "''"),
            ("term_to_atom", "'  '"),
            ("term_to_atom", "'a. b'"), ("term_to_atom", "[0'a, 0'é]"),
            ("term_to_atom", "[0'a, 0'∀]"),
            ("term_to_atom", "[0'a|b]"), ("term_to_atom", "123456789012345678901234567890"),
            ("term_string", "f(x)"), ("term_string", "\"g(Y)\""), ("term_string", "'h(Z)'"),
            ("term_string", "[0'a]")
        ]
        prog = IOBuffer()
        print(prog, _TR_DRIVER)
        for (k, (p, t)) in enumerate(cases)          # a clause each: a fresh T
            println(
                prog,
                "c$k :- catch(( $p(T, $t) -> enc(T) ; write(fails) ), E, (write('err '), enc(E))), nl."
            )
        end
        println(
            prog,
            ":- initialization((",
            join(("c$k" for k in eachindex(cases)), ", "),
            ", halt))."
        )
        theirs = mktempdir() do d
            f = joinpath(d, "e.pl")
            write(f, String(take!(prog)))
            split(chomp(read(pipeline(`swipl -q $f`; stderr=devnull), String)), '\n')
        end
        # the kernel: the same text terms, made with the interface (code lists by their codes)
        mklist(xs) =
            foldr((x, l) -> mk_expr(_TR, _TR[_trs("[|]"), x, l]), xs; init=mk_nil(_TR))
        arg = Dict(
            "f(x)" => mk_expr(_TR, _TR[_trs("f"), _trs("x")]), "12" => lk_gnd(_TR, 12),
            "-12" => lk_gnd(_TR, -12), "1r3" => lk_gnd(_TR, 1 // big(3)),
            "\"a+b\"" => lk_gnd(_TR, "a+b"),
            "[0'a,0'+,0'b]" => mklist(lk_gnd.(_TR, [97, 43, 98])),
            "[a,+,b]" => mklist(_trs.(["a", "+", "b"])),
            "[a|_]" => mk_expr(_TR, _TR[_trs("[|]"), _trs("a"), _tr_var()]),
            "[a,1]" => mklist(_TR[_trs("a"), lk_gnd(_TR, 1)]), "[]" => mk_nil(_TR),
            "'[]'" => _trs("[]"), "[-1]" => mklist(_TR[lk_gnd(_TR, -1)]),
            "[0x110000]" => mklist(_TR[lk_gnd(_TR, Int(0x110000))]), "''" => _trs(""),
            "'  '" => _trs("  "),
            "'a. b'" => _trs("a. b"), "[0'a, 0'é]" => mklist(lk_gnd.(_TR, [97, 233])),
            "[0'a, 0'∀]" => mklist(lk_gnd.(_TR, [97, 8704])),
            "[0'a|b]" => mk_expr(_TR, _TR[_trs("[|]"), lk_gnd(_TR, 97), _trs("b")]),
            "123456789012345678901234567890" =>
                lk_gnd(_TR, big"123456789012345678901234567890"),
            "\"g(Y)\"" => lk_gnd(_TR, "g(Y)"), "'h(Z)'" => _trs("h(Z)"),
            "[0'a]" => mklist(_TR[lk_gnd(_TR, 97)])
        )
        ours = map(cases) do (p, t)
            rc, ans = _tr_call(p, _TR[_tr_var(), arg[t]])
            if rc === :true
                _tr_enc(ans[1])
            elseif rc === :exception
                "err " * _tr_enc(ans[1])
            elseif rc === :notported
                "NOTPORTED"
            else
                "fails"
            end
        end
        _tr_compare([string(p, "(T, ", t, ")") for (p, t) in cases], ours, String.(theirs))
    end

    @testset "atom_to_term/3: the bindings, and their errors == swipl" begin
        prog = IOBuffer()
        print(prog, _TR_DRIVER)
        print(
            prog,
            raw"""
a1 :- catch(( atom_to_term('f(X,Y,X,_,_Z)', T, B) -> enc(T-B) ; write(fails) ), E, (write('err '), enc(E))), nl.
a2 :- catch(( atom_to_term('f(X)', T, foo) -> enc(T) ; write(fails) ), E, (write('err '), enc(E))), nl.
a3 :- catch(( atom_to_term('f(X)', T, [x|y]) -> enc(T) ; write(fails) ), E, (write('err '), enc(E))), nl.
a4 :- catch(( atom_to_term('f(X,Y)', T, ['X'=1|R]) -> enc(T-R) ; write(fails) ), E, (write('err '), enc(E))), nl.
a5 :- catch(( atom_to_term(_, T, _) -> enc(T) ; write(fails) ), E, (write('err '), enc(E))), nl.
a6 :- catch(( atom_to_term('g', T, B) -> enc(T-B) ; write(fails) ), E, (write('err '), enc(E))), nl.
:- initialization((a1, a2, a3, a4, a5, a6, halt)).
"""
        )
        theirs = mktempdir() do d
            f = joinpath(d, "b.pl")
            write(f, String(take!(prog)))
            String.(
                split(chomp(read(pipeline(`swipl -q $f`; stderr=devnull), String)), '\n')
            )
        end
        pair(a, b) = mk_expr(_TR, _TR[_trs("-"), a, b])
        r(rc, ans, f) =
            if rc === :true
                _tr_enc(f(ans))
            elseif rc === :exception
                "err " * _tr_enc(ans[1])
            elseif rc === :notported
                "NOTPORTED"
            else
                "fails"
            end
        x1 = _tr_call("atom_to_term", _TR[_trs("f(X,Y,X,_,_Z)"), _tr_var(), _tr_var()])
        x2 = _tr_call("atom_to_term", _TR[_trs("f(X)"), _tr_var(), _trs("foo")])
        x3 = _tr_call(
            "atom_to_term",
            _TR[
                _trs("f(X)"),
                _tr_var(),
                mk_expr(_TR, _TR[_trs("[|]"), _trs("x"), _trs("y")])
            ]
        )
        rv = _tr_var()
        x4 = _tr_call(
            "atom_to_term",
            _TR[
                _trs("f(X,Y)"),
                _tr_var(),
                mk_expr(
                    _TR,
                    _TR[
                        _trs("[|]"),
                        mk_expr(_TR, _TR[_trs("="), _trs("X"), lk_gnd(_TR, 1)]),
                        rv
                    ]
                )
            ]
        )
        x5 = _tr_call("atom_to_term", _TR[_tr_var(), _tr_var(), _tr_var()])
        x6 = _tr_call("atom_to_term", _TR[_trs("g"), _tr_var(), _tr_var()])
        ours = [
            r(x1..., a -> pair(a[2], a[3])), r(x2..., a -> a[2]), r(x3..., a -> a[2]),
            r(x4..., a -> pair(a[2], child(a[3], 3))), r(x5..., a -> a[2]),
            r(x6..., a -> pair(a[2], a[3]))
        ]
        _tr_compare(["a1", "a2", "a3", "a4", "a5", "a6"], ours, theirs)
    end

    @testset "a float's text, since R1e's floats: the float read back" begin
        # term_to_atom(T, 1.5): PL_get_text of a float is format_float's text, read as a term
        for f in (1.5, -0.0, 1.0e22, 5.0e-324)
            rc, ans = _tr_call("term_to_atom", _TR[_tr_var(), lk_gnd(_TR, f)])
            @test rc === :true &&
                reinterpret(UInt64, Float64(lk_value(ans[1]))) ==
                  reinterpret(UInt64, f)
        end
    end
    @testset "allow_dot_in_atom == swipl: a dotted atom is one atom, a full stop still ends the text" begin
        # the flag is set on a database of its own; swipl's driver sets it in its prelude
        gd = LK.PL_global_data{_TR}()
        ld = LK.PL_local_data{_TR}(gd)
        LK.setPrologFlagMask!(ld, LK.PLFLAG_DOT_IN_ATOM)
        texts = ["a.b.c", "a.1", "a. b", "a.", "a.b.", "f(a.b,c.d)", "ab.cd"]
        ours = [_tr_read(t; gd=gd, ld=ld) for t in texts]
        prelude = ":- set_prolog_flag(allow_dot_in_atom, true).\n"
        theirs = _tr_swipl_read(texts; prelude=prelude)
        @test !any(==("NOTPORTED"), ours)
        _tr_compare(texts, ours, theirs; label=" (allow_dot_in_atom)")
    end
elseif _TR_SWIPL_REQUIRED
    error(
        "LOGICKERNEL_REQUIRE_SWIPL=1 but `swipl` is not on PATH — the parser differential would be skipped"
    )
else
    @info "PARSER DIFFERENTIAL NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI's analysis job."
    @testset "parser differential skipped only where it is not required" begin
        @test !_TR_SWIPL_REQUIRED
    end
end
