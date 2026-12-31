# ORIGINAL: S13XFLD's list of the places in packages/xpce/src that call a function held in a field, a static or a table (C: through a
# pointer), and what reads the same places from the source. No twin in swipl-devel.
#
# The rule (audits D-1706 and D-1708): a listed place calls through `callSend`, `callGet` or `callField` (src/h/kernel.jl), so through
# `Base.invokelatest` and with the result type of the C declaration asserted. Any other place stays a plain call: `PLAIN_FIELD_CALLS`
# names those there are, with the reason. A function that comes as an argument is no field: `callSendGoal` and `callGetGoal`
# (ker/passing.jl) and `call_make_function` (ker/class.jl) get the pointer from their caller.

"""
A row of `FIELD_CALLS`: the file and the function of the call, the field, the asserted result, the helper, and the C lines at xpce 5d3ebfc0075c, one a
call of the function. A switch over the number of arguments is one range.
"""
#! format: off
const FIELD_CALLS = [
    # ker: the functions of a class, of a type and of a method
    ("ker/object.jl", :assignField, :changedFunction, "status", :callSend, "ker/object.c:145"),
    ("ker/object.jl", :getClone2Object, :cloneFunction, "status", :callSend, "ker/object.c:1539"),
    ("ker/save.jl", :storeObject, :saveFunction, "status", :callSend, "ker/save.c:362"),
    ("ker/save.jl", :loadObject, :loadFunction, "status", :callSend, "ker/save.c:975"),
    ("ker/type.jl", :getTranslateType, :translate_function, "PceAny", :callGet, "ker/type.c:459"),
    ("ker/inline.jl", :executeCode, :send_function, "status", :callSend, "ker/inline.c:160 162"),
    ("ker/inline.jl", :getExecuteFunction, :get_function, "PceAny", :callGet, "ker/inline.c:223 225"),
    ("ker/passing.jl", :qadSendv, :function, "status", :callSend, "ker/passing.c:1447-1453"),
    ("ker/passing.jl", :qadGetv, :function, "PceAny", :callGet, "ker/passing.c:1481-1487"),
    ("msg/code.jl", :ExecuteCode, :get_function, "PceAny", :callGet, "msg/code.c:221 223"),
    ("gra/graphical.jl", :inEventAreaGraphical, :in_event_area_function, "status", :callSend, "gra/graphical.c:2898"),
    # the exit hooks and the hooks of the profiler
    ("ker/goodies.jl", :run_pce_exit_hooks, :function, "Nothing", :callField, "ker/goodies.c:1428"),
    ("ker/passing.jl", :pceExecuteGoal, :call, "Union{Nothing, Int}", :callField, "ker/passing.c:726"),
    ("ker/passing.jl", :pceExecuteGoal, :exit, "Nothing", :callField, "ker/passing.c:1002"),
    # the call-backs of the host
    ("h/interface.jl", :hostCall, :hostCall, "hostInt", :callField, "h/interface.h:588"),
    ("itf/interface.jl", :pceDispatch, :DispatchEvents, "status", :callField, "itf/interface.c:769"),
    ("itf/interface.jl", :hostSend, :hostSend, "hostInt", :callField, "itf/interface.c:925"),
    ("itf/interface.jl", :hostGet, :hostGet, "PceAny", :callField, "itf/interface.c:934"),
    ("itf/interface.jl", :hostQuery, :hostQuery, "hostInt", :callField, "itf/interface.c:943"),
    ("itf/interface.jl", :hostAction, :hostActionv, "Int", :callField, "itf/interface.c:956"),
    ("itf/interface.jl", :hostWcWidth, :wcwidth, "Int", :callField, "itf/interface.c:975"),
    ("itf/interface.jl", :hostIsLetter, :is_letter, "Bool", :callField, "itf/interface.c:992"),
    ("itf/interface.jl", :hostIsWordChar, :is_word_char, "Bool", :callField, "itf/interface.c:999"),
    ("itf/interface.jl", :hostIsLayout, :is_layout, "Bool", :callField, "itf/interface.c:1006"),
    ("itf/interface.jl", :hostIsDigit, :is_digit, "Bool", :callField, "itf/interface.c:1013"),
    ("itf/interface.jl", :hostIsEndsline, :is_endsline, "Bool", :callField, "itf/interface.c:1020"),
    ("itf/interface.jl", :Cprintf, :vCprintf, "Nothing", :callField, "itf/interface.c:1035"),
    ("itf/interface.jl", :Cvprintf, :vCprintf, "Nothing", :callField, "itf/interface.c:1046"),
    ("itf/interface.jl", :Cputchar, :Cputchar, "Int", :callField, "itf/interface.c:1055"),
    ("itf/interface.jl", :Cputstr, :Cputchar, "Int", :callField, "itf/interface.c:1072"),
    ("itf/interface.jl", :Cflush, :Cflush, "Nothing", :callField, "itf/interface.c:1090"),
    ("itf/interface.jl", :Cgetline, :Cgetline, "Union{Nothing, Vector{charA}}", :callField, "itf/interface.c:1099"),
    ("itf/iostream.jl", :Sopen_object, :setHostContext, "PceAny", :callField, "itf/iostream.c:327 332"),
    ("itf/iostream.jl", :Sopen_object, :rc_open, "Union{Nothing, IOSTREAM}", :callField, "itf/iostream.c:329 334"),
    ("itf/rc.jl", :initialiseRC, :getHostContext, "PceAny", :callField, "itf/rc.c:47"),
    ("ker/trace.jl", :writeGoal, :writeGoalArgs, "Bool", :callField, "ker/trace.c:250"),
    ("ker/type.jl", :getTranslateType, :translate, "PceAny", :callField, "ker/type.c:437"),
    ("msg/message.jl", :initialiseMessagev, :getHostContext, "PceAny", :callField, "msg/message.c:57"),
    ("msg/message.jl", :ExecuteMessage, :setHostContext, "PceAny", :callField, "msg/message.c:127 162"),
    ("msg/obtain.jl", :initialiseObtainv, :getHostContext, "PceAny", :callField, "msg/obtain.c:53"),
    ("msg/obtain.jl", :getExecuteObtain, :setHostContext, "PceAny", :callField, "msg/obtain.c:95 122"),
    ("sdl/sdl.jl", :wait_host, :setHostContext, "PceAny", :callField, "sdl/sdl.c:366 368"),
    # sdl: the media sources, the block of the system colours and the call-backs of a video
    ("sdl/sdlaudio.jl", :sdl_audio_event, :media_sources, "Bool", :callField, "sdl/sdlaudio.c:1792"),
    ("sdl/sdlnscolour.jl", :resolve_block_invoke, :resolve, "Nothing", :callField, "sdl/sdlnscolour.m:358"),
    ("sdl/vid_ffmpeg.jl", :source_read, :read, "Int", :callField, "sdl/vid_ffmpeg.c:156"),
    ("sdl/vid_ffmpeg.jl", :source_seek, :seek, "Int", :callField, "sdl/vid_ffmpeg.c:168"),
    ("sdl/vid_ffmpeg.jl", :target_write, :write, "Bool", :callField, "sdl/vid_ffmpeg.c:912"),
    # txt: the caret, and the functions of a text image's owner
    ("txt/textcursor.jl", :blink_redraw, :blink_changed, "Nothing", :callField, "txt/textcursor.c:251"),
    ("txt/textimage.jl", :do_fill_line, :seek, "Nothing", :callField, "txt/textimage.c:454 571"),
    ("txt/textimage.jl", :do_fill_line, :margin, "Nothing", :callField, "txt/textimage.c:456"),
    ("txt/textimage.jl", :do_fill_line, :fetch, "Int", :callField, "txt/textimage.c:473"),
    ("txt/textimage.jl", :do_fill_line, :scan, "Int", :callField, "txt/textimage.c:549 572"),
    ("txt/textimage.jl", :updateMapTextImage, :rewind, "Nothing", :callField, "txt/textimage.c:687"),
    ("txt/textimage.jl", :paragraph_start, :scan, "Int", :callField, "txt/textimage.c:1815"),
    ("txt/textimage.jl", :bubbleScrollBarTextImage, :rewind, "Nothing", :callField, "txt/textimage.c:2123"),
    ("txt/textimage.jl", :make_pline_map, :rewind, "Nothing", :callField, "txt/textimage.c:2154")
]
#! format: on

