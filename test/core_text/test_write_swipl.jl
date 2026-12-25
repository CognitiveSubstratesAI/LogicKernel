# ORIGINAL: R1e's gate — the writer's core (src/pl-write.jl `writeTerm2` and its state machine, the token layer, `PL_write_term`; term_to_atom/2 and term_string/2's write direction) against swipl 10.1.16.
# test/core_text/test_write_swipl.jl — R1e's gate (user, 2026-10-07: 1b — the writer's CORE first;
# 3a — print/1 pinned against swipl; 4a — a cyclic term refused explicitly):
#   * THE TEXT WRITTEN, five ways for every term — term_to_atom/2 and term_string/2 through the
#     query API, and `PL_write_term` with writeq/1's, print/1's and write/1's flags — compared with
#     swipl's term_to_atom/2, term_string/2, writeq/1, print/1 (no user:portray/1) and write/1, on
#     a hand corpus (operators of every type and priority, prefix operators before numbers and
#     brackets, atoms that are operators as arguments, quoting and escapes, Unicode, `'$VAR'`,
#     lists, `{}`, bracket pairs, numbers, strings) and on random terms built on both sides from
#     one encoding. A variable is written `_<number>`, and its number is never compared: both
#     texts name their variables `_V0`, `_V1`… by first occurrence before they are compared;
#   * THE OPERATOR TABLE: swipl's boot files add `$` (boot/topvars.pl, R2; the kernel has pl-op.c's
#     table, `.` and `:=` included); the driver removes it, so both sides write with one table;
#   * ONCE REFUSED, NOW WRITTEN: a float (R1e's floats) and an atom holding the character 0
#     (NUL-ATOM-1), with swipl's text. Since group F (D-0123),
#     compared with swipl instead of refused: a cyclic term (`X = f(X)`, a cycle through two
#     lists, and a cyclic exception ball: `PL_factorize_term`, decision 4a) and user:portray/1
#     defined (upstream's `callPortray`, decision 3a);
#   * DEPTH: a term 100,000 levels deep and a list of 100,000 elements, written without recursion;
#   * upstream's units for its two writer fixes (docs/upstream_reports.md #11, #12; swipl-devel
#     tests/core_text/test_write.pl `quote_non_ascii`, `op_4`, `bracket_1..3`), pinned here.
using Test, LogicKernel, Random
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "text_corpora_testlib.jl"))
const _TW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tws(x) = lk_sym(_TW, Symbol(x))
_twf(f, xs::_TW...) = mk_expr(_TW, _TW[_tws(f), xs...])
_tw_var() = mk_var(_TW, LK.fresh_var_keys!(1))
_tw_int(n::Integer) =
    typemin(Int64) <= n <= typemax(Int64) ? lk_gnd(_TW, Int64(n)) : lk_gnd(_TW, BigInt(n))

const _TW_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)
const _TW_SWIPL_REQUIRED = get(ENV, "LOGICKERNEL_REQUIRE_SWIPL", "") == "1"

# The database every query of this file runs in.
const _TW_GD = LK.PL_global_data{_TW}()
const _TW_LD = LK.PL_local_data{_TW}(_TW_GD)

"""
Run the predicate `name` on `args` through the query API: `(rc, answers)` — the resolved
arguments after a success, the ball (resolved) after an exception, or `:notported`.
"""
function _tw_call(name::String, args::Vector{_TW}; gd=_TW_GD, ld=_TW_LD)
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, length(args))
    pvm = LK.PutVarMap()  # one PutVarMap: these puts share their variables as one record does (L1b boundary, user 2026-10-14)
    for (i, x) in enumerate(args)
        LK.putSlotValue!(ld, a + i, x, pvm)
    end
    out = _tw_call_refs(name, a, length(args); gd=gd, ld=ld)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

"`_tw_call` on the `n` term references from `a`, holding the arguments as the caller laid them on the cells."
function _tw_call_refs(name::String, a::Int, n::Int; gd=_TW_GD, ld=_TW_LD)
    proc = LK.isCurrentProcedure(sym_key(_tws(name)), n, LK.MODULE_system(gd))
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    out = try
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            (:true, lk_answers(ld, (a:(a + n - 1))...))
        elseif rc == LK.PL_S_EXCEPTION
            (:exception, [lk_answer(ld, LK.PL_exception(ld, qid))])
        else
            (:false, _TW[])
        end
    catch e
        e isa LK.NotPortedError || rethrow()
        (:notported, _TW[])
    end
    out[1] === :notported || LK.PL_close_query(ld, qid)
    return out
end

