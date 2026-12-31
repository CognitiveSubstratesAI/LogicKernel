# UPSTREAM: swipl-devel src/pl-gmp.c @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-gmp.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-inline.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/pl-comp.h @ af9e2e7ed0be
# UPSTREAM: swipl-devel src/libbf/bf_gmp.c @ af9e2e7ed0be
# CLASS: code
# COPYRIGHT: Copyright (c)  2005-2024, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): structure only, d755bdc4 — pl-gmp.c, pl-gmp.h, pl-inline.h: cell-tag access behind pl-data.h macros, no change of value, order, error or side effect.
# The number core of SWI-Prolog's arithmetic (pl-gmp.c), V6c: a term read as a `number`
# (src/pl-incl.jl) and a `number` written as a term; promotion between the number types; comparison.
#
# DIVERGES (file-wide):
#   * GMP's `mpz_t`/`mpq_t` are Julia's `BigInt` and `Rational{BigInt}`, computed BY VALUE: Julia's
#     GMP operations return a new number where GMP writes into an initialised one, so
#     `mpz_init`/`clearNumber` have nothing to do.
#   * A term is read through the term interface (`number_kind` and the typed getters), never by its
#     tag, and written with `mk_gnd`. The V_INTEGER/V_MPZ split of a term read is upstream's, the
#     tagged range (`PLMINTAGGEDINT..PLMAXTAGGEDINT`): `format/2` shows the difference (a V_MPZ is printed exactly).
#   * The rounding mode is the hardware's, as upstream's (`fegetround`/`fesetround`, below): `roundtoward/2` and the
#     `float_rounding` flag set it for the duration of an evaluation (`evalExpression_cells`'s scope, pl-arith.jl), so
#     the `fegetround()` switches of `mpz_to_double` and `mpz_fdiv` keep all four branches.

# ── reading a term (pl-gmp.h, pl-gmp.c) ──────────────────────────────────────────────────────────
# PORT: pl-gmp.h get_rational
"Read the integer or rational `w` (dereferenced) into `n` (pl-gmp.h `get_rational`)."
function get_rational(w, n::number)::Nothing
    if number_kind(w) === NUM_INTEGER && integer_is_int64(w) &&
        PLMINTAGGEDINT <= int64_value(w) <= PLMAXTAGGEDINT     # isInlineInt(w)
        n.i = int64_value(w)
        n.type = V_INTEGER
    else
        get_rational_no_int(w, n)                           # the indirect: V_MPZ or V_MPQ
    end
    return nothing
end

# PORT: pl-gmp.c get_bigint
# DIVERGES: the integer is read through the term interface (`bigint_value`), not from the limbs on the global
# stack; the value is Julia's `BigInt`, never a read-only view, so the "no call that may relocate" caveat of the
# C text does not arise. `w` is dereferenced, an integer of any size.
"Read the non-inlined integer `w` into `n` as a V_MPZ number (pl-gmp.c `get_bigint`)."
function get_bigint(w, n::number)::Nothing
    n.type = V_MPZ
    n.mpz = bigint_value(w)                                 # get_mpz_from_stack(p, n->value.mpz)
    return nothing
end

# PORT: pl-gmp.c get_rational_no_int
# DIVERGES: the integer/rational test is `number_kind` (upstream's `tagex(w) == TAGEX_INDIRECT_MPQ`, af9e2e7e:673);
# the value is read through the term interface, as `get_bigint`'s.
"Read the rational `w` known not to be a tagged integer into `n`: V_MPQ, or V_MPZ for a big integer (pl-gmp.c)."
function get_rational_no_int(w, n::number)::Nothing
    if number_kind(w) === NUM_INTEGER                       # tagex(w) != TAGEX_INDIRECT_MPQ
        get_bigint(w, n)                                    # n->type = V_MPZ; get_mpz_from_stack
    else
        n.type = V_MPQ                                      # get_mpq_from_stack(p, n->value.mpq)
        n.mpq = rational_value(w)
    end
    return nothing
end

# PORT: pl-gmp.c get_int64
# DIVERGES: returns `(fits, value)`, where upstream writes `*ip` and returns the flag; `w` is a term (dereferenced),
# not a word, so `isTaggedInt` and `tagex(w) == TAGEX_INDIRECT_INT` are one `number_kind(w) === NUM_INTEGER` test.
"The `Int64` an integer `w` is (pl-gmp.c `get_int64`): `(true, value)`, else `(false, 0)` for a non-integer or one that is too big."
function get_int64(w)::Tuple{Bool, Int64}
    number_kind(w) === NUM_INTEGER || return (false, Int64(0))
    integer_is_int64(w) && return (true, int64_value(w))    # isTaggedInt(w): valInt(w)
    return mpz_to_int64(bigint_value(w))                    # get_bigint(w, &n); mpz_to_int64(n.value.mpz, ip)
end

# PORT: pl-gmp.c get_number
"Read the number `w` (dereferenced) into `n` (pl-gmp.c `get_number`)."
function get_number(w, n::number)::Nothing
    if isRational(w)
        get_rational(w, n)
    else
        n.type = V_FLOAT
        n.f = float_value(w)
    end
    return nothing
end

# PORT: pl-gmp.c PL_get_number
# DIVERGES: on the WORDS (`_deref_loc`): a tagged integer's value (`valInt`), or the number a value
# word's entry holds (`get_number`; upstream's `isRational`/`isFloat` on the indirect).
# Upstream's `API_STUB` wrapper (pl-gmp.c:1723) of the same name is the C API's no-LD entry, not a separate function here.
"Read the number term reference `t` holds into `n` (pl-gmp.c); false when it holds none."
function PL_get_number(ld::PL_local_data{T}, t::term_t, n::number)::Bool where {T}
    k, w, _ = _deref_loc(ld, -(t + 1))                      # Word p = valTermRef(t); deRef(p)
    k == DU_VALUE || return false
    if isTaggedIntW(w)
        n.i = valInt(w)                                     # get_rational(*p, n): a small integer
        n.type = V_INTEGER
        return true
    end
    v = _indirect_value(ld, w)
    isNumber(v) || return false
    get_number(v, n)
    return true
end

# ── writing a term (pl-gmp.c) ────────────────────────────────────────────────────────────────────
# PORT: pl-gmp.c put_mpz
# DIVERGES: returns the term (upstream writes it through `at`); see `put_number`.
"`mpz` as a term in its most compact form (pl-gmp.c): an `Int64` when it fits."
function put_mpz(::Type{T}, mpz::BigInt)::T where {T}
    if typemin(Int64) <= mpz <= typemax(Int64)              # MPZ_MIN_TAGGED..MPZ_MAX_TAGGED
        return mk_gnd(T, Int64(mpz))                        # *at = consInt(v)
    end
    return _put_big(T, mpz)                                 # globalMPZ(at, mpz)
end

# Whether term type `T` can hold a value of type `X`: an implementation other than `Term` holds any
# payload (AltTerm does); `Term{G}` answers for itself (src/default_term.jl).
_holds_payload(::Type, ::Type) = true

# DIVERGES: a result the term type cannot hold. `DefaultTerm` holds every number SWI-Prolog has (T1). A host may choose a
# payload without `BigInt` or `Rational{BigInt}` (`Term{Float64}`): it is asked at compile time (`_holds_payload`), and
# such a number raises a Julia `ArgumentError`, never a wrong value, where swipl returns the big number.
function _put_big(::Type{T}, v::Union{BigInt, Rational{BigInt}})::T where {T}
    if _holds_payload(T, typeof(v))
        return mk_gnd(T, v)
    end
    throw(
        ArgumentError(
            string(
                "put_number: ", v, " does not fit the term type ", T,
                ", whose payload holds no ", typeof(v)
            )
        )
    )
end

# PORT: pl-gmp.h clearNumber
# DIVERGES: nothing to free (a `number`'s big integer and rational are Julia's GC's); kept so the
# callers read as upstream's.
"Release a number's GMP storage (pl-gmp.h): nothing, here."
clearNumber(n::number)::Nothing = nothing

# PORT: pl-gmp.c mpz_wsize
# DIVERGES: the integer is a `BigInt`, whose `size` is GMP's `_mp_size` (the signed limb count), and the answer is the
# pair `(wsz, size)` where upstream returns `wsz` and writes `*s` (a caller that passes NULL takes the first). The branch
# is `O_GMP`'s; `O_BF` (LibBF) is not built here. `sizeof(mp_limb_t)` and `sizeof(word)` are 8 (64-bit build).
"`(wsz, size)`: the words and the bytes (not rounded up to words) the limbs of `mpz` take (pl-gmp.c `mpz_wsize`)."
function mpz_wsize(mpz::BigInt)::Tuple{Int, Int}
    size = sizeof(Base.GMP.Limb) * abs(Int(mpz.size))       # sizeof(mp_limb_t)*abs(mpz->_mp_size)
    wsz = (size + sizeof(UInt64) - 1) ÷ sizeof(UInt64)      # (size+sizeof(word)-1)/sizeof(word)
    return (wsz, size)
end

# PORT: pl-gmp.c mp_on_stack
# DIVERGES: the arithmetic context's `alloc_buf` (`GMP_STACK_ALLOC` `size_t` units) is not ported: the callers pass its
# length, and a pointer is the 1-based index `ptr` of a unit of it (C's `ptr > alloc_buf && ptr < &alloc_buf[N]` is
# `1 < ptr <= N`). The answer is the index of the unit before `ptr`, upstream's `&((size_t*)ptr)[-1]`, or `nothing`
# for NULL.
"The index of the header unit before unit `ptr` of an allocation buffer of `n` units, `nothing` if `ptr` is not inside it (pl-gmp.c)."
function mp_on_stack(n::Int, ptr::Int)::Union{Nothing, Int}
    if ptr > 1 && ptr <= n
        return ptr - 1
    end
    return nothing
end

# PORT: pl-gmp.c strnlen
# DIVERGES: WIN64 with `_MSC_VER <= 1400` only upstream (the C library has none), so unused here; the string is a byte
# vector from index 1, its end the vector's (where C's is the NUL), and every byte read is one of the vector.
"The length of the NUL-ended text `s`, at most `maxlen` (pl-gmp.c `strnlen`, as written: the byte after the last one counted is read)."
function strnlen(s::AbstractVector{UInt8}, maxlen::Int)::Int
    len = 0
    i = 1
    while i <= length(s) && s[i] != 0x00 && maxlen > 0       # *s++ && maxlen-- > 0
        i += 1
        maxlen -= 1
        len += 1
    end
    return len
end

# PORT: pl-gmp.c __GSHandlerCheck
# DIVERGES: WIN64 with `_MSC_VER <= 1400` only upstream: a stub for the MSVC runtime's security-cookie handler, which
# does nothing; unused here.
"The empty `__GSHandlerCheck` stub (pl-gmp.c, MSVC only): nothing."
__GSHandlerCheck()::Nothing = nothing

# PORT: pl-gmp.c put_number
# DIVERGES: returns the term (upstream writes it through `at`, with room ensured for `bindConst`:
# no global stack here). `put_int64`'s overflow branch cannot be taken: every `Int64` is one value.
"`n` as a term in its most compact form (pl-gmp.c `put_number`)."
function put_number(::Type{T}, n::number)::T where {T}
    t = n.type
    if t === V_INTEGER
        return mk_gnd(T, n.i)                               # consInt / put_int64
    elseif t === V_MPZ
        return put_mpz(T, n.mpz)
    elseif t === V_MPQ
        if denominator(n.mpq) == 1                          # mpz_cmp_ui(mpq_denref(...), 1) == 0
            return put_mpz(T, numerator(n.mpq))
        end
        return _put_big(T, n.mpq)                           # globalMPQ(at, n->value.mpq)
    end
    f = n.f
    isnan(f) && (f = PL_nan())                              # put_double: canonical 1.5NaN
    return mk_gnd(T, f)                                     # put_double(at, n->value.f)
end

# PORT: pl-gmp.c put_int64
# DIVERGES: returns the term (upstream writes it through `at`); every `Int64` is one value, so the overflow branch
# (`mpz_init_set_si64`, `globalMPZ`) and the `O_BIGNUM`-less representation error cannot be taken.
"The `Int64` `l` as a term (pl-gmp.c `put_int64`)."
put_int64(::Type{T}, l::Int64) where {T} = mk_gnd(T, l)::T  # consInt(l), or the big integer when it does not fit

# PORT: pl-gmp.c put_uint64
# DIVERGES: returns the term (upstream writes it through `at`); the big branch is `_put_big`'s (which refuses for a term
# type without a `BigInt` payload, see there).
"The `UInt64` `l` as a term (pl-gmp.c `put_uint64`)."
function put_uint64(::Type{T}, l::UInt64)::T where {T}
    if (l % Int64) >= 0                                     # (int64_t)l >= 0
        return put_int64(T, l % Int64)
    end
    return _put_big(T, mpz_init_set_uint64(l))              # mpz_init_set_uint64(mpz, l); globalMPZ(at, mpz)
end

