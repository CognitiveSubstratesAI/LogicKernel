# UPSTREAM: swipl-devel packages/xpce/src/evt/recogniser.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: recogniser.c initialiseRecogniser
@pce function initialiseRecogniser(r::Recogniser)::status
    @assign r active ON

    return SUCCEED
end

# PORT: recogniser.c eventRecogniser
@pce function eventRecogniser(r::Recogniser, ev::EventObj)::status
    return FAIL
end

# ── class declaration ─────────────────────────────────

# PORT: recogniser.c var_recogniser
const var_recogniser = vardecl[
    IV(NAME_active, "bool", IV_BOTH, NAME_status, "Ignore events when @off"),
]

# PORT: recogniser.c send_recogniser
const send_recogniser = senddecl[
    SM(NAME_initialise, 0, nothing, initialiseRecogniser, DEFAULT, "Create new recogniser"),
    SM(NAME_event, 1, "event", eventRecogniser, NAME_event, "Process an event (fails)")
]

# PORT: recogniser.c get_recogniser
const get_recogniser = nothing

# PORT: recogniser.c rc_recogniser
const rc_recogniser = nothing

# PORT: recogniser.c recogniser_decls
const recogniser_decls = ClassDecl(
    var_recogniser, send_recogniser, get_recogniser, rc_recogniser, ARGC_INHERIT, nothing
)

# PORT: recogniser.c makeClassRecogniser
@pce function makeClassRecogniser(class::Class)::status
    return declareClass(class, recogniser_decls)
end