"`PL_write_term` of `t` with `flags` to a memory stream: its text, or `NOTPORTED`, or `fails`."
function _tw_write(t::_TW, flags::Int; gd=_TW_GD, ld=_TW_LD)::String
    fid = LK.PL_open_foreign_frame(ld)
    r = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, r + 1, t)
    out = _tw_write_ref(r, flags; gd=gd, ld=ld)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

"`_tw_write` of the term that term reference `r` holds (laid on the cells: a cyclic one too)."
function _tw_write_ref(r::Int, flags::Int; gd=_TW_GD, ld=_TW_LD)::String
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    res = try
        LK.PL_write_term(gd, ld, s, r, 1200, flags) ? :ok : :fails
    catch e
        e isa LK.NotPortedError || rethrow()
        :notported
    end
    LK.Sclose(s)
    res === :notported && return "NOTPORTED"
    res === :fails && return "fails"
    b = bufp[]
    return (b === nothing || sizep[] == 0) ? "" : String(b[1:sizep[]])
end

# writeq/1, print/1 (print_write_options [portray(true), quoted(true), numbervars(true)]: probed),
# write/1 — the flags pl-write.c's do_write2 and pl_write_term3 give them; PL_write_term adds the
# module's character escapes, as both do. print/1 is NOT writeq/1 plus portray (decision 3a's
# condition, measured here): pl_write_term3 also adds `PL_WRT_CHARESCAPES_UNICODE` from the
# `character_escapes_unicode` flag (true by default), so print/1 writes `'\u0001'` where writeq/1
# writes `'\x1\'`
const _TW_WRITEQ = LK.PL_WRT_QUOTED | LK.PL_WRT_NUMBERVARS
const _TW_PRINT =
    LK.PL_WRT_QUOTED | LK.PL_WRT_NUMBERVARS | LK.PL_WRT_PORTRAY |
    LK.PL_WRT_CHARESCAPES_UNICODE
const _TW_WRITE = LK.PL_WRT_NUMBERVARS

# write_term/2's flags through PL_write_term, each beside the swipl options that give it (pl-write.c
# pl_write_term3): `character_escapes_unicode` is on unless switched off, as the flag's default
# adds it; `ignore_ops(true)` sets BRACETERMS too, `portable(true)` IGNOREOPS and INFIX_COMMA,
# `back_quotes(string)` BACKQUOTED_STRING, `character_escapes(false)` NO escapes
const _TW_CU = LK.PL_WRT_QUOTED | LK.PL_WRT_CHARESCAPES_UNICODE
const _TW_FLAGSETS = [
    (
        _TW_CU | LK.PL_WRT_IGNOREOPS | LK.PL_WRT_BRACETERMS,
        "[quoted(true),ignore_ops(true)]"
    ),
    (_TW_CU | LK.PL_WRT_DOTLISTS, "[quoted(true),dotlists(true)]"),
    (_TW_CU | LK.PL_WRT_NO_LISTS, "[quoted(true),no_lists(true)]"),
    (_TW_CU | LK.PL_WRT_BRACETERMS, "[quoted(true),brace_terms(false)]"),
    (_TW_CU | LK.PL_WRT_PORTABLE, "[quoted(true),portable(true)]"),
    (_TW_CU | LK.PL_WRT_QUOTE_NON_ASCII, "[quoted(true),quote_non_ascii(true)]"),
    (_TW_CU | LK.PL_WRT_PATTERN_SYNTAX_SOLO, "[quoted(true),pattern_syntax_solo(true)]"),
    (_TW_CU | LK.PL_WRT_BACKQUOTED_STRING, "[quoted(true),back_quotes(string)]"),
    (_TW_CU | LK.PL_WRT_NO_CHARESCAPES, "[quoted(true),character_escapes(false)]"),
    (LK.PL_WRT_QUOTED, "[quoted(true),character_escapes_unicode(false)]"),
    (LK.PL_WRT_CHARESCAPES_UNICODE | LK.PL_WRT_IGNOREOPS | LK.PL_WRT_BRACETERMS,
        "[ignore_ops(true)]"),
    (LK.PL_WRT_CHARESCAPES_UNICODE | LK.PL_WRT_DOTLISTS | LK.PL_WRT_NUMBERVARS,
        "[dotlists(true),numbervars(true)]")
]
_tw_flag_outputs(t::_TW; gd=_TW_GD, ld=_TW_LD) =
    [_tw_write(t, f; gd=gd, ld=ld) for (f, _) in _TW_FLAGSETS]