"A row: the file and the function of the call, the field, the C line, and why it stays a plain call."
const PLAIN_FIELD_CALLS = [
    #! format: off
    ("rgx/regexec.jl", :GETCHR, :fetch, "rgx/regexec.c:136",
        "the field's type is the function's own (`F`): the call is static, and a match makes it for every character"),
    ("rgx/regfree.jl", :re_free, :free, "rgx/regfree.c:52",
        "the field's type is the function's own (`F`): the call is static, and it is `rfree` alone")
    #! format: on
]

"The number of calls the C lines of a row stand for."
c_calls(lines::String)::Int = length(split(lines))

# ── the same from the source ────────────────────────────────────────────────────────────────────────────

"The type names whose fields hold a function; so does a field whose type is a parameter of its struct."
const FUNCTION_TYPES = (
    :Function, :_callback, :SendFunc, :GetFunc, :Func,
    :SeekFunction, :ScanFunction, :FetchFunction, :MarginFunction, :RewindFunction
)
"Whether the type expression `t` names a type of functions."
names_function(t)::Bool = t isa Expr ? any(names_function, t.args) : t in FUNCTION_TYPES
"Whether `t` is one of `params`, or a `Union` with one."
function is_parameter(t, params)::Bool
    t in params && return true
    return Meta.isexpr(t, :curly) && t.args[1] === :Union && any(in(params), t.args)
