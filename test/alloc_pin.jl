# ORIGINAL: how a test pins that a call allocates nothing (S13MAINRED); no swipl-devel counterpart.
# A pin "this call allocates nothing". `@allocated` is the difference of `jl_gc_get_total_bytes`, a counter of the whole process: what
# another task allocates meanwhile (a gc thread an earlier test file left at work) is counted too. That only adds bytes, and an
# allocation the call itself makes each time is in every sample, so the least of five reads the call's own.

"The least of the bytes five evaluations of `ex` allocate. `ex` must be one that may be evaluated again (a warm call)."
macro lk_least_allocated(ex)
    return :(minimum(_ -> @allocated($(esc(ex))), 1:5))
end
