# ORIGINAL: the unit test of the ports of LEFT-ROWS12: pl-indirect.c extern_indirect_no_shift (src/pl-trie.jl), pl-funct.c functor_space and
# its caller `statistics(functor_space, X)` (src/pl-funct.jl, src/pl-prims.jl), pl-write.c needs_quotes / put_quoted_codes (src/pl-write.jl),
# pl-zip.c Sseek_zip_entry (src/pl-zip.jl), os/pl-glob.c compareBagEntries / sort_expand (src/os/pl-glob.jl).
# Expected values: swipl 10.1.20's own answers where the C is reachable from Prolog (`$needs_quotes/1`, `$put_quoted/4`: recorded 2026-12-09 from
# the installed swipl, scratch files q1.pl / q2.pl of the lane, each row names the goal), else the C text at the pin 18168e62 (src/pl-funct.c
# :534 `((size_t)2<<MSB(highest))*sizeof(FunctorDef) + highest*sizeof(struct functorDef)`, 8 and 48 bytes: next, functor, name, arity, next_free of 8 bytes,
# flags and references of 4 (af9e2e7e pl-incl.h; swipl 11.1.0 answers 1920 bytes more after 40 new functors); os/pl-glob.c :753 compareBagEntries `strcmp` or `utf8casecmp`; pl-zip.c Sseek_zip_entry `errno = ESPIPE; return -1`).
# `$needs_quotes/1` and `$put_quoted/4` are registered; these rows call the Julia functions with term
# references, and a raised error is read from `PL_exception(ld, 0)`.
# test/core_lang/test_leftrows12.jl. NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _L12 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_l12_ld(::Type{T}) where {T} = LK.PL_local_data{T}(LK.PL_global_data{T}())

"A term reference holding the term `x`."
function _l12_ref(ld::LK.PL_local_data{T}, x::T)::Int where {T}
    r = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, r + 1, x)
    return r
end

"A term reference holding the list of the terms `xs`."
function _l12_list(ld::LK.PL_local_data{T}, xs::Vector{T})::Int where {T}
    n = length(xs)
    l = LK.PL_new_term_refs(ld, 1)
    if n == 0
        LK.PL_cons_list_v(ld, l, 0, l)
        return l
    end
    r = LK.PL_new_term_refs(ld, n)
    for (i, x) in enumerate(xs)
        LK.putSlotValue!(ld, r + i, x)
    end
    LK.PL_cons_list_v(ld, l, n, r)
    return l
end

_l12_codes(ld::LK.PL_local_data{T}, cs::Vector{Int}) where {T} =
    _l12_list(ld, T[lk_gnd(T, Int64(c)) for c in cs])

"The term as text: atoms by name, strings quoted, integers, compounds `f(a,b)`, a variable `_`."
function _l12_enc(t)::String
    k = kind(t)
    if k === VAR
        return "_"
    elseif k === SYM
        return is_nil(t) ? "[]" : sym_text(t)
    elseif k === GND
        v = lk_value(t)
        return v isa AbstractString ? "\"" * String(v) * "\"" : string(v)
    end
    return _l12_enc(child(t, 1)) * "(" *
           join([_l12_enc(child(t, i)) for i in 2:nchildren(t)], ",") * ")"
end

"The formal part of the error pending in `ld`, as text (`none` when nothing is pending); the exception is cleared."
function _l12_error(ld::LK.PL_local_data)::String
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return "none"
    t = lk_answer(ld, ex)
    LK.PL_clear_exception(ld)
    return _l12_enc(child(t, 2))                                # error(Formal, Context)
end

"`'\$put_quoted'(Stream, Quote, Codes, Options)` on a fresh memory stream: `(succeeded, text written, error formal)`."
function _l12_put_quoted(
    ld::LK.PL_local_data{T}, quote_::Int, codes::Int, opts::Int; stream::Bool=true
) where {T}
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    a1 = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_variable(ld, a1)
    stream && LK.PL_unify_stream_or_alias(ld, a1, s)
    rc = LK.put_quoted_codes(ld, a1, quote_, codes, opts)
    err = _l12_error(ld)
    LK.Sclose(s)
    b = bufp[]
    return rc, (b === nothing || sizep[] == 0) ? "" : String(b[1:sizep[]]), err
end

# the quote of every row: `0'\'`
const _L12_Q = Int('\'')

