# ORIGINAL: BLOB-READ-1's gate — `<type>(...)` read as a DEAD blob (pl-read.c read_blob_start/arg/resume/end, pl-atom.c newDeadBlob, deadBlobType and the
# `unavailable` blob type, blob/2 of a dead blob, `write_unavailable`) against swipl 10.1.20.
# test/core_text/test_blob_dead_swipl.jl — the dead-blob forms of swipl's tests/core_text/test_blob.pl (pin 18168e62) as answers of a consulted program:
#   * rows bd01-bd25: the 22 `blob_dead` rows and the `blob_resolve` rows stale_falls_back (bd23), dead_does_not_resolve (bd25) and null_address (bd24),
#     each row's pass condition as an answer (`yes`/`no`, the type, the written text); bd26-bd44: the writer (write, print, write_canonical, writeq),
#     arguments (empty, variables, a comment, unicode text), positions (`subterm_positions`: `From-To` of the blob) and the type profile.
#   * every answer line is swipl's, PINNED (swipl 10.1.20, LC_ALL=C); with `swipl` on PATH the live answers are compared with the pins too.
#   * KNOWN DIFFERENCE rows (`_BD_KNOWN`): `compare/3` and the standard order of dead blobs: swipl orders them by their text, the kernel by creation
#     handle (the term interface has no atom-table link: `compareAtomsBlob`, DIVERGES D-0200); the kernel's exact answer is pinned beside swipl's.
#   * white-box rows: `newDeadBlob`, `deadBlobType` and the `unavailable_blob` type on the atom table.
# UNVERIFIED on the kernel when written (no Julia in the writing step): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the stream readers, built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BD = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_bds(x) = lk_sym(_BD, Symbol(x))

