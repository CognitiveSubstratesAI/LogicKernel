# ORIGINAL: SURGE-S20's gate — the class-A functions of pl-termwalk.c (src/pl-termwalk.jl: initCellAgendaLR0!, initCellAgendaLRS, pushWorkCellAgendaLRS!, nextCellAgenda!) and of pl-flag.c (src/pl-flag.jl: pl_current_flag, registered in src/pl-ext.jl); upstream has no such test.
# test/core_lang/test_termwalk_flag_copy_class_a_swipl.jl — on every term type (it builds its values with term_under_test.jl's
# interface and the shared rules helpers, whose engine `_rdb` is generic over the term type).
#
# EXPECTED VALUES. Where swipl can be asked, the value is its answer:
#   * `current_flag/1` (pl-flag.c `pl_current_flag`) is a Prolog predicate, so its ten cases (cf01-cf10) are a PROGRAM consulted by the
#     kernel's loader, each `t_<id>(R)` wrapped in `catch(Goal, error(E, _), R = raised(E))`, run IN ORDER in one database (the flags
#     are global: the cases share the table, as in test/db/test_flag_swipl.jl, whose driver and encoder are copied here with an `_s20`
#     prefix). The pinned lines are the answers of the pin's swipl 10.1.20 (one run of the driver over the same program, 2026-12-06);
#     with `swipl` on PATH the live answers are compared with the pins too. swipl answers an enumeration in its hash order and the
#     kernel in the order the flags were made, so the answers of a case are compared as a SET.
# Hand-written, because no Prolog goal reaches the function (a data-structure function of the term walker, or a table only the kernel has):
#   * initCellAgendaLR0! (pl-termwalk.c:324-330): the agenda has no pair to walk and an empty stack; the next work comes from the
#     push; `nextTermAgendaLR` on size 0 and an empty stack gives no pair.
#   * nextCellAgenda! (nextTermAgenda): the answers are the ones `_deref_loc` gives for the same cells; none left is `(0x00, 0, 0)`
#     (upstream's NULL: no DU_* kind is 0).
#   * initCellAgendaLRS / pushWorkCellAgendaLRS! (initTermAgendaLRS, pushWorkAgendaLRS): the work holds the two compounds, the next
#     argument 0, the arity of the LEFT compound and the data; the pop function is stored and not called by either; the push keeps the
#     old work on the stack.
#   * the LK-ONLY testsets: the order of the enumeration, the table a call leaves, and the registration entry (pl-ext.c:173).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-termwalk.jl, src/pl-flag.jl, src/pl-ext.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"An engine with the values of `vs` put into term references; `(db, t)` — the value `i` is term reference `t + i - 1` (slot `t + i`)."
function _s20_engine(vs::Vector{_R})
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, length(vs))
    pvm = LK.PutVarMap()
    for (i, v) in enumerate(vs)
        LK.putSlotValue!(ld, t + i, v, pvm)
    end
    return db, t
end

"The functor cell (global position) of the compound that term reference `t + i - 1` holds, and its dereferenced word."
function _s20_functor_pos(ld, t::Int, i::Int)
    k, w, _ = LK._deref_loc(ld, -(t + i))
    @test k == LK.DU_WORD
    @test LK._is_gcompound(w)
    return LK.valPtr(w), w
end

