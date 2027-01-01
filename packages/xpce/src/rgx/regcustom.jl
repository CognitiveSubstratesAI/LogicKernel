# UPSTREAM: swipl-devel packages/xpce/src/rgx/regcustom.h @ 5d3ebfc0075c
# UPSTREAM: swipl-devel packages/xpce/src/rgx/regtypes.h @ 5d3ebfc0075c
# UPSTREAM: swipl-devel packages/xpce/src/h/kernel.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c) 1998, 1999 Henry Spencer.  All rights reserved.
#
# S13XPRGX: the character types of the engine. The names of regtypes.h (`re_compileW`, `re_error`, `re_free`, ...) are the
# names of the functions themselves in the other files. The whole notice is upstream's file COPYRIGHT in this directory.

# PORT: kernel.h charA
"A character of the 8-bit version (xpce h/kernel.h `charA`)."
const charA = UInt8

# PORT: kernel.h charW
# DIVERGES: `uint32_t`, upstream's second definition, on every platform; upstream takes `wchar_t`, signed on Linux, where that has
# 32 bits. It must be the type of h/str.jl: the characters of a string object go to `re_compileW` as they are.
"A character of the wide version (xpce h/kernel.h `charW`)."
const charW = UInt32

# PORT: regcustom.h uchr
"The unsigned type that holds a `chr` (regcustom.h)."
const uchr = UInt32

# PORT: regcustom.h celt
"A `chr`, the number of a multi-character collating element, or `NOCELT` (regcustom.h)."
const celt = Int

# PORT: regcustom.h NOCELT
const NOCELT = -1                                   # celt value which is not valid chr or MCCE

# PORT: regcustom.h CHR
"The character literal `c` as a `chr` (regcustom.h)."
CHR(c::Char)::Int = Int(c)

# PORT: regcustom.h DIGITVAL
"The value of the digit `c` (regcustom.h)."
DIGITVAL(c::Integer)::Int = Int(c) - Int('0')

# PORT: regcustom.h CHRBITS
"The bits in a `chr` (regcustom.h)."
CHRBITS(::Type{charA})::Int = 8
CHRBITS(::Type{charW})::Int = 32

# PORT: regcustom.h CHR_MIN
"The smallest `chr` (regcustom.h)."
CHR_MIN(::Type{charA})::Int = 0
CHR_MIN(::Type{charW})::Int = 0

# PORT: regcustom.h CHR_MAX
"The largest `chr`; `CHR_MAX - CHR_MIN + 1` fits in a `uchr` (regcustom.h)."
CHR_MAX(::Type{charA})::Int = 0xff
CHR_MAX(::Type{charW})::Int = 0x3fffffff
