# UPSTREAM: swipl-devel packages/pcre/pcre4pl.c @ 52a0e9486c47
# CLASS: code
# COPYRIGHT: Copyright (c)  2017-2023, VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solution b.v.
#
# The records of pcre4pl.c, included before pl-global.jl (which holds the compiled patterns of a database). The DIVERGES
# numbers are those of the list at the top of pcre4pl.jl.

# PORT: pcre4pl.c cap_type as CAP_DEFAULT
# The C `enum cap_type`, one constant per enumerator.
const CAP_DEFAULT = 0
const CAP_STRING = 1
const CAP_ATOM = 2
const CAP_INTEGER = 3
const CAP_FLOAT = 4
const CAP_NUMBER = 5
const CAP_TERM = 6
const CAP_RANGE = 7

# PORT: pcre4pl.c re_options_flags
"The flags of one option group and the bits already set by an option (pcre4pl.c `re_options_flags`): only the first value of a flag counts."
mutable struct re_options_flags
    seen::UInt32
    flags::UInt32
end
re_options_flags() = re_options_flags(UInt32(0), UInt32(0))

# PORT: pcre4pl.c cap_how as re_cap_how
# DIVERGES: 16. `name` is the capture's name (the C atom, 0 for an unnamed capture: `nothing`), `type` one of the CAP_* values.
"A capture's name and type (pcre4pl.c `cap_how`): `name` is `nothing` for a capture referenced by its number alone."
mutable struct re_cap_how
    name::Union{Nothing, String}
    type::Int
end
re_cap_how() = re_cap_how(nothing, CAP_DEFAULT)

# PORT: pcre4pl.c re_data
# The option fields; the reset of the match flags is `init_re_data`'s and `get_re_copy`'s.
# DIVERGES: 6; 16: `capture_names` and `code` (the C's `capture_names` and `re_compiled`).
"The option part of a regex (pcre4pl.c `re_data`): the flag pairs of the compile, capture, optimise, JIT, context, bsr, newline, match and start options, the capture names and the compiled code."
mutable struct re_data
    pattern::String
    serial::Int
    compile_options_flags::re_options_flags
    capture_type::re_options_flags
    optimise_flags::re_options_flags
    jit_options_flags::re_options_flags
    compile_ctx_flags::re_options_flags
    compile_bsr_flags::re_options_flags
    compile_newline_flags::re_options_flags
    match_options_flags::re_options_flags
    start_flags::re_options_flags
    capture_size::UInt32
    capture_names::Vector{re_cap_how}   # the C's `cap_how *`: empty until `init_capture_map` fills capture_size+1 entries (NULL)
    code::Ptr{Cvoid}                    # the C's `re_compiled` (pcre2_code_8 *): C_NULL until compiled
    symbol::word                        # atom_t of its blob
end
