# ORIGINAL: the stack limit's error against swipl 10.1.16 (V5d), and what the kernel does where upstream ends the process; upstream's own unit is in test/core_lang/test_resource_error.jl.
# test/core_lang/test_stack_overflow_swipl.jl — V5d's gate (port_inventory row V5; user, 2026-10-07):
#   * three programs that overflow the local stack — through choice points (SWI's own
#     `local_overflow`), a non-tail recursion that builds a term, and one that does not — run through
#     the query API under a limit of 1 000 000 bytes (the kernel's: 125 000 positions of the local
#     stack alone) and consulted by swipl under `stack_limit` 1 000 000: the FORMAL identical,
#     `resource_error(stack)`, and the context: in both a `stack_overflow{…}` dict; its fixed keys the same
#     set (the optional one, `cycle`, `non_terminating` or `stack`, among them), `stack_limit` the same
#     value. The other
#     values are each system's own sizes and counts (test_overflow_context_swipl.jl compares their relations).
#     KNOWN DIFFERENCE, the row r(a) alone (audit D-1172 (3); closer G1-D; checklist item in docs/architecture.md):
#     its optional key is `stack` in the kernel and `non_terminating` in swipl;
#   * recovery: after the error the same local data runs the next query, its spare reserved again;
#   * a SECOND overflow before the first is recovered from: upstream ends the process; the kernel
#     throws upstream's message and marks the local data unusable — every later query on it is
#     refused, while a fresh local data on the same database runs (user, 2026-10-07).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "overflow_ctx_common.jl"))
const _SO = lk_term_type(Union{Int64, Float64, String})
_sos(x) = lk_sym(_SO, Symbol(x))
_sof(f, xs::_SO...) = mk_expr(_SO, _SO[_sos(f), xs...])
_soconj(a::_SO, b::_SO) = _sof(",", a, b)
const _SOX = lk_var(_SO, UInt64(1))

# the clauses, as both systems load them: Prolog text, and the kernel's (head, body)
const _SO_PROGRAM = [
    ("choice.", _sos("choice"), nothing),
    ("choice.", _sos("choice"), nothing),
    ("local_overflow :- choice, local_overflow.", _sos("local_overflow"),
        _soconj(_sos("choice"), _sos("local_overflow"))),
    ("z.", _sos("z"), nothing),
    (
        "r(X) :- r(f(X)), z.",
        _sof("r", _SOX),
        _soconj(_sof("r", _sof("f", _SOX)), _sos("z"))
    ),
    ("s(X) :- s(X), z.", _sof("s", _SOX), _soconj(_sof("s", _SOX), _sos("z")))
]
# the goals: (Prolog text, predicate name, its argument or nothing)
const _SO_GOALS = [
    ("local_overflow", "local_overflow", nothing), ("r(a)", "r", _sos("a")),
    ("s(a)", "s", _sos("a"))
]
const _SO_LIMIT_BYTES = 1_000_000

"A database holding the program, and a local data of its own under the limit."
function _sodb()
    gd = LK.PL_global_data{_SO}()
    ld = LK.PL_local_data{_SO}(gd)
    user = LK.MODULE_user(gd)
    for (_, h, b) in _SO_PROGRAM
        name, ar = kind(h) === SYM ? (h, 0) : (child(h, 1), nchildren(h) - 1)
        pr = LK.lookupProcedure(name, ar, user)
        cl = LK.compileClause(gd, ld, h, b, pr, user)
        LK.assertDefinition!(gd, pr.definition, cl::LK.Clause{_SO}, LK.CL_END)
    end
    ld.stacks_limit = _SO_LIMIT_BYTES ÷ 8
    return gd, ld
end

"Goal `name(arg)` (or `name`) through the query API: `(rc, formal, context)`, nothing for no ball."
function _sorun(gd, ld, name::String, arg)
    ar = arg === nothing ? 0 : 1
    proc = LK.lookupProcedure(_sos(name), ar, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, ar)
    ar == 1 && (LK.putSlotValue!(ld, a + 1, arg))
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    ex = LK.PL_exception(ld, qid)
    ball = ex == 0 ? nothing : lk_answer(ld, ex)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    ball === nothing && return (rc, nothing, nothing)
    return (rc, child(ball, 2), child(ball, 3))
end

"A context as the swipl side writes it: `dict(Tag) | stack_limit | keys`, sorted; `other` for no such dict."
function _sokind(c::_SO)::String
    d = ovf_ctx(_SO, c)
    d === nothing && return "other"
    ks = collect(keys(d.values))
    d.optional === nothing || push!(ks, d.optional.key)
    sort!(ks)
    return "dict($(d.tag)) | $(get(d.values, "stack_limit", -1)) | $(join(ks, ','))"
end

const _SO_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)
const _SO_SWIPL_REQUIRED = get(ENV, "LOGICKERNEL_REQUIRE_SWIPL", "") == "1"

