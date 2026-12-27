# UPSTREAM: swipl-devel packages/cpp/SWI-cpp2-flags.h @ 362e083c11f7
# CLASS: code
# COPYRIGHT: Copyright (c)  2024, SWI-Prolog Solutions b.v.
# `PlOptionsFlag`: from a list of option names to a word of flag bits and back. The naming is SWI-cpp2.jl's.

# PORT: SWI-cpp2-flags.h PlOptionsFlag
# DIVERGES: upstream keeps the pairs twice, in the vector `str2flag_v_` (for `as_string`: the first name of a flag is
# preferred) and in the map `str2flag_` (for `lookup`: a name given twice has its last value). Here the map is a scan
# of the vector from its end.
"The names of a set of flags: `domain_` is the domain error's, `str2flag_v_` the pairs of name and bits (SWI-cpp2-flags.h)."
struct PlOptionsFlag{FlagT <: Integer, N}
    domain_::String
    str2flag_v_::NTuple{N, Pair{String, FlagT}}
end

# PORT: SWI-cpp2-flags.h lookup_list as PlOptionsFlag_lookup_list
"The bits of the list `options` of strings or atoms, or-ed (SWI-cpp2-flags.h)."
function PlOptionsFlag_lookup_list(
    ld::PL_local_data{T}, o::PlOptionsFlag{FlagT}, options::term_t,
    throw_not_found::Bool=true
)::FlagT where {T, FlagT}
    tail = PlTerm_tail(ld, options)
    e = PlTerm_var(ld)
    flags = zero(FlagT)
    while PlTerm_tail_next(ld, tail, e)
        flags |= PlOptionsFlag_lookup(ld, o, e, throw_not_found)
    end
    PlCheckFail(PlTerm_unify_nil(ld, tail))
    return flags
end

# PORT: SWI-cpp2-flags.h lookup as PlOptionsFlag_lookup
"The bits of the one option `option`; an unknown one is a domain error, or 0 without `throw_not_found` (SWI-cpp2-flags.h)."
function PlOptionsFlag_lookup(
    ld::PL_local_data{T}, o::PlOptionsFlag{FlagT}, option::term_t,
    throw_not_found::Bool=true
)::FlagT where {T, FlagT}
    PlTerm_must_be_atom_or_string(ld, option)
    s = PlTerm_as_string(ld, option)
    for i in lastindex(o.str2flag_v_):-1:1                  # str2flag_.find(option.as_string())
        f = o.str2flag_v_[i]
        codeunits(f.first) == s && return f.second
    end
    throw_not_found && throw(PlDomainError(ld, o.domain_, option))
    return zero(FlagT)
end

# PORT: SWI-cpp2-flags.h as_string as PlOptionsFlag_as_string
"The names of the bits of `flags`, separated by commas; `???` stands for the bits without a name (SWI-cpp2-flags.h)."
function PlOptionsFlag_as_string(
    o::PlOptionsFlag{FlagT}, flags::FlagT
)::Vector{UInt8} where {FlagT}
    result = UInt8[]
    for f in o.str2flag_v_
        if (flags & f.second) == f.second
            append!(result, codeunits(","), codeunits(f.first))
            flags &= ~f.second
        end
    end
    flags != 0 && append!(result, codeunits(",???"))
    return isempty(result) ? result : result[2:end]
end
