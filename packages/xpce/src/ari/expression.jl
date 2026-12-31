# UPSTREAM: swipl-devel packages/xpce/src/ari/expression.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2011, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# The arithmetic code below is from SWI-Prolog 2.6.0. As the copyright to this software is in the same hands, this should be
# ok.

# PORT: expression.c intNumericValue
@inline intNumericValue(n::numeric_value)::Bool = n.type == NV_INTEGER

# PORT: expression.c promoteToRealNumericValue
@pce function promoteToRealNumericValue(n::numeric_value)::Nothing
    if intNumericValue(n)
        n.value.f = Float64(n.value.i)
        n.type = NV_DOUBLE
    end
end

# Test for overflow before computing, as signed overflow is undefined

# PORT: expression.c add_overflows
@pce function add_overflows(a::Int, b::Int)::Bool
    return b > 0 ? a > typemax(Int) - b : a < typemin(Int) - b
end

# PORT: expression.c sub_overflows
@pce function sub_overflows(a::Int, b::Int)::Bool
    return b < 0 ? a > typemax(Int) + b : a < typemin(Int) + b
end

# PORT: expression.c ar_add
@pce function ar_add(n1::numeric_value, n2::numeric_value, r::numeric_value)::status
    if intNumericValue(n1) &&
        intNumericValue(n2) &&
        !add_overflows(n1.value.i, n2.value.i)
        r.value.i = n1.value.i + n2.value.i
        r.type = NV_INTEGER
        return SUCCEED
    end

    promoteToRealNumericValue(n1)
    promoteToRealNumericValue(n2)
    r.value.f = n1.value.f + n2.value.f
    r.type = NV_DOUBLE

    return SUCCEED
end

# PORT: expression.c ar_minus
@pce function ar_minus(n1::numeric_value, n2::numeric_value, r::numeric_value)::status
    if intNumericValue(n1) &&
        intNumericValue(n2) &&
        !sub_overflows(n1.value.i, n2.value.i)
        r.value.i = n1.value.i - n2.value.i
        r.type = NV_INTEGER
        return SUCCEED
    end

    promoteToRealNumericValue(n1)
    promoteToRealNumericValue(n2)
    r.value.f = n1.value.f - n2.value.f
    r.type = NV_DOUBLE

    return SUCCEED
end

# PORT: expression.c ar_divide
@pce function ar_divide(n1::numeric_value, n2::numeric_value, r::numeric_value)::status
    if intNumericValue(n1) && intNumericValue(n2)
        if n2.value.i != 0 && n1.value.i % n2.value.i == 0
            r.value.i = n1.value.i ÷ n2.value.i
            r.type = NV_INTEGER
            return SUCCEED
        end
    end

    promoteToRealNumericValue(n1)
    promoteToRealNumericValue(n2)

    r.value.f = n1.value.f / n2.value.f
    r.type = NV_DOUBLE
    return SUCCEED
end

# Integer division, truncating towards zero as Prolog's //. The caller deals with a zero divisor.

# PORT: expression.c ar_int_divide
@pce function ar_int_divide(n1::numeric_value, n2::numeric_value, r::numeric_value)::status
    if intNumericValue(n1) &&
        intNumericValue(n2) &&
        !(n1.value.i == typemin(Int) && n2.value.i == -1)
        r.value.i = n1.value.i ÷ n2.value.i
        r.type = NV_INTEGER
        return SUCCEED
    end

    promoteToRealNumericValue(n1)
    promoteToRealNumericValue(n2)

    r.value.f = trunc(n1.value.f / n2.value.f)
    r.type = NV_DOUBLE
    return SUCCEED
end

# PORT: expression.c ar_times
@pce function ar_times(n1::numeric_value, n2::numeric_value, r::numeric_value)::status
    if intNumericValue(n1) && intNumericValue(n2)
        f = Float64(n1.value.i) * Float64(n2.value.i)

        if f > Float64(PCE_MIN_INT) && f < Float64(PCE_MAX_INT)
            r.value.i = n1.value.i * n2.value.i         # cannot overflow
            r.type = NV_INTEGER
        else
            r.value.f = f
            r.type = NV_DOUBLE
        end
        return SUCCEED
    end

    promoteToRealNumericValue(n1)
    promoteToRealNumericValue(n2)

    r.value.f = n1.value.f * n2.value.f
    r.type = NV_DOUBLE
    return SUCCEED
end