@testset "initCellAgendaLR0!: an agenda with no pair; the work comes from the push" begin
    a = LK.cell_agendaLR(0, 0, 0, 0, NTuple{4, Int}[])
    LK.initCellAgendaLR!(a, 2, 10, 20, 1)
    @test LK.nextCellAgendaLR!(a) == (true, 11, 21)
    # the work in hand is kept on the stack by a push
    @test LK.pushWorkCellAgendaLR!(a, 1, 50, 60, 1)
    @test length(a.stack) == 1
    # LR0: no pair, an empty stack
    LK.initCellAgendaLR0!(a)
    @test isempty(a.stack)
    @test a.size == 0
    @test LK.nextCellAgendaLR!(a) == (false, 0, 0)
    @test LK.nextCellAgendaLR!(a) == (false, 0, 0)
    # a push on an agenda with no pair keeps nothing: it is the first work
    @test LK.pushWorkCellAgendaLR!(a, 2, 30, 40, 1)
    @test isempty(a.stack)
    @test LK.nextCellAgendaLR!(a) == (true, 31, 41)
    @test LK.nextCellAgendaLR!(a) == (true, 32, 42)
    @test LK.nextCellAgendaLR!(a) == (false, 0, 0)
    # LR0 on an agenda in the middle of its work drops the stacked work as well
    LK.initCellAgendaLR!(a, 2, 1, 2, 0)
    @test LK.pushWorkCellAgendaLR!(a, 3, 5, 6, 0)
    @test length(a.stack) == 1
    LK.initCellAgendaLR0!(a)
    @test isempty(a.stack) && a.size == 0
    @test LK.nextCellAgendaLR!(a) == (false, 0, 0)
end

@testset "nextCellAgenda!: the cells of a compound, dereferenced; (0x00, 0, 0) when done" begin
    x = _rv(1)
    db, t = _s20_engine(
        _R[x, _rf("f", x, _rs("a"), _rf("g", _rs("b")))]
    )
    ld = db.ld
    q, _ = _s20_functor_pos(ld, t, 2)
    a = LK.cell_agenda(0, 0, NTuple{2, Int}[])
    LK.initCellAgenda!(a, 3, q + 1)

    # the answers are `_deref_loc`'s for the same cells
    w1 = LK.nextCellAgenda!(ld, a)
    @test w1 == LK._deref_loc(ld, q + 1)
    @test w1[1] == LK.DU_CELL                       # X, still unbound
    w2 = LK.nextCellAgenda!(ld, a)
    @test w2 == LK._deref_loc(ld, q + 2)
    @test w2[1] == LK.DU_WORD
    @test w2[2] == LK._atom_word!(ld, _rs("a"))
    w3 = LK.nextCellAgenda!(ld, a)
    @test w3 == LK._deref_loc(ld, q + 3)
    @test w3[1] == LK.DU_WORD
    @test LK._is_gcompound(w3[2])
    # done: upstream's NULL, as often as it is asked
    @test LK.nextCellAgenda!(ld, a) == (0x00, UInt64(0), 0)
    @test LK.nextCellAgenda!(ld, a) == (0x00, UInt64(0), 0)
    @test all(w -> w[1] != 0x00, (w1, w2, w3))

    # after X is bound the first cell dereferences to the word
    @test LK.PL_unify_atom(ld, t, _rs("c"))
    LK.initCellAgenda!(a, 3, q + 1)
    v1 = LK.nextCellAgenda!(ld, a)
    @test v1 == LK._deref_loc(ld, q + 1)
    @test v1[1] == LK.DU_WORD
    @test v1[2] == LK._atom_word!(ld, _rs("c"))

    # pushWorkCellAgenda!: the cells of g(b) come before the rest of f's
    gq = LK.valPtr(w3[2])
    LK.pushWorkCellAgenda!(a, 1, gq + 1)
    @test length(a.stack) == 1
    b = LK.nextCellAgenda!(ld, a)
    @test b == LK._deref_loc(ld, gq + 1)
    @test b[2] == LK._atom_word!(ld, _rs("b"))
    @test LK.nextCellAgenda!(ld, a) == LK._deref_loc(ld, q + 2)
    @test LK.nextCellAgenda!(ld, a) == LK._deref_loc(ld, q + 3)
    @test LK.nextCellAgenda!(ld, a) == (0x00, UInt64(0), 0)
end

