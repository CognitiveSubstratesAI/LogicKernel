# ORIGINAL: white-box rows of S13TGTF: the changes of pl-fli.c, pl-error.c and their headers from V10.1.21 to af9e2e7e (11.1.0), on an
# unbooted database: which foreign interface functions check their term references, and the module a foreign function gets. No Prolog goal
# reaches them; every expected value is read from the C function named in the testset (`git show af9e2e7e:src/<file>`).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-error.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
const _SYF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_syfa(x::String) = lk_sym(_SYF, Symbol(x))

"A fresh engine without a boot and its database, a foreign frame open."
function _syf_engine()
    gd = LK.setupProlog(_SYF)
    ld = LK.PL_local_data{_SYF}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"A frame at `base` running the predicate `syf_pred/arity` of module `m`."
function _syf_frame(gd, ld, m, arity::Int, base::Int)
    def = LK.lookupProcedure(_syfa("syf_pred"), arity, m).definition
    fr = LK.pushFrame!(ld, base)
    ld.frames[fr].predicate = def
    ld.frames[fr].parent = 0
    return fr
end

# the stubs that are new, each with the handle to check: `(name, stub)`
const _SYF_STUBS = (
    ("PL_compare", (ld, t) -> LK.PL_compare_api(ld, t, t)),
    ("PL_cons_functor_v", (ld, t) -> LK.PL_cons_functor_v_api(ld, t, ld.functor_dot2, 0)),
    ("PL_skip_list", (ld, t) -> LK.PL_skip_list_api(ld, t)),
    ("PL_is_integer", (ld, t) -> LK.PL_is_integer_api(ld, t)),
    ("PL_put_nil", (ld, t) -> LK.PL_put_nil_api(ld, t)),
    ("PL_uninstantiation_error", (ld, t) -> LK.PL_uninstantiation_error_api(ld, t)),
    ("PL_type_error", (ld, t) -> LK.PL_type_error_api(ld, "list", t)),
    ("PL_domain_error", (ld, t) -> LK.PL_domain_error_api(ld, "natural", t)),
    ("PL_existence_error", (ld, t) -> LK.PL_existence_error_api(ld, "thing", t)),
    ("PL_permission_error", (ld, t) -> LK.PL_permission_error_api(ld, "see", "thing", t)),
    ("PL_get_integer_ex", (ld, t) -> LK.PL_get_integer_ex_api(ld, t)),
    ("PL_get_bool_ex", (ld, t) -> LK.PL_get_bool_ex_api(ld, t)),
    ("PL_get_char_ex", (ld, t) -> LK.PL_get_char_ex_api(ld, t, false)),
    ("PL_unify_list_ex", (ld, t) -> LK.PL_unify_list_ex_api(ld, t, 0, 0)),
    ("PL_unify_nil_ex", (ld, t) -> LK.PL_unify_nil_ex_api(ld, t)),
    ("PL_get_list_ex", (ld, t) -> LK.PL_get_list_ex_api(ld, t, 0, 0)),
    ("PL_get_nil_ex", (ld, t) -> LK.PL_get_nil_ex_api(ld, t)),
    ("PL_unify_bool_ex", (ld, t) -> LK.PL_unify_bool_ex_api(ld, t, true))
)

@testset "syf1: the API stubs of 11.1.0 check their reference: $name" for (name, f) in
                                                                          _SYF_STUBS

    _, ld = _syf_engine()
    @test LK.validateAPI(ld)
    text = handle_text(() -> f(ld, -1), ld)
    @test text !== nothing && endswith(text, "term_t -1 (out of range)")
    t = LK.PL_new_term_refs(ld, 2)                          # the last reference is given back to the stack: only one below it is marked
    LK.PL_free_term_ref(ld, t)
    text = handle_text(() -> f(ld, t), ld)
    @test text !== nothing && endswith(text, "term_t $t (freed)")
end

@testset "syf2: the second and third references of the list stubs" begin
    _, ld = _syf_engine()
    t = LK.PL_new_term_refs(ld, 4)
    LK.PL_cons_list(ld, t, t + 1, t + 2)
    for f in (LK.PL_unify_list_ex_api, LK.PL_get_list_ex_api),
        (h, tl) in ((-5, t + 3), (t + 3, -5))

        text = handle_text(() -> f(ld, t, h, tl), ld)
        @test text !== nothing && endswith(text, "term_t -5 (out of range)")
    end