# PORT: expression.c evaluateExpression
@pce function evaluateExpression(e::PceAny, v::numeric_value)::status
    if isFunction(e)
        if instanceOfObject(e, GD.ClassBinaryExpression)
            class = classOfObject(e)
            vl = numeric_value()
            vr = numeric_value()

            if !evaluateExpression(LEFTHAND(e), vl) || !evaluateExpression(RIGHTHAND(e), vr)
                return FAIL
            end

            class == GD.ClassPlus && return ar_add(vl, vr, v)               # +
            class == GD.ClassMinus && return ar_minus(vl, vr, v)            # -
            class == GD.ClassTimes && return ar_times(vl, vr, v)            # *
            class == GD.ClassDivide && return ar_divide(vl, vr, v)          # /
            if class == GD.ClassIntDivide                                   # //
                if intNumericValue(vr) ? vr.value.i == 0 : vr.value.f == 0.0
                    errorPce(e, NAME_divisionByZero)
                    v.type = NV_ERROR
                    return FAIL
                end
                return ar_int_divide(vl, vr, v)
            end

            errorPce(e, NAME_unknownFunction)
            v.type = NV_ERROR
            return FAIL
        end

        e2 = expandFunction(e)
        if e2 === nothing
            errorPce(e, NAME_evalFailed)
            v.type = NV_ERROR
            return FAIL
        else
            e = e2
        end
    end

    if isNum(e)                                                             # int or float
        f = valNum(e)
        i = unsafe_trunc(Int, f)                                            # C: (intptr_t)f

        if f == Float64(i)
            v.value.i = i
            v.type = NV_INTEGER
        else
            v.value.f = f
            v.type = NV_DOUBLE
        end
        return SUCCEED
    end
    if instanceOfObject(e, GD.ClassNumber)                                  # number
        n = PceNumber(e)

        v.value.i = n.value
        v.type = NV_INTEGER
        return SUCCEED
    end
    if instanceOfObject(e, GD.ClassReal)                                    # real
        r = PceReal(e)

        v.value.f = valReal(r)
        v.type = NV_DOUBLE
        return SUCCEED
    end
    fval = checkType(e, GD.TypeReal, NIL)
    if fval !== nothing
        v.value.f = valReal(fval)
        v.type = NV_DOUBLE
        return SUCCEED
    end

    errorPce(e, NAME_unexpectedType, GD.TypeExpression)

    v.type = NV_ERROR
    return FAIL
end

# PORT: expression.c ar_result
@pce function ar_result(n::numeric_value)::PceAny
    if n.type == NV_INTEGER
        if n.value.i > PCE_MIN_INT && n.value.i < PCE_MAX_INT
            return toInt(n.value.i)
        else
            return CtoNumber(n.value.i)
        end
    elseif n.type == NV_DOUBLE
        return toNum(n.value.f)
    else
        return nothing
    end
end

# PORT: expression.c ar_int_result
@pce function ar_int_result(e::PceAny, n::numeric_value)::PceInt
    if n.type == NV_INTEGER
        if n.value.i > PCE_MIN_INT && n.value.i < PCE_MAX_INT
            return toInt(n.value.i)
        else
            errorPce(e, NAME_outOfIntRange)
            return nothing
        end
    elseif n.type == NV_DOUBLE
        if n.value.f > Float64(PCE_MIN_INT) && n.value.f < Float64(PCE_MAX_INT)
            return toInt(rfloat(n.value.f))
        else
            errorPce(e, NAME_outOfIntRange)
            return nothing
        end
    else
        return nothing
    end
end

# ── binary expressions ──────────────────────────────────────────────────────────────

# PORT: expression.c initialiseBinaryExpression
@pce function initialiseBinaryExpression(
    e::BinaryExpression, left::Expression, right::Expression
)::status
    @assign e left left
    @assign e right right

    return initialiseFunction(e)
end

# PORT: expression.c getExecuteExpression
@pce function getExecuteExpression(e::BinaryExpression)::PceAny
    v = numeric_value()

    evaluateExpression(e, v) && return ar_result(v)

    return nothing
end

# PORT: expression.c getValueExpressionv
@pce function getValueExpressionv(
    e::PceAny, argc::Int, argv::AbstractVector{PceAny}
)::PceAny
    rval::PceInt = nothing
    ok = true

    @withLocalVars begin
        n = 0
        while ok && n < argc
            eq = Equation(argv[n + 1])
            v = checkType(eq.left, GD.TypeVar, NIL)
            if v !== nothing
                value = eq.right
                assignVar(v, value, NAME_local)
            else
                ok = false
            end
            n += 1
        end

        if ok
            rval = getExecuteExpression(e)
        end
    end

    return rval
