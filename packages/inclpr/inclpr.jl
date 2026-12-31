# UPSTREAM: swipl-devel packages/inclpr/inclpr.c @ 7080a5569784
# CLASS: code
# COPYRIGHT: Copyright (c)  2011, K.U. Leuven
#
# S13INCL: the interval arithmetic of library(inclpr) (Leslie De Koninck), registered by `install_inclpr` when
# `use_foreign_library(foreign(inclpr))` runs. All of inclpr.c, in its order (its `print_interval` is commented out
# upstream; its header holds declarations only).
# DIVERGES (the file): (1) the predicates are varargs entries of the foreign table; the `struct i*` out arguments are return values.
# DIVERGES (the file): (2) rounding, against inclpr 3c7a2c70 at the pin 18168e62. The installed 10.1.20 library does not keep
# both rounding directions and leaves the rounding mode set. Ours sets the mode per bound, as the C source says, and
# restores the mode it found when the call ends; the kernel holds a mode only inside one call (src/pl-gmp.jl).
# DIVERGES (the file): (3) each bound is computed in the rounding mode of its statement in the C (`ia_fp`); where the installed
# swipl's bounds differ in the last digit, a test pins our exact answer beside swipl's.

# PORT: inclpr.c i as ia_interval
"An interval: the lower and the upper bound (inclpr.c `struct i`)."
struct ia_interval
    l::Float64
    r::Float64
end

# ORIGINAL: an identity on doubles that the compiler cannot see through: `nextafter(x, x)` of libm is `x`, exactly and
# in every rounding mode. The compiler does not model the mode, so without it a `+ - * /` could be shared between two
# modes or moved across `fesetround`.
"`x`, through a call of libm: pins an operation between the calls of `fesetround` around it."
ia_fp(x::Float64)::Float64 = ccall((:nextafter, LIBM), Float64, (Float64, Float64), x, x)

# ORIGINAL: the C's `+ - * /` on doubles in the rounding mode in effect.
"`x + y` in the rounding mode in effect."
ia_add(x::Float64, y::Float64)::Float64 = ia_fp(ia_fp(x) + ia_fp(y))
"`x - y` in the rounding mode in effect."
ia_sub(x::Float64, y::Float64)::Float64 = ia_fp(ia_fp(x) - ia_fp(y))
"`x * y` in the rounding mode in effect."
ia_mul(x::Float64, y::Float64)::Float64 = ia_fp(ia_fp(x) * ia_fp(y))
"`x / y` in the rounding mode in effect."
ia_div(x::Float64, y::Float64)::Float64 = ia_fp(ia_fp(x) / ia_fp(y))

# ORIGINAL: `fmin`, `fmax` of <math.h>: Julia's `min`/`max` propagate a NaN, these ignore it.
"C's `fmin`."
ia_fmin(x::Float64, y::Float64)::Float64 =
    ccall((:fmin, LIBM), Float64, (Float64, Float64), x, y)
"C's `fmax`."
ia_fmax(x::Float64, y::Float64)::Float64 =
    ccall((:fmax, LIBM), Float64, (Float64, Float64), x, y)

# ORIGINAL: the C cast `(int)x` of a double that the callers found integral; out of range x86 gives `INT_MIN`, and
# Julia's `trunc` would throw.
"C's `(int)x`."
function c_int(x::Float64)::Int
    return -2.147483648e9 <= x < 2.147483648e9 ? trunc(Int, x) : Int(typemin(Int32))
end

# PORT: inclpr.c pl_ia_sum as pl_ia_sum3_va
# DIVERGES: (2).
"`ia_sum(+I1, +I2, ?I3)`: the sum of two intervals `i(L, U)` (inclpr.c)."
function pl_ia_sum3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    i2 = p_to_c(ld, PL__t0 + 1)
    i2 === nothing && return FFALSE
    mode = fegetround()
    try
        i3 = ia_sum(i1, i2)
        return c_to_p(ld, i3, PL__t0 + 2) ? FTRUE : FFALSE
    finally
        fesetround(mode)
    end
end

# PORT: inclpr.c pl_ia_sum_2 as pl_ia_sum_26_va
# DIVERGES: (2).
"`ia_sum_2(+L1, +U1, +L2, +U2, ?L3, ?U3)`: `ia_sum/3` on bounds (inclpr.c)."
function pl_ia_sum_26_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    l1 = PL_get_float(ld, PL__t0)
    l1 === nothing && return FFALSE
    r1 = PL_get_float(ld, PL__t0 + 1)
    r1 === nothing && return FFALSE
    l2 = PL_get_float(ld, PL__t0 + 2)
    l2 === nothing && return FFALSE
    r2 = PL_get_float(ld, PL__t0 + 3)
    r2 === nothing && return FFALSE
    mode = fegetround()
    try
        i3 = ia_sum(ia_interval(l1, r1), ia_interval(l2, r2))
        return if PL_unify_float(ld, PL__t0 + 4, i3.l) &&
            PL_unify_float(ld, PL__t0 + 5, i3.r)
            FTRUE
        else
            FFALSE
        end
    finally
        fesetround(mode)
    end
end

# PORT: inclpr.c pl_ia_difference as pl_ia_difference3_va
# DIVERGES: (2).
"`ia_difference(+I1, +I2, ?I3)`: the difference of two intervals `i(L, U)` (inclpr.c)."
function pl_ia_difference3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    i2 = p_to_c(ld, PL__t0 + 1)
    i2 === nothing && return FFALSE
    mode = fegetround()
    try
        i3 = ia_difference(i1, i2)
        return c_to_p(ld, i3, PL__t0 + 2) ? FTRUE : FFALSE
    finally
        fesetround(mode)
    end
end