"The kernel's five texts of `t`: term_to_atom/2, term_string/2, writeq/1, print/1, write/1."
function _tw_outputs(t::_TW; gd=_TW_GD, ld=_TW_LD)::Vector{String}
    out = String[]
    for name in ("term_to_atom", "term_string")
        rc, ans = _tw_call(name, _TW[t, _tw_var()]; gd=gd, ld=ld)
        push!(
            out,
            if rc === :true
                a = ans[2]
                kind(a) === SYM ? sym_text(a) : String(lk_value(a))
            elseif rc === :notported
                "NOTPORTED"
            elseif rc === :exception
                "err"
            else
                "fails"
            end
        )
    end
    for flags in (_TW_WRITEQ, _TW_PRINT, _TW_WRITE)
        push!(out, _tw_write(t, flags; gd=gd, ld=ld))
    end
    return out
end

"Name the variables of a written text `_V0`, `_V1`… by first occurrence (their numbers differ)."
function _tw_norm(s::String)::String
    seen = Dict{String, Int}()
    return replace(
        s,
        r"(?<![A-Za-z0-9_])_G?[0-9]+(?![A-Za-z0-9_])" =>
            m -> "_V" * string(get!(seen, m, length(seen)))
    )
end

# (No `:- op(0, fx, $).` in the driver since LB4 b2: that line hid swipl's own `op(1, fx, $)`, so swipl wrote `$` as the kernel did
# before the boot. The booted kernel has the operator (boot/topvars.pl:49), so both sides now write `- ($)` and `$(a)`.)
const _TW_DRIVER = raw"""
dec(a(Cs), A, _) :- !, atom_codes(A, Cs).
dec(nil, [], _) :- !.
dec(i(N), N, _) :- !.
dec(q(N, D), Q, _) :- !, Q is N rdiv D.
dec(s(Cs), S, _) :- !, string_codes(S, Cs).
dec(v(K), V, Vs) :- !, nth0(K, Vs, V).
dec(cn(As), T, Vs) :- !, decl(As, Xs, Vs), compound_name_arguments(T, [], Xs).
dec(c(Cs, As), T, Vs) :- atom_codes(N, Cs), decl(As, Xs, Vs), compound_name_arguments(T, N, Xs).
decl([], [], _).
decl([A|As], [X|Xs], Vs) :- dec(A, X, Vs), decl(As, Xs, Vs).
out(G) :- catch(( with_output_to(codes(Cs), G) -> format("~w", [Cs]) ; write(fails) ), _, write(err)).
wt(T) :- out((term_to_atom(T, A), write(A))), write(' '), out((term_string(T, S), write(S))),
    write(' '), out(writeq(T)), write(' '), out(print(T)), write(' '), out(write(T)), nl.
we(Enc) :- length(Vs, 8), dec(Enc, T, Vs), wt(T).
wo(T, Os) :- forall(nth1(I, Os, O), (( I > 1 -> write(' ') ; true ), out(write_term(T, O)))), nl.
wfe(Enc, Os) :- length(Vs, 8), dec(Enc, T, Vs), wo(T, Os).
rf(Cs, Os) :- atom_codes(A, Cs), term_to_atom(T, A), wo(T, Os).
rt(Cs) :- atom_codes(A, Cs),
    ( catch(term_to_atom(T, A), _, fail) -> wt(T)
    ; write('unreadable unreadable unreadable unreadable unreadable'), nl ).
"""

"swipl's five texts for each goal (`rt([codes])` or `we(Enc)`), from one swipl process."
function _tw_swipl(goals::Vector{String}; prelude::String="")::Vector{Vector{String}}
    prog = IOBuffer()
    print(prog, _TW_DRIVER, prelude, "run :- ")
    for g in goals
        print(prog, g, ", ")
    end
    println(prog, "true.\n:- initialization((run, halt)).")
    out = mktempdir() do d
        f = joinpath(d, "w.pl")
        write(f, String(take!(prog)))
        read(pipeline(`swipl -q $f`; stderr=devnull), String)
    end
    lines = split(chomp(out), '\n')
    return [
        [
            if startswith(w, "[")
                String(Char.(parse.(Int, split(w[2:(end - 1)], ',';
                    keepempty=false))))
            else
                String(w)
            end for w in split(l, ' ')
        ] for l in lines
    ]
end

_tw_codes(s::String)::String = "[" * join(Int.(collect(s)), ",") * "]"

