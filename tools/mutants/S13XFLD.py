# ORIGINAL: S13XFLD's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13XFLD.py - xpce's calls of a function held in a field: the helper `callField` (h/kernel.jl), places that call it, and
# the list of them (packages/xpce/test/field_calls.jl). NOT run.
TF = ["packages/xpce/test/test_field_calls.jl"]
TO = ["packages/xpce/test/test_%s.jl" % s for s in ("object", "textimage", "interface", "iostream", "rc", "host", "trace", "message",
                                                    "obtain", "sdlaudio", "sdlnscolour", "vid_ffmpeg", "textcursor")]
TARGETS = TF + TO
SRC = "packages/xpce/src/"
K = SRC + "h/kernel.jl"
L = "packages/xpce/test/field_calls.jl"


def m(n, what, old, new, file, targets=TF):
    return dict(id='S13XFLD-%s %s' % (n, what), file=file, old=old, new=new, targets=targets)


MUTANTS = [
    # the list at once: every place calls the methods of its caller's world
    m('F1', 'callField is a plain call', 'Base.invokelatest(f, args...)::R', 'f(args...)::R', K, TARGETS),
    m('F2', 'callField for an Any is a plain call', 'callField(::Type{PceAny}, f::Function, args...)::PceAny = _get_result(\n    Base.invokelatest(f, args...)\n)',
      'callField(::Type{PceAny}, f::Function, args...)::PceAny = _get_result(\n    f(args...)\n)', K, TARGETS),
    m('F3', 'the result C declares is not asserted', 'Base.invokelatest(f, args...)::R', 'Base.invokelatest(f, args...)', K),
    # single places
    m('P1', 'assignField: a plain call', 'callSend(classOfObject(inst).changedFunction::SendFunc, inst, field)',
      '(classOfObject(inst).changedFunction::SendFunc).f(inst, field)', SRC + "ker/object.jl", TF + TO[:1]),
    m('P2', 'clone: a plain call', 'callSend(class.cloneFunction::SendFunc, me, clone)', '(class.cloneFunction::SendFunc).f(me, clone)',
      SRC + "ker/object.jl", TF + TO[:1]),
    m('P3', 'the exit hooks: a plain call', 'callField(Nothing, h.function, rval)', 'h.function(rval)', SRC + "ker/goodies.jl"),
    m('P4', 'the width of a character: a plain call', 'return callField(Int, f, chr)', 'return f(chr)', SRC + "itf/interface.jl"),
    m('P5', 'the media sources: a plain call', 'callField(Bool, S.media_sources[i])', 'S.media_sources[i]()', SRC + "sdl/sdlaudio.jl"),
    m('P6', 'the characters of a line: a plain call', 'callField(Int, (ti.fetch::FetchFunction).f, ti.text, tc)',
      '(ti.fetch::FetchFunction).f(ti.text, tc)', SRC + "txt/textimage.jl"),
    # only outside a build: the build itself asks, and a tree that does not load has no verdict
    m('P7', 'the answer of hostQuery is not C\'s int', 'callField(hostInt, f, what, value)',
      'callField(ccall(:jl_generating_output, Cint, ()) == 0 ? Bool : hostInt, f, what, value)',
      SRC + "itf/interface.jl"),
    # the list and its check
    m('L1', 'a place is not in the list', '    ("ker/trace.jl", :writeGoal, :writeGoalArgs, "Bool", :callField, "ker/trace.c:250"),\n', '', L),
    m('L2', 'a second call of a function is not in the list', '"msg/message.c:127 162"', '"msg/message.c:127"', L),
    m('L3', 'a plain call is not in the list', 'names_function(t) || is_parameter(t, params)', 'names_function(t)', L),
    m('L4', 'the reader sees no plain call', 'push!(out, (file, name, field, nothing, nothing))', 'nothing', L),
]