# PORT: inclpr.c pl_ia_difference_2 as pl_ia_difference_26_va
# DIVERGES: (2).
"`ia_difference_2(+L1, +U1, +L2, +U2, ?L3, ?U3)`: `ia_difference/3` on bounds (inclpr.c)."
function pl_ia_difference_26_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    l1 = PL_get_float(ld, PL__t0)
    l1 === nothing && return FFALSE
    r1 = PL_get_float(ld, PL__t0 + 1)
    r1 === nothing && return FFALSE
    l2 = PL_get_float(ld, PL__t0 + 2)
    l2 === nothing && return FFALSE
    r2 = PL_get_float(ld, PL__t0 + 3)
    r2 === nothing && return FFALSE
    mode = fegetround()
    try
        i3 = ia_difference(ia_interval(l1, r1), ia_interval(l2, r2))
        return if PL_unify_float(ld, PL__t0 + 4, i3.l) &&
            PL_unify_float(ld, PL__t0 + 5, i3.r)
            FTRUE
        else
            FFALSE
        end
    finally
        fesetround(mode)
    end
end

# PORT: inclpr.c pl_ia_product as pl_ia_product3_va
# DIVERGES: (2).
"`ia_product(+I1, +I2, ?I3)`: the product of two intervals `i(L, U)` (inclpr.c)."
function pl_ia_product3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    i2 = p_to_c(ld, PL__t0 + 1)
    i2 === nothing && return FFALSE
    mode = fegetround()
    try
        i3 = ia_product(i1, i2)
        return c_to_p(ld, i3, PL__t0 + 2) ? FTRUE : FFALSE
    finally
        fesetround(mode)
    end
end

# PORT: inclpr.c pl_ia_product_2 as pl_ia_product_26_va
# DIVERGES: (2).
"`ia_product_2(+L1, +U1, +L2, +U2, ?L3, ?U3)`: `ia_product/3` on bounds (inclpr.c)."
function pl_ia_product_26_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    l1 = PL_get_float(ld, PL__t0)
    l1 === nothing && return FFALSE
    r1 = PL_get_float(ld, PL__t0 + 1)
    r1 === nothing && return FFALSE
    l2 = PL_get_float(ld, PL__t0 + 2)
    l2 === nothing && return FFALSE
    r2 = PL_get_float(ld, PL__t0 + 3)
    r2 === nothing && return FFALSE
    mode = fegetround()
    try
        i3 = ia_product(ia_interval(l1, r1), ia_interval(l2, r2))
        return if PL_unify_float(ld, PL__t0 + 4, i3.l) &&
            PL_unify_float(ld, PL__t0 + 5, i3.r)
            FTRUE
        else
            FFALSE
        end
    finally
        fesetround(mode)
    end
end

# PORT: inclpr.c pl_ia_quotient as pl_ia_quotient3_va
# DIVERGES: (2).
"`ia_quotient(+I1, +I2, ?I3)`: the quotient of two intervals `i(L, U)` (inclpr.c)."
function pl_ia_quotient3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    i2 = p_to_c(ld, PL__t0 + 1)
    i2 === nothing && return FFALSE
    mode = fegetround()
    try
        i3 = ia_quotient(i1, i2)
        return c_to_p(ld, i3, PL__t0 + 2) ? FTRUE : FFALSE
    finally
        fesetround(mode)
    end
end

# PORT: inclpr.c pl_ia_quotient_2 as pl_ia_quotient_26_va
# DIVERGES: (2).
"`ia_quotient_2(+L1, +U1, +L2, +U2, ?L3, ?U3)`: `ia_quotient/3` on bounds (inclpr.c)."
function pl_ia_quotient_26_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    l1 = PL_get_float(ld, PL__t0)
    l1 === nothing && return FFALSE
    r1 = PL_get_float(ld, PL__t0 + 1)
    r1 === nothing && return FFALSE
    l2 = PL_get_float(ld, PL__t0 + 2)
    l2 === nothing && return FFALSE
    r2 = PL_get_float(ld, PL__t0 + 3)
    r2 === nothing && return FFALSE
    mode = fegetround()
    try
        i3 = ia_quotient(ia_interval(l1, r1), ia_interval(l2, r2))
        return if PL_unify_float(ld, PL__t0 + 4, i3.l) &&
            PL_unify_float(ld, PL__t0 + 5, i3.r)
            FTRUE
        else
            FFALSE
        end
    finally
        fesetround(mode)
    end
end

# PORT: inclpr.c pl_ia_additive_inverse as pl_ia_additive_inverse2_va
# DIVERGES: (1).
"`ia_additive_inverse(+I1, ?I2)`: the negated interval (inclpr.c)."
function pl_ia_additive_inverse2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    i2 = ia_additive_inverse(i1)
    return c_to_p(ld, i2, PL__t0 + 1) ? FTRUE : FFALSE
end

# PORT: inclpr.c pl_ia_additive_inverse_2 as pl_ia_additive_inverse_24_va
# DIVERGES: (1).
"`ia_additive_inverse_2(+L1, +U1, ?L2, ?U2)`: `ia_additive_inverse/2` on bounds (inclpr.c)."
function pl_ia_additive_inverse_24_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    l1 = PL_get_float(ld, PL__t0)
    l1 === nothing && return FFALSE
    r1 = PL_get_float(ld, PL__t0 + 1)
    r1 === nothing && return FFALSE
    i2 = ia_additive_inverse(ia_interval(l1, r1))
    return if PL_unify_float(ld, PL__t0 + 2, i2.l) && PL_unify_float(ld, PL__t0 + 3, i2.r)
        FTRUE
    else
        FFALSE
    end
end

# PORT: inclpr.c pl_ia_power as pl_ia_power3_va
# DIVERGES: (2).
"`ia_power(+I1, +N, ?I3)`: `I1` to the power of the canonical non-negative integer interval `N` (inclpr.c)."
function pl_ia_power3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    i2 = p_to_c(ld, PL__t0 + 1)
    i2 === nothing && return FFALSE
    pos_int_canonical_interval(i2) || return FFALSE
    n = c_int(i2.l)
    mode = fegetround()
    try
        i3 = ia_power(i1, n)
        return c_to_p(ld, i3, PL__t0 + 2) ? FTRUE : FFALSE
    finally
        fesetround(mode)
    end
end

