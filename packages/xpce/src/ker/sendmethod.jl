# UPSTREAM: swipl-devel packages/xpce/src/ker/sendmethod.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Class send_method: a method that only succeeds or fails.

# PORT: sendmethod.c createSendMethod
@pce function createSendMethod(
    name::Name, types::PceVector, doc::StringObj, action::SendFunc
)::SendMethod
    m = SendMethod(alloc(structsize(SendMethod)))

    initHeaderObj(m, GD.ClassSendMethod)
    createMethod(PceMethod(m), name, types, doc, action)

    return m
end

# ── class declaration ───────────────────────────────────────────────────────────────────

# PORT: sendmethod.c T_send as T_send_sendmethod
const T_send_sendmethod = String["receiver=object", "argument=unchecked ..."]

# PORT: sendmethod.c var_sendMethod
const var_sendMethod = nothing

# PORT: sendmethod.c send_sendMethod
const send_sendMethod = senddecl[SM(
    NAME_send,
    2,
    T_send_sendmethod,
    @later(sendSendMethod),
    NAME_execute,
    "Invoke send method on object"
)]

# PORT: sendmethod.c get_sendMethod
const get_sendMethod = nothing

# PORT: sendmethod.c rc_sendMethod
const rc_sendMethod = nothing

# PORT: sendmethod.c sendMethod_decls
const sendMethod_decls = ClassDecl(
    var_sendMethod, send_sendMethod, get_sendMethod, rc_sendMethod, ARGC_INHERIT, nothing
)

# PORT: sendmethod.c makeClassSendMethod
@pce function makeClassSendMethod(class::Class)::status
    declareClass(class, sendMethod_decls)
    # fix up bootClass stuff
    @assign class initialise_method getSendMethodClass(GD.ClassMethod, NAME_initialise)

    return SUCCEED
end