"Compare the kernel's and swipl's texts, printing the first divergences."
function _tw_compare(
    labels, ours, theirs; what="",
    modes=("term_to_atom", "term_string", "writeq", "print", "write")
)
    @test length(ours) == length(theirs)
    bad = Tuple{String, String, String, String}[]
    @test all(
        k -> length(ours[k]) == length(theirs[k]) == length(modes),
        1:min(length(ours), length(theirs))
    )
    for k in 1:min(length(ours), length(theirs)), m in 1:length(modes)
        o, s = _tw_norm(ours[k][m]), _tw_norm(theirs[k][m])
        o == s && continue
        lk_range_edge_skip(@__FILE__, labels[k]; edge=_tc_edge_var(labels[k])) && continue
        push!(bad, (labels[k], modes[m], o, s))
    end
    for (l, m, o, s) in bad[1:min(end, 12)]
        println(stderr, "  DIVERGES", what, " ", m, ": ", l, "\n    kernel ", repr(o),
            "\n    swipl  ", repr(s))
    end
    @test isempty(bad)
    return length(bad)
end

# (the hand corpus: text_corpora_testlib.jl)

# (the random terms: text_corpora_testlib.jl `_tc_gen`)
_tw_gen(rng, d::Int, vars::Vector{_TW})::Tuple{String, _TW} = _tc_gen(_TW, rng, d, vars)

# The rows the range-edge guard skips, pinned: `'\$VAR'(N)` is a variable's name for a tagged N only (pl-write.c writeNumberVar), and
# this branch's range is af9e2e7e's +-2^55. swipl 10.1.20 (+-2^56) prints V2771445924535689 for 2^56-1 and S_72057594037927936 for -2^56.
@testset "'\$VAR'(N) at the edge of the tagged range" begin
    for (n, want) in (
        (36028797018963967, "X1385722962267844"), (36028797018963968, nothing),
        (72057594037927935, nothing),
        (-36028797018963968, "S_36028797018963968"), (-36028797018963969, nothing),
        (-72057594037927936, nothing)
    )
        text = "'\$VAR'($n)"
        rc, ans = _tw_call("term_to_atom", _TW[_tw_var(), _tws(text)])
        @test rc === :true
        @test _tw_outputs(ans[1])[4] == something(want, text)      # print/1
    end
end

