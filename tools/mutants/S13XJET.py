# ORIGINAL: S13XJET's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13XJET.py - what the steps S13XJET and S13XJET2 changed in behaviour: the conversion of an argument
# (h/objects.jl `argument`), the `...` that ends at a NULL (`eav_args` and its callers), the words `alienbits` reads, and two error
# branches that name their method. The marks for the compiler (no_constprop, nospecialize, inline) change no answer: no row.
TH = ["packages/xpce/test/test_h.jl"]
TO = ["packages/xpce/test/test_object.jl"]
TM = ["packages/xpce/test/test_message.jl"]
TE = ["packages/xpce/test/test_expression.jl"]
TS = ["packages/xpce/test/test_spatial.jl"]
TC = ["packages/xpce/test/test_colour.jl"]
TV = ["packages/xpce/test/test_classvar.jl"]
TARGETS = TH + TO + TM + TE + TS + TC + TV
H = "packages/xpce/src/h/objects.jl"
O = "packages/xpce/src/ker/object.jl"
C = "packages/xpce/src/msg/code.jl"
ALL = 'argv = PceAny[_get_result(a) for a in args]'


def m(n, what, file, old, new, targets):
    return dict(id='S13XJET-%s %s' % (n, what), file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m('A1', 'a view is no argument for an Any', H, '    if x isa PcePtr\n        getfield(x, :o)::instance\n    elseif x isa AlienWord\n', '    if x isa AlienWord\n', TH),
    m('A2', 'a pointer that is no object is no argument for an Any', H, '    elseif x isa AlienWord\n        pointer_record(x)\n    else\n        no_conversion(PceAny, x)\n', '    else\n        no_conversion(PceAny, x)\n', TH),
    m('A3', 'an `Any` is not cast to a pointer type', H, '    if x isa instance\n        T(x)\n    elseif x isa PcePtr\n', '    if x isa PcePtr\n', TH),
    m('A4', 'a pointer is not cast to another pointer type', H, '    elseif x isa PcePtr\n        T(getfield(x, :o)::instance)\n    else\n', '    else\n', TH),
    m('A5', 'a value is taken for the place of a result', H, '@inline cast_argument(::Type{Ref{T}}, @nospecialize(x)) where {T} = no_conversion(Ref{T}, x)\n', '', TH),
    m('N1', 'a NULL does not end the `...`', O, '        v === nothing && break\n        push!(argv, v)\n', '        push!(argv, v)\n', TM + TE + TS),
    m('N2', 'exceptionPce() goes on after a NULL', "packages/xpce/src/ker/self.jl", 'argv = eav_args(args)', ALL, TM),
    m('N3', 'forwardCode() goes on after a NULL', C, '    @nospecialize(c), @nospecialize(args...)\n)::status\n    argv = eav_args(args)', '    @nospecialize(c), @nospecialize(args...)\n)::status\n    ' + ALL, TM),
    m('N4', 'forwardReceiverCode() goes on after a NULL', C, '    @nospecialize(c), @nospecialize(rec), @nospecialize(args...)\n)::status\n    argv = eav_args(args)', '    @nospecialize(c), @nospecialize(rec), @nospecialize(args...)\n)::status\n    ' + ALL, TM),
    m('N5', 'getForwardReceiverFunction() goes on after a NULL', "packages/xpce/src/msg/function.jl", 'argv = eav_args(args)', ALL, TM),
    m('N6', 'getValueExpression() goes on after a NULL', "packages/xpce/src/ari/expression.jl", 'list = eav_args(args)', 'list = PceAny[_get_result(a) for a in args]', TE),
    m('N7', 'getVar() goes on after a NULL', "packages/xpce/src/rel/spatial.jl", 'list = eav_args(args)', 'list = PceAny[_get_result(a) for a in args]', TS),
    m('B1', 'the word of an `Any` is no bits', O, '    w isa PceAny && return wordbits(w) % Int\n', '    w isa PceAny && return 0\n', TO),
    m('B2', 'an unsigned number has no bits', O, '    w isa Alien{UInt} && return w.v % Int\n', '', TO),
    m('B3', 'a Bool has no bits', O, '    w isa Alien{Bool} && return Int(w.v)\n', '', TO),
    m('B4', 'a double has the bits of its integer part', O, 'reinterpret(Int, w.v)\n    w isa PceString', 'trunc(Int, w.v)\n    w isa PceString', TO),
    m('B5', 'the bit of a wide string is lost', O, 'w.s_size | Int(w.s_iswide) << STR_SIZE_BITS |', 'w.s_size |', TO),
    m('B6', 'a number type without a rule is read as a pointer', O, '    w isa Alien && fieldtype(typeof(w), :v) <: Number &&\n        throw(ArgumentError("alienbits: a number of type $(typeof(w.v))"))\n', '', TO),
    m('E1', 'initialiseColour() names a record of its function', "packages/xpce/src/gra/colour.jl", 'getMethodFromFunction(initialiseColour)', 'getMethodFromFunction(SendFunc(initialiseColour))', TC),
    m('E2', 'valueClassVariable() names a record of its function', "packages/xpce/src/ker/classvar.jl", 'getMethodFromFunction(valueClassVariable)', 'getMethodFromFunction(SendFunc(valueClassVariable))', TV),
]
