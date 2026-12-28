# ORIGINAL: the stack overflow's context, a dict, against swipl; and white-box rows for what builds it.
# test/core_lang/test_overflow_context_swipl.jl — `push_overflow_context`, `env_frames` and `choice_points`
# (src/pl-alloc.jl, step 1 of 2):
#   * one Prolog text, loaded by both systems under a stack limit of 1 MiB; three overflows caught and the
#     context read IN PROLOG: the tag, the seven fixed keys and their value types, `stack_limit`, a key that
#     is not there, and the RELATIONS between the sizes and counts. The values themselves are each system's
#     own, so no depth, count or size is compared as a number. `get_dict/3` is asked for each key BOUND:
#     its search is binary, over the pairs sorted by their key words.
#       - `ov_lo` (a choice point at every level): frames and choice points both follow the depth;
#       - `ov_s(a)` (a non-tail recursion): frames follow the depth, the choice points stay few;
#       - `ov_g(a)` (a last call that builds a term): frames and choice points stay few while the depth
#         grows, and the global stack is the larger one.
#     Both dicts have 8 keys: the seven and one of `cycle`, `non_terminating` or `stack`;
#   * white-box, with `push_overflow_context` called directly and the stacks laid by hand: with no frame the
#     six keys; `globalused` counts the stack without the dict; `localused`, `trailused` and `globalused`
#     each read its own stack; the pairs are sorted by their key words; `env_frames`, `choice_points`,
#     `depth`, `environments` and `choicepoints` over one, two and three nested queries.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))
include(joinpath(@__DIR__, "overflow_ctx_common.jl"))

"1 MiB, in bytes: swipl's `stack_limit`; the kernel's is in words of 8 bytes."
const _OV_LIMIT_BYTES = 1_048_576

const _OV_PROG = """
ov_choice.
ov_choice.
ov_lo :- ov_choice, ov_lo.
ov_z.
ov_s(X) :- ov_s(X), ov_z.
ov_g(X) :- ov_g(f(X)).
ov_goal(lo, ov_lo).
ov_goal(s, ov_s(a)).
ov_goal(g, ov_g(a)).
ov_fx(choicepoints).
ov_fx(environments).
ov_fx(depth).
ov_fx(trailused).
ov_fx(globalused).
ov_fx(localused).
ov_fx(stack_limit).
ov_shape(V, int) :- integer(V), !.
ov_shape(_, other).
ov_yn(G, yes) :- call(G), !.
ov_yn(_, no).
ov_ctx(W, C) :- ov_goal(W, G), catch(G, error(resource_error(stack), C), true).
ov_row(W, T, Shapes, Limit, Miss, Rels) :-
    ov_ctx(W, C), is_dict(C, T),
    findall(K-S, (ov_fx(K), get_dict(K, C, V), ov_shape(V, S)), Shapes),
    get_dict(stack_limit, C, Limit),
    ( get_dict(ov_nokey, C, _) -> Miss = found ; Miss = none ),
    get_dict(depth, C, D), get_dict(environments, C, E), get_dict(choicepoints, C, Ch),
    get_dict(localused, C, L), get_dict(globalused, C, Gl),
    ov_rels(W, D, E, Ch, L, Gl, Rels).
ov_rels(lo, D, E, Ch, L, Gl, [A, B, C, F, H]) :-
    ov_yn(D > 1000, A), ov_yn(D - E < 16, B), ov_yn(abs(E - Ch) < 16, C),
    ov_yn(E > 1000, F), ov_yn(L > Gl, H).
ov_rels(s, D, E, Ch, L, Gl, [A, B, C, F, H]) :-
    ov_yn(D > 1000, A), ov_yn(D - E < 16, B), ov_yn(Ch < 16, C),
    ov_yn(E > 1000, F), ov_yn(L > Gl, H).
ov_rels(g, D, E, Ch, L, Gl, [A, B, C, F, H]) :-
    ov_yn(D > 1000, A), ov_yn(E < 16, B), ov_yn(Ch < 16, C),
    ov_yn(D - E > 1000, F), ov_yn(Gl > L, H).
ov_nkeys(W, N) :- ov_ctx(W, C), findall(K, get_dict(K, C, _), Ks), length(Ks, N).
ov_c1 :- ov_c2, ov_z.
ov_c2 :- ov_c3, ov_z.
ov_c3 :- ov_c4, ov_z.
ov_c4 :- ov_c5, ov_z.
ov_c5 :- ov_c6, ov_z.
ov_c6 :- ov_c7, ov_z.
ov_c7 :- ov_c8, ov_z.
ov_c8 :- ov_g(a), ov_z.
ov_key(cycle).
ov_key(non_terminating).
ov_key(stack).
ov_top(Keys, N, Goals) :-
    catch(ov_c1, error(resource_error(stack), C), true),
    findall(K, (ov_key(K), get_dict(K, C, _)), Keys),
    get_dict(stack, C, L), length(L, N), ov_names(L, Goals).
ov_names([], []).
ov_names([frame(_, _:G, _)|T], [Name/A|R]) :- functor(G, Name, A), ov_names(T, R).
"""