# PORT: inclpr.c pl_ia_power_2 as pl_ia_power_25_va
# DIVERGES: (2).
"`ia_power_2(+L1, +U1, +N, ?L3, ?U3)`: `ia_power/3` on bounds, the exponent a number (inclpr.c)."
function pl_ia_power_25_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    l1 = PL_get_float(ld, PL__t0)
    l1 === nothing && return FFALSE
    r1 = PL_get_float(ld, PL__t0 + 1)
    r1 === nothing && return FFALSE
    exponent = PL_get_float(ld, PL__t0 + 2)
    exponent === nothing && return FFALSE
    (exponent >= 0 && trunc(exponent) == exponent) || return FFALSE
    mode = fegetround()
    try
        i3 = ia_power(ia_interval(l1, r1), c_int(exponent))
        return if PL_unify_float(ld, PL__t0 + 3, i3.l) &&
            PL_unify_float(ld, PL__t0 + 4, i3.r)
            FTRUE
        else
            FFALSE
        end
    finally
        fesetround(mode)
    end
end

# PORT: inclpr.c pl_ia_root as pl_ia_root3_va
# DIVERGES: (2).
"`ia_root(+I1, +N, ?I3)`: the hull of the `N`th roots of `I1` (inclpr.c)."
function pl_ia_root3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    i2 = p_to_c(ld, PL__t0 + 1)
    i2 === nothing && return FFALSE
    pos_int_canonical_interval(i2) || return FFALSE
    n = c_int(i2.l)
    mode = fegetround()
    try
        r, i3, i4 = ia_root(i1, n)
        r == 0 && return FFALSE
        i5 = r == 1 ? i3 : ia_union(i3, i4)
        return c_to_p(ld, i5, PL__t0 + 2) ? FTRUE : FFALSE
    finally
        fesetround(mode)
    end
end

# PORT: inclpr.c pl_ia_root_2 as pl_ia_root_25_va
# DIVERGES: (2).
"`ia_root_2(+L1, +U1, +N, ?L3, ?U3)`: `ia_root/3` on bounds, the degree a number (inclpr.c)."
function pl_ia_root_25_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    l1 = PL_get_float(ld, PL__t0)
    l1 === nothing && return FFALSE
    r1 = PL_get_float(ld, PL__t0 + 1)
    r1 === nothing && return FFALSE
    exponent = PL_get_float(ld, PL__t0 + 2)
    exponent === nothing && return FFALSE
    (exponent >= 0 && trunc(exponent) == exponent) || return FFALSE
    mode = fegetround()
    try
        r, i3, i4 = ia_root(ia_interval(l1, r1), c_int(exponent))
        r == 0 && return FFALSE
        i5 = r == 1 ? i3 : ia_union(i3, i4)
        return if PL_unify_float(ld, PL__t0 + 3, i5.l) &&
            PL_unify_float(ld, PL__t0 + 4, i5.r)
            FTRUE
        else
            FFALSE
        end
    finally
        fesetround(mode)
    end
end

# PORT: inclpr.c pl_ia_slope_power_2 as pl_ia_slope_power_27_va
# DIVERGES: (2).
"`ia_slope_power_2(+UxL, +UxU, +UcL, +UcU, +K, ?SL, ?SU)`: the slope of `x^K` (inclpr.c)."
function pl_ia_slope_power_27_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    uxl = PL_get_float(ld, PL__t0)
    uxl === nothing && return FFALSE
    uxr = PL_get_float(ld, PL__t0 + 1)
    uxr === nothing && return FFALSE
    ucl = PL_get_float(ld, PL__t0 + 2)
    ucl === nothing && return FFALSE
    ucr = PL_get_float(ld, PL__t0 + 3)
    ucr === nothing && return FFALSE
    fk = PL_get_float(ld, PL__t0 + 4)
    fk === nothing && return FFALSE
    (fk >= 1 && trunc(fk) == fk) || return FFALSE
    ux = ia_interval(uxl, uxr)
    uc = ia_interval(ucl, ucr)
    k = c_int(fk)
    mode = fegetround()
    try
        if ux.l == uc.l || ux.r == uc.r
            temp = ia_power(ux, k - 1)
            fesetround(FE_DOWNWARD)
            sl = ia_mul(Float64(k), temp.l)
            fesetround(FE_UPWARD)
            sr = ia_mul(Float64(k), temp.r)
        elseif k % 2 == 0
            if k == 2
                s = ia_sum(ux, uc)
                sl, sr = s.l, s.r
            else
                fesetround(FE_DOWNWARD)
                uckl = _c_pow(uc.l, Float64(k))
                uckr = _c_pow(uc.r, Float64(k))
                url = ia_sub(ux.r, uc.r)
                fesetround(FE_UPWARD)
                uxkl = _c_pow(ux.l, Float64(k))
                uxkr = _c_pow(ux.r, Float64(k))
                ukl = ia_sub(uxkl, uckl)
                ukr = ia_sub(uxkr, uckr)
                ulr = ia_sub(ux.l, uc.l)
                if uxkl < 0
                    sr = ia_div(ukr, ia_sub(ux.r, uc.r))
                    fesetround(FE_DOWNWARD)
                    sl = ia_div(ukl, ia_sub(ux.l, uc.l))
                else
                    sr = ia_div(ukr, url)
                    fesetround(FE_DOWNWARD)
                    sl = ia_div(ukl, ulr)
                end
            end
        else
            c = ia_class(ux)
            if c == 'p'
                fesetround(FE_DOWNWARD)
                uckl = _c_pow(uc.l, Float64(k))
                uckr = _c_pow(uc.r, Float64(k))
                url = ia_sub(ux.r, uc.r)
                fesetround(FE_UPWARD)
                uxkl = _c_pow(ux.l, Float64(k))
                uxkr = _c_pow(ux.r, Float64(k))
                ukl = ia_sub(uxkl, uckl)
                ukr = ia_sub(uxkr, uckr)
                ulr = ia_sub(ux.l, uc.l)
                sr = ia_div(ukr, url)
                fesetround(FE_DOWNWARD)
                sl = ia_div(ukl, ulr)
            elseif c == 'z'
                temp = ia_power(ux, k - 1)
                fesetround(FE_DOWNWARD)
                sl = ia_mul(Float64(k), temp.l)
                fesetround(FE_UPWARD)
                sr = ia_mul(Float64(k), temp.r)
            else                                                    # case 'n'
                fesetround(FE_UPWARD)
                uckl = _c_pow(uc.l, Float64(k))
                uckr = _c_pow(uc.r, Float64(k))
                ulr = ia_sub(ux.r, uc.r)
                fesetround(FE_DOWNWARD)
                uxkl = _c_pow(ux.l, Float64(k))
                uxkr = _c_pow(ux.r, Float64(k))
                ukl = ia_sub(uxkr, uckr)
                ukr = ia_sub(uxkl, uckl)
                sl = ia_div(ukl, ulr)
                fesetround(FE_UPWARD)
                sr = ia_div(ukr, ia_sub(ux.l, uc.l))
            end
        end
        return if PL_unify_float(ld, PL__t0 + 5, sl) && PL_unify_float(ld, PL__t0 + 6, sr)
            FTRUE
        else
            FFALSE
        end
    finally
        fesetround(mode)
    end
