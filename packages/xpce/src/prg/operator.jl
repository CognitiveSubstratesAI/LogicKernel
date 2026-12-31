# UPSTREAM: swipl-devel packages/xpce/src/prg/operator.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: operator.c initialiseOperator
@pce function initialiseOperator(
    o::Operator, name::Name, priority::PceInt, kind::Name
)::status
    @assign o name name
    @assign o priority priority

    return kindOperator(o, kind)
end

# PORT: operator.c kindOperator
@pce function kindOperator(o::Operator, kind::Name)::status
    p = valInt(o.priority)

    if kind == NAME_xf
        lp = p - 1
        rp = 0
    elseif kind == NAME_yf
        lp = p
        rp = 0
    elseif kind == NAME_fx
        lp = 0
        rp = p - 1
    elseif kind == NAME_fy
        lp = 0
        rp = p
    elseif kind == NAME_xfx
        lp = rp = p - 1
    elseif kind == NAME_xfy
        lp = p - 1
        rp = p
    else                                        # if ( kind == NAME_yfx )
        lp = p
        rp = p - 1
    end

    @assign o left_priority toInt(lp)
    @assign o right_priority toInt(rp)

    return SUCCEED
end

# PORT: operator.c getKindOperator
@pce function getKindOperator(o::Operator)::Name
    lp = o.left_priority
    rp = o.right_priority
    p = o.priority

    lp == ZERO && return rp == p ? NAME_fy : NAME_fx
    rp == ZERO && return lp == p ? NAME_yf : NAME_xf
    if rp == p
        return NAME_xfy
    else
        return lp == p ? NAME_yfx : NAME_xfx
    end
end

# ── class operator ──────────────────────────────────────────────────────────────────

# PORT: operator.c T_initialise as T_initialise_operator
const T_initialise_operator = [
    "name=name", "priority=0..1200", "kind={xf,yf,xfx,xfy,yfx,fy,fx}"
]
# PORT: operator.c var_operator
const var_operator = vardecl[
    IV(NAME_name, "name", IV_GET, NAME_name, "Name of the operator"),
    IV(NAME_priority, "int", IV_GET, NAME_internal, "Priority of the operator"),
    IV(
        NAME_leftPriority, "int", IV_GET, NAME_internal, "Max priority of left-hand operant"
    ),
    IV(
        NAME_rightPriority,
        "int",
        IV_GET,
        NAME_internal,
        "Max priority of right-hand operant"
    )
]
# PORT: operator.c send_operator
const send_operator = senddecl[
    SM(
        NAME_initialise, 3, T_initialise_operator, initialiseOperator, DEFAULT, "Initialise"
    ),
    SM(
        NAME_kind,
        1,
        "kind={xf,yf,xfx,xfy,yfx,fy,fx}",
        kindOperator,
        NAME_syntax,
        "Define associativity of the operator"
    )
]
# PORT: operator.c get_operator
const get_operator = getdecl[
    GM(
    NAME_kind,
    0,
    "kind={xf,yf,xfx,xfy,yfx,fy,fx}",
    nothing,
    getKindOperator,
    NAME_syntax,
    "associativity of the operator"
),
]
# PORT: operator.c rc_operator
const rc_operator = nothing
# PORT: operator.c operator_termnames
const operator_termnames = [NAME_name, NAME_priority, NAME_kind]
# PORT: operator.c operator_decls
const operator_decls = @ClassDecl(
    var_operator, send_operator, get_operator, rc_operator, 3, operator_termnames
)

# PORT: operator.c makeClassOperator
@pce function makeClassOperator(class::Class)::status
    return declareClass(class, operator_decls)
end