end

# C casts `e`, which may be a number, to BinaryExpression.
# PORT: expression.c getVarInBinaryExpression
@pce function getVarInBinaryExpression(e::Expression, var::Var)::PceInt
    return toInt(get_var_in_binary_expression(e, var, 0))
end

# PORT: expression.c get_var_in_binary_expression
@pce function get_var_in_binary_expression(e::PceAny, var::Var, n::Int)::Int
    e == var && return n + 1

    if instanceOfObject(e, GD.ClassBinaryExpression)
        return get_var_in_binary_expression(LEFTHAND(e), var, n) +
               get_var_in_binary_expression(RIGHTHAND(e), var, 0)
    end

    return n
end

# ── class binary_expression ─────────────────────────────────────────────────────────

# PORT: expression.c T_initialise as T_initialise_expression
const T_initialise_expression = ["left=expression", "right=expression"]
# PORT: expression.c var_binaryExpression
const var_binaryExpression = vardecl[
    IV(NAME_left, "expression", IV_BOTH, NAME_operant, "Left-hand side of expression"),
    IV(NAME_right, "expression", IV_BOTH, NAME_operant, "Right-hand side of expression")
]
# PORT: expression.c send_binaryExpression
const send_binaryExpression = senddecl[
    SM(
    NAME_initialise,
    2,
    T_initialise_expression,
    initialiseBinaryExpression,
    DEFAULT,
    "Create binary expression"
),
]
# PORT: expression.c get_binaryExpression
const get_binaryExpression = getdecl[
    GM(
        NAME_Execute,
        0,
        "value=int|number|real",
        nothing,
        getExecuteExpression,
        DEFAULT,
        "Evaluate, given variable bindings"
    ),
    GM(
        NAME_value,
        1,
        "value=int|number|real",
        "binding== ...",
        getValueExpressionv,
        NAME_calculate,
        "Evaluate, given variable bindings"
    ),
    GM(
        NAME_varIn,
        1,
        "number=int",
        "variable=var",
        getVarInBinaryExpression,
        NAME_meta,
        "Count occurrences of (named) variable"
    )
]
# PORT: expression.c rc_binaryExpression
const rc_binaryExpression = nothing
# PORT: expression.c binaryExpression_termnames
const binaryExpression_termnames = [NAME_left, NAME_right]
# PORT: expression.c binaryExpression_decls
const binaryExpression_decls = @ClassDecl(
    var_binaryExpression,
    send_binaryExpression,
    get_binaryExpression,
    rc_binaryExpression,
    2,
    binaryExpression_termnames
)

# PORT: expression.c makeClassBinaryExpression
@pce function makeClassBinaryExpression(class::Class)::status
    return declareClass(class, binaryExpression_decls)
end

# PORT: expression.c makeClassDivide
@pce function makeClassDivide(class::Class)::status
    sourceClass(class, SendFunc(makeClassDivide), @__FILE__)
    return SUCCEED
end

# PORT: expression.c makeClassIntDivide
@pce function makeClassIntDivide(class::Class)::status
    sourceClass(class, SendFunc(makeClassIntDivide), @__FILE__)
    return SUCCEED
end

# PORT: expression.c makeClassTimes
@pce function makeClassTimes(class::Class)::status
    sourceClass(class, SendFunc(makeClassTimes), @__FILE__)
    return SUCCEED
end

# PORT: expression.c makeClassPlus
@pce function makeClassPlus(class::Class)::status
    sourceClass(class, SendFunc(makeClassPlus), @__FILE__)
    return SUCCEED
end

# deal with unary -
# PORT: expression.c initialiseMinus
@pce function initialiseMinus(m::Minus, left::Expression, right::Expression)::status
    if isDefault(right)
        right = left
        left = ZERO
    end

    return initialiseBinaryExpression(m, left, right)
end

# ── class - ─────────────────────────────────────────────────────────────────────────

# PORT: expression.c T_minitialise as T_minitialise_expression
const T_minitialise_expression = ["left=expression", "right=[expression]"]
# PORT: expression.c var_minus
const var_minus = nothing
# PORT: expression.c send_minus
const send_minus = senddecl[
    SM(
    NAME_initialise,
    2,
    T_minitialise_expression,
    initialiseMinus,
    DEFAULT,
    "Create unary or binary `-'"
),
]
# PORT: expression.c get_minus
const get_minus = nothing
# PORT: expression.c rc_minus
const rc_minus = nothing
# PORT: expression.c minus_decls
const minus_decls = @ClassDecl(
    var_minus, send_minus, get_minus, rc_minus, ARGC_INHERIT, nothing
)

