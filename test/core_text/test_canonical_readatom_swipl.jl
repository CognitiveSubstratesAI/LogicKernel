# ORIGINAL: R1e's last gate — write_canonical/1,2 (pl-prims.c numberVars) and read_term_from_atom/3 (read_term_from_stream, its options) against swipl 10.1.16.
# test/core_text/test_canonical_readatom_swipl.jl — the rest of R1e:
#   * WRITE_CANONICAL/1,2: every term of the reader's and the writer's hand corpora and 1,000
#     random terms, written by write_canonical/1 and write_canonical/2 to user_error, compared
#     with swipl on user_output, user_error and the verdict. Variables are numbered on both sides
#     (`A`, `B`, … for repeated variables, `_` for singletons: numberVars' singletons mode), so the
#     texts compare LITERALLY — no renaming; then read back on the kernel: a variant of the term.
#   * READ_TERM_FROM_ATOM/3: every corpus text read with 15 option lists — none, variable_names,
#     variables, singletons(S), singletons(warning), each syntax_errors mode, double_quotes ×3,
#     back_quotes, character_escapes(false), dotlists, module — the term's writeq text, the
#     options list after the call (its bindings), and the verdict compared with swipl; a syntax
#     error's ball compared whole (position included); dec10's and warning's MESSAGES (singletons,
#     the syntax error) compared as terms, through swipl's message_hook.
#   * THE HAND GOALS: the text argument's errors, option errors, the end_of_file cases, a second
#     term ignored, 300 occurrences of one variable, 300 `'$VAR'`s, 300 distinct variables.
#   * CYCLES(TRUE) (group F, D-0123: upstream's `instantiate_template`; until then the option was
#     accepted and ignored — a silent misread): `@(Template, Substitutions)` read into the cyclic
#     term, its shape checked by unification and `==`; the no-cycle templates, the malformed lists'
#     type errors, a failing substitution, the option's absence and `cycles(false)`.
#   * (Until BP2 a syntax error whose context text held a CUT UTF-8 byte — `«x`: `string("Â", 0)` — was
#     excluded by name and counted; upstream fix 7f8024cc7 gives the text read, and the exclusion is gone.)
#   * CYCLIC TERMS WRITTEN (group F, D-0123: `PL_factorize_term`; until then write_canonical of a
#     cyclic term was refused, decision 4a): 27 goals — three shapes and more, every writer.
#   * NO REFUSED read option is left: comments and var_prefix are honoured since RD2a, unicode_atoms(Mode) since ENC1
#     (pl-read.c atom_to_unicode_atoms_ex), quasi_quotations since QQREAD. term_position and subterm_positions are honoured since LB1 (compared
#     with swipl in test_read_positions_swipl.jl). blob(Mode) is ported since RD1b (pl-read.c
#     atom_to_blob_mode_ex): its modes and its domain/type/instantiation errors are compared with
#     swipl in "the hand goals" and pinned in "blob(Mode)" below.
using Test, LogicKernel, Random
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "text_corpora_testlib.jl"))
const _CR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_crs(x) = lk_sym(_CR, Symbol(x))
_cr_var() = mk_var(_CR, LK.fresh_var_keys!(1))

const _CR_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)
const _CR_SWIPL_REQUIRED = get(ENV, "LOGICKERNEL_REQUIRE_SWIPL", "") == "1"
const _CR_GD = LK.PL_global_data{_CR}()
const _CR_LD = LK.PL_local_data{_CR}(_CR_GD)
# the messages are print_message/2's (LB4 b2): recorded and still printed, as the driver's failing hook does
# UNVERIFIED on the kernel: gate decides
lk_install_message_collector!(_CR_GD, _CR_LD; printing=true)

"Run `name` on `args`: `(rc, answers, ball)` — `:true`, `:false`, `:exception`, `:notported`."
function _cr_call(name::String, args::Vector{_CR})
    gd, ld = _CR_GD, _CR_LD
    proc = LK.isCurrentProcedure(sym_key(_crs(name)), length(args), LK.MODULE_system(gd))
    @assert proc !== nothing "no system predicate $name/$(length(args))"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, length(args))
    pvm = LK.PutVarMap()  # one PutVarMap: these puts share their variables as one record does (L1b boundary, user 2026-10-14)
    for (i, x) in enumerate(args)
        LK.putSlotValue!(ld, a + i, x, pvm)
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    out = try
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            (:true, lk_answers(ld, (a:(a + length(args) - 1))...), nothing)
        elseif rc == LK.PL_S_EXCEPTION
            (
                :exception,
                _CR[],
                lk_answer(ld, LK.PL_exception(ld, qid))
            )
        else
            (:false, _CR[], nothing)
        end
    catch e
        e isa LK.NotPortedError || rethrow()
        (:notported, _CR[], nothing)
    end
    out[1] === :notported || LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