_l12_opt(::Type{T}, v::Symbol) where {T} =
    mk_expr(T, T[lk_sym(T, :character_escapes_unicode), lk_sym(T, v)])
# `:true` / `:false` are the Bools in Julia: the option's value is the atom of that name
_l12_opt(::Type{T}, v::Bool) where {T} = _l12_opt(T, v ? Symbol("true") : Symbol("false"))

@testset "pl-indirect.c: extern_indirect_no_shift answers the value of a handle, as extern_indirect" begin
    T = _L12
    tab = LK.new_indirect_table(T)
    big = BigInt(2)^80
    vals = T[lk_gnd(T, 1.0), lk_gnd(T, "s"), lk_gnd(T, big), lk_gnd(T, Int64(1))]
    hs = [LK.intern_indirect(tab, v, true) for v in vals]
    @test length(unique(hs)) == 4 && all(!=(0), hs)
    for (h, v) in zip(hs, vals)
        @test lk_eq(LK.extern_indirect_no_shift(tab, h), v)
        @test lk_eq(LK.extern_indirect_no_shift(tab, h), LK.extern_indirect(tab, h))
    end
    @test !lk_eq(
        LK.extern_indirect_no_shift(tab, hs[2]), LK.extern_indirect_no_shift(tab, hs[1])
    )
end

@testset "pl-funct.c: functor_space is (2<<MSB(highest))*8 + highest*48 bytes" begin
    T = _L12
    ld = _l12_ld(T)
    f = ld.functors
    h0 = f.highest
    try
        # C text, pl-funct.c functor_space (sizeof(FunctorDef) = 8, sizeof(struct functorDef) = 48), worked by hand
        for (hi, want) in (
            (1, 64),
            (2, 4 * 8 + 96),
            (3, 32 + 144),
            (8, 128 + 384),
            (1000, 8192 + 48000),
            (1024, 16384 + 49152)
        )
            f.highest = hi
            @test LK.functor_space(f) == want
        end
    finally
        f.highest = h0
    end
    @test LK.functor_space(f) == (2 << LK.MSB(h0)) * 8 + h0 * 48
    # a new functor raises `highest` by one: 48 bytes more, unless the array doubles (a power of two is crossed). A functor
    # the collector took at the start-up would be used again first (create_functor), so the list of these is emptied
    f.free = nothing
    s0 = LK.functor_space(f)
    w = LK.lookupFunctorDef(
        f,
        LK._atom_word!(ld, LK.PL_new_atom_nchars(ld, -1, codeunits("lr12_fresh_functor"))),
        3
    )
    @test f.highest == h0 + 1 && w != 0
    @test LK.functor_space(f) >= s0 + 48
    @test LK.functor_space(f) == s0 + 48 || LK.MSB(f.highest) == LK.MSB(h0) + 1
end

@testset "pl-prims.c: statistics(functor_space, X) answers functor_space, a non-zero integer" begin
    T = _L12
    ld = _l12_ld(T)
    v = LK.number()
    @test LK.swi_statistics(ld, :functor_space, v) == 1
    @test v.type == LK.V_INTEGER
    @test v.i == LK.functor_space(ld.functors)
    @test v.i > 0                       # was 0 before LEFTROWS12; swipl answers a size too
    @test LK.swi_statistics(ld, :atom_space, v) == 1 && v.i == LK.atom_space(ld.atoms)     # CLAATOM: the C layout's byte count over the atom table (was 0 before it)
end