if _TW_SWIPL !== nothing
    @testset "the hand corpus: read, then written five ways, as swipl" begin
        ours = [
            begin
                rc, ans = _tw_call("term_to_atom", _TW[_tw_var(), _tws(t)])
                @assert rc === :true "the kernel cannot read $(repr(t))"
                _tw_outputs(ans[1])
            end for t in _TW_CORPUS
        ]
        theirs = _tw_swipl(["rt(" * _tw_codes(t) * ")" for t in _TW_CORPUS])
        _tw_compare(_TW_CORPUS, ours, theirs; what=" (corpus)")
    end

    # op/3 in `user` on both sides, each set in a database of its own (R1d's sets): postfix
    # operators (writePostfixOp), an operator both prefix and infix, and the block operators —
    # `[]` and `{}` as postfix (`a[b]`), as prefix (`[x] a`) and `[]` as infix (`a [x] b`):
    # isBlockOp and the WF_*_BLOCK levels
    _tw_opsets = [
        [(200, "xfx", "++"), (200, "xf", "++"), (300, "fy", "pre"), (300, "xfy", "pre"),
            (650, "xfx", "@@"), (650, "fx", "@@"), (100, "yf", "[]"), (100, "yf", "{}"),
            (150, "xf", "pp"), (150, "yf", "qq")],
        [(200, "fy", "[]"), (200, "fy", "{}")],
        [(700, "xfx", "[]")]
    ]
    _tw_optexts = [
        ["a ++", "a ++ b", "a ++ ++", "(a ++) ++ b", "a ++ ++ b", "- ++", "a ++ - b",
            "f(a ++)",
            "[a ++, b]", "pre a", "a pre b", "pre pre a", "pre", "f(pre)", "pre - a",
            "a pre pre b", "@@ a", "a @@ b", "@@ @@ a", "a @@ @@ b", "@@", "f(@@, a)",
            "a[b]",
            "a[b][c]", "f(x)[1,2]", "a {b}", "a {b}[c]", "[a][b]", "- a[b]", "a[b] ++",
            "X[Y]",
            "pre a[b]", "a ++ [b]", "f([])", "a = []", "a pp", "(a pp) pp", "a qq qq",
            "- a pp", "f(a pp)", "a pp + b", "(a + b) pp", "(a + b) qq", "a pp ++", "1 pp",
            "- 1 pp", "(- 1) pp", "(a:-b) qq", "\\+ a qq", "a = b qq", "[] qq", "{} qq",
            "'$VAR'(1) pp", "\"s\" qq", "a {b} qq", "a[b] qq", "a {X}", "a {}", "pp",
            "f(pp, qq)",
            "- pp", "pp pp", "qq qq qq"],
        ["[x] _", "[x] a", "[x] [y] _", "[x] [y] a", "- [x] _", "f([x] _)", "[x] _ = _",
            "[x] (a)", "{x} _", "{x} a", "[x] {y} _", "[] a", "[a,b] c", "[x] - _", "[x] X",
            "[X] X", "[x] f(_, _)", "{X} _", "[x] 1", "[x] - 1", "[x] (a, b)", "[x] [y]"],
        ["a [x] b", "a [x] (b [y] c)", "(a [x] b) [y] c", "f(a [x] b)", "- a [x] b",
            "a [x, y] b", "a [x|y] b", "a [] b"]
    ]
    for (k, (ops, texts)) in enumerate(zip(_tw_opsets, _tw_optexts))
        @testset "user operators, set $k: read, then written five ways, as swipl" begin
            gd = LK.PL_global_data{_TW}()
            ld = LK.PL_local_data{_TW}(gd)
            for (p, t, n) in ops
                name = n == "[]" ? mk_nil(_TW) : _tws(n)
                @test _tw_call(
                    "op", _TW[lk_gnd(_TW, Int64(p)), _tws(t), name]; gd=gd, ld=ld
                )[1] ===
                    :true
            end
            ours = Vector{String}[]
            for t in texts                          # R1d's texts: some are syntax errors
                rc, ans = _tw_call("term_to_atom", _TW[_tw_var(), _tws(t)]; gd=gd, ld=ld)
                push!(
                    ours,
                    if rc === :true
                        _tw_outputs(ans[1]; gd=gd, ld=ld)
                    else
                        fill("unreadable", 5)
                    end
                )
            end
            @test count(o -> o[1] == "unreadable", ours) < length(ours) ÷ 4
            prelude = ":- " * join(("op($p, $t, $n)" for (p, t, n) in ops), ", ") * ".\n"
            theirs = _tw_swipl(["rt(" * _tw_codes(t) * ")" for t in texts]; prelude=prelude)
            _tw_compare(texts, ours, theirs; what=" (user operators, set $k)")
        end
    end

    @testset "random terms: written five ways, as swipl" begin
        rng = MersenneTwister(20261007)
        encs = String[]
        ours = Vector{String}[]
        for _ in 1:3000
            vars = _TW[_tw_var() for _ in 1:4]
            enc, t = _tw_gen(rng, 4, vars)
            push!(encs, enc)
            push!(ours, _tw_outputs(t))
        end
        theirs = _tw_swipl(["we(" * e * ")" for e in encs])
        @test _tw_compare(encs, ours, theirs; what=" (random)") == 0
        # the generator reaches what it is for: no refusal, every mode written
        @test !any(o -> any(==("NOTPORTED"), o), ours)
        @test count(o -> occursin("_V", _tw_norm(o[1])), ours) > 100      # variables
        @test count(o -> o[3] != o[1], ours) > 100      # numbervars changes the text
        @test count(o -> o[5] != o[3], ours) > 1000     # quoting changes the text
    end

    @testset "write_term/2's flags through PL_write_term, as swipl" begin
        os = "[" * join(last.(_TW_FLAGSETS), ",") * "]"
        modes = Tuple(last.(_TW_FLAGSETS))
        # the hand corpus
        ours = [
            begin
                rc, ans = _tw_call("term_to_atom", _TW[_tw_var(), _tws(t)])
                _tw_flag_outputs(ans[1])
            end for t in _TW_CORPUS
        ]
        theirs = _tw_swipl(["rf(" * _tw_codes(t) * ", " * os * ")" for t in _TW_CORPUS])
        _tw_compare(_TW_CORPUS, ours, theirs; what=" (corpus, flags)", modes=modes)
        # random terms
        rng = MersenneTwister(20261008)
        encs = String[]
        ours = Vector{String}[]
        for _ in 1:1000
            vars = _TW[_tw_var() for _ in 1:4]
            enc, t = _tw_gen(rng, 4, vars)
            push!(encs, enc)
            push!(ours, _tw_flag_outputs(t))
        end
        theirs = _tw_swipl(["wfe(" * e * ", " * os * ")" for e in encs])
        @test _tw_compare(encs, ours, theirs; what=" (random, flags)", modes=modes) == 0
        # each flag set changes some text from plain quoted writing (the flag is exercised)
        base = [
            _tw_write(t, _TW_CU) for t in (
                begin
                    rc, ans = _tw_call("term_to_atom", _TW[_tw_var(), _tws(x)])
                    ans[1]
                end for x in _TW_CORPUS
            )
        ]
        for (m, (f, o)) in enumerate(_TW_FLAGSETS)
            corpus_m = [
                _tw_write(t, f) for t in (
                    begin
                        rc, ans = _tw_call("term_to_atom", _TW[_tw_var(), _tws(x)])
                        ans[1]
                    end for x in _TW_CORPUS
                )
            ]
            @test count(k -> _tw_norm(corpus_m[k]) != _tw_norm(base[k]), eachindex(base)) >
                0
        end
    end