# PORT: pl-gmp.c PL_put_number
# DIVERGES: the number's word as `_PL_put_number` lays it (`setSlotValue!`: tagged, or a value-table word); no global
# stack to ensure, so it cannot fail.
"Make term reference `t` hold the number `n` (pl-gmp.c `PL_put_number`)."
function PL_put_number(ld::PL_local_data{T}, t::term_t, n::number)::Bool where {T}
    setSlotValue!(ld, t + 1, put_number(T, n))              # put_number(&w, n); *valTermRef(t) = w
    return true
end

# PORT: pl-gmp.c PL_unify_number
# DIVERGES: on the WORDS (L1d; the workspace's L1_plan/stageL1d_design.md §3e): `t` dereferenced
# with `_deref_loc`; an unbound cell is bound to `consInt` when the integer fits a tagged word
# (`varBindConst`), else to `put_number`'s value as a value-table word (upstream's indirect,
# `bindConst`) — trailed on the CELL (`_bind_const!`, the word trail), no variable term read; a tagged
# integer is compared by `valInt`, a value-table word by its stored number, an atom or a compound
# fails. An attributed variable (AV1b) skips the `isVar` fast path and takes the `canBind` branch, as
# upstream: `bindConst`, which binds it with a wakeup (`bind_attvar_const`, since AV3).
"Unify term reference `t` with the number `n` (pl-gmp.c): bind a variable, else compare by value."
function PL_unify_number(ld::PL_local_data{T}, t::term_t, n::number)::Bool where {T}
    k, w, p = _deref_loc(ld, -(t + 1))                      # deRef(p)
    if k == DU_CELL && n.type === V_INTEGER && PLMINTAGGEDINT <= n.i <= PLMAXTAGGEDINT &&
        _holds_payload(T, Int64)                             # isVar(*p) && valInt(consInt(i)) == i
        _bind_const!(ld, p, consInt(n.i))                   # varBindConst(p, w)
        return true
    elseif k == DU_CELL || k == DU_ATTVAR                   # canBind(*p) (AV1b)
        c = _gnd_word!(ld, put_number(T, n))                # put_number(&w, n)
        bindConst(ld, p, c)                                 # bindConst(p, w)
        return true
    elseif k == DU_WORD                                     # an atom or a compound: no number
        return false
    end
    isTaggedIntW(w) || return _unify_number_term(ld, _indirect_value(ld, w), n)
    nt = n.type
    nt === V_INTEGER && return valInt(w) == n.i             # isTaggedInt(*p)
    (nt === V_MPZ || nt === V_MPQ) || return false          # V_FLOAT: isFloat(*p) is false
    n2 = _number_alloc!(ld)                                 # FALLTHROUGH: isInteger(*p)
    n2.i = valInt(w)                                        # get_integer(*p, &n2)
    n2.type = V_INTEGER
    rc = cmpNumbers(ld, n, n2) == CMPEX_EQUAL
    _number_free!(ld, 1)                                    # clearNumber(&n2)
    return rc
end

# PORT: pl-gmp.c PL_unify_number as _unify_number_term
# DIVERGES: PL_unify_number's indirect branch, on a value-table word's stored value `p` (an atomic
# term, `_indirect_value`): compared by value.
"Compare the stored value `p` of a value-table word with the number `n` (pl-gmp.c)."
function _unify_number_term(ld::PL_local_data{T}, p::T, n::number)::Bool where {T}
    nt = n.type
    if nt === V_INTEGER || nt === V_MPZ
        if nt === V_INTEGER && integer_is_int64(p) && number_kind(p) === NUM_INTEGER
            return int64_value(p) == n.i                    # isTaggedInt(*p): valInt(*p) == …
        end
        if isInteger(p)                                     # FALLTHROUGH: V_MPZ
            n2 = _number_alloc!(ld)
            get_rational(p, n2)                             # get_integer(*p, &n2)
            rc = cmpNumbers(ld, n, n2) == CMPEX_EQUAL
            _number_free!(ld, 1)                             # clearNumber(&n2)
            return rc
        end
    elseif nt === V_MPQ
        if isRational(p)
            n2 = _number_alloc!(ld)
            get_rational(p, n2)
            rc = cmpNumbers(ld, n, n2) == CMPEX_EQUAL
            _number_free!(ld, 1)
            return rc
        end
    elseif isFloat(p)                                       # V_FLOAT
        return reinterpret(UInt64, float_value(p)) == reinterpret(UInt64, n.f)   # memcmp
    end
    return false
end

# ── promotion (pl-gmp.c, pl-inline.h) ───────────────────────────────────────────────────────────
# PORT: pl-gmp.c promoteToMPZNumber
"Promote `n` to `V_MPZ` in place (pl-gmp.c); a rational truncates, a float converts."
function promoteToMPZNumber(n::number)::Bool
    t = n.type
    if t === V_INTEGER
        n.mpz = BigInt(n.i)                                 # mpz_init_set_si64
        n.type = V_MPZ
    elseif t === V_MPQ
        n.mpz = div(numerator(n.mpq), denominator(n.mpq))   # mpz_tdiv_q: truncating
        n.type = V_MPZ
    elseif t === V_FLOAT
        n.mpz = BigInt(trunc(n.f))                          # mpz_init_set_d: truncating
        n.type = V_MPZ
    end
    return true
end

# PORT: pl-gmp.c promoteToMPQNumber
"Promote `n` to `V_MPQ` in place (pl-gmp.c); a NaN or infinite float is an evaluation error."
function promoteToMPQNumber(ld::PL_local_data, n::number)::Bool
    t = n.type
    if t === V_INTEGER || t === V_MPZ
        t === V_INTEGER && promoteToMPZNumber(n)            # FALLTHROUGH
        n.mpq = Rational{BigInt}(n.mpz, BigInt(1))          # mpq_numref = mpz; denref = 1
        n.type = V_MPQ
    elseif t === V_FLOAT
        v = n.f
        isnan(v) && return PL_error(ld, ERR_AR_UNDEF)
        isinf(v) && return PL_error(ld, ERR_AR_RAT_OVERFLOW)
        n.mpq = Rational{BigInt}(v)                         # mpq_set_d: exact
        n.type = V_MPQ
    end
    return true
end

# PORT: pl-gmp.c promoteToFloatNumber
"Promote `n` to `V_FLOAT` in place (pl-gmp.c), then `check_float`."
function promoteToFloatNumber(ld::PL_local_data, n::number)::Bool
    t = n.type
    if t === V_INTEGER
        n.f = Float64(n.i)                                  # (double)n->value.i
        n.type = V_FLOAT
    elseif t === V_MPZ
        n.f = mpz_to_double(n.mpz)
        n.type = V_FLOAT
    elseif t === V_MPQ
        n.f = mpq_to_double(n.mpq)
        n.type = V_FLOAT
    else
        return true                                         # V_FLOAT
    end
    return check_float(ld, n)
end

# PORT: pl-gmp.c promoteNumber
"Promote `n` to type `t` (pl-gmp.c `promoteNumber`)."
function promoteNumber(ld::PL_local_data, n::number, t::numtype)::Bool
    t === V_INTEGER && return true
    t === V_MPZ && return promoteToMPZNumber(n)
    t === V_MPQ && return promoteToMPQNumber(ld, n)
    return promoteToFloatNumber(ld, n)
end

# PORT: pl-gmp.c make_same_type_numbers
"Promote the lower of `n1`, `n2` to the other's type (pl-gmp.c): `numtype` is a total order."
function make_same_type_numbers(ld::PL_local_data, n1::number, n2::number)::Bool
    if n1.type > n2.type
        return promoteNumber(ld, n2, n1.type)
    end
    return promoteNumber(ld, n1, n2.type)
end

# PORT: pl-inline.h same_type_numbers
"`make_same_type_numbers` when the types differ (pl-inline.h)."
function same_type_numbers(ld::PL_local_data, n1::number, n2::number)::Bool
    n1.type != n2.type && return make_same_type_numbers(ld, n1, n2)
    return true
end

# ── the size of a big integer (pl-gmp.h) ─────────────────────────────────────────────────────────
# PORT: pl-gmp.h MPZ_MAX_BYTES
"The largest GMP integer, in bytes, with slack (pl-gmp.h): GMP aborts on a larger one."
const MPZ_MAX_BYTES = typemax(UInt64) ÷ 8 - 1024

# PORT: pl-gmp.h maxBigIntSize
# DIVERGES: `globalStackLimit()` is upstream's `stacks.limit` in BYTES; the kernel's `stacks_limit`
# counts positions (words), so it is multiplied by the word size.
"The largest big integer, in bytes, the kernel creates (pl-gmp.h): the stack limit or GMP's."
maxBigIntSize(ld::PL_local_data)::UInt64 = min(UInt64(ld.stacks_limit) * 8, MPZ_MAX_BYTES)

# ── max_integer_size (pl-gmp.c) ──────────────────────────────────────────────────────────────────
# PORT: pl-gmp.h MPZ_LIMB_SIZE as _mpz_limbs
# DIVERGES: the limbs of the magnitude from its bit length (`ndigits`), where upstream reads `abs(_mp_size)`: the same
# count for a nonzero integer (a zero is one limb here, none there; no limit compares to it).
"The number of 64-bit limbs of the magnitude of `x` (pl-gmp.h `MPZ_LIMB_SIZE`, unsigned)."
_mpz_limbs(x::BigInt)::UInt64 = UInt64(cld(ndigits(x; base=2), 64))

# PORT: pl-gmp.c gmp_tb
"Why a big integer is refused (pl-gmp.c `gmp_tb`; upstream spells the first `GMO_TB_OK`)."
@enum gmp_tb::UInt8 begin
    GMO_TB_OK = 0
    GMP_TB_RESTRAINT
    GMP_TB_STACK
    GMP_TB_MALLOC
end

# PORT: pl-gmp.c gmp_too_big
# DIVERGES (forced, decision 1 of docs/architecture.md, "Exceptions crossing Julia"): upstream's `PL_rethrow()` and the `longjmp`
# of `outOfStack(.., STACK_OVERFLOW_THROW)` leave GMP's allocator through `LD->exception.throw_environment`; here the exception is
# pending and the call returns false, so each case ends at once. Upstream's call after the switch ("just in case the above fails")
# is not reached by any case and, as `outOfStack!` returns false with the ball laid, would replace the ball: it is left out, as is
# the `#else` of `O_THROW` (`PL_fatal_error`). The caller is `gmp_check_size`, which `gmp_check_number` and `_ar_call2`
# (pl-arith.jl) call on a size; upstream's caller is `mp_alloc`.
"Raise the resource error of `why` (pl-gmp.c `gmp_too_big`): `resource_error(tripwire(max_integer_size, Max))`, the global stack's overflow, or `resource_error(memory)`; false."
function gmp_too_big(ld::PL_local_data{T}, why::gmp_tb)::Bool where {T}
    if why == GMP_TB_RESTRAINT
        max = number()                                      # number max = { .type = V_INTEGER };
        max.type = V_INTEGER
        max.i = reinterpret(Int64, ld.gmp_max_integer_size) # max.value.i = LD->gmp.max_integer_size (size_t to int64_t: a limit past 2^63 wraps, as there)
        PL_error(
            ld, "", 0, "requires more than max_integer_size bytes", ERR_AR_TRIPWIRE,
            mk_sym(T, :max_integer_size), max
        )
        return false                                        # PL_rethrow()
    elseif why == GMP_TB_STACK
        outOfStack!(ld, STACK_OVERFLOW_THROW, :global)      # outOfStack(&LD->stacks.global, STACK_OVERFLOW_THROW)
        return false
    end
    PL_no_memory(ld)                                        # case GMP_TB_MALLOC: default:
    return false                                            # PL_rethrow()
end

# NOT PORTED: `mp_test_alloc` (`#ifdef O_DEBUG`), which allocates and frees blocks to test the allocator hook described below.
# PORT: pl-gmp.c gmp_check_size
# DIVERGES: `globalStackLimit()` is upstream's `stacks.limit` in BYTES; the kernel's `stacks_limit` counts positions (words), so it is
# multiplied by the word size, as `maxBigIntSize` above does (without its `MPZ_MAX_BYTES` bound, which upstream's test has not).
# Upstream calls it from `mp_alloc`, GMP's allocator, for every block GMP asks for; Julia's BigInt allocates by itself and has no
# allocator hook (`mp_alloc`, `mp_realloc`, `mp_free` and `mp_cleanup` stay evidence-only, D-1473), so the callers are
# `gmp_check_number` on the result of a function and `_ar_call2` (pl-arith.jl) on the size `_ar_gmp_alloc_limbs` derives from the
# operands. The path to close the rest: a BigInt-free number layer that allocates through the engine.
"Whether a block of `bytes` may be allocated (pl-gmp.c `gmp_check_size`): at most 1000 bytes always; else raise through `gmp_too_big` and return false."
function gmp_check_size(ld::PL_local_data, bytes::UInt64)::Bool
    why = GMO_TB_OK                                         # gmp_tb why = GMO_TB_OK;
    bytes <= 1000 && return true
    if bytes > ld.gmp_max_integer_size
        why = GMP_TB_RESTRAINT
    elseif bytes > UInt64(ld.stacks_limit) * 8              # (size_t)globalStackLimit()
        why = GMP_TB_STACK
    else
        return true
    end
    gmp_too_big(ld, why)
    return false
end