end

"Calls `f` on every expression in `x`, the outer ones first."
walk(f, x)::Nothing = nothing
function walk(f, x::Expr)::Nothing
    f(x)
    foreach(a -> walk(f, a), x.args)
    return nothing
end

"Adds the names of the fields of the struct `x` that can hold a function to `fields`."
function struct_fields!(fields::Set{Symbol}, x::Expr)::Nothing
    head = x.args[2]
    Meta.isexpr(head, :(<:)) && (head = head.args[1])
    params = Meta.isexpr(head, :curly) ? head.args[2:end] : Any[]
    params = Any[Meta.isexpr(p, :(<:)) ? p.args[1] : p for p in params]
    for a in x.args[3].args
        Meta.isexpr(a, :(=), 2) && (a = a.args[1])                      # @kwdef
        Meta.isexpr(a, :(::), 2) && a.args[1] isa Symbol || continue
        t = a.args[2]
        (names_function(t) || is_parameter(t, params)) && push!(fields, a.args[1])
    end
    return nothing
end
"The names of the fields that can hold a function, of every struct in `trees`."
function function_fields(trees)::Set{Symbol}
    fields = Set{Symbol}()
    for (_, tree) in trees
        walk(x -> Meta.isexpr(x, :struct) && struct_fields!(fields, x), tree)
    end
    return fields
end

"The name a definition gives its method, and its body; `nothing` for what defines none."
function definition(x::Expr)
    Meta.isexpr(x, (:function, :macro, :(=)), 2) || return nothing
    sig = x.args[1]
    while Meta.isexpr(sig, (:where, :(::)))
        sig = sig.args[1]
    end
    Meta.isexpr(sig, :call) || return nothing
    name = sig.args[1]
    Meta.isexpr(name, :(.), 2) && (name = name.args[2].value)
    return (name isa Symbol ? name : Symbol(string(name)), x.args[2])
