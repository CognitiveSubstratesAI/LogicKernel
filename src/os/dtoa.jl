# UPSTREAM: swipl-devel src/os/dtoa.c @ 18168e629eab
# UPSTREAM: swipl-devel src/os/pl-dtoa.c @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c) 1991, 2000, 2001 by Lucent Technologies.
#
# DTOAGAP1: David M. Gay's dtoa.c as SWI-Prolog compiles it (src/os/pl-dtoa.c: IEEE_8087, Pack_32 with `ULLong`,
# `Rounding` = `Flt_Rounds` = 1, no Honor_FLT_ROUNDS, no USE_LOCALE, hexadecimal floats on, INFNAN_CHECK on, Avoid_Underflow
# on). UNTESTED when written (DTOAGAP1 writer, edit-only: no Julia was run).
#
# THE BIGINT. A `struct Bigint` is a mutable struct with `x::Vector{UInt32}` of `maxwds` words, little-endian, 1-BASED (C's `x[i]`
# is `b.x[i+1]`); `wds` counts the used words. The pointer arithmetic of the C is index arithmetic here (every pointer is the 0-based
# offset it points at, the Julia index is that offset plus one). A `char *` into the text is an index into a byte vector, read past
# its end as 0 (`_byte`, src/os/pl-utf8.jl).
#
# DIVERGES (all of the file; each function repeats the part it concerns):
#   * `Balloc` allocates a fresh vector (Julia's GC frees it) where C keeps a free list (`freelist`, `private_mem`, `pmem_next`)
#     and takes the locks `ACQUIRE_DTOA_LOCK(0)`/`FREE_DTOA_LOCK(0)`; `Bfree` therefore does nothing. tools/lint_globals.jl refuses
#     module-level mutable state, so the C statics (`freelist`, `private_mem`, `p5s`, `hexdig`, `dtoa_result`) are not kept; the
#     two locks only guard those statics.
#   * an out-parameter is a returned value; `errno = ERANGE` is a returned `Bool`.

# The `#define`s of dtoa.c for IEEE_8087 (names as upstream, except macro `P`: `P_dtoa`, as `P` is a local name in other files).
const Exp_shift1 = 20
const Exp_msk1 = 0x00100000
const Exp_mask = 0x7ff00000
const P_dtoa = 53
const Nbits = 53
const Bias = 1023
const Emax = 1023
const Emin = -1022
const Exp_11 = 0x3ff00000
const Frac_mask1 = 0x000fffff
const Sign_bit = 0x80000000
const Big0 = Frac_mask1 | Exp_msk1 * UInt32(1024 + Bias - 1)   # DBL_MAX_EXP + Bias - 1
const Big1 = 0xffffffff
const ULbits = 32
const kshift = 5
const kmask = 31

# rounding values: same as FLT_ROUNDS
const Round_zero = 0
const Round_near = 1
const Round_up = 2
const Round_down = 3

"A Bigint of dtoa.c: `k` (log2 of `maxwds`), `maxwds` words in `x`, `sign`, `wds` used words."
mutable struct Bigint
    k::Int
    maxwds::Int
    sign::Int
    wds::Int
    x::Vector{UInt32}
end

# PORT: pl-dtoa.c ACQUIRE_DTOA_LOCK
# (pl-dtoa.c:62-69 at the pin, compiled only under `#if defined(_REENTRANT) && defined(O_PLMT)`, which also defines
# `MULTIPLE_THREADS`: `static inline void ACQUIRE_DTOA_LOCK(int n)` is `pthread_mutex_lock(&mutex_0)` for `n == 0`, else
# `pthread_mutex_lock(&mutex_1)`; without `MULTIPLE_THREADS`, dtoa.c:507-510 defines the macro as `/*nothing*/`)
# DIVERGES: (ruling D-1445 item 2) the two pthread mutexes guard only dtoa.c's statics (`freelist` under lock 0,
# `p5s` under lock 1, dtoa.c:545-591 and :923-950), and this port keeps neither (see the header): no state to guard, so the
# function takes no lock and does nothing, which is dtoa.c's own `#ifndef MULTIPLE_THREADS` reading. Nothing calls it (`Balloc` and
# `pow5mult` carry no lock call, see their DIVERGES); test/core_lang/test_th1_dtoa.jl is the evidence that none is needed.
"`ACQUIRE_DTOA_LOCK(n)`: take dtoa's lock `n` (0 or 1); nothing to take here, the C statics it guards are not kept (pl-dtoa.c)."
function ACQUIRE_DTOA_LOCK(n::Int)::Nothing
    return nothing
end

# PORT: pl-dtoa.c FREE_DTOA_LOCK
# (pl-dtoa.c:71-77 at the pin: `pthread_mutex_unlock(&mutex_0)` for `n == 0`, else `pthread_mutex_unlock(&mutex_1)`; dtoa.c:509
# the empty macro)
# DIVERGES: as `ACQUIRE_DTOA_LOCK`: no lock was taken, so none is freed.
"`FREE_DTOA_LOCK(n)`: free dtoa's lock `n` (0 or 1); nothing was taken here (pl-dtoa.c)."
function FREE_DTOA_LOCK(n::Int)::Nothing
    return nothing
end

# PORT: dtoa.c Balloc
# DIVERGES: a fresh vector (no free list, no private memory, no locks).
"A zeroed Bigint of `2^k` words (dtoa.c)."
function Balloc(k::Int)::Bigint
    return Bigint(k, 1 << k, 0, 0, zeros(UInt32, 1 << k))
end