# ORIGINAL: the size of a function's result against `max_integer_size`: the bytes of the limbs of an integer, or of a rational's
# numerator and denominator. Measured on swipl 10.1.20: each part of a rational and the result of a function that GMP allocates
# at the size of its result are their limbs (`rdiv(1<<4000,3)*rdiv(1<<4000,3)`, a numerator of 126 limbs: raises under 1007, passes
# under 1008). The functions `+`, `-`, `*`, `<<` and `>>` on integers are NOT checked here: GMP asks for a block sized from the
# OPERANDS (not the result) and `_ar_call2` (pl-arith.jl, `_ar_gmp_alloc_limbs`) checks that size. The other blocks of a function
# (`2**8000` raises under 1024) are not modelled: see `gmp_check_size`.
# DIVERGES: KNOWN, every other function (`//`, `mod`, `gcd`, `**`, `powm`, ...) is checked on its result alone: the blocks GMP asks
# for inside it are not measured here, so a limit within a few limbs of the result of one of them may raise upstream where the
# kernel answers.
"Whether the integer or rational `r` is within `max_integer_size` (the tripwire is raised otherwise); true for any other type."
function gmp_check_number(ld::PL_local_data, r::number)::Bool
    ld.gmp_max_integer_size == typemax(UInt64) && return true
    t = r.type
    if t === V_MPZ
        return gmp_check_size(ld, _mpz_limbs(r.mpz) * 8)
    elseif t === V_MPQ
        gmp_check_size(ld, _mpz_limbs(r.mpq.num) * 8) || return false
        return gmp_check_size(ld, _mpz_limbs(r.mpq.den) * 8)
    end
    return true
end

# ── the rounding mode (<fenv.h>) ─────────────────────────────────────────────────────────────────
# ORIGINAL: C's `FE_TONEAREST`, `FE_UPWARD`, `FE_DOWNWARD`, `FE_TOWARDZERO`, `fegetround()` and `fesetround()`, which
# the rounding code of pl-gmp.c and pl-arith.c calls. The constants are Julia's own of the running platform
# (`Base.Rounding.JL_FE_*`, from `jl_get_fenv_consts`: the libm values), `Int`s; the two functions are DIRECT ccalls to
# libm's `fegetround` and `fesetround` (`Cint` in and out), the C's calls: `Base.Rounding.rounding_raw`/`setrounding_raw`
# reach the same libm through `jl_get_fenv_rounding`/`jl_set_fenv_rounding`, which AllocCheck reports as allocating.
# DIVERGES: the kernel's mode is an `Int` (the `Cint` is widened, and narrowed with `%`, a truncation that never throws);
# Julia has no other entry to the Float64 mode (`setrounding(Float64, ...)` is a MethodError: only BigFloat has one). A mode other than to nearest
# is held ONLY for the duration of an arithmetic evaluation or of reading or formatting one float (`evalExpression_cells`,
# `_float_rounding_begin`, pl-arith.jl; restored in a `finally`), never across calls: swipl leaves the hardware mode set, and the rest of the Julia runtime would run in it.
# Julia's compiler does not model the mode: a float operation with literal (constant) operands may be folded in to_nearest at
# compile time, and operations are not ordered against `fesetround`; the walk's operands are run-time values, so each `+ - * /`
# and `sqrt` reaches the hardware at its place (what the rows of test_arith_round_swipl.jl check).
"The C `FE_TONEAREST` of this platform (<fenv.h>): round to nearest."
const FE_TONEAREST = Int(Base.Rounding.JL_FE_TONEAREST)
"The C `FE_UPWARD` of this platform (<fenv.h>): round toward positive infinity."
const FE_UPWARD = Int(Base.Rounding.JL_FE_UPWARD)
"The C `FE_DOWNWARD` of this platform (<fenv.h>): round toward negative infinity."
const FE_DOWNWARD = Int(Base.Rounding.JL_FE_DOWNWARD)
"The C `FE_TOWARDZERO` of this platform (<fenv.h>): round toward zero."
const FE_TOWARDZERO = Int(Base.Rounding.JL_FE_TOWARDZERO)

"The floating point rounding mode in effect, one of the `FE_*` (`fegetround()` of <fenv.h>)."
fegetround()::Int = Int(ccall(:fegetround, Cint, ()))

"Set the floating point rounding mode to the `FE_*` `mode` (`fesetround()` of <fenv.h>); 0 on success."
fesetround(mode::Int)::Int = Int(ccall(:fesetround, Cint, (Cint,), mode % Cint))

# ORIGINAL: `nexttoward(x, y)` of <math.h> for doubles: `y` when `x == y`, a NaN when either is one, else the neighbour of `x`
# towards `y` (`nextfloat` and `prevfloat` are integer operations: the rounding mode does not touch them).
"C's `nexttoward(x, y)` on doubles: the float next to `x` in the direction of `y`."
function nexttoward(x::Float64, y::Float64)::Float64
    (isnan(x) || isnan(y)) && return x + y
    x == y && return y
    return y > x ? nextfloat(x) : prevfloat(x)
end

# ── to double (pl-gmp.c) ─────────────────────────────────────────────────────────────────────────
# GMP's `mpz_get_d` truncates; `mpz_tstbit` reads two's complement — Julia's `>>` on a BigInt is
# arithmetic, so `isodd(a >> i)` is that bit. `mpz_sizeinbase(a, 2)` is `ndigits(a; base=2)`,
# `mpz_scan1(a, 0)` `trailing_zeros(a)`.
# `mpz_get_d` truncates; past the double range (more than 1024 bits) it returns ±Inf (GMP on IEEE), which
# `mpz_to_double`'s overflow check (`isinf(d)`) relies on. The kernel DECIDES that range itself and only then
# converts (exact truncation within range, public API) — `Float64(a, RoundToZero)` alone gives ±Inf on Julia
# 1.13.1 and ±floatmax on 1.13.2 (JuliaLang/julia#63525; batch 3's CI, audits D-0025/D-0026).
function _mpz_get_d(a::BigInt)::Float64
    ndigits(a; base=2) > 1024 && return signbit(a) ? -Inf : Inf    # exponent too big: ±Inf
    return Float64(a, RoundToZero)
end
_mpz_tstbit(a::BigInt, i::Integer)::Bool = isodd(a >> i)
# `sa - mpz_scan1(a, 0)` in upstream's `size_t`: for 0, `mpz_scan1` is ULONG_MAX and the difference
# WRAPS to 2 (`sa` is 1) — so a 0 takes the "representable on 53 bits" path, and gives 0.0. Julia's
# `trailing_zeros(big(0))` is a DomainError: the wrap is written out.
_sa_minus_scan1(a::BigInt, sa::Int)::Int = iszero(a) ? 2 : sa - trailing_zeros(a)

# PORT: pl-gmp.c mpz_to_double
"`a` (not 0) as a double rounded as the rounding mode says (pl-gmp.c): `mpz_get_d`'s truncation corrected."
function mpz_to_double(a::BigInt)::Float64
    d = _mpz_get_d(a)                                       # truncated, note: a != 0
    sa = ndigits(a; base=2)
    isinf(d) && return d                                    # float overflow check
    _sa_minus_scan1(a, sa) <= 53 && return d                # truncated value is accurate (0 too)
    na = trailing_zeros(a)
    bit54 = _mpz_tstbit(a, sa - 54)
    trailing = na >= sa - 54                                # trailing_zeros
    mode = fegetround()                                     # all uses of nexttoward can overflow
    if mode == FE_TONEAREST
        if d > 0
            if !bit54
            elseif !trailing || _mpz_tstbit(a, sa - 53)
                d = nextfloat(d)                            # nexttoward(d, INFINITY)
            end
        else
            if bit54 && !trailing                           # d is negative
            elseif !trailing || !_mpz_tstbit(a, sa - 53)
                d = prevfloat(d)                            # nexttoward(d, -INFINITY)
            end
        end
    elseif mode == FE_UPWARD
        if d > 0 && (!trailing || bit54)
            d = nextfloat(d)
        end
    elseif mode == FE_DOWNWARD
        if d < 0 && (!trailing || bit54)
            d = prevfloat(d)
        end
    end                                                     # FE_TOWARDZERO: truncated by mpz_get_d
    return d
end

# ORIGINAL: C's `ldexp(d, e)` (glibc `scalbn`) in a rounding mode, for a finite non-zero `d`. Julia's `ldexp` answers the
# signed infinity for an overflow and the signed zero for an underflow in EVERY mode; glibc answers `huge*copysign(huge, d)`
# and `tiny*copysign(tiny, d)`, which the mode decides: an overflow is `floatmax` when the mode rounds toward zero (to_zero,
# or to_positive for a negative `d`, to_negative for a positive one), an underflow is the smallest subnormal when the mode
# rounds away from zero (to_positive for a positive `d`, to_negative for a negative one). A result in range, or a subnormal
# one (rounded by Julia's own multiplication, which the hardware mode reaches), is `ldexp`'s.
"`ldexp(d, e)` as C's does in the rounding mode in effect (glibc `scalbn`): the overflow and underflow answers follow the mode."
function _ldexp_mode(d::Float64, e::Int)::Float64
    r = ldexp(d, e)
    if isinf(r)                                             # overflow
        mode = fegetround()
        if mode == FE_TOWARDZERO || (mode == FE_UPWARD && d < 0) ||
            (mode == FE_DOWNWARD && d > 0)
            return copysign(floatmax(Float64), d)
        end
    elseif iszero(r)                                        # underflow (d is not 0)
        mode = fegetround()
        if (mode == FE_UPWARD && d > 0) || (mode == FE_DOWNWARD && d < 0)
            return copysign(nextfloat(0.0), d)
        end
    end
    return r
end

# PORT: pl-gmp.c mpz_fdiv
"`a / b` as a double rounded as the rounding mode says (pl-gmp.c), from the gmp-devel list's algorithm."
function mpz_fdiv(a::BigInt, b::BigInt)::Float64
    sa = ndigits(a; base=2)
    sb = ndigits(b; base=2)
    if sa <= 53 && sb <= 53                                 # easy case
        return _mpz_get_d(a) / _mpz_get_d(b)
    end
    na = _sa_minus_scan1(a, sa)
    nb = _sa_minus_scan1(b, sb)
    if sa <= 1024 && na <= 53 && sb <= 1024 && nb <= 53
        return _mpz_get_d(a) / _mpz_get_d(b)
    end
    if sa >= sb                                             # hard case
        aa = a
        bb = b << (sa - sb)
    else
        aa = a << (sb - sa)
        bb = b
    end
    if abs(aa) >= abs(bb)                                   # q = aa/bb*2^(sa-sb)
        bb = bb << 1
        sa += 1
    end
    aa = aa << 54
    sb += 54
    aa, bb = divrem(aa, bb)                                 # mpz_tdiv_qr
    mode = fegetround()
    if mode == FE_TONEAREST
        if !isodd(aa)
        elseif !iszero(bb)
            aa = aa > 0 ? aa + 1 : aa - 1
        else                                                # mid case: round to even
            if !_mpz_tstbit(aa, 1)
                aa = aa > 0 ? aa - 1 : aa + 1
            else
                aa = aa > 0 ? aa + 1 : aa - 1
            end
        end
    elseif mode == FE_UPWARD                                # negative aa defers to truncate (mpz_get_d)
        if aa > 0 && (!iszero(bb) || isodd(aa))
            aa += 2
        end
    elseif mode == FE_DOWNWARD                              # positive aa defers to truncate (mpz_get_d)
        if aa < 0 && (!iszero(bb) || isodd(aa))
            aa -= 2
        end
    end                                                     # FE_TOWARDZERO: truncation performed by mpz_get_d
    d = _mpz_get_d(aa)                                      # exact
    return _ldexp_mode(d, sa - sb)
end

# PORT: pl-gmp.c mpq_to_double
"`q` as the nearest double (pl-gmp.c)."
mpq_to_double(q::Rational{BigInt})::Float64 = mpz_fdiv(numerator(q), denominator(q))

# PORT: pl-gmp.c mpq_set_double
# DIVERGES: returns the rational (`Rational{BigInt}` is by value) where upstream writes `r`; the
# continued fraction is run on `BigInt`s, `mpz_fdiv_qr` (floor) as `fldmod`; `mpq_set_d` is the exact
# `Rational{BigInt}(f)` (as in `promoteToMPQNumber`). `f` is finite (the callers check).
"The nice rational of the finite float `f` (pl-gmp.c `mpq_set_double`): continued fractions until it converts back to `f`."
function mpq_set_double(f::Float64)::Rational{BigInt}
    m = BigInt(1)                                           # (m,n) = (1,0)
    n = BigInt(0)
    p = BigInt(0)                                           # (p,q) = (0,1)
    q = BigInt(1)
    r = Rational{BigInt}(f)                                 # mpq_set_d
    v = numerator(r)                                        # (v,w) == (r.num, r.den)
    w = denominator(r)
    fp = reinterpret(UInt64, f)
    while true
        d, u = fldmod(v, w)                                 # mpz_fdiv_qr
        p += d * m                                          # mpz_addmul
        q += d * n
        rp = mpz_fdiv(p, q)
        if reinterpret(UInt64, rp) == fp || iszero(u)       # terminating conditions
            return p // q                                   # final answer, p & q are co-prime
        end
        v = w
        w = u
        m, p = p, m                                         # mpz_swap
        n, q = q, n
    end