@testset "pl-write.c: needs_quotes = !unquoted_atom (swipl 10.1.20 `\$needs_quotes/1`)" begin
    T = _L12
    ld = _l12_ld(T)
    nq(x::T) = LK.needs_quotes(ld, _l12_ref(ld, x))
    sy(s) = lk_sym(T, Symbol(s))
    # each row recorded from swipl 10.1.20: '$needs_quotes'(Atom) succeeds iff true
    for (s, want) in (
        ("a", false), ("A", true), ("a b", true), ("", true), ("_x", true),
        ("abc_1", false), ("éa", false),
        ("Éa", true), ("+", false), ("+a", true), (";", false), (",", true), ("|", true),
        ("!", false),
        ("{}", false), ("\\", false), ("a.b", true), ("fooBar", false), ("1a", true),
        ("-", false),
        ("dynamic", false), ("\n", true), (" ", true), ("//", false), ("\$a", true),
        ("a1_B", false), ("@", false)
    )
        @test nq(sy(s)) == want
        @test _l12_error(ld) == "none"
    end
    @test nq(LK.mk_nil(T)) == true                   # recorded: '$needs_quotes'([]) succeeds
    # not an atom: the error `PL_get_atom_ex` raises, and the call fails
    @test nq(lk_gnd(T, Int64(1))) == false && _l12_error(ld) == "type_error(atom,1)"
    @test nq(lk_gnd(T, "str")) == false && _l12_error(ld) == "type_error(atom,\"str\")"
    @test nq(mk_expr(T, T[sy("f"), sy("x")])) == false &&
        _l12_error(ld) == "type_error(atom,f(x))"
    r = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_variable(ld, r)
    @test LK.needs_quotes(ld, r) == false && _l12_error(ld) == "instantiation_error"
    # the foreign predicate's wrapper answers FTRUE / FFALSE
    ra = _l12_ref(ld, sy("a b"))
    @test LK.pl_needs_quotes1_va(
        ld, ra, 1, LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    ) == LK.FTRUE
    rb = _l12_ref(ld, sy("ab"))
    @test LK.pl_needs_quotes1_va(
        ld, rb, 1, LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    ) == LK.FFALSE
end