# PORT: dtoa.c Bfree
# DIVERGES: nothing to free (Julia's GC); upstream puts the block on the free list.
"Release a Bigint (dtoa.c): a no-op here."
function Bfree(v::Union{Bigint, Nothing})::Nothing
    return nothing
end

# PORT: dtoa.c Bcopy
"Copy `y`'s sign, word count and used words into `x` (the Bcopy macro of dtoa.c)."
function Bcopy(x::Bigint, y::Bigint)::Nothing
    x.sign = y.sign
    x.wds = y.wds
    copyto!(x.x, 1, y.x, 1, y.wds)
    return nothing
end

# PORT: dtoa.c hi0bits
"The number of leading zero bits of `x` (32 for 0), dtoa.c's way."
function hi0bits(x::UInt32)::Int
    k = 0
    if (x & 0xffff0000) == 0
        k = 16
        x <<= 16
    end
    if (x & 0xff000000) == 0
        k += 8
        x <<= 8
    end
    if (x & 0xf0000000) == 0
        k += 4
        x <<= 4
    end
    if (x & 0xc0000000) == 0
        k += 2
        x <<= 2
    end
    if (x & 0x80000000) == 0
        k += 1
        (x & 0x40000000) == 0 && return 32
    end
    return k
end

# PORT: dtoa.c lo0bits
# DIVERGES: returns `(k, y)`, where C updates `*y` (to `y >> k`; left as it is when k is 0 or 32).
"The number of trailing zero bits of `y` and `y` shifted right by them (32 for 0), dtoa.c's way."
function lo0bits(y::UInt32)::Tuple{Int, UInt32}
    x = y
    if (x & 7) != 0
        (x & 1) != 0 && return (0, y)
        (x & 2) != 0 && return (1, x >> 1)
        return (2, x >> 2)
    end
    k = 0
    if (x & 0xffff) == 0
        k = 16
        x >>= 16
    end
    if (x & 0xff) == 0
        k += 8
        x >>= 8
    end
    if (x & 0xf) == 0
        k += 4
        x >>= 4
    end
    if (x & 0x3) == 0
        k += 2
        x >>= 2
    end
    if (x & 1) == 0
        k += 1
        x >>= 1
        x == 0 && return (32, y)
    end
    return (k, x)
end

# PORT: dtoa.c lshift
"`b` shifted left by `k` bits, as a new Bigint (dtoa.c; the old one is not touched)."
function lshift(b::Bigint, k::Int)::Bigint
    n = k >> 5
    k1 = b.k
    n1 = n + b.wds + 1
    i = b.maxwds
    while n1 > i
        i <<= 1
        k1 += 1
    end
    b1 = Balloc(k1)
    p = n + 1                                   # x1 after the n zero words
    xs = b.x
    kk = k & 0x1f
    if kk != 0
        k1 = 32 - kk
        z = UInt32(0)
        for j in 1:b.wds
            b1.x[p] = (xs[j] << kk) | z
            z = xs[j] >> k1
            p += 1
        end
        b1.x[p] = z
        z != 0 && (n1 += 1)
    else
        for j in 1:b.wds
            b1.x[p] = xs[j]
            p += 1
        end
    end
    b1.wds = n1 - 1
    Bfree(b)
    return b1
end

# PORT: dtoa.c htinit
"Fill table `h` (indexed by byte, 1-based) with `i + inc` at each byte `s[i]` (dtoa.c)."
function htinit(h::Vector{UInt8}, s::AbstractVector{UInt8}, inc::Int)::Nothing
    i = 0
    while true
        j = i < length(s) ? Int(s[i + 1]) : 0
        j == 0 && break
        h[j + 1] = UInt8((i + inc) & 0xff)
        i += 1
    end
    return nothing
end

# PORT: dtoa.c hexdig_init
# DIVERGES: returns the table; upstream fills the static `hexdig[256]` once, on the first hexadecimal float read (the static is
# module state, refused by tools/lint_globals.jl), so `gethex` builds it on each call.
"The hex-digit table of dtoa.c: byte + 1 -> 0 for a non-digit, else 0x10 + the digit's value."
function hexdig_init()::Vector{UInt8}
    h = zeros(UInt8, 256)
    htinit(h, codeunits("0123456789"), 16)
    htinit(h, codeunits("abcdef"), 16 + 10)
    htinit(h, codeunits("ABCDEF"), 16 + 10)
    return h
end

# PORT: dtoa.c rshift
"Shift `b` right by `k` bits in place (dtoa.c)."
function rshift(b::Bigint, k::Int)::Nothing
    x = b.x
    x1 = 0                                      # write offset
    n = k >> kshift
    if n < b.wds
        xe = b.wds
        xi = n                                  # read offset
        kk = k & kmask
        if kk != 0
            n = 32 - kk
            y = x[xi + 1] >> kk
            xi += 1
            while xi < xe
                x[x1 + 1] = y | (x[xi + 1] << n)
                x1 += 1
                y = x[xi + 1] >> kk
                xi += 1
            end
            x[x1 + 1] = y
            y != 0 && (x1 += 1)
        else
            while xi < xe
                x[x1 + 1] = x[xi + 1]
                x1 += 1
                xi += 1
            end
        end
    end
    b.wds = x1
    x1 == 0 && (x[1] = 0)
    return nothing
end

# PORT: dtoa.c any_on
"1 when any of the low `k` bits of `b` is set, else 0 (dtoa.c)."
function any_on(b::Bigint, k::Int)::UInt32
    x = b.x
    nwds = b.wds
    n = k >> kshift
    if n > nwds
        n = nwds
    elseif n < nwds && (k & kmask) != 0
        kk = k & kmask
        x2 = x[n + 1]
        x1 = (x2 >> kk) << kk
        x1 != x2 && return UInt32(1)
    end
    for i in n:-1:1
        x[i] != 0 && return UInt32(1)
    end
    return UInt32(0)
