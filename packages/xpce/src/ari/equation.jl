# UPSTREAM: swipl-devel packages/xpce/src/ari/equation.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: equation.c initialiseBinaryCondition
@pce function initialiseBinaryCondition(c::BinaryCondition, l::PceAny, r::PceAny)::status
    initialiseCode(c)
    @assign c left l
    @assign c right r

    return SUCCEED
end

# ── class binary_condition ──────────────────────────────────────────────────────────

# PORT: equation.c T_initialise as T_initialise_equation
const T_initialise_equation = ["left=expression", "right=expression"]
# PORT: equation.c var_binaryCondition
const var_binaryCondition = vardecl[
    IV(
        NAME_left,
        "expression",
        IV_BOTH,
        NAME_operant,
        "Left-hand side of conditional expression"
    ),
    IV(
        NAME_right,
        "expression",
        IV_BOTH,
        NAME_operant,
        "Right-hand side of conditional expression"
    )
]
# PORT: equation.c send_binaryCondition
const send_binaryCondition = senddecl[
    SM(
    NAME_initialise,
    2,
    T_initialise_equation,
    initialiseBinaryCondition,
    DEFAULT,
    "Initialise from 2 expressions"
),
]
# PORT: equation.c get_binaryCondition
const get_binaryCondition = nothing
# PORT: equation.c rc_binaryCondition
const rc_binaryCondition = nothing
# PORT: equation.c binaryCondition_termnames
const binaryCondition_termnames = [NAME_left, NAME_right]
# PORT: equation.c binaryCondition_decls
const binaryCondition_decls = @ClassDecl(
    var_binaryCondition,
    send_binaryCondition,
    get_binaryCondition,
    rc_binaryCondition,
    2,
    binaryCondition_termnames
)

# PORT: equation.c makeClassBinaryCondition
@pce function makeClassBinaryCondition(class::Class)::status
    return declareClass(class, binaryCondition_decls)
end

# Could be made more efficient by computing the sub-tree in which the target variable occurs during creation time. Or by
# returning a left/right bit-pattern while searching for the target variable with getVarInBinaryExpression().

# PORT: equation.c evaluateEquation
@pce function evaluateEquation(e::Equation, var::Var, result::numeric_value)::status
    inleft = valInt(getVarInBinaryExpression(LEFTHAND(e), var))
    inright = valInt(getVarInBinaryExpression(RIGHTHAND(e), var))
    if inleft + inright == 0
        errorPce(e, NAME_noVar, var)
        result.type = NV_ERROR
        return FAIL
    end
    if inleft + inright > 1
        errorPce(e, NAME_multipleVar, var)
        result.type = NV_ERROR
        return FAIL
    end
    local left::Expression, right::Expression
    if inleft == 0
        left = RIGHTHAND(e)
        right = LEFTHAND(e)
    else
        left = LEFTHAND(e)
        right = RIGHTHAND(e)
    end

    v = numeric_value()
    if !evaluateExpression(right, v)
        result.type = NV_ERROR
        return FAIL
    end

    while left != var
        vt = numeric_value()
        v2 = numeric_value()

        inleft = valInt(getVarInBinaryExpression(LEFTHAND(left), var))
        if isObject(left)
            left_class = classOfObject(left)
        else
            errorPce(left, NAME_unexpectedType, GD.TypeEquation)
            result.type = NV_ERROR
            return FAIL
        end

        if inleft != 0
            if !evaluateExpression(RIGHTHAND(left), v2)
                result.type = NV_ERROR
                return FAIL
            end

            if left_class == GD.ClassPlus
                ar_minus(v, v2, vt)
            elseif left_class == GD.ClassMinus
                ar_add(v, v2, vt)
            elseif left_class == GD.ClassTimes
                ar_divide(v, v2, vt)
            elseif left_class == GD.ClassDivide
                ar_times(v, v2, vt)
            else
                errorPce(left, NAME_unexpectedType, GD.TypeEquation)
                result.type = NV_ERROR
                return FAIL
            end
        else
            if !evaluateExpression(LEFTHAND(left), v2)
                result.type = NV_ERROR
                return FAIL
            end

            if left_class == GD.ClassPlus
                ar_minus(v, v2, vt)
            elseif left_class == GD.ClassMinus
                ar_add(v, v2, vt)
            elseif left_class == GD.ClassTimes
                ar_divide(v, v2, vt)
            elseif left_class == GD.ClassDivide
                ar_times(v, v2, vt)
            else
                errorPce(left, NAME_unexpectedType, GD.TypeEquation)
                result.type = NV_ERROR
                return FAIL
            end
        end
        v = vt                                  # vt is a new struct in every round

        left = inleft != 0 ? LEFTHAND(left) : RIGHTHAND(left)
    end

    result.type = v.type                        # *result = v
    result.value.i = v.value.i
    result.value.f = v.value.f
    return SUCCEED
