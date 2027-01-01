# UPSTREAM: swipl-devel packages/xpce/src/adt/tuple.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class tuple: two objects.

# PORT: tuple.c initialiseTuple
@pce function initialiseTuple(t::PceTuple, first::PceAny, second::PceAny)::status
    @assign t first first
    @assign t second second

    return SUCCEED
end

#		 *******************************
#		 *	 CLASS DECLARATION     *
#		 *******************************

# PORT: tuple.c T_initialise as T_initialise_tuple
const T_initialise_tuple = String["first=any", "second=any"]

# PORT: tuple.c var_tuple
const var_tuple = vardecl[
    IV(NAME_first, "any", IV_BOTH,
        NAME_storage, "First of the tuple"),
    IV(NAME_second, "any", IV_BOTH,
        NAME_storage, "Second of the tuple")
]

# PORT: tuple.c send_tuple
const send_tuple = senddecl[
    SM(NAME_initialise, 2, T_initialise_tuple, initialiseTuple,
    DEFAULT, "Create tuple from first and second")
]

# PORT: tuple.c get_tuple
const get_tuple = nothing

# PORT: tuple.c rc_tuple
const rc_tuple = nothing

# PORT: tuple.c tuple_termnames
const tuple_termnames = Name[NAME_first, NAME_second]

# PORT: tuple.c tuple_decls
const tuple_decls = @ClassDecl var_tuple send_tuple get_tuple rc_tuple 2 tuple_termnames

# PORT: tuple.c makeClassTuple
@pce function makeClassTuple(class::Class)::status
    return declareClass(class, tuple_decls)
end
