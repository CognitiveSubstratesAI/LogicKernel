# UPSTREAM: swipl-devel packages/xpce/src/gra/visual.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: visual.c containedInVisual
@pce function containedInVisual(v::VisualObj, super::VisualObj)::status
    x::PceAny = v
    while x !== nothing && notNil(x)
        x == super && return SUCCEED
        x = getPCE(x, NAME_containedIn)
    end

    return FAIL
end

# PORT: visual.c getContainedInVisual
@pce function getContainedInVisual(v::VisualObj)::Union{Nothing, VisualObj}
    return nothing
end

# PORT: visual.c getContainsVisual
@pce function getContainsVisual(v::VisualObj)::Union{Nothing, Chain}
    return nothing
end

# PORT: visual.c getContainerVisual
@pce function getContainerVisual(v::VisualObj, cond::PceAny)::Union{Nothing, VisualObj}
    x::PceAny = v
    while x !== nothing
        instanceOfObject(cond, GD.ClassClass) &&
            instanceOfObject(x, cond) &&
            return x
        instanceOfObject(cond, GD.ClassCode) &&
            forwardCodev(cond, 1, PceAny[x]) &&
            return x

        x = getv(x, NAME_containedIn, 0, PceAny[])
    end

    return nothing
end

# PORT: visual.c visual_matches
@pce function visual_matches(v::VisualObj, cond::PceAny)::Bool
    instanceOfObject(cond, GD.ClassClass) && return instanceOfObject(v, cond)

    return forwardCodev(cond, 1, PceAny[v])
end

# PORT: visual.c getContainedVisual
"""
    getContainedVisual(v, cond, recursive)

The counterpart of `<-container`: the first visual below v that satisfies cond. If recursive is `@off`, only the direct
members of v (`<-contains`) are considered. Otherwise the consists-of tree below v (v included) is searched breadth-first,
so the match closest to v is found first.
"""
@pce function getContainedVisual(
    v::VisualObj, cond::PceAny, recursive::BoolObj
)::Union{Nothing, VisualObj}
    rval::PceAny = nothing

    if isOff(recursive)
        subs = getv(v, NAME_contains, 0, PceAny[])
        if subs !== nothing
            @for_cell cell_ Chain(subs) begin
                if visual_matches(cell_.value, cond)
                    rval = cell_.value
                    break
                end
            end
            doneObject(subs)
        end
    else
        agenda::Chain = newObject(GD.ClassChain, v)

        while (x = getDeleteHeadChain(agenda)) !== nothing
            if visual_matches(x, cond)
                rval = x
                break
            end
            subs = getv(x, NAME_contains, 0, PceAny[])
            if subs !== nothing
                @for_cell cell_ Chain(subs) begin
                    appendChain(agenda, cell_.value)
                end
                doneObject(subs)
            end
        end

        doneObject(agenda)
    end

    return rval
end

# PORT: visual.c getMasterVisual
@pce function getMasterVisual(v::VisualObj)::Union{Nothing, VisualObj}
    return v
end

# PORT: visual.c resetVisual
@pce function resetVisual(v::VisualObj)::status
    ch = getPCE(v, NAME_contains)

    if ch !== nothing
        @for_cell cell_ Chain(ch) begin
            sendPCE(cell_.value, NAME_reset)
        end

        doneObject(ch)
    end

    return SUCCEED
end

# PORT: visual.c collectSubsVisual
@pce function collectSubsVisual(v::VisualObj, ch::Chain, root::Bool)::Nothing
    if root || !onFlag(v, F_PROTECTED | F_LOCKED | F_FREED | F_FREEING)
        subs = getv(v, NAME_contains, 0, PceAny[])

        appendChain(ch, v)
        if subs !== nothing
            @for_cell cell_ Chain(subs) begin
                collectSubsVisual(cell_.value, ch, false)
            end
        end
    end
end

# PORT: visual.c destroyVisual
@pce function destroyVisual(v::VisualObj)::status
    if !onFlag(v, F_PROTECTED | F_FREED)
        subs::Chain = newObject(GD.ClassChain)

        collectSubsVisual(v, subs, true)
        @for_chain subs sub begin
            @DEBUG NAME_destroy Cprintf("%s ->free\n", pp(sub))
            sendv(sub, NAME_free, 0, PceAny[])
        end
        freeObject(subs)

        return SUCCEED
    end

    return FAIL