@testset "pl-write.c: put_quoted_codes writes the escaped syntax, without the quotes (swipl 10.1.20 `\$put_quoted/4`)" begin
    T = _L12
    ld = _l12_ld(T)
    pq(codes, q::Int=_L12_Q; opts=_l12_list(ld, T[])) =
        _l12_put_quoted(ld, _l12_ref(ld, lk_gnd(T, Int64(q))), codes, opts)
    # '$put_quoted'(user_output, 0'\', [0'a, 0'\', 0'b, 10, 1], Opts): the recorded texts
    cs = _l12_codes(ld, [Int('a'), Int('\''), Int('b'), 10, 1])
    @test pq(cs) == (true, "a\\'b\\n\\u0001", "none")                      # []: character_escapes_unicode defaults to the flag (true)
    @test pq(cs; opts=_l12_list(ld, T[_l12_opt(T, :false)])) ==
        (true, "a\\'b\\n\\x1\\", "none")
    @test pq(cs; opts=_l12_list(ld, T[_l12_opt(T, :true)])) ==
        (true, "a\\'b\\n\\u0001", "none")
    # the flag `character_escapes_unicode` off (pl-write.c: `charescape_unicode == -1 && truePrologFlag(...)`, C text): no option gives the
    # \x form, the option `true` still gives the \u form
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_CHARESCAPE_UNICODE)
    try
        @test pq(cs) == (true, "a\\'b\\n\\x1\\", "none")
        @test pq(cs; opts=_l12_list(ld, T[_l12_opt(T, :true)])) ==
            (true, "a\\'b\\n\\u0001", "none")
        @test pq(cs; opts=_l12_list(ld, T[_l12_opt(T, :false)])) ==
            (true, "a\\'b\\n\\x1\\", "none")
    finally
        LK.setPrologFlagMask!(ld, LK.PLFLAG_CHARESCAPE_UNICODE)
    end
    @test pq(cs) == (true, "a\\'b\\n\\u0001", "none")
    @test pq(_l12_codes(ld, [127]); opts=_l12_list(ld, T[_l12_opt(T, :false)])) ==
        (true, "\\x7F\\", "none")
    @test pq(_l12_codes(ld, [127]); opts=_l12_list(ld, T[_l12_opt(T, :true)])) ==
        (true, "\\u007F", "none")
    @test pq(_l12_codes(ld, [7, 8, 9, 11, 12, 13, 92])) ==
        (true, "\\a\\b\\t\\v\\f\\r\\\\", "none")
    # a string for the codes, a different quote
    @test pq(_l12_ref(ld, lk_gnd(T, "a\"b'c")), Int('"')) == (true, "a\\\"b'c", "none")
    @test pq(_l12_ref(ld, lk_gnd(T, "a'b"))) == (true, "a\\'b", "none")
    @test pq(_l12_list(ld, T[])) == (true, "", "none")                      # the empty list: nothing, success
    @test pq(_l12_list(ld, T[lk_sym(T, :a)])) == (true, "a", "none")        # a list of one-char atoms is text
    # the quote may be a one-character atom or string (PL_get_char_ex): the quote character itself is escaped
    qa = _l12_ref(ld, lk_sym(T, :a))
    @test _l12_put_quoted(ld, qa, _l12_codes(ld, [Int('a')]), _l12_list(ld, T[])) ==
        (true, "\\a", "none")
    qs = _l12_ref(ld, lk_gnd(T, "'"))
    @test _l12_put_quoted(ld, qs, _l12_codes(ld, [Int('a')]), _l12_list(ld, T[])) ==
        (true, "a", "none")
    # the errors recorded from swipl 10.1.20
    e(rc_text_err) = rc_text_err[1] == false ? rc_text_err[3] : "no error"
    @test e(pq(_l12_ref(ld, lk_sym(T, :abc)))) == "type_error(list,abc)"
    @test e(pq(_l12_ref(ld, mk_expr(T, T[lk_sym(T, :foo), lk_sym(T, :x)])))) ==
        "type_error(list,foo(x))"
    r = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_variable(ld, r)
    @test e(pq(r)) == "instantiation_error"
    @test e(
        _l12_put_quoted(
            ld, _l12_ref(ld, lk_sym(T, :ab)), _l12_codes(ld, [Int('a')]), _l12_list(ld, T[])
        )
    ) ==
        "type_error(character,ab)"
    @test e(pq(_l12_codes(ld, [Int('a')]), -1)) == "type_error(character_code,-1)"
    @test e(pq(_l12_codes(ld, [-1]))) == "type_error(character_code,-1)"
    @test e(pq(cs; opts=_l12_ref(ld, lk_sym(T, :foo)))) == "type_error(list,foo)"
    @test e(pq(_l12_codes(ld, [Int('a')]); opts=_l12_list(ld, T[_l12_opt(T, :x)]))) ==
        "type_error(bool,x)"
    @test e(pq(cs; opts=r)) == "instantiation_error"
    unk = mk_expr(T, T[lk_sym(T, :foo), lk_sym(T, :bar)])                  # an unknown option is ignored
    @test pq(_l12_codes(ld, [Int('a')]); opts=_l12_list(ld, T[unk])) == (true, "a", "none")
    # no stream: an unbound stream and an atom that names none
    a1 = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_variable(ld, a1)
    @test !LK.put_quoted_codes(
        ld,
        a1,
        _l12_ref(ld, lk_gnd(T, Int64(_L12_Q))),
        _l12_codes(ld, [Int('a')]),
        _l12_list(ld, T[])
    )
    @test _l12_error(ld) == "instantiation_error"
    ns = _l12_ref(ld, lk_sym(T, :nostream))
    @test !LK.put_quoted_codes(
        ld,
        ns,
        _l12_ref(ld, lk_gnd(T, Int64(_L12_Q))),
        _l12_codes(ld, [Int('a')]),
        _l12_list(ld, T[])
    )
    @test _l12_error(ld) == "existence_error(stream,nostream)"
    # the foreign predicate's wrapper answers FTRUE
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    r4 = LK.PL_new_term_refs(ld, 4)
    LK.PL_put_variable(ld, r4)
    LK.PL_unify_stream_or_alias(ld, r4, s)
    LK.PL_put_term(ld, r4 + 1, _l12_ref(ld, lk_gnd(T, Int64(_L12_Q))))
    LK.PL_put_term(ld, r4 + 2, _l12_codes(ld, [Int('x'), 10]))
    LK.PL_put_term(ld, r4 + 3, _l12_list(ld, T[]))
    @test LK.pl_put_quoted_codes4_va(
        ld, r4, 4, LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    ) == LK.FTRUE
    LK.Sclose(s)
    @test String(bufp[][1:sizep[]]) == "x\\n"
end

@testset "pl-zip.c: Sseek_zip_entry cannot seek: (-1, ESPIPE)" begin
    @test LK.ESPIPE == 29                                       # errno.h on Linux
    @test LK.Sseek_zip_entry(nothing, Int64(0), 0) == (Int64(-1), LK.ESPIPE)
    @test LK.Sseek_zip_entry(nothing, Int64(100), 2) == (Int64(-1), LK.ESPIPE)
    r = LK.Sseek_zip_entry(nothing, Int64(5), 1)
    @test r[1] == -1 && r[2] == 29 && r isa Tuple{Int64, Int}
end