end

# PORT: dtoa.c increment
"`b` plus one; a new Bigint when it needs a word more (dtoa.c)."
function increment(b::Bigint)::Bigint
    x = b.x
    xe = b.wds
    i = 1
    while true
        if x[i] < 0xffffffff
            x[i] += UInt32(1)
            return b
        end
        x[i] = 0
        i += 1
        i <= xe || break
    end
    if b.wds >= b.maxwds
        b1 = Balloc(b.k + 1)
        Bcopy(b1, b)
        Bfree(b)
        b = b1
    end
    b.x[b.wds + 1] = 1
    b.wds += 1
    return b
end

# PORT: dtoa.c dshift
"How far `b`'s top word must shift (by `p2` bits of power of two) to leave the top nibble's room (dtoa.c)."
function dshift(b::Bigint, p2::Int)::Int
    rv = hi0bits(b.x[b.wds]) - 4
    p2 > 0 && (rv -= p2)
    return rv & kmask
end

# The double with the words `w0` (high) and `w1` (low): word0/word1 of IEEE_8087.
@inline _dtoa_double(w0::UInt32, w1::UInt32)::Float64 =
    reinterpret(Float64, (UInt64(w0) << 32) | UInt64(w1))

# ORIGINAL: the read `hexdig[c]` of a byte of `gethex`, a function of its own: the static checks name it by a manifest row.
"The entry of the table `hexdig` for byte `i` of `s` (0: no hexadecimal digit)."
_gethex_digit(hexdig::Vector{UInt8}, s::AbstractVector{UInt8}, i::Int)::Int =
    Int(hexdig[_byte(s, i) + 1])

# PORT: dtoa.c gethex
# DIVERGES: `s` is a byte vector and `sp` the 1-based index of the `0` of `0x`; the answer is `(sp, rv, erange)`: the index where
# the number ends (upstream's `*sp`: the end, or the `0` + 1 position when there was no digit), the magnitude (the caller applies
# the sign) and whether `errno = ERANGE` was set. The static `hexdig` is built per call (see hexdig_init); no USE_LOCALE branch.
"""
    gethex(s, sp, rounding, sign) -> (sp, rv, erange)

The hexadecimal float (`0x1.8p3`) whose `0x` starts at `s[sp]`, as dtoa.c's `gethex` reads it: correctly rounded to double by
`rounding` (`Round_near` = 1 is what the kernel uses), `sign` for the directed modes. `erange` is `errno = ERANGE`.
"""
function gethex(
    s::AbstractVector{UInt8}, sp::Int, rounding::Int, sign::Int
)::Tuple{Int, Float64, Bool}
    hexdig = hexdig_init()
    emin = Emin - P_dtoa + 1
    e::Int = 0
    e1::Int = 0
    L::UInt32 = 0
    lostbits::UInt32 = 0
    big = 0
    denorm = 0
    esign = 0
    havedig = 0
    k = 0
    n = 0
    nbits = 0
    zret = 0
    dec = 0                                     # `decpt` (0: null)
    si = 0
    s0 = 0
    s1 = 0
    b = Balloc(0)

    havedig = 0
    s0 = sp + 2
    while _byte(s, s0 + havedig) == UInt8('0')
        havedig += 1
    end
    s0 += havedig
    si = s0
    dec = 0
    zret = 0
    e = 0
    if _gethex_digit(hexdig, s, si) != 0
        havedig += 1
    else
        zret = 1
        _byte(s, si) != UInt8('.') && @goto pcheck
        si += 1
        dec = si
        _gethex_digit(hexdig, s, si) == 0 && @goto pcheck
        while _byte(s, si) == UInt8('0')
            si += 1
        end
        _gethex_digit(hexdig, s, si) != 0 && (zret = 0)
        havedig = 1
        s0 = si
    end
    while _gethex_digit(hexdig, s, si) != 0
        si += 1
    end
    if _byte(s, si) == UInt8('.') && dec == 0
        si += 1
        dec = si
        while _gethex_digit(hexdig, s, si) != 0
            si += 1
        end
    end
    dec != 0 && (e = -((si - dec) << 2))
    @label pcheck
    s1 = si
    big = esign = 0
    ch = _byte(s, si)
    if ch == UInt8('p') || ch == UInt8('P')
        si += 1
        ch = _byte(s, si)
        if ch == UInt8('-')
            esign = 1
            si += 1
        elseif ch == UInt8('+')
            si += 1
        end
        n = _gethex_digit(hexdig, s, si)
        if n == 0 || n > 0x19
            si = s1
        else
            e1 = n - 0x10
            while true
                si += 1
                n = _gethex_digit(hexdig, s, si)
                (n != 0 && n <= 0x19) || break
                (e1 & 0xf8000000) != 0 && (big = 1)
                e1 = 10 * e1 + n - 0x10
            end
            esign != 0 && (e1 = -e1)
            e += e1
        end
    end
    sp = si
    havedig == 0 && (sp = s0 - 1)
    zret != 0 && @goto retz1
    if big != 0
        if esign != 0
            rounding == Round_up && sign == 0 && @goto ret_tiny
            rounding == Round_down && sign != 0 && @goto ret_tiny
            @goto retz
        end
        if rounding == Round_near
            @goto ovfl1
        elseif rounding == Round_up
            sign == 0 && @goto ovfl1
        elseif rounding == Round_down
            sign != 0 && @goto ovfl1
        end
        @goto ret_big
    end
    n = (s1 - s0) - 1
    k = 0
    while n > (1 << (kshift - 2)) - 1
        k += 1
        n >>= 1
    end
    b = Balloc(k)
    x = b.x
    xi = 0                                      # `x++` write offset
    n = 0
    L = 0
    while s1 > s0
        s1 -= 1
        _byte(s, s1) == UInt8('.') && continue
        if n == ULbits
            x[xi + 1] = L
            xi += 1
            L = 0
            n = 0
        end
        L |= (UInt32(_gethex_digit(hexdig, s, s1)) & 0x0f) << n
        n += 4
    end
    x[xi + 1] = L
    xi += 1
    b.wds = n = xi
    n = ULbits * n - hi0bits(L)
    nbits = Nbits
    lostbits = 0
    x = b.x
    if n > nbits
        n -= nbits
        if any_on(b, n) != 0
            lostbits = 1
            k = n - 1
            if (x[(k >> kshift) + 1] & (UInt32(1) << (k & kmask))) != 0
                lostbits = 2
                k > 0 && any_on(b, k) != 0 && (lostbits = 3)
            end
        end
        rshift(b, n)
        e += n
    elseif n < nbits
        n = nbits - n
        b = lshift(b, n)
        e -= n
        x = b.x
    end
    e > Emax && @goto ovfl
    denorm = 0
    if e < emin
        denorm = 1
        n = emin - e
        if n >= nbits
            if rounding == Round_near
                n == nbits && (n < 2 || any_on(b, n - 1) != 0) && @goto ret_tiny
            elseif rounding == Round_up
                sign == 0 && @goto ret_tiny
            elseif rounding == Round_down
                sign != 0 && @goto ret_tiny
            end
            Bfree(b)
            @goto retz
        end
        k = n - 1
        if lostbits != 0
            lostbits = 1
        elseif k > 0
            lostbits = any_on(b, k)
        end
        (x[(k >> kshift) + 1] & (UInt32(1) << (k & kmask))) != 0 && (lostbits |= 2)
        nbits -= n
        rshift(b, n)
        e = emin
    end
    if lostbits != 0
        up = 0
        if rounding == Round_zero
            # up stays 0
        elseif rounding == Round_near
            (lostbits & 2) != 0 && (((lostbits & 1) | (x[1] & 1)) != 0) && (up = 1)
        elseif rounding == Round_up
            up = 1 - sign
        elseif rounding == Round_down
            up = sign
        end
        if up != 0
            k = b.wds
            b = increment(b)
            x = b.x
            if denorm == 0
                if b.wds > k || ((n = nbits & kmask) != 0 && hi0bits(x[k]) < 32 - n)
                    rshift(b, 1)
                    e += 1
                    e > Emax && @goto ovfl
                end
            end
        end
    end
    w1 = b.x[1]
    if denorm != 0
        w0 = b.wds > 1 ? b.x[2] & ~UInt32(0x100000) : UInt32(0)
    else
        w0 = (b.x[2] & ~UInt32(0x100000)) | UInt32((e + 0x3ff + 52) << 20)
    end
    Bfree(b)
    return (sp, _dtoa_double(w0, w1), false)

    @label ret_big
    return (sp, _dtoa_double(Big0, Big1), false)
    @label ovfl
    Bfree(b)
    @label ovfl1
    return (sp, _dtoa_double(Exp_mask, UInt32(0)), true)
    @label ret_tiny
    return (sp, _dtoa_double(UInt32(0), UInt32(1)), true)
    @label retz
    return (sp, 0.0, true)
    @label retz1
    return (sp, 0.0, false)
