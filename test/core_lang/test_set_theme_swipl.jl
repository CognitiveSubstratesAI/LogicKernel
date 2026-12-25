# ORIGINAL: CHEAPROWS3 — the `theme` flag setter `setTheme` (pl-prologflag.c:957-983 at swipl-devel 18168e62, the pin) with
# `lock_shared_value`/`unlock_shared_value` (:135-149), reached through set_flag_value (:1414) for `set_prolog_flag/2`,
# `create_prolog_flag/3` and a module-qualified key. The pinned answers are swipl 10.1.20's own.
# test/core_lang/test_set_theme_swipl.jl — set_prolog_flag(theme, A): an unchanged atom returns at once (the hook is NOT called); a changed
# atom calls `$toplevel:theme_changed/1` (boot/toplevel.pl:647 `forall(prolog:theme_hook(Theme), true)`) before the flag is stored; a hook
# that raises leaves the flag as it was and the exception goes to the caller; the type and instantiation errors of the atom check; the same
# through `user:theme` and `create_prolog_flag/3`.
#   * A PROGRAM consulted by the kernel's loader defines a recording `prolog:theme_hook/1` (a clause next to boot/toplevel.pl:650's own, which
#     looks for library(theme/Name) and finds none for the names used) and cases `t_<id>(R)` run IN ORDER in one database, each wrapped in
#     `catch(Goal, error(E, _), R = raised(E))`; every case ends with the flag back at `default` and the recording emptied.
#   * Every answer line is swipl's, PINNED (swipl 10.1.20, the same program through `swipl -q`); with `swipl` on PATH the live answers are compared
#     with the pins too.
#   * The rows run on the BOOTED database (`PL_global_data{T}()`, `bootsession` off): the vendored boot/toplevel.pl is in the boot image, so
#     `$toplevel:theme_changed/1` is defined (the open question of the CHEAPROWS state note: it is).
#   * LK-ONLY: in the boot session the hook is skipped and the value stored (upstream's `!GD->bootsession`, :965).
# UNVERIFIED on the kernel (edit-only step): the gate decides. Mutation-tested by tools/mutants/CHEAPROWS.py (CR5-*).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the flag write side (src/os/pl-prologflag.jl), built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TH = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_ths(x) = lk_sym(_TH, Symbol(x))