@testset "os/pl-glob.c: compareBagEntries is strcmp or utf8casecmp, sort_expand sorts with it" begin
    T = _L12
    ld = _l12_ld(T)
    @test LK.truePrologFlag(ld, LK.PLFLAG_FILE_CASE)            # the default on Linux
    try
        # file_name_case_handling case_sensitive: strcmp, upper case before lower case
        @test LK.compareBagEntries(ld, "B", "a") < 0
        @test LK.compareBagEntries(ld, "a", "B") > 0
        @test LK.compareBagEntries(ld, "a", "a") == 0
        @test LK.compareBagEntries(ld, "a", "A") > 0
        @test LK.compareBagEntries(ld, "ab", "a") > 0 &&
            LK.compareBagEntries(ld, "a", "ab") < 0
        @test LK.sort_expand(ld, ["B", "a", "C"]) == ["B", "C", "a"]
        @test LK.sort_expand(ld, ["b", "a", "ab", "B"]) == ["B", "a", "ab", "b"]
        @test LK.sort_expand(ld, String[]) == String[]
        LK.clearPrologFlagMask!(ld, LK.PLFLAG_FILE_CASE)
        # case insensitive: utf8casecmp
        @test LK.compareBagEntries(ld, "B", "a") > 0
        @test LK.compareBagEntries(ld, "a", "B") < 0
        # pl-glob.c:749 at the pin: `return *s1 && *s2 ? 0 : *s1 ? 1 : -1` runs AFTER the loop, when one string is exhausted, so
        # the `0` arm is unreachable and two strings equal ignoring case answer -1 (an upstream quirk, kept as is; swipl's sort is not stable on them)
        @test LK.compareBagEntries(ld, "a", "A") == -1
        @test LK.utf8casecmp("a", "a") == -1
        @test LK.compareBagEntries(ld, "ab", "A") > 0 &&
            LK.compareBagEntries(ld, "A", "ab") < 0
        @test LK.sort_expand(ld, ["B", "a", "C"]) == ["a", "B", "C"]
        @test LK.sort_expand(ld, ["b", "a", "ab", "c"]) == ["a", "ab", "b", "c"]
    finally
        LK.setPrologFlagMask!(ld, LK.PLFLAG_FILE_CASE)
    end
    @test LK.compareBagEntries(ld, "B", "a") < 0                # restored: case sensitive again
end

@testset "pl-bisim.c: cmp_leaf_r is cmp_leaf on two leaf locations (the comparison sort_r calls)" begin
    T = _L12
    ld = _l12_ld(T)
    # f(b, a, 3, b): the argument cells sit after the functor cell; the order of the standard order, a number before an atom, a < b
    t = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(
        ld, t + 1,
        mk_expr(
            T,
            T[
                lk_sym(T, :lr12_f),
                lk_sym(T, :b),
                lk_sym(T, :a),
                lk_gnd(T, Int64(3)),
                lk_sym(T, :b)
            ]
        )
    )
    w = ld.slots[t + 1]
    @test LK._is_gcompound(w)
    p = LK.valPtr(w)
    lb, la, l3, lb2 = p + 1, p + 2, p + 3, p + 4
    ctx = LK.leaf_order(false)
    # swipl compares `b` and `a` by text (compare/3 on the two atoms: `>`); the C's cmp_leaf_r is cmp_leaf under another signature
    @test LK.cmp_leaf_r(ld, ctx, lb, la) == LK.CMP_GREATER
    @test LK.cmp_leaf_r(ld, ctx, la, lb) == LK.CMP_LESS
    @test LK.cmp_leaf_r(ld, ctx, lb, lb2) == LK.CMP_EQUAL              # the same word: certainly ==
    @test LK.cmp_leaf_r(ld, ctx, la, la) == LK.CMP_EQUAL
    @test LK.cmp_leaf_r(ld, ctx, l3, la) == LK.CMP_LESS                # standard order: numbers before atoms
    @test LK.cmp_leaf_r(ld, ctx, la, l3) == LK.CMP_GREATER
    for (x, y) in ((lb, la), (la, lb), (lb, lb2), (l3, la), (la, l3))
        @test LK.cmp_leaf_r(ld, ctx, x, y) == LK.cmp_leaf(ld, ctx, x, y)
    end
    @test !ctx.failed
end