@testset "initCellAgendaLRS and pushWorkCellAgendaLRS!: the work, the arity of the left compound, the pop function" begin
    a_ = _rs("a")
    db, t = _s20_engine(
        _R[
            _rf("f", a_, _rf("g", _rs("b"))),
            _rf("f", _rs("c"), _rf("g", _rs("d"))),
            _rf("h", _rs("a"), _rs("b"), _rs("c")),
        ]
    )
    ld = db.ld
    ql, wl = _s20_functor_pos(ld, t, 1)
    qr, _ = _s20_functor_pos(ld, t, 2)
    qh, _ = _s20_functor_pos(ld, t, 3)
    # the inner compounds: the second argument of each f
    _, wgl, _ = LK._deref_loc(ld, ql + 2)
    _, wgr, _ = LK._deref_loc(ld, qr + 2)
    @test LK._is_gcompound(wgl) && LK._is_gcompound(wgr)
    qgl = LK.valPtr(wgl)
    qgr = LK.valPtr(wgr)

    calls = Ref(0)
    pop = (l, r, d) -> (calls[] += 1; nothing)

    a = LK.initCellAgendaLRS(ld, ql, qr, pop, :outer)
    @test a.work.left == ql
    @test a.work.right == qr
    @test a.work.arg == 0
    @test a.work.arity == 2
    @test a.work.data === :outer
    @test a.pop === pop
    @test isempty(a.stack)
    @test calls[] == 0

    # the push keeps the work in hand and starts the new one (the arity is the left compound's)
    old = a.work
    @test LK.pushWorkCellAgendaLRS!(ld, a, qgl, qgr, :inner)
    @test length(a.stack) == 1
    @test a.stack[1] === old
    @test a.work.left == qgl
    @test a.work.right == qgr
    @test a.work.arg == 0
    @test a.work.arity == 1
    @test a.work.data === :inner

    mid = a.work
    @test LK.pushWorkCellAgendaLRS!(ld, a, qh, qgr, :h)
    @test length(a.stack) == 2
    @test a.stack[2] === mid
    @test a.stack[1] === old
    @test a.work.left == qh
    @test a.work.right == qgr
    @test a.work.arity == 3                         # h/3: the LEFT functor's arity, whatever the right one is
    @test a.work.data === :h
    @test a.pop === pop
    @test calls[] == 0                              # neither the init nor the push calls the pop function
end

# ── current_flag/1 against swipl ─────────────────────────────────────────────────────────────────