# PORT: expression.c makeClassMinus
@pce function makeClassMinus(class::Class)::status
    return declareClass(class, minus_decls)
end

# PORT: expression.c getValueExpression
"""
    getValueExpression(e, var, value, ...)

Used by regions, handles, graphical constraints, etc.; supposed to return an integer value.
"""
@inline getValueExpression(e, args...)::PceInt = _getValueExpression(e, args)
"The function C writes with its `...`; `args`: Var, Int, Var, Int, ... up to the first NULL in the place of a Var."
@pce function _getValueExpression(e::PceAny, args::Tuple)::PceInt
    if isInteger(e)                             # happens often!
        return e
    else
        list = eav_args(args)
        vars = Vector{PceAny}(nothing, FWD_PCE_MAX_ARGS)
        vals = Vector{PceAny}(nothing, FWD_PCE_MAX_ARGS)
        v = numeric_value()

        argc = 0
        while 2argc < length(list)
            @pceassert argc <= FWD_PCE_MAX_ARGS
            vars[argc + 1] = list[2argc + 1]
            @pceassert instanceOfObject(vars[argc + 1], GD.ClassVar)
            vals[argc + 1] = get(list, 2argc + 2, nothing)
            @pceassert vals[argc + 1] !== nothing
            argc += 1
        end

        rc = FAIL
        @withLocalVars begin
            for i in 1:argc
                assignVar(vars[i], vals[i], NAME_local)
            end
            rc = evaluateExpression(e, v)
        end
        rc && return ar_int_result(e, v)
        return nothing
    end
end

# ── unary expressions ───────────────────────────────────────────────────────────────

# Class unary_expression is the abstract super class of round and floor, which make an integer from an expression.

# PORT: expression.c initialiseUnaryExpression
@pce function initialiseUnaryExpression(e::UnaryExpression, argument::Expression)::status
    @assign e argument argument

    return initialiseFunction(e)
end

# PORT: expression.c getExecuteUnaryExpression
@pce function getExecuteUnaryExpression(e::UnaryExpression)::PceAny
    v = numeric_value()

    evaluateExpression(e.argument, v) || return nothing
    if v.type == NV_DOUBLE
        if instanceOfObject(e, GD.ClassFloor)
            v.value.f = floor(v.value.f)
        else                                    # half away from zero, as Prolog
            v.value.f = round(v.value.f, RoundNearestTiesAway)
        end
    end

    return ar_result(v)
end

# ── class unary_expression, round, floor ────────────────────────────────────────────

# PORT: expression.c var_unaryExpression
const var_unaryExpression = vardecl[
    IV(NAME_argument, "expression", IV_BOTH, NAME_operant, "Operand of the expression"),
]
# PORT: expression.c send_unaryExpression
const send_unaryExpression = senddecl[
    SM(
    NAME_initialise,
    1,
    "argument=expression",
    initialiseUnaryExpression,
    DEFAULT,
    "Create unary expression"
),
]
# PORT: expression.c get_unaryExpression
const get_unaryExpression = getdecl[
    GM(
    NAME_Execute,
    0,
    "value=int|number|real",
    nothing,
    getExecuteUnaryExpression,
    DEFAULT,
    "Evaluate"
),
]
# PORT: expression.c rc_unaryExpression
const rc_unaryExpression = nothing
# PORT: expression.c unaryExpression_termnames
const unaryExpression_termnames = [NAME_argument]
# PORT: expression.c unaryExpression_decls
const unaryExpression_decls = @ClassDecl(
    var_unaryExpression,
    send_unaryExpression,
    get_unaryExpression,
    rc_unaryExpression,
    1,
    unaryExpression_termnames
)

# PORT: expression.c makeClassUnaryExpression
@pce function makeClassUnaryExpression(class::Class)::status
    return declareClass(class, unaryExpression_decls)
end

# PORT: expression.c makeClassRound
@pce function makeClassRound(class::Class)::status
    sourceClass(class, SendFunc(makeClassRound), @__FILE__)
    return SUCCEED
end

# PORT: expression.c makeClassFloor
@pce function makeClassFloor(class::Class)::status
    sourceClass(class, SendFunc(makeClassFloor), @__FILE__)
    return SUCCEED
end