end

# ── piece 2: the Bigint arithmetic dtoa needs, and dtoa itself ─────────────────────────────────────────────────

@inline _word0(d::Float64)::UInt32 = UInt32(reinterpret(UInt64, d) >> 32)
@inline _word1(d::Float64)::UInt32 = UInt32(reinterpret(UInt64, d) & 0xffffffff)

const Frac_mask = 0x000fffff
const Bndry_mask = 0x000fffff
const Ten_pmax = 22
const Bletch = 0x10
const Quick_max = 14
const Int_max = 14
const Log2P = 1
const n_bigtens = 5
const tens = (1e0, 1e1, 1e2, 1e3, 1e4, 1e5, 1e6, 1e7, 1e8, 1e9, 1e10, 1e11, 1e12, 1e13,
    1e14, 1e15, 1e16, 1e17, 1e18,
    1e19, 1e20, 1e21, 1e22)
const bigtens = (1e16, 1e32, 1e64, 1e128, 1e256)

# PORT: dtoa.c multadd
"`b` times `m` plus `a`, in place; a new Bigint when it needs a word more (dtoa.c)."
function multadd(b::Bigint, m::Int, a::Int)::Bigint
    wds = b.wds
    x = b.x
    carry = UInt64(a)
    for i in 1:wds
        y = UInt64(x[i]) * UInt64(m) + carry
        carry = y >> 32
        x[i] = UInt32(y & 0xffffffff)
    end
    if carry != 0
        if wds >= b.maxwds
            b1 = Balloc(b.k + 1)
            Bcopy(b1, b)
            Bfree(b)
            b = b1
        end
        b.x[wds + 1] = UInt32(carry)
        wds += 1
        b.wds = wds
    end
    return b
end

# PORT: dtoa.c i2b
"The Bigint of the small integer `i` (dtoa.c)."
function i2b(i::Int)::Bigint
    b = Balloc(1)
    b.x[1] = UInt32(i)
    b.wds = 1
    return b
end