end

# PORT: equation.c getVarEquationv
@pce function getVarEquationv(
    e::Equation, var::Var, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    rval::PceInt = nothing

    @withLocalVars begin
        error = 0

        for n in 0:(argc - 1)
            eq = Equation(argv[n + 1])
            v = checkType(eq.left, GD.TypeVar, NIL)
            if v !== nothing
                value = eq.right
                assignVar(v, value, NAME_local)
            else
                error += 1
                break
            end
        end

        if error != 0
            rval = nothing
        else
            r = numeric_value()

            evaluateEquation(e, var, r)
            rval = ar_result(r)
        end
    end

    return rval
end

# PORT: equation.c ExecuteEquation
@pce function ExecuteEquation(e::Equation)::status
    vl = numeric_value()
    vr = numeric_value()

    if evaluateExpression(LEFTHAND(e), vl) && evaluateExpression(LEFTHAND(e), vr)
        if vl.type == NV_INTEGER && vr.type == NV_INTEGER
            vl.value.i == vr.value.i && return SUCCEED
        else
            promoteToRealNumericValue(vl)
            promoteToRealNumericValue(vr)
            # C compares the integer side of the union, that is the bits of the two doubles
            reinterpret(Int, vl.value.f) == reinterpret(Int, vr.value.f) && return SUCCEED
        end
    end

    return FAIL
end

# ── class = ─────────────────────────────────────────────────────────────────────────

# PORT: equation.c T_var as T_var_equation
const T_var_equation = ["variable=var", "bindings== ..."]
# PORT: equation.c var_equation
const var_equation = nothing
# PORT: equation.c send_equation
const send_equation = senddecl[
    SM(NAME_Execute, 0, nothing, ExecuteEquation, DEFAULT, "Test if equation is true"),
]
# PORT: equation.c get_equation
const get_equation = getdecl[
    GM(
    NAME_var,
    2,
    "value=int|number|real",
    T_var_equation,
    getVarEquationv,
    NAME_calculate,
    "Get value of a variable"
),
]
# PORT: equation.c rc_equation
const rc_equation = nothing
# PORT: equation.c equation_decls
const equation_decls = @ClassDecl(
    var_equation, send_equation, get_equation, rc_equation, ARGC_INHERIT, nothing
)

# PORT: equation.c makeClassEquation
@pce function makeClassEquation(class::Class)::status
    return declareClass(class, equation_decls)
end

# ── comparison ──────────────────────────────────────────────────────────────────────

# PORT: equation.c ExecuteLess
@pce function ExecuteLess(e::Equation)::status
    vl = numeric_value()
    vr = numeric_value()

    if evaluateExpression(LEFTHAND(e), vl) && evaluateExpression(RIGHTHAND(e), vr)
        if vl.type == NV_INTEGER && vr.type == NV_INTEGER
            vl.value.i < vr.value.i && return SUCCEED
        else
            promoteToRealNumericValue(vl)
            promoteToRealNumericValue(vr)
            vl.value.f < vr.value.f && return SUCCEED
        end
    end

    return FAIL
end

# PORT: equation.c ExecuteLessEqual
@pce function ExecuteLessEqual(e::Equation)::status
    vl = numeric_value()
    vr = numeric_value()

    if evaluateExpression(LEFTHAND(e), vl) && evaluateExpression(RIGHTHAND(e), vr)
        if vl.type == NV_INTEGER && vr.type == NV_INTEGER
            vl.value.i <= vr.value.i && return SUCCEED
        else
            promoteToRealNumericValue(vl)
            promoteToRealNumericValue(vr)
            vl.value.f <= vr.value.f && return SUCCEED
        end
    end

    return FAIL
end

# PORT: equation.c ExecuteGreater
@pce function ExecuteGreater(e::Equation)::status
    vl = numeric_value()
    vr = numeric_value()

    if evaluateExpression(LEFTHAND(e), vl) && evaluateExpression(RIGHTHAND(e), vr)
        if vl.type == NV_INTEGER && vr.type == NV_INTEGER
            vl.value.i > vr.value.i && return SUCCEED
        else
            promoteToRealNumericValue(vl)
            promoteToRealNumericValue(vr)
            vl.value.f > vr.value.f && return SUCCEED
        end
    end

    return FAIL
end

# PORT: equation.c ExecuteGreaterEqual
@pce function ExecuteGreaterEqual(e::Equation)::status
    vl = numeric_value()
    vr = numeric_value()

    if evaluateExpression(LEFTHAND(e), vl) && evaluateExpression(RIGHTHAND(e), vr)
        if vl.type == NV_INTEGER && vr.type == NV_INTEGER
            vl.value.i >= vr.value.i && return SUCCEED
        else
            promoteToRealNumericValue(vl)
            promoteToRealNumericValue(vr)
            vl.value.f >= vr.value.f && return SUCCEED
        end
    end

    return FAIL
end

# ── class < ─────────────────────────────────────────────────────────────────────────

# PORT: equation.c var_less
const var_less = nothing
# PORT: equation.c send_less
const send_less = senddecl[
    SM(NAME_Execute, 0, nothing, ExecuteLess, DEFAULT, "Evaluate arguments and compare"),
]
# PORT: equation.c get_less
const get_less = nothing
# PORT: equation.c rc_less
const rc_less = nothing
# PORT: equation.c less_decls
const less_decls = @ClassDecl(var_less, send_less, get_less, rc_less, ARGC_INHERIT, nothing)

# PORT: equation.c makeClassLess
@pce function makeClassLess(class::Class)::status
    return declareClass(class, less_decls)
end

# ── class =< ────────────────────────────────────────────────────────────────────────

# PORT: equation.c var_lessEqual
const var_lessEqual = nothing
# PORT: equation.c send_lessEqual
const send_lessEqual = senddecl[
    SM(
    NAME_Execute,
    0,
    nothing,
    ExecuteLessEqual,
    DEFAULT,
    "Evaluate arguments and compare"
),
]
# PORT: equation.c get_lessEqual
const get_lessEqual = nothing
# PORT: equation.c rc_lessEqual
const rc_lessEqual = nothing
# PORT: equation.c lessEqual_decls
const lessEqual_decls = @ClassDecl(
    var_lessEqual, send_lessEqual, get_lessEqual, rc_lessEqual, ARGC_INHERIT, nothing
)

# PORT: equation.c makeClassLessEqual
@pce function makeClassLessEqual(class::Class)::status
    return declareClass(class, lessEqual_decls)
end

# ── class > ─────────────────────────────────────────────────────────────────────────

# PORT: equation.c var_greater
const var_greater = nothing
# PORT: equation.c send_greater
const send_greater = senddecl[
    SM(NAME_Execute, 0, nothing, ExecuteGreater, DEFAULT, "Evaluate arguments and compare"),
]
# PORT: equation.c get_greater
const get_greater = nothing
# PORT: equation.c rc_greater
const rc_greater = nothing
# PORT: equation.c greater_decls
const greater_decls = @ClassDecl(
    var_greater, send_greater, get_greater, rc_greater, ARGC_INHERIT, nothing
)

# PORT: equation.c makeClassGreater
@pce function makeClassGreater(class::Class)::status
    return declareClass(class, greater_decls)
end

# ── class >= ────────────────────────────────────────────────────────────────────────

# PORT: equation.c var_greaterEqual
const var_greaterEqual = nothing
# PORT: equation.c send_greaterEqual
const send_greaterEqual = senddecl[
    SM(
    NAME_Execute,
    0,
    nothing,
    ExecuteGreaterEqual,
    DEFAULT,
    "Evaluate arguments and compare"
),
]
# PORT: equation.c get_greaterEqual
const get_greaterEqual = nothing
# PORT: equation.c rc_greaterEqual
const rc_greaterEqual = nothing
# PORT: equation.c greaterEqual_decls
const greaterEqual_decls = @ClassDecl(
    var_greaterEqual,
    send_greaterEqual,
    get_greaterEqual,
    rc_greaterEqual,
    ARGC_INHERIT,
    nothing
)

# PORT: equation.c makeClassGreaterEqual
@pce function makeClassGreaterEqual(class::Class)::status
    return declareClass(class, greaterEqual_decls)
end