@testset "pl-pro.c: `\$call_no_catch`/1 ignores the truth value and clears an exception; `\$can_yield`/0 reads the query's flags" begin
    T = _L12
    ld = _l12_ld(T)
    gd = LK._query_gd(ld)
    ctx = LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    fid = LK.PL_open_foreign_frame(ld)
    run(goal::T) = LK.pl_call_no_catch1_va(ld, _l12_ref(ld, goal), 1, ctx)
    # the C: `callProlog(NULL, A1, PL_Q_NORMAL, &ex)`, then `return true` whatever happened (pl-pro.c:441-452)
    @test run(lk_sym(T, Symbol("true"))) == LK.FTRUE
    @test run(lk_sym(T, :fail)) == LK.FTRUE                       # a failing goal: still true
    @test LK.PL_exception(ld, 0) == 0
    # an uncaught exception: handled as the toplevel does (debug mode off) and cleared, the call still true
    ld.debugstatus_debugging = true
    @test run(mk_expr(T, T[lk_sym(T, :throw), lk_sym(T, :lr12_ball)])) == LK.FTRUE
    @test LK.PL_exception(ld, 0) == 0
    @test ld.debugstatus_debugging == false                       # restore_after_exception: debugmode(false)
    ld.debugstatus_debugging = true
    @test run(lk_sym(T, :fail)) == LK.FTRUE
    @test ld.debugstatus_debugging == true                        # no exception: restore_after_exception is not called
    ld.debugstatus_debugging = false
    # a goal that is no callable: a type error, taken the same way
    @test run(lk_gnd(T, Int64(3))) == LK.FTRUE
    @test LK.PL_exception(ld, 0) == 0
    LK.PL_close_foreign_frame(ld, fid)

    # `$can_yield`: no query open: false; a query opened with PL_Q_ALLOW_YIELD: true, without: false (pl-pro.c:461-465)
    @test ld.query == 0
    @test LK.pl_can_yield0_va(ld, 0, 0, ctx) == LK.FFALSE
    path = joinpath(mktempdir(), "cy.pl")
    write(path, "lr12_cy.\n")
    st, _ = LK.load_file!(gd, ld, path)
    @test st === :ok
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, :lr12_cy)), 0, LK.MODULE_user(gd))
    @test proc !== nothing
    for (flags, want) in (
        (LK.PL_Q_NORMAL, LK.FFALSE),
        (LK.PL_Q_NORMAL | LK.PL_Q_ALLOW_YIELD, LK.FTRUE),
        (LK.PL_Q_NORMAL, LK.FFALSE)
    )
        fid2 = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        qid = LK.PL_open_query(gd, ld, nothing, flags, proc, a)
        @test LK.pl_can_yield0_va(ld, 0, 0, ctx) == want
        LK.PL_cut_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid2)
    end
    @test LK.pl_can_yield0_va(ld, 0, 0, ctx) == LK.FFALSE         # the query is closed again
end

