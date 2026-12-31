# UPSTREAM: swipl-devel packages/xpce/src/rel/hyper.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: hyper.c initialiseHyper
@pce function initialiseHyper(
    h::Hyper, from::PceAny, to::PceAny, fname::Name, bname::Name
)::status
    av = Vector{PceAny}(nothing, 2)

    initialiseProgramObject(h)

    isDefault(fname) && (fname = NAME_hypered)
    isDefault(bname) && (bname = fname)

    @assign h from from
    @assign h to to
    @assign h forward_name fname
    @assign h backward_name bname

    av[1] = h
    av[2] = to
    @TRY sendv(from, NAME_attachHyper, 2, av)
    av[2] = from
    return sendv(to, NAME_attachHyper, 2, av)
end

# PORT: hyper.c unlinkHyper
@pce function unlinkHyper(h::Hyper)::status
    if !onFlag(h.to, F_FREED | F_FREEING)
        sendv(h.to, NAME_deleteHyper, 1, PceAny[h])
    end
    if !onFlag(h.from, F_FREED | F_FREEING)
        sendv(h.from, NAME_deleteHyper, 1, PceAny[h])
    end

    return SUCCEED
end

# PORT: hyper.c unlinkFromHyper
@pce function unlinkFromHyper(h::Hyper)::status
    return freeObject(h)
end

# PORT: hyper.c unlinkToHyper
@pce function unlinkToHyper(h::Hyper)::status
    return freeObject(h)
end

# ── load/save ───────────────────────────────────────────────────────────────────────

# PORT: hyper.c SaveRelationHyper
@pce function SaveRelationHyper(h::Hyper, f::FileObj)::status
    if isSavedObject(h.from) !== nothing && isSavedObject(h.to) !== nothing
        storeCharFile(f, 's')
        return storeObject(h, f)
    end

    return SUCCEED
end

# PORT: hyper.c loadHyper
@pce function loadHyper(h::Hyper, fd::IOSTREAM, def::ClassDef)::status
    @TRY loadSlotsObject(h, fd, def)
    if GD.restoreVersion >= 13
        attachHyperObject(h.from, h, h.to)
        attachHyperObject(h.to, h, h.from)
    end
    return SUCCEED
end

# ── class hyper ─────────────────────────────────────────────────────────────────────

# PORT: hyper.c T_initialise as T_initialise_hyper
const T_initialise_hyper = ["from=object", "to=object", "forward=[name]", "backward=[name]"]
# PORT: hyper.c var_hyper
const var_hyper = vardecl[
    IV(NAME_from, "object", IV_GET, NAME_client, "From side of hyper link"),
    IV(NAME_to, "object", IV_GET, NAME_client, "To side of hyper link"),
    IV(NAME_forwardName, "name", IV_BOTH, NAME_name, "Name as visible from <-from"),
    IV(NAME_backwardName, "name", IV_BOTH, NAME_name, "Name as visible from <-to")
]
# PORT: hyper.c send_hyper
const send_hyper = senddecl[
    SM(
        NAME_initialise,
        4,
        T_initialise_hyper,
        initialiseHyper,
        DEFAULT,
        "Create named link between objects"
    ),
    SM(NAME_unlink, 0, nothing, unlinkHyper, DEFAULT, "Unlink hyper from objects"),
    SM(
        NAME_SaveRelation,
        1,
        "file",
        SaveRelationHyper,
        NAME_file,
        "Consider saving relation (->save_in_file)"
    ),
    SM(
        NAME_unlinkFrom,
        0,
        nothing,
        unlinkFromHyper,
        NAME_internal,
        "<-from side is being unlinked"
    ),
    SM(
        NAME_unlinkTo,
        0,
        nothing,
        unlinkToHyper,
        NAME_internal,
        "<-to side is being unlinked"
    )
]
# PORT: hyper.c get_hyper
const get_hyper = nothing
# PORT: hyper.c rc_hyper
const rc_hyper = nothing
# PORT: hyper.c hyper_termnames
const hyper_termnames = [NAME_from, NAME_to, NAME_forwardName, NAME_backwardName]
# PORT: hyper.c hyper_decls
const hyper_decls = @ClassDecl(
    var_hyper, send_hyper, get_hyper, rc_hyper, 4, hyper_termnames
)

# PORT: hyper.c makeClassHyper
@pce function makeClassHyper(class::Class)::status
    declareClass(class, hyper_decls)

    setLoadStoreFunctionClass(class, SendFunc(loadHyper), SendFunc(storeSlotsObject))

    return SUCCEED
end

# ── chain_hyper ─────────────────────────────────────────────────────────────────────

# PORT: hyper.c unlinkFromChainHyper
@pce function unlinkFromChainHyper(h::Hyper)::status
    if isObject(h.to) && !isFreeingObj(h.to)
        if hasSendMethodObject(h.to, NAME_destroy)
            sendPCE(h.to, NAME_destroy)
        else
            freeObject(h.to)
        end
    end
    return freeObject(h)
end

# PORT: hyper.c unlinkToChainHyper
@pce function unlinkToChainHyper(h::Hyper)::status
    if isObject(h.from) && !isFreeingObj(h.from)
        if hasSendMethodObject(h.from, NAME_destroy)
            sendPCE(h.from, NAME_destroy)
        else
            freeObject(h.from)
        end
    end
    return freeObject(h)
end

# ── class chain_hyper ───────────────────────────────────────────────────────────────

# PORT: hyper.c var_chain_hyper
const var_chain_hyper = nothing
# PORT: hyper.c send_chain_hyper
const send_chain_hyper = senddecl[
    SM(NAME_unlinkFrom, 0, nothing, unlinkFromChainHyper, NAME_internal, "->free <-to"),
    SM(NAME_unlinkTo, 0, nothing, unlinkToChainHyper, NAME_internal, "->free <-from")
]
# PORT: hyper.c get_chain_hyper
const get_chain_hyper = nothing
# PORT: hyper.c rc_chain_hyper
const rc_chain_hyper = nothing
# PORT: hyper.c chain_hyper_decls
const chain_hyper_decls = @ClassDecl(
    var_chain_hyper, send_chain_hyper, get_chain_hyper, rc_chain_hyper, 0, nothing
)

# PORT: hyper.c makeClassChainHyper
@pce function makeClassChainHyper(class::Class)::status
    return declareClass(class, chain_hyper_decls)
end