_th_codes(s::AbstractString) = "[" * join(Int.(collect(s)), ",") * "]"
"A term as the driver's `enc/1` writes it: `V<i>` by first occurrence, atoms and functors by their codes."
function _th_enc(t::_TH, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _th_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _th_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _th_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_th_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

# the expected answers as Julia values, encoded as the driver's `enc/1` writes them: Symbol = atom, AbstractString = string, Int,
# Vector = list, Pair = `-`/2, Tuple = compound (name first)
_th_e(x::Symbol) = "a" * _th_codes(String(x))
_th_e(x::Int) = "i$x"
_th_e(x::AbstractString) = "s" * _th_codes(x)
_th_e(x::Vector) =
    isempty(x) ? "nil" : "c[91,124,93]/2(" * _th_e(x[1]) * "," * _th_e(x[2:end]) * ")"
_th_e(p::Pair) = "c[45]/2(" * _th_e(p.first) * "," * _th_e(p.second) * ")"
_th_e(t::Tuple) =
    "c" * _th_codes(String(t[1])) * "/$(length(t) - 1)(" * join(map(_th_e, t[2:end]), ",") *
    ")"
_th_raised(e) = ("raised", e)
"The pinned line of the case `id` whose answer is `ans`."
_th_pin(id::String, ans) = "t_$(id) " * _th_e(("t_$(id)", ans))

# the swipl side: the driver of test_autoload_flag_swipl.jl (consult, then every answer of each t_<id>/1, `enc`oded)
const _TH_DRIVER = raw"""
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
    catch(findnsols(50, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
"""
function _th_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _TH_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# the program: a recording hook next to the system's own clause of the multifile prolog:theme_hook/1; `zz_th_mode(throw)` makes it raise for
# the theme `zz_th_boom`; `zz_th_reset` empties the record and the mode and puts the flag back to `default`
const _TH_PROGRAM = raw"""
:- dynamic zz_th_seen/1, zz_th_mode/1.
:- multifile prolog:theme_hook/1.
prolog:theme_hook(T) :-
    assertz(zz_th_seen(T)),
    (   zz_th_mode(throw), T == zz_th_boom
    ->  throw(error(zz_th_err, _))
    ;   true
    ).
zz_th_reset :-
    retractall(zz_th_seen(_)), retractall(zz_th_mode(_)),
    set_prolog_flag(theme, default), retractall(zz_th_seen(_)).
w_seen(R) :- findall(S, zz_th_seen(S), R).
"""

# (id, goal), run IN ORDER
const _TH_CASES = [
    ("th01", raw"current_prolog_flag(theme, R)"),
    (
        "th02",
        raw"zz_th_reset, set_prolog_flag(theme, default), findall(S, zz_th_seen(S), R)"
    ),
    (
        "th03",
        raw"zz_th_reset, set_prolog_flag(theme, zz_th_a), current_prolog_flag(theme, F), findall(S, zz_th_seen(S), L), set_prolog_flag(theme, default), R = F-L"
    ),
    (
        "th04",
        raw"zz_th_reset, set_prolog_flag(theme, zz_th_a), set_prolog_flag(theme, zz_th_a), findall(S, zz_th_seen(S), L), set_prolog_flag(theme, default), R = L"
    ),
    (
        "th05",
        raw"zz_th_reset, set_prolog_flag(theme, zz_th_a), set_prolog_flag(theme, zz_th_b), set_prolog_flag(theme, default), findall(S, zz_th_seen(S), L), current_prolog_flag(theme, F), R = F-L"
    ),
    (
        "th06",
        raw"zz_th_reset, assertz(zz_th_mode(throw)), catch(set_prolog_flag(theme, zz_th_boom), error(E, _), true), current_prolog_flag(theme, F), findall(S, zz_th_seen(S), L), zz_th_reset, R = E-F-L"
    ),
    (
        "th07",
        raw"zz_th_reset, assertz(zz_th_mode(throw)), catch(set_prolog_flag(theme, zz_th_boom), error(_, _), true), set_prolog_flag(theme, zz_th_ok), current_prolog_flag(theme, F), zz_th_reset, R = F"
    ),
    (
        "th08",
        raw"zz_th_reset, assertz(zz_th_mode(throw)), set_prolog_flag(theme, default), current_prolog_flag(theme, F), zz_th_reset, R = F"
    ),
    ("th09", raw"zz_th_reset, set_prolog_flag(theme, 1)"),
    ("th10", raw"zz_th_reset, atom_string(abc, S), set_prolog_flag(theme, S)"),
    ("th11", raw"zz_th_reset, set_prolog_flag(theme, _)"),
    ("th12", raw"zz_th_reset, set_prolog_flag(theme, f(x))"),
    ("th13", raw"zz_th_reset, set_prolog_flag(theme, ''), zz_th_reset, R = ok"),
    (
        "th14",
        raw"zz_th_reset, set_prolog_flag(user:theme, zz_th_m), current_prolog_flag(theme, F), findall(S, zz_th_seen(S), L), zz_th_reset, R = F-L"
    ),
    (
        "th15",
        raw"zz_th_reset, create_prolog_flag(theme, zz_th_c, []), current_prolog_flag(theme, F), findall(S, zz_th_seen(S), L), zz_th_reset, R = F-L"
    ),
    (
        "th16",
        raw"zz_th_reset, set_prolog_flag(theme, zz_th_a), set_prolog_flag(theme, zz_th_b), findall(S, zz_th_seen(S), L), zz_th_reset, R = L"
    )
]

# the answers swipl 10.1.20 gives (the same program, `swipl -q`, 2026-12-09): the driver's first line, then one line per case
const _TH_PINNED = [
    "ok",
    _th_pin("th01", :default),
    _th_pin("th02", Symbol[]),
    _th_pin("th03", :zz_th_a => [:zz_th_a]),
    _th_pin("th04", [:zz_th_a]),
    _th_pin("th05", :default => [:zz_th_a, :zz_th_b, :default]),
    _th_pin("th06", Pair(Pair(:zz_th_err, :default), [:zz_th_boom])),
    _th_pin("th07", :zz_th_ok),
    _th_pin("th08", :default),
    _th_pin("th09", _th_raised(("type_error", :atom, 1))),
    _th_pin("th10", _th_raised(("type_error", :atom, "abc"))),
    _th_pin("th11", _th_raised(:instantiation_error)),
    _th_pin("th12", _th_raised(("type_error", :atom, ("f", :x)))),
    _th_pin("th13", :ok),
    _th_pin("th14", :zz_th_m => [:zz_th_m]),
    _th_pin("th15", :zz_th_c => [:zz_th_c]),
    _th_pin("th16", [:zz_th_a, :zz_th_b])
]

"The program and cases as one file; the case predicates' names."
function _th_file()::Tuple{String, Vector{String}}
    names = ["t_$(id)" for (id, _) in _TH_CASES]
    text =
        _TH_PROGRAM * join([
            "t_$(id)(R) :- catch(($g), error(ThE, _), R = raised(ThE)).\n" for
            (id, g) in _TH_CASES
        ])
    f = joinpath(mktempdir(), "settheme.pl")
    write(f, text)
    return f, names
end

"The kernel's answers to the query `name(R)` in `gd`: the encoded line, at most 50 answers; a Julia exception propagates."
function _th_query(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_ths(name)), 1, LK.MODULE_user(gd))
    if proc === nothing || !LK.isDefinedProcedure(gd, proc)
        return "$name undefined"
    end
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_TH, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    n = 0
    try
        while (n += 1) <= 50
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    _th_enc(mk_expr(_TH, _TH[_ths(name), lk_answers(ld, (a:a)...)...]))
                )
                rc == LK.PL_S_LAST && break
            elseif rc == LK.PL_S_EXCEPTION
                push!(sols, "exception")
                break
            else
                break
            end
        end
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
    return "$name" * join(" " .* sols)