end

"The field a function is read from in `x`: `a.f`, `a.f[i]`, `a.f::T`, a local set to one of those; `nothing` for anything else."
field_read(x, fields, locals)::Union{Nothing, Symbol} = nothing
field_read(x::Symbol, fields, locals)::Union{Nothing, Symbol} = get(locals, x, nothing)
function field_read(x::Expr, fields, locals)::Union{Nothing, Symbol}
    if Meta.isexpr(x, :(.), 2) && x.args[2] isa QuoteNode
        root, name = x.args[1], x.args[2].value
        root isa Symbol && isdefined(X, root) && getfield(X, root) isa Module &&
            return nothing
        name in fields || return nothing
        # the record of a pointer has its function in `f`: the field that holds the pointer says more
        outer = name === :f ? field_read(root, fields, locals) : nothing
        return outer === nothing ? name : outer
    elseif Meta.isexpr(x, (:(::), :ref))
        return field_read(x.args[1], fields, locals)
    elseif Meta.isexpr(x, :if)
        a = field_read(x.args[2], fields, locals)
        return a === nothing ? field_read(x.args[3], fields, locals) : a
    end
    return nothing
end

"""
Adds the calls in one definition to `out`, as `(file, function, field, result, helper)`: the last two are `nothing` for a plain call.
"""
function calls_of!(out, file, name, body, fields)::Nothing
    locals = Dict{Symbol, Union{Nothing, Symbol}}()
    walk(body) do x
        Meta.isexpr(x, :(=), 2) || return nothing
        lhs = x.args[1]
        Meta.isexpr(lhs, :(::), 2) && (lhs = lhs.args[1])
        lhs isa Symbol || return nothing
        field = field_read(x.args[2], fields, locals)
        field === nothing || (locals[lhs] = field)
    end
    walk(body) do x
        Meta.isexpr(x, :call) || return nothing
        callee = x.args[1]
        if callee === :callField                      # with a field or not: each one is to be listed
            field = field_read(x.args[3], fields, locals)
            push!(out, (file, name, field, string(x.args[2]), callee))
        elseif callee === :callSend || callee === :callGet
            field = field_read(x.args[2], fields, locals)
            result = callee === :callSend ? "status" : "PceAny"
            field === nothing || push!(out, (file, name, field, result, callee))
        elseif callee == :(Base.invokelatest)
            push!(out, (file, name, nothing, nothing, :invokelatest))
        else
            field = field_read(callee, fields, locals)
            field === nothing || push!(out, (file, name, field, nothing, nothing))
        end
    end
    return nothing
end

"What holds definitions at the top of a file; anything else there is code that runs as the file loads."
const CONTAINERS = (
    :toplevel, :module, :block, :macrocall, :struct, :if, :elseif, :for, :let, :try
)
"Every call in `trees` (file => parsed text) through a field; the outermost definition around it gives the name, or `toplevel`."
function field_calls(trees, fields)::Vector{Any}
    out = Any[]
    function visit(file, x)
        x isa Expr || return nothing
        d = definition(x)
        if d !== nothing
            calls_of!(out, file, d[1], d[2], fields)
        elseif x.head in CONTAINERS
            foreach(a -> visit(file, a), x.args)
        else
            calls_of!(out, file, :toplevel, x, fields)
        end
        return nothing
    end
    foreach(p -> visit(p.first, p.second), trees)
    return out
end

"The parsed files of the folder `src`, by their names in it."
function parsed_files(src::String)::Vector{Pair{String, Any}}
    trees = Pair{String, Any}[]
    for (dir, _, files) in walkdir(src), file in files
        endswith(file, ".jl") || continue
        path = joinpath(dir, file)
        name = replace(relpath(path, src), '\\' => '/')
        push!(trees, name => Meta.parseall(read(path, String); filename=path))
    end
    return trees
end
