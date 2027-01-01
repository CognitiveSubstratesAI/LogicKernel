# ORIGINAL: AV3 — binding an attributed variable and waking its hooks (design §5 row AV3; audit D-0122, D-0150).
# Upstream tests attributed variables in Prolog (src/Tests/attvar/*.pl), which need freeze/2 (AV7) and the full
# wakeup (AV4); the rows of this file are the hook-order rows of evidence/av/rows.tsv, under the hooks fixture.
# test/core_lang/test_attvar_wakeup.jl — on every term type:
#   * WHITE-BOX: `assignAttVar` binds an attributed variable and `registerWakeup` puts `wakeup(Att, Value, [])`
#     on the wakeup list — the first onto the empty list (head, tail, `ALERT_WAKEUP`), the next appended through
#     the old closing cell — each with its trail entries (address entry, value entry, pairwise: head, tail,
#     the attvar) and undone by `Undo!`; two attributed variables: the NEWER is bound to the older (risk 4); the
#     same one: nothing; `bind_attvar_const` and `bindConst`; `updateAlerted`'s wakeup bit; `saveWakeup` /
#     `restoreWakeup` set the list aside and put it back (with a pending exception too: the slot after it);
#     `can_unify` (`\=/2`'s full check) and `findCatcher` run a wakeup pending after their unification
#     (`foreignWakeup`, AV4: test_attvar_wakeup.jl (the AV4 rows at its end)) — until AV4 a NotPortedError naming AV4;
#   * THE ROWS hk01-hk04, hk06-hk09, hk12, hk15-hk19b, hk21 of evidence/av/rows.tsv (swipl 10.1.18; re-probed
#     with 10.1.19, the local swipl) and the VM-site rows — one per place the run loop wakes a hook (B_UNIFY_VC,
#     B_UNIFY_VV, B_UNIFY_EXIT, I_ENTER, a fact's and a foreign predicate's exit) — whose goal is followed by a
#     FOREIGN call (assertz/1) so that a hook run late shows in the log's order; the NON-WAKING rows (D-0122
#     condition 4: `==`, `?=`, unifiable/3, compare/3, `=@=`, `\==` never wake, and unifiable/3's and `?=`'s
#     undone unification leaves no wakeup behind); the occurs-check rows (the trail walk skips an attvar
#     assignment's wakeup entries); hooks that fail, throw, are undone on backtracking;
#   * B_UNIFY_VC's second path (AV3-W4): a small integer without a word, on a payload without `Int64`;
#   * hk14 (a hook module inheriting from `user`, made by MOD1's `lookupModule`) and two rows beside it, live;
#     hk14s / hk14t (two attributed variables, both modules `user`) answer for its hooks' order;
#   * AV9's rows (deterministic/1, call_residue_vars/2: dt*, cr*, after AV8's; cr11 its own testset).
# NOT AV3 ROWS: hk05, hk05b (a module that inherits from `user`: R2); hk22, hk23 (freeze/2: the AV7 rows, with
# fz01-fz15, after the AV6 rows; frozen/2's rows at the end); hk10, hk11, hk13
# (`\=`, catch/3's catcher: foreignWakeup, AV4 — their rows here, more in test_attvar_wakeup.jl (the AV4 rows at its end)); hk20 (numbervars/4's
# `attvar(bind)`: pl-prims.jl numberVars reads no attributed variable — AV5).
# Every expected answer is swipl's: the tables were produced by running the programs under swipl 10.1.19 (the
# local one) with the driver below, and the rows re-run LIVE when swipl is on PATH. Mutation-tested by
# tools/mutants/AV3.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"A fresh engine (`_rdb`'s) with a foreign frame open."
function _wk_engine()
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    LK.PL_open_foreign_frame(db.ld)
    return db.ld, db
end

"The atom word of `s` in the engine's table."
_wk_atom(ld, s::String) = LK._atom_word!(ld, _rs(s))

"A small integer as a dereferenced location's value `(DU_VALUE, word, 0)` (a slot's tagged integer)."
_wk_int(n::Int) = (LK.DU_VALUE, LK.consInt(Int64(n)), 0)

"""
A new term reference whose cell `put_new_attvar` makes attributed with `name` = `n`: `(t, av)` — the term
reference and the new attvar cell (the link cell is `av - 1`).
"""
function _wk_attvar!(ld, name::String="a", n::Int=1)
    t = LK.PL_new_term_ref(ld)
    x = LK._slot_new_var!(ld, t + 1)
    g0 = ld.gTop
    LK.put_new_attvar(ld, x, _wk_atom(ld, name), _wk_int(n))
    return t, g0 + 2
end

"The attvar `av` as a dereferenced location."
_wk_loc(ld, av::Int) = (LK.DU_ATTVAR, ld.gstack[av], av)

"The trail entries pushed since `n0`: their cells (address entries 1, 3, 5, …) and whether 2, 4, 6, … are value entries."
function _wk_trail_since(ld, n0::Int)
    es = ld.trail[(n0 + 1):end]
    cells = [LK._trail_pos(es[i]) for i in 1:2:length(es)]
    vals = all(i -> LK.isTrailVal(es[i]), 2:2:length(es))
    return cells, vals
end

@testset "assignAttVar: attvar = constant — the cell assigned, wakeup(Att, Value, []) on the empty list, ALERT_WAKEUP, 6 trail entries" begin
    ld, _ = _wk_engine()
    _, av = _wk_attvar!(ld)
    h = LK._attvar_head_cell(ld)
    @test ld.gstack[h] == 0 && ld.gstack[h + 1] == 0 && (@atomic :monotonic ld.alerted) == 0   # the empty list
    five = LK.consInt(Int64(5))
    m = LK.Mark(ld)                                         # the attvar and the list lie below the mark: trailed
    n0 = length(ld.trail)
    LK.assignAttVar(ld, av, _wk_int(5))
    @test ld.gstack[av] == five                             # *av = *value
    wake = LK.valPtr(ld.gstack[h])
    @test ld.gstack[h] == LK.consPtr(wake, LK.TAG_COMPOUND | LK.STG_GLOBAL)   # *head = consPtr(wake, …)
    @test ld.gstack[wake] == LK._functor_wakeup3(ld)
    @test ld.gstack[wake + 1] == ld.gstack[av + 1]          # *name: the attribute list att(a, 1, []) (a compound pointer, no reference)
    @test ld.gstack[wake + 2] == five                       # the value
    @test ld.gstack[wake + 3] == ld.atom_nil_w              # the closing []
    @test ld.gstack[h + 1] == LK.makeRefG(wake + 3)         # *tail = makeRefG(wake+3)
    @test ((@atomic :monotonic ld.alerted) & LK.ALERT_WAKEUP) != 0
    cells, vals = _wk_trail_since(ld, n0)
    @test cells == [h, h + 1, av] && vals                    # head, tail, the attvar; each an address + a value entry
    @test length(ld.trail) - n0 == 6
    LK.Undo!(ld, m)
    @test ld.gstack[av] == LK.consPtr(av + 1, LK.TAG_ATTVAR | LK.STG_GLOBAL)   # the attvar again
    @test ld.gstack[h] == 0 && ld.gstack[h + 1] == 0        # the list empty again
    LK.updateAlerted(ld)
    @test (@atomic :monotonic ld.alerted) == 0
end

@testset "registerWakeup: the next wakeup is APPENDED through the old closing cell; the bit is set by the empty branch only" begin
    ld, _ = _wk_engine()
    _, av1 = _wk_attvar!(ld, "a", 1)
    _, av2 = _wk_attvar!(ld, "b", 2)
    h = LK._attvar_head_cell(ld)
    a = _wk_atom(ld, "x")
    LK.assignAttVar(ld, av1, _wk_int(5))
    w1 = LK.valPtr(ld.gstack[h])
    m2 = LK.Mark(ld)                                        # the first wakeup's cells lie below this mark now
    n1 = length(ld.trail)
    @atomic :monotonic ld.alerted = Int32(0)   # the second registration must NOT set it again
    LK.assignAttVar(ld, av2, (LK.DU_WORD, a, 0))
    @test (@atomic :monotonic ld.alerted) == 0   # `LD->alerted |= ALERT_WAKEUP` is the empty branch's
    w2 = LK.valPtr(ld.gstack[w1 + 3])
    @test ld.gstack[w1 + 3] == LK.consPtr(w2, LK.TAG_COMPOUND | LK.STG_GLOBAL)   # *t = consPtr(wake, …)
    @test ld.gstack[h] == LK.consPtr(w1, LK.TAG_COMPOUND | LK.STG_GLOBAL)         # the head is the first one
    @test ld.gstack[h + 1] == LK.makeRefG(w2 + 3)           # *tail = makeRefG(wake+3)
    @test ld.gstack[w2] == LK._functor_wakeup3(ld) && ld.gstack[w2 + 2] == a
    @test ld.gstack[w2 + 1] == ld.gstack[av2 + 1] && ld.gstack[w2 + 3] == ld.atom_nil_w
    cells, vals = _wk_trail_since(ld, n1)
    @test cells == [w1 + 3, h + 1, av2] && vals             # the old closing cell, the tail, the attvar
    LK.Undo!(ld, m2)
    @test ld.gstack[w1 + 3] == ld.atom_nil_w && ld.gstack[h + 1] == LK.makeRefG(w1 + 3)
    @test ld.gstack[av2] == LK.consPtr(av2 + 1, LK.TAG_ATTVAR | LK.STG_GLOBAL)
    @test ld.gstack[h] == LK.consPtr(w1, LK.TAG_COMPOUND | LK.STG_GLOBAL)         # the first wakeup stays
end

@testset "assignAttVar: two attributed variables — the NEWER is bound to the older (risk 4); the same one: nothing" begin
    for swap in (false, true)
        ld, _ = _wk_engine()
        _, a1 = _wk_attvar!(ld, "a", 1)
        _, a2 = _wk_attvar!(ld, "b", 2)
        h = LK._attvar_head_cell(ld)
        m = LK.Mark(ld)
        if swap
            LK.assignAttVar(ld, a2, _wk_loc(ld, a1))
        else
            LK.assignAttVar(ld, a1, _wk_loc(ld, a2))
        end
        @test ld.gstack[a2] == LK.makeRefG(a1)              # the newer, a reference to the older
        @test ld.gstack[a1] == LK.consPtr(a1 + 1, LK.TAG_ATTVAR | LK.STG_GLOBAL)   # the older untouched
        wake = LK.valPtr(ld.gstack[h])
        @test ld.gstack[wake + 1] == ld.gstack[a2 + 1]      # the bound variable's attributes: its hook runs
        @test ld.gstack[wake + 2] == LK.makeRefG(a1)        # the value: a reference to the older attvar
        LK.Undo!(ld, m)
        @test ld.gstack[a2] == LK.consPtr(a2 + 1, LK.TAG_ATTVAR | LK.STG_GLOBAL) &&
            ld.gstack[h] == 0
    end
    ld, _ = _wk_engine()
    _, a1 = _wk_attvar!(ld)
    n0 = length(ld.trail)
    LK.assignAttVar(ld, a1, _wk_loc(ld, a1))                # av == value: return
    @test ld.gstack[LK._attvar_head_cell(ld)] == 0 && length(ld.trail) == n0 &&
        (@atomic :monotonic ld.alerted) == 0
end

@testset "bind_attvar_const, bindConst: an attributed variable is assigned with a wakeup; an unbound cell is not" begin
    ld, _ = _wk_engine()
    t, av = _wk_attvar!(ld)
    h = LK._attvar_head_cell(ld)
    a = _wk_atom(ld, "k")
    @test LK.bind_attvar_const(ld, av, a) === true
    @test ld.gstack[av] == a
    wake = LK.valPtr(ld.gstack[h])
    @test ld.gstack[wake + 2] == a &&
        ((@atomic :monotonic ld.alerted) & LK.ALERT_WAKEUP) != 0
    # bindConst takes the same road for an attributed variable (the cell `isVar` is false)
    ld, _ = _wk_engine()
    _, av = _wk_attvar!(ld)
    LK.bindConst(ld, av, a)
    @test ld.gstack[av] == a && ld.gstack[LK._attvar_head_cell(ld)] != 0
    # … and an unbound cell is varBindConst: no wakeup, no bit
    ld, _ = _wk_engine()
    x = LK._slot_new_var!(ld, LK.PL_new_term_ref(ld) + 1)
    LK.bindConst(ld, x, a)
    @test ld.gstack[x] == a && ld.gstack[LK._attvar_head_cell(ld)] == 0 &&
        (@atomic :monotonic ld.alerted) == 0
end

@testset "updateAlerted: ALERT_WAKEUP while the list is not empty, and nothing else" begin
    ld, _ = _wk_engine()
    h = LK._attvar_head_cell(ld)
    LK.updateAlerted(ld)
    @test (@atomic :monotonic ld.alerted) == 0
    @atomic :monotonic ld.alerted = LK.ALERT_WAKEUP   # a stale bit with an empty list: cleared
    LK.updateAlerted(ld)
    @test (@atomic :monotonic ld.alerted) == 0
    _, av = _wk_attvar!(ld)
    LK.assignAttVar(ld, av, _wk_int(1))
    @atomic :monotonic ld.alerted = Int32(0)   # a list without the bit: set
    LK.updateAlerted(ld)
    @test (@atomic :monotonic ld.alerted) == LK.ALERT_WAKEUP
    LK.updateAlerted(ld)
    @test (@atomic :monotonic ld.alerted) == LK.ALERT_WAKEUP   # idempotent
    ld.gstack[h] = LK.word(0)
    LK.updateAlerted(ld)
    @test (@atomic :monotonic ld.alerted) == 0
end