end

# PORT: visual.c getFrameVisual
@pce function getFrameVisual(v::VisualObj)::Union{Nothing, FrameObj}
    x::PceAny = v
    while true
        instanceOfObject(x, GD.ClassFrame) && return x
        instanceOfObject(x, GD.ClassVisual) || return nothing
        (x = getPCE(x, NAME_containedIn)) !== nothing || return nothing
    end
end

# PORT: visual.c getReportToVisual
@pce function getReportToVisual(v::VisualObj)::PceAny
    return getv(v, NAME_containedIn, 0, PceAny[])
end

# PORT: visual.c reportVisual
@pce function reportVisual(
    v::VisualObj, kind::Name, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    rval = FAIL

    super = getv(v, NAME_reportTo, 0, PceAny[])
    if super !== nothing
        av = Vector{PceAny}(undef, argc + 2)

        av[1] = kind
        av[2] = fmt
        copyArgs(argc, argv, @view av[3:end])

        rv::PceAny = getValueVar(GD.REPORTEE)
        if isNil(rv)
            visited = answerObject(GD.ClassChain, v)

            @withLocalVars begin
                assignVar(GD.REPORTEE, visited, NAME_local)
                rval = sendv(super, NAME_report, argc + 2, av)
            end

            doneObject(visited)
        else
            @pceassert instanceOfObject(rv, GD.ClassChain)
            appendChain(rv, v)
            rval = sendv(super, NAME_report, argc + 2, av)
        end
    end

    return rval
end

# PORT: visual.c alertReporteeVisual
@pce function alertReporteeVisual(v::PceAny)::status
    rv::PceAny = getValueVar(GD.REPORTEE)
    obj::PceAny = (isNil(rv) ? v : getHeadChain(rv))

    while obj !== nothing && !isNil(obj) && !hasSendMethodObject(obj, NAME_alert)
        obj = getv(obj, NAME_containedIn, 0, PceAny[])
    end

    obj !== nothing && !isNil(obj) && sendPCE(obj, NAME_alert)

    return SUCCEED
end

# ── class declaration ──────────────────────────────────────────────────────────────────────────────────────

# PORT: visual.c var_visual
const var_visual = nothing

# PORT: visual.c send_visual
const send_visual = senddecl[
    SM(NAME_reset, 0, nothing, resetVisual,
        NAME_abort, "Send a ->reset to all contained objects"),
    SM(NAME_destroy, 0, nothing, destroyVisual,
        NAME_oms, "Destroy consists-of tree of visual objects"),
    SM(NAME_containedIn, 1, "visual", containedInVisual,
        NAME_organisation, "Test if I'm contained in argument"),
    SM(NAME_report, 3, T_report, reportVisual,
        NAME_report, "Report message (send to <-contained_in)")
]

# PORT: visual.c T_contained as T_contained_visual
const T_contained_visual = ["condition=class|code", "recursive=[bool]"]

# PORT: visual.c get_visual
const get_visual = getdecl[
    GM(NAME_master, 0, "visual", nothing, getMasterVisual,
        NAME_event, "Principal visual I'm part of (self)"),
    GM(NAME_containedIn, 0, "visual", nothing, getContainedInVisual,
        NAME_organisation, "Visual I'm contained in (parent)"),
    GM(NAME_container, 1, "condition=visual", "class|code", getContainerVisual,
        NAME_organisation, "Innermost visual that satisfies condition"),
    GM(NAME_contains, 0, "chain", nothing, getContainsVisual,
        NAME_organisation, "Chain with visuals I manage"),
    GM(NAME_contained, 2, "member=visual", T_contained_visual, getContainedVisual,
        NAME_organisation, "First visual I contain that satisfies condition"),
    GM(NAME_frame, 0, "frame", nothing, getFrameVisual,
        NAME_organisation, "Frame I'm part of (if present)"),
    GM(NAME_reportTo, 0, "visual", nothing, getReportToVisual,
        NAME_report, "Object for ->report (equivalent to <-contained_in")
]

# PORT: visual.c rc_visual
const rc_visual = nothing

# PORT: visual.c visual_decls
const visual_decls = ClassDecl(
    var_visual, send_visual, get_visual, rc_visual, 0, nothing
)

# PORT: visual.c makeClassVisual
@pce function makeClassVisual(class::Class)::status
    return declareClass(class, visual_decls)
end