elseif _TW_SWIPL_REQUIRED
    error(
        "LOGICKERNEL_REQUIRE_SWIPL=1 but `swipl` is not on PATH — the writer differential would be skipped"
    )
else
    @info "WRITER DIFFERENTIAL NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI's analysis job."
    @testset "writer differential skipped only where it is not required" begin
        @test !_TW_SWIPL_REQUIRED
    end
end

@testset "a variable is written _<number>: one name per variable" begin
    x, y = _tw_var(), _tw_var()
    rc, ans = _tw_call("term_to_atom", _TW[_twf("f", x, y, x), _tw_var()])
    @test rc === :true
    m = match(r"^f\((_[0-9]+),(_[0-9]+),(_[0-9]+)\)$", sym_text(ans[2]))
    @test m !== nothing
    @test m[1] == m[3] && m[1] != m[2]
    # and it reads back as a variable: f(A,B,A)
    rc2, ans2 = _tw_call("term_to_atom", _TW[_tw_var(), ans[2]])
    @test rc2 === :true
    t = ans2[1]
    @test kind(child(t, 2)) === VAR && lk_eq(child(t, 2), child(t, 4)) &&
        !lk_eq(child(t, 2), child(t, 3))
end

@testset "upstream's units for its writer fixes (test_write.pl, 765ef01 and b0eadba)" begin
    # `quote_non_ascii` (Issue #1542): write_term(f(aé,éa,é,ab), [quoted(true),
    # quote_non_ascii(true)]) is "f('aé','éa','é',ab)" — a Latin-1 atom is quoted like a wide one
    qna = LK.PL_WRT_QUOTED | LK.PL_WRT_QUOTE_NON_ASCII
    @test _tw_write(_twf("f", _tws("aé"), _tws("éa"), _tws("é"), _tws("ab")), qna) ==
        "f('aé','éa','é',ab)"
    @test _tw_write(_tws("aŝ"), qna) == "'aŝ'"
    # `op_4` (Issue #1542): term_to_atom(dynamic(é), X) gives 'dynamic é' — a Latin-1 first
    # letter is separated from the operator's letters, and the text reads back as the term
    t = _twf("dynamic", _tws("é"))
    @test _tw_write(t, _TW_WRITEQ) == "dynamic é"
    rc, ans = _tw_call("term_to_atom", _TW[_tw_var(), _tws("dynamic é")])
    @test rc === :true && lk_eq(ans[1], t)
    @test _tw_write(_twf("dynamic", _tws("ŝ")), _TW_WRITEQ) == "dynamic ŝ"
    # `bracket_1`, `bracket_2` (Issue #1543): ASCII [] and () are not bracket terms;
    # `bracket_3`: a pair above ASCII is
    @test _tw_write(_twf("[]", _tws("a")), _TW_WRITEQ) == "'[]'(a)"
    @test _tw_write(_twf("()", _tws("a")), _TW_WRITEQ) == "'()'(a)"
    @test _tw_write(_twf("⟨⟩", _tws("a")), _TW_WRITEQ) == "⟨a⟩"
    # 765ef01 also casts in atomType's SYMBOL branch. No Latin-1 code point is a symbol character
    # (nor is its signed-char value), so those casts change no output: pinned, so that a change
    # of the character table shows here. `¬` alone is written bare, two of them quoted, as swipl.
    @test !any(c -> LK.wr_is_symbol(Int(c), 0), 0x80:0xff)
    @test !any(c -> LK.wr_is_symbol(c, 0), -128:-1)
    @test _tw_write(_tws("¬"), _TW_WRITEQ) == "¬"
    @test _tw_write(_tws("¬¬"), _TW_WRITEQ) == "'¬¬'"
    @test _tw_write(_tws("×÷"), _TW_WRITEQ) == "'×÷'"
end

@testset "once refused: a float, and an atom holding the character 0" begin
    # a float, written since R1e's floats (format_float; its gate: test_float_write_swipl.jl)
    rc, ans = _tw_call("term_to_atom", _TW[_twf("f", lk_gnd(_TW, 1.5)), _tw_var()])
    @test rc === :true && sym_text(ans[2]) == "f(1.5)"
    @test _tw_write(lk_gnd(_TW, -0.0), _TW_WRITE) == "-0.0"
    @test _tw_write(_twf("-", lk_gnd(_TW, 1.0)), _TW_WRITEQ) == "- 1.0"
    # the character 0 (a string written quoted keeps it raw, as upstream): term_to_atom/2 makes
    # an atom that holds it (NUL-ATOM-1); swipl's codes for both texts are [34,97,0,98,34]
    s0 = lk_gnd(_TW, "a\0b")
    rc, ans = _tw_call("term_to_atom", _TW[s0, _tw_var()])
    @test rc === :true && sym_text(ans[2]) == "\"a\0b\""
    rc, ans = _tw_call("term_string", _TW[s0, _tw_var()])
    @test rc === :true && lk_value(ans[2]) == "\"a\0b\""