@testset "saveWakeup / restoreWakeup: the wakeup list set aside, cleared, and put back (with an exception: the slot after it)" begin
    # nothing pending, no forced frame: no frame; forced: a frame, no flags
    ld, _ = _wk_engine()
    st = LK.saveWakeup(ld, false)
    @test st !== nothing && st.fid == 0 && st.flags == 0
    st = LK.saveWakeup(ld, true)
    @test st !== nothing && st.fid != 0 && st.flags == 0
    LK.restoreWakeup(ld, st)
    # a pending wakeup
    ld, _ = _wk_engine()
    _, av = _wk_attvar!(ld)
    h = LK._attvar_head_cell(ld)
    LK.assignAttVar(ld, av, _wk_int(5))
    w1, w2 = ld.gstack[h], ld.gstack[h + 1]
    st = LK.saveWakeup(ld, false)
    @test st !== nothing && st.fid != 0 && st.flags == LK.WAKEUP_STATE_WAKEUP
    @test ld.gstack[h] == 0 && ld.gstack[h + 1] == 0        # setVar on both
    p = ld.fliframes[LK.fliFrameOfFid(ld, st.fid)].base + LK.SIZEOF_FLIFRAME
    @test ld.slots[p + 1] == w1 && ld.slots[p + 2] == w2    # the head's and the tail's words, in the frame
    LK.updateAlerted(ld)
    @test (@atomic :monotonic ld.alerted) == 0   # nothing pending while it is aside
    LK.restoreWakeup(ld, st)
    @test ld.gstack[h] == w1 && ld.gstack[h + 1] == w2
    @test ((@atomic :monotonic ld.alerted) & LK.ALERT_WAKEUP) != 0   # updateAlerted after the discard
    # a pending exception AND a pending wakeup
    ex = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_atomic(ld, ex, _rs("boom"))
    @test !LK.PL_raise_exception(ld, ex)                    # false, as upstream (pl-fli.c: `return false`)
    st = LK.saveWakeup(ld, false)
    @test st.flags == (LK.WAKEUP_STATE_EXCEPTION | LK.WAKEUP_STATE_WAKEUP)
    @test ld.exception_term == 0 && ld.gstack[h] == 0
    LK.restoreWakeup(ld, st)
    @test ld.exception_term != 0                            # the ball is back …
    @test ld.gstack[h] == w1 && ld.gstack[h + 1] == w2      # … and the list, from the slots after it
    LK.PL_clear_exception(ld)
end

# D-0083 (AV4): until AV4 this asserted the refusal — `err isa LK.NotPortedError && err.step == "AV4"`
# (`&& occursin("foreignWakeup", err.what)`) for a wakeup pending here; it now runs (foreignWakeup), which
# needs a query — the pending case is the rows hk10/hk13 below and test_attvar_wakeup.jl (the AV4 rows at its end).
@testset "can_unify (\\=/2's full check): no wakeup pending — foreignWakeup returns true, no query (AV4)" begin
    # none pending: two plain variables unify, no refusal
    ld, _ = _wk_engine()
    u1, u2 = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.can_unify_cells(ld, -(u1 + 1), -(u2 + 1), 0) === true
    # a stale bit with an empty list (unifiable/3 and ?=/2 leave one): no refusal
    @atomic :monotonic ld.alerted = (@atomic :monotonic ld.alerted) | LK.ALERT_WAKEUP
    v1, v2 = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.can_unify_cells(ld, -(v1 + 1), -(v2 + 1), 0) === true
    # a list without the bit: no refusal either (upstream's foreignWakeup tests the bit first)
    ld, _ = _wk_engine()
    _, av = _wk_attvar!(ld)
    LK.assignAttVar(ld, av, _wk_int(5))
    @atomic :monotonic ld.alerted = Int32(0)
    w1, w2 = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.can_unify_cells(ld, -(w1 + 1), -(w2 + 1), 0) === true
end

# ── the differential harness: test_attvar_store.jl's (AV2), unchanged ───────────────────────────────────────
_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function enc(t::T, seen::Vector{UInt64}=UInt64[])::String where {T}  # any term type (AV3-W4's too)
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _codes(String(v))
        v isa Integer && return "i$v"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