end

# PORT: inclpr.c pl_ia_intersection as pl_ia_intersection3_va
# DIVERGES: (1).
"`ia_intersection(+I1, +I2, ?I3)`: the intersection of two intervals (inclpr.c)."
function pl_ia_intersection3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    i2 = p_to_c(ld, PL__t0 + 1)
    i2 === nothing && return FFALSE
    # the operand order of the reference build, as in `ia_union/3`: it decides between -0.0 and 0.0, and so whether
    # the result is an interval (`valid_interval`)
    i3 = ia_intersection(i2, i1)
    valid_interval(i3) || return FFALSE
    return c_to_p(ld, i3, PL__t0 + 2) ? FTRUE : FFALSE
end

# PORT: inclpr.c pl_ia_intersection_2 as pl_ia_intersection_26_va
# DIVERGES: (1).
"`ia_intersection_2(+L1, +U1, +L2, +U2, ?L3, ?U3)`: `ia_intersection/3` on bounds (inclpr.c)."
function pl_ia_intersection_26_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    l1 = PL_get_float(ld, PL__t0)
    l1 === nothing && return FFALSE
    r1 = PL_get_float(ld, PL__t0 + 1)
    r1 === nothing && return FFALSE
    l2 = PL_get_float(ld, PL__t0 + 2)
    l2 === nothing && return FFALSE
    r2 = PL_get_float(ld, PL__t0 + 3)
    r2 === nothing && return FFALSE
    i3 = ia_intersection(ia_interval(l1, r1), ia_interval(l2, r2))
    valid_interval(i3) || return FFALSE
    return if PL_unify_float(ld, PL__t0 + 4, i3.l) && PL_unify_float(ld, PL__t0 + 5, i3.r)
        FTRUE
    else
        FFALSE
    end
end

# PORT: inclpr.c pl_ia_union as pl_ia_union3_va
# DIVERGES: (1).
"`ia_union(+I1, +I2, ?I3)`: the hull of the union of two intervals (inclpr.c)."
function pl_ia_union3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    i2 = p_to_c(ld, PL__t0 + 1)
    i2 === nothing && return FFALSE
    # The sign of a tied 0.0 and -0.0 is left open by C17 (F.10.9.2): the reference build hands `fmin` and `fmax` the
    # operands of this predicate the other way round, so the intervals go in that order (no other value depends on it).
    i3 = ia_union(i2, i1)
    return c_to_p(ld, i3, PL__t0 + 2) ? FTRUE : FFALSE
end

# PORT: inclpr.c pl_ia_union_2 as pl_ia_union_26_va
# DIVERGES: (1).
"`ia_union_2(+L1, +U1, +L2, +U2, ?L3, ?U3)`: `ia_union/3` on bounds (inclpr.c)."
function pl_ia_union_26_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    l1 = PL_get_float(ld, PL__t0)
    l1 === nothing && return FFALSE
    r1 = PL_get_float(ld, PL__t0 + 1)
    r1 === nothing && return FFALSE
    l2 = PL_get_float(ld, PL__t0 + 2)
    l2 === nothing && return FFALSE
    r2 = PL_get_float(ld, PL__t0 + 3)
    r2 === nothing && return FFALSE
    # as in `ia_union/3`, but here the reference build turns only `fmax`'s operands round
    i3 = ia_union(ia_interval(l1, r2), ia_interval(l2, r1))
    return if PL_unify_float(ld, PL__t0 + 4, i3.l) && PL_unify_float(ld, PL__t0 + 5, i3.r)
        FTRUE
    else
        FFALSE
    end
end

# PORT: inclpr.c pl_ia_split as pl_ia_split4_va
# DIVERGES: (2).
"`ia_split(+I, +Factor, ?I1, ?I2)`: split a finite interval at `Factor` of its width (inclpr.c)."
function pl_ia_split4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    factor = PL_get_float(ld, PL__t0 + 1)
    factor === nothing && return FFALSE
    (finite_interval(i1) && factor > 0 && factor < 1) || return FFALSE
    mode = fegetround()
    try
        i3, i4 = ia_split(i1, factor)
        return c_to_p(ld, i3, PL__t0 + 2) && c_to_p(ld, i4, PL__t0 + 3) ? FTRUE : FFALSE
    finally
        fesetround(mode)
    end
end

# PORT: inclpr.c pl_ia_split_excluding_zero as pl_ia_split_excluding_zero3_va
# DIVERGES: (1).
"`ia_split_excluding_zero(+I, ?I1, ?I2)`: the parts of an interval that contains zero (inclpr.c)."
function pl_ia_split_excluding_zero3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    ia_contains_value(i1, 0.0) || return FFALSE
    i2, i3 = ia_split_excluding_zero(i1)
    return c_to_p(ld, i2, PL__t0 + 1) && c_to_p(ld, i3, PL__t0 + 2) ? FTRUE : FFALSE
end