_s20_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
"A term as the driver's `enc/1` writes it: `V<i>` by first occurrence, atoms and functors by their codes."
function _s20_enc(t::_R, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _s20_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _s20_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _s20_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_s20_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

# the swipl side: the driver (consult, then every answer of each t_<id>/1, `enc`oded)
const _S20_DRIVER = raw"""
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
function _s20_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _S20_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# (id, goal), run IN ORDER; the keys are the cases' own (the flags are global)
const _S20_CASES = [
    ("cf01", raw"set_flag(cf_k1, 1), current_flag(cf_k1), R = yes"),
    ("cf02", raw"current_flag(cf_nokey), R = yes"),
    ("cf03", raw"get_flag(cf_k3, _), current_flag(cf_k3), R = yes"),
    (
        "cf04",
        raw"set_flag(cf_a, 1), set_flag(cf_b, 2), current_flag(K), ( K == cf_a ; K == cf_b ), R = K"
    ),
    ("cf05", raw"set_flag(cf_f(1, 2), 1), current_flag(K), K = cf_f(_, _), R = K"),
    ("cf06", raw"set_flag(7, x), current_flag(K), K == 7, R = K"),
    ("cf07", raw"current_flag(1.5), R = x"),
    ("cf08", raw"( current_flag(K), K == cf_a -> R = K ; R = none )"),
    ("cf09", raw"set_flag(cf_g(x), 1), current_flag(cf_g(y)), R = yes"),
    ("cf10", raw"current_flag(K), K == cf_a, R = K")
]

# the answers the pin's swipl gives: the driver's first line, then one line per case (cf02 has no answer;
# cf04 has two, which swipl gives in its hash order: cf_b first)
const _S20_PINNED = [
    # PINS-BEGIN
    "ok",
    "t_cf01 c[116,95,99,102,48,49]/1(a[121,101,115])",
    "t_cf02",
    "t_cf03 c[116,95,99,102,48,51]/1(a[121,101,115])",
    "t_cf04 c[116,95,99,102,48,52]/1(a[99,102,95,98]) c[116,95,99,102,48,52]/1(a[99,102,95,97])",
    "t_cf05 c[116,95,99,102,48,53]/1(c[99,102,95,102]/2(V0,V1))",
    "t_cf06 c[116,95,99,102,48,54]/1(i7)",
    "t_cf07 c[116,95,99,102,48,55]/1(c[114,97,105,115,101,100]/1(c[116,121,112,101,95,101,114,114,111,114]/2(a[107,101,121],f1.5)))",
    "t_cf08 c[116,95,99,102,48,56]/1(a[99,102,95,97])",
    "t_cf09 c[116,95,99,102,48,57]/1(a[121,101,115])",
    "t_cf10 c[116,95,99,102,49,48]/1(a[99,102,95,97])"
    # PINS-END
]

"The program and cases as one file; the case predicates' names."
function _s20_file()::Tuple{String, Vector{String}}
    names = ["t_$(id)" for (id, _) in _S20_CASES]
    text = join([
        "t_$(id)(R) :- catch(($g), error(FgE, _), R = raised(FgE)).\n" for
        (id, g) in _S20_CASES
    ])
    f = joinpath(mktempdir(), "cflag.pl")
    write(f, text)
    return f, names
end

"A line as a name and the SET of its answers (the order of an enumeration is the engine's own)."
function _s20_norm(line::String)
    parts = split(line, ' ')
    return (String(parts[1]), Set(String.(parts[2:end])))
end

"The kernel's answers to the query `name(R)` in `gd`: the encoded answers, at most 50; a Julia exception propagates."
function _s20_sols(gd, ld, name::String)::Vector{String}
    proc = LK.isCurrentProcedure(sym_key(_rs(name)), 1, LK.MODULE_user(gd))
    if proc === nothing || !LK.isDefinedProcedure(gd, proc)
        return String["undefined"]
    end
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_R, LK.fresh_var_keys!(1)), LK.PutVarMap())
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
                    _s20_enc(mk_expr(_R, _R[_rs(name), lk_answers(ld, (a:a)...)...]))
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
    return sols
end

"The kernel's line for the query `name(R)`: the name, then one encoded answer each."
_s20_query(gd, ld, name::String)::String = name * join(" " .* _s20_sols(gd, ld, name))

"The kernel's lines for `names` after consulting `path` on a fresh database."
function _s20_kernel(path::String, names::Vector{String})
    gd = LK.PL_global_data{_R}()
    ld = LK.PL_local_data{_R}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _s20_enc(ball::_R)]
    for name in names
        push!(out, _s20_query(gd, ld, name))
    end
    return out, gd, ld
end

@testset "current_flag/1 as swipl's (cf01-cf10)" begin
    f, names = _s20_file()
    kl, _, _ = _s20_kernel(f, names)
    @test length(kl) == length(_S20_PINNED)
    for (k, p) in zip(kl, _S20_PINNED)
        k == p || _s20_norm(k) == _s20_norm(p) ||
            println(stderr, "  ours  ", k, "\n  swipl ", p)
        @test _s20_norm(k) == _s20_norm(p)
    end
    # not vacuous: the pins hold both kinds of answer and the cases that have no answer or two
    raised = "c" * _s20_codes("raised")
    @test count(l -> occursin(raised, l), _S20_PINNED) == 1
    @test count(l -> !occursin(raised, l) && startswith(l, "t_") && occursin(" ", l), _S20_PINNED) == 8
    @test any(l -> startswith(l, "t_cf02") && !occursin(" ", l), _S20_PINNED)
    @test any(l -> startswith(l, "t_cf04 ") && length(split(l, ' ')) == 3, _S20_PINNED)
    # the answers of cf04 are the two keys, as a set whatever the order
    @test _s20_norm(kl[5])[2] == _s20_norm(_S20_PINNED[5])[2]
    @test length(_s20_norm(kl[5])[2]) == 2
end

# LK-ONLY: the order of the enumeration and the table a call leaves (swipl enumerates in its hash order, and has no field to read)
@testset "LK-ONLY: current_flag/1 enumerates the table, in the order the flags were made" begin
    path = joinpath(mktempdir(), "cfonly.pl")
    write(
        path,
        "t_set(R) :- set_flag(cfa_1, 1), set_flag(cfa_2, a), set_flag(cfa_3, 2.5), set_flag(cfa_f(x), 1), R = ok.\n" *
        "t_all(K) :- current_flag(K).\n" *
        "t_none(R) :- ( \\+ current_flag(cfa_none) -> R = ok ; R = bad ).\n" *
        "t_cut(K) :- current_flag(K), !.\n" *
        "t_add(K) :- current_flag(K), K == cfa_1, set_flag(cfa_5, 1).\n"
    )
    gd = LK.PL_global_data{_R}()
    ld = LK.PL_local_data{_R}(gd)
    st, _ = LK.load_file!(gd, ld, path)
    @test st === :ok
    ans(name, x::_R) = _s20_enc(mk_expr(_R, _R[_rs(name), x]))

    @test length(gd.flags_table) == 0
    @test _s20_sols(gd, ld, "t_set") == [ans("t_set", _rs("ok"))]
    @test length(gd.flags_table) == 4

    # four distinct answers, the flags in creation order; the compound's key is its functor with fresh arguments
    all4 = _s20_sols(gd, ld, "t_all")
    @test all4 == [
        ans("t_all", _rs("cfa_1")), ans("t_all", _rs("cfa_2")),
        ans("t_all", _rs("cfa_3")), ans("t_all", _rf("cfa_f", _rv(1))),
    ]
    @test length(unique(all4)) == 4
    # asking again gives the same answers in the same order (the table does not change by being read)
    @test _s20_sols(gd, ld, "t_all") == all4

    # a bound key that is no flag fails, and does not make one
    @test _s20_sols(gd, ld, "t_none") == [ans("t_none", _rs("ok"))]
    @test length(gd.flags_table) == 4

    # a cut after the first answer leaves one answer, the first flag
    @test _s20_sols(gd, ld, "t_cut") == [ans("t_cut", _rs("cfa_1"))]
    @test length(gd.flags_table) == 4

    # a flag made inside the enumeration is a fifth, and the enumeration goes on to the end of the table
    @test _s20_sols(gd, ld, "t_add") == [ans("t_add", _rs("cfa_1"))]
    @test length(gd.flags_table) == 5
    @test length(_s20_sols(gd, ld, "t_all")) == 5
end

@testset "LK-ONLY: current_flag/1 is registered after garbage_collect_clauses/0, nondeterministic" begin
    names = [e.predicate_name for e in LK.foreigns]
    i = findfirst(==("garbage_collect_clauses"), names)
    @test i !== nothing
    @test names[i + 1] == "current_flag"
    e = LK.foreigns[i + 1]
    @test e.arity == 1
    @test e.function_ === LK.pl_current_flag
    @test (e.flags & LK.PL_FA_NONDETERMINISTIC) != 0x00
    @test count(==("current_flag"), names) == 1
end

@testset "the pins are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    # the pinned table is the driver's whole output (the inert-testset guard: an assertion either way)
    @test length(_S20_PINNED) == length(_S20_CASES) + 1
    if swipl === nothing
        @info "SURGE-S20 LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        f, names = _s20_file()
        live = _s20_swipl_lines(f, names)
        @test length(live) == length(_S20_PINNED)
        @test [_s20_norm(l) for l in live] == [_s20_norm(l) for l in _S20_PINNED]
    end
end