# N4 (tools/mutants/LEFTROWS12.py): `$call_no_catch` runs the goal with PL_Q_NORMAL, whose query close clears the exception
# (`resumeAfterException(clear = true)`: `exception_term` AND `exception_bin`); with PL_Q_PASS_EXCEPTION the ball stays in
# `exception_bin` while `restore_after_exception` raises the process-reset listener event. A listener runs with `exception_term` saved away and
# 0 (`saveWakeup`), so it cannot see the pending ball, but `PL_raise_exception` (pl-fli.c:5048-5059) compares a new ball with
# the one in `exception_bin` and keeps the more urgent one (`cn >= co`, EXCEPT_ABORT > EXCEPT_ERROR): under the mutant the
# listener's own `error(instantiation_error, _)` is replaced by the stale `unwind(abort)`, which `catch/3` recovers from and
# re-throws, so the listener ends in an exception before it records anything and `restore_after_exception` skips the message.
# swipl: PL_Q_NORMAL, pl-pro.c:445; `resumeAfterException` clears the bin (pl-wam.c) before `restore_after_exception`.
@testset "pl-pro.c: `\$call_no_catch`/1 clears the exception bin before the reset listener event: a listener's own error is its own" begin
    T = _L12
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    lk_install_message_collector!(gd, ld; kinds=(:informational,))
    path = joinpath(mktempdir(), "n4.pl")
    write(
        path,
        """
        :- dynamic lr12_ran/0, lr12_err/0, lr12_other/0.
        lr12_hook :-
            assertz(lr12_ran),
            catch(atom_length(_, _), E, true),
            (   nonvar(E), E = error(_, _)
            ->  assertz(lr12_err)
            ;   assertz(lr12_other)
            ).
        """
    )
    st, _ = LK.load_file!(gd, ld, path)
    @test st === :ok
    lk_take_messages!(ld)                                         # the load's own messages are not this row's
    ctx = LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    sym(s) = lk_sym(T, s)
    # `goal` called once in a frame of its own: true when it succeeded
    function holds(goal::T)::Bool
        fid = LK.PL_open_foreign_frame(ld)
        rc = LK.callProlog(gd, ld, 0, _l12_ref(ld, goal), LK.PL_Q_PASS_EXCEPTION)
        LK.PL_close_foreign_frame(ld, fid)
        return rc
    end
    @test !holds(sym(:lr12_ran))                                  # nothing ran yet
    @test holds(
        mk_expr(
            T,
            T[
                sym(:prolog_listen),
                sym(Symbol("abort")),
                mk_expr(T, T[sym(:(:)), sym(:user), sym(:lr12_hook)])
            ]
        )
    )

    fid = LK.PL_open_foreign_frame(ld)
    ball = mk_expr(T, T[sym(:unwind), sym(Symbol("abort"))])
    goal = mk_expr(T, T[sym(:throw), ball])
    @test LK.pl_call_no_catch1_va(ld, _l12_ref(ld, goal), 1, ctx) == LK.FTRUE
    @test LK.PL_exception(ld, 0) == 0                             # cleared
    LK.PL_close_foreign_frame(ld, fid)

    @test holds(sym(:lr12_ran))                                   # the reset listener event reached the listener (no empty hook)
    @test holds(sym(:lr12_err))                                   # its own instantiation error was an `error(_, _)`...
    @test !holds(sym(:lr12_other))                                # ...not the stale `unwind(abort)` of the bin
    msgs = lk_take_messages!(ld)                                  # the listener succeeded, so the message is printed
    @test count(m -> m[1] === :informational && lk_eq(m[2], ball), msgs) == 1
    @test LK.PL_exception(ld, 0) == 0
end

"`current_functor(Name, Arity)` through `pl_current_functor_va`, every solution read and undone as the VM's retry does: `(solutions as (name, arity), error formal)`. `nothing` is an unbound argument."
function _l12_cf(ld::LK.PL_local_data{T}, nm, ar) where {T}
    r = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_variable(ld, r)
    LK.PL_put_variable(ld, r + 1)
    nm === nothing || LK.putSlotValue!(ld, r + 1, nm)
    ar === nothing || LK.putSlotValue!(ld, r + 2, ar)
    sols = Tuple{String, Int}[]
    ctx = LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    for _ in 1:100000
        fid = LK.PL_open_foreign_frame(ld)
        rc = LK.pl_current_functor_va(ld, r, 2, ctx)
        if rc == LK.FFALSE
            LK.PL_close_foreign_frame(ld, fid)
            break
        end
        n = lk_answer(ld, r)
        a = lk_answer(ld, r + 1)
        # a functor named by a BLOB atom is enumerated too (pl-funct.c: `PL_unify_atom(name, fd->name)` for every valid functor): "?" for it
        push!(sols, (kind(n) === SYM ? (
                try
                    sym_text(n)
                catch
                    "?"
                end
            ) : "?", Int(lk_value(a))))
        LK.PL_rewind_foreign_frame(ld, fid)
        LK.PL_close_foreign_frame(ld, fid)
        rc == LK.FTRUE && break                                   # the last solution (a deterministic exit)
        ctx = LK.foreign_context{T}(
            LK.FRG_REDO, reinterpret(UInt, Int(rc >> LK.FRG_REDO_BITS)), nothing
        )
    end
    return sols, _l12_error(ld)
end

