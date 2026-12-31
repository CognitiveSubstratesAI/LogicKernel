# UPSTREAM: swipl-devel packages/xpce/src/rel/relation.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: relation.c createRelation
@pce function createRelation(r::Relation, from::PceAny, to::PceAny)::status
    return sendPCE(r, NAME_forwards, from, to)
end

# PORT: relation.c ignoreReleation
@pce function ignoreReleation(r::Relation, from::PceAny, to::PceAny)::status
    return SUCCEED
end

# ── class relation ──────────────────────────────────────────────────────────────────

# PORT: relation.c T_fromAobject_toAobject as T_fromAobject_toAobject_relation
const T_fromAobject_toAobject_relation = ["from=object", "to=object"]
# PORT: relation.c var_relation
const var_relation = nothing
# PORT: relation.c send_relation
const send_relation = senddecl[
    SM(
        NAME_backwards,
        2,
        T_fromAobject_toAobject_relation,
        ignoreReleation,
        NAME_constraint,
        "Called to update after a change of `to'"
    ),
    SM(
        NAME_create,
        2,
        T_fromAobject_toAobject_relation,
        createRelation,
        NAME_constraint,
        "Called to initiate the relation"
    ),
    SM(
        NAME_forwards,
        2,
        T_fromAobject_toAobject_relation,
        ignoreReleation,
        NAME_constraint,
        "Called to update after a change of `from'"
    )
]
# PORT: relation.c get_relation
const get_relation = nothing
# PORT: relation.c rc_relation
const rc_relation = nothing
# PORT: relation.c relation_decls
const relation_decls = @ClassDecl(
    var_relation, send_relation, get_relation, rc_relation, 0, nothing
)

# PORT: relation.c makeClassRelation
@pce function makeClassRelation(class::Class)::status
    return declareClass(class, relation_decls)
end