function kernel_lines(
    path::String, names::Vector{String}; loaded=Returns(nothing)
)::Vector{String}
    gd = LK.PL_global_data{_R}()
    ld = LK.PL_local_data{_R}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * enc(ball::_R)]
    loaded(ld)
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_rs(name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        sols = String[]
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        LK.putSlotValue!(ld, a + 1, mk_var(_R, LK.fresh_var_keys!(1)), LK.PutVarMap())
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        n = 0
        while (n += 1) <= 50
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(sols, enc(mk_expr(_R, _R[_rs(name), lk_answers(ld, (a:a)...)...])))
                rc == LK.PL_S_LAST && break
            elseif rc == LK.PL_S_EXCEPTION
                push!(sols, "exception")
                break
            else
                break
            end
        end
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        push!(out, "$name" * join(" " .* sols))
    end
    return out
end

const DRIVER = raw"""
enc(T) :- enc(T, [], _).
enc(V, S0, S) :- var(V), !, ( vidx(S0, V, 0, I) -> S = S0 ; length(S0, I), append(S0, [V], S) ), format("V~w", [I]).
enc(T, S, S) :- T == [], !, write(nil).
enc(T, S, S) :- atom(T), !, atom_codes(T, Cs), format("a~w", [Cs]).
enc(T, S, S) :- string(T), !, string_codes(T, Cs), format("s~w", [Cs]).
enc(T, S, S) :- integer(T), !, format("i~w", [T]).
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
function swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end


# the expected answers' encoding (the harness's `enc`): an atom, an integer, a compound; `nil` is []
_ea(s::String) = "a" * _codes(s)
_ei(n::Int) = "i$n"
_ec(f::String, xs::String...) = "c" * _codes(f) * "/$(length(xs))(" * join(xs, ",") * ")"
_ctx(pi::String, msg::String) = _ec("context", pi, msg)
_pi(n::String, a::Int) = _ec("/", _ea(n), _ei(a))
_sys(pi::String) = _ec(":", _ea("system"), pi)


# ── the hooks fixture (evidence/av/av_probe.pl lines 1-12 minus `attribute_goals//1`, which needs DCG) ──────
# `no` fails, `yes` succeeds, `throw(E)` throws, `log(Tag)` logs `Tag-Value` (`attvar`/`var` for such a value);
# p2/1, p5/1 are facts (a fact's and a nondeterministic predicate's exit), q3/1, q4/1, q5/1 rules whose body
# READS the log (a wakeup that runs only at the body's first goal, or later, makes them fail).
const _WK_FIXTURE = raw"""
:- dynamic hooklog/2.
attr_unify_hook(no, _) :- fail.
attr_unify_hook(yes, _).
attr_unify_hook(throw(E), _) :- throw(E).
attr_unify_hook(log(Tag), V) :- ( attvar(V) -> K = attvar ; var(V) -> K = var ; K = V ), assertz(hooklog(Tag, K)).
p2(2).
p5(1).
p5(2).
q3(1) :- hooklog(h, 1).
q4(f(1)) :- hooklog(h4, f(1)).
q5(a) :- hooklog(h5, a).
log(L) :- findall(T-K, hooklog(T, K), L), retractall(hooklog(_, _)).
"""

"The program: the fixture (and `extra`'s clauses) and `tN(R) :- retractall(hooklog(_, _)), (Goal).` for each goal; its path and the names."
function _wk_program(goals::Vector{String}; extra::String="")
    names = ["t$(i - 1)" for i in eachindex(goals)]
    f = joinpath(mktempdir(), "p.pl")
    write(
        f,
        _WK_FIXTURE * extra *
        join([
            "t$(i - 1)(R) :- retractall(hooklog(_, _)), ($g).\n" for
            (i, g) in enumerate(goals)
        ])
    )
    return f, names
end

"The line the harness prints for answer `r` of row `name` (`nothing`: no solution)."
_wk_line(name::String, r::Union{Nothing, String}) =
    r === nothing ? name : name * " " * _ec(name, r)

"The list `[x1, …]` as the harness encodes it."
_wk_list(xs::String...) = isempty(xs) ? "nil" : _ec("[|]", xs[1], _wk_list(xs[2:end]...))

# (id, goal, R) — the goal, and swipl's answer: rows.tsv's (swipl 10.1.18) for the hk rows, re-probed with
# swipl 10.1.19 under THIS fixture (the log is cleared before every row, as rows.tsv's). hk14s / hk14t are
# written as the substitutes of hk14 (two attributed variables, both modules `user`): they answer for
# the hooks of hk14's first half.
const _WK_HK = [
    (
        "hk01",
        "put_attr(X,user,log(t1)), X = 2, log(R)",
        _ec("[|]", _ec("-", _ea("t1"), _ei(2)), "nil")
    ),
    ("hk02", "put_attr(X,user,no), (X = 2 -> R = unified ; R = failed)", _ea("failed")),
    ("hk03", "put_attr(X,user,yes), X = 2, R = X", _ei(2)),
    ("hk04", "put_attr(X,user,throw(boom)), catch(X = 2, R, true)", _ea("boom")),
    (
        "hk06",
        "put_attr(X,user,log(x)), put_attr(Y,user,log(y)), X = Y, log(R)",
        _ec("[|]", _ec("-", _ea("y"), _ea("attvar")), "nil")
    ),
    (
        "hk07",
        "put_attr(X,user,log(t)), X = Y, log(L), (attvar(Y) -> R = L/attvar ; R = L/plain)",
        _ec("/", "nil", _ea("attvar"))
    ),
    (
        "hk08",
        "put_attr(X,user,log(h)), p2(X), log(R)",
        _ec("[|]", _ec("-", _ea("h"), _ei(2)), "nil")
    ),
    (
        "hk09",
        "put_attr(X,user,log(u)), X =.. [a], log(R)",
        _ec("[|]", _ec("-", _ea("u"), _ea("a")), "nil")
    ),
    (
        "hk12",
        "put_attr(X,user,log(is)), X is 1+1, log(R)",
        _ec("[|]", _ec("-", _ea("is"), _ei(2)), "nil")
    ),
    (
        "hk15",
        "put_attr(X,user,log(f)), f(X,a) = f(1,a), log(R)",
        _ec("[|]", _ec("-", _ea("f"), _ei(1)), "nil")
    ),
    (
        "hk16",
        "put_attr(X,user,log(two)), put_attr(Y,user,log(two_y)), f(X,Y) = f(1,2), log(R)",
        _ec(
            "[|]",
            _ec("-", _ea("two"), _ei(1)),
            _ec("[|]", _ec("-", _ea("two_y"), _ei(2)), "nil")
        )
    ),
    ("hk17", "put_attr(X,user,no), (X == 2 -> R = eq ; R = neq)", _ea("neq")),
    (
        "hk18",
        "put_attr(X,user,no), (?=(X,2) -> R = decided ; R = undecided)",
        _ea("undecided")
    ),
    (
        "hk19",
        "put_attr(X,user,no), (unifiable(X, 2, U) -> R = U ; R = no)",
        _ec("[|]", _ec("=", "V0", _ei(2)), "nil")
    ),
    (
        "hk19b",
        "put_attr(X,user,no), (unifiable(f(X), f(2), U) -> R = U ; R = no)",
        _ec("[|]", _ec("=", "V0", _ei(2)), "nil")
    ),
    (
        "hk21",
        "put_attr(X,user,log(s)), (X = 1, fail ; true), log(R)",
        _ec("[|]", _ec("-", _ea("s"), _ei(1)), "nil")
    ),
    (
        "hk14s",
        "put_attr(X,user,log(a)), put_attr(Y,user,no), (f(X,Y) = f(1,2) -> R = yes ; log(R))",
        _ec("[|]", _ec("-", _ea("a"), _ei(1)), "nil")
    ),
    (
        "hk14t",
        "put_attr(X,user,log(a)), put_attr(Y,user,log(b)), (f(X,Y) = f(1,2) -> log(R) ; R = no)",
        _ec(
            "[|]", _ec("-", _ea("a"), _ei(1)), _ec("[|]", _ec("-", _ea("b"), _ei(2)), "nil")
        )
    )
]

# the VM-site rows and the rest, answers by swipl 10.1.19: `o_*` follow the goal by a FOREIGN call, assertz/1
# (`z-0` in the log), so that a hook run late — after it — shows in the order; vc/vv/ex/ie/fe/nd rows are the
# same sites without it; nw* never wake; oc* are the occurs-check rows; sw* attvar = attvar; th*, fl*, ud*
# hooks that throw / fail / are undone
const _WK_VM = [
    (
        "vc01",
        "put_attr(X,user,log(c)), X = a, log(R)",
        _ec("[|]", _ec("-", _ea("c"), _ea("a")), "nil")
    ),
    ("vc02", "put_attr(X,user,no), (X = a -> R = unified ; R = failed)", _ea("failed")),
    (
        "vv01",
        "put_attr(X,user,log(vv)), Y = 3, X = Y, log(R)",
        _ec("[|]", _ec("-", _ea("vv"), _ei(3)), "nil")
    ),
    (
        "vv02",
        "put_attr(X,user,no), Y = 3, (X = Y -> R = unified ; R = failed)",
        _ea("failed")
    ),
    (
        "ex01",
        "put_attr(X,user,log(e)), X = f(Y), log(R)",
        _ec("[|]", _ec("-", _ea("e"), _ec("f", "V0")), "nil")
    ),
    ("ex02", "put_attr(X,user,no), (X = f(_) -> R = unified ; R = failed)", _ea("failed")),
    (
        "ie01",
        "put_attr(X,user,log(h)), q3(X), log(R)",
        _ec("[|]", _ec("-", _ea("h"), _ei(1)), "nil")
    ),
    (
        "ie02",
        "put_attr(X,user,log(h4)), q4(X), log(R)",
        _ec("[|]", _ec("-", _ea("h4"), _ec("f", _ei(1))), "nil")
    ),
    (
        "ie03",
        "put_attr(X,user,log(h5)), q5(X), log(R)",
        _ec("[|]", _ec("-", _ea("h5"), _ea("a")), "nil")
    ),
    ("ie04", "put_attr(X,user,no), (p2(X) -> R = yes ; R = no)", _ea("no")),
    (
        "nd01",
        "put_attr(X,user,log(n)), findall(X, p5(X), Xs), log(L), R = Xs/L",
        _ec(
            "/",
            _ec("[|]", _ei(1), _ec("[|]", _ei(2), "nil")),
            _ec(
                "[|]",
                _ec("-", _ea("n"), _ei(1)),
                _ec("[|]", _ec("-", _ea("n"), _ei(2)), "nil")
            )
        )
    ),
    ("nd02", "put_attr(X,user,no), findall(X, p5(X), Xs), R = Xs", "nil"),
    ("fe01", "put_attr(X,user,no), (X is 1+1 -> R = yes ; R = no)", _ea("no")),
    ("fe02", "put_attr(X,user,no), (X =.. [a] -> R = yes ; R = no)", _ea("no")),
    ("nw01", "T = f(X,Y), put_attr(X,user,no), compare(R, X, Y), T = T", _ea(">")),
    (
        "nw02",
        "put_attr(X,user,no), put_attr(Y,user,no), (X =@= Y -> R = variant ; R = not_variant)",
        _ea("variant")
    ),
    # nw02b-nw02d, nw07b (added in AV3's first run; swipl 10.1.19): an attributed variable is a variant of
    # one with variant attributes (pl-variant.c `goto attvar`), inside a compound too; compare/3 orders a
    # variable and an attributed one by address
    (
        "nw02b",
        "put_attr(X,user,no), put_attr(Y,user,no), (f(X) =@= f(Y) -> R = variant ; R = not_variant)",
        _ea("variant")
    ),
    (
        "nw02c",
        "put_attr(X,user,no), put_attr(Y,user,yes), (f(X) =@= f(Y) -> R = variant ; R = not_variant)",
        _ea("not_variant")
    ),
    (
        "nw02d",
        "put_attr(X,user,no), put_attr(Y,user,yes), (X =@= Y -> R = variant ; R = not_variant)",
        _ea("not_variant")
    ),
    ("nw03", "put_attr(X,user,no), (X \\== 2 -> R = neq ; R = eq)", _ea("neq")),
    (
        "nw04",
        "put_attr(X,user,log(u)), unifiable(f(X), f(2), _), log(L0), X = 3, log(L1), R = L0/L1",
        _ec("/", "nil", _ec("[|]", _ec("-", _ea("u"), _ei(3)), "nil"))
    ),
    (
        "nw05",
        "put_attr(X,user,log(u)), (?=(X,2) -> D = decided ; D = undecided), log(L0), X = 3, log(L1), R = D/L0/L1",
        _ec(
            "/",
            _ec("/", _ea("undecided"), "nil"),
            _ec("[|]", _ec("-", _ea("u"), _ei(3)), "nil")
        )
    ),
    (
        "nw06",
        "put_attr(X,user,log(u)), unifiable(X, 2, U), log(L0), X = 3, log(L1), R = U/L0/L1",
        _ec(
            "/",
            _ec("/", _ec("[|]", _ec("=", _ei(3), _ei(2)), "nil"), "nil"),
            _ec("[|]", _ec("-", _ea("u"), _ei(3)), "nil")
        )
    ),
    ("nw07", "put_attr(X,user,no), put_attr(Y,user,no), compare(R, X, Y)", _ea("<")),
    ("nw07b", "put_attr(X,user,no), compare(R, Y, X)", _ea(">")),
    (
        "sw01",
        "put_attr(X,user,log(x)), put_attr(Y,user,log(y)), Y = X, log(R)",
        _ec("[|]", _ec("-", _ea("y"), _ea("attvar")), "nil")
    ),
    (
        "sw02",
        "put_attr(X,user,log(x)), put_attr(Y,user,log(y)), X = Y, put_attr(Y,user,yes), (attvar(X) -> A = attvar ; A = plain), R = A",
        _ea("attvar")
    ),
    (
        "sw03",
        "put_attr(X,user,log(x)), put_attr(Y,user,log(y)), X = Y, get_attr(X, user, R)",
        _ec("log", _ea("x"))
    ),
    ("sw04", "put_attr(X,user,log(x)), X = X, log(R)", "nil"),
    (
        "ch01",
        "put_attr(X,user,log(c)), put_attr(Y,user,log(d)), X = Y, Y = 5, log(R)",
        _ec(
            "[|]",
            _ec("-", _ea("d"), _ea("attvar")),
            _ec("[|]", _ec("-", _ea("c"), _ei(5)), "nil")
        )
    ),
    ("fl01", "put_attr(X,user,no), (X = 1 ; R = alt), R = alt", _ea("alt")),
    ("fl02", "put_attr(X,user,no), (X = 1, R = unified ; R = alt)", _ea("alt")),
    ("th01", "put_attr(X,user,throw(boom)), catch(p2(X), E, true), R = E", _ea("boom")),
    (
        "th02",
        "put_attr(X,user,throw(boom)), (catch(X = 2, _, fail) ; R = recovered)",
        _ea("recovered")
    ),
    (
        "th03",
        "put_attr(X,user,throw(boom)), catch(p2(X), E, R = caught(E))",
        _ec("caught", _ea("boom"))
    ),
    (
        "mk02",
        "put_attr(X,user,yes), put_attr(X,user,no), (X = 1 -> R = yes ; R = no)",
        _ea("no")
    ),
    (
        "ud01",
        "put_attr(X,user,log(a)), (X = 1, fail ; true), (X = 2 -> true ; true), log(R)",
        _ec(
            "[|]", _ec("-", _ea("a"), _ei(1)), _ec("[|]", _ec("-", _ea("a"), _ei(2)), "nil")
        )
    ),
    (
        "o_vc",
        "put_attr(X,user,log(c)), X = a, assertz(hooklog(z,0)), log(R)",
        _ec(
            "[|]",
            _ec("-", _ea("c"), _ea("a")),
            _ec("[|]", _ec("-", _ea("z"), _ei(0)), "nil")
        )
    ),
    (
        "o_vv",
        "put_attr(X,user,log(vv)), Y = 3, X = Y, assertz(hooklog(z,0)), log(R)",
        _ec(
            "[|]",
            _ec("-", _ea("vv"), _ei(3)),
            _ec("[|]", _ec("-", _ea("z"), _ei(0)), "nil")
        )
    ),
    (
        "o_ex",
        "put_attr(X,user,log(e)), X = f(_), assertz(hooklog(z,0)), log(R)",
        _ec(
            "[|]",
            _ec("-", _ea("e"), _ec("f", "V0")),
            _ec("[|]", _ec("-", _ea("z"), _ei(0)), "nil")
        )
    ),
    (
        "o_fact",
        "put_attr(X,user,log(h)), p2(X), assertz(hooklog(z,0)), log(R)",
        _ec(
            "[|]", _ec("-", _ea("h"), _ei(2)), _ec("[|]", _ec("-", _ea("z"), _ei(0)), "nil")
        )
    ),
    (
        "o_is",
        "put_attr(X,user,log(is)), X is 1+1, assertz(hooklog(z,0)), log(R)",
        _ec(
            "[|]",
            _ec("-", _ea("is"), _ei(2)),
            _ec("[|]", _ec("-", _ea("z"), _ei(0)), "nil")
        )
    ),
    (
        "o_univ",
        "put_attr(X,user,log(u)), X =.. [a], assertz(hooklog(z,0)), log(R)",
        _ec(
            "[|]",
            _ec("-", _ea("u"), _ea("a")),
            _ec("[|]", _ec("-", _ea("z"), _ei(0)), "nil")
        )
    ),
    (
        "o_seq",
        "put_attr(X,user,log(x)), put_attr(Y,user,log(y)), X = 1, Y = 2, log(R)",
        _ec(
            "[|]", _ec("-", _ea("x"), _ei(1)), _ec("[|]", _ec("-", _ea("y"), _ei(2)), "nil")
        )
    ),
    (
        "o_seq2",
        "put_attr(X,user,log(x)), put_attr(Y,user,log(y)), X = 1, p2(Y), log(R)",
        _ec(
            "[|]", _ec("-", _ea("x"), _ei(1)), _ec("[|]", _ec("-", _ea("y"), _ei(2)), "nil")
        )
    ),
    (
        "o_rule",
        "put_attr(X,user,log(h)), q3(X), assertz(hooklog(z,0)), log(R)",
        _ec(
            "[|]", _ec("-", _ea("h"), _ei(1)), _ec("[|]", _ec("-", _ea("z"), _ei(0)), "nil")
        )
    ),
    (
        "oc01",
        "put_attr(X,user,log(o)), (unify_with_occurs_check(f(Y,X), f(g(Y),1)) -> R0 = yes ; R0 = no), log(L), R = R0/L",
        _ec("/", _ea("no"), "nil")
    ),
    (
        "oc02",
        "put_attr(X,user,log(o)), unify_with_occurs_check(f(X,a), f(1,a)), log(R)",
        _ec("[|]", _ec("-", _ea("o"), _ei(1)), "nil")
    ),
    (
        "oc03",
        "put_attr(X,user,log(o)), (unify_with_occurs_check(f(Y,X), f(g(X),g(Y))) -> R0 = yes ; R0 = no), log(L), R = R0/L",
        _ec("/", _ea("no"), "nil")
    ),
    (
        "oc04",
        "put_attr(X,user,log(o)), put_attr(Z,user,log(p)), unify_with_occurs_check(f(X,Z), f(Z,2)), log(R)",
        _ec(
            "[|]", _ec("-", _ea("p"), _ei(2)), _ec("[|]", _ec("-", _ea("o"), _ei(2)), "nil")
        )
    ),
    (
        "oc05",
        "put_attr(X,user,log(o)), (unify_with_occurs_check(f(X,Y), f(1,g(Y))) -> R0 = yes ; R0 = no), log(L), R = R0/L",
        _ec("/", _ea("no"), "nil")
    ),
    (
        "o_vcf",
        "put_attr(X,user,log(c)), X = 1.5, assertz(hooklog(z,0)), log(R)",
        _wk_list(_ec("-", _ea("c"), "f1.5"), _ec("-", _ea("z"), _ei(0)))
    ),
    (
        "o_vcs",
        "put_attr(X,user,log(c)), X = \"s\", assertz(hooklog(z,0)), log(R)",
        _wk_list(_ec("-", _ea("c"), "s" * _codes("s")), _ec("-", _ea("z"), _ei(0)))
    ),
    (
        "nw08",
        "put_attr(X,user,log(x)), put_attr(Y,user,log(y)), unifiable(f(X,Y), f(1,2), U), log(L0), X = 7, Y = 8, log(L1), R = U/L0/L1",
        _ec(
            "/",
            _ec("/", _wk_list(_ec("=", _ei(8), _ei(2)), _ec("=", _ei(7), _ei(1))), "nil"),
            _wk_list(_ec("-", _ea("x"), _ei(7)), _ec("-", _ea("y"), _ei(8)))
        )
    )
]

function _wk_check_rows(rows, label::String; extra::String="")
    f, names = _wk_program([g for (_, g, _) in rows]; extra=extra)
    expected = vcat(["ok"], [_wk_line(n, r) for (n, (_, _, r)) in zip(names, rows)])
    kl = kernel_lines(f, names)
    @test length(kl) == length(expected) && kl[1] == "ok"
    for (i, (id, _, _)) in enumerate(rows)
        @test (id, get(kl, i + 1, "missing")) == (id, expected[i + 1])
    end
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "AV3 $label: the transcription not re-checked — `swipl` is not on PATH here (tools/run_tests.sh and CI have it)."
        @test true
    else
        @test swipl_lines(f, names) == expected             # the transcription is swipl's own answer
    end
    return nothing
end

@testset "rows hk01-hk19b, hk21 (evidence/av/rows.tsv): the kernel runs the hooks as swipl" begin
    @test length(_WK_HK) == 18
    _wk_check_rows(_WK_HK, "HK ROWS")
end

@testset "the run loop's check points and the non-waking rows: the hooks run where swipl runs them" begin
    @test length(_WK_VM) >= 45
    _wk_check_rows(_WK_VM, "VM ROWS")
end

# AV3-C2 (AV3's battery, run 46736801872): B_EQ_VC / B_NEQ_VC (`_identical_atomic`, src/pl-prims.jl) on an attributed
# variable. The rows hk17 and nw03 above reach it with a SMALL global stack and did not kill the mutant: without the DU_ATTVAR check the identity
# reads the attributed variable's word as an ATOM word — index = the position of its attribute list (`consPtr`),
# `_atom_value(ld, w)` — and, when an atom happens to live at that index, compares it with the constant: false, as
# the right answer. Only an index with NO recorded symbol shows the read (the `_atom_value` error). So the clauses
# push 100000 list cells first (`big/2`, kept alive by the `L = [_|_]` after the test so a collection cannot give the
# cells back): the attributed variable's attribute list then sits above every atom index. swipl 10.1.20 compiles
# each clause with b_eq_vc / b_neq_vc (its vm_list: `b_eq_vc(2,a)`, `b_neq_vc(2,2)`, the constant first or second)
# and answers `neq` for all five.
const _WK_C2_FIXTURE = raw"""
big(0, []) :- !.
big(N, [N|T]) :- N1 is N-1, big(N1, T).
"""
const _WK_C2 = [
    (
        "c2a",
        "big(100000, L), put_attr(X,user,no), (X == a -> R0 = eq ; R0 = neq), L = [_|_], R = R0",
        _ea("neq")
    ),
    (
        "c2b",
        "big(100000, L), put_attr(X,user,no), (a == X -> R0 = eq ; R0 = neq), L = [_|_], R = R0",
        _ea("neq")
    ),
    (
        "c2c",
        "big(100000, L), put_attr(X,user,no), (X \\== a -> R0 = neq ; R0 = eq), L = [_|_], R = R0",
        _ea("neq")
    ),
    (
        "c2d",
        "big(100000, L), put_attr(X,user,no), (2 \\== X -> R0 = neq ; R0 = eq), L = [_|_], R = R0",
        _ea("neq")
    ),
    (
        "c2e",
        "big(100000, L), put_attr(X,user,no), (X == 2 -> R0 = eq ; R0 = neq), L = [_|_], R = R0",
        _ea("neq")
    )
]

@testset "B_EQ_VC / B_NEQ_VC: an attributed variable is never identical to a constant (AV3-C2)" begin
    @test length(_WK_C2) == 5
    _wk_check_rows(_WK_C2, "C2 ROWS"; extra=_WK_C2_FIXTURE)
end

# AV3-W4 (AV3's battery, CI run 40257336728): B_UNIFY_VC's second success path — `_unify_const_loc`
# (src/pl-wam.jl) — binds an attributed variable only for a constant WITHOUT a word. A float or a string never
# gets there (the compiler emits B_UNIFY_VC for an atom or a small integer only: `is_portable_constant`,
# src/pl-comp.jl; o_vcf/o_vcs go through B_UNIFY_EXIT) and an atom always has its word: it is a small integer
# in a term type whose payload holds no `Int64` (`_tagged_int_word` is 0). Such a type reads no integer
# (`put_number`'s `mk_gnd(T, ::Int64)`), so the program is built as terms and compiled. swipl 10.1.19 runs the
# same clause from text (its vm_list shows b_unify_vc(1,1) too): R = [c-1, z-zz] — the hook runs at the
# unification, before the assertz/1 after it (with the check dropped it ran after: [z-zz, c-1]).
@testset "B_UNIFY_VC wakes an attributed variable bound to a constant without a word (AV3-W4)" begin
    TB = LK.Term{Union{BigInt, Float64, String}}
    @test !LK._holds_payload(TB, Int64)
    gd = LK.PL_global_data{TB}()
    ld = LK.PL_local_data{TB}(gd)
    user = LK.MODULE_user(gd)
    s(x::String) = mk_sym(TB, Symbol(x))
    c(f::String, xs::TB...) = mk_expr(TB, TB[s(f), xs...])
    k = LK.fresh_var_keys!(9)
    v(i::Int) = mk_var(TB, k + UInt64(i))
    function add!(h::TB, b::TB)
        pr = LK.lookupProcedure(child(h, 1), nchildren(h) - 1, user)
        cl = LK.compileClause(gd, ld, h, b, pr, user)
        LK.assertDefinition!(gd, pr.definition, cl, LK.CL_END)
        return pr, cl
    end
    # the fixture's hook and log/1 on a value that is not a variable; `:- dynamic hooklog/2`
    LK.setDynamicDefinition!(LK.lookupProcedure(s("hooklog"), 2, user).definition, true)
    add!(c("attr_unify_hook", c("log", v(0)), v(1)), c("assertz", c("hooklog", v(0), v(1))))
    add!(
        c("log", v(2)),
        c(
            ",", c("findall", c("-", v(3), v(4)), c("hooklog", v(3), v(4)), v(2)),
            c("retractall", c("hooklog", v(5), v(6)))
        )
    )
    goal = "put_attr(X,user,log(c)), X = 1, assertz(hooklog(z,zz)), log(R)"
    X, R = v(7), v(8)
    one = LK.mk_gnd(TB, big(1))
    pr, cl = add!(
        c("t0", R),
        c(
            ",", c("put_attr", X, s("user"), c("log", s("c"))),
            c(
                ",",
                c("=", X, one),
                c(",", c("assertz", c("hooklog", s("z"), s("zz"))), c("log", R))
            )
        )
    )
    @test :B_UNIFY_VC in [LK.codeTable(o).name for o in _rops(cl)]
    @test LK.isTaggedInt(one) && LK._tagged_int_word(TB, one) == 0     # a small integer without a word
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(TB, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, pr, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    @test rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
    ans = enc(LK.export_cells(ld, LK.cell_export{TB}(), -(a + 1)))
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    expected = _wk_list(_ec("-", _ea("c"), _ei(1)), _ec("-", _ea("z"), _ea("zz")))
    @test ans == expected
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "AV3-W4: the transcription not re-checked — `swipl` is not on PATH here (tools/run_tests.sh and CI have it)."
        @test true
    else
        f, names = _wk_program([goal])
        @test swipl_lines(f, names) == ["ok", _wk_line(names[1], expected)]   # swipl's own answer
    end
end

# hk14 (rows.tsv): a hook module that is not `user` (`b_mod_absent`, made on first use, inheriting from
# `user`): its hook resolves to user's attr_unify_hook/2. swipl 10.1.18 (rows.tsv) and 10.1.19: hk14 no
# solution (user's attr_unify_hook(1, 1) has no clause); the two rows after it answer which hooks ran.
# D-0083 (changed in AV3's first run, 2026-10-26): written as a KNOWN DIFFERENCE pinned on the kernel's
# refusal — old expectation `err isa LK.NotPortedError && err.step == "R2" && occursin("module", err.what)`
# (`stripModule_cells` took `user` and `system` only) — but MOD1 (d796f3d, on main before AV3) ported
# `lookupModule`, which makes the module with `user` as its default import, so the kernel answers as
# swipl. The expected answers are swipl's (re-run live below).
@testset "hk14: a hook module that inherits from `user` — the kernel answers as swipl" begin
    f, names = _wk_program([
        "put_attr(X,user,log(a)), put_attr(X,b_mod_absent,1), catch(X = 1, E, true), log(L), R = L/E",
        "put_attr(X,user,log(a)), put_attr(X,b_mod_absent,1), (X = 1 -> R = yes ; log(R))",
        "put_attr(X,user,log(a)), put_attr(X,b_mod_absent,log(b)), (X = 1 -> log(R) ; R = no)"
    ])
    expected = [
        "ok",
        "t0",                                                # no solution
        _wk_line("t1", _wk_list(_ec("-", _ea("a"), _ei(1)))),
        _wk_line("t2", _wk_list(_ec("-", _ea("a"), _ei(1)), _ec("-", _ea("b"), _ei(1))))
    ]
    @test kernel_lines(f, names) == expected
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "AV3 HK14: swipl's answer not re-checked — `swipl` is not on PATH here."
        @test true
    else
        @test swipl_lines(f, names) == expected             # the transcription is swipl's own answer
    end
end

# hk11 (rows.tsv): swipl answers outer(2) — catch/3's catcher unification wakes the hook (`no`), which fails
# the catcher's match. findCatcher's wakeup (`foreignWakeup`) runs it since AV4.
# D-0083 (AV4): until AV4 this asserted the refusal — `err isa LK.NotPortedError && err.step == "AV4"`.
@testset "findCatcher: the catcher's wakeup runs and decides the match — AV4 (hk11)" begin
    f, names = _wk_program([
        "put_attr(X,user,no), catch(catch(throw(2), X, R = inner), E, R = outer(E))"
    ])
    @test kernel_lines(f, names) == ["ok", _wk_line("t0", _ec("outer", _ei(2)))]   # swipl: outer(2)
    # a plain catcher is unaffected
    f, names = _wk_program(["catch(throw(2), Y, R = caught(Y))"])
    @test kernel_lines(f, names) == ["ok", _wk_line("t0", _ec("caught", _ei(2)))]
end

# hk10 / hk13 (rows.tsv): swipl answers not_unifiable / boom — `\=/2` unifies in can_unify and runs the hooks
# (`foreignWakeup`, since AV4). pl_not_unify2_va must send an attributed variable to the
# full check (pl-prims.c:468-469, `if ( isAttVar(w1) || isAttVar(w2) ) goto full_check;`) — see the
# report, "pl_not_unify2_va".
@testset "\\=/2 with an attributed variable: the full check runs the hooks — AV4 (hk10, hk13)" begin
    # D-0083 (AV4): until AV4 this asserted the refusal — `err isa LK.NotPortedError && err.step == "AV4"`
    # for each of the three goals; swipl 10.1.19's answers below.
    f, names = _wk_program([
        "put_attr(X,user,no), (X \\= 2 -> R = not_unifiable ; R = unifiable)",           # hk10
        "put_attr(X,user,yes), (X \\= 2 -> R = not_unifiable ; R = unifiable)",          # hk10y: a hook that succeeds
        "put_attr(X,user,throw(boom)), catch(X \\= 2, R, true)"                          # hk13
    ])
    @test kernel_lines(f, names) == [
        "ok", _wk_line("t0", _ea("not_unifiable")), _wk_line("t1", _ea("unifiable")),
        _wk_line("t2", _ea("boom"))
    ]
    # the rows without an attributed variable: unchanged
    f, names = _wk_program([
        "(X \\= 2 -> R = yes ; R = no)",
        "(f(X) \\= f(2) -> R = yes ; R = no)",
        "(a \\= b -> R = yes ; R = no)"
    ])
    @test kernel_lines(f, names) ==
        [
        "ok",
        _wk_line("t0", _ea("no")),
        _wk_line("t1", _ea("no")),
        _wk_line("t2", _ea("yes"))
    ]
end

# FIXED (found by AV4's run, evidence/av/av4_run.md Part 2): an attributed variable that is a direct ARGUMENT of a
# sub-goal of a control construct called by call/1 (a goal clause, `islocal`) is an argvar whose cell is a
# REFERENCE to it (pl-comp.c:1116-1119, :3178-3179 `*k = makeRefG(arg)`); in GOAL position it is not callable
# (:901, :3557-3558: type_error(callable, Goal)). `localGoal`/`_local_subgoal` (src/pl-comp.jl) had no DU_ATTVAR
# case: every row below threw (BoundsError, or "atom word … has no recorded symbol") on 3a4072d. Answers: swipl
# 10.1.19 under this file's fixture (re-checked by `_wk_check_rows`).
const _WK_LOCAL = [
    (
        "lg01",
        "put_attr(X,user,throw(inner)), catch((X = 1, true), E, true), R = E",
        _ea("inner")
    ),
    ("lg02", "put_attr(X,user,yes), catch((X = 1, true), E, true), R = X", _ei(1)),
    ("lg03", "put_attr(X,user,no), catch((X = 1, true), E, true), R = X", nothing),
    ("lg04", "put_attr(X,a,1), G = (Y = X, true), call(G), get_attr(Y,a,R)", _ei(1)),
    (
        "lg05",
        "put_attr(X,a,1), catch(call((X,true)), E, true), R = E",
        _ec(
            "error",
            _ec("type_error", _ea("callable"), _ec(",", "V0", _ea("true"))),
            _ctx(_sys(_pi("call", 1)), "V1")
        )
    ),
    (
        "lg06",
        "put_attr(X,user,log(h)), call((X = 1, true)), log(R)",
        _wk_list(_ec("-", _ea("h"), _ei(1)))
    ),
    (
        "lg07",
        "put_attr(X,a,1), call(((var(X) -> A = v ; A = nv), (nonvar(X) -> B = nv ; B = v), (attvar(X) -> C = av ; C = nav))), R = A/B/C",
        _ec("/", _ec("/", _ea("v"), _ea("v")), _ea("av"))
    )
]

@testset "an attributed variable as a sub-goal argument of a control construct (call/1, catch/3): an argvar — FIXED" begin
    @test length(_WK_LOCAL) == 7
    _wk_check_rows(_WK_LOCAL, "LOCAL ROWS")
end

# ── AV4: foreignWakeup (pl-wam.c) at can_unify (\=/2) and findCatcher (catch/3's catcher) ─────────────
# Rows transcribed from evidence/av/rows.tsv (hk10, hk11, hk13, hk18, hk19 there and above) and probed on
# swipl 10.1.19 (2026-10-26, ~/code/lk-av4-probes/av4.pl); `_wk_check_rows` re-checks each live. ex04/ex05
# need freeze/2 (AV7): ex04u/ex05u are their shape with a `user` hook that throws (the same wakeup, the
# same ball). hk05: a module made by the hook call inherits from `user` (MOD1), so `nomod:attr_unify_hook/2`
# is user's, whose clauses do not match `1`: false. hk05b's answer names `'$attvar':uhook/3` (R2);
# hk22/hk23 need freeze/2 (AV7).
const _WK_AV4_ROWS = [
    (
        "hk10y",
        "put_attr(X,user,yes), (X \\= 2 -> R = not_unifiable ; R = unifiable)",
        _ea("unifiable")
    ),
    (
        "hk11y",
        "put_attr(X,user,yes), catch(catch(throw(2), X, R = inner), E, R = outer(E))",
        _ea("inner")
    ),
    ("hk11t",
        "put_attr(X,user,throw(boom)), catch(catch(throw(2), X, R = inner), E, R = outer(E))",
        _ec("outer", _ea("boom"))),
    # the hook runs twice: in findCatcher's foreignWakeup, then at b_throw_resume's unification (the VM)
    ("hk11l", "put_attr(X,user,log(c)), catch(throw(2), X, true), log(R)",
        _wk_list(_ec("-", _ea("c"), _ei(2)), _ec("-", _ea("c"), _ei(2)))),
    # \= leaves no binding: the hook saw 2, X is still attributed
    ("hk13l",
        "put_attr(X,user,log(n)), (X \\= 2 -> true ; true), log(L), (attvar(X) -> R = L/attvar ; R = L/bound)",
        _ec("/", _wk_list(_ec("-", _ea("n"), _ei(2))), _ea("attvar"))),
    (
        "hk18",
        "put_attr(X,user,no), (?=(X,2) -> R = decided ; R = undecided)",
        _ea("undecided")
    ),
    ("hk19c", "put_attr(X,user,log(u)), unifiable(f(X), f(2), U), X = 3, log(L), R = U/L",
        _ec("/", _wk_list(_ec("=", _ei(3), _ei(2))), _wk_list(_ec("-", _ea("u"), _ei(3))))),
    ("hk05", "put_attr(X,nomod,1), catch(X = 2, R, true)", nothing),
    (
        "ex04u",
        "put_attr(X,user,throw(inner)), catch((X = 1, R = not_reached), R, true)",
        _ea("inner")
    ),
    ("ex05u",
        "put_attr(X,user,throw(inner)), catch(catch(X = 1, outer, R = wrong), E, R = caught(E))",
        _ec("caught", _ea("inner"))),
    # the hook throws inside findCatcher's foreignWakeup: `ex2`, raised as the new ball
    ("ex05c",
        "put_attr(X,user,throw(inner)), catch(catch(throw(b), X, R = wrong), E, R = caught(E))",
        _ec("caught", _ea("inner"))),
    # fw_nohook: `a` has no hook of its own; it inherits from `user` (MOD1), whose attr_unify_hook/2 (this file's
    # fixture, `_wk_program`) has no clause for `1`: the wakeup fails, `X \= 2` succeeds, E stays unbound —
    # swipl 10.1.19 through this driver. A bare toplevel (no user:attr_unify_hook/2) raises existence_error.
    # D-0083 (AV4 run 2): the row was `…, E = error(R, _)` expecting
    # `existence_error(procedure, a:attr_unify_hook/2)` — taken outside the driver (evidence/av/av4_run.md part 2).
    ("fw_nohook", "put_attr(X,a,1), catch(X \\= 2, E, true), R = E", "V0"),
    # fw_tail / fw_tailc: a wakeup REGISTERED WHILE foreignWakeup's query runs. X's attribute is the attributed A,
    # so the head unification of each attr_unify_hook/2 clause binds A (`no`, then `yes`) inside the query that runs
    # X's hook; A's own hook must wake at once (the body's I_ENTER, the fact's exit): a-no, then a-yes. That needs
    # foreignWakeup's `setVar(tail)` (src/pl-wam.jl:425): with the tail left set (mutant AV4-F4) registerWakeup
    # appends A's wakeup through the stale tail to the list being run, the head stays empty, nothing wakes — A's
    # hook runs only when '$wakeup' walks that list's rest, once, for `yes`: [a-yes]. fw_tailc: catch/3's catcher
    # (findCatcher's foreignWakeup), then the VM's own wakeup at the resume's unification (hk11l); the cut keeps
    # the hook's remaining clauses (throw(_)) out. swipl 10.1.19: [a-no,a-yes] and [a-no,a-yes,a-no,a-yes].
    ("fw_tail",
        "put_attr(A,user,log(a)), put_attr(X,user,A), (X \\= 2 -> true ; true), log(R)",
        _wk_list(_ec("-", _ea("a"), _ea("no")), _ec("-", _ea("a"), _ea("yes")))),
    ("fw_tailc",
        "put_attr(A,user,log(a)), put_attr(X,user,A), catch(throw(2), X, true), !, log(R)",
        _wk_list(
            _ec("-", _ea("a"), _ea("no")), _ec("-", _ea("a"), _ea("yes")),
            _ec("-", _ea("a"), _ea("no")), _ec("-", _ea("a"), _ea("yes"))
        ))
]

@testset "AV4: foreignWakeup at \\\\=/2 and catch/3's catcher — rows, re-checked on swipl" begin
    _wk_check_rows(_WK_AV4_ROWS, "AV4 rows")
end

# ── AV6: copy and the walkers — copy_term/2 (COPY_ATTRS), records (findall, the ball), assert, term_attvars/2,
# `$term_attvar_variables/2`, free_variables' canBind (bagof) ─────────────────────────────────────────────────
# Rows from evidence/av/rows.tsv (ct05, ct06, ta01-ta03, bg01, bg03b, bg03u, bg04, bg05, bg06u, ex02, ex03) and
# the AV6 rows beside them, probed on swipl 10.1.19 (2026-10-27) through THIS file's driver and fixture;
# `_wk_check_rows` re-checks each live. Under this fixture `a` inherits user's attr_unify_hook/2, which has no
# clause for `1`: bg03b/cb01 (bagof's witness unification) and bg05 (findall's inner X = 1) FAIL the wakeup
# where rows.tsv's bare fixture raises existence_error. bg02 (freeze/2: AV7) is bg02a's shape on put_attr.
# ct01-ct04 (copy_term/3, attribute_goals//1) wait for R2 (design.md Q3 (a)). bg03b/bg03u/cb01/cb02 generate
# with `X = A` where rows.tsv has `member(X, [A])`: the kernel has no member/2 before R2 (swipl autoloads
# library(lists)); the witness is the same free attributed variable, swipl's answers are the same.
const _WK_AV6_ROWS = [
    ("ct05", "put_attr(X,a,1), copy_term(X, C), get_attr(C, a, R)", _ei(1)),
    ("ct05s",
        "put_attr(X,a,1), copy_term(f(X,X), f(A,B)), (A == B, attvar(A) -> R = shared ; R = no)",
        _ea("shared")),
    (
        "ct06",
        "put_attr(X,a,1), copy_term_nat(X, C), (attvar(C) -> R = attvar ; R = plain)",
        _ea("plain")
    ),
    # AV6 mutant-killing rows (swipl 10.1.19, probed 2026-10-27 as the goals read): ct05f can_share, ct05o exit restore,
    # ct05u unshare_attvar, ct05v attribute marking, ct06s/ct06v/ct06o copy_term_nat's shared attvar (VAR_MARK) and its restore
    (
        "ct05f",
        "put_attr(X,a,1), copy_term(f(X), f(C)), (C == X -> R = same ; R = copy)",
        _ea("copy")
    ),
    (
        "ct05o",
        "put_attr(X,a,1), copy_term(f(X,X), _), (get_attr(X,a,V) -> R = V ; R = no)",
        _ei(1)
    ),
    (
        "ct05u",
        "put_attr(X,a,1), copy_term(X,C), put_attr(C,a,2), (get_attr(X,a,V) -> R = V ; R = no)",
        _ei(1)
    ),
    ("ct05v",
        "put_attr(X,a,Y), copy_term(f(X,Y), f(C,D)), get_attr(C,a,A), (A == D -> R = same ; R = other)",
        _ea("same")),
    ("ct06s",
        "put_attr(X,a,1), copy_term_nat(f(X,X), f(A,B)), (A == B, var(A), \\+ attvar(A), get_attr(X,a,1) -> R = ok ; R = no)",
        _ea("ok")),
    ("ct06v",
        "put_attr(X,a,1), copy_term_nat(f(X,X), f(A,_)), copy_term(g(A,A), g(C,_)), (C \\== A -> R = fresh ; R = stale)",
        _ea("fresh")),
    (
        "ct06o",
        "put_attr(X,a,1), copy_term_nat(X, _), (get_attr(X,a,1) -> R = ok ; R = no)",
        _ea("ok")
    ),
    # ct06d: cp_unmark clears the copy marks in X's word — del_attrs/1 trails X's cell, and TrailAssignment
    # asserts it carries no MARK/FIRST (src/pl-wam.jl:172, upstream's assert); ct06x: the copy's variable A
    # keeps no VAR_MARK after copy_term_nat (exitCyclicCopy), so a later copy through a reference to A's
    # cell gives a fresh variable (term_variables/2 leaves A in the copy's cell, unlike ct06v's head unification)
    (
        "ct06d",
        "put_attr(X,a,1), copy_term_nat(X, _), del_attrs(X), (attvar(X) -> R = attvar ; R = plain)",
        _ea("plain")
    ),
    ("ct06x",
        "put_attr(X,a,1), copy_term_nat(f(X,X), C), term_variables(C, [A]), copy_term(g(A), g(D)), (D \\== A -> R = fresh ; R = stale)",
        _ea("fresh")),
    ("dt02",
        "put_attr(X,a,Y), duplicate_term(f(X,Y), f(C,D)), get_attr(C,a,A), (A == D -> R = same ; R = other)",
        _ea("same")),
    (
        "bg01o",
        "put_attr(X,a,1), findall(X, true, _), (get_attr(X,a,V) -> R = V ; R = no_attr)",
        _ei(1)
    ),
    ("ta01",
        "put_attr(X,a,1), term_attvars(f(X,Y,X), L), length(L, N), (L = [Z], Z == X -> R = N/x ; R = N/other), Y = Y",
        _ec("/", _ei(1), _ea("x"))),
    ("ta02", "term_attvars(f(_,_), R)", "nil"),
    # TV_ATTS: the walk goes into X's attribute and finds the attributed Y
    ("ta03", "put_attr(X,a,Y), put_attr(Y,b,1), term_attvars(X, L), length(L, R)", _ei(2)),
    # TV_ATTVAR: a plain variable inside an attribute is not listed
    ("ta04", "put_attr(X,a,g(Y)), term_attvars(X, L), length(L, R)", _ei(1)),
    # `$term_attvar_variables/2` (TV_ATTS only): X, then its attribute's Y, then Z
    ("tv01",
        "put_attr(X,a,f(Y)), '\$term_attvar_variables'(g(X,Z), L), length(L, N), (L = [P,Q,S], P == X, Q == Y, S == Z -> R = N/order ; R = N/other)",
        _ec("/", _ei(3), _ea("order"))),
    (
        "bg01",
        "put_attr(X,a,1), findall(X, true, [Y]), (get_attr(Y,a,V) -> R = V ; R = no_attr)",
        _ei(1)
    ),
    # bg01c: a root attvar's cell is PL_REC_ALLOCVAR's, so X inside its own attribute is the same variable
    ("bg01c",
        "put_attr(X,a,f(X)), findall(X, true, [Y]), get_attr(Y,a,f(Z)), (Z == Y -> R = same ; R = other)",
        _ea("same")),
    ("bg02a",
        "put_attr(X,a,1), findall(f(X,X), true, [f(A,B)]), (A == B, get_attr(A,a,1) -> R = shared ; R = no)",
        _ea("shared")),
    (
        "bg03b",
        "put_attr(A,a,1), catch(bagof(X, X = A, L), E, true), R = L/E",
        nothing
    ),
    ("bg03u", "put_attr(A,user,log(w)), bagof(X, X = A, [_]), log(R)",
        _wk_list(_ec("-", _ea("w"), _ea("attvar")))),
    # canBind in free_variables_loop: the attributed X is a free variable of bagof's goal, so it is a witness
    # whose unification with its copy wakes the hook (fails here); as a non-variable, bagof is findall: yes(1)
    # (swipl 10.1.19: `findall(Y, Y = X, L)` under the same put_attr gives yes(1))
    (
        "cb01",
        "put_attr(X,a,1), (bagof(Y, Y = X, L) -> length(L, N), R = yes(N) ; R = no)",
        _ea("no")
    ),
    ("cb02",
        "put_attr(X,user,yes), bagof(Y, Y = X, [Z]), (Z == X -> R = same ; R = other)",
        _ea("same")),
    ("bg04",
        "put_attr(X,a,1), assertz(q_av(X)), q_av(Y), (attvar(Y) -> R = attvar ; R = plain), retractall(q_av(_))",
        _ea("plain")),
    (
        "bg05",
        "put_attr(X,a,1), catch(findall(Y, (Y = X, X = 1), L), E, L = E), R = L",
        "nil"
    ),
    (
        "bg06u",
        "put_attr(A,user,log(c)), copy_term(A, C), C = 1, log(R)",
        _wk_list(_ec("-", _ea("c"), _ei(1)))
    ),
    ("ex02",
        "put_attr(X,a,1), catch(throw(f(X)), f(Y), true), (get_attr(Y,a,V) -> R = attr(V) ; R = no_attr)",
        _ec("attr", _ei(1))),
    (
        "ex03",
        "put_attr(X,a,1), catch(throw(f(X)), f(Y), true), (Y == X -> R = same ; R = copy)",
        _ea("copy")
    ),
    # fb7: throw/1 refuses an attributed ball as a variable (PL_is_variable), so the ball is never the attvar.
    # fb7c/fb7a: the scc exits with a choice point; throw(a) unwinds its frame, dbg_discardChoicesAfter discards
    # the choice, the cleanup's inner throw(b) rewrites the exception bin and its catch clears it — only the
    # restore after the discard (`*valTermRef(exception_bin) = w`, pl-wam.jl) puts the outer ball back (FB7).
    ("fb7",
        "put_attr(X,a,1), catch(throw(X),B,true), (var(B) -> R = var ; B = error(F,_), R = nonvar(F))",
        _ec("nonvar", _ea("instantiation_error"))),
    ("fb7c",
        "catch((setup_call_cleanup(true, (true;true), catch(throw(b),_,true)), throw(a)), E, true), R = E",
        _ea("a")),
    ("fb7a",
        "put_attr(X,a,1), catch((setup_call_cleanup(true, (true;true), catch(throw(b),_,true)), throw(f(X))), E, true), E = f(Y), (get_attr(Y,a,V) -> R = V ; R = no)",
        _ei(1))
]

@testset "AV6: copy_term/2, findall, the ball, assert, term_attvars/2 and bagof's free variables — rows, re-checked on swipl" begin
    @test length(_WK_AV6_ROWS) == 34
    _wk_check_rows(_WK_AV6_ROWS, "AV6 rows")
end

# AV7 — freeze/2 (pl-attvar.c `$freeze`/2, boot/attvar.pl freeze/2 and the `freeze` clause of uhook/3). The rows
# fz01-fz15, hk22, hk23 of evidence/av/rows.tsv (swipl 10.1.18; goals verbatim), answers re-checked live by
# `_wk_check_rows` (swipl 10.1.19). The fz rows' fixture there is `none`; the hooks fixture only adds `user`'s
# attr_unify_hook/2 and log/1, which a `freeze` attribute never reaches. The frozen/2 rows (fz02, fz06, fz10,
# fz11, fz13, fz14; frozen/2 is boot/attvar.pl's) are their own testset at the end: each has a COMPANION here
# (`<id>g`) that reads the same state through get_attr/3, attvar/1 or term_attvars/2.
const _WK_AV7 = [
    ("fz01", "freeze(X, R = done), X = 1", _ea("done")),
    ("fz03", "freeze(1, R = done)", _ea("done")),
    ("fz04", "freeze(X, fail), (X = 1 -> R = yes ; R = no)", _ea("no")),
    (
        "fz05",
        "freeze(X, assertz(hooklog(a, 1))), freeze(X, assertz(hooklog(b, 2))), X = 1, log(R)",
        _wk_list(_ec("-", _ea("a"), _ei(1)), _ec("-", _ea("b"), _ei(2)))
    ),
    (
        "fz07",
        "freeze(X, assertz(hooklog(x,1))), freeze(Y, assertz(hooklog(y,1))), X = Y, log(L1), X = 1, log(L2), R = L1/L2",
        _ec("/", "nil", _wk_list(_ec("-", _ea("x"), _ei(1)), _ec("-", _ea("y"), _ei(1))))
    ),
    ("fz08", "freeze(X, throw(e)), catch(X = 1, R, true)", _ea("e")),
    ("fz09", "catch(freeze(_, _), R, true)", "V0"),
    (
        "fz12",
        "freeze(X, true), get_attrs(X, R)",
        _ec("att", _ea("freeze"), _ec(":", _ea("user"), _ea("true")), "nil")
    ),
    (
        "fz15",
        "freeze(X, R = 1), freeze(Y, R = 2), (X = Y, X = 1 -> true ; R = failed)",
        _ea("failed")
    ),
    (
        "hk22",
        "put_attr(X,user,log(u)), freeze(X, assertz(hooklog(fz, 1))), X = 1, log(R)",
        _wk_list(_ec("-", _ea("u"), _ei(1)), _ec("-", _ea("fz"), _ei(1)))
    ),
    (
        "hk23",
        "freeze(X, assertz(hooklog(fz, 1))), put_attr(X,user,log(u)), X = 1, log(R)",
        _wk_list(_ec("-", _ea("fz"), _ei(1)), _ec("-", _ea("u"), _ei(1)))
    ),
    # the companions of the frozen/2 rows, and fz05g: two goals on one variable are joined by '$and'/2
    ("fz02g", "freeze(X,true), get_attr(X,freeze,R)", _ec(":", _ea("user"), _ea("true"))),
    (
        "fz06g",
        "freeze(X,true), X = Y, get_attr(Y,freeze,R)",
        _ec(":", _ea("user"), _ea("true"))
    ),
    (
        "fz10g",
        "freeze(X,true), copy_term(X,Y), get_attr(Y,freeze,R)",
        _ec(":", _ea("user"), _ea("true"))
    ),
    (
        "fz11g",
        "freeze(X,true), copy_term_nat(X,Y), (attvar(Y) -> R = attvar ; R = plain)",
        _ea("plain")
    ),
    (
        "fz13g",
        "freeze(X,(a,!,b)), get_attr(X,freeze,R)",
        _ec(":", _ea("user"), _ec(",", _ea("a"), _ec(",", _ea("!"), _ea("b"))))
    ),
    ("fz14g", "term_attvars(f(_), R)", "nil"),
    (
        "fz05g",
        "freeze(X,true), freeze(X,fail), get_attr(X,freeze,R)",
        _ec(
            "\$and", _ec(":", _ea("user"), _ea("true")), _ec(":", _ea("user"), _ea("fail"))
        )
    ),
    # fz16/fz17: `'$freeze'/2` called directly with an unbound goal on an attributed variable stores upstream's `*goal`
    # (word 0): a FRESH variable, not the caller's (the `$and` branch and the append branch; mutant AV7-F6)
    (
        "fz16",
        "'\$freeze'(X,true), '\$freeze'(X,G), get_attr(X,freeze,'\$and'(_,A)), (A == G -> R = same ; R = fresh)",
        _ea("fresh")
    ),
    (
        "fz17",
        "put_attr(X,user,u), '\$freeze'(X,G), get_attr(X,freeze,A), (A == G -> R = same ; R = fresh)",
        _ea("fresh")
    ),
    # fz18: a failing frozen goal does NOT fall through to uhook/3's general clause (the freeze clause's cut, mutant
    # AV7-U2). fz04/fz15 cannot show it: the fixture's user:attr_unify_hook/2 is visible from module `freeze` (default
    # import `user`), so the general clause fails as the freeze clause did; a `freeze:attr_unify_hook/2` that succeeds
    # would answer `yes` (swipl 10.1.19 with the cut removed: `yes`; as it is: `no`)
    (
        "fz18",
        "assertz(freeze:attr_unify_hook(_, _)), freeze(X, fail), (X = 1 -> R = yes ; R = no), retractall(freeze:attr_unify_hook(_, _))",
        _ea("no")
    )
]

@testset "AV7: freeze/2 — rows fz*, hk22/hk23, re-checked on swipl" begin
    @test length(_WK_AV7) == 21
    _wk_check_rows(_WK_AV7, "AV7 rows")
end

# AV8 — when/2's C half (pl-attvar.c `'$eval_when_condition'/2`, `'$suspend'/3`; when/2 itself is
# autoloaded from library/when.pl since WHEN2 removed the boot stand-in `_boot_when!`). Rows wh05, wh06, wh07, wh10 of evidence/av/rows.tsv (goals verbatim) and the probe rows
# we01-we20, su01-su08 of lk-channel evidence/AV8/swipl_probe_rows.pl (swipl 10.1.19; we21 probed separately); answers re-checked live by
# `_wk_check_rows`. The other wh rows suspend a goal (trigger/2, library/when.pl) and wait for R2.
_wk_ugoal(g::String) = _ec(":", _ea("user"), _ea(g))
const _WK_AV8 = [
    ("we01", "'\$eval_when_condition'(nonvar(a), R)", _ea("true")),
    (
        "we02",
        "'\$eval_when_condition'(nonvar(X), R0), R0 = nonvar(Y), (X == Y -> R = R0 ; R = other)",
        _ec("nonvar", "V0")
    ),
    ("we03", "'\$eval_when_condition'(ground(f(a)), R)", _ea("true")),
    (
        "we04",
        "'\$eval_when_condition'((nonvar(X);nonvar(Y)), R)",
        _ec("or", _wk_list(_ec("nonvar", "V0"), _ec("nonvar", "V1")))
    ),
    (
        "we05",
        "'\$eval_when_condition'(((nonvar(X);nonvar(Y));nonvar(Z)), R0), (R0 = or([A,B,C]), A == nonvar(X), B == nonvar(Y), C == nonvar(Z) -> R = xyz ; R = R0)",
        _ea("xyz")
    ),
    (
        "we06",
        "'\$eval_when_condition'((nonvar(X);(nonvar(Y);nonvar(Z))), R0), (R0 = or([A,B,C]), A == nonvar(Y), B == nonvar(Z), C == nonvar(X) -> R = yzx ; R = R0)",
        _ea("yzx")
    ),
    ("we07", "'\$eval_when_condition'((nonvar(a);nonvar(_)), R)", _ea("true")),
    ("we08", "'\$eval_when_condition'((nonvar(_);nonvar(a)), R)", _ea("true")),
    (
        "we09",
        "'\$eval_when_condition'((nonvar(X),nonvar(a)), R0), (R0 == nonvar(X) -> R = c1 ; R = R0)",
        _ea("c1")
    ),
    (
        "we10",
        "'\$eval_when_condition'(?=(X,Y), R0), (R0 == ?=(X,Y) -> R = same ; R = R0)",
        _ea("same")
    ),
    (
        "we11",
        "catch('\$eval_when_condition'(foo, _), error(R, _), true)",
        _ec("domain_error", _ea("when_condition"), _ea("foo"))
    ),
    (
        "we12",
        "catch('\$eval_when_condition'(1, _), error(R, _), true)",
        _ec("domain_error", _ea("when_condition"), _ei(1))
    ),
    # we13: an attributed variable is not isVar: E_DOMAIN_ERROR, which PL_error turns into instantiation_error
    (
        "we13",
        "put_attr(X,a,1), catch('\$eval_when_condition'(X, _), error(E, _), true), E =.. [R|_]",
        _ea("instantiation_error")
    ),
    # we21: nested, the attributed variable is not isVar either: the domain error stays on the whole condition (swipl 10.1.19)
    (
        "we21",
        "put_attr(X,a,1), catch('\$eval_when_condition'((nonvar(a), X), _), error(E, _), true), E =.. [R|_]",
        _ea("domain_error")
    ),
    (
        "we14",
        "X = (X, nonvar(_)), catch('\$eval_when_condition'(X, _), error(type_error(R, _), _), true)",
        _ea("acyclic_term")
    ),
    (
        "we15",
        "catch('\$eval_when_condition'((nonvar(a), foo), _), error(R, _), true)",
        _ec(
            "domain_error",
            _ea("when_condition"),
            _ec(",", _ec("nonvar", _ea("a")), _ea("foo"))
        )
    ),
    (
        "we16",
        "catch('\$eval_when_condition'((nonvar(a), _), _), error(R, _), true)",
        _ea("instantiation_error")
    ),
    (
        "we17",
        "'\$eval_when_condition'((ground(f(X)), nonvar(Y)), R0), (R0 = (ground(A), nonvar(B)), A == f(X), B == Y -> R = both ; R = R0)",
        _ea("both")
    ),
    (
        "we18",
        "'\$eval_when_condition'((nonvar(X);nonvar(Y);nonvar(Z)), R0), (R0 = or(L), length(L, N) -> R = N ; R = R0)",
        _ei(3)
    ),
    (
        "we19",
        "catch('\$eval_when_condition'((nonvar(_);foo), _), error(E, _), true), E =.. [R|_]",
        _ea("domain_error")
    ),
    ("we20", "catch('\$eval_when_condition'((nonvar(a);foo), R), _, R = err)", _ea("true")),
    ("su01", "'\$suspend'(X, when, g), get_attr(X, when, R)", _ec("call", _wk_ugoal("g"))),
    (
        "su02",
        "'\$suspend'(X, when, g), '\$suspend'(X, when, h), get_attr(X, when, R)",
        _ec("call", _ec(",", _wk_ugoal("g"), _wk_ugoal("h")))
    ),
    (
        "su03",
        "put_attr(X, a, 1), '\$suspend'(X, when, m:g), get_attr(X, when, R)",
        _ec("call", _ec(":", _ea("m"), _ea("g")))
    ),
    (
        "su04",
        "put_attr(X, when, foo), ('\$suspend'(X, when, g) -> R = yes ; R = no)",
        _ea("no")
    ),
    (
        "su05",
        "catch('\$suspend'(a, when, g), error(R, _), true)",
        _ec("uninstantiation_error", _ea("a"))
    ),
    (
        "su06",
        "catch('\$suspend'(_, 1, g), error(R, _), true)",
        _ec("type_error", _ea("atom"), _ei(1))
    ),
    (
        "su07",
        "put_attr(X, when, call(g)), ( '\$suspend'(X, when, h), fail ; get_attr(X, when, R) )",
        _ec("call", _ea("g"))
    ),
    (
        "su08",
        "put_attr(X, a, 1), '\$suspend'(X, when, g), get_attrs(X, R)",
        _ec(
            "att",
            _ea("a"),
            _ei(1),
            _ec("att", _ea("when"), _ec("call", _wk_ugoal("g")), "nil")
        )
    ),
    (
        "wh05",
        "catch(when(foo(_), true), R, true)",
        _ec(
            "error",
            _ec("domain_error", _ea("when_condition"), _ec("foo", "V0")),
            _ctx(_sys(_pi("\$eval_when_condition", 2)), "V1")
        )
    ),
    (
        "wh06",
        "catch(when(_, true), R, true)",
        _ec(
            "error",
            _ea("instantiation_error"),
            _ctx(_sys(_pi("\$eval_when_condition", 2)), "V0")
        )
    ),
    ("wh07", "when(nonvar(a), R = ok)", _ea("ok")),
    (
        "wh10",
        "'\$eval_when_condition'((nonvar(a), ground(X)), R0), R0 = ground(Y), (X == Y -> R = R0 ; R = other)",
        _ec("ground", "V0")
    )
]

@testset "AV8: when/2's C half — '\$eval_when_condition'/2, '\$suspend'/3, rows we*, su*, wh05-wh07, wh10, re-checked on swipl" begin
    @test length(_WK_AV8) == 33
    _wk_check_rows(_WK_AV8, "AV8 rows")
end

# WHEN2 — when/2 is autoloaded from library/when.pl (the AV8 boot stand-in `_boot_when!` is removed). The four rows run in ONE
# program, in order, on a fresh database each side: wm01 BEFORE any when/2 call, the others after wm02 (module `when` exists).
# Answers = swipl 10.1.19's, queried one goal per process (`swipl -q -f none -g 'GOAL, print(R), nl' -t halt`):
#   wm01 ( current_module(when) -> R = yes ; R = no )                                        -> no
#   wm02 when(nonvar(a), true), ( current_module(when) -> R = yes ; R = no )                  -> yes
#   wm03 when(nonvar(a), true), findall(M, predicate_property(user:when(_,_), imported_from(M)), R) -> [when]
#   wm04 when(nonvar(X), Y = done), ( var(Y) -> R0 = pending ; R0 = early ), X = a, R = R0/Y  -> pending/done
# The kernel with the stand-in (audit D-0446): current_module(when) failed after a when/2 call (wm02 no), imported_from gave system
# (wm03 [system]), a pending condition raised existence_error(procedure, system:trigger/2) (wm04).
const _WK_AV8W = [
    ("wm01", "( current_module(when) -> R = yes ; R = no )", _ea("no")),
    (
        "wm02",
        "when(nonvar(a), true), ( current_module(when) -> R = yes ; R = no )",
        _ea("yes")
    ),
    (
        "wm03",
        "when(nonvar(a), true), findall(M, predicate_property(user:when(_,_), imported_from(M)), R)",
        _wk_list(_ea("when"))
    ),
    (
        "wm04",
        "when(nonvar(X), Y = done), ( var(Y) -> R0 = pending ; R0 = early ), X = a, R = R0/Y",
        _ec("/", _ea("pending"), _ea("done"))
    )
]

@testset "WHEN2: when/2 is autoloaded from library/when.pl — current_module(when), imported_from, a pending goal, re-checked on swipl" begin
    @test length(_WK_AV8W) == 4
    _wk_check_rows(_WK_AV8W, "AV8W rows")
end

# AV9 — deterministic/1 (pl-prims.c) and call_residue_vars/2 (pl-attvar.c O_CALL_RESIDUE's C half; the
# predicate itself boot/attvar.pl's, booted since LB4 b2; a boot stand-in before). Rows dt01-dt10, cr01-cr07, cr09-cr15 of
# lk-channel evidence/AV9/swipl_probe_rows.pl (swipl 10.1.19; cr08 dropped: module `a` has no hook; cr11 a known
# difference, below), the probe's t1..t10/nd as `av9_t1..av9_t10`/`av9_nd`; dt11-dt14, cr07b, cr16-cr27,
# cr29-cr35, cr38, cr39 added for AV9's mutants (each line's branch), re-probed on swipl 10.1.19 under this harness
# (2026-10-28). Answers re-checked live by `_wk_check_rows`. A goal handed to call_residue_vars/2 is built
# BEFORE its choice point (cr29 makes its compound inside with functor/3; a literal f(1) would not count).
const _WK_AV9_FIXTURE = raw"""
av9_t1(D) :- true, deterministic(D).
av9_t2(D) :- av9_member(_, [a,b]), deterministic(D).
av9_t3(D) :- av9_member(_, [a,b]), !, deterministic(D).
av9_t4(D) :- catch(av9_member(_, [a,b]), _, true), deterministic(D).
av9_t5(D) :- (true ; true), deterministic(D).
av9_t6(D) :- av9_nd, deterministic(D).
av9_t7(D) :- deterministic(D), av9_member(_, [a,b]).
av9_t8(D) :- deterministic(D).
av9_t8(x).
av9_t9(D) :- catch(true, _, true), deterministic(D).
av9_t10(D) :- av9_once(av9_member(_, [a,b])), deterministic(D).
av9_t11(D) :- call_residue_vars(true, _), deterministic(D).
av9_t12(D) :- call_residue_vars(av9_member(_, [a,b]), _), deterministic(D).
av9_t13(D) :- catch(deterministic(D), _, true).
av9_t14(D) :- catch(catch(deterministic(D), _, true), _, true).
av9_nd.
av9_nd.
av9_once(G) :- call(G), !.
av9_member(X, [Y|Ys]) :- av9_member_(Ys, X, Y).
av9_member_(_, X, X).
av9_member_([Y|Ys], X, _) :- av9_member_(Ys, X, Y).
"""
const _WK_AV9 = [
    ("dt01", "av9_once(av9_t1(R))", _ea("true")),
    ("dt02", "av9_once(av9_t2(R))", _ea("false")),
    ("dt03", "av9_once(av9_t3(R))", _ea("true")),
    ("dt04", "av9_once(av9_t4(R))", _ea("false")),
    ("dt05", "av9_once(av9_t5(R))", _ea("false")),
    ("dt06", "av9_once(av9_t6(R))", _ea("false")),
    ("dt07", "av9_once(av9_t7(R))", _ea("true")),
    ("dt08", "av9_once(av9_t8(R))", _ea("true")),          # its own CHP_CLAUSE (the second clause)
    ("dt09", "av9_once(av9_t9(R))", _ea("true")),          # catch/3's CHP_CATCH is skipped
    ("dt10", "av9_once(av9_t10(R))", _ea("true")),
    # deterministic/1 inside catch/3: the CHP_CATCH above the clause's frame is skipped (swipl 10.1.19: true), also nested
    ("dt15", "av9_once(av9_t13(R))", _ea("true")),
    ("dt16", "av9_once(av9_t14(R))", _ea("true")),
    ("dt11", "findall(D, av9_t8(D), R)", _wk_list(_ea("true"), _ea("x"))),
    ("dt12", "findall(D, av9_t2(D), R)", _wk_list(_ea("false"), _ea("false"))),
    # call_residue_vars/2's `(Det == true -> ! ; true)`: a deterministic goal leaves no choice point (its second
    # clause cut), a nondeterministic one does
    ("dt13", "av9_once(av9_t11(R))", _ea("true")),
    ("dt14", "av9_once(av9_t12(R))", _ea("false")),
    (
        "cr01",
        "call_residue_vars(put_attr(X,a,1),Vs), (Vs = [V], V == X -> R = y ; R = n)",
        _ea("y")
    ),
    ("cr02", "call_residue_vars((put_attr(X,a,1),del_attr(X,a)),R)", "nil"),
    ("cr03", "call_residue_vars(true,R)", "nil"),
    ("cr04", "put_attr(Y,a,0), call_residue_vars(true,R)", "nil"),
    (
        "cr05",
        "put_attr(Y,a,0), call_residue_vars(put_attr(Y,a,1),Vs), (Vs = [V], V == Y -> R = y ; R = n)",
        _ea("y")
    ),
    (
        "cr06",
        "findall(Vs-L, call_residue_vars(av9_member(L,[1,2]),Vs), R)",
        _wk_list(_ec("-", "nil", _ei(1)), _ec("-", "nil", _ei(2)))
    ),
    (
        "cr07",
        "findall(L, (call_residue_vars((av9_member(L,[1,2]),put_attr(_,a,L)),Vs), length(Vs,N), _ = N), R)",
        _wk_list(_ei(1), _ei(2))
    ),
    (
        "cr07b",
        "findall(L-N, (call_residue_vars((av9_member(L,[1,2]),put_attr(_,a,L)),Vs), length(Vs,N)), R)",
        _wk_list(_ec("-", _ei(1), _ei(1)), _ec("-", _ei(2), _ei(1)))
    ),
    ("cr09", "call_residue_vars(freeze(X,true),Vs), length(Vs,R)", _ei(1)),
    ("cr10", "(call_residue_vars(fail,Vs) -> R = yes(Vs) ; R = no)", _ea("no")),
    (
        "cr12",
        "catch('\$attvars_after_choicepoint'(foo,_),R,true)",
        _ec(
            "error",
            _ec("type_error", _ea("integer"), _ea("foo")),
            _ctx(_sys(_pi("\$attvars_after_choicepoint", 2)), "V0")
        )
    ),
    ("cr13", "prolog_current_choice(C), '\$attvars_after_choicepoint'(C,R)", "nil"),
    (
        "cr14",
        "av9_once((call_residue_vars((av9_member(L,[1,2]),put_attr(_,a,L)),Vs), length(Vs,N))), R = L-N",
        _ec("-", _ei(1), _ei(1))
    ),
    ("cr15", "catch(call_residue_vars(throw(x),_),R,true)", _ea("x")),
    # a second call after a scan (scan_trail's clear: the mark of cr05's cell must be gone)
    (
        "cr16",
        "put_attr(Y,a,0), call_residue_vars(put_attr(Y,a,1),V1), length(V1,N1), call_residue_vars(true,V2), R = N1-V2",
        _ec("-", _ei(1), "nil")
    ),
    # existingChoice: a position inside the stack that is no choice point, and one below the stack
    (
        "cr17",
        "prolog_current_choice(C), C1 is C+1, catch('\$attvars_after_choicepoint'(C1,_),error(E,_),true), (nonvar(E), E = existence_error(choice,_) -> R = exist ; R = E)",
        _ea("exist")
    ),
    (
        "cr18",
        "catch('\$attvars_after_choicepoint'(-1,_),error(E,_),true), (nonvar(E), E = existence_error(choice,_) -> R = exist ; R = E)",
        _ea("exist")
    ),
    (
        "cr19",
        "call_residue_vars(call_residue_vars(put_attr(X,a,1),V1),V2), length(V1,N1), length(V2,N2), R = N1-N2",
        _ec("-", _ei(1), _ei(1))
    ),
    # has_attributes_after's branches: a marked value cell (cr20, cr24), a new att/3 (cr21, cr22, cr23), a value
    # compound made after the choice point in a cell not assigned (cr29), neither (cr30, cr31)
    (
        "cr20",
        "put_attr(Y,a,0), call_residue_vars(put_attr(Y,a,f(1)),Vs), length(Vs,R)",
        _ei(1)
    ),
    (
        "cr21",
        "put_attr(Y,a,0), call_residue_vars((put_attr(Z,b,1), put_attr(Y,a,1)),Vs), length(Vs,R)",
        _ei(2)
    ),
    (
        "cr22",
        "call_residue_vars((put_attr(X,a,1),put_attr(X,b,2)),Vs), length(Vs,R)",
        _ei(1)
    ),
    (
        "cr23",
        "put_attr(Y,a,0), call_residue_vars(put_attr(Y,b,1),Vs), length(Vs,R)",
        _ei(1)
    ),
    (
        "cr24",
        "put_attr(Y,a,0), put_attr(Y,b,0), call_residue_vars(put_attr(Y,b,1),Vs), length(Vs,R)",
        _ei(1)
    ),
    (
        "cr25",
        "findall(N, (call_residue_vars((av9_member(L,[1,2]),put_attr(_,a,L)),Vs), length(Vs,N)), R)",
        _wk_list(_ei(1), _ei(1))
    ),
    ("cr26", "call_residue_vars(av9_member(X,[1,2]),_), !, R = X", _ei(1)),
    (
        "cr27",
        "findall(X-Vs, call_residue_vars((av9_member(X,[1,2]),put_attr(Y,a,X)),Vs), L), length(L,R)",
        _ei(2)
    ),
    ("cr29", "put_attr(Y,a,V), call_residue_vars(functor(V,f,1),Vs), length(Vs,R)", _ei(1)),
    ("cr30", "put_attr(Y,a,V), call_residue_vars(V = 1,Vs), length(Vs,R)", _ei(0)),
    ("cr31", "put_attr(Y,a,V), call_residue_vars(functor(_,f,1),Vs), length(Vs,R)", _ei(0)),
    # an attributed variable bound (its cell assigned, no longer an attvar) is skipped on the chain: before the
    # call, inside it after being made, inside it having been made before
    ("cr32", "put_attr(Y,user,yes), Y = 1, call_residue_vars(true,R)", "nil"),
    ("cr33", "call_residue_vars((put_attr(Y,user,yes), Y = 1),R)", "nil"),
    ("cr34", "put_attr(Y,user,yes), call_residue_vars(Y = 1,R)", "nil"),
    # trail_new_attvar: a compound ball freezes the global stack (freezeGlobal!), so backtracking keeps the first
    # answer's attributed variable on the chain — only its trailed creation undoes it (cr35); an attributed
    # variable in a ball copied while call_residue_vars/2 runs, and outside it (cr38, cr39)
    (
        "cr35",
        "findall(N, (call_residue_vars((av9_member(L,[1,2]), put_attr(_,a,L), catch(throw(e(L)),_,true)),Vs), length(Vs,N)), R)",
        _wk_list(_ei(1), _ei(1))
    ),
    (
        "cr38",
        "catch((put_attr(X,a,1), throw(b(X))), b(Y), true), (get_attr(Y,a,V) -> R = V ; R = none)",
        _ei(1)
    ),
    (
        "cr39",
        "call_residue_vars(catch((put_attr(X,a,1), throw(b(X))), b(Y), true), Vs), length(Vs,N), (get_attr(Y,a,V) -> R = N-V ; R = N-none)",
        _ec("-", _ei(1), _ei(1))
    )
]

@testset "AV9: deterministic/1 and call_residue_vars/2 — rows dt*, cr*, re-checked on swipl" begin
    @test length(_WK_AV9) == 51
    _wk_check_rows(_WK_AV9, "AV9 rows"; extra=_WK_AV9_FIXTURE)
end

# WHITE-BOX: `trail_new_attvar` pushes ONE bare address entry per new attributed variable while
# `'$call_residue_vars_start'/0` has counted (before `Trail(p, …)`, make_new_attvar and put_new_attvar), none
# otherwise; `'$call_residue_vars_end'/0` counts back down. (No Prolog-level row sees it: the entry only decides what
# backtracking leaves of a cell on a kept global stack.)
@testset "AV9: trail_new_attvar — a bare entry only while call_residue_vars/2 counts; \$call_residue_vars_end counts down" begin
    ld, _ = _wk_engine()
    ctx = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    t0 = LK.PL_new_term_ref(ld)
    mkput() = (
        t=LK.PL_new_term_ref(ld);
        n0=length(ld.trail);
        LK.put_new_attvar(ld, LK._slot_new_var!(ld, t + 1), _wk_atom(ld, "a"), _wk_int(1));
        ld.trail[(n0 + 1):end]
    )
    mkmake() = (
        t=LK.PL_new_term_ref(ld);
        n0=length(ld.trail);
        LK.make_new_attvar(ld, LK._slot_new_var!(ld, t + 1));
        ld.trail[(n0 + 1):end]
    )
    m = LK.Mark(ld)
    @test ld.attvar_call_residue_vars_count == 0
    p0, k0 = mkput(), mkmake()                              # outside call_residue_vars/2
    @test LK.pl_dcall_residue_vars_start0_va(ld, t0, 0, ctx) == LK.FTRUE
    @test ld.attvar_call_residue_vars_count == 1
    p1, k1 = mkput(), mkmake()                              # inside: one entry more each
    @test length(p1) == length(p0) + 1 && length(k1) == length(k0) + 1
    @test !LK.isTrailVal(p1[1]) && !LK.isTrailVal(k1[1])    # a BARE address entry, first (before Trail(p, …))
    @test LK.pl_dcall_residue_vars_start0_va(ld, t0, 0, ctx) == LK.FTRUE
    @test ld.attvar_call_residue_vars_count == 2
    @test LK.pl_dcall_residue_vars_end0_va(ld, t0, 0, ctx) == LK.FTRUE
    @test ld.attvar_call_residue_vars_count == 1            # counted down, not to 0 (nested)
    @test length(mkput()) == length(p1)
    @test LK.pl_dcall_residue_vars_end0_va(ld, t0, 0, ctx) == LK.FTRUE
    @test ld.attvar_call_residue_vars_count == 0
    @test length(mkput()) == length(p0) && length(mkmake()) == length(k0)   # outside again
    LK.Undo!(ld, m)
end

# cr11 (evidence/AV9/swipl_probe_rows.pl): call_residue_vars(_, _). swipl 10.1.19 raises
# error(instantiation_error, context('$attvar':run_crv/4, _)) — run_crv/4 is boot/attvar.pl's, in module '$attvar'.
# Until LB4 b2 a KNOWN DIFFERENCE (the kernel's boot stand-in defined it in `system`, so the context named
# system:run_crv/4); since LB4 b2 the booted database loads boot/attvar.pl itself and the kernel answers swipl's.
# UNVERIFIED on the kernel: gate decides. `_CR11_SWIPL` is swipl's answer, re-run live below.
const _CR11_GOAL = "catch(call_residue_vars(_,_),R,true)"
const _CR11_SWIPL = _ec(
    "error", _ea("instantiation_error"),
    _ctx(_ec(":", _ea("\$attvar"), _pi("run_crv", 4)), "V0")
)

@testset "cr11: call_residue_vars(_, _) — run_crv/4 in boot/attvar.pl's '\$attvar' module" begin
    f, names = _wk_program([_CR11_GOAL])
    got = kernel_lines(f, names)
    @test length(got) == 2 && got[1] == "ok"
    @test get(got, 2, "missing") == _wk_line(names[1], _CR11_SWIPL)
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "AV9 cr11: swipl's answer not re-checked — `swipl` is not on PATH here."
        @test true
    else
        @test swipl_lines(f, names) == ["ok", _wk_line(names[1], _CR11_SWIPL)]
    end
end

# hk11b = upstream's `failing_catchers` (swipl-devel 7b9d8ba, tests/core_lang/test_exception.pl:81-84, `R == outer(2)`;
# its module's hook `attr_unify_hook(no, _) :- fail` is this fixture's `user` one): two attributed catchers whose
# hooks fail. findCatcher ports upstream's fix 7b9d8ba (each catcher in a foreign frame of its own). Kernel only:
# the oracle (cbf4e189 = 10.1.19) predates 7b9d8ba and gives no answer; the expected value is upstream's test row
# (D-0083 (AV4 run 2): until now a known difference, kernel's own `ex2` re-allocation, same answer outer(2)).
@testset "AV4: hk11b — upstream's failing_catchers (7b9d8ba): two attributed catchers whose hooks fail" begin
    f, names = _wk_program([
        "put_attr(X,user,no), put_attr(Y,user,no), catch(catch(catch(throw(2), X, R = inner), Y, R = mid), E, R = outer(E))"
    ])
    @test kernel_lines(f, names) == ["ok", _wk_line("t0", _ec("outer", _ei(2)))]
end

# hk11c = hk11b's discard (findCatcher's PL_discard_foreign_frame of a failed catcher, 7b9d8ba), seen through a binding:
# catcher 1 `f(B,A)` binds the plain B to 1 before A's hook fails; catcher 2 `f(_,B)` shares B and matches the ball f(1,2)
# only if that binding was undone with the frame (B = 2). Mutant AV4-K4 (the discard dropped) leaves B = 1: catcher 2
# fails and the ball goes uncaught. Kernel only (the oracle predates 7b9d8ba); the expected value follows upstream's
# frame-per-catcher semantics.
@testset "AV4: hk11c — a failed catcher's bindings are undone with its frame (7b9d8ba)" begin
    f, names = _wk_program([
        "put_attr(A,user,no), catch(catch(throw(f(1,2)), f(B,A), R = inner), f(_,B), R = outer(B))"
    ])
    @test kernel_lines(f, names) == ["ok", _wk_line("t0", _ec("outer", _ei(2)))]
end

# foreignWakeup white-box: no wakeup pending (the bit clear, or set over an empty list) — true, no query,
# the bit cleared; `ex` untouched.
@testset "AV4: foreignWakeup with nothing pending returns true and clears the bit" begin
    ld, _ = _wk_engine()
    ex = LK.PL_new_term_ref(ld)
    @test LK.foreignWakeup(ld, ex) === true && LK.PL_is_variable(ld, ex)
    @atomic :monotonic ld.alerted = (@atomic :monotonic ld.alerted) | LK.ALERT_WAKEUP
    @test LK.foreignWakeup(ld, ex) === true &&
        ((@atomic :monotonic ld.alerted) & LK.ALERT_WAKEUP) == 0
    @test LK.PL_is_variable(ld, ex)
end

# AV5 (evidence/av/av5_report.md): compare/3, var/ground/term_variables and =@= on an attributed variable
# (av18-av21: compare_primitives, variant — ported in AV3, closed here by row), numbervars/4's `attvar`
# option (nv01-nv03; pl-prims.c do_number_vars), hk20 (`attvar(bind)` wakes the hook at numbervars/4's exit
# with `'$VAR'(0)`) and put_sort_list (msort/2, sort/2: an attributed variable sorts as a variable, before
# atoms; a duplicate removed). Answers: swipl 10.1.19 under this file's fixture (re-checked by `_wk_check_rows`).
# nv04 (`attvar(bind)` with module `a` and no hook: swipl raises existence_error in '$attvar':uhook/3) is its
# own testset below (a program without the hooks fixture).
const _WK_AV5 = [
    ("av18", "T = f(X,Y), put_attr(X,a,1), compare(R, X, Y), T = T", _ea(">")),
    (
        "av19",
        "put_attr(X,a,1), (var(X) -> R1 = var ; R1 = nonvar), (ground(X) -> R2 = ground ; R2 = nonground), term_variables(f(X,X), Vs), length(Vs, N), R = R1/R2/N",
        _ec("/", _ec("/", _ea("var"), _ea("nonground")), _ei(1))
    ),
    (
        "av20",
        "put_attr(X,a,1), put_attr(Y,a,1), (X =@= Y -> R1 = variant ; R1 = not_variant), (X =@= _ -> R2 = variant ; R2 = not_variant), R = R1/R2",
        _ec("/", _ea("variant"), _ea("not_variant"))
    ),
    (
        "av21",
        "put_attr(X,a,1), put_attr(Y,a,2), (X =@= Y -> R = variant ; R = not_variant)",
        _ea("not_variant")
    ),
    (
        "nv01",
        "put_attr(X,a,1), catch(numbervars(f(X), 0, _), error(Er, _), true), R = Er",
        _ec("type_error", _ea("free_of_attvar"), _ec("f", "V0"))
    ),
    (
        "nv02",
        "put_attr(X,a,1), catch(numbervars(f(X), 0, E, [attvar(error)]), Er, true), R = E/Er",
        _ec(
            "/", "V0",
            _ec(
                "error", _ec("type_error", _ea("free_of_attvar"), _ec("f", "V1")),
                _ctx(_sys(_pi("numbervars", 4)), "V2")
            )
        )
    ),
    (
        "nv03",
        "put_attr(X,a,1), numbervars(f(X), 0, E, [attvar(skip)]), (attvar(X) -> A = attvar ; A = bound), R = E/A",
        _ec("/", _ei(0), _ea("attvar"))
    ),
    (
        "nv05",
        "put_attr(X,a,1), T = f(Y,X,Z), numbervars(T, 0, E, [attvar(skip)]), (attvar(X) -> A = attvar ; A = bound), R = E/A/T",
        _ec(
            "/", _ec("/", _ei(2), _ea("attvar")),
            _ec("f", _ec("\$VAR", _ei(0)), "V0", _ec("\$VAR", _ei(1)))
        )
    ),
    (
        "hk20",
        "put_attr(X,user,log(n)), numbervars(f(X), 0, E, [attvar(bind)]), log(L), R = E/L",
        _ec("/", _ei(1), _wk_list(_ec("-", _ea("n"), _ec("\$VAR", _ei(0)))))
    ),
    (
        "so01",
        "put_attr(X,a,1), msort([b,X,a],L), L = [V|T], (attvar(V) -> A = attvar ; A = other), R = A/T",
        _ec("/", _ea("attvar"), _wk_list(_ea("a"), _ea("b")))
    ),
    ("so02", "put_attr(X,a,1), sort([b,X,a,X],L), length(L,R)", _ei(3)),
    (
        "so03",
        "put_attr(X,a,1), msort([X,1,f(a)],L), L = [V|T], (attvar(V) -> A = attvar ; A = other), R = A/T",
        _ec("/", _ea("attvar"), _wk_list(_ei(1), _ec("f", _ea("a"))))
    ),
    # the sorted list holds the SAME attributed variable (put_sort_list: `needsRef(*item) ? makeRefG(item) : *item`,
    # a reference, not a copy of the attvar's word): an attribute put through the list's element shows on X
    (
        "so04",
        "put_attr(X,a,1), msort([a,X],[V,_]), (V == X -> R1 = same ; R1 = different), put_attr(V,b,2), get_attr(X,b,R2), R = R1/R2",
        _ec("/", _ea("same"), _ei(2))
    ),
    # so05/so06: the item cell IS the attributed variable (a list built around a fresh variable: the head cell is
    # its home), so put_sort_list must hand back a REFERENCE to it (`needsRef(*item) ? makeRefG(item)`), not copy
    # its word (kills AV5-S1; so04's [a,X] holds a reference already; a ONE-item list never reaches put_sort_list: SORT_NOSORT).
    (
        "so05",
        "L = [a,X], put_attr(X,a,1), msort(L,[V,_]), (V == X -> R1 = same ; R1 = different), put_attr(V,b,2), get_attr(X,b,R2), R = R1/R2",
        _ec("/", _ea("same"), _ei(2))
    ),
    (
        "so06",
        "length(L,2), L = [a,X], put_attr(X,a,1), sort(L,[V,_]), (V == X -> R1 = same ; R1 = different), put_attr(V,b,2), get_attr(X,b,R2), R = R1/R2",
        _ec("/", _ea("same"), _ei(2))
    ),
    # av22: term_variables twice over the same attributed variable (kills AV5-V3: unvisit_cells clears its visit mark)
    (
        "av22",
        "put_attr(X,a,1), term_variables(f(X,X),V1), term_variables(f(X,X),V2), length(V1,N1), length(V2,N2), R = N1/N2",
        _ec("/", _ei(1), _ei(1))
    )
]

@testset "AV5: compare, variant, numbervars' attvar option (hk20 wakes), msort/sort on an attributed variable" begin
    @test length(_WK_AV5) == 16
    _wk_check_rows(_WK_AV5, "AV5 ROWS")
end

# nv04 (rows.tsv, fixture none): numbervars/4's `attvar(bind)` on an attributed variable whose module `a` has no
# hook. swipl 10.1.19 raises existence_error(procedure, a:attr_unify_hook/2) with context('$attvar':uhook/3, _) —
# the wakeup runs `'$attvar':uhook/3`, boot/attvar.pl's (under this file's hooks fixture the row would answer "no
# solution", user's attr_unify_hook/2 having no clause: a program of its own, without the fixture). Until LB4 b2 a
# known difference (the kernel's boot stand-in ran a system-module uhook/3, so the context named system:uhook/3);
# since LB4 b2 the booted database loads boot/attvar.pl in '$attvar' and the kernel answers swipl's. `_NV04_SWIPL`
# is swipl's answer, re-run live below.
const _NV04_GOAL = "put_attr(X,a,1), catch(numbervars(f(X), 0, _, [attvar(bind)]), error(Er, Ctx), true), R = Er/Ctx"
const _NV04_SWIPL = _ec(
    "/",
    _ec(
        "existence_error", _ea("procedure"),
        _ec(":", _ea("a"), _pi("attr_unify_hook", 2))
    ),
    _ec("context", _ec(":", _ea("\$attvar"), _pi("uhook", 3)), "V0")
)

@testset "nv04: numbervars/4 attvar(bind), module without a hook — the wakeup's '\$attvar':uhook/3" begin
    f = joinpath(mktempdir(), "nv04.pl")
    write(f, "t0(R) :- $(_NV04_GOAL).\n")                # no hooks fixture: module `a` has no attr_unify_hook/2
    got = try
        kernel_lines(f, ["t0"])
    catch e
        ["THROW", "t0 " * sprint(showerror, e)]
    end
    @test length(got) == 2 && got[1] == "ok"
    @test get(got, 2, "missing") == _wk_line("t0", _NV04_SWIPL)
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "AV5 nv04: swipl's answer not re-checked — `swipl` is not on PATH here."
        @test true
    else
        @test swipl_lines(f, ["t0"]) == ["ok", _wk_line("t0", _NV04_SWIPL)]
    end
end

# fz02, fz06, fz10, fz11, fz13, fz14 (rows.tsv, fixture none): frozen/2, boot/attvar.pl's (over '$attvar' goals).
# Until LB4 b2 a known difference (AV7 design Q3 (a): the kernel raised existence_error(procedure, frozen/2) before
# the boot files loaded); since LB4 b2 the booted database loads boot/attvar.pl and the kernel answers swipl's.
# One program, each goal wrapped in `catch(…, error(Er, _), R = Er)`; the third column is swipl's (rows.tsv,
# re-run live below), the kernel's expected answer too. Their companions fz02g … fz14g are AV7 rows above.
const _FZ_KD = [
    # swipl: R = freeze(X, user:true)
    (
        "fz02",
        "freeze(X, true), frozen(X, R)",
        _ec("freeze", "V0", _ec(":", _ea("user"), _ea("true")))
    ),
    # swipl: R = freeze(Y, user:true)
    (
        "fz06",
        "freeze(X, true), X = Y, frozen(Y, R)",
        _ec("freeze", "V0", _ec(":", _ea("user"), _ea("true")))
    ),
    # swipl: R = freeze(Y, user:true) — copy_term/2 copies the attribute
    (
        "fz10",
        "freeze(X, true), copy_term(X, Y), frozen(Y, R)",
        _ec("freeze", "V0", _ec(":", _ea("user"), _ea("true")))
    ),
    # swipl: R = true — copy_term_nat/2 drops it
    ("fz11", "freeze(X, true), copy_term_nat(X, Y), frozen(Y, R)", _ea("true")),
    # swipl: R = freeze(X, user:(a,!,b))
    (
        "fz13",
        "freeze(X, (a, !, b)), frozen(X, R)",
        _ec(
            "freeze", "V0",
            _ec(":", _ea("user"), _ec(",", _ea("a"), _ec(",", _ea("!"), _ea("b"))))
        )
    ),
    # swipl: R = true — no attributed variable in the term
    ("fz14", "frozen(f(_), R)", _ea("true"))
]

@testset "fz02/06/10/11/13/14: frozen/2 — boot/attvar.pl's, booted since LB4 b2" begin
    @test length(_FZ_KD) == 6
    f, names = _wk_program(["catch(($g), error(Er, _), R = Er)" for (_, g, _) in _FZ_KD])
    got = kernel_lines(f, names)
    @test length(got) == 7 && got[1] == "ok"
    for (i, (id, _, r)) in enumerate(_FZ_KD)
        @test (id, get(got, i + 1, "missing")) == (id, _wk_line(names[i], r))
    end
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "AV7 frozen/2 rows: swipl's answers not re-checked — `swipl` is not on PATH here."
        @test true
    else
        @test swipl_lines(f, names) ==
            vcat(["ok"], [_wk_line(n, r) for (n, (_, _, r)) in zip(names, _FZ_KD)])
    end
end

# AV3-W2 (AV3's battery, run 52330776044: its line was never reached): the CHECK_WAKEUP after B_UNIFY_VV's slow path (pl-vmi.c
# B_UNIFY_VV, after `unify_ptrs`). The path is reached when `do_unify` cannot finish (a stack overflow) and, white box, when the
# flag field says occurs_check without `updateAlerted`: then `slow_unify` stays false and `unify_ptrs` runs. The goal after the
# unification is an inline `var/1`, which is no check point, so it sees the hook's binding only if the check is made there.
# swipl 11.1.0 answers `ran`, with the flag occurs_check false and true.
@testset "B_UNIFY_VV's slow path runs a pending wakeup before the next goal (pl-vmi.c CHECK_WAKEUP)" begin
    f, names = _wk_program(
        [
            "put_attr(X,user,bind(V)), put_attr(Y,user,bind(V)), X = Y, (var(V) -> R = late ; R = ran)"
        ];
        extra="attr_unify_hook(bind(V), _) :- V = bound.\n"
    )
    slow(ld) = (ld.prolog_flag_occurs_check = LK.OCCURS_CHECK_TRUE)
    @test kernel_lines(f, names; loaded=slow) == ["ok", _wk_line(names[1], _ea("ran"))]
end

# AV3-W2: B_UNIFY_VV (`X = Y`, both seen before) has its own CHECK_WAKEUP: the hook runs before the inline `==` after it
# (swipl 11.1.0's vm_list shows b_unify_vv then b_eq_vc; its answer is `done`).
const _WK_VV = [(
    "vv1",
    "put_attr(X, avm, W), p2(Y), X = Y, ( W == woken -> R = done ; R = late )",
    _ea("done")
)]

@testset "B_UNIFY_VV wakes an attributed variable before the next instruction (AV3-W2)" begin
    _wk_check_rows(_WK_VV, "B_UNIFY_VV"; extra="avm:attr_unify_hook(W, _) :- W = woken.\n")
end