end

"The kernel's lines for `names` after consulting `path` on the booted database."
function _th_kernel(path::String, names::Vector{String})
    gd = LK.PL_global_data{_TH}()
    ld = LK.PL_local_data{_TH}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _th_enc(ball::_TH)]
    for name in names
        push!(out, _th_query(gd, ld, name))
    end
    return out, gd, ld
end

@testset "the theme flag setter as swipl's (th01-th16)" begin
    f, names = _th_file()
    kl, _, _ = _th_kernel(f, names)
    @test length(kl) == length(_TH_PINNED)
    for (k, p) in zip(kl, _TH_PINNED)
        k == p || println(stderr, "  ours  ", k, "\n  swipl ", p)
        @test k == p
    end
    # not vacuous: the pins hold both kinds of answer — a raised error and a value read back — through the one extractor
    raised = "c" * _th_codes("raised")
    @test count(l -> occursin(raised, l), _TH_PINNED) >= 4
    @test count(l -> !occursin(raised, l) && startswith(l, "t_"), _TH_PINNED) >= 10
    # the rows that tell a hook call from none: th02/th04 (the unchanged atom: no call) and th03/th05 (a call per change, in order)
    @test _TH_PINNED[3] == _th_pin("th02", Symbol[])
    @test _TH_PINNED[5] == _th_pin("th04", [:zz_th_a])
end

# LK-ONLY: in the boot session `$toplevel:theme_changed/1` is not called (upstream's `!GD->bootsession`, pl-prologflag.c:965) and the value
# is stored; the same call outside the boot session records the theme
@testset "LK-ONLY: the boot session stores the theme without calling the hook" begin
    f, names = _th_file()
    _, gd, ld = _th_kernel(f, names)
    theme() = String(sym_text(LK.PL_current_prolog_flag(gd, mk_sym(_TH, :theme), :atom)))
    set(v) = LK.query_answers(
        ld,
        mk_expr(_TH, _TH[_ths(:set_prolog_flag), _ths(:theme), _ths(v)]);
        limit=1
    )
    @test theme() == "default"
    gd.bootsession = true
    set(:zz_th_boot)
    gd.bootsession = false
    @test theme() == "zz_th_boot"
    @test _th_query(gd, ld, "w_seen") ==
        "w_seen " * _th_enc(
        mk_expr(_TH, _TH[_ths(:w_seen), mk_nil(_TH)])
    )
    # outside the boot session the change is recorded by the hook and stored
    set(:zz_th_after)
    @test theme() == "zz_th_after"
    @test _th_query(gd, ld, "w_seen") ==
        "w_seen " * _th_enc(
        mk_expr(
            _TH,
            _TH[
                _ths(:w_seen),
                mk_expr(
                    _TH,
                    _TH[mk_sym(_TH, LK.LIST_CONS_NAME), _ths(:zz_th_after), mk_nil(_TH)]
                )
            ]
        )
    )
    # the unchanged value: no second record
    set(:zz_th_after)
    @test theme() == "zz_th_after"
    @test _th_query(gd, ld, "w_seen") ==
        "w_seen " * _th_enc(
        mk_expr(
            _TH,
            _TH[
                _ths(:w_seen),
                mk_expr(
                    _TH,
                    _TH[mk_sym(_TH, LK.LIST_CONS_NAME), _ths(:zz_th_after), mk_nil(_TH)]
                )
            ]
        )
    )
end

@testset "the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    # the pinned table is the driver's whole output (the inert-testset guard: an assertion either way)
    @test length(_TH_PINNED) == length(_TH_CASES) + 1
    if swipl === nothing
        @info "CHEAPROWS3 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        f, names = _th_file()
        @test _th_swipl_lines(f, names) == _TH_PINNED
    end
end