# PORT: inclpr.c pl_ia_exclude_zero_bound as pl_ia_exclude_zero_bound2_va
# DIVERGES: (1).
"`ia_exclude_zero_bound(+I1, ?I2)`: give a zero bound of `I1` the sign of the interval (inclpr.c)."
function pl_ia_exclude_zero_bound2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    if i1.l == 0 && i1.r > 0
        return c_to_p(ld, ia_interval(0.0, i1.r), PL__t0 + 1) ? FTRUE : FFALSE
    elseif i1.l < 0 && i1.r == 0
        return c_to_p(ld, ia_interval(i1.l, -0.0), PL__t0 + 1) ? FTRUE : FFALSE
    end
    return FFALSE
end

# PORT: inclpr.c pl_ia_center as pl_ia_center2_va
# DIVERGES: (2).
"`ia_center(+I, ?C)`: the interval around the centre of a finite interval (inclpr.c)."
function pl_ia_center2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    finite_interval(i1) || return FFALSE
    mode = fegetround()
    try
        i2 = ia_center(i1)
        return c_to_p(ld, i2, PL__t0 + 1) ? FTRUE : FFALSE
    finally
        fesetround(mode)
    end
end

# PORT: inclpr.c pl_ia_negative_part as pl_ia_negative_part2_va
# DIVERGES: (1).
"`ia_negative_part(+I1, ?I2)`: the non-positive part of `I1` (inclpr.c)."
function pl_ia_negative_part2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    c1 = ia_class(i1)
    c1 == 'n' && return c_to_p(ld, i1, PL__t0 + 1) ? FTRUE : FFALSE
    c1 == 'z' && return c_to_p(ld, ia_interval(i1.l, 0.0), PL__t0 + 1) ? FTRUE : FFALSE
    return FFALSE                                           # 'p'
end

# PORT: inclpr.c pl_ia_positive_part as pl_ia_positive_part2_va
# DIVERGES: (1).
"`ia_positive_part(+I1, ?I2)`: the non-negative part of `I1` (inclpr.c)."
function pl_ia_positive_part2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    c1 = ia_class(i1)
    c1 == 'z' && return c_to_p(ld, ia_interval(-0.0, i1.r), PL__t0 + 1) ? FTRUE : FFALSE
    c1 == 'p' && return c_to_p(ld, i1, PL__t0 + 1) ? FTRUE : FFALSE
    return FFALSE                                           # 'n'
end

# PORT: inclpr.c pl_ia_class as pl_ia_class2_va
# DIVERGES: (1).
"`ia_class(+I, ?C)`: `n` (negative), `p` (positive) or `z` (contains zero) (inclpr.c)."
function pl_ia_class2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    c = ia_class(i1)
    a = mk_sym(
        T,
        if c == 'n'
            :n
        elseif c == 'p'
            :p
        else
            :z
        end
    )     # PL_new_atom
    return PL_unify_atom(ld, PL__t0 + 1, a) ? FTRUE : FFALSE
end

# PORT: inclpr.c pl_ia_contains as pl_ia_contains2_va
# DIVERGES: (1).
"`ia_contains(+I, +Number)`: `Number` lies in `I` (inclpr.c)."
function pl_ia_contains2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    i1 = p_to_c(ld, PL__t0)
    i1 === nothing && return FFALSE
    d = PL_get_float(ld, PL__t0 + 1)
    d === nothing && return FFALSE
    return ia_contains_value(i1, d) ? FTRUE : FFALSE
end

# PORT: inclpr.c c_to_p
"Unify `t` with `i(L, U)` (inclpr.c)."
function c_to_p(ld::PL_local_data{T}, x::ia_interval, t::term_t)::Bool where {T}
    t1 = PL_new_term_ref(ld)
    t2 = PL_new_term_ref(ld)
    t3 = PL_new_term_ref(ld)
    (PL_put_float(ld, t1, x.l) && PL_put_float(ld, t2, x.r)) || return false
    interval = PL_new_functor(ld, mk_sym(T, :i), 2)
    return PL_cons_functor(ld, t3, interval, t1, t2) && PL_unify(ld, t, t3)
end

# PORT: inclpr.c two_c_to_p
"Unify `t` with `u(I1, I2)` (inclpr.c)."
function two_c_to_p(
    ld::PL_local_data{T}, x1::ia_interval, x2::ia_interval, t::term_t
)::Bool where {T}
    t1 = PL_new_term_ref(ld)
    t2 = PL_new_term_ref(ld)
    t3 = PL_new_term_ref(ld)
    (c_to_p(ld, x1, t1) && c_to_p(ld, x2, t2)) || return false
    intunion = PL_new_functor(ld, mk_sym(T, :u), 2)
    return PL_cons_functor(ld, t3, intunion, t1, t2) && PL_unify(ld, t, t3)
end

# PORT: inclpr.c p_to_c
# DIVERGES: returns the struct instead of writing through `struct i*`.
"The bounds of the interval term `t`: its first two arguments, or `nothing` (inclpr.c)."
function p_to_c(ld::PL_local_data, t::term_t)::Union{Nothing, ia_interval}
    t1 = PL_new_term_ref(ld)
    t2 = PL_new_term_ref(ld)
    (PL_get_arg(ld, 1, t, t1) && PL_get_arg(ld, 2, t, t2)) || return nothing
    l = PL_get_float(ld, t1)
    l === nothing && return nothing
    r = PL_get_float(ld, t2)
    r === nothing && return nothing
    return ia_interval(l, r)
end

# PORT: inclpr.c pos_int_canonical_interval
"A canonical interval of one non-negative integer (inclpr.c)."
function pos_int_canonical_interval(i1::ia_interval)::Bool
    return i1.l == i1.r && i1.l >= 0 && trunc(i1.l) == i1.l
end

# PORT: inclpr.c ia_sum
"Interval sum, rounded outwards (inclpr.c)."
function ia_sum(i1::ia_interval, i2::ia_interval)::ia_interval
    fesetround(FE_DOWNWARD)
    l = ia_add(i1.l, i2.l)
    fesetround(FE_UPWARD)
    r = ia_add(i1.r, i2.r)
    return ia_interval(l, r)