# PORT: dtoa.c mult
"The product of two Bigints, a new one (dtoa.c)."
function mult(a::Bigint, b::Bigint)::Bigint
    if a.wds < b.wds
        a, b = b, a
    end
    k = a.k
    wa = a.wds
    wb = b.wds
    wc = wa + wb
    wc > a.maxwds && (k += 1)
    c = Balloc(k)
    xa = a.x
    xb = b.x
    xc = c.x
    xc0 = 0                                     # offset of the word of c that xb's current word starts at
    for ib in 1:wb
        y = xb[ib]
        if y != 0
            xi = 1
            xcp = xc0 + 1
            carry = UInt64(0)
            while true
                z = UInt64(xa[xi]) * UInt64(y) + UInt64(xc[xcp]) + carry
                xi += 1
                carry = z >> 32
                xc[xcp] = UInt32(z & 0xffffffff)
                xcp += 1
                xi <= wa || break
            end
            xc[xcp] = UInt32(carry)
        end
        xc0 += 1
    end
    while wc > 0 && xc[wc] == 0
        wc -= 1
    end
    c.wds = wc
    return c
end

# PORT: dtoa.c pow5mult
# DIVERGES: the cache of powers `5^(4*2^j)` (the static `p5s` list, built under ACQUIRE_DTOA_LOCK(1)) is a local, built per call.
"`b` times `5^k`, in place or a new Bigint (dtoa.c)."
function pow5mult(b::Bigint, k::Int)::Bigint
    p05 = (5, 25, 125)
    i = k & 3
    i != 0 && (b = multadd(b, p05[i], 0))
    k >>= 2
    k == 0 && return b
    p5 = i2b(625)
    while true
        if (k & 1) != 0
            b1 = mult(b, p5)
            Bfree(b)
            b = b1
        end
        k >>= 1
        k == 0 && break
        p5 = mult(p5, p5)
    end
    return b
end

# PORT: dtoa.c cmp as cmp_Bigint
"Compare two Bigints: negative, 0 or positive as `a` is less than, equal to or greater than `b` (dtoa.c; `cmp` is Base's)."
function cmp_Bigint(a::Bigint, b::Bigint)::Int
    i = a.wds
    j = b.wds
    i -= j
    i != 0 && return i
    idx = j
    while true
        a.x[idx] != b.x[idx] && return a.x[idx] < b.x[idx] ? -1 : 1
        idx <= 1 && break
        idx -= 1
    end
    return 0
end

# PORT: dtoa.c diff as diff_Bigint
"`|a - b|` as a new Bigint, its `sign` 1 when `a < b` (dtoa.c; `diff` is Base's)."
function diff_Bigint(a::Bigint, b::Bigint)::Bigint
    i = cmp_Bigint(a, b)
    if i == 0
        c = Balloc(0)
        c.wds = 1
        c.x[1] = 0
        return c
    end
    if i < 0
        a, b = b, a
        i = 1
    else
        i = 0
    end
    c = Balloc(a.k)
    c.sign = i
    wa = a.wds
    wb = b.wds
    ia = 1
    ib = 1
    ic = 1
    borrow = UInt64(0)
    while true
        y = UInt64(a.x[ia]) - UInt64(b.x[ib]) - borrow
        ia += 1
        ib += 1
        borrow = (y >> 32) & 1
        c.x[ic] = UInt32(y & 0xffffffff)
        ic += 1
        ib <= wb || break
    end
    while ia <= wa
        y = UInt64(a.x[ia]) - borrow
        ia += 1
        borrow = (y >> 32) & 1
        c.x[ic] = UInt32(y & 0xffffffff)
        ic += 1
    end
    while true
        ic -= 1
        c.x[ic] != 0 && break
        wa -= 1
    end
    c.wds = wa
    return c
end

# PORT: dtoa.c d2b
# DIVERGES: returns `(b, e, bits)` where C fills `*e` and `*bits`; the sign bit of `d` is ignored, as in C.
"The Bigint `b` and exponent `e` with `|d| = b * 2^e`, and the number of bits of `b` (dtoa.c)."
function d2b(d::Float64)::Tuple{Bigint, Int, Int}
    d0 = _word0(d)
    d1 = _word1(d)
    b = Balloc(1)
    x = b.x
    z = d0 & Frac_mask
    d0 &= 0x7fffffff
    de = Int(d0 >> 20)                          # Exp_shift
    de != 0 && (z |= Exp_msk1)
    local k::Int
    local i::Int
    if d1 != 0
        k, y = lo0bits(d1)
        if k != 0
            x[1] = y | (z << (32 - k))
            z >>= k
        else
            x[1] = y
        end
        x[2] = z
        i = b.wds = z != 0 ? 2 : 1
    else
        k, z = lo0bits(z)
        x[1] = z
        i = b.wds = 1
        k += 32
    end
    if de != 0
        e = de - Bias - (P_dtoa - 1) + k
        bits = P_dtoa - k
    else
        e = de - Bias - (P_dtoa - 1) + 1 + k
        bits = 32 * i - hi0bits(x[i])
    end
    return (b, e, bits)
end