@testset "pl-funct.c: pl_current_functor enumerates the functors by index (swipl 10.1.20 `current_functor/2`)" begin
    T = _L12
    ld = _l12_ld(T)
    atm(s::Symbol) = lk_sym(T, s)
    int(i) = lk_gnd(T, Int64(i))
    lk_expr_fx(::Type{T}) where {T} = mk_expr(T, T[atm(:f), atm(:x)])      # the compound f(x)
    en = LK._atom_word!(ld, atm(:lr12_en))
    jk, n = LK._atom_word!(ld, atm(:lr12_jk)), 0
    while ld.functors.free !== nothing               # 11.1.0 gives the places of collected functors first, the last collected first
        LK.lookupFunctorDef(ld.functors, jk, n += 1)
    end
    for ar in (2, 5, 3)                              # created in this order: with no free place the index order is the creation order
        LK.lookupFunctorDef(ld.functors, en, ar)
    end
    LK.PL_open_foreign_frame(ld)
    # every expected value below was RECORDED from swipl 10.1.20 (`swipl -g`, a program that creates lr12_en/2, /5, /3 with functor/3
    # and asks current_functor/2: scratch cf.pl of the lane): a_yes b_no c_no d_yes e [2,5,3] f [lr12_en] g [lr12_en] h [2,5,3] i []
    # j type_error(atom,f(x)) k type_error(integer,b) l type_error(atom,1) m type_error(integer,b) n type_error(integer,1.5)
    # o type_error(integer,2.0)
    @test _l12_cf(ld, atm(:lr12_en), int(2)) == ([("lr12_en", 2)], "none")                       # a
    @test _l12_cf(ld, atm(:lr12_en), int(4)) == (Tuple{String, Int}[], "none")                   # b
    @test _l12_cf(ld, atm(:lr12_en), int(0)) == (Tuple{String, Int}[], "none")                   # c: an atom is no functor of arity 0
    @test _l12_cf(ld, atm(:-), int(2)) == ([("-", 2)], "none")                                   # d
    @test first(_l12_cf(ld, atm(:lr12_en), nothing)) ==
        [("lr12_en", 2), ("lr12_en", 5), ("lr12_en", 3)]   # e, f.. by index
    sols5 = first(_l12_cf(ld, nothing, int(5)))                                                  # f
    @test count(s -> s[1] == "lr12_en", sols5) == 1 && all(s -> s[2] == 5, sols5)
    sols2 = first(_l12_cf(ld, nothing, int(2)))                                                  # g
    @test count(s -> s[1] == "lr12_en", sols2) == 1 && ("-", 2) in sols2 &&
        all(s -> s[2] == 2, sols2)
    allsols, err = _l12_cf(ld, nothing, nothing)                                                 # h
    @test err == "none" && length(allsols) >= length(LK._BUILTIN_FUNCTORS)
    @test filter(s -> s[1] == "lr12_en", allsols) ==
        [("lr12_en", 2), ("lr12_en", 5), ("lr12_en", 3)]
    # swipl 11.1.0 after `garbage_collect_atoms/0` freed lr12_u1/1 .. lr12_u6/1 (made with =../2), then as above: [3,5,2]
    for i in 1:6
        LK.lookupVolatileFunctor(ld, LK._atom_word!(ld, atm(Symbol(:lr12_u, i))), 1)
    end
    LK.lookupVolatileFunctor(ld, jk, n + 1)          # the last one made is protected
    @test LK.collectFunctors(ld.GD, ld) >= 6
    rn = LK._atom_word!(ld, atm(:lr12_rn))
    foreach(ar -> LK.lookupFunctorDef(ld.functors, rn, ar), (2, 5, 3))
    @test first(_l12_cf(ld, atm(:lr12_rn), nothing)) ==
        [("lr12_rn", 3), ("lr12_rn", 5), ("lr12_rn", 2)]
    @test first(_l12_cf(ld, atm(:lr12_never_zq), nothing)) == Tuple{String, Int}[]               # i: the atom has no functor
    @test _l12_cf(ld, lk_expr_fx(T), nothing) ==
        (Tuple{String, Int}[], "type_error(atom,f(x))")      # j
    @test _l12_cf(ld, atm(:a), atm(:b)) == (Tuple{String, Int}[], "type_error(integer,b)")        # k
    @test _l12_cf(ld, int(1), nothing) == (Tuple{String, Int}[], "type_error(atom,1)")            # l
    @test _l12_cf(ld, lk_expr_fx(T), atm(:b)) ==
        (Tuple{String, Int}[], "type_error(integer,b)")  # m: the arity first
    @test _l12_cf(ld, nothing, lk_gnd(T, 1.5)) ==
        (Tuple{String, Int}[], "type_error(integer,1.5)")   # n
    @test _l12_cf(ld, atm(:lr12_en), lk_gnd(T, 2.0)) ==
        (Tuple{String, Int}[], "type_error(integer,2.0)")   # o
    # FRG_CUTTED: true
    ctx = LK.foreign_context{T}(LK.FRG_CUTTED, UInt(0), nothing)
    @test LK.pl_current_functor_va(ld, LK.PL_new_term_refs(ld, 2), 2, ctx) == LK.FTRUE
end