end

# PORT: inclpr.c ia_difference
"Interval difference, rounded outwards (inclpr.c)."
function ia_difference(i1::ia_interval, i2::ia_interval)::ia_interval
    fesetround(FE_DOWNWARD)
    l = ia_sub(i1.l, i2.r)
    fesetround(FE_UPWARD)
    r = ia_sub(i1.r, i2.l)
    return ia_interval(l, r)
end

# PORT: inclpr.c ia_product
"Interval product, by the classes of the operands (inclpr.c)."
function ia_product(i1::ia_interval, i2::ia_interval)::ia_interval
    c1 = ia_class(i1)
    c2 = ia_class(i2)
    if c1 == 'n'
        if c2 == 'n'
            fesetround(FE_DOWNWARD)
            l = ia_mul(i1.r, i2.r)
            fesetround(FE_UPWARD)
            r = ia_mul(i1.l, i2.l)
        elseif c2 == 'z'
            fesetround(FE_DOWNWARD)
            l = ia_mul(i1.l, i2.r)
            fesetround(FE_UPWARD)
            r = ia_mul(i1.l, i2.l)
        else
            fesetround(FE_DOWNWARD)
            l = ia_mul(i1.l, i2.r)
            fesetround(FE_UPWARD)
            r = ia_mul(i1.r, i2.l)
        end
    elseif c1 == 'z'
        if c2 == 'n'
            fesetround(FE_DOWNWARD)
            l = ia_mul(i1.r, i2.l)
            fesetround(FE_UPWARD)
            r = ia_mul(i1.l, i2.l)
        elseif c2 == 'z'
            fesetround(FE_DOWNWARD)
            l = ia_fmin(ia_mul(i1.l, i2.r), ia_mul(i1.r, i2.l))
            fesetround(FE_UPWARD)
            r = ia_fmax(ia_mul(i1.r, i2.r), ia_mul(i1.l, i2.l))
        else
            fesetround(FE_DOWNWARD)
            l = ia_mul(i1.l, i2.r)
            fesetround(FE_UPWARD)
            r = ia_mul(i1.r, i2.r)
        end
    else                                                    # default
        if c2 == 'n'
            fesetround(FE_DOWNWARD)
            l = ia_mul(i1.r, i2.l)
            fesetround(FE_UPWARD)
            r = ia_mul(i1.l, i2.r)
        elseif c2 == 'z'
            fesetround(FE_DOWNWARD)
            l = ia_mul(i1.r, i2.l)
            fesetround(FE_UPWARD)
            r = ia_mul(i1.r, i2.r)
        else
            fesetround(FE_DOWNWARD)
            l = ia_mul(i1.l, i2.l)
            fesetround(FE_UPWARD)
            r = ia_mul(i1.r, i2.r)
        end
    end
    return ia_interval(l, r)
end

# PORT: inclpr.c ia_quotient
"Interval quotient; a divisor that contains zero gives the whole line (inclpr.c)."
function ia_quotient(i1::ia_interval, i2::ia_interval)::ia_interval
    c1 = ia_class(i1)
    c2 = ia_class(i2)
    if c1 == 'n'
        if c2 == 'n'
            fesetround(FE_DOWNWARD)
            l = ia_div(i1.r, i2.l)
            fesetround(FE_UPWARD)
            r = ia_div(i1.l, i2.r)
        elseif c2 == 'z'
            return ia_interval(-Inf, Inf)
        else
            fesetround(FE_DOWNWARD)
            l = ia_div(i1.l, i2.l)
            fesetround(FE_UPWARD)
            r = ia_div(i1.r, i2.r)
        end
    elseif c1 == 'z'
        if c2 == 'n'
            fesetround(FE_DOWNWARD)
            l = ia_div(i1.r, i2.r)
            fesetround(FE_UPWARD)
            r = ia_div(i1.l, i2.r)
        elseif c2 == 'z'
            return ia_interval(-Inf, Inf)
        else
            fesetround(FE_DOWNWARD)
            l = ia_div(i1.l, i2.l)
            fesetround(FE_UPWARD)
            r = ia_div(i1.r, i2.l)
        end
    else                                                    # default
        if c2 == 'n'
            fesetround(FE_DOWNWARD)
            l = ia_div(i1.r, i2.r)
            fesetround(FE_UPWARD)
            r = ia_div(i1.l, i2.l)
        elseif c2 == 'z'
            return ia_interval(-Inf, Inf)
        else
            fesetround(FE_DOWNWARD)
            l = ia_div(i1.l, i2.r)
            fesetround(FE_UPWARD)
            r = ia_div(i1.r, i2.l)
        end
    end
    return ia_interval(l, r)
end

# PORT: inclpr.c ia_power
"`i1^n` for `n >= 0` (inclpr.c)."
function ia_power(i1::ia_interval, n::Int)::ia_interval
    if n == 0                                               # excluding 0^0 as it is not relevant here
        return ia_interval(1.0, 1.0)
    elseif n % 2 == 0
        c = ia_class(i1)
        if c == 'n'
            fesetround(FE_DOWNWARD)
            l = _c_pow(i1.r, Float64(n))
            fesetround(FE_UPWARD)
            r = _c_pow(i1.l, Float64(n))
        elseif c == 'z'
            l = -0.0
            fesetround(FE_UPWARD)
            r = _c_pow(ia_fmax(-i1.l, i1.r), Float64(n))
        else
            fesetround(FE_DOWNWARD)
            l = _c_pow(i1.l, Float64(n))
            fesetround(FE_UPWARD)
            r = _c_pow(i1.r, Float64(n))
        end
    else
        fesetround(FE_DOWNWARD)
        l = _c_pow(i1.l, Float64(n))
        fesetround(FE_UPWARD)
        r = _c_pow(i1.r, Float64(n))
    end
    return ia_interval(l, r)
end