end

# ── comparison (pl-gmp.c) ────────────────────────────────────────────────────────────────────────
# PORT: pl-gmp.c cmpFloatNumbers
# DIVERGES: the bit-pattern test first, as upstream's (its reason, the x87 extended register, does
# not arise here; the result is the same).
"Compare `n1`, `n2`, one of them a float, the other converted to a double (pl-gmp.c)."
function cmpFloatNumbers(n1::number, n2::number)::Int
    if n1.type === V_FLOAT
        isnan(n1.f) && return CMP_NOTEQ
        t2 = n2.type
        d2 = if t2 === V_INTEGER
            Float64(n2.i)                                   # (double)n2->value.i
        elseif t2 === V_MPZ
            mpz_to_double(n2.mpz)
        else
            mpq_to_double(n2.mpq)                           # V_MPQ
        end
        f1 = n1.f
        return if reinterpret(UInt64, f1) == reinterpret(UInt64, d2)
            CMPEX_EQUAL
        elseif f1 == d2
            CMPEX_EQUAL
        elseif f1 < d2
            CMPEX_LESS
        else
            CMPEX_GREATER
        end
    end
    @assert n2.type === V_FLOAT
    isnan(n2.f) && return CMP_NOTEQ                         # CMP_NOTEQ != -CMP_NOTEQ :(
    return -cmpFloatNumbers(n2, n1)
end

# PORT: pl-gmp.c cmpNumbers
"Compare `n1`, `n2` (pl-gmp.c): `CMPEX_LESS`/`EQUAL`/`GREATER`, or `CMP_NOTEQ` for a NaN."
function cmpNumbers(ld::PL_local_data, n1::number, n2::number)::Int
    if n1.type != n2.type
        if n1.type === V_FLOAT || n2.type === V_FLOAT
            return cmpFloatNumbers(n1, n2)
        end
        rc = make_same_type_numbers(ld, n1, n2)
        @assert rc
    end
    t = n1.type
    if t === V_INTEGER
        return cmp(n1.i, n2.i)                              # SCALAR_TO_CMP
    elseif t === V_MPZ
        return Int(sign(cmp(n1.mpz, n2.mpz)))               # SCALAR_TO_CMP(mpz_cmp(…), 0)
    elseif t === V_MPQ
        return Int(sign(cmp(n1.mpq, n2.mpq)))               # SCALAR_TO_CMP(mpq_cmp(…), 0)
    end
    n1.f == n2.f && return CMPEX_EQUAL                      # V_FLOAT
    lt = n1.f < n2.f
    gt = n1.f > n2.f
    !lt && !gt && return CMP_NOTEQ                          # either is NaN
    return Int(gt) - Int(lt)
end

# cmpReals() compares two real numbers of any type and is mathematically correct: floats and 64 bit
# integers without extended arithmetic, the rest by the bignum library's compare. Upstream's large 4x4
# switch calls a targeted function per pair; a negated result is right for every pair but those with a
# float (-CMP_NOTEQ is wrong).
# PORT: pl-gmp.c cmp_i_i
"Compare two `int64_t` (pl-gmp.c): -1, 0 or 1."
cmp_i_i(i1::Int64, i2::Int64)::Int = Int(i1 > i2) - Int(i1 < i2)     # SCALAR_TO_CMP

# PORT: pl-gmp.c cmp_f_f
"Compare two doubles (pl-gmp.c): -1, 0 or 1, `CMP_NOTEQ` if either is a NaN."
function cmp_f_f(d1::Float64, d2::Float64)::Int
    (isnan(d1) || isnan(d2)) && return CMP_NOTEQ
    return Int(d1 > d2) - Int(d1 < d2)                      # SCALAR_TO_CMP
end

# PORT: pl-gmp.c cmp_i_f
# See https://stackoverflow.com/questions/58734034/ : the integer as the sum of two doubles, each exact.
"Compare an `int64_t` with a double, exactly (pl-gmp.c): -1, 0 or 1, `CMP_NOTEQ` for a NaN."
function cmp_i_f(i1::Int64, d2::Float64)::Int
    isnan(d2) && return CMP_NOTEQ
    if i1 >= 0
        d1_lo = Float64(i1 & Int64(0x00000000FFFFFFFF))     # TOD(i1 & 0x00000000FFFFFFFF)
        d1_hi = Float64(i1 & Int64(-4294967296))            # TOD(i1 & 0xFFFFFFFF00000000)
    else
        d1_lo = Float64(i1 | Int64(-4294967296))            # TOD(i1 | 0xFFFFFFFF00000000)
        d1_hi = Float64(i1 | Int64(0x00000000FFFFFFFF)) + 1.0
    end
    x = d2 - d1_hi
    return Int(d1_lo > x) - Int(d1_lo < x)                  # SCALAR_TO_CMP(d1_lo, d2-d1_hi)
end

# PORT: pl-gmp.c cmp_z_z
"Compare two big integers (pl-gmp.c): -1, 0 or 1."
cmp_z_z(z1::BigInt, z2::BigInt)::Int = Int(sign(cmp(z1, z2)))        # mpz_cmp

# PORT: pl-gmp.c cmp_q_q
"Compare two rationals (pl-gmp.c): -1, 0 or 1."
cmp_q_q(q1::Rational{BigInt}, q2::Rational{BigInt})::Int =
    Int(sign(cmp(q1, q2)))                                  # mpq_cmp

# PORT: pl-gmp.c cmp_z_i
"Compare a big integer with an `int64_t` (pl-gmp.c): -1, 0 or 1."
cmp_z_i(z1::BigInt, i2::Int64)::Int = Int(sign(cmp(z1, i2)))         # mpz_cmp_si

# PORT: pl-gmp.c cmp_q_i
# `mpq_cmp_si(q1, i2, 1)` is a cross multiplication, written out (a denominator is > 0).
"Compare a rational with an `int64_t` (pl-gmp.c): -1, 0 or 1."
cmp_q_i(q1::Rational{BigInt}, i2::Int64)::Int =
    Int(sign(cmp(numerator(q1), BigInt(i2) * denominator(q1))))

# PORT: pl-gmp.c cmp_z_f
"Compare a big integer with a double (pl-gmp.c): exact, an infinity compares correctly; NaN is `CMP_NOTEQ`."
function cmp_z_f(z1::BigInt, d2::Float64)::Int
    isnan(d2) && return CMP_NOTEQ
    return Int(z1 > d2) - Int(z1 < d2)                      # mpz_cmp_d handles infinities
end

# PORT: pl-gmp.c cmp_f_q
"Compare a double with a rational (pl-gmp.c): the double is made an exact rational first."
function cmp_f_q(d1::Float64, q2::Rational{BigInt})::Int
    isnan(d1) && return CMP_NOTEQ
    d1 == Inf && return CMPEX_GREATER
    d1 == -Inf && return CMPEX_LESS
    return cmp_q_q(Rational{BigInt}(d1), q2)                # mpq_set_d: exact
end

# PORT: pl-gmp.c cmp_q_z
# `mpq_cmp_z(q1, z2)`: a cross multiplication, written out (a denominator is > 0).
"Compare a rational with a big integer (pl-gmp.c): -1, 0 or 1."
cmp_q_z(q1::Rational{BigInt}, z2::BigInt)::Int =
    Int(sign(cmp(numerator(q1), z2 * denominator(q1))))

# PORT: pl-gmp.c cmpReals
"Compare two real numbers of any type, mathematically correctly (pl-gmp.c): `CMP_NOTEQ` if a NaN is involved."
function cmpReals(n1::number, n2::number)::Int
    t1 = n1.type
    t2 = n2.type
    if t1 === V_INTEGER
        t2 === V_INTEGER && return cmp_i_i(n1.i, n2.i)
        t2 === V_FLOAT && return cmp_i_f(n1.i, n2.f)
        t2 === V_MPZ && return -cmp_z_i(n2.mpz, n1.i)
        t2 === V_MPQ && return -cmp_q_i(n2.mpq, n1.i)
    elseif t1 === V_FLOAT
        if t2 === V_INTEGER
            rc = cmp_i_f(n2.i, n1.f)
            return rc == CMP_NOTEQ ? rc : -rc
        elseif t2 === V_FLOAT
            return cmp_f_f(n1.f, n2.f)
        elseif t2 === V_MPZ
            rc = cmp_z_f(n2.mpz, n1.f)
            return rc == CMP_NOTEQ ? rc : -rc
        elseif t2 === V_MPQ
            return cmp_f_q(n1.f, n2.mpq)
        end
    elseif t1 === V_MPZ
        t2 === V_INTEGER && return cmp_z_i(n1.mpz, n2.i)
        t2 === V_FLOAT && return cmp_z_f(n1.mpz, n2.f)
        t2 === V_MPZ && return cmp_z_z(n1.mpz, n2.mpz)
        t2 === V_MPQ && return -cmp_q_z(n2.mpq, n1.mpz)
    elseif t1 === V_MPQ
        t2 === V_INTEGER && return cmp_q_i(n1.mpq, n2.i)
        if t2 === V_FLOAT
            rc = cmp_f_q(n2.f, n1.mpq)
            return rc == CMP_NOTEQ ? rc : -rc
        end
        t2 === V_MPZ && return cmp_q_z(n1.mpq, n2.mpz)
        t2 === V_MPQ && return cmp_q_q(n1.mpq, n2.mpq)
    end
    return CMP_NOTEQ                                        # unrecognized type?, treat as nan
end

# ── making big integers (pl-gmp.c, GMP) ─────────────────────────────────────────────────────────
# PORT: pl-gmp.c mpz_init_set_si64
# DIVERGES: returns the new integer where upstream initialises `mpz`; Julia's `BigInt(::Int64)` is `mpz_init_set_si`
# on a 64-bit `long`, the branch upstream takes for SIZEOF_LONG == 8 (the 32-bit `mpz_import` path is not needed).
"The integer `i` as a `BigInt` (pl-gmp.c `mpz_init_set_si64`)."
mpz_init_set_si64(i::Int64)::BigInt = BigInt(i)

# PORT: pl-gmp.c mpz_init_set_uint64
# DIVERGES: returns the new integer where upstream initialises `mpz`; `mpz_init_set_ui` of the `O_GMP`, SIZEOF_LONG == 8 branch.
"The integer `i` as a `BigInt` (pl-gmp.c `mpz_init_set_uint64`)."
mpz_init_set_uint64(i::UInt64)::BigInt = BigInt(i)

# PORT: pl-gmp.c mpz_init_max_uint
# DIVERGES: returns the new integer where upstream initialises `mpz`.
"The largest unsigned integer of `bits` bits, `2^bits - 1`, as a `BigInt` (pl-gmp.c `mpz_init_max_uint`)."
function mpz_init_max_uint(bits::Int)::BigInt
    mpz = mpz_init_set_si64(Int64(1))                       # mpz_init_set_si(mpz, 1)
    mpz = mpz << bits                                       # mpz_mul_2exp(mpz, mpz, bits)
    return mpz - 1                                          # mpz_sub_ui(mpz, mpz, 1)
end

# PORT: pl-gmp.c clearGMPNumber
# DIVERGES: nothing to clear (a `number`'s big integer and rational are Julia's GC's, and none has its limbs on the
# Prolog stacks, so `MPZ_ON_STACK` is never true); kept so the callers read as upstream's, as `clearNumber`.
"Release the GMP storage of a number (pl-gmp.c `clearGMPNumber`): nothing, here."
clearGMPNumber(n::number)::Nothing = nothing

# PORT: pl-gmp.c ensureWritableNumber
# DIVERGES: no big integer of a `number` is a read-only view on the Prolog stacks (`get_bigint` reads a `BigInt`), so
# there is nothing to copy off the stack.
"Make a number's big integers writable (pl-gmp.c `ensureWritableNumber`): they always are, here."
ensureWritableNumber(n::number)::Nothing = nothing

# ── big integers to machine integers, and the integer root (pl-gmp.c, GMP) ───────────────────────
# PORT: pl-gmp.c mpz_to_int64
# DIVERGES: returns `(fits, value)`, where upstream writes `*i` and returns the flag.
"The `Int64` an integer `mpz` is, if it fits (pl-gmp.c): `(true, value)`, else `(false, 0)`."
function mpz_to_int64(mpz::BigInt)::Tuple{Bool, Int64}
    if typemin(Int64) <= mpz <= typemax(Int64)              # MPZ_MIN_INT64 .. MPZ_MAX_INT64
        return (true, Int64(mpz))
    end
    return (false, Int64(0))
end

# PORT: pl-gmp.c mpz_to_uint64
# DIVERGES: returns `(status, value)`, where upstream writes `*i` and returns the status.
"The `UInt64` an integer `mpz` is (pl-gmp.c): `(0, value)`; `(-1, 0)` if negative, `(1, 0)` if too big."
function mpz_to_uint64(mpz::BigInt)::Tuple{Int, UInt64}
    mpz < 0 && return (-1, UInt64(0))
    mpz <= typemax(UInt64) && return (0, UInt64(mpz))
    return (1, UInt64(0))
end

