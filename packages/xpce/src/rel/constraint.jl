# UPSTREAM: swipl-devel packages/xpce/src/rel/constraint.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# NOTE (Jan Wielemaker, 16/11/90):
#
# Using this implementation technique we cannot handle constraints with the same from and to. The problem is that we do not
# know which whether the constraint is to be executed forwards or backards. Consider the following calls:
#
#     ?- new(@b, box(40,50)),
#        new(@c, constraint(@b, @b, identity(width, height))).
#
# to construct a square.
#
# We now hope that sending ->width will also update ->height; and sending ->height will update ->width. To realise this, the
# constraint must know whether to invoke the relation with direction forwards or backwards. In this case the constraint would
# have to monitor the changes to the object resulting from sending the original message and analyse the relation. Constraints
# are not supposed to know about their relation and thus cannot perform this task. Furthermore, what do we do after the user
# sends
#
#     ?- send(@b, size, size(30, 60)).
#
# Turn it into a square of 30x30 or 60x60?

# PORT: constraint.c initialiseConstraint
@pce function initialiseConstraint(
    c::Constraint, from::PceAny, to::PceAny, relation::Relation, only::Name
)::status
    from == to && return errorPce(c, NAME_cannotConstraintSelf)

    @assign c from from
    @assign c to to
    @assign c relation relation

    lock = if isDefault(only)
        NAME_none
    elseif equalName(only, NAME_forwards)
        NAME_backwards
    else
        NAME_forwards
    end

    @assign c locked lock

    constraintObject(from, c)
    constraintObject(to, c)

    forwardCreateConstraint(c)

    return SUCCEED
end

# PORT: constraint.c unlinkConstraint
@pce function unlinkConstraint(c::Constraint)::status
    toConstraint(c, NIL)
    fromConstraint(c, NIL)

    return SUCCEED
end

# PORT: constraint.c lockConstraint
@pce function lockConstraint(c::Constraint, obj::PceAny)::status
    if c.locked == NAME_none
        @assign c locked obj == c.from ? NAME_back : NAME_front
        return SUCCEED
    end

    return FAIL
end

# PORT: constraint.c unlockConstraint
@pce function unlockConstraint(c::Constraint, obj::PceAny)::status
    if c.locked == (obj == c.from ? NAME_back : NAME_front)
        @assign c locked NAME_none
    end
    return SUCCEED
end

# PORT: constraint.c relationConstraint
@pce function relationConstraint(c::Constraint, relation::Relation)::status
    c.relation == relation && return SUCCEED

    @assign c relation relation
    forwardCreateConstraint(c)

    return SUCCEED
end

# PORT: constraint.c forwardCreateConstraint
@pce function forwardCreateConstraint(c::Constraint)::status
    if notNil(c.from) && notNil(c.to)
        updateConstraintsObject(c.from)
    end

    return SUCCEED
end

# PORT: constraint.c executeConstraint
@pce function executeConstraint(c::Constraint, obj::PceAny)::status
    (isNil(c.from) || isNil(c.to)) && return FAIL

    if obj == c.from &&
        (equalName(c.locked, NAME_forwards) || equalName(c.locked, NAME_front))
        return FAIL
    end
    if obj == c.to &&
        (equalName(c.locked, NAME_backwards) || equalName(c.locked, NAME_back))
        return FAIL
    end

    return sendPCE(
        c.relation, obj == c.from ? NAME_forwards : NAME_backwards, c.from, c.to
    )
end

# PORT: constraint.c fromConstraint
@pce function fromConstraint(c::Constraint, obj::PceAny)::status
    old_from::PceAny = c.from

    old_from == obj && return SUCCEED

    @assign c from obj
    deleteConstraintObject(old_from, c)
    isNil(obj) && return SUCCEED

    constraintObject(c.from, c)
    forwardCreateConstraint(c)

    return SUCCEED
end

# PORT: constraint.c toConstraint
@pce function toConstraint(c::Constraint, obj::PceAny)::status
    old_to::PceAny = c.to

    old_to == obj && return SUCCEED

    @assign c to obj
    notNil(old_to) && deleteConstraintObject(old_to, c)
    isNil(obj) && return SUCCEED

    constraintObject(c.to, c)
    forwardCreateConstraint(c)

    return SUCCEED
end

# ── class constraint ────────────────────────────────────────────────────────────────

# PORT: constraint.c T_initialise as T_initialise_constraint
const T_initialise_constraint = [
    "from=object", "to=object", "relation=relation", "propagate=[{forwards,backwards}]"
]
# PORT: constraint.c var_constraint
const var_constraint = vardecl[
    SV(
        NAME_from,
        "object",
        IV_GET | IV_STORE,
        fromConstraint,
        NAME_client,
        "`From' side of the constraint"
    ),
    SV(
        NAME_to,
        "object",
        IV_GET | IV_STORE,
        toConstraint,
        NAME_client,
        "`To' side of the constraint"
    ),
    SV(
        NAME_relation,
        "relation",
        IV_GET | IV_STORE,
        relationConstraint,
        NAME_relation,
        "Relation that describes the constraint"
    ),
    IV(
        NAME_locked,
        "{none,forwards,front,backwards,back}",
        IV_NONE,
        NAME_internal,
        "Avoid looping of propagation"
    )
]
# PORT: constraint.c send_constraint
const send_constraint = senddecl[
    SM(
        NAME_initialise,
        4,
        T_initialise_constraint,
        initialiseConstraint,
        DEFAULT,
        "Create from objects, relation and direction"
    ),
    SM(
        NAME_unlink,
        0,
        nothing,
        unlinkConstraint,
        DEFAULT,
        "Remove from to- and from-object"
    )
]
# PORT: constraint.c get_constraint
const get_constraint = nothing
# PORT: constraint.c rc_constraint
const rc_constraint = nothing
# PORT: constraint.c constraint_termnames
const constraint_termnames = [NAME_from, NAME_to, NAME_relation, NAME_locked]
# PORT: constraint.c constraint_decls
const constraint_decls = @ClassDecl(
    var_constraint, send_constraint, get_constraint, rc_constraint, 3, constraint_termnames
)

# PORT: constraint.c makeClassConstraint
@pce function makeClassConstraint(class::Class)::status
    declareClass(class, constraint_decls)

    cloneStyleClass(class, NAME_relation)

    return SUCCEED
end