const _OV_WHICH = ("lo", "s", "g")

"A row's line as swipl 10.1.20 writes it under 1 MiB: the same in both systems."
_ov_row_line(w::String)::String =
    "ov_row($w,stack_overflow,[-(choicepoints,int),-(environments,int),-(depth,int)," *
    "-(trailused,int),-(globalused,int),-(localused,int),-(stack_limit,int)],1024,none," *
    "[yes,yes,yes,yes,yes]) det"

"A database holding `_OV_PROG`, its limit 1 MiB."
function _ov_db()::_RDB
    db = _RDB()
    f = joinpath(mktempdir(), "ov.pl")
    write(f, _OV_PROG)
    st, _ = LK.load_file!(db.gd, db.ld, f)
    @assert st === :ok "test_overflow_context_swipl: the program did not load: $st"
    db.ld.stacks_limit = _OV_LIMIT_BYTES ÷ 8
    return db
end

_ov_row_goals() = _R[
    _rf("ov_row", _rs(w), _rv(60), _rv(61), _rv(62), _rv(63), _rv(64)) for w in _OV_WHICH
]
_ov_nkeys_goals() = _R[_rf("ov_nkeys", _rs(w), _rv(60)) for w in _OV_WHICH]

"swipl's lines for `goals` over `_OV_PROG` under the same limit."
_ov_swipl(goals) = _rswipl(
    Tuple{_R, Union{Nothing, _R}}[], goals;
    extra=":- set_prolog_flag(stack_limit, $(_OV_LIMIT_BYTES)).\n" * _OV_PROG
)

"`lines` of one answer a goal, each followed by `end`."
_ov_ended(lines::Vector{String})::Vector{String} = String[
    x for l in lines for x in (l, "end")
]

@testset "the context read in Prolog, as swipl: tag, keys, value types, stack_limit, relations" begin
    goals = _ov_row_goals()
    ours = _rlines(_ov_db(), goals)
    @test ours == _ov_ended([_ov_row_line(w) for w in _OV_WHICH])
    if _R_SWIPL
        theirs = _ov_swipl(goals)
        @test ours == theirs
        ours == theirs || @info "overflow-context differential" ours theirs
    elseif _R_SWIPL_REQUIRED
        @test false
    end
end

@testset "8 keys, as swipl: the seven fixed ones and one optional" begin
    goals = _ov_nkeys_goals()
    @test _rlines(_ov_db(), goals) ==
        _ov_ended(["ov_nkeys($w,8) det" for w in _OV_WHICH])
    if _R_SWIPL
        @test _ov_swipl(goals) == _ov_ended(["ov_nkeys($w,8) det" for w in _OV_WHICH])
    elseif _R_SWIPL_REQUIRED
        @test false
    end
end

# Nine frames and more are on the stack here, none repeating (`ov_g`'s last call replaces its own
# frame), so the optional key is `stack`; it shows the top five.
@testset "the stack key: the top five frames of more than five, as swipl" begin
    goals = _R[_rf("ov_top", _rv(60), _rv(61), _rv(62))]
    want = _ov_ended([
        "ov_top([stack],5,[/(ov_g,1),/(ov_c8,0),/(ov_c7,0),/(ov_c6,0),/(ov_c5,0)]) det"
    ])
    @test _rlines(_ov_db(), goals) == want
    if _R_SWIPL
        @test _ov_swipl(goals) == want
    elseif _R_SWIPL_REQUIRED
        @test false
    end
end

# ── white-box ───────────────────────────────────────────────────────────────────────────────────
# `push_overflow_context` called directly, with the stacks laid by hand: no Prolog program places gTop,
# or reads the counts of a query that has not been advanced.

"The keys in the order `push_overflow_context` writes them, `depth` only with a frame."
const _OV_PUSH_ORDER = [
    "stack_limit", "localused", "globalused", "trailused", "depth", "environments",
    "choicepoints"
]

"""
The keys' atom words, in push order. All seven are built-in atoms, their words in the order of the table in
src/pl-atom.jl, which is not the push order: only the sort puts the pairs in the order of their words.
"""
_ov_key_words!(ld)::Vector{LK.word} =
    LK.word[LK._atom_word!(ld, _rs(k)) for k in _OV_PUSH_ORDER]