_bd_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
"A term as the driver's `enc/1` writes it: `V<i>` by first occurrence, atoms and functors by their codes."
function _bd_enc(t::_BD, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        is_blob(t) && return "stream"           # the blobs of a permission_error / existence_error
        return is_nil(t) ? "nil" : "a" * _bd_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _bd_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _bd_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_bd_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

# the swipl side: the driver of test_read_stream_swipl.jl (consult, then every answer of each t_<id>/1, `enc`oded)
const _BD_DRIVER = raw"""
enc(T) :- enc(T, [], _).
enc(V, S0, S) :- var(V), !, ( vidx(S0, V, 0, I) -> S = S0 ; length(S0, I), append(S0, [V], S) ), format("V~w", [I]).
enc(T, S, S) :- blob(T, stream), !, write(stream).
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
    catch(findnsols(50, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
"""
function _bd_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _BD_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        withenv("LC_ALL" => "C") do
            read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
        end
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# the program: the helpers of the rows
const _BD_PROGRAM = raw"""
bd_dead(Text, Term) :- read_term_from_atom(Text, Term, [blob(dead)]).
bd_res(Text, Term) :- read_term_from_atom(Text, Term, [blob(resolve)]).
bd_q(B, A) :- format(atom(A), '~q', [B]).
bd_err(G, R) :- catch((G, R = no_error), error(_, _), R = error).
bd_yn(G, R) :- ( call(G) -> R = yes ; R = no ).
bd_w(G, A) :- with_output_to(atom(A), G).
"""

# (id, goal), run IN ORDER; `R` is the answer
const _BD_CASES = [
    (
        "bd01",
        raw"""bd_dead('<stream>(0x1234)', B), bd_q(B, R)"""
    ),
    (
        "bd02",
        raw"""bd_dead('f(<stream>(0x1234))', f(B)), bd_q(B, R)"""
    ),
    (
        "bd03",
        raw"""Text = 'foo(a,<stream>(0x1234),[<clause>(0x9)])', bd_dead(Text, T), bd_q(T, Back), ( Back == Text -> R = same ; R = Back )"""
    ),
    (
        "bd04",
        raw"""bd_dead('<stream>(0x1234)', B), bd_yn(atomic(B), R)"""
    ),
    (
        "bd05",
        raw"""bd_dead('<stream>(0x1234)', B), bd_yn(atom(B), R)"""
    ),
    (
        "bd06",
        raw"""bd_dead('<stream>(0x1234)', B), bd_yn(compound(B), R)"""
    ),
    (
        "bd07",
        raw"""bd_dead('<stream>(0x1234)', B), bd_yn(ground(B), R)"""
    ),
    (
        "bd08",
        raw"""bd_dead('<stream>(0x1234)', B), blob(B, R)"""
    ),
    (
        "bd09",
        raw"""bd_dead('<stream>(0x1234)', B), current_blob(B, R)"""
    ),
    (
        "bd10",
        raw"""bd_dead('<no_such_blob_type>(0x1)', B), blob(B, R)"""
    ),
    (
        "bd11",
        raw"""bd_dead('<stream>(0x1234)', B), bd_err(stream_property(B, alias(_)), R)"""
    ),
    (
        "bd12",
        raw"""bd_dead('<clause>(0x1234)', B), bd_err(clause(_, _, B), R)"""
    ),
    (
        "bd13",
        raw"""bd_dead('<stream>(0x1234)', A), bd_dead('<stream>(0x1234)', B), bd_yn(A \== B, R)"""
    ),
    (
        "bd14",
        raw"""bd_dead('<stream>(0x1234)', A), bd_dead('<stream>(0x1234)', B), compare(O, A, B), bd_yn(O \== (=), R)"""
    ),
    (
        "bd15",
        raw"""bd_dead('<stream>(0x1234)', A), bd_dead('<stream>(0x1234)', B), sort([A,B], S), length(S, R)"""
    ),
    (
        "bd16",
        raw"""Text = '<t>(0x1, \'a b\')', bd_dead(Text, T), bd_q(T, Back), ( Back == Text -> R = same ; R = Back )"""
    ),
    (
        "bd17",
        raw"""bd_dead('<t>("str")', B), blob(B, R)"""
    ),
    (
        "bd18",
        raw"""bd_dead('<t>(f(g(x)))', B), blob(B, R)"""
    ),
    (
        "bd19",
        raw"""bd_dead('<t>(\')\')', B), blob(B, R)"""
    ),
    (
        "bd20",
        raw"""bd_dead('<t>(a b c)', _), R = no_error"""
    ),
    (
        "bd21",
        raw"""bd_dead('<stream>(0x1234)', B), bd_yn(blob_released(B), R)"""
    ),
    (
        "bd22",
        raw"""bd_dead('<stream>(freed)', B), blob(B, R)"""
    ),
    (
        "bd23",
        raw"""bd_res('<stream>(0xdeadbeef)', B), blob(B, Type), \+ is_stream(B), R = Type"""
    ),
    (
        "bd24",
        raw"""bd_res('<zipper>(0x0)', B), blob(B, R)"""
    ),
    (
        "bd25",
        raw"""open_null_stream(S), bd_q(S, Text), bd_dead(Text, S2), ( S \== S2 -> R = distinct ; R = same ), close(S)"""
    ),
    (
        "bd26",
        raw"""bd_dead('<stream>(0x1234)', B), bd_w(write(B), R)"""
    ),
    (
        "bd27",
        raw"""bd_dead('<stream>(0x1234)', B), bd_w(print(B), R)"""
    ),
    (
        "bd28",
        raw"""bd_dead('<stream>(0x1234)', B), bd_w(write_canonical(B), R)"""
    ),
    (
        "bd29",
        raw"""bd_dead('<t>()', B), blob(B, R)"""
    ),
    (
        "bd30",
        raw"""bd_dead('<t>(X, Y, X)', B), bd_q(B, R)"""
    ),
    (
        "bd31",
        raw"""bd_dead('f(<a>(1), <b>(2), c)', f(A, B, C)), blob(A, TA), blob(B, TB), R = [TA, TB, C]"""
    ),
    (
        "bd32",
        raw"""atom_codes(Text, [60,116,62,40,39,99,97,102,233,39,41]), bd_dead(Text, B), bd_q(B, Back), atom_length(Back, R)"""
    ),
    (
        "bd33",
        raw"""bd_dead('<t>(% a comment )\n 1)', B), bd_q(B, R)"""
    ),
    (
        "bd34",
        raw"""bd_dead('<t>(1) ', B), bd_q(B, R)"""
    ),
    (
        "bd35",
        raw"""bd_dead('<t>(1)', B), bd_w(writeq(f(B, x)), R)"""
    ),
    (
        "bd36",
        raw"""bd_dead('<t>(1)', B), term_to_atom(B, R)"""
    ),
    (
        "bd37",
        raw"""open_string('<t>(1, 2).', S), read_term(S, T, [blob(dead), subterm_positions(P)]), blob(T, Ty), R = Ty-P"""
    ),
    (
        "bd38",
        raw"""open_string('g(<t>(1), a).', S), read_term(S, T, [blob(dead), subterm_positions(P)]), T = g(B, _), blob(B, Ty), R = Ty-P"""
    ),
    (
        "bd39",
        raw"""open_string('<t>().', S), read_term(S, _, [blob(dead), subterm_positions(P)]), R = P"""
    ),
    (
        "bd40",
        raw"""bd_dead('<stream>(0x1234)', B), bd_yn(is_stream(B), R)"""
    ),
    (
        "bd41",
        raw"""bd_dead('<stream>(0x1234)', B), bd_yn(atom(B), R0), bd_yn(callable(B), R1), R = R0-R1"""
    ),
    (
        "bd42",
        raw"""bd_dead('<t>(1)', B), bd_yn(B == B, R)"""
    ),
    (
        "bd43",
        raw"""bd_dead('<t>(a :- b)', _), R = no_error"""
    ),
    (
        "bd44",
        raw"""bd_dead('<t>(f(a, b), [1, 2], "s")', B), bd_q(B, R)"""
    )
]

# KNOWN DIFFERENCE rows: (id, goal, the kernel's exact answer); swipl's answer is the row's pin in `_BD_PINNED`.
#   bd90: compare/3 of `<b>(1)` (read first) and `<a>(1)`: swipl by text (`compare_unavailable`: `>`), the kernel by creation handle (`<`).
#   bd91: msort/2 of three dead blobs: swipl by text, the kernel in creation order.
# Path to close: the term interface carrying the atom-table link (D-0200); until then the rows pin both answers.
const _BD_KNOWN = [
    (
        "bd90",
        raw"""bd_dead('<b>(1)', A), bd_dead('<a>(1)', B), compare(R, A, B)""",
        "t_bd90 c[116,95,98,100,57,48]/1(a[60])"
    ),
    (
        "bd91",
        raw"""bd_dead('<a>(1)', A), bd_dead('<b>(1)', B), bd_dead('<a>(1)', C), msort([B, C, A], L), L = [X, Y, Z], bd_q(X, QX), bd_q(Y, QY), bd_q(Z, QZ), R = [QX, QY, QZ]""",
        "t_bd91 c[91,124,93]/2(a[60,97,62,40,49,41],c[91,124,93]/2(a[60,98,62,40,49,41],c[91,124,93]/2(a[60,97,62,40,49,41],nil)))"
    )
]

const _BD_PINNED = [
    "ok",
    "t_bd01 c[116,95,98,100,48,49]/1(a[60,115,116,114,101,97,109,62,40,48,120,49,50,51,52,41])",
    "t_bd02 c[116,95,98,100,48,50]/1(a[60,115,116,114,101,97,109,62,40,48,120,49,50,51,52,41])",
    "t_bd03 c[116,95,98,100,48,51]/1(a[115,97,109,101])",
    "t_bd04 c[116,95,98,100,48,52]/1(a[121,101,115])",
    "t_bd05 c[116,95,98,100,48,53]/1(a[110,111])",
    "t_bd06 c[116,95,98,100,48,54]/1(a[110,111])",
    "t_bd07 c[116,95,98,100,48,55]/1(a[121,101,115])",
    "t_bd08 c[116,95,98,100,48,56]/1(a[115,116,114,101,97,109])",
    "t_bd09 c[116,95,98,100,48,57]/1(a[117,110,97,118,97,105,108,97,98,108,101])",
    "t_bd10 c[116,95,98,100,49,48]/1(a[110,111,95,115,117,99,104,95,98,108,111,98,95,116,121,112,101])",
    "t_bd11 c[116,95,98,100,49,49]/1(a[101,114,114,111,114])",
    "t_bd12 c[116,95,98,100,49,50]/1(a[101,114,114,111,114])",
    "t_bd13 c[116,95,98,100,49,51]/1(a[121,101,115])",
    "t_bd14 c[116,95,98,100,49,52]/1(a[121,101,115])",
    "t_bd15 c[116,95,98,100,49,53]/1(i2)",
    "t_bd16 c[116,95,98,100,49,54]/1(a[115,97,109,101])",
    "t_bd17 c[116,95,98,100,49,55]/1(a[116])",
    "t_bd18 c[116,95,98,100,49,56]/1(a[116])",
    "t_bd19 c[116,95,98,100,49,57]/1(a[116])",
    "t_bd20 c[116,95,98,100,50,48]/1(c[114,97,105,115,101,100]/1(c[115,121,110,116,97,120,95,101,114,114,111,114]/1(a[111,112,101,114,97,116,111,114,95,101,120,112,101,99,116,101,100])))",
    "t_bd21 c[116,95,98,100,50,49]/1(a[110,111])",
    "t_bd22 c[116,95,98,100,50,50]/1(a[115,116,114,101,97,109])",
    "t_bd23 c[116,95,98,100,50,51]/1(a[115,116,114,101,97,109])",
    "t_bd24 c[116,95,98,100,50,52]/1(a[122,105,112,112,101,114])",
    "t_bd25 c[116,95,98,100,50,53]/1(a[100,105,115,116,105,110,99,116])",
    "t_bd26 c[116,95,98,100,50,54]/1(a[60,115,116,114,101,97,109,62,40,48,120,49,50,51,52,41])",
    "t_bd27 c[116,95,98,100,50,55]/1(a[60,115,116,114,101,97,109,62,40,48,120,49,50,51,52,41])",
    "t_bd28 c[116,95,98,100,50,56]/1(a[60,115,116,114,101,97,109,62,40,48,120,49,50,51,52,41])",
    "t_bd29 c[116,95,98,100,50,57]/1(a[116])",
    "t_bd30 c[116,95,98,100,51,48]/1(a[60,116,62,40,88,44,32,89,44,32,88,41])",
    "t_bd31 c[116,95,98,100,51,49]/1(c[91,124,93]/2(a[97],c[91,124,93]/2(a[98],c[91,124,93]/2(a[99],nil))))",
    "t_bd32 c[116,95,98,100,51,50]/1(i11)",
    "t_bd33 c[116,95,98,100,51,51]/1(a[60,116,62,40,32,32,32,32,32,32,32,32,32,32,32,32,32,10,32,49,41])",
    "t_bd34 c[116,95,98,100,51,52]/1(a[60,116,62,40,49,41])",
    "t_bd35 c[116,95,98,100,51,53]/1(a[102,40,60,116,62,40,49,41,44,120,41])",
    "t_bd36 c[116,95,98,100,51,54]/1(a[60,116,62,40,49,41])",
    "t_bd37 c[116,95,98,100,51,55]/1(c[45]/2(a[116],c[45]/2(i0,i9)))",
    "t_bd38 c[116,95,98,100,51,56]/1(c[45]/2(a[116],c[116,101,114,109,95,112,111,115,105,116,105,111,110]/5(i0,i12,i0,i1,c[91,124,93]/2(c[45]/2(i2,i8),c[91,124,93]/2(c[45]/2(i10,i11),nil)))))",
    "t_bd39 c[116,95,98,100,51,57]/1(c[45]/2(i0,i5))",
    "t_bd40 c[116,95,98,100,52,48]/1(a[110,111])",
    "t_bd41 c[116,95,98,100,52,49]/1(c[45]/2(a[110,111],a[110,111]))",
    "t_bd42 c[116,95,98,100,52,50]/1(a[121,101,115])",
    "t_bd43 c[116,95,98,100,52,51]/1(a[110,111,95,101,114,114,111,114])",
    "t_bd44 c[116,95,98,100,52,52]/1(a[60,116,62,40,102,40,97,44,32,98,41,44,32,91,49,44,32,50,93,44,32,34,115,34,41])",
    "t_bd90 c[116,95,98,100,57,48]/1(a[62])",
    "t_bd91 c[116,95,98,100,57,49]/1(c[91,124,93]/2(a[60,97,62,40,49,41],c[91,124,93]/2(a[60,97,62,40,49,41],c[91,124,93]/2(a[60,98,62,40,49,41],nil))))"
]

"The program and cases as one file (in `dir`); the case predicates' names."
function _bd_file(dir::String)::Tuple{String, Vector{String}}
    ids = vcat([id for (id, _) in _BD_CASES], [id for (id, _, _) in _BD_KNOWN])
    goals = vcat([g for (_, g) in _BD_CASES], [g for (_, g, _) in _BD_KNOWN])
    names = ["t_$(id)" for id in ids]
    text =
        _BD_PROGRAM * join([
            "t_$(id)(R) :- catch(($g), error(SsuE, _), R = raised(SsuE)).\n" for
            (id, g) in zip(ids, goals)
        ])
    f = joinpath(dir, "bd.pl")
    write(f, text)
    return f, names
end

"The kernel's lines for `names` after consulting `path`, as the driver writes swipl's. A Julia exception out of a row is its line: `jlerr <type> <what>`."
function _bd_kernel(path::String, names::Vector{String})
    gd = LK.PL_global_data{_BD}()
    ld = LK.PL_local_data{_BD}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _bd_enc(ball::_BD)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_bds(name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        sols = String[]
        rld = LK.PL_local_data{_BD}(gd)        # a fresh engine per row: a Julia exception leaves no frame behind
        try
            fid = LK.PL_open_foreign_frame(rld)
            a = LK.PL_new_term_refs(rld, 1)
            LK.putSlotValue!(rld, a + 1, mk_var(_BD, LK.fresh_var_keys!(1)), LK.PutVarMap())
            qid = LK.PL_open_query(
                gd, rld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
            )
            n = 0
            while (n += 1) <= 50
                rc = LK.PL_next_solution(gd, rld, qid)
                if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                    push!(
                        sols,
                        _bd_enc(
                            mk_expr(_BD, _BD[_bds(name), lk_answers(rld, (a:a)...)...])
                        )
                    )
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

@testset "dead blobs: the rows of test_blob.pl as swipl's (bd01-bd44)" begin
    mktempdir() do dir
        f, names = _bd_file(dir)
        kl = _bd_kernel(f, names)
        ncase = length(_BD_CASES)
        @test length(kl) == length(_BD_PINNED)
        # the rows that are answers of the program: the kernel's line is swipl's pinned line
        for (k, p) in zip(kl[1:(1 + ncase)], _BD_PINNED[1:(1 + ncase)])
            k == p || println(stderr, "  ours  ", k, "\n  swipl ", p)
            @test k == p
        end
        # KNOWN DIFFERENCE rows: the kernel's exact current answer (swipl's is the pin of the same row, compared live below)
        for (j, (id, _, kpin)) in enumerate(_BD_KNOWN)
            k = kl[1 + ncase + j]
            k == kpin || println(stderr, "  ours  ", k, "\n  known ", kpin)
            @test k == kpin
            @test startswith(_BD_PINNED[1 + ncase + j], "t_$id ")
            @test _BD_PINNED[1 + ncase + j] != kpin
        end
    end
    # not vacuous: the pins hold answers of every kind the comparison can fail on
    @test count(l -> occursin("a[121,101,115]", l), _BD_PINNED) >= 6      # yes
    @test count(l -> occursin("a[110,111]", l), _BD_PINNED) >= 5          # no
    @test count(l -> occursin("a[60,115,116,114,101,97,109,62,40,48,120,49,50,51,52,41]", l), _BD_PINNED) >= 5   # <stream>(0x1234) written back
    @test count(l -> occursin("c[114,97,105,115,101,100]", l), _BD_PINNED) >= 1     # raised(...)
    @test count(l -> occursin("c[45]/2(", l), _BD_PINNED) >= 3                      # positions
end

@testset "the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    # the pinned table is the driver's whole output (the inert-testset guard: an assertion either way)
    @test length(_BD_PINNED) == length(_BD_CASES) + length(_BD_KNOWN) + 1
    @test length(_BD_CASES) == 44
    if swipl === nothing
        @info "BLOB-READ-1 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        mktempdir() do dir
            f, names = _bd_file(dir)
            @test _bd_swipl_lines(f, names) == _BD_PINNED
        end
    end
end

@testset "newDeadBlob, deadBlobType and the unavailable type on the atom table" begin
    gd = LK.PL_global_data{_BD}()
    at = gd.atoms
    bytes(s) = Vector{UInt8}(codeunits(s))
    @test LK.unavailable_blob.name == "unavailable"
    @test LK.unavailable_blob.flags & LK.PL_BLOB_TEXT == 0       # `atom/1` fails on it
    @test LK.unavailable_blob.flags & LK.PL_BLOB_UNIQUE == 0     # two equal texts are two blobs
    t = bytes("<stream>(0x1234)")
    a = LK.newDeadBlob(at, "stream", t, length(t), false)
    b = LK.newDeadBlob(at, "stream", t, length(t), false)
    @test a != b                                                  # not unique: a new atom each time
    @test LK.atomValue(at, a).type === LK.unavailable_blob
    @test LK.atomValue(at, a).length == length(t)
    @test LK.atomValue(at, a).name[1:length(t)] == t              # the text is the atom's name bytes (then the type's padding byte)
    @test LK.deadBlobType(at, a) == "stream"
    @test LK.deadBlobType(at, b) == "stream"
    @test LK.newDeadBlob(at, "stream", t, length(t), true) != a   # resolve finds no live blob: a dead one, a new atom
    for (txt, want) in (("<no_such_blob_type>(0x1)", "no_such_blob_type"), ("<t>()", "t"),
                        ("<>(x)", ""), ("<ab", nothing), ("x<a>", nothing), ("<", nothing))
        w = LK.newDeadBlob(at, "", bytes(txt), ncodeunits(txt), false)
        @test LK.deadBlobType(at, w) == want
    end
    # a text atom is no dead blob, whatever it looks like
    @test LK.deadBlobType(at, LK.lookupAtom(at, bytes("<stream>(0x1)"))) === nothing
end