# PORT: dtoa.c quorem
"The integer quotient of `b` by `S` (one digit, 0..9), `b` left holding the remainder (dtoa.c; `S` needs its top 4 bits clear)."
function quorem(b::Bigint, S::Bigint)::Int
    n = S.wds
    b.wds < n && return 0
    n -= 1
    sxe = n                                     # offsets of the top words
    bxe = n
    q = b.x[bxe + 1] ÷ (S.x[sxe + 1] + UInt32(1))   # ensure q <= true quotient
    if q != 0
        borrow = UInt64(0)
        carry = UInt64(0)
        sx = 0
        bx = 0
        while true
            ys = UInt64(S.x[sx + 1]) * UInt64(q) + carry
            sx += 1
            carry = ys >> 32
            y = UInt64(b.x[bx + 1]) - (ys & 0xffffffff) - borrow
            borrow = (y >> 32) & 1
            b.x[bx + 1] = UInt32(y & 0xffffffff)
            bx += 1
            sx <= sxe || break
        end
        if b.x[bxe + 1] == 0
            bxe2 = bxe
            while true
                bxe2 -= 1
                (bxe2 > 0 && b.x[bxe2 + 1] == 0) || break
                n -= 1
            end
            b.wds = n
        end
    end
    if cmp_Bigint(b, S) >= 0
        q += UInt32(1)
        borrow = UInt64(0)
        carry = UInt64(0)
        bx = 0
        sx = 0
        while true
            ys = UInt64(S.x[sx + 1]) + carry
            sx += 1
            carry = ys >> 32
            y = UInt64(b.x[bx + 1]) - (ys & 0xffffffff) - borrow
            borrow = (y >> 32) & 1
            b.x[bx + 1] = UInt32(y & 0xffffffff)
            bx += 1
            sx <= sxe || break
        end
        bxe2 = n
        if b.x[bxe2 + 1] == 0
            while true
                bxe2 -= 1
                (bxe2 > 0 && b.x[bxe2 + 1] == 0) || break
                n -= 1
            end
            b.wds = n
        end
    end
    return Int(q)
end

# PORT: dtoa.c rv_alloc
# DIVERGES: a byte vector of the room C's block has for the string (`Balloc(k)` less the header word kept in front of it); the `k`
# header word is not kept (`freedtoa` needs none).
"A byte buffer for a dtoa result of `i` characters (dtoa.c)."
function rv_alloc(i::Int)::Vector{UInt8}
    j = 4                                       # sizeof(ULong)
    k = 0
    while 24 - 4 - 4 + j <= i                   # sizeof(Bigint) - sizeof(ULong) - sizeof(int) + j
        j <<= 1
        k += 1
    end
    return zeros(UInt8, 20 + (4 << k))
end

# PORT: dtoa.c nrv_alloc
# DIVERGES: the string is a byte vector; the answer is `(buffer, rve)`, `rve` the offset of the end (C's `*rve`); `n` is the room asked.
"A dtoa result buffer holding the bytes of `s`, and the offset of its end (dtoa.c)."
function nrv_alloc(s::AbstractVector{UInt8}, n::Int)::Tuple{Vector{UInt8}, Int}
    rv = rv_alloc(n)
    t = 0
    while t < length(s) && s[t + 1] != 0
        rv[t + 1] = s[t + 1]
        t += 1
    end
    return (rv, t)
end

# PORT: dtoa.c freedtoa
# DIVERGES: nothing to free (Julia's GC); upstream returns the block to the free list.
"Release a dtoa result (dtoa.c): a no-op here."
function freedtoa(s::Vector{UInt8})::Nothing
    return nothing
end