# GMP's `mpz_root(rop, op, n)`: the truncated integer `n`th root of `op`, and whether it is exact. A
# negative `op` has a root for odd `n` only (the callers check); the root is the negative of its
# magnitude's. Newton's iteration from a power of two above the root, as GMP's does in effect.
"The truncated integer `n`th root of `x` (GMP `mpz_root`) and whether `root^n == x`."
function mpz_root(x::BigInt, n::UInt64)::Tuple{BigInt, Bool}
    iszero(x) && return (BigInt(0), true)
    if x < 0
        r, exact = mpz_root(-x, n)
        return (-r, exact)
    end
    n == 1 && return (x, true)
    nb = ndigits(x; base=2)                                 # mpz_sizeinbase(x, 2)
    n >= nb && return (BigInt(1), isone(x))                 # 1 <= x < 2^nb <= 2^n: the root is 1
    if n == 2
        s = isqrt(x)                                        # mpz_sqrt
        return (s, s * s == x)
    end
    k = Int(n)
    y = BigInt(1) << cld(nb, k)                             # >= the root
    while true
        t = ((k - 1) * y + x ÷ y^(k - 1)) ÷ k
        t >= y && break
        y = t
    end
    return (y, y^k == x)
end

# ── the public interface (pl-gmp.c, GMP) ─────────────────────────────────────────────────────────
# PORT: pl-gmp.c PL_get_mpz
# DIVERGES: returns the integer (a fresh `BigInt`), or `nothing` where upstream returns false; an `mpz_t` an argument
# is written into has no Julia equivalent.
"The integer term reference `t` holds, as a `BigInt` (pl-gmp.c `PL_get_mpz`); `nothing` if it holds no integer."
function PL_get_mpz(ld::PL_local_data{T}, t::term_t)::Union{Nothing, BigInt} where {T}
    n = number()
    PL_get_number(ld, t, n) || return nothing               # deRef(p); isInteger(*p)
    n.type === V_INTEGER && return mpz_init_set_si64(n.i)   # promoteToMPZNumber; mpz_set
    n.type === V_MPZ && return Base.GMP.MPZ.set(n.mpz)       # mpz_set(mpz, n.value.mpz)
    return nothing
end

# PORT: pl-gmp.c PL_get_mpq
# DIVERGES: returns the rational (a fresh `Rational{BigInt}`), or `nothing` where upstream returns false; an `mpq_t`
# an argument is written into has no Julia equivalent. An integer is the rational over 1.
"The rational (or integer) term reference `t` holds, as a `Rational{BigInt}` (pl-gmp.c `PL_get_mpq`); `nothing` if none."
function PL_get_mpq(
    ld::PL_local_data{T}, t::term_t
)::Union{Nothing, Rational{BigInt}} where {T}
    PL_is_rational(ld, t) || return nothing                 # PL_is_rational(t)
    n = number()
    PL_get_number(ld, t, n) || return nothing               # get_rational(*p, &n)
    if n.type === V_INTEGER
        return Rational{BigInt}(mpz_init_set_si64(n.i), BigInt(1))      # mpq_set_si(mpq, n.value.i, 1L)
    elseif n.type === V_MPZ
        return Rational{BigInt}(Base.GMP.MPZ.set(n.mpz), BigInt(1))     # mpq_set_z(mpq, n.value.mpz)
    elseif n.type === V_MPQ
        return Rational{BigInt}(copy(numerator(n.mpq)), copy(denominator(n.mpq)))   # mpq_set
    end
    return nothing
end

# PORT: pl-gmp.c PL_unify_mpz
# DIVERGES: takes a `BigInt` where upstream takes an `mpz_t`; the number holds a copy, as upstream's `mpz_set` makes.
"Unify term reference `t` with the integer `mpz` (pl-gmp.c `PL_unify_mpz`)."
function PL_unify_mpz(ld::PL_local_data{T}, t::term_t, mpz::BigInt)::Bool where {T}
    n = number()
    n.type = V_MPZ
    n.mpz = Base.GMP.MPZ.set(mpz)                            # mpz_init(n.value.mpz); mpz_set(n.value.mpz, mpz)
    rc = PL_unify_number(ld, t, n)
    clearNumber(n)
    return rc
end

# PORT: pl-gmp.c PL_unify_mpq
# DIVERGES: takes a `Rational{BigInt}` where upstream takes an `mpq_t`; the number holds a copy, as upstream's `mpq_set`
# makes.
"Unify term reference `t` with the rational `mpq` (pl-gmp.c `PL_unify_mpq`)."
function PL_unify_mpq(
    ld::PL_local_data{T}, t::term_t, mpq::Rational{BigInt}
)::Bool where {T}
    n = number()
    n.type = V_MPQ
    n.mpq = Rational{BigInt}(copy(numerator(mpq)), copy(denominator(mpq)))  # mpq_init; mpq_set(n.value.mpq, mpq)
    rc = PL_unify_number(ld, t, n)
    clearNumber(n)
    return rc
end

# RECB: the machine independent form of a big number in a record (pl-gmp.c IMPORT/EXPORT): four bytes of
# byte count, big endian, negative for a negative number, then the magnitude, most significant byte first.
# A rational writes both counts first, then both magnitudes.

# PORT: pl-gmp.c add_mpz_size_buffer
# DIVERGES: takes the number's sign as `neg` (upstream reads it from the `mpz_t`) and appends to a
# `Vector{UInt8}` (upstream: a `Buffer` it has grown).
"Append the byte count `size` of a number, four bytes big endian, negative when `neg` (pl-gmp.c)."
function add_mpz_size_buffer(b::Vector{UInt8}, neg::Bool, size::Int)::Nothing
    hdrsize = neg ? -size : size
    push!(b, ((hdrsize >> 24) & 0xff) % UInt8)
    push!(b, ((hdrsize >> 16) & 0xff) % UInt8)
    push!(b, ((hdrsize >> 8) & 0xff) % UInt8)
    push!(b, (hdrsize & 0xff) % UInt8)
    return nothing
end

# ORIGINAL: not a function of pl-gmp.c but the libgmp call `add_mpz_bits_buffer` makes
# (`mpz_export(top, &count, 1, 1, 1, 0, mpz)`): the magnitude's bytes, most significant first; none for zero.
"The bytes of the magnitude of `z`, most significant first (libgmp `mpz_export` with order 1, size 1, endian 1)."
function _mpz_magnitude_bytes(z::BigInt)::Vector{UInt8}
    a = abs(z)
    bytes = UInt8[]
    while !iszero(a)
        push!(bytes, (a & 0xff) % UInt8)
        a >>= 8
    end
    return reverse!(bytes)
end

# PORT: pl-gmp.c add_mpz_bits_buffer
# DIVERGES: takes the already exported `bytes` (see `_mpz_magnitude_bytes`) where upstream exports into the buffer.
"Append the magnitude bytes of a number (pl-gmp.c)."
function add_mpz_bits_buffer(b::Vector{UInt8}, bytes::Vector{UInt8})::Nothing
    append!(b, bytes)
    return nothing
end

# PORT: pl-gmp.c addMPZToBuffer
# DIVERGES: `b` is a `Vector{UInt8}` it appends to, and `mpz` a `BigInt`; zero (which a record never holds: a
# small integer is an int64) writes a count of zero where upstream's `mpz_sizeinbase` gives one.
"Append `mpz` in the machine independent form to `b`: a four byte count, then the magnitude (pl-gmp.c `addMPZToBuffer`)."
function addMPZToBuffer(b::Vector{UInt8}, mpz::BigInt)::Nothing
    bytes = _mpz_magnitude_bytes(mpz)
    add_mpz_size_buffer(b, mpz < 0, length(bytes))
    add_mpz_bits_buffer(b, bytes)
    return nothing
end

# PORT: pl-gmp.c addMPQToBuffer
# DIVERGES: `b` is a `Vector{UInt8}` it appends to, and `mpq` a `Rational{BigInt}`.
"Append `mpq` to `b`: the two counts, then the numerator's and the denominator's magnitudes (pl-gmp.c `addMPQToBuffer`)."
function addMPQToBuffer(b::Vector{UInt8}, mpq::Rational{BigInt})::Nothing
    num = numerator(mpq)
    den = denominator(mpq)
    num_bytes = _mpz_magnitude_bytes(num)
    den_bytes = _mpz_magnitude_bytes(den)
    add_mpz_size_buffer(b, num < 0, length(num_bytes))
    add_mpz_size_buffer(b, den < 0, length(den_bytes))
    add_mpz_bits_buffer(b, num_bytes)
    add_mpz_bits_buffer(b, den_bytes)
    return nothing
end

# PORT: pl-gmp.c load_mpz_size
# DIVERGES: reads from a `Vector{UInt8}` at the 1-based `pos` and returns the signed size and the position after it.
"Read the four byte big endian signed count at `pos`: `(size, pos + 4)` (pl-gmp.c)."
function load_mpz_size(data::Vector{UInt8}, pos::Int)::Tuple{Int, Int}
    usize = UInt32(0)
    usize |= UInt32(data[pos]) << 24
    usize |= UInt32(data[pos + 1]) << 16
    usize |= UInt32(data[pos + 2]) << 8
    usize |= UInt32(data[pos + 3])
    return (Int(reinterpret(Int32, usize)), pos + 4)
end

# PORT: pl-gmp.c load_abs_mpz_size
# DIVERGES: returns `(size, neg, pos)` where upstream writes `*szp` and `*neg`.
"Read a count and split it into its magnitude and sign: `(size, neg, pos + 4)` (pl-gmp.c)."
function load_abs_mpz_size(data::Vector{UInt8}, pos::Int)::Tuple{Int, Bool, Int}
    (size, pos) = load_mpz_size(data, pos)
    return (abs(size), size < 0, pos)
end

# PORT: pl-gmp.c load_mpz_bits
# DIVERGES: builds a `BigInt` (upstream imports into a dummy `mpz` placed on the global stack) and returns it with the position.
"Read `size` magnitude bytes at `pos` as a number, negated when `neg`: `(z, pos + size)` (pl-gmp.c)."
function load_mpz_bits(
    data::Vector{UInt8}, pos::Int, size::Int, neg::Bool
)::Tuple{BigInt, Int}
    z = BigInt(0)
    for i in 0:(size - 1)
        z <<= 8
        z |= data[pos + i]
    end
    return (neg ? -z : z, pos + size)
end

# PORT: pl-gmp.c loadMPZFromCharp
# DIVERGES: reads from a `Vector{UInt8}` at `pos` and returns the number with the position after it; upstream lays
# the limbs on the global stack at `*store` (the caller here puts the value into the value table).
"Read a number written by `addMPZToBuffer` at `pos`: `(z, pos after it)` (pl-gmp.c `loadMPZFromCharp`)."
function loadMPZFromCharp(data::Vector{UInt8}, pos::Int)::Tuple{BigInt, Int}
    (size, neg, pos) = load_abs_mpz_size(data, pos)
    return load_mpz_bits(data, pos, size, neg)
end

# PORT: pl-gmp.c loadMPQFromCharp
# DIVERGES: as `loadMPZFromCharp`: the rational is returned with the position after it, not laid on the stack.
"Read a rational written by `addMPQToBuffer` at `pos`: `(q, pos after it)` (pl-gmp.c `loadMPQFromCharp`)."
function loadMPQFromCharp(data::Vector{UInt8}, pos::Int)::Tuple{Rational{BigInt}, Int}
    (num_size, num_neg, pos) = load_abs_mpz_size(data, pos)
    (den_size, den_neg, pos) = load_abs_mpz_size(data, pos)
    (num, pos) = load_mpz_bits(data, pos, num_size, num_neg)
    (den, pos) = load_mpz_bits(data, pos, den_size, den_neg)
    return (Rational{BigInt}(num, den), pos)
end

# PORT: pl-gmp.c skipMPZOnCharp
# DIVERGES: `data` is a `Vector{UInt8}` with the 1-based `pos`; the position after the number is returned (upstream: a pointer).
"The position after the number `addMPZToBuffer` wrote at `pos` (pl-gmp.c `skipMPZOnCharp`)."
function skipMPZOnCharp(data::Vector{UInt8}, pos::Int)::Int
    (size, _, pos) = load_abs_mpz_size(data, pos)
    return pos + size
end

# PORT: pl-gmp.c skipMPQOnCharp
# DIVERGES: as `skipMPZOnCharp`.
"The position after the rational `addMPQToBuffer` wrote at `pos` (pl-gmp.c `skipMPQOnCharp`)."
function skipMPQOnCharp(data::Vector{UInt8}, pos::Int)::Int
    (num_size, _, pos) = load_abs_mpz_size(data, pos)
    (den_size, _, pos) = load_abs_mpz_size(data, pos)
    pos += num_size
    pos += den_size
    return pos
end

# PORT: pl-gmp.c check_mpz_charp
# SYNC: 10.1.21
# DIVERGES: `sdata`, `bits` and `stop` (one past the last byte) are 1-based positions of `data`; returns `(ok, size, neg)` where upstream
# writes `*szp` and `*negp`.
"The size and sign of the number whose count is at `sdata`, and whether its bits lie in `[bits, stop)` and are normalized; false for zero (pl-gmp.c)."
function check_mpz_charp(
    data::Vector{UInt8}, sdata::Int, bits::Int, stop::Int
)::Tuple{Bool, Int, Bool}
    (size, _) = load_mpz_size(data, sdata)
    size == Int(typemin(Int32)) && return (false, 0, false)
    neg = size < 0
    size = abs(size)
    if size == 0 || stop - bits < size || data[bits] == 0x00
        return (false, 0, neg)
    end
    return (true, size, neg)
