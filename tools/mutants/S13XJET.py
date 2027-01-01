# ORIGINAL: S13XJET — no swipl-devel counterpart.
# tools/mutants/S13XJET.py — the mutation list of the calls the analysis of xpce found without a method.
# Run in CI by tools/mutate_ci.py; each `old` occurs EXACTLY once. The arms of h/objects.jl have no mutant: without one the
# error is the same MethodError. The subscripts' assertions have none either: a NULL pointer fails with and without them.

TARGETS = [
    "packages/xpce/test/test_interface.jl",
    "packages/xpce/test/test_passing.jl",
]
ITF, PASSING = ([t] for t in TARGETS)
PASSING_JL = "packages/xpce/src/ker/passing.jl"
FILE_JL = "packages/xpce/src/unx/file.jl"

MUTANTS = [
    dict(id="XJ0 an event by value has no method (KILL: test_interface.jl, an event that is no call of in_pce_thread/1)",
         file="packages/xpce/swipl/pcecall.jl", targets=ITF, old="function sdl_call_event(event::Union{Ptr{Cvoid}, SDL_Event})::Bool",
         new="function sdl_call_event(event::Ptr{Cvoid})::Bool"),
    dict(id="XJ1 a get function takes the view of the further arguments (KILL: test_passing.jl, a function object)",
         file=PASSING_JL, targets=PASSING,
         old="""av = codeArguments(g, rawptr(cv))
                        addCodeReference(cv)

                        @withReceiver g.receiver m.context begin
                            fval = getForwardFunctionv""",
         new="""av = codeArguments(g, cv)
                        addCodeReference(cv)

                        @withReceiver g.receiver m.context begin
                            fval = getForwardFunctionv"""),
    dict(id="XJ2 a procedure takes the view of the further arguments (KILL: test_passing.jl, a method without a value)",
         file=PASSING_JL, targets=PASSING,
         old="""av = codeArguments(g, rawptr(cv))
                        addCodeReference(cv)

                        @withReceiver g.receiver m.context begin
                            rval = forwardCodev""",
         new="""av = codeArguments(g, cv)
                        addCodeReference(cv)

                        @withReceiver g.receiver m.context begin
                            rval = forwardCodev"""),
    dict(id="XJ3 the answer of isSavedObject() is a Bool (KILL: test_passing.jl, a saved chain keeps the hyper)",
         file="packages/xpce/src/rel/hyper.jl", targets=PASSING,
         old="if isSavedObject(h.from) !== nothing && isSavedObject(h.to) !== nothing",
         new="if isSavedObject(h.from) && isSavedObject(h.to)"),
    dict(id="XJ4 the copy is made with an unsigned mode (KILL: test_passing.jl, the octal modes)", file=FILE_JL, targets=PASSING,
         old="O_BINARY | O_CREAT | O_TRUNC, Int(0o666))", new="O_BINARY | O_CREAT | O_TRUNC, 0o666)"),
    dict(id="XJ5 the backup is made with an unsigned mode (KILL: test_passing.jl, the octal modes)", file=FILE_JL, targets=PASSING,
         old="open_unx(new_, O_WRONLY | O_CREAT | O_TRUNC, Int(0o666))", new="open_unx(new_, O_WRONLY | O_CREAT | O_TRUNC, 0o666)"),
    dict(id="XJ6 a directory is made with an unsigned mode (KILL: test_passing.jl, the octal modes)",
         file="packages/xpce/src/unx/directory.jl", targets=PASSING,
         old="mkdir_unx(nameToFN(d.path), Int(0o777))", new="mkdir_unx(nameToFN(d.path), 0o777)"),
]
