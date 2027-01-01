# UPSTREAM: swipl-devel packages/xpce/src/win/application.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1996-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

"The static variable of application.c, `TheApplications`."
mutable struct application_state
    TheApplications::Union{Nothing, Chain}
end
const S_application = application_state(nothing)

# PORT: application.c initialiseApplication
@pce function initialiseApplication(app::Application, name::Name)::status
    @assign app name name
    @assign app members newObject(GD.ClassChain)
    @assign app kind NAME_user
    @assign app modal newObject(GD.ClassChain)

    obtainClassVariablesObject(app)
    appendChain(S_application.TheApplications, app)

    return SUCCEED
end

# PORT: application.c unlinkApplication
@pce function unlinkApplication(app::Application)::status
    if notNil(app.members)
        @for_chain app.members fr sendPCE(fr, NAME_destroy)
    end

    deleteChain(S_application.TheApplications, app)

    return SUCCEED
end

# PORT: application.c leaderApplication
@pce function leaderApplication(app::Application, leader::FrameObj)::status
    if app.leader != leader
        notNil(app.leader) && sendPCE(app, NAME_delete, app.leader)

        notNil(leader.application) && sendPCE(leader.application, NAME_delete, leader)

        @assign app leader leader
        @assign leader application app
    end

    return SUCCEED
end

# PORT: application.c appendApplication
@pce function appendApplication(app::Application, fr::FrameObj)::status
    if fr.application != app
        notNil(fr.application) && sendPCE(fr.application, NAME_delete, fr)
        @assign fr application app
        appendChain(app.members, fr)
        fr.modal == NAME_application && sendPCE(app, NAME_modal, fr)
    end

    return SUCCEED
end

# PORT: application.c deleteApplication
@pce function deleteApplication(app::Application, fr::FrameObj)::status
    onFlag(app, F_FREED | F_FREEING) && return SUCCEED

    if fr.application == app
        deleteChain(app.members, fr)
        @assign fr application NIL
        deleteChain(app.modal, fr)
        if app.leader == fr
            @assign app leader NIL
        end

        return SUCCEED
    end

    return FAIL
end

# PORT: application.c firstApplication
@pce function firstApplication(app::Application, fr::FrameObj)::status
    if fr.application == app
        addCodeReference(fr)
        deleteChain(app.members, fr)
        prependChain(app.members, fr)
        delCodeReference(fr)
        return SUCCEED
    end

    return FAIL
end

# PORT: application.c getMemberApplication
@pce function getMemberApplication(app::Application, name::Name)::Union{Nothing, FrameObj}
    local cell

    @for_cell cell app.members begin
        fr = FrameObj(cell.value)

        fr.name == name && return fr
    end

    return nothing
end

# PORT: application.c getContainsApplication
@pce function getContainsApplication(app::Application)::Chain
    return app.members
end

# PORT: application.c resetApplication
@pce function resetApplication(app::Application)::status
    @assign app modal NIL

    return SUCCEED
end

# PORT: application.c resetApplications
@pce function resetApplications()::Nothing
    if S_application.TheApplications !== nothing
        @for_chain S_application.TheApplications app sendPCE(app, NAME_reset)
    end
end

# PORT: application.c modalApplication
@pce function modalApplication(app::Application, fr::FrameObj)::status
    if notNil(fr)
        if fr.application != app
            @TRY sendPCE(fr, NAME_application, app)
        end

        prependChain(app.modal, fr)
    end

    return SUCCEED
end

# PORT: application.c getModalApplication
@pce function getModalApplication(app::Application)::Union{Nothing, FrameObj}
    instanceOfObject(app.modal, GD.ClassChain) && return getHeadChain(app.modal)

    return nothing
end

# CLASS DECLARATION

# Instance Variables

# PORT: application.c var_application
const var_application = vardecl[
    IV(NAME_name, "name", IV_BOTH, NAME_name, "Identifier name of the application"),
    SV(
        NAME_leader, "frame*", IV_GET | IV_STORE, leaderApplication,
        NAME_organisation, "Leading frame of the application"
    ),
    IV(NAME_members, "chain", IV_GET, NAME_organisation, "Chain holding member frames"),
    IV(
        NAME_kind, "{user,service}", IV_BOTH,
        NAME_debugging, "If service, events cannot be debugged"
    ),
    IV(NAME_modal, "chain", IV_NONE, NAME_event, "Frame for modal operation")
]

# Send Methods

# PORT: application.c send_application
const send_application = senddecl[
    SM(
        NAME_initialise, 1, "name", initialiseApplication,
        DEFAULT, "Create named application"
    ),
    SM(
        NAME_unlink, 0, nothing, unlinkApplication,
        DEFAULT, "->destroy frames and remove from @applications"
    ),
    SM(
        NAME_append, 1, "frame", appendApplication,
        NAME_organisation, "Add frame to the application"
    ),
    SM(
        NAME_delete, 1, "frame", deleteApplication,
        NAME_organisation, "Remove frame from the application"
    ),
    SM(
        NAME_first, 1, "frame", firstApplication,
        NAME_organisation, "Move frame to be the first in <-members"
    ),
    SM(NAME_reset, 0, nothing, resetApplication, DEFAULT, "Reset <-modal to @nil"),
    SM(
        NAME_modal, 1, "frame", modalApplication,
        NAME_event, "Make frame modal to application"
    )
]

# Get Methods

# PORT: application.c get_application
const get_application = getdecl[
    GM(
        NAME_member, 1, "frame", "name", getMemberApplication,
        NAME_organisation, "Member frame with given name"
    ),
    GM(
        NAME_contains, 0, "chain", nothing, getContainsApplication,
        NAME_organisation, "Chain with frames I manage"
    ),
    GM(
        NAME_modal, 0, "frame", nothing, getModalApplication,
        NAME_event, "Frame that is modal to the application"
    )
]

# PORT: application.c rc_application
const rc_application = nothing

# Class Declaration

# PORT: application.c application_termnames
const application_termnames = [NAME_name]

# PORT: application.c application_decls
const application_decls = ClassDecl(
    var_application, send_application, get_application, rc_application,
    1, application_termnames
)


# PORT: application.c makeClassApplication
@pce function makeClassApplication(class::Class)::status
    declareClass(class, application_decls)

    S_application.TheApplications = globalObject(NAME_applications, GD.ClassChain)

    return SUCCEED
end