end

# PORT: pl-gmp.c mpz_charp_wsize
# SYNC: 10.1.21
# (the `mp_limb_t` branch: a limb is a word)
"The number of global stack cells the `size` bytes of a number take (pl-gmp.c)."
function mpz_charp_wsize(size::Int)::Int
    limbsize = (size + sizeof(UInt64) - 1) ÷ sizeof(UInt64)
    return (limbsize * sizeof(UInt64) + sizeof(word) - 1) ÷ sizeof(word)
end

# PORT: pl-gmp.c checkMPZOnCharp
# SYNC: 10.1.21
# DIVERGES: positions for pointers, as `check_mpz_charp`; returns `(pos after the number, gsize)`, with position 0 where upstream returns
# NULL, and `gsize` the number of cells of upstream's global stack.
"""
Validate a number in `[pos, stop)` as `addMPZToBuffer` stored it, before `loadMPZFromCharp` loads it, which trusts its input (pl-gmp.c).
The number must be canonical: not a tagged integer.
"""
function checkMPZOnCharp(data::Vector{UInt8}, pos::Int, stop::Int)::Tuple{Int, Int}
    bits = pos + 4
    stop - pos < 4 && return (0, 0)
    ok, size, neg = check_mpz_charp(data, pos, bits, stop)
    ok || return (0, 0)
    if size <= 8                                            # must not be a tagged integer
        mag = UInt64(0)
        for i in 0:(size - 1)
            mag = (mag << 8) | data[bits + i]
        end
        if neg ? mag <= UInt64(-(PLMINTAGGEDINT + 1)) + 1 : mag <= UInt64(PLMAXTAGGEDINT)
            return (0, 0)
        end
    end
    return (bits + size, mpz_charp_wsize(size) + 2 + _MPZ_STACK_EXTRA)
end

# PORT: pl-gmp.c checkMPQOnCharp
# SYNC: 10.1.21
# DIVERGES: as `checkMPZOnCharp`.
"""
Validate a rational in `[pos, stop)` as `addMPQToBuffer` stored it, before `loadMPQFromCharp` loads it (pl-gmp.c): its numerator is not
zero, its denominator is larger than 1 and has no common factor with the numerator.
"""
function checkMPQOnCharp(data::Vector{UInt8}, pos::Int, stop::Int)::Tuple{Int, Int}
    num_bits = pos + 8                                      # sizes come first, then the bits
    stop - pos < 8 && return (0, 0)
    ok, num_size, _ = check_mpz_charp(data, pos, num_bits, stop)
    ok || return (0, 0)
    den_bits = num_bits + num_size
    ok, den_size, den_neg = check_mpz_charp(data, pos + 4, den_bits, stop)
    if !ok || den_neg || (den_size == 1 && data[den_bits] == 0x01)
        return (0, 0)
    end
    num, _ = load_mpz_bits(data, num_bits, num_size, false) # mpz_import
    den, _ = load_mpz_bits(data, den_bits, den_size, false)
    gcd(num, den) == 1 || return (0, 0)
    return (
        den_bits + den_size,
        mpz_charp_wsize(num_size) + mpz_charp_wsize(den_size) + 2 + 2 * _MPZ_STACK_EXTRA
    )
end

# PORT: pl-gmp.c isascii as _gmp_isascii
# DIVERGES: named `_gmp_isascii` (`Base.isascii` exists); upstream defines `isascii` only under `__WINDOWS__`, where gmp.lib lacks it.
"True when `c` is an ASCII code: `c >= 0 && c < 128` (pl-gmp.c `isascii`, the Windows definition for a gmp.lib without it)."
function _gmp_isascii(c::Int)::Bool
    return c >= 0 && c < 128
end

# ── the start-up of the number system (pl-gmp.c initGMP, GMPLIC1) ───────────────────────────────
# PORT: pl-gmp.c initGMP
# DIVERGES: of the body, only the last statement has an observable effect here. `initBF`, the `mpz_init_set_si64` constants
# (`MPZ_MIN_TAGGED`, `MPZ_MAX_TAGGED`, `MPZ_MIN_INT64`, `MPZ_MAX_INT64`, `MPZ_MAX_UINT64`) are inline comparisons in `put_mpz` and
# `mpz_to_int64`, and `mp_set_memory_functions(mp_alloc, mp_realloc, mp_free)` has no case (a BigInt allocates through Julia's
# GC, no limb sits on a Prolog stack: evidence/GMPGAP1/handoff.md rows 1-5): none of them is ported. The `#if O_GMP` license
# call is ported (`__GNU_MP__` is 6 at the pin: the `lgplv2+` branch). WHERE: upstream calls `initGMP()` from `setupProlog` (pl-setup.c:166), before
# any Prolog is loaded, when `GD->initialised` is false: `PL_license` then keeps the pair on its `pre_registered` list and
# `registerForeignLicenses` replays it at pl-init.c:1668, right after `GD->initialised = true`, with `system:license/2` (boot/license.pl)
# loaded. The kernel's `PL_license` (src/pl-fli.jl) has both branches, but its `setupProlog` runs before the boot (the template
# database's `licensed/2` has no clause, as swipl's boot image has none: test/db/test_boot_image_swipl.jl), so `initGMP!` is
# called at the replay's place, `PL_initialise_tail!`. `GD->gmp.initialised` is `gd.gmp_initialised`; `cleanupGMP!` (which resets it)
# is written in the next block (GMP2).
# DECLARED DIVERGENCE Q1 (the GMP arena; audit design Q1 option B, GAP-W3), one block for `mp_alloc`, `mp_realloc`, `mp_free`, `mp_cleanup`
# (and `mp_on_stack`), all at the pin 18168e62: `mp_set_memory_functions(mp_alloc, mp_realloc, mp_free)` is the C way to make GMP's limbs
# live in an `ar_context`, so that an evaluation which runs out of room can leave through `STACK_OVERFLOW_THROW` without a leaked limb.
#   * `mp_alloc` (pl-gmp.c:169-210): outside Prolog arithmetic it calls `smp_alloc` (:174-175); inside, `gmp_check_size` (:177, the
#     `max_integer_size` and stack-limit test of :147) and then a block of `ctx->alloc_buf` (GMP_STACK_ALLOC = 1024 `size_t` units,
#     256 since 11.1.0; pl-gmp.h:242; the fast path :186-193) or a `tmp_malloc` block on the `ctx->head`/`ctx->tail` list (:195-209).
#   * `mp_on_stack` (:214-221): the arena membership test, the one of the five that is written (above): nothing calls it here.
#   * `mp_free` (:224-263): `smp_free` outside arithmetic (:230); on the arena it gives back only the top block (:241-243); otherwise it
#     unlinks the block from the list and `tmp_free`s it (:262).
#   * `mp_realloc` (:268-333): `smp_realloc` outside arithmetic (:274); on the arena it grows the top block in place or shrinks (:291-303),
#     else `mp_alloc` plus `memcpy` (:305-311); on the list it `tmp_realloc`s and relinks (:316-330).
#   * `mp_cleanup` (:337-345): walks `ctx->head` and `mp_free`s every block still on the list; its one caller is the `AR_CLEANUP` macro
#     (pl-gmp.h:280-285, the call at :283), run when an evaluation is left by an exception. (`AR_END`, :275-279, only asserts an empty list.)
# WHAT JULIA DOES: a `BigInt` limb array is allocated and reclaimed by Julia's GC at every size, no `ar_context` exists, so there is no
# arena, no list, nothing to give back on a raised evaluation, and `initGMP!` replaces no allocator (`cleanupGMP!` gives none back). None of the other
# four has a function here. The pinned behaviour is the observable one: an `is/2` that builds a big intermediate and then raises leaves the database
# able to evaluate big integers at once (test/core_lang/test_gmp2.jl testset "Q1: a raised evaluation leaves no arena state"; expected values
# from swipl 10.1.20). The `max_integer_size` tripwire upstream reaches from `mp_alloc` (:177) and `mp_realloc` (:285) is `gmp_check_size`
# above, which `gmp_check_number` (src/pl-arith.jl) calls on a function's result.
"Register the license of the number library once per database: `PL_license(\"lgplv2+\", \"libgmp\")` behind `gd.gmp_initialised` (pl-gmp.c `initGMP`)."
function initGMP!(gd::PL_global_data{T}, ld::PL_local_data{T})::Nothing where {T}
    if !gd.gmp_initialised                                  # if ( !GD->gmp.initialised )
        gd.gmp_initialised = true                           # GD->gmp.initialised = true
        PL_license(gd, ld, "lgplv2+", "libgmp")             # PL_license("lgplv2+", "libgmp")
    end
    return nothing
end

# ── the clean-up of the number system (pl-gmp.c cleanupGMP, GMP2) ───────────────────────────────
# PORT: pl-gmp.c cleanupGMP
# DIVERGES: of the body only the flag has an object here. `mp_set_memory_functions(smp_alloc, smp_realloc, smp_free)` (under
# `O_MY_GMP_ALLOC`, `!GD->gmp.keep_alloc_functions`) gives back the allocator `initGMP` replaced: `initGMP!` replaces none (a
# `BigInt` allocates through Julia's GC, evidence/GMPGAP1/handoff.md rows 1-5), so there is nothing to give back; the five
# `mpz_clear` calls (`MPZ_MIN_TAGGED`, `MPZ_MAX_TAGGED`, `MPZ_MIN_INT64`, `MPZ_MAX_INT64`, `MPZ_MAX_UINT64`) free constants that
# `initGMP!` never made (they are inline comparisons in `put_mpz` and `mpz_to_int64`); the arena names are in the DECLARED DIVERGENCE Q1 block of `initGMP!` above. CALLER: `PL_cleanup` where the
# memory is reclaimed (pl-init.c:2057).
"Clear the once-flag of `initGMP!` (pl-gmp.c `cleanupGMP`): the next `initGMP!` on this database registers the license again. A database whose flag is not set is left as it is."
function cleanupGMP!(gd::PL_global_data{T})::Nothing where {T}
    if gd.gmp_initialised                                   # if ( GD->gmp.initialised )
        gd.gmp_initialised = false                          # GD->gmp.initialised = false
    end
    return nothing
end

# ── a big number's cells on the global stack, and its clause-index key (pl-gmp.c, pl-comp.h, pl-inline.h) ──
# DIVERGES (this section): the kernel holds a big integer as a `BigInt` and a rational as a `Rational{BigInt}` in a
# ground term (`mk_gnd`), never as indirect cells (ruling D1). What upstream keeps in the cells of an indirect, and what
# the clause index and the compiled code read from them, is kept here as the pure image: a `Vector{word}` of the cells
# the GMP build (`O_GMP`, 64-bit limbs, least significant first) lays out, and the functions that make and read it.
# Where upstream writes at `gTop` (`globalMPZ`, `globalMPQ`) the cells are RETURNED, header first and trailer last;
# where it reads at a `Word` (`get_mpz_from_stack`, `get_mpq_from_stack`, `get_mpz_from_code`, `get_mpq_from_code`,
# `bignum_index`) the cells and the 1-based index of that word are the arguments. An mpz that is on the stack already
# (`MPZ_ON_STACK`, the `copy` label) is left out: a `BigInt` owns its limbs. `MPZ_STACK_EXTRA` is here the private
# `_MPZ_STACK_EXTRA`; the count `mpz_wsize` gives (its first answer) is the length of `_mpz_limb_cells`.

# PORT: pl-inline.h KEY_INDEX_MAX
"The most data words of an indirect the clause index key hashes whole (pl-inline.h)."
const KEY_INDEX_MAX = 4

"The cells an mpz takes over its limbs, apart from the two header words (pl-gmp.h `MPZ_STACK_EXTRA`, `O_GMP`: 1)."
const _MPZ_STACK_EXTRA = 1

"The 64-bit limbs of `|mpz|`, least significant first: none for 0 (GMP's `_mp_d`, `abs(_mp_size)` of them)."
function _mpz_limb_cells(mpz::BigInt)::Vector{UInt64}
    limbs = UInt64[]
    x = abs(mpz)
    while !iszero(x)
        push!(limbs, UInt64(x & typemax(UInt64)))
        x >>= 64
    end
    return limbs
end

"The integer the `n` limbs at `start` of `cells` are, negative if `neg` (an mpz whose `_mp_d` points into `cells`)."
function _mpz_from_limbs(cells::AbstractVector{word}, start::Int, n::Int, neg::Bool)::BigInt
    x = BigInt(0)
    for k in (start + n - 1):-1:start
        x = (x << 64) + BigInt(cells[k])
    end
    return neg ? -x : x
end

