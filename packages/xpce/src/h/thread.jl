# UPSTREAM: swipl-devel packages/xpce/src/h/thread.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2025, SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

"A method being resolved, on the C stack of ker/passing.c."
abstract type bind_frame end
# PORT: thread.h thread_data
"""
What C keeps per thread: `varEnvironment` is `TheThreadData().var_environment`, `CurrentGoal` `.current_goal`, `TheServiceMode`
`.service_mode`, `MaxGoalDepth` `.max_goal_depth`, `BindingMethods` `.binding`, `AnswerStack` `.answer_stack`.
"""
mutable struct thread_data
    current_goal::Union{Nothing, pce_goal}
    var_environment::Union{Nothing, var_environment}
    service_mode::Int              # PCE_EXEC_*
    max_goal_depth::Int            # Max recursion level
    binding::Union{Nothing, bind_frame}    # Methods being resolved
    const answer_stack_base_cell::to_cell
    answer_stack::to_cell
    answer_table::answer_table
    answer_high::AnswerMark
end
"C's `__thread ThreadData pce_thread_data`, one per task; `createPceThreadData` (ker/thread.c) fills it at the first use."
const pce_thread_data = OncePerTask{thread_data}(() -> createPceThreadData())
# PORT: thread.h TheThreadData
@inline TheThreadData()::thread_data = pce_thread_data()
