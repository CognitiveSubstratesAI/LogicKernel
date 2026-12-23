# UPSTREAM: swipl-devel packages/utf8proc/uniname.h @ 670634305216
# CLASS: code
# UPSTREAM NOTICE: none in packages/utf8proc/uniname.h (licence: the package's)
# The package is part of SWI-Prolog; an earlier header of this file named 2009-2026, University of Amsterdam; SWI-Prolog Solutions b.v. (no upstream file
# carries that line in this form).
#
# S13UNI: the enumeration record of uniname.c, before pl-global.jl (the local data pools it).

# PORT: uniname.h uniname_iter
# DIVERGES: a record of the local data's pool (`ld.uniname_iters`), where the C mallocs it; `p` is the 1-based index of the
# next byte of `uniname_names`, where the C's is a pointer; `ri` counts from 0, as the C's.
"The state of the enumeration over the named code points."
mutable struct uniname_iter
    p::Int
    cur::UInt32
    ri::Int
    rc::UInt32
    phase::Int
end
uniname_iter() = uniname_iter(1, UInt32(0), 0, UInt32(0), 0)