# PORT: inclpr.c ia_root
# DIVERGES: returns the two intervals instead of writing through `struct i*`.
"The `n`th roots of `i1`: how many intervals (0, 1 or 2), and the two (inclpr.c)."
function ia_root(i1::ia_interval, n::Int)::Tuple{Int, ia_interval, ia_interval}
    none = ia_interval(0.0, 0.0)                                      # `*i2`/`*i3` not written
    if n == 0
        ia_contains_value(i1, 1.0) && return (1, ia_interval(-Inf, Inf), none)
        return (0, none, none)
    elseif n % 2 == 0
        c = ia_class(i1)
        c == 'n' && return (0, none, none)
        if c == 'z'
            fesetround(FE_UPWARD)
            exponent = ia_div(1.0, Float64(n))
            root = _c_pow(i1.r, exponent)
            return (1, ia_interval(-root, root), none)
        end
        fesetround(FE_UPWARD)
        exponent = ia_div(1.0, Float64(n))
        root = _c_pow(i1.r, exponent)
        l2 = -root
        r3 = root
        fesetround(FE_DOWNWARD)
        exponent = ia_div(1.0, Float64(n))
        root = _c_pow(i1.l, exponent)
        return (2, ia_interval(l2, -root), ia_interval(root, r3))
    else
        c = ia_class(i1)
        if c == 'n'
            fesetround(FE_UPWARD)
            exponent = ia_div(1.0, Float64(n))
            root = _c_pow(-i1.l, exponent)
            l = -root
            fesetround(FE_DOWNWARD)
            exponent = ia_div(1.0, Float64(n))
            root = _c_pow(-i1.r, exponent)
            return (1, ia_interval(l, -root), none)
        elseif c == 'z'
            fesetround(FE_UPWARD)
            exponent = ia_div(1.0, Float64(n))
            root = _c_pow(-i1.l, exponent)
            l = -root
            root = _c_pow(i1.r, exponent)
            return (1, ia_interval(l, root), none)
        end
        fesetround(FE_DOWNWARD)
        exponent = ia_div(1.0, Float64(n))
        root = _c_pow(i1.l, exponent)
        l = root
        fesetround(FE_UPWARD)
        exponent = ia_div(1.0, Float64(n))
        root = _c_pow(i1.r, exponent)
        return (1, ia_interval(l, root), none)
    end
end

# PORT: inclpr.c ia_intersection
"The intersection; the caller checks that it is an interval (inclpr.c)."
function ia_intersection(i1::ia_interval, i2::ia_interval)::ia_interval
    return ia_interval(ia_fmax(i1.l, i2.l), ia_fmin(i1.r, i2.r))
end

# PORT: inclpr.c ia_union
"The hull of the union (inclpr.c)."
function ia_union(i1::ia_interval, i2::ia_interval)::ia_interval
    return ia_interval(ia_fmin(i1.l, i2.l), ia_fmax(i1.r, i2.r))
end

# PORT: inclpr.c ia_additive_inverse
"The negated interval (inclpr.c)."
function ia_additive_inverse(i1::ia_interval)::ia_interval
    return ia_interval(-i1.r, -i1.l)
end

# PORT: inclpr.c ia_quadratic_inverse
# DIVERGES: returns the two intervals instead of writing through `struct i*`.
"The roots of `a*x^2 + b*x + c`: how many intervals (0, 1 or 2), and the two (inclpr.c)."
function ia_quadratic_inverse(
    a::ia_interval, b::ia_interval, c::ia_interval
)::Tuple{Int, ia_interval, ia_interval}
    d = ia_discriminant(a, b, c)
    roots, sqrt_d_1, sqrt_d_2 = ia_root(d, 2)
    minus_b = ia_additive_inverse(b)
    two = num_to_int(2.0)
    two_a = ia_product(two, a)
    r1 = ia_interval(0.0, 0.0)                                        # `*r1`/`*r2` not written
    r2 = ia_interval(0.0, 0.0)
    if roots == 2
        temp2 = ia_sum(minus_b, sqrt_d_2)
        r2 = ia_quotient(temp2, two_a)
    end
    if roots >= 1
        temp1 = ia_sum(minus_b, sqrt_d_1)
        r1 = ia_quotient(temp1, two_a)
    end
    return (roots, r1, r2)
end

# PORT: inclpr.c pl_ia_quadratic_inverse as pl_ia_quadratic_inverse4_va
# DIVERGES: (2).
"`ia_quadratic_inverse(+A, +B, +C, ?R)`: `i(L, U)` or `u(I1, I2)` of the roots (inclpr.c)."
function pl_ia_quadratic_inverse4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ia = p_to_c(ld, PL__t0)
    ia === nothing && return FFALSE
    ib = p_to_c(ld, PL__t0 + 1)
    ib === nothing && return FFALSE
    ic = p_to_c(ld, PL__t0 + 2)
    ic === nothing && return FFALSE
    mode = fegetround()
    try
        roots, ir1, ir2 = ia_quadratic_inverse(ia, ib, ic)
        roots == 1 && return c_to_p(ld, ir1, PL__t0 + 3) ? FTRUE : FFALSE
        roots == 2 && return two_c_to_p(ld, ir1, ir2, PL__t0 + 3) ? FTRUE : FFALSE
        return FFALSE
    finally
        fesetround(mode)
    end
end

# PORT: inclpr.c ia_discriminant
"`b^2 - 4ac` (inclpr.c)."
function ia_discriminant(a::ia_interval, b::ia_interval, c::ia_interval)::ia_interval
    b_sqr = ia_power(b, 2)
    ac = ia_product(a, c)
    four = num_to_int(4.0)
    four_ac = ia_product(four, ac)
    return ia_difference(b_sqr, four_ac)
end

# PORT: inclpr.c num_to_int
"The point interval of a number (inclpr.c)."
function num_to_int(num::Float64)::ia_interval
    return ia_interval(num, num)
end

# PORT: inclpr.c ia_split_excluding_zero
# DIVERGES: returns the two intervals instead of writing through `struct i*`.
"The two parts of an interval that contains zero (inclpr.c)."
function ia_split_excluding_zero(i1::ia_interval)::Tuple{ia_interval, ia_interval}
    return (ia_interval(i1.l, -0.0), ia_interval(0.0, i1.r))