# PORT: dtoa.c dtoa
# DIVERGES: the answer is `(s, decpt, sign, rve)`: the digit bytes (NUL-terminated at offset `rve`; `*rve`), `*decpt`, `*sign`;
# `dtoa` is not renamed `PL_dtoa` (pl-dtoa.h); no `dtoa_result` static (MULTIPLE_THREADS is on in pl-dtoa.c, so C does not keep it
# either). The `goto`s into the middle of blocks (`bump_up`, `round_9_up`, `no_digits`, `one_digit`, `accept_dig`) are labels at
# the function level or a flag, with the code each jump runs.
"""
    dtoa(dd, mode, ndigits) -> (s, decpt, sign, rve)

David Gay's `dtoa`: the digits of `dd`. `mode` 0 is the shortest string that reads back as `dd`, 1 the same with Steele & White's
stopping rule, 2 `max(1, ndigits)` significant digits, 3 `ndigits` past the decimal point, 4-9 as dtoa.c says. The digits are
`s[1:rve]`, the value is `0.DIGITS * 10^decpt`; `decpt` is 9999 for an infinity or a NaN.
"""
function dtoa(dd::Float64, mode::Int, ndigits::Int)::Tuple{Vector{UInt8}, Int, Int, Int}
    bbits = 0
    b2 = 0
    b5 = 0
    be = 0
    dig = 0
    i = 0
    ieps = 0
    ilim = 0
    ilim0 = 0
    ilim1 = 0
    j = 0
    j1 = 0
    k = 0
    k0 = 0
    k_check = 0
    leftright = 0
    m2 = 0
    m5 = 0
    s2 = 0
    s5 = 0
    spec_case = 0
    try_quick = 0
    denorm = 0
    L = 0
    ds = 0.0
    eps = 0.0
    d2 = 0.0
    s = 0                                       # offset into buf (C's `s`; `s0` is offset 0)
    buf = UInt8[]
    b = Balloc(0)
    b1 = b
    delta = b
    mlo = b
    mhi = b
    S = b

    w0 = _word0(dd)
    w1 = _word1(dd)
    sign = 0
    if (w0 & Sign_bit) != 0
        sign = 1                                # set sign for everything, including 0's and NaNs
        w0 &= ~Sign_bit
    end
    u = _dtoa_double(w0, w1)
    if (w0 & Exp_mask) == Exp_mask
        # Infinity or NaN
        if w1 == 0 && (w0 & 0xfffff) == 0
            buf, s = nrv_alloc(codeunits("Infinity"), 8)
        else
            buf, s = nrv_alloc(codeunits("NaN"), 3)
        end
        return (buf, 9999, sign, s)
    end
    if u == 0.0
        buf, s = nrv_alloc(codeunits("0"), 1)
        return (buf, 1, sign, s)
    end
    try_quick = 1
    b, be, bbits = d2b(u)
    i = Int((w0 >> Exp_shift1) & (Exp_mask >> Exp_shift1))
    if i != 0
        d2 = _dtoa_double((w0 & Frac_mask1) | Exp_11, w1)
        i -= Bias
        denorm = 0
    else
        # d is denormalized
        i = bbits + be + (Bias + (P_dtoa - 1) - 1)
        x = i > 32 ? (w0 << (64 - i)) | (w1 >> (i - 32)) : (w1 << (32 - i))
        d2 = Float64(x)
        d2 = _dtoa_double(_word0(d2) - UInt32(31) * Exp_msk1, _word1(d2))     # adjust exponent
        i -= (Bias + (P_dtoa - 1) - 1) + 1
        denorm = 1
    end
    ds = (d2 - 1.5) * 0.289529654602168 + 0.1760912590558 + i * 0.301029995663981
    k = trunc(Int, ds)
    if ds < 0.0 && ds != k
        k -= 1                                  # want k = floor(ds)
    end
    k_check = 1
    if k >= 0 && k <= Ten_pmax
        u < tens[k + 1] && (k -= 1)
        k_check = 0
    end
    j = bbits - i - 1
    if j >= 0
        b2 = 0
        s2 = j
    else
        b2 = -j
        s2 = 0
    end
    if k >= 0
        b5 = 0
        s5 = k
        s2 += k
    else
        b2 -= k
        b5 = -k
        s5 = 0
    end
    (mode < 0 || mode > 9) && (mode = 0)
    try_quick = 1
    if mode > 5
        mode -= 4
        try_quick = 0
    end
    leftright = 1
    ilim = ilim1 = -1
    if mode == 0 || mode == 1
        i = 18
        ndigits = 0
    elseif mode == 2 || mode == 4
        mode == 2 && (leftright = 0)
        ndigits <= 0 && (ndigits = 1)
        ilim = ilim1 = i = ndigits
    else                                        # 3, 5
        mode == 3 && (leftright = 0)
        i = ndigits + k + 1
        ilim = i
        ilim1 = i - 1
        i <= 0 && (i = 1)
    end
    buf = rv_alloc(i)
    if ilim >= 0 && ilim <= Quick_max && try_quick != 0
        # Try to get by with floating-point arithmetic.
        i = 0
        d2 = u
        k0 = k
        ilim0 = ilim
        ieps = 2                                # conservative
        if k > 0
            ds = tens[(k & 0xf) + 1]
            j = k >> 4
            if (j & Bletch) != 0
                # prevent overflows
                j &= Bletch - 1
                u /= bigtens[n_bigtens]
                ieps += 1
            end
            while j != 0
                if (j & 1) != 0
                    ieps += 1
                    ds *= bigtens[i + 1]
                end
                j >>= 1
                i += 1
            end
            u /= ds
        elseif (j1 = -k) != 0
            u *= tens[(j1 & 0xf) + 1]
            j = j1 >> 4
            while j != 0
                if (j & 1) != 0
                    ieps += 1
                    u *= bigtens[i + 1]
                end
                j >>= 1
                i += 1
            end
        end
        if k_check != 0 && u < 1.0 && ilim > 0
            ilim1 <= 0 && @goto fast_failed
            ilim = ilim1
            k -= 1
            u *= 10.0
            ieps += 1
        end
        eps = ieps * u + 7.0
        eps = _dtoa_double(_word0(eps) - UInt32(P_dtoa - 1) * Exp_msk1, _word1(eps))
        if ilim == 0
            u -= 5.0
            u > eps && @goto one_digit
            u < -eps && @goto no_digits
            @goto fast_failed
        end
        if leftright != 0
            # Use Steele & White method of only generating digits needed.
            eps = 0.5 / tens[ilim] - eps
            i = 0
            while true
                L = trunc(Int, u)
                u -= L
                buf[s + 1] = UInt8(48 + L)
                s += 1
                u < eps && @goto ret1
                1.0 - u < eps && @goto bump_up
                i += 1
                i >= ilim && break
                eps *= 10.0
                u *= 10.0
            end
        else
            # Generate ilim digits, then fix them up.
            eps *= tens[ilim]
            i = 1
            while true
                L = trunc(Int, u)
                u -= L
                u == 0.0 && (ilim = i)
                buf[s + 1] = UInt8(48 + L)
                s += 1
                if i == ilim
                    u > 0.5 + eps && @goto bump_up
                    if u < 0.5 - eps
                        while true
                            s -= 1
                            buf[s + 1] == UInt8('0') || break
                        end
                        s += 1
                        @goto ret1
                    end
                    break
                end
                i += 1
                u *= 10.0
            end
        end
        @label fast_failed
        s = 0
        u = d2
        k = k0
        ilim = ilim0
    end
    # Do we have a "small" integer?
    if be >= 0 && k <= Int_max
        # Yes.
        ds = tens[k + 1]
        if ndigits < 0 && ilim <= 0
            (ilim < 0 || u <= 5 * ds) && @goto no_digits
            @goto one_digit
        end
        i = 1
        while true
            L = trunc(Int, u / ds)
            u -= L * ds
            buf[s + 1] = UInt8(48 + L)
            s += 1
            u == 0.0 && break
            if i == ilim
                u += u
                (u > ds || (u == ds && (L & 1) != 0)) && @goto bump_up
                break
            end
            i += 1
            u *= 10.0
        end
        @goto ret1
    end
    m2 = b2
    m5 = b5
    if leftright != 0
        i = denorm != 0 ? be + (Bias + (P_dtoa - 1) - 1 + 1) : 1 + P_dtoa - bbits
        b2 += i
        s2 += i
        mhi = i2b(1)
    end
    if m2 > 0 && s2 > 0
        i = m2 < s2 ? m2 : s2
        b2 -= i
        m2 -= i
        s2 -= i
    end
    if b5 > 0
        if leftright != 0
            if m5 > 0
                mhi = pow5mult(mhi, m5)
                b1 = mult(mhi, b)
                Bfree(b)
                b = b1
            end
            j = b5 - m5
            j != 0 && (b = pow5mult(b, j))
        else
            b = pow5mult(b, b5)
        end
    end
    S = i2b(1)
    s5 > 0 && (S = pow5mult(S, s5))
    # Check for special case that d is a normalized power of 2.
    spec_case = 0
    if mode < 2 || leftright != 0
        if w1 == 0 && (w0 & Bndry_mask) == 0 && (w0 & (Exp_mask & ~Exp_msk1)) != 0
            # The special case
            b2 += Log2P
            s2 += Log2P
            spec_case = 1
        end
    end
    # Arrange for convenient computation of quotients: shift left if necessary so divisor has 4 leading 0 bits.
    i = dshift(S, s2)
    b2 += i
    m2 += i
    s2 += i
    b2 > 0 && (b = lshift(b, b2))
    s2 > 0 && (S = lshift(S, s2))
    if k_check != 0
        if cmp_Bigint(b, S) < 0
            k -= 1
            b = multadd(b, 10, 0)               # we botched the k estimate
            leftright != 0 && (mhi = multadd(mhi, 10, 0))
            ilim = ilim1
        end
    end
    if ilim <= 0 && (mode == 3 || mode == 5)
        ilim < 0 && @goto no_digits             # no digits, fcvt style
        S = multadd(S, 5, 0)
        cmp_Bigint(b, S) <= 0 && @goto no_digits
        @goto one_digit
    end
    if leftright != 0
        m2 > 0 && (mhi = lshift(mhi, m2))
        # Compute mlo -- check for special case that d is a normalized power of 2.
        mlo = mhi
        if spec_case != 0
            mhi = Balloc(mhi.k)
            Bcopy(mhi, mlo)
            mhi = lshift(mhi, Log2P)
        end
        i = 1
        while true
            dig = quorem(b, S) + 48
            # Do we yet have the shortest decimal string that will round to d?
            j = cmp_Bigint(b, mlo)
            delta = diff_Bigint(S, mhi)
            j1 = delta.sign != 0 ? 1 : cmp_Bigint(b, delta)
            Bfree(delta)
            if j1 == 0 && mode != 1 && (w1 & 1) == 0
                dig == 57 && @goto round_9_up   # '9'
                j > 0 && (dig += 1)
                buf[s + 1] = UInt8(dig)
                s += 1
                @goto ret
            end
            if j < 0 || (j == 0 && mode != 1 && (w1 & 1) == 0)
                if !(b.x[1] == 0 && b.wds <= 1) && j1 > 0       # (accept_dig otherwise)
                    b = lshift(b, 1)
                    j1 = cmp_Bigint(b, S)
                    if j1 > 0 || (j1 == 0 && (dig & 1) != 0)
                        dig += 1
                        dig - 1 == 57 && @goto round_9_up
                    end
                end
                buf[s + 1] = UInt8(dig)         # accept_dig
                s += 1
                @goto ret
            end
            if j1 > 0
                dig == 57 && @goto round_9_up   # possible if i == 1
                buf[s + 1] = UInt8(dig + 1)
                s += 1
                @goto ret
            end
            buf[s + 1] = UInt8(dig)
            s += 1
            i == ilim && break
            b = multadd(b, 10, 0)
            if mlo === mhi
                mlo = mhi = multadd(mhi, 10, 0)
            else
                mlo = multadd(mlo, 10, 0)
                mhi = multadd(mhi, 10, 0)
            end
            i += 1
        end
    else
        i = 1
        while true
            dig = quorem(b, S) + 48
            buf[s + 1] = UInt8(dig)
            s += 1
            (b.x[1] == 0 && b.wds <= 1) && @goto ret
            i >= ilim && break
            b = multadd(b, 10, 0)
            i += 1
        end
    end
    # Round off last digit
    b = lshift(b, 1)
    j = cmp_Bigint(b, S)
    if j > 0 || (j == 0 && (dig & 1) != 0)
        @goto roundoff
    else
        while true
            s -= 1
            buf[s + 1] == UInt8('0') || break
        end
        s += 1
    end
    @label ret
    Bfree(S)
    @label ret1
    Bfree(b)
    buf[s + 1] = 0
    return (buf, k + 1, sign, s)

    @label bump_up
    while true
        s -= 1
        buf[s + 1] == UInt8('9') || break
        if s == 0
            k += 1
            buf[s + 1] = UInt8('0')
            break
        end
    end
    buf[s + 1] += 0x01
    s += 1
    @goto ret1

    @label round_9_up
    buf[s + 1] = UInt8('9')
    s += 1
    @label roundoff
    while true
        s -= 1
        buf[s + 1] == UInt8('9') || break
        if s == 0
            k += 1
            buf[s + 1] = UInt8('1')
            s += 1
            @goto ret
        end
    end
    buf[s + 1] += 0x01
    s += 1
    @goto ret

    @label no_digits
    k = -1 - ndigits
    @goto ret

    @label one_digit
    buf[s + 1] = UInt8('1')
    s += 1
    k += 1
    @goto ret
end