# PORT: pl-gmp.c globalMPZ
# DIVERGES: returns the cells (see the section note): the header, the size word, the limbs, the trailer. The check that
# the header holds the size (`wsizeofInd(m) != wsz+MPZ_STACK_EXTRA`, `ERR_REPRESENTATION`) is not made: a `Vector` of
# 2^54 cells cannot exist.
"The cells of the indirect that holds `mpz` on the global stack (pl-gmp.c `globalMPZ`)."
function globalMPZ(mpz::BigInt)::Vector{word}
    limbs = _mpz_limb_cells(mpz)
    wsz = length(limbs)                                     # mpz_wsize
    m = mkIndHdr(wsz + _MPZ_STACK_EXTRA, TAG_INTEGER)
    cells = Vector{word}(undef, wsz + _MPZ_STACK_EXTRA + 2)
    cells[1] = m
    cells[2] = mpz_size_stack(Int32(mpz < 0 ? -wsz : wsz))  # MPZ_LIMB_SIZE(mpz)
    copyto!(cells, 3, limbs, 1, wsz)                        # no pad: whole words
    cells[end] = m
    return cells
end

# PORT: pl-gmp.c globalMPQ
# DIVERGES: returns the cells (see the section note): the header, the numerator's size word, the denominator's, the
# numerator's limbs, the denominator's, the trailer. The header's kind (`KIND_MPQ`) tells the rational from an integer.
"The cells of the indirect that holds `mpq` on the global stack (pl-gmp.c `globalMPQ`)."
function globalMPQ(mpq::Rational{BigInt})::Vector{word}
    num = numerator(mpq)
    den = denominator(mpq)
    num_limbs = _mpz_limb_cells(num)
    den_limbs = _mpz_limb_cells(den)
    num_wsz = length(num_limbs)
    den_wsz = length(den_limbs)
    m = mkIndHdr(num_wsz + den_wsz + 2 * _MPZ_STACK_EXTRA, KIND_MPQ)
    cells = Vector{word}(undef, num_wsz + den_wsz + 2 + 2 * _MPZ_STACK_EXTRA)
    cells[1] = m
    cells[2] = mpz_size_stack(Int32(num < 0 ? -num_wsz : num_wsz))
    cells[3] = mpz_size_stack(Int32(den_wsz))
    copyto!(cells, 4, num_limbs, 1, num_wsz)
    copyto!(cells, 4 + num_wsz, den_limbs, 1, den_wsz)
    cells[end] = m
    return cells
end

# PORT: pl-gmp.c get_mpz_from_stack
# DIVERGES: `p` is the 1-based index of the size word in `cells`; the VALUE is returned where upstream points an
# `mpz_t` at the limbs (read-only, valid until the stack moves).
"The integer whose size word is `cells[p]`, its limbs following (pl-gmp.c `get_mpz_from_stack`)."
function get_mpz_from_stack(cells::AbstractVector{word}, p::Int)::BigInt
    size = mpz_stack_size(cells[p])
    return _mpz_from_limbs(cells, p + 1, Int(abs(size)), size < 0)
end

# PORT: pl-gmp.c get_mpq_from_stack
# DIVERGES: as `get_mpz_from_stack`: `p` is the index of the numerator's size word, the VALUE is returned.
"The rational whose numerator's size word is `cells[p]` (pl-gmp.c `get_mpq_from_stack`)."
function get_mpq_from_stack(cells::AbstractVector{word}, p::Int)::Rational{BigInt}
    num_size = mpz_stack_size(cells[p])
    den_size = mpz_stack_size(cells[p + 1])
    num_wsz = Int(abs(num_size))                            # mpz_wsize(num, NULL)
    num = _mpz_from_limbs(cells, p + 2, num_wsz, num_size < 0)
    den = _mpz_from_limbs(cells, p + 2 + num_wsz, Int(abs(den_size)), den_size < 0)
    return num // den
end

# PORT: pl-comp.h code_get_indirect
# DIVERGES: `code` is a `Vector{word}` and `pc` a 1-based index into it; returns `(m, data, next)`, the header word, the
# index of the first data word and the index after the data (upstream's `*mp`, `*data` and the result).
"The indirect at `pc` of `code`: its header, where its data starts and where the next code starts (pl-comp.h)."
function code_get_indirect(code::AbstractVector{word}, pc::Int)::Tuple{word, Int, Int}
    m = code[pc]
    data = pc + 1
    return (m, data, data + wsizeofInd(m))
end

# PORT: pl-gmp.c get_mpz_from_code
# DIVERGES: `code` and `pc` as `code_get_indirect`; returns `(next, value)`, upstream's result and the `mpz_t` it fills.
"The integer in the code at `pc` of `code` and the index of the code after it (pl-gmp.c)."
function get_mpz_from_code(code::AbstractVector{word}, pc::Int)::Tuple{Int, BigInt}
    _, data, next = code_get_indirect(code, pc)
    return (next, get_mpz_from_stack(code, data))
end

# PORT: pl-gmp.c get_mpq_from_code
# DIVERGES: as `get_mpz_from_code`: returns `(next, value)`.
"The rational in the code at `pc` of `code` and the index of the code after it (pl-gmp.c)."
function get_mpq_from_code(
    code::AbstractVector{word}, pc::Int
)::Tuple{Int, Rational{BigInt}}
    _, data, next = code_get_indirect(code, pc)
    return (next, get_mpq_from_stack(code, data))
end

# PORT: pl-inline.h murmur_key
# DIVERGES: the `n` bytes are the words of `ptr` from the 1-based index `p`; `MurmurHashAligned2` takes the words as a
# 4-tuple (a shorter key padded with zero words, of which it reads the first `n` bytes only).
"The clause index key of the `n` bytes (a multiple of 8) at word `p` of `ptr` (pl-inline.h)."
function murmur_key(ptr::AbstractVector{word}, p::Int, n::Int)::word
    if n > sizeof(word) * KEY_INDEX_MAX
        data = (ptr[p], ptr[p + 1], ptr[p + n ÷ sizeof(word) - 1], word(n))
        k = word(MurmurHashAligned2(data, sizeof(word) * 4, MURMUR_SEED))
    else
        data = ntuple(j -> j <= n ÷ sizeof(word) ? ptr[p + j - 1] : word(0), Val(4))
        k = word(MurmurHashAligned2(data, n, MURMUR_SEED))
    end
    return clean_index_key(k)
end

# PORT: pl-gmp.c bignum_index
# DIVERGES: `cells` holds the indirect and `p` is the 1-based index of its header word (upstream: a pointer to it).
"The clause index key of the big number whose indirect header is `cells[p]` (pl-gmp.c `bignum_index`)."
function bignum_index(cells::AbstractVector{word}, p::Int)::word
    m = cells[p]
    n = wsizeofInd(m)
    q = p + 1                                               # p++: the data
    if n <= KEY_INDEX_MAX
        return murmur_key(cells, q, n * sizeof(word))
    elseif indKind(m) == KIND_MPQ                           # a rational
        data = word[
            cells[q] ⊻ (cells[q + 1] << (sizeof(word) * 4)),   # p[0]^p[1]<<(sizeof(p[0])*4)
            cells[q + 2], cells[q + 3], cells[q + n - 1]
        ]
    else
        data = word[cells[q], cells[q + 1], cells[q + 2], cells[q + n - 1]]
    end
    return murmur_key(data, 1, sizeof(data))
end

# ── bf_gmp.c (src/libbf/): the GMP API written over LibBF ──
# DIVERGES (this section): bf_gmp.c is compiled only into a LibBF build (`USE_LIBBF`, which the pin's CMake turns ON only when
# GMP is not found); the pin's default Linux build is a GMP build and the kernel's integers and rationals are `BigInt` and
# `Rational{BigInt}`, which the arithmetic calls directly (pl-arith.jl, pl-gmp.jl). The functions here are the emulation's
# ALGORITHMS over those two types, under the C names, and nothing in the kernel calls them: they are the oracle of a LibBF
# build's number layer (evidence/BFGMP1/table.md lists each function with its twin). An `mpz_t` is a `BigInt`; an `mpq_t`
# is a `Rational{BigInt}` (a canonical pair), or the two `BigInt`s of an `mpq_canonicalize` call. A LibBF number's exponent
# `expn` is the bit length of its magnitude (`_bf_expn`). An argument outside a function's domain (a zero denominator, a negative
# exponent, a non-finite double) is a `DivideError`/`DomainError` here. The random functions take the
# draw (`mt_rand_u32`, libbf's twister) as a function `rand_u32(state)::UInt32` and its `state`.

"The exponent LibBF stores for `n`: the bit length of its magnitude (`typemin(Int)`, `BF_EXP_ZERO`, for zero)."
function _bf_expn(n::BigInt)::Int
    iszero(n) && return typemin(Int)
    return Int(ndigits(n; base=2))
end

# PORT: bf_gmp.c mpz_gcd
# DIVERGES: the `#else` arm (Euclid on `bf_rem`) is not written: `STEIN` is 1 in bf_gmp.c. The shifts `mul_2exp(a, -k)` that
# make `a` and `b` odd are `>>`; `mpz_scan1(a, 0)` is `trailing_zeros`.
"The greatest common divisor of two integers, never negative (bf_gmp.c `mpz_gcd`): Euclid steps while the bit lengths differ by more than 5, then Stein's binary gcd."
function mpz_gcd(n1::BigInt, n2::BigInt)::BigInt
    iszero(n1) && return abs(n2)
    iszero(n2) && return abs(n1)
    a = abs(n1)
    b = abs(n2)
    while abs(_bf_expn(a) - _bf_expn(b)) > 5               # a large difference between a and b
        r = rem(a, b)                                       # mpz_tdiv_r: reduce somewhat with Euclid
        iszero(r) && return b                               # a remainder of 0: the answer is b
        a, b = b, r                                         # mpz_swap(a, b); mpz_swap(b, r)
    end
    als1 = trailing_zeros(a)                                # reduce a and b to odd
    a >>= als1
    bls1 = trailing_zeros(b)
    b >>= bls1
    k = min(als1, bls1)
    r = BigInt(0)
    while true                                              # now Stein; a and b are odd here
        if _bf_expn(a) < 64 && _bf_expn(b) < 64             # both fit in 64 bits: the int64 gcd
            r = BigInt(i64_gcd(Int64(a), Int64(b)))
            break
        end
        r = a - b                                           # r is even, b odd
        if iszero(r)
            r = a                                           # a == b
            break
        elseif r < 0                                        # a < b
            b = a
            r = -r
        end
        a = r >> trailing_zeros(r)                          # |a - b|, made odd again
    end
    return r << k                                           # mpz_mul_2exp(r, r, k)
end

# PORT: bf_gmp.c mpz_lcm
# DIVERGES: the quotient `n1*n2/gcd` takes the sign of the product (the gcd is never negative), so the result is negative
# when exactly one argument is, as in bf_gmp.c. Both arguments zero: a `DivideError`.
"The least common multiple as bf_gmp.c computes it: `n1*n2` divided exactly by their `mpz_gcd`."
function mpz_lcm(n1::BigInt, n2::BigInt)::BigInt
    prod = n1 * n2
    g = mpz_gcd(n1, n2)
    iszero(g) && throw(DivideError())
    return div(prod, g)                                     # mpz_divexact
end

# PORT: bf_gmp.c mpz_pow_ui
"`n` to the unsigned power `x` by repeated squaring (bf_gmp.c `mpz_pow_ui`); `0^0` is 1."
function mpz_pow_ui(n::BigInt, x::UInt)::BigInt
    N = copy(n)
    r = BigInt(1)
    while x != 0
        if (x & 0x1) != 0
            r *= N
            x -= 0x1
        end
        x = x ÷ 0x2
        N *= N
    end
    return r
end

# PORT: bf_gmp.c mpz_ui_pow_ui
"`n` to the power `x`, both unsigned (bf_gmp.c `mpz_ui_pow_ui`): in 64-bit words until a product overflows, then in `BigInt`s from the state before that step."
function mpz_ui_pow_ui(n::UInt64, x::UInt64)::BigInt
    N = n
    R = UInt64(1)
    overflow = false
    while x != 0
        R1 = R
        x1 = x
        if (x & 0x1) != 0
            R1, o = Base.Checked.mul_with_overflow(R, N)
            if o
                overflow = true
                break
            end
            x1 -= 0x1
        end
        x1 = x1 ÷ 0x2
        N1, o = Base.Checked.mul_with_overflow(N, N)
        if o
            overflow = true
            break
        end
        x = x1
        R = R1
        N = N1
    end
    overflow || return BigInt(R)                            # mpz_set_ui64(r, R)
    Nz = BigInt(N)
    r = BigInt(R)
    while x != 0
        if (x & 0x1) != 0
            r *= Nz
            x -= 0x1
        end
        x = x ÷ 0x2
        Nz *= Nz
    end
    return r
end

# PORT: bf_gmp.c mpz_powm
# DIVERGES: a negative exponent is outside the domain: a `DomainError`. An exponent 0 answers 1 without
# reducing it by `modulus`, as upstream (`mpz_set_ui(r, 1)` and no loop); a modulus 0 is a `DivideError` when the loop would run (exponent not 0).
# `mpz_fdiv_r` is `mod` (the sign of the modulus).
"`base` to the power `expo` modulo `modulus` (bf_gmp.c `mpz_powm`): the modulo is taken at every step to keep the operands small."
function mpz_powm(base::BigInt, expo::BigInt, modulus::BigInt)::BigInt
    expo < 0 && throw(DomainError(expo, "mpz_powm: negative exponent"))
    iszero(modulus) && !iszero(expo) && throw(DivideError())   # the first `mpz_fdiv_r`
    N = copy(base)
    x = copy(expo)
    r = BigInt(1)
    while !iszero(x)
        if isodd(x)                                         # mpz_scan1(x, 0) == 0
            r = mod(r * N, modulus)                         # mpz_mul; mpz_fdiv_r
            x -= 1                                          # mpz_sub_ui
        end
        x = x >> 1                                          # mpz_fdiv_q_ui(x, x, 2)
        N = mod(N * N, modulus)
    end
    return r