end

@testset "syf3: a stub answers as its LD form" begin
    _, ld = _syf_engine()
    t = LK.PL_new_term_refs(ld, 4)
    LK.PL_put_integer(ld, t, 1)
    LK.PL_put_integer(ld, t + 1, 2)
    @test LK.PL_compare_api(ld, t, t + 1) == -1 && LK.PL_compare_api(ld, t + 1, t) == 1
    @test LK.PL_is_integer_api(ld, t)
    @test LK.PL_get_integer_ex_api(ld, t + 1) == 2
    @test LK.PL_cons_functor_v_api(ld, t + 2, ld.functor_dot2, t)       # '[|]'(1, 2)
    @test LK.PL_get_list_ex_api(ld, t + 2, t + 3, t + 2)
    @test LK.PL_get_integer(ld, t + 3) == 1 && LK.PL_get_integer(ld, t + 2) == 2
    @test LK.PL_put_nil_api(ld, t + 2) && LK.PL_get_nil_ex_api(ld, t + 2) &&
        LK.PL_unify_nil_ex_api(ld, t + 2)
    @test LK.PL_skip_list_api(ld, t + 2) == (LK.PL_LIST, 0)
    @test !LK.PL_is_integer_api(ld, t + 2)
end

@testset "syf4: the LD forms take an argument of a frame, which is no foreign reference" begin
    gd, ld = _syf_engine()
    b = ld.lTop
    fr = _syf_frame(gd, ld, LK.MODULE_system(gd), 2, b)
    ld.environment_frame = fr
    ld.lTop = LK.argFrameP(b, 2)
    a = LK.argFrameP(b, 0)
    ld.slots[a + 1] = LK.consInt(1)
    ld.slots[a + 2] = ld.atom_nil_w
    LK.PL_open_foreign_frame(ld)
    check = LK.PL_new_term_ref(ld)
    @test handle_text(() -> LK.PL_compare_api(ld, -1, a), ld) !== nothing     # the checks are on
    for f in (
        () -> LK.PL_compare(ld, a, a), () -> LK.PL_is_integer(ld, a),
        () -> LK.PL_skip_list(ld, a),
        () -> LK.PL_cons_list_v(ld, check, 2, a),
        () -> LK.PL_cons_functor_v(ld, check, ld.functor_dot2, a)
    )
        @test handle_text(f, ld) === nothing
    end
    @test LK.PL_skip_list(ld, a + 1) == (LK.PL_LIST, 0)
    # a reference out of range is not looked at: no check was left behind
    @test handle_text(() -> LK.PL_cons_list_v(ld, check, 0, -5), ld) === nothing
end

@testset "syf5: the context module foreign code gets is pinned (pl-fli.c pinnedContextModule)" begin
    gd, ld = _syf_engine()
    @test LK.pinnedContextModule(gd, ld, 0) === LK.MODULE_user(gd)
    pinned(m) = (@atomic m.gc_flags) & LK.MG_PINNED != 0
    unpin!(m) = @atomic m.gc_flags &= ~LK.MG_PINNED
    m = LK.lookupModule(gd, _syfa("syf_m"))
    b = ld.lTop
    ld.environment_frame = _syf_frame(gd, ld, m, 0, b)
    ld.lTop = LK.argFrameP(b, 0)
    LK.PL_open_foreign_frame(ld)
    raw, plain = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, raw, _syfa("goal"))
    calls = (
        (
            "PL_strip_module",
            () -> LK.PL_strip_module(gd, ld, raw, 0, plain) == (true, m.index),
            true
        ),
        (
            "PL_strip_module_ex",
            () -> LK.PL_strip_module_ex(gd, ld, raw, 0, plain) == (true, m.index),
            true
        ),
        ("resolveModule", () -> LK.resolveModule(gd, ld, nothing) === m, true),
        (
            "PL_strip_module_ref",
            () ->
                LK.PL_strip_module_ref(gd, ld, raw, 0, plain, 0) ===
                (true, m.index, nothing),
            false
        ),
        (
            "PL_strip_module_ex_ref",
            () ->
                LK.PL_strip_module_ex_ref(gd, ld, raw, 0, plain) ===
                (true, m.index, nothing),
            false
        )
    )
    for (name, f, pins) in calls
        unpin!(m)
        @test !pinned(m)
        @test (name, f()) == (name, true)
        @test (name, pinned(m)) == (name, pins)
    end
end
