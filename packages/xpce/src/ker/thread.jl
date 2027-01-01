# UPSTREAM: swipl-devel packages/xpce/src/ker/thread.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2025, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# What xpce keeps per thread (h/thread.h): made at the first use by a task, dropped when the task ends.

# PORT: thread.c createPceThreadData
"""
The data of a task that has none yet. `TheThreadData()` calls it and stores the result, so the answer stack is set here as
C's `initAnswerStack()` does, which asks `TheThreadData()` itself.
"""
@pce function createPceThreadData()::thread_data
    base = to_cell(nothing, nothing, nothing, 1)

    return thread_data(
        nothing,                                # current_goal
        nothing,                                # var_environment
        PCE_EXEC_USER,
        NO_MAX_GOAL_DEPTH,
        nothing,                                # binding
        base,
        base,                                   # answer_stack
        answer_table(Union{Nothing, to_cell}[], 0, 0),
        1                                       # answer_high
    )
end

# PORT: thread.c destroyPceThreadData
"Should be called through PL_thread_at_exit()"
@pce function destroyPceThreadData()::Nothing
    if haskey(task_local_storage(), pce_thread_data)
        destroyAnswerStack()
        delete!(task_local_storage(), pce_thread_data)
    end
end
