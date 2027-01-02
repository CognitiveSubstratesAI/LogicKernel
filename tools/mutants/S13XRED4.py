# S13XRED4: the repairs of xpce's NULL-able slot methods (packages/xpce/src/h/objects.jl) and of the wake at a child's end (unx/process.jl).
TV = ["packages/xpce/test/test_vector.jl"]
TP = ["packages/xpce/test/test_process.jl"]
TARGETS = TV + TP

F = 'packages/xpce/src/h/objects.jl'


def m(n, what, file, old, new, targets):
    return dict(id='S13XRED4-%s %s' % (n, what), file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m(1, 'a field that may be NULL reads its word without its type', F,
      'return w === nothing ? nothing : slotword(Base.nonnothingtype(U), w)',
      # only outside a build: the build itself reads such fields, and a tree that does not load has no verdict
      'return w === nothing ? nothing : ccall(:jl_generating_output, Cint, ()) == 0 ? w : slotword(Base.nonnothingtype(U), w)', TV),
    m(2, 'a field that may be NULL is not set', F,
      'v === nothing ? (o.slots[i + 1] = nothing) : slotset!(Base.nonnothingtype(U), o, i, v)',
      'v === nothing ? (o.slots[i + 1] = nothing) : ccall(:jl_generating_output, Cint, ()) == 0 || slotset!(Base.nonnothingtype(U), o, i, v)', TV),
    m(3, 'no thread runs the loop that watches SIGCHLD', 'packages/xpce/src/unx/process.jl',
      '                start_child_watch_thread(loop)\n', '', TP),
]