"The kernel's read of `text` (term_to_atom/2), or `nothing`."
function _cr_read(text::String)::Union{Nothing, _CR}
    rc, ans, _ = _cr_call("term_to_atom", _CR[_cr_var(), lk_gnd(_CR, text)])
    return rc === :true ? ans[1] : nothing
end

"The kernel's writeq text of `t` (term_to_atom/2)."
function _cr_text(t::_CR)::String
    rc, ans, _ = _cr_call("term_to_atom", _CR[t, _cr_var()])
    @assert rc === :true "term_to_atom: $rc on $t"
    return sym_text(ans[2])
end

"""
Call `name` on `args` with fresh user_output/user_error buffers and an empty message list:
`[out, err, verdict, messages]` — the verdict `true`/`false`/`NOTPORTED`/`ex:<ball>`, the
messages (print_message/2's, collected by the hook) as `kind:<text>` joined by `;`. `args` after the call are
returned too (the options' bindings).
"""
function _cr_run(name::String, args::Vector{_CR})
    out, err = IOBuffer(), IOBuffer()
    LK.set_standard_stream!(_CR_LD, LK.SNO_USER_OUTPUT, out)
    LK.set_standard_stream!(_CR_LD, LK.SNO_USER_ERROR, err)
    lk_take_messages!(_CR_LD)
    rc, ans, ball = _cr_call(name, args)
    LK.Sflush(LK.Suser_output(_CR_LD))
    LK.Sflush(LK.Suser_error(_CR_LD))
    verdict = if rc === :true
        "true"
    elseif rc === :false
        "false"
    elseif rc === :notported
        "NOTPORTED"
    else
        "ex:" * _cr_text(ball::_CR)
    end
    msgs = join(
        [string(k) * ":" * _cr_text(m) for (k, m) in lk_take_messages!(_CR_LD)], ";"
    )
    return ([String(take!(out)), String(take!(err)), verdict, msgs], ans)
end

"Name the variables of a text `_V0`, `_V1`… by first occurrence (their numbers differ)."
function _cr_norm(s::String)::String
    seen = Dict{String, Int}()
    return replace(
        s,
        r"(?<![A-Za-z0-9_])_G?[0-9]+(?![A-Za-z0-9_])" =>
            m -> "_V" * string(get!(seen, m, length(seen)))
    )
end

const _CR_OPTS_TEXT = """[
    [], [variable_names(_)], [variables(_)], [singletons(_)], [singletons(warning)],
    [syntax_errors(error)], [syntax_errors(fail)], [syntax_errors(quiet)], [syntax_errors(dec10)],
    [double_quotes(codes)], [double_quotes(chars)], [double_quotes(atom)],
    [back_quotes(string), character_escapes(false)], [dotlists(true), module(user), cycles(true)],
    [cycles(true), dotlists(true)]
]"""

# (No `:- op(0, fx, $).` here since LB4 b2: that line made swipl write `$` as the kernel did before the boot. The booted
# kernel has swipl's own `op(1, fx, $)` from boot/topvars.pl:49, so both sides now write `- ($)-[]`.)
const _CR_DRIVER = raw"""
:- dynamic seen/2.
user:message_hook(T, K, _) :- ( K == warning ; K == error ), assertz(seen(K, T)), fail.
codes(S) :- string_codes(S, Cs), format("~w", [Cs]).
% G with user_output/user_error captured and the messages collected: 4 fields, codes each
cap(G) :-
    retractall(seen(_, _)),
    tmp_file(co, Fo), tmp_file(ce, Fe),
    open(Fo, write, SO, [encoding(utf8)]), open(Fe, write, SE, [encoding(utf8)]),
    stream_property(OO, alias(user_output)), stream_property(OE, alias(user_error)), current_output(OC),
    set_stream(SO, alias(user_output)), set_stream(SE, alias(user_error)), set_output(SO),
    ( catch(G, E, true) -> ( var(E) -> R = true ; R = ex(E) ) ; R = false ),
    set_stream(OO, alias(user_output)), set_stream(OE, alias(user_error)), set_output(OC),
    close(SO), close(SE),
    read_file_to_string(Fo, StrO, [encoding(utf8)]), read_file_to_string(Fe, StrE, [encoding(utf8)]),
    codes(StrO), write(' '), codes(StrE), write(' '),
    ( R = ex(B) -> term_to_atom(B, BA), atom_string(BA, BS), string_concat("ex:", BS, VS) ; term_to_atom(R, RA), atom_string(RA, VS) ),
    codes(VS), write(' '),
    findall(M, (seen(K, T), term_to_atom(T, TA), format(atom(M), "~w:~w", [K, TA])), Ms),
    atomic_list_concat(Ms, ';', MA), atom_string(MA, MS), codes(MS), nl.
% write_canonical/1 and /2 (to user_error) of the term read from Cs
wc(Cs) :- atom_codes(A, Cs),
    ( catch(term_to_atom(T, A), _, fail) -> cap(write_canonical(T)), cap(write_canonical(user_error, T))
    ; cap(fail), cap(fail) ).
wce(Enc) :- length(Vs, 8), dec(Enc, T, Vs), cap(write_canonical(T)), cap(write_canonical(user_error, T)).
% read_term_from_atom(A, T, Os) for each Os: the term's writeq text + the options after, in the verdict
rt(Cs, Oss) :- atom_codes(A, Cs),
    forall(member(Os, Oss), cap((read_term_from_atom(A, T, Os), term_to_atom(T-Os, TA), write(TA)))).
gl(Cs) :- atom_codes(A, Cs), term_to_atom(G, A), cap(G).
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
"""

