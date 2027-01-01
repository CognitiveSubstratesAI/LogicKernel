# UPSTREAM: swipl-devel packages/xpce/src/msg/quote.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: quote.c initialiseQuoteFunction
@pce function initialiseQuoteFunction(q::QuoteFunction, f::PceFunction)::status
    @assign q var"function" f

    return SUCCEED
end

# ── class quote_function ────────────────────────────────────────────────────────────

# PORT: quote.c var_quoteFunction
const var_quoteFunction = vardecl[
    IV(NAME_function, "function", IV_BOTH, NAME_storage, "Quoted function"),
]
# PORT: quote.c send_quoteFunction
const send_quoteFunction = senddecl[
    SM(
    NAME_initialise,
    1,
    "function=function",
    initialiseQuoteFunction,
    DEFAULT,
    "Initialise"
),
]
# PORT: quote.c get_quoteFunction
const get_quoteFunction = nothing
# PORT: quote.c rc_quoteFunction
const rc_quoteFunction = nothing
# PORT: quote.c quoteFunction_termnames
const quoteFunction_termnames = [NAME_function]
# PORT: quote.c quoteFunction_decls
const quoteFunction_decls = @ClassDecl(
    var_quoteFunction,
    send_quoteFunction,
    get_quoteFunction,
    rc_quoteFunction,
    1,
    quoteFunction_termnames
)

# PORT: quote.c makeClassQuoteFunction
@pce function makeClassQuoteFunction(class::Class)::status
    declareClass(class, quoteFunction_decls)

    delegateClass(class, NAME_function)
    return SUCCEED
end