"swipl's outcome of each goal under the limit: `formal | dict(Tag) | stack_limit | keys`, one line each."
function _soswipl()::Vector{String}
    prog = IOBuffer()
    println(prog, ":- initialization(main, main).")
    foreach(((t, _, _),) -> println(prog, t), _SO_PROGRAM)
    print(
        prog,
        raw"""
        kind(C, K) :- ( is_dict(C, T), dict_pairs(C, _, Ps), forall(member(_-V, Ps), (V = [_|_] ; integer(V))),
                        pairs_keys(Ps, Ks), atomic_list_concat(Ks, ',', KA), get_dict(stack_limit, C, L)
                      -> format(atom(K), "dict(~w) | ~w | ~w", [T, L, KA])
                      ; K = other ).
        r1(G) :- catch(( G -> writeln(no_error) ; writeln(no_error) ), error(F, C),
                       ( kind(C, K), write_canonical(F), write(' | '), writeln(K) )).
        """
    )
    println(
        prog, "main :- set_prolog_flag(stack_limit, $(_SO_LIMIT_BYTES)), ",
        join(("r1($t)" for (t, _, _) in _SO_GOALS), ", "), "."
    )
    out = mktempdir() do d
        f = joinpath(d, "overflow.pl")
        write(f, String(take!(prog)))
        read(`swipl -q $f`, String)
    end
    return split(chomp(out), '\n')
end

@testset "the stack limit's error, against swipl (formal, dict tag, keys and stack_limit; r(a)'s optional key a known difference)" begin
    ours = String[]
    for (_, name, arg) in _SO_GOALS
        gd, ld = _sodb()
        rc, formal, ctx = _sorun(gd, ld, name, arg)
        @test rc == LK.PL_S_EXCEPTION
        push!(
            ours,
            "$(lk_name(child(formal, 1)))($(lk_name(child(formal, 2)))) | $(_sokind(ctx))"
        )
    end
    # pinned: the `stack_overflow` dict for a local and a global overflow alike (r(a), which lays out a term,
    # meets the one limit at a global site — D-0036), its eight keys, and stack_limit 976 (1 000 000 bytes in
    # KiB; swipl 10.1.20 answers 976 too). The optional key as swipl 10.1.20 chose it, measured 2026-12-01:
    # local_overflow `cycle`, r(a) `non_terminating`, s(a) `cycle`. KNOWN DIFFERENCE for r(a) alone (audit
    # D-1172 (3); closer G1-D; checklist item in docs/architecture.md): the kernel's answer there is `stack`
    want = String[
        "resource_error(stack) | dict(stack_overflow) | 976 | " *
        join(sort!([OVF_KEYS; k]), ',') for k in ("cycle", "stack", "cycle")
    ]
    @test ours == want
    if _SO_SWIPL !== nothing
        theirs = _soswipl()
        @test length(theirs) == length(_SO_GOALS)
        for ((goal, _, _), o, t) in zip(_SO_GOALS, ours, theirs)
            of, od, ol, oks = split(o, " | ")
            tf, td, tl, tks = split(t, " | ")
            @test of == tf                          # the formal, exactly
            @test od == td                          # the tag
            @test ol == tl                          # stack_limit, the same KiB
            if goal == "r(a)"                       # the known difference, this row BY NAME: swipl 10.1.20
                # answers `non_terminating` where the kernel answers `stack`; the other keys are compared
                @test sort(replace(split(oks, ','), "stack" => "non_terminating")) ==
                    split(tks, ',')
            else
                @test oks == tks                    # the keys, the optional one too
            end
        end
    elseif _SO_SWIPL_REQUIRED
        @test _SO_SWIPL !== nothing                 # LOGICKERNEL_REQUIRE_SWIPL=1
    end
end

@testset "after the error: the next query runs, the spare reserved again" begin
    gd, ld = _sodb()
    rc, _, _ = _sorun(gd, ld, "local_overflow", nothing)
    @test rc == LK.PL_S_EXCEPTION
    @test ld.outofstack === nothing && !ld.exception_processing && ld.exception_term == 0
    @test ld.local_spare == ld.local_def_spare
    # trimStacks(resize) shrank the local stack the overflow grew (GROW_TRIM, D-0049): back below half the
    # limit it hit, the global and trail spares whole
    @test ld.lMax + ld.local_spare < ld.stacks_limit ÷ 2
    @test ld.global_spare == ld.global_def_spare && ld.trail_spare == ld.trail_def_spare
    @test _sorun(gd, ld, "z", nothing)[1] == LK.PL_S_LAST
    # and overflows again, cleanly — only when recovered: with `exception.processing` stuck, every
    # overflow stretches the limit by 1 MiB more (grow_stacks' error condition), without end
    if !ld.exception_processing
        @test _sorun(gd, ld, "r", _sos("a"))[1] == LK.PL_S_EXCEPTION
    end
end

@testset "a second overflow before recovery: the local data is unusable, later queries refused" begin
    gd, ld = _sodb()
    # the first overflow's flag still set, as when a handler overflows again before the error is
    # recovered from (no catch/3 runs one until V9)
    ld.outofstack = :local                          # LD->outofstack = (Stack)&LD->stacks.local
    err = try
        _sorun(gd, ld, "local_overflow", nothing)
        nothing
    catch e
        e
    end
    @test err isa ErrorException &&
        occursin("failed to recover from local-overflow", err.msg) &&
        occursin("Sorry, cannot continue", err.msg)
    @test ld.unusable && ld.query == 0              # the query abandoned, the engine marked
    refused = try
        _sorun(gd, ld, "z", nothing)
        nothing
    catch e
        e
    end
    @test refused isa ErrorException && occursin("unusable", refused.msg)
    @test ld.query == 0 && ld.nqueries == 0
    # the database is not broken: a fresh local data runs on it
    ld2 = LK.PL_local_data{_SO}(gd)
    @test _sorun(gd, ld2, "z", nothing)[1] == LK.PL_S_LAST
end
