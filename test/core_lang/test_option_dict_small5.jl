# ORIGINAL: white-box rows of the class-A functions of os/pl-option.c SMALL5 ported (`dict_option`, `dict_options`, the dict branch of `PL_scan_options`) on a booted database; the expected values are written from pl-option.c at the pin 18168e62 (a comment per row names the C line's logic) and, where a goal can ask, taken from swipl 10.1.20: `write_term(a, _{quoted:foo})` raises `type_error(bool, foo)`, `write_term(a, _{1:x})` raises `type_error(atom, 1)`, and with the flag `unknown_option` set to `error` `write_term(a, _{zzz:1})` raises `domain_error(write_option, zzz:1)`; the specification tables of the rows are the test's own, so the values the scan returns are hand-written.
# test/core_lang/test_option_dict_small5.jl — src/os/pl-option.jl, over the dicts of src/pl-dict.jl (PL_put_dict).
#   * a dict of options: each key names a specification, its value is read by the option's type (get_optval); an option the dict does not give stays `nothing`;
#   * an unknown key: ignored (OPT_UNKNOWN_IGNORE), a `domain_error(opttype, Key:Value)` (OPT_UNKNOWN_ERROR), a warning (not run here: it prints);
#   * a bad value raises its type's error and stops the scan, a key that is no atom `type_error(atom, Key)` (called on `dict_option` directly: a key
#     of a dict made from atoms is always an atom).
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — a dict is words on the global stack built from term-layer atoms; the values are term-layer terms: src/os/pl-option.jl, src/pl-dict.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _OD = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_od_sym(n) = lk_sym(_OD, Symbol(n))
_od_gnd(v) = lk_gnd(_OD, v)

"A database and an engine with an open foreign frame: `(gd, ld)`."
function _od_engine()
    gd = LK.PL_global_data{_OD}()
    ld = LK.PL_local_data{_OD}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

const _OD_SPECS = (
    LK.PL_option_t(:s, LK.OPT_INT), LK.PL_option_t(:b, LK.OPT_BOOL),
    LK.PL_option_t(:a, LK.OPT_ATOM), LK.PL_option_t(:t, LK.OPT_TERM)
)

"""
The dict with the pairs `kvs` (key name, an `Int` or the name of an atom) in a new term reference.
"""
function _od_dict(ld, kvs)::Int
    n = length(kvs)
    vals = LK.PL_new_term_refs(ld, max(n, 1))      # a reference to hand over when there is no pair
    keys = _OD[]
    for (i, (k, v)) in enumerate(kvs)
        push!(keys, _od_sym(k))
        if v isa Int
            @test LK.PL_put_integer(ld, vals + i - 1, v)
        else
            @test LK.PL_put_atom(ld, vals + i - 1, _od_sym(v))
        end
    end
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_dict(ld, t, nothing, n, keys, vals)
    @test LK.PL_is_dict(ld, t)
    return t
end