end

"Run `name` (term_to_atom/2, term_string/2) on the two term references from `a` as laid on the cells: the text it gives, or `fails`."
function _tw_call_text(name::String, a::Int; gd=_TW_GD, ld=_TW_LD)::String
    proc = LK.isCurrentProcedure(sym_key(_tws(name)), 2, LK.MODULE_system(gd))
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    out = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        t = lk_answer(ld, a + 1)                    # the text only: the term is cyclic
        kind(t) === SYM ? sym_text(t) : String(lk_value(t))
    else
        "fails"
    end
    LK.PL_close_query(ld, qid)
    return out
end

@testset "a cyclic term is written @(Template, Substitutions), as swipl (group F, D-0123)" begin
    # Until group F refused (decision 4a): each text below was "NOTPORTED" (the write) or
    # `:notported` (term_to_atom/2, term_string/2). X = f(X) with the occurs check off (the flag's
    # default) — bound on the cells, through term references laid with one PutVarMap (L1f f3)
    ld = LK.PL_local_data{_TW}(_TW_GD)
    fid = LK.PL_open_foreign_frame(ld)
    x, y, z = _tw_var(), _tw_var(), _tw_var()
    # X, f(X), g(X), A, X, S; then Y, [a|Z], Z, [b|Y], h(a, k(Y)) — all made before the first query
    r = LK.PL_new_term_refs(ld, 11)
    q = r + 6
    pvm = LK.PutVarMap()
    for (i, t) in (
        (0, x), (1, _twf("f", x)), (2, _twf("g", x)), (4, x),
        (6, y), (7, _twf("[|]", _tws("a"), z)), (8, z), (9, _twf("[|]", _tws("b"), y)),
        (10, _twf("h", _tws("a"), _twf("k", y)))
    )
        LK.putSlotValue!(ld, r + i + 1, t, pvm)
    end
    @test LK.PL_unify(ld, r, r + 1)                   # X = f(X)
    ours1 = [
        _tw_write_ref(r, _TW_WRITEQ; ld=ld),
        _tw_call_text("term_to_atom", r + 2; ld=ld),  # term_to_atom(g(X), A)
        _tw_call_text("term_string", r + 4; ld=ld)    # term_string(X, S)
    ]
    # the write changes nothing: X is still cyclic, and written the same way again
    @test !LK.is_acyclic_cells(ld, -(r + 1))
    @test _tw_write_ref(r, _TW_WRITEQ; ld=ld) == ours1[1]
    # …deep inside a term, and a cycle through two terms: Y = [a|Z], Z = [b|Y]
    @test LK.PL_unify(ld, q, q + 1) && LK.PL_unify(ld, q + 2, q + 3)
    ours2 = [_tw_write_ref(q + 4, _TW_PRINT; ld=ld)]
    LK.PL_close_foreign_frame(ld, fid)

    # a cyclic exception ball (V5d keeps its cycle): written the same way
    gd2 = LK.PL_global_data{_TW}()
    ld2 = LK.PL_local_data{_TW}(gd2)
    b = _tw_var()
    th = LK.isCurrentProcedure(sym_key(_tws("throw")), 1, LK.MODULE_system(gd2))
    fid = LK.PL_open_foreign_frame(ld2)
    a = LK.PL_new_term_refs(ld2, 2)                   # B, error(e(B), _): B = error(e(B), _) on the cells
    pvm2 = LK.PutVarMap()
    LK.putSlotValue!(ld2, a + 1, b, pvm2)
    LK.putSlotValue!(ld2, a + 2, _twf("error", _twf("e", b), _tw_var()), pvm2)
    @test LK.PL_unify(ld2, a, a + 1)
    qid = LK.PL_open_query(
        gd2, ld2, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, th, a
    )
    @test LK.PL_next_solution(gd2, ld2, qid) == LK.PL_S_EXCEPTION
    ex = LK.PL_exception(ld2, qid)
    # the ball read on the cells (L1f f3: until then a term export of the ball, cycle frames kept)
    @test ex != 0 && !LK.is_acyclic_cells(ld2, -(ex + 1))
    ours3 = [_tw_write_ref(ex, _TW_WRITEQ; gd=gd2, ld=ld2)]
    LK.PL_close_query(ld2, qid)
    LK.PL_close_foreign_frame(ld2, fid)

    ours = [[_tw_norm(t) for t in o] for o in (ours1, ours2, ours3)]
    @test ours[1][1] == "@(S_1,[S_1=f(S_1)])"            # not vacuous: the factorised text
    if _TW_SWIPL !== nothing
        theirs = _tw_swipl(
            ["c1", "c2", "c3"];
            prelude="c1 :- X = f(X), out(writeq(X)), write(' '), " *
                    "out((term_to_atom(g(X), A), write(A))), write(' '), " *
                    "out((term_string(X, S), write(S))), nl.\n" *
                    "c2 :- Y = [a|Z], Z = [b|Y], out(print(h(a, k(Y)))), nl.\n" *
                    "c3 :- B = error(e(B), _), catch(throw(B), E, true), out(writeq(E)), nl.\n"
        )
        theirs = [[_tw_norm(t) for t in l] for l in theirs]
        @test ours == theirs
        ours == theirs ||
            println(stderr, "  cyclic: kernel $(repr(ours)) swipl $(repr(theirs))")
    elseif _TW_SWIPL_REQUIRED
        @test false
    end