end

# PORT: bf_gmp.c mpq_canonicalize
# DIVERGES: the pair is passed and returned (no `mpq_t` that can hold a pair that is not in lowest terms). A zero
# denominator is a `DivideError`.
"The lowest terms of `num/den` with a positive denominator (bf_gmp.c `mpq_canonicalize`): both divided by their gcd, the sign moved to the numerator."
function mpq_canonicalize(num::BigInt, den::BigInt)::Tuple{BigInt, BigInt}
    iszero(den) && throw(DivideError())
    g = mpz_gcd(num, den)
    n = div(num, g)                                         # mpz_divexact
    d = div(den, g)
    if d < 0                                                # q[1].sign
        n = -n
        d = -d
    end
    return (n, d)
end

# PORT: bf_gmp.c mpq_set_d
# DIVERGES: a NaN or an infinity (undefined in C: `frexp` leaves the exponent unspecified) is a `DomainError`.
"The exact rational of the double `f` (bf_gmp.c `mpq_set_d`): the mantissa as a 53-bit integer, times a power of two, in lowest terms."
function mpq_set_d(f::Float64)::Rational{BigInt}
    isfinite(f) || throw(DomainError(f, "mpq_set_d: not a finite number"))
    m, e = frexp(f)
    man = Int64(ldexp(m, 53))                               # (int64_t)scalbn(m, 53)
    e -= 53
    num = BigInt(man)
    den = BigInt(1)
    if e > 0
        num <<= e                                           # mul_2exp(mpq_numref(r), exp)
    else
        den <<= -e                                          # mul_2exp(mpq_denref(r), -exp)
    end
    n, d = mpq_canonicalize(num, den)
    return Base.unsafe_rational(n, d)
end

"`cmp(q1, n/d)` by cross multiplication (the body `mpq_cmp` shares with `mpq_cmp_ui` and `mpq_cmp_si`): -1, 0 or 1."
function _mpq_cmp_pair(q1::Rational{BigInt}, n::BigInt, d::BigInt)::Int
    numa = numerator(q1) * d                                # mpz_mul(numa, q1.num, q2.den)
    numb = n * denominator(q1)                              # mpz_mul(numb, q2.num, q1.den)
    return cmp(numa, numb)                                  # mpz_cmp = bf_cmp
end

# PORT: bf_gmp.c mpq_cmp
"Compare two rationals (bf_gmp.c `mpq_cmp`): -1, 0 or 1, by cross multiplication."
function mpq_cmp(q1::Rational{BigInt}, q2::Rational{BigInt})::Int
    return _mpq_cmp_pair(q1, numerator(q2), denominator(q2))
end

# PORT: bf_gmp.c mpq_cmp_ui
# DIVERGES: `mpq_set_ui`'s `assert((int64_t)n >= 0)` (and the same for `d`) is an `ArgumentError`. A denominator `d` of 0
# is not an error here either: the cross multiplication simply sees `n/0` as `n * den(q1)` against 0.
"Compare `q1` with `n/d` (bf_gmp.c `mpq_cmp_ui`; `n` and `d` as unsigned long, each at most `typemax(Int64)`)."
function mpq_cmp_ui(q1::Rational{BigInt}, n::UInt64, d::UInt64)::Int
    (n <= typemax(Int64) && d <= typemax(Int64)) ||
        throw(ArgumentError("mpq_set_ui: (int64_t)n >= 0 and (int64_t)d >= 0"))
    return _mpq_cmp_pair(q1, BigInt(n), BigInt(d))
end

# PORT: bf_gmp.c mpq_cmp_si
"Compare `q1` with `n/d` (bf_gmp.c `mpq_cmp_si`; `n` a signed long, `d` an unsigned long)."
function mpq_cmp_si(q1::Rational{BigInt}, n::Int64, d::UInt64)::Int
    return _mpq_cmp_pair(q1, BigInt(n), BigInt(d))
end

# PORT: bf_gmp.c mpq_cmp_z
"Compare `q1` with the integer `z2` (bf_gmp.c `mpq_cmp_z`): `num(q1)` against `den(q1) * z2`."
function mpq_cmp_z(q1::Rational{BigInt}, z2::BigInt)::Int
    num = denominator(q1) * z2
    return cmp(numerator(q1), num)
end

# PORT: bf_gmp.c mpq_addsub
"`q1 + q2` (`add` true) or `q1 - q2` over the common denominator `den1 * den2`, in lowest terms (bf_gmp.c `mpq_addsub`)."
function mpq_addsub(q1::Rational{BigInt}, q2::Rational{BigInt}, add::Bool)::Rational{BigInt}
    den = denominator(q1) * denominator(q2)
    numa = numerator(q1) * denominator(q2)
    numb = numerator(q2) * denominator(q1)
    num = add ? numa + numb : numa - numb
    n, d = mpq_canonicalize(num, den)
    return Base.unsafe_rational(n, d)
end

# PORT: bf_gmp.c mpq_add
"`q1 + q2` (bf_gmp.c `mpq_add`)."
function mpq_add(q1::Rational{BigInt}, q2::Rational{BigInt})::Rational{BigInt}
    return mpq_addsub(q1, q2, true)
end

# PORT: bf_gmp.c mpq_sub
"`q1 - q2` (bf_gmp.c `mpq_sub`)."
function mpq_sub(q1::Rational{BigInt}, q2::Rational{BigInt})::Rational{BigInt}
    return mpq_addsub(q1, q2, false)
end

# PORT: bf_gmp.c mpq_mul
"`q1 * q2` (bf_gmp.c `mpq_mul`): the products of the numerators and of the denominators, in lowest terms."
function mpq_mul(q1::Rational{BigInt}, q2::Rational{BigInt})::Rational{BigInt}
    n, d = mpq_canonicalize(
        numerator(q1) * numerator(q2), denominator(q1) * denominator(q2)
    )
    return Base.unsafe_rational(n, d)
end

# PORT: bf_gmp.c mpq_div
# DIVERGES: a divisor `q2` of 0 makes the denominator 0: a `DivideError` (from `mpq_canonicalize`).
"`q1 / q2` (bf_gmp.c `mpq_div`): `num1*den2` over `den1*num2`, in lowest terms (the sign of `num2` moves to the numerator)."
function mpq_div(q1::Rational{BigInt}, q2::Rational{BigInt})::Rational{BigInt}
    n, d = mpq_canonicalize(
        numerator(q1) * denominator(q2), denominator(q1) * numerator(q2)
    )
    return Base.unsafe_rational(n, d)
end

# PORT: bf_gmp.c bf_is_exp_2
# DIVERGES: upstream reads the limb layout (`len == 1` and one bit set in the single limb: LibBF drops the zero low limbs, so
# that is a number whose only set bit is one); here the same test on the integer, zero and the sign aside.
"Is `n` plus or minus a power of two (bf_gmp.c `bf_is_exp_2`, static)?"
function bf_is_exp_2(n::BigInt)::Bool
    return !iszero(n) && count_ones(abs(n)) == 1
end

# PORT: bf_gmp.c random_double
"A double in `[0, 1]` from two 32-bit draws (bf_gmp.c `random_double`, static): the first draw is the HIGH half of a 64-bit integer, the quotient by `(double)0xffffffffffffffff` (which is 2^64) rounds to nearest."
function random_double(
    rand_u32::F, state::S
)::Float64 where {F, S}
    l = UInt64(rand_u32(state))                             # mt_rand_u32(state)
    h = UInt64(rand_u32(state))
    i = (l << 32) | h
    return Float64(i) / Float64(typemax(UInt64))
end

# PORT: bf_gmp.c mpf_urandomb
# DIVERGES: the `mpf_t` result is a `Float64` (`bf_set_float64`); `bits` is ignored, as upstream's own TBD says.
"A random double in `[0, 1]` (bf_gmp.c `mpf_urandomb`): `random_double`, whatever `bits` asks for."
function mpf_urandomb(
    rand_u32::F, state::S, bits::UInt
)::Float64 where {F, S}
    return random_double(rand_u32, state)
end

# PORT: bf_gmp.c bf_import_dimension
# DIVERGES: the two fields it fills in a `bf_t` are returned, `(expn, len)`: `expn` the bit length of the big-endian bytes
# `data` (`BF_EXP_ZERO`, `typemin(Int)`, for none or all zero, with `len` 0), `len` the 64-bit limbs between the most
# and the least significant set bit (LibBF stores no zero low limbs).
"The exponent and the limb count of the number the big-endian `data` bytes spell (bf_gmp.c `bf_import_dimension`)."
function bf_import_dimension(data::AbstractVector{UInt8})::Tuple{Int, Int}
    lo = firstindex(data)
    hi = lastindex(data)
    while lo <= hi && data[lo] == 0                         # drop leading zeros
        lo += 1
    end
    len = hi - lo + 1
    len == 0 && return (typemin(Int), 0)
    expn = len * 8 - leading_zeros(data[lo])                # __builtin_clz(i) - (sizeof(i)*8 - 8)
    bits = expn
    d = hi
    while true
        if data[d] != 0
            bits -= trailing_zeros(data[d])                 # __builtin_ffs(*d) - 1
            break
        end
        bits -= 8
        d -= 1
    end
    return (expn, (bits + 63) ÷ 64)
end

# PORT: bf_gmp.c mpz_import
# DIVERGES: the result is returned (upstream fills `ROP`); `COUNT` is `length(data)`. As upstream, only `SIZE == 1` is
# implemented (`bf_not_implemented`: an error here), and `assert(NAILS==0 && ORDER==1)` is an `ArgumentError`; `ENDIAN` is not
# read for one-byte words. The bytes are big-endian and the result never negative.
"The non-negative integer the big-endian bytes `data` spell (bf_gmp.c `mpz_import`)."
function mpz_import(
    data::AbstractVector{UInt8}, order::Int, size::UInt, endian::Int, nails::UInt
)::BigInt
    size == 1 || error("bf_not_implemented: mpz_import for SIZE != 1")
    (nails == 0 && order == 1) ||
        throw(ArgumentError("mpz_import: NAILS == 0 && ORDER == 1"))
    r = BigInt(0)
    for b in data
        r = (r << 8) | b
    end
    return r
end

# PORT: bf_gmp.c mpz_export
# DIVERGES: the bytes are returned (upstream writes them to `ROP` and stores their number in `*COUNTP`: `length` of the
# result). Zero exports no bytes; the magnitude is exported, never the sign; `ORDER`, `ENDIAN` and `NAILS` are not read (one
# byte per word, most significant first). `SIZE != 1` is `bf_not_implemented`: an error here.
"The big-endian bytes of the magnitude of `n`, `(bit length + 7) ÷ 8` of them (bf_gmp.c `mpz_export`)."
function mpz_export(
    n::BigInt, order::Int, size::UInt, endian::Int, nails::UInt
)::Vector{UInt8}
    size == 1 || error("bf_not_implemented: mpz_export for SIZE != 1")
    iszero(n) && return UInt8[]
    a = abs(n)
    bytes = (_bf_expn(a) + 7) ÷ 8
    out = Vector{UInt8}(undef, bytes)
    for i in bytes:-1:1
        out[i] = UInt8(a & 0xff)
        a >>= 8
    end
    return out
end

# PORT: bf_gmp.c mpz_urandom_2exp
# DIVERGES: the random bytes are returned as the integer (`mpz_import` of the buffer). `ASSUME(szbits > 0)` is an `ArgumentError`.
# Ported as is: each 32-bit draw supplies THREE bytes (its shifts 24, 16 and 8; the low byte is never read), and the high
# byte keeps `bits_in_high_byte - 1` bits when `szbits` is not a multiple of 8.
"A random integer of `szbits` bits from the draws `rand_u32(state)` (bf_gmp.c `mpz_urandom_2exp`, static)."
function mpz_urandom_2exp(
    rand_u32::F, state::S, szbits::UInt
)::BigInt where {F, S}
    szbits > 0 || throw(ArgumentError("mpz_urandom_2exp: szbits > 0"))
    szbytes = Int((szbits + 7) ÷ 8)
    data = Vector{UInt8}(undef, szbytes)
    byte = 0
    rnd = UInt32(0)
    for i in 1:szbytes
        if byte == 0
            rnd = rand_u32(state)                           # mt_rand_u32(state)
            byte = 3
        end
        data[i] = UInt8((rnd >> (byte * 8)) & 0xff)
        byte -= 1
    end
    bits_in_high_byte = Int(szbits % 8)
    if bits_in_high_byte != 0
        mask = (1 << (bits_in_high_byte - 1)) - 1
        data[1] &= UInt8(mask)
    end
    return mpz_import(data, 1, UInt(1), 1, UInt(0))
end