"The formal part of the pending exception as a term (`nothing`: none pending), the exception cleared."
function _od_formal(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
    LK.PL_clear_exception(ld)
    return f
end

@testset "PL_scan_options on a dict: each option read by its type (pl-option.c:244-269, dict_option :175)" begin
    _, ld = _od_engine()
    scan(d, flags=0) = LK.PL_scan_options(ld, d, flags, "x_option", _OD_SPECS)
    # s:5, a:foo — the others stay `nothing`
    vals = scan(_od_dict(ld, [("s", 5), ("a", "foo")]))
    @test vals !== nothing && length(vals) == 4
    @test vals[1] === 5 && vals[2] === nothing && vals[4] === nothing
    @test vals[3] !== nothing && lk_eq(vals[3], _od_sym("foo"))
    # OPT_BOOL: the atom true (get_optval: PL_get_stdbool_ex)
    vals = scan(_od_dict(ld, [("b", "true")]))
    @test vals !== nothing && vals[2] === true && vals[1] === nothing
    vals = scan(_od_dict(ld, [("b", "false")]))
    @test vals !== nothing && vals[2] === false
    # OPT_TERM: a term reference holding a copy of the value
    vals = scan(_od_dict(ld, [("t", 7)]))
    @test vals !== nothing && vals[4] isa Int && LK.PL_get_integer(ld, vals[4]) == 7
    # the empty dict gives no option, and is no error
    vals = scan(_od_dict(ld, Tuple{String, Int}[]))
    @test vals !== nothing && all(isnothing, vals)
    @test LK.PL_exception(ld, 0) == 0
end

@testset "PL_scan_options on a dict: unknown keys (pl-option.c:195-216)" begin
    _, ld = _od_engine()
    scan(d, flags) = LK.PL_scan_options(ld, d, flags, "x_option", _OD_SPECS)
    # OPT_UNKNOWN_IGNORE: the unknown key is skipped, the known one read
    vals = scan(_od_dict(ld, [("zzz", 1), ("s", 3)]), LK.OPT_UNKNOWN_IGNORE)
    @test vals !== nothing && vals[1] === 3
    @test LK.PL_exception(ld, 0) == 0
    # OPT_UNKNOWN_ERROR: domain_error(x_option, zzz:1) (swipl: domain_error(write_option, zzz:1) for write_term/2 with unknown_option=error)
    @test scan(_od_dict(ld, [("zzz", 1)]), LK.OPT_UNKNOWN_ERROR) === nothing
    f = _od_formal(ld)
    @test f !== nothing &&
        lk_eq(
        f,
        LK.mk_expr(
            _OD,
            _OD[_od_sym("domain_error"), _od_sym("x_option"),
                LK.mk_expr(_OD, _OD[_od_sym(":"), _od_sym("zzz"), _od_gnd(1)])]
        )
    )
    # an atom as the unknown key's value
    @test scan(_od_dict(ld, [("zzz", "bar")]), LK.OPT_UNKNOWN_ERROR) === nothing
    f = _od_formal(ld)
    @test f !== nothing &&
        lk_eq(
        f,
        LK.mk_expr(
            _OD,
            _OD[_od_sym("domain_error"), _od_sym("x_option"),
                LK.mk_expr(_OD, _OD[_od_sym(":"), _od_sym("zzz"), _od_sym("bar")])]
        )
    )
    @test LK.PL_exception(ld, 0) == 0
end

@testset "PL_scan_options on a dict: a bad value (pl-option.c:182-184)" begin
    _, ld = _od_engine()
    scan(d) = LK.PL_scan_options(ld, d, LK.OPT_UNKNOWN_IGNORE, "x_option", _OD_SPECS)
    # OPT_INT given an atom: type_error(integer, foo) (PL_get_integer_ex), the scan fails (-1 from dict_option)
    @test scan(_od_dict(ld, [("s", "foo")])) === nothing
    f = _od_formal(ld)
    @test f !== nothing && lk_eq(
        f, LK.mk_expr(_OD, _OD[_od_sym("type_error"), _od_sym("integer"), _od_sym("foo")])
    )
    # OPT_BOOL given an integer: 1 is true (swipl: write_term('A', _{quoted:1}) writes 'A' quoted), 2 is type_error(bool, 2)
    vals = scan(_od_dict(ld, [("b", 1)]))
    @test vals !== nothing && vals[2] === true
    @test scan(_od_dict(ld, [("b", 2)])) === nothing
    f = _od_formal(ld)
    @test f !== nothing &&
        lk_eq(f, LK.mk_expr(_OD, _OD[_od_sym("type_error"), _od_sym("bool"), _od_gnd(2)]))
    # OPT_ATOM given an integer: type_error(atom, 2)
    @test scan(_od_dict(ld, [("a", 2)])) === nothing
    f = _od_formal(ld)
    @test f !== nothing &&
        lk_eq(f, LK.mk_expr(_OD, _OD[_od_sym("type_error"), _od_sym("atom"), _od_gnd(2)]))
    @test LK.PL_exception(ld, 0) == 0
end

@testset "dict_option and dict_options called directly (pl-option.c:175, :232)" begin
    _, ld = _od_engine()
    values() =
        Union{Nothing, Bool, Int, Float64, Vector{UInt8}, _OD}[nothing for _ in _OD_SPECS]
    ctx(vs, flags) =
        LK.DictOptCtx{_OD}(ld, collect(_OD_SPECS), vs, "x_option", flags)
    # a known key: stored in the slot of its specification, 0 to go on
    vs = values()
    k = LK.PL_new_term_ref(ld)
    v = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, k, _od_sym("s"))
    @test LK.PL_put_integer(ld, v, 42)
    @test LK.dict_option(k, v, ctx(vs, LK.OPT_UNKNOWN_IGNORE), true) == 0
    @test vs[1] === 42 && vs[2] === nothing
    # a key that is no atom: PL_get_atom_ex's type_error(atom, 1), -1
    @test LK.PL_put_integer(ld, k, 1)
    @test LK.dict_option(k, v, ctx(vs, LK.OPT_UNKNOWN_IGNORE), false) == -1
    f = _od_formal(ld)
    @test f !== nothing &&
        lk_eq(f, LK.mk_expr(_OD, _OD[_od_sym("type_error"), _od_sym("atom"), _od_gnd(1)]))
    # an unknown key under OPT_UNKNOWN_IGNORE: 0, nothing stored
    vs = values()
    @test LK.PL_put_atom(ld, k, _od_sym("nosuch"))
    @test LK.dict_option(k, v, ctx(vs, LK.OPT_UNKNOWN_IGNORE), true) == 0
    @test all(isnothing, vs)
    # under OPT_UNKNOWN_ERROR: -1 with the domain error
    @test LK.dict_option(k, v, ctx(vs, LK.OPT_UNKNOWN_ERROR), true) == -1
    f = _od_formal(ld)
    @test f !== nothing &&
        lk_eq(
        f,
        LK.mk_expr(
            _OD,
            _OD[_od_sym("domain_error"), _od_sym("x_option"),
                LK.mk_expr(_OD, _OD[_od_sym(":"), _od_sym("nosuch"), _od_gnd(42)])]
        )
    )
    # dict_options: true on a good dict (the Bool of `_PL_for_dict(...) == 0`), false on a bad one
    vs = values()
    d = _od_dict(ld, [("s", 8)])
    @test LK.dict_options(ld, d, LK.OPT_UNKNOWN_IGNORE, "x_option", collect(_OD_SPECS), vs)
    @test vs[1] === 8
    vs = values()
    d = _od_dict(ld, [("s", "oops")])
    @test !LK.dict_options(ld, d, LK.OPT_UNKNOWN_IGNORE, "x_option", collect(_OD_SPECS), vs)
    @test vs[1] === nothing
    @test _od_formal(ld) !== nothing
end