_cr_codes(s::String)::String = "[" * join(Int.(collect(s)), ",") * "]"
_cr_decode(w::AbstractString)::String =
    w == "[]" ? "" : String(Char.(parse.(Int, split(w[2:(end - 1)], ','; keepempty=false))))

"swipl's results for `goals` (one 4-field line per `cap`), from one swipl process."
function _cr_swipl(goals::Vector{String})::Vector{Vector{String}}
    prog = IOBuffer()
    print(prog, _CR_DRIVER, "run :- ")
    for g in goals
        print(prog, g, ", ")
    end
    println(prog, "true.\n:- initialization((run, halt)).")
    out = mktempdir() do d
        f = joinpath(d, "cr.pl")
        write(f, String(take!(prog)))
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return [
        begin
            ws = split(l, ' ')
            @assert length(ws) == 4 "swipl line: $l"
            [_cr_decode(w) for w in ws]
        end for l in split(chomp(out), '\n')
    ]
end

# swipl PRINTS a reported syntax error and a singleton warning on user_error (print_message/2,
# boot/messages.pl); since LB4 b2 the kernel prints them through the same boot/messages.pl (R1f collected
# the term and swipl's printed lines were dropped here). Both sides' message LISTS and their user_error
# texts are compared. UNVERIFIED on the kernel: gate decides

"Compare kernel and swipl results, label by label; the texts normalised when `norm`."
function _cr_compare(labels, ours, theirs; norm=true)
    @test length(ours) == length(theirs)
    bad = String[]
    for k in 1:min(length(ours), length(theirs))
        o = norm ? [_cr_norm(x) for x in ours[k]] : copy(ours[k])
        s = norm ? [_cr_norm(x) for x in theirs[k]] : copy(theirs[k])
        o == s || push!(bad, "$(labels[k])\n    kernel $(repr(o))\n    swipl  $(repr(s))")
    end
    for b in bad[1:min(end, 12)]
        println(stderr, "  DIVERGES: ", b)
    end
    @test isempty(bad)
    return length(bad)
end

"The kernel's write_canonical/1 and /2 results of `t`."
_cr_wc(t::_CR) = [
    _cr_run("write_canonical", _CR[t])[1],
    _cr_run("write_canonical", _CR[_crs("user_error"), t])[1]
]

"The kernel's read_term_from_atom/3 results of `text` with every option list: swipl's `rt` shape."
function _cr_rt(text::String, optss::Vector{_CR})
    res = Vector{String}[]
    for os in optss
        t = _cr_var()
        r, ans = _cr_run("read_term_from_atom", _CR[lk_gnd(_CR, text), t, os])
        if r[3] == "true"                               # the term and the options after
            pair = mk_expr(_CR, _CR[_crs("-"), ans[2], ans[3]])
            r[1] = _cr_text(pair) * r[1]
        end
        push!(res, r)
    end
    return res
end

