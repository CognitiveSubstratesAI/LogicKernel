# UPSTREAM: swipl-devel packages/sgml/xmlns.h @ 8161f403ecdb
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2011, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13SG1 (packages/sgml/xmlns.h): one name space binding. It comes before parser_h.jl, whose environment and
# parser records point at it; the functions of xmlns.c are in xmlns.jl.

# PORT: xmlns.h _xmlns as xmlns
"A name space binding (xmlns.h `xmlns`)."
mutable struct xmlns
    name::Union{Nothing, dtd_symbol}        # Prefix of the NS
    url::Union{Nothing, dtd_symbol}         # pointed-to URL
    next::Union{Nothing, xmlns}             # next name
    xmlns() = new(nothing, nothing, nothing)
end