"The context `push_overflow_context` lays now: the cells it took, and its exported values."
function _ov_push(ld)
    t = LK.PL_new_term_ref(ld)                    # before the context: the reference's own cell
    g0 = ld.gTop
    w = LK.push_overflow_context(ld, :global)
    cells = ld.gTop - g0
    ld.slots[t + 1] = w
    return (cells=cells, ctx=ovf_ctx(_R, lk_answer(ld, t)))
end

"The key words of the dict `w`, in the order its pairs are in."
function _ov_dict_keys(ld, w::LK.word)::Vector{LK.word}
    p = LK.valPtr(w)
    n = LK.arityFunctor(ld.functors, ld.gstack[p]) ÷ 2
    return LK.word[ld.gstack[p + 3 + 2 * i] for i in 0:(n - 1)]
end

@testset "no frame: six keys, 14 cells, globalused without the dict, sorted by key word" begin
    db = _RDB()
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    pushed = _ov_key_words!(ld)
    @test !issorted(pushed)                       # (the guard: the push order is not the sorted one)
    ld.stacks_limit = 125_000                     # 1 000 000 bytes: 976 KiB, rounded down
    t = LK.PL_new_term_ref(ld)                    # before the padding: the reference's own cell
    pad = mod(127 - ld.gTop, 128)
    pad > 0 && LK.allocGlobalCells!(ld, pad)
    g = ld.gTop
    @test mod(g, 128) == 127
    # (the guard: the dict's 14 cells counted would read one KiB more)
    @test 8 * (g + 14) ÷ 1024 == 8 * g ÷ 1024 + 1
    localused = 8 * ld.lTop ÷ 1024
    trailused = 8 * length(ld.trail) ÷ 1024
    @test ld.environment_frame == 0 && ld.BFR == 0
    w = LK.push_overflow_context(ld, :global)
    @test ld.gTop - g == 14                       # the functor, the tag and six pairs
    ld.slots[t + 1] = w
    c = ovf_ctx(_R, lk_answer(ld, t))
    @test c !== nothing
    if c !== nothing
        @test c.tag == "stack_overflow"
        @test sort!(collect(keys(c.values))) == OVF_KEYS_NOFRAME
        @test c.values["globalused"] == 8 * g ÷ 1024
        @test c.values["localused"] == localused
        @test c.values["trailused"] == trailused
        @test c.values["stack_limit"] == 976
        @test c.values["environments"] == 0 && c.values["choicepoints"] == 0
    end
    ks = _ov_dict_keys(ld, w)
    @test length(ks) == 6 && issorted(ks; lt=(<=))  # strictly ascending
    @test Set(ks) == Set(pushed[[1, 2, 3, 4, 6, 7]])
    for k in ks
        @test LK.dict_lookup_ptr(ld, w, k) !== nothing
    end
    @test LK.dict_lookup_ptr(ld, w, pushed[5]) === nothing      # `depth`: no frame
end

@testset "localused, trailused and globalused: each its own stack" begin
    db = _RDB()
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    refs = LK.PL_new_term_refs(ld, 640)           # older than the frame below
    LK.PL_open_foreign_frame(ld)                  # so their bindings are trailed
    a = _rs("a")
    for i in 0:299
        @assert LK.PL_unify_atom(ld, refs + i, a)
    end
    ld.global_size += 2000                        # the modelled size, which push_overflow_context tests
    LK.allocGlobalCells!(ld, 2000)
    @test length(ld.trail) >= 300
    t = LK.PL_new_term_ref(ld)
    want = (
        localused=8 * ld.lTop ÷ 1024, globalused=8 * ld.gTop ÷ 1024,
        trailused=8 * length(ld.trail) ÷ 1024
    )
    @test allunique(values(want)) && minimum(values(want)) >= 1    # (the guard: three numbers)
    ld.slots[t + 1] = LK.push_overflow_context(ld, :local)
    c = ovf_ctx(_R, lk_answer(ld, t))
    @test c !== nothing
    if c !== nothing
        @test c.values["localused"] == want.localused
        @test c.values["globalused"] == want.globalused
        @test c.values["trailused"] == want.trailused
    end
end