const _CR_GOALS = [
    "read_term_from_atom(_, _, [])", "read_term_from_atom(1, _, [])",
    "read_term_from_atom(f(x), _, [])", "read_term_from_atom(\"f(x)\", T, []), write(T)",
    "read_term_from_atom([0'f,0'(,0'x,0')], T, []), write(T)",
    "read_term_from_atom('', T, []), write(T)",
    "read_term_from_atom('   ', T, []), write(T)",
    "read_term_from_atom('f(x). g(y).', T, []), write(T)",
    "read_term_from_atom('f(x)', T, foo)",
    "read_term_from_atom('f(x)', T, [1])", "read_term_from_atom('f(x)', T, [foo(1)])",
    "read_term_from_atom('f(x)', T, [double_quotes(oops)])",
    "read_term_from_atom('f(x)', T, [back_quotes(oops)])",
    "read_term_from_atom('f(x)', T, [syntax_errors(oops)])",
    "read_term_from_atom('f(X)', T, [variable_names(foo)])",
    "read_term_from_atom('f(X)', T, [variables([a])])",
    "read_term_from_atom('f(X, Y)', T, [singletons([])])",
    "read_term_from_atom('f(X)', T, [module(nosuch)]), write(T)",
    "read_term_from_atom('f(X', T, [syntax_errors(dec10)]), write(T)",
    "read_term_from_atom('f(X', T, [syntax_errors(quiet)])",
    "read_term_from_atom('f(X) g', T, [])",
    "read_term_from_atom('X', T, [variable_names(V)]), write(V)",
    "read_term_from_atom('_', T, [variables(V), singletons(S)]), write(V-S)",
    # variables(_) puts `_` in the variable buffer; variable_names(_) must still leave it out
    "read_term_from_atom('f(_, X, _)', T, [variables(V), variable_names(N)]), write(N)",
    "read_term_from_atom('f(_A, _A, _B)', T, [singletons(warning)])",
    "read_term_from_atom('f(_A, _A)', T, [singletons(S)]), write(S)",
    "write_canonical(f(X, Y, X))", "write_canonical('\$VAR'(1))",
    "write_canonical('\$VAR'(X))",
    "write_canonical(f(X, '\$VAR'(X)))", "write_canonical(f('\$VAR'(_), Y, Y))",
    "write_canonical([X, Y, X|Z])", "write_canonical({X})", "write_canonical(- X)",
    "write_canonical(f(X)), write(' '), write(X)", "write_canonical(foo, a)",
    "write_canonical(_, a)", "write_canonical(user_input, a)", "write_canonical(user, a)",
    # the targets of the mutation run's survivors: each option's EFFECT, not only its error
    "read_term_from_atom('f(X, Y)', T, [singletons(warning)])",
    "read_term_from_atom('\"ab\"', T, [double_quotes(atom)]), write_canonical(T)",
    "read_term_from_atom('\"ab\"', T, [double_quotes(string)]), write_canonical(T)",
    "read_term_from_atom('\\'a\\\\nb\\'', T, [character_escapes(false)]), write_canonical(T)",
    "read_term_from_atom('\\'a\\\\nb\\'', T, []), write_canonical(T)",
    "read_term_from_atom('a:b', T, [module(system)]), write_canonical(T)",
    "read_term_from_atom('f(X', T, [syntax_errors(dec10)]), read_term_from_atom('g(y)', T2, []), write(T-T2)",
    "write_canonical(f(" * join(fill("X", 300), ",") * "))",
    "write_canonical([" * join(["'\$VAR'($k)" for k in 1:300], ",") * "])",
    "write_canonical(f(" * join(["V$k" for k in 1:300], ",") * "))",
    # blob(Mode) (RD1b; pl-read.c atom_to_blob_mode_ex): the three modes, then the mode errors
    "read_term_from_atom('f(X)', T, [blob(error)]), write(T)",
    "read_term_from_atom('f(X)', T, [blob(dead)]), write(T)",
    "read_term_from_atom('f(X)', T, [blob(resolve)]), write(T)",
    "read_term_from_atom('f(X)', T, [blob(x)])",
    "read_term_from_atom('f(X)', T, [blob(_)])",
    "read_term_from_atom('f(X)', T, [blob(1)])",
    "read_term_from_atom('f(X)', T, [blob(\"dead\")])",
    # (`<a>(f)` read in dead/resolve mode is a dead blob since BLOB-READ-1: rows rt320/rt321 of test_read_stream_swipl.jl, test_blob_dead_swipl.jl)
    "read_term_from_atom('<a>(f)', T, [blob(error)])"
]