end

@testset "user:portray/1 defined: print/1's flags call it, as swipl (group F, D-0123: callPortray)" begin
    # `portray(_).` — it succeeds and writes nothing: print/1's flags write nothing for a compound,
    # still a variable's name (portray/1 is never asked about one), and writeq/1's are not affected.
    # Until group F refused (decision 3a): `_tw_write(f(a), _TW_PRINT) == "NOTPORTED"`.
    gd3 = LK.PL_global_data{_TW}()
    ld3 = LK.PL_local_data{_TW}(gd3)
    before = _tw_write(_twf("f", _tws("a")), _TW_PRINT; gd=gd3, ld=ld3)
    @test _tw_call("assertz", _TW[_twf("portray", _tw_var())]; gd=gd3, ld=ld3)[1] === :true
    ours = [
        before,
        _tw_write(_twf("f", _tws("a")), _TW_PRINT; gd=gd3, ld=ld3),
        _tw_norm(_tw_write(_tw_var(), _TW_PRINT; gd=gd3, ld=ld3)),
        _tw_write(_twf("f", _tws("a")), _TW_WRITEQ; gd=gd3, ld=ld3)
    ]
    @test ld3.IO_portray_nesting == 0
    if _TW_SWIPL !== nothing
        theirs = _tw_swipl(
            ["pp"];
            prelude="pp :- out(print(f(a))), write(' '), " *
                    "assertz(portray(_)), out(print(f(a))), write(' '), " *
                    "out(print(_)), write(' '), out(writeq(f(a))), nl.\n"
        )[1]
        theirs[3] = _tw_norm(theirs[3])
        @test ours == theirs
        ours == theirs ||
            println(stderr, "  portray: kernel $(repr(ours)) swipl $(repr(theirs))")
    elseif _TW_SWIPL_REQUIRED
        @test false
    end
    @test ours[2] == "" && ours[1] == "f(a)"                 # not vacuous: portray/1 was called
end

@testset "a compound with no symbol head is written '\$expr'(…) (the kernel's \$expr/n)" begin
    v = _tw_var()
    t = mk_expr(_TW, _TW[v, _tws("a"), lk_gnd(_TW, Int64(1))])
    m = match(r"^'\$expr'\((_[0-9]+),a,1\)$", _tw_write(t, _TW_WRITEQ))
    @test m !== nothing
    @test _tw_write(mk_expr(_TW, _TW[_twf("f", _tws("x"))]), _TW_WRITEQ) == "'\$expr'(f(x))"
end

@testset "depth: no recursion, as upstream's explicit stack" begin
    n = 100_000
    t = _tws("a")
    for _ in 1:n
        t = _twf("f", t)
    end
    @test _tw_write(t, _TW_WRITEQ) == "f("^n * "a" * ")"^n
    l = mk_nil(_TW)
    for i in 1:n
        l = _twf("[|]", _tw_int(i % 10), l)
    end
    @test _tw_write(l, _TW_WRITEQ) == "[" * join((i % 10 for i in n:-1:1), ",") * "]"
    p = _tws("a")
    for _ in 1:n
        p = _twf("-", p)
    end
    @test _tw_write(p, _TW_WRITEQ) == "- "^(n - 1) * "-a"
    o = _tws("a")
    for _ in 1:n
        o = _twf("+", o, _tws("b"))
    end
    @test _tw_write(o, _TW_WRITEQ) == "a" * "+b"^n
end