@testset "env_frames and choice_points over nested queries; depth and the two counts" begin
    db = _ov_db()
    ld = db.ld
    ld.stacks_limit = LK.STACK_LIMIT_DEFAULT
    proc = _rproc(db, _rs("ov_z"))
    @test ld.environment_frame == 0 && ld.BFR == 0 && ld.query == 0
    @test LK.env_frames(ld, 0) == 0 && LK.choice_points(ld, 0) == 0
    opened = Tuple{Int, Int}[]                    # (query, foreign frame)
    # by the source, a query opened and not advanced adds two frames (its frame and its top frame) and
    # one choice point; its frame's level is two more than the one below: 1, 3, 5
    for k in 1:3
        fid = LK.PL_open_foreign_frame(ld)
        args = LK.PL_new_term_refs(ld, 0)
        qid = LK.PL_open_query(db.gd, ld, nothing, LK.PL_Q_NORMAL, proc, args)
        @test qid != 0
        push!(opened, (qid, fid))
        @test LK.env_frames(ld, ld.environment_frame) == 2k
        @test LK.choice_points(ld, ld.BFR) == k
        inner = LK.PL_open_foreign_frame(ld)
        # (the guard: these rows go the low-room way, pl-alloc.c:617-625 at 18168e62: a local stack
        # that has not grown has less room than the spare and `LOCAL_MARGIN`)
        @test ld.lMax - ld.lTop < ld.local_def_spare + LK.LOCAL_MARGIN
        r = _ov_push(ld)
        # the functor, the tag and eight pairs (18); the optional key's list, at most 5 frames, each a
        # list cell of 3 and, every predicate here of arity 0, a `frame/3` of 4 and `Module:Goal` of 3
        @test r.cells == 18 + 10 * min(2k, 5)
        @test r.ctx !== nothing
        if r.ctx !== nothing
            @test sort!(collect(keys(r.ctx.values))) == OVF_KEYS
            @test r.ctx.values["depth"] == 2k - 1
            @test r.ctx.values["environments"] == 2k
            @test r.ctx.values["choicepoints"] == k
            # too few frames for a repetition: the top of the stack, from the current frame down
            @test r.ctx.optional !== nothing
            if r.ctx.optional !== nothing
                @test r.ctx.optional.key == "stack"
                @test length(r.ctx.optional.frames) == min(2k, 5)
                @test r.ctx.optional.frames[1].level == 2k - 1
            end
        end
        LK.PL_discard_foreign_frame(ld, inner)
    end
    for (k, (qid, fid)) in zip(3:-1:1, reverse(opened))
        @test LK.env_frames(ld, ld.environment_frame) == 2k
        @test LK.choice_points(ld, ld.BFR) == k
        LK.PL_close_query(ld, qid)
        LK.PL_discard_foreign_frame(ld, fid)
    end
    @test ld.query == 0 && ld.environment_frame == 0 && ld.BFR == 0
end

# `push_overflow_context` calls `top_of_stack` at two places and the LOCAL stack's room chooses
# (pl-alloc.c:617-629 at 18168e62). The rows above go the low-room way; these grow the stack first and
# go the other. Five is upstream's bound at both places (:624, :627); a program cannot choose the way,
# so swipl is asked above only for the bound.
@testset "the stack key with room on the local stack: the top five frames there too" begin
    db = _ov_db()
    ld = db.ld
    ld.stacks_limit = LK.STACK_LIMIT_DEFAULT
    proc = _rproc(db, _rs("ov_z"))
    opened = Tuple{Int, Int}[]                    # (query, foreign frame)
    for _ in 1:3
        fid = LK.PL_open_foreign_frame(ld)
        args = LK.PL_new_term_refs(ld, 0)
        qid = LK.PL_open_query(db.gd, ld, nothing, LK.PL_Q_NORMAL, proc, args)
        @test qid != 0
        push!(opened, (qid, fid))
    end
    need = ld.local_def_spare + LK.LOCAL_MARGIN
    @test ld.lMax - ld.lTop < need                # (the guard: not grown yet)
    LK.growStacks(ld, need, 0, 0)
    inner = LK.PL_open_foreign_frame(ld)
    @test ld.lMax - ld.lTop >= need + 1           # (the guard: still there after the reference below)
    @test LK.env_frames(ld, ld.environment_frame) == 6      # (the guard: more than five)
    r = _ov_push(ld)
    @test r.cells == 18 + 10 * 5                  # as above: ten cells a frame of arity 0
    @test r.ctx !== nothing
    if r.ctx !== nothing
        @test sort!(collect(keys(r.ctx.values))) == OVF_KEYS
        @test r.ctx.values["environments"] == 6
        @test r.ctx.optional !== nothing
        if r.ctx.optional !== nothing
            @test r.ctx.optional.key == "stack"
            @test length(r.ctx.optional.frames) == 5
            @test r.ctx.optional.frames[1].level == 5
        end
    end
    LK.PL_discard_foreign_frame(ld, inner)
    for (qid, fid) in reverse(opened)
        LK.PL_close_query(ld, qid)
        LK.PL_discard_foreign_frame(ld, fid)
    end
    @test ld.query == 0 && ld.environment_frame == 0
end