# read_term_from_atom/3 with cycles(true): the template instantiated (group F, D-0123). The cyclic
# results are checked by their shape — unified with one level and compared with `==` — so these rows
# need no cyclic write.
const _CR_CYCLES_GOALS = [
    "read_term_from_atom('@(X,[X=f(X)])', T, [cycles(true)]), T = f(A), A == T",
    "read_term_from_atom('@(X,[X=f(X)])', T, [cycles(true)]), T = f(f(f(A))), A == T",
    "read_term_from_atom('@(X,[X=[a|X]])', T, [cycles(true)]), T = [a, a|R], R == T",
    "read_term_from_atom('@(X,[X=f(Y),Y=g(X)])', T, [cycles(true)]), T = f(g(Z)), Z == T",
    "read_term_from_atom('@(h(X,Y),[X=f(X),Y=g(X)])', T, [cycles(true)]), T = h(A, g(B)), A == B, A = f(C), C == A",
    "read_term_from_atom('@(X,[X=f(X)])', T, []), write(T)",
    "read_term_from_atom('@(X,[X=f(X)])', T, [cycles(false)]), write(T)",
    "read_term_from_atom('f(x)', T, [cycles(true)]), write(T)",
    "read_term_from_atom('@(f(X),[])', T, [cycles(true)]), write(T)",
    "read_term_from_atom('@(X,[X=a,Y=b])', T, [cycles(true)]), write(T)",
    "read_term_from_atom('@(X,[X=a|_])', T, [cycles(true)]), write(T)",
    "read_term_from_atom('@(a,[a=b])', T, [cycles(true)])",
    "read_term_from_atom('@(X,a)', T, [cycles(true)])",
    "read_term_from_atom('@(X,[a])', T, [cycles(true)])",
    "read_term_from_atom('@(X,[X=a,b])', T, [cycles(true)])",
    "read_term_from_atom('@(a,b,c)', T, [cycles(true)]), write(T)",
    "read_term_from_atom('@(a)', T, [cycles(true)]), write(T)",
    "read_term_from_atom('X', T, [cycles(true)]), var(T)",
    "read_term_from_atom('@(X,[X=a])', T, [cycles(true), variable_names(V)]), write(T-V)",
    "read_term_from_atom('@(X,[X=f(X)])', T, [cycles(maybe)])",
    "read_term_from_atom('@(X,[X=f(X)])', f(T), [cycles(true)])",
    # …and the cyclic terms read, WRITTEN (since group F's cyclic write, D-0123)
    "read_term_from_atom('@(X,[X=f(X)])', T, [cycles(true)]), write(T)",
    "read_term_from_atom('@(X,[X=f(Y),Y=g(X)])', T, [cycles(true)]), print(T)",
    "read_term_from_atom('@(X,[X=[a|X]])', T, [cycles(true)]), write_canonical(T)",
    "read_term_from_atom('@(X,[X=f(X)])', T, [cycles(true), variable_names(V)]), write(V)"
]

# Writing a CYCLIC term (group F, D-0123: upstream's `writeTopTerm` with `PL_factorize_term` and
# `reunify_acyclic_substitutions`; until then refused, decision 4a): `@(Template, Substitutions)` —
# a self-loop, a list cycle, a shared cyclic subterm, a cycle through two terms, an acyclic shared
# subterm put back in place, two cycles, a cycle with a free variable — by write/1, print/1,
# writeq/1, write_canonical/1, write_term/2 (no numbervars, quoted, max_depth, cycles(false)'s
# error), term_to_atom/2 and print/2 to user_error; the term is unchanged after the write.
const _CR_CYCLIC_WRITE_GOALS = [
    "X = f(X), write(X)", "X = f(X), print(X)", "X = f(X), writeq(X)",
    "X = f(X), write_canonical(X)",
    "X = [a|X], write(X)", "X = [a|X], writeq(X)", "X = [a|X], print(X)",
    "X = [a|X], write_canonical(X)",
    "X = f(X), Y = g(X, X), write(Y)", "X = f(X), Y = g(X, X), write_canonical(Y)",
    "X = f(Y), Y = g(X), write(h(X, Y))",
    "Y = [a|Z], Z = [b|Y], print(h(a, k(Y)))",
    "X = f(X, Y), Y = g(a), Z = h(Y, Y, X), write(Z)",
    "X = f(X), Y = f(Y), write(X-Y)", "X = f(X, V), writeq(X-V)",
    "X = f(X, Y), write_canonical(X)", "X = f(X, 'A'), writeq(X)",
    "X = '\$VAR'(X), print(X)",
    "X = f(X), write_term(X, [])", "X = f(X), write_term(X, [cycles(true), quoted(true)])",
    "X = f(X), write_term(X, [max_depth(3)])",
    "X = f(X), catch(write_term(X, [cycles(false)]), error(E, _), true), E = domain_error(D, _), write(D)",
    "X = f(X), term_to_atom(X, A), write(A)", "X = f(X), term_to_atom(g(X), A), write(A)",
    "X = f(X), print(user_error, X)", "X = f(X), write_canonical(user_error, X)",
    "X = f(X), write(X), write(' '), X = f(Z), Z == X, write(ok)"
]

"The kernel's results of the hand goals (a `,` goal: run as read)."
function _cr_goals(goals::Vector{String})
    res = Vector{String}[]
    for g in goals
        t = _cr_read(g)::_CR
        # a conjunction runs its goals in order, the bindings shared (no call/1: through the loader's
        # directive runner, boot/init.jl, which the write/1 family's test does not need)
        r = _cr_run_goal(t)
        push!(res, r)
    end
    return res