end

# PORT: inclpr.c ia_center
"The interval around the centre of a finite interval (inclpr.c)."
function ia_center(i1::ia_interval)::ia_interval
    fesetround(FE_DOWNWARD)
    l = ia_add(i1.l, ia_div(ia_sub(i1.r, i1.l), 2.0))
    fesetround(FE_UPWARD)
    r = ia_add(i1.l, ia_div(ia_sub(i1.r, i1.l), 2.0))
    return ia_interval(l, r)
end

# PORT: inclpr.c ia_split
# DIVERGES: returns the two intervals instead of writing through `struct i*`.
"Split a finite interval at `factor` (between 0 and 1) of its width (inclpr.c)."
function ia_split(i1::ia_interval, factor::Float64)::Tuple{ia_interval, ia_interval}
    fesetround(FE_TONEAREST)                                # to make code reentrant
    splitpoint = ia_add(i1.l, ia_mul(factor, ia_sub(i1.r, i1.l)))
    return (ia_interval(i1.l, splitpoint), ia_interval(splitpoint, i1.r))
end

# PORT: inclpr.c ia_class
"`'n'` when the upper bound has the sign bit, `'p'` when the lower has not, else `'z'` (inclpr.c)."
function ia_class(x::ia_interval)::Char
    if copysign(1.0, x.r) == -1.0
        return 'n'
    elseif copysign(1.0, x.l) == 1.0
        return 'p'
    end
    return 'z'
end

# PORT: inclpr.c contains as ia_contains_value
"The interval holds `d`; for zero, both signs of zero (inclpr.c)."
function ia_contains_value(x::ia_interval, d::Float64)::Bool
    d == 0 && return copysign(1.0, x.l) == -1.0 && copysign(1.0, x.r) == 1.0
    return x.l <= d && x.r >= d
end

# PORT: inclpr.c valid_interval
"A non-empty interval; `[0, 0]` must be `[-0.0, 0.0]` (inclpr.c)."
function valid_interval(x::ia_interval)::Bool
    x.l == 0 && x.r == 0 && return copysign(1.0, x.l) == -1.0 && copysign(1.0, x.r) == 1.0
    return x.l <= x.r
end

# PORT: inclpr.c finite_interval
"Both bounds are finite (inclpr.c)."
function finite_interval(x::ia_interval)::Bool
    return isfinite(x.l) && isfinite(x.r)
end

# PORT: inclpr.c install_inclpr as inclpr_extension
"inclpr.c's registration table (`install_inclpr`'s `PL_register_foreign` calls)."
const inclpr_extension = (
    PL_extension("ia_sum", 3, pl_ia_sum3_va, PL_FA_VARARGS),
    PL_extension("ia_sum_2", 6, pl_ia_sum_26_va, PL_FA_VARARGS),
    PL_extension("ia_difference", 3, pl_ia_difference3_va, PL_FA_VARARGS),
    PL_extension("ia_difference_2", 6, pl_ia_difference_26_va, PL_FA_VARARGS),
    PL_extension("ia_product", 3, pl_ia_product3_va, PL_FA_VARARGS),
    PL_extension("ia_product_2", 6, pl_ia_product_26_va, PL_FA_VARARGS),
    PL_extension("ia_quotient", 3, pl_ia_quotient3_va, PL_FA_VARARGS),
    PL_extension("ia_quotient_2", 6, pl_ia_quotient_26_va, PL_FA_VARARGS),
    PL_extension("ia_additive_inverse", 2, pl_ia_additive_inverse2_va, PL_FA_VARARGS),
    PL_extension("ia_additive_inverse_2", 4, pl_ia_additive_inverse_24_va, PL_FA_VARARGS),
    PL_extension("ia_power", 3, pl_ia_power3_va, PL_FA_VARARGS),
    PL_extension("ia_power_2", 5, pl_ia_power_25_va, PL_FA_VARARGS),
    PL_extension("ia_root", 3, pl_ia_root3_va, PL_FA_VARARGS),
    PL_extension("ia_root_2", 5, pl_ia_root_25_va, PL_FA_VARARGS),
    PL_extension("ia_slope_power_2", 7, pl_ia_slope_power_27_va, PL_FA_VARARGS),
    PL_extension("ia_intersection", 3, pl_ia_intersection3_va, PL_FA_VARARGS),
    PL_extension("ia_intersection_2", 6, pl_ia_intersection_26_va, PL_FA_VARARGS),
    PL_extension("ia_union", 3, pl_ia_union3_va, PL_FA_VARARGS),
    PL_extension("ia_union_2", 6, pl_ia_union_26_va, PL_FA_VARARGS),
    PL_extension("ia_split", 4, pl_ia_split4_va, PL_FA_VARARGS),
    PL_extension(
        "ia_split_excluding_zero", 3, pl_ia_split_excluding_zero3_va, PL_FA_VARARGS
    ),
    PL_extension("ia_exclude_zero_bound", 2, pl_ia_exclude_zero_bound2_va, PL_FA_VARARGS),
    PL_extension("ia_center", 2, pl_ia_center2_va, PL_FA_VARARGS),
    PL_extension("ia_class", 2, pl_ia_class2_va, PL_FA_VARARGS),
    PL_extension("ia_contains", 2, pl_ia_contains2_va, PL_FA_VARARGS),
    PL_extension("ia_negative_part", 2, pl_ia_negative_part2_va, PL_FA_VARARGS),
    PL_extension("ia_positive_part", 2, pl_ia_positive_part2_va, PL_FA_VARARGS),
    PL_extension("ia_quadratic_inverse", 4, pl_ia_quadratic_inverse4_va, PL_FA_VARARGS)
)

# PORT: inclpr.c install_inclpr
# DIVERGES: (1) binds each predicate into `m` at `_EXT_INCLPR_FIRST + k` (src/pl-ext.jl).
"Register the predicates of library(inclpr) in the module `m` (inclpr.c `install_inclpr`)."
function install_inclpr(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(inclpr_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_INCLPR_FIRST + k, e.flags)
    end
    return nothing
end