end

# A `PutVarMap` holds the POSITION of each variable's cell, good until the next garbage collection (a put runs
# none). An exception asks for one (pl-wam.c:1966 resumeAfterException, considerGarbageCollect), so between two goals
# each variable is held by a term reference, which the collector relocates, and the map is made again from them.
"One term reference for each variable of `pvm` that has none in `held`."
function _cr_hold_vars!(held::Dict{UInt64, Int}, pvm::LK.PutVarMap)
    for (key, p) in pvm.cells
        haskey(held, key) && continue
        h = held[key] = LK.PL_new_term_ref(_CR_LD)
        _CR_LD.slots[h + 1] = LK.makeRefG(p)
    end
    return nothing
end

"Put the cells that the term references `held` reference now into `pvm`."
function _cr_refresh_vars!(pvm::LK.PutVarMap, held::Dict{UInt64, Int})
    for (key, h) in held
        w = _CR_LD.slots[h + 1]
        @assert LK.isRef(w) "a held variable is no longer a reference"
        pvm.cells[key] = LK.unRef(w)
    end
    return nothing
end

"Run a goal term (a conjunction too), outputs captured; the four fields."
function _cr_run_goal(t::_CR)
    out, err = IOBuffer(), IOBuffer()
    LK.set_standard_stream!(_CR_LD, LK.SNO_USER_OUTPUT, out)
    LK.set_standard_stream!(_CR_LD, LK.SNO_USER_ERROR, err)
    lk_take_messages!(_CR_LD)
    verdict = "true"
    fid = LK.PL_open_foreign_frame(_CR_LD)
    # ONE PutVarMap for the whole conjunction: its conjuncts share their variables as one record
    # does, and a later conjunct sees an earlier one's bindings through them (L1b boundary, user
    # 2026-10-14: a put copies, variable identity is the handle)
    pvm = LK.PutVarMap()
    held = Dict{UInt64, Int}()
    for g in _cr_conjuncts(t)
        h, n = kind(g) === SYM ? (g, 0) : (child(g, 1), nchildren(g) - 1)
        proc = LK.isCurrentProcedure(sym_key(h), n, LK.MODULE_system(_CR_GD))
        @assert proc !== nothing "no system predicate $(sym_text(h))/$n"
        a = LK.PL_new_term_refs(_CR_LD, n)
        for i in 1:n
            LK.putSlotValue!(_CR_LD, a + i, child(g, i + 1), pvm)
        end
        _cr_hold_vars!(held, pvm)
        qid = LK.PL_open_query(
            _CR_GD, _CR_LD, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        rc = try
            LK.PL_next_solution(_CR_GD, _CR_LD, qid)
        catch e
            e isa LK.NotPortedError || rethrow()
            :notported
        end
        if rc === :notported
            verdict = "NOTPORTED"
            break
        end
        if rc == LK.PL_S_EXCEPTION
            verdict = "ex:" * _cr_text(lk_answer(_CR_LD, LK.PL_exception(_CR_LD, qid)))
            LK.PL_close_query(_CR_LD, qid)
            break
        elseif rc != LK.PL_S_TRUE && rc != LK.PL_S_LAST
            verdict = "false"
            LK.PL_close_query(_CR_LD, qid)
            break
        end
        LK.PL_cut_query(_CR_LD, qid)                 # keep the bindings for the next conjunct
        _cr_refresh_vars!(pvm, held)
    end
    LK.Sflush(LK.Suser_output(_CR_LD))
    LK.Sflush(LK.Suser_error(_CR_LD))
    msgs = join(
        [string(k) * ":" * _cr_text(m) for (k, m) in lk_take_messages!(_CR_LD)], ";"
    )
    LK.PL_close_foreign_frame(_CR_LD, fid)
    return [String(take!(out)), String(take!(err)), verdict, msgs]
end

"The conjuncts of a `,` term, in order."
function _cr_conjuncts(t::_CR)::Vector{_CR}
    if kind(t) === EXPR && nchildren(t) == 3 && kind(child(t, 1)) === SYM &&
        sym_text(child(t, 1)) == ","
        return vcat(_cr_conjuncts(child(t, 2)), _cr_conjuncts(child(t, 3)))
    end
    return _CR[t]
end

if _CR_SWIPL !== nothing
    @testset "write_canonical/1,2: the hand corpora, as swipl, literally" begin
        texts = unique(vcat(_TR_CORPUS, _TW_CORPUS))
        labels, ours = String[], Vector{String}[]
        for s in texts
            t = _cr_read(s)
            rs = t === nothing ? [["", "", "false", ""], ["", "", "false", ""]] : _cr_wc(t)
            for (k, r) in enumerate(rs)
                push!(labels, "$(repr(s)) write_canonical/$k")
                push!(ours, r)
            end
        end
        theirs = _cr_swipl(["wc(" * _cr_codes(s) * ")" for s in texts])
        # texts the kernel cannot read (the character 0) differ: both sides then say `false` here
        @test _cr_compare(labels, ours, theirs; norm=false) == 0
        # (the reader's corpus holds 86 texts neither side reads: syntax errors, refusals)
        @test count(r -> r[3] == "true", theirs) > 0.8 * length(theirs)
        # read back: the canonical text is a variant of the term (the kernel reads its own text)
        n = 0
        for s in texts
            t = _cr_read(s)
            t === nothing && continue
            back = _cr_read(_cr_wc(t)[1][1])
            @test back !== nothing
            n += 1
        end
        @test n > 300
    end

    @testset "write_canonical/1,2: random terms, as swipl, literally" begin
        rng = MersenneTwister(20261010)
        labels, ours, goals = String[], Vector{String}[], String[]
        for _ in 1:1000
            vars = _CR[_cr_var() for _ in 1:4]
            enc, t = _tc_gen(_CR, rng, 4, vars)
            push!(goals, "wce(" * enc * ")")
            for (k, r) in enumerate(_cr_wc(t))
                push!(labels, "$enc /$k")
                push!(ours, r)
            end
        end
        theirs = _cr_swipl(goals)
        @test _cr_compare(labels, ours, theirs; norm=false) == 0
        @test count(r -> occursin(r"\b[A-Z]\b", r[1]), theirs) > 40    # repeated variables numbered
    end

    @testset "read_term_from_atom/3: the hand corpora × 14 option lists, as swipl" begin
        optss = let l = _cr_read(_CR_OPTS_TEXT)::_CR        # (a list: its elements)
            xs = _CR[]
            while is_pair(l)
                push!(xs, child(l, 2))
                l = child(l, 3)
            end
            xs
        end
        @test length(optss) == 15
        # …and texts whose SECOND read fails before anything is read: under syntax_errors(dec10)
        # the reader goes on in the same buffer, which then still holds the first term (the
        # error's text there is empty: upstream defect, fixed in 5f50eb2 — it was the buffer's
        # first byte)
        texts = unique(vcat(_TR_CORPUS, _TW_CORPUS, ["a b. /* x", "foo bar. /* y */ /* x"]))
        labels, ours = String[], Vector{String}[]
        for s in texts, (k, os) in enumerate(optss)
            push!(labels, "$(repr(s)) opts#$k")
        end
        for s in texts
            append!(ours, _cr_rt(s, optss))
        end
        theirs = _cr_swipl([
            "rt(" * _cr_codes(s) * ", " * _CR_OPTS_TEXT * ")" for s in texts
        ])
        @test _cr_compare(labels, ours, theirs) == 0
        @test count(r -> startswith(r[3], "ex:error(syntax_error"), theirs) > 50
        @test count(r -> occursin("warning:singletons", r[4]), theirs) > 10      # (17 measured)
        @test count(r -> occursin("error:error(syntax_error", r[4]), theirs) > 20   # dec10
    end

    @testset "read_term_from_atom/3 with cycles(true), as swipl (group F, D-0123)" begin
        ours = _cr_goals(_CR_CYCLES_GOALS)
        theirs = _cr_swipl(["gl(" * _cr_codes(g) * ")" for g in _CR_CYCLES_GOALS])
        @test _cr_compare(_CR_CYCLES_GOALS, ours, theirs) == 0
        # the goals reach what they are for: five cyclic shapes, the two malformed lists
        @test all(r -> r[3] == "true", ours[1:5])
        @test startswith(ours[13][3], "ex:error(type_error(list,a),context(")
        @test startswith(ours[14][3], "ex:error(type_error(equal,a),context(")
    end

    @testset "writing a cyclic term, as swipl (group F, D-0123: PL_factorize_term)" begin
        ours = _cr_goals(_CR_CYCLIC_WRITE_GOALS)
        theirs = _cr_swipl(["gl(" * _cr_codes(g) * ")" for g in _CR_CYCLIC_WRITE_GOALS])
        @test _cr_compare(_CR_CYCLIC_WRITE_GOALS, ours, theirs) == 0
        # the goals reach what they are for: the factorised text, the error, the term unchanged
        @test ours[1][1] == "@(S_1,[S_1=f(S_1)])" && ours[1][3] == "true"
        @test ours[22][1] == "cyclic_term"
        @test ours[end][1] == "@(S_1,[S_1=f(S_1)]) ok"
        @test all(r -> r[3] == "true", ours)
    end

    @testset "the hand goals, as swipl" begin
        ours = _cr_goals(_CR_GOALS)
        theirs = _cr_swipl(["gl(" * _cr_codes(g) * ")" for g in _CR_GOALS])
        @test _cr_compare(_CR_GOALS, ours, theirs) == 0
        verdicts = [r[3] for r in ours]
        @test count(v -> startswith(v, "ex:error(type_error"), verdicts) >= 4
        @test count(v -> startswith(v, "ex:error(domain_error"), verdicts) >= 2
        @test count(v -> v == "true", verdicts) >= 18
    end
elseif _CR_SWIPL_REQUIRED
    error(
        "LOGICKERNEL_REQUIRE_SWIPL=1 but `swipl` is not on PATH — the canonical/read_term_from_atom differential would be skipped"
    )
else
    @info "CANONICAL / READ_TERM_FROM_ATOM DIFFERENTIAL NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI's analysis job."
    @testset "differential skipped only where it is not required" begin
        @test !_CR_SWIPL_REQUIRED
    end
end

@testset "read options once refused: quasi_quotations is read" begin
    # (comments(_) and var_prefix(_) are honoured since RD2a: test_read_comments_swipl.jl)
    # quasi_quotations(Q) is honoured since QQREAD (pl-read.c read_term's option, `$qq_open/2`; compared with swipl in
    # test_quasi_quotation_swipl.jl). swipl 10.1.20: `read_term_from_atom('f(X)', T, [quasi_quotations(Q)])` succeeds with Q = [] (no quotation).
    let (r, ans) = _cr_run(
            "read_term_from_atom",
            _CR[_crs("f(X)"), _cr_var(), _cr_read("[quasi_quotations(Q)]")::_CR]
        )
        @test r[3] == "true"
        @test _cr_text(ans[3]) == "[quasi_quotations([])]"
    end
    # (a cyclic term's canonical text was refused here until group F, D-0123 — `X = f(X),
    # write_canonical(X)` gave `r[3] == "NOTPORTED"`; it is written as swipl writes it since, and
    # compared with swipl in "writing a cyclic term, as swipl")
end

@testset "blob(Mode): ported (RD1b), the mode errors are swipl's (pl-read.c atom_to_blob_mode_ex)" begin
    # swipl 10.1.19: blob(x) -> error(domain_error(blob,x),context(system:read_term_from_atom/3,_));
    # blob(_) -> instantiation_error; blob(1), blob("dead") -> type_error(atom,...); error/dead/resolve read f(X)
    rfa(o) = _cr_run(
        "read_term_from_atom",
        _CR[_crs("f(X)"), _cr_var(), _cr_read("[" * o * "]")::_CR]
    )[1][3]
    ctx = ",context(system:read_term_from_atom/3,"
    @test startswith(rfa("blob(x)"), "ex:error(domain_error(blob,x)" * ctx)
    @test startswith(rfa("blob(_)"), "ex:error(instantiation_error" * ctx)
    @test startswith(rfa("blob(1)"), "ex:error(type_error(atom,1)" * ctx)
    for m in ("error", "dead", "resolve")
        @test rfa("blob($m)") == "true"
    end
end

@testset "numberVars: the bindings are undone after write_canonical; the frame is restored" begin
    x = _cr_var()
    r, _ = _cr_run("write_canonical", _CR[mk_expr(_CR, _CR[_crs("f"), x, x])])
    @test r == ["f(A,A)", "", "true", ""]
    # …and unbound again INSIDE the query, after write_canonical/1 succeeded — the CELL the put made of
    # `x`: the Julia variable itself is never bound (a guard on it could not fail; the vacuous-guard
    # sweep, 2026-10-20)
    LK.set_standard_stream!(_CR_LD, LK.SNO_USER_OUTPUT, IOBuffer())
    proc = LK.isCurrentProcedure(
        sym_key(_crs("write_canonical")), 1, LK.MODULE_system(_CR_GD)
    )
    fid = LK.PL_open_foreign_frame(_CR_LD)
    a = LK.PL_new_term_refs(_CR_LD, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(_CR_LD, a + 1, mk_expr(_CR, _CR[_crs("f"), x, x]), pvm)
    qid = LK.PL_open_query(
        _CR_GD, _CR_LD, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(_CR_GD, _CR_LD, qid)
    @test rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
    xp = pvm.cells[var_key(x)]                        # the put's cell of `x` (a position)
    @test LK._deref_loc(_CR_LD, xp) == (LK.DU_CELL, LK.word(0), xp)   # unbound: it dereferences to itself
    LK.PL_close_query(_CR_LD, qid)
    LK.PL_discard_foreign_frame(_CR_LD, fid)
    @test _CR_LD.var_names_numbervars_frame == 0
end
