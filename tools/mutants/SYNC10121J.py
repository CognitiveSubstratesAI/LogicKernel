# ORIGINAL: the mutant list of the message queues and thread predicates of the upstream sync 10.1.20 -> 10.1.21 (swipl-devel V10.1.21, pl-thread.c); the
# list itself is the kernel's own. tools/mutants/SYNC10121J.py: each id names the testset that kills it. NOTHING was run when this list was written.
# No row: the unlocked wakeup of get_message (it needs a frozen goal that uses the queue), the new look at `interactor_query` in engine_post/2 (another
# thread's destroy), PL_set_engine's idleLocalSweep, the L_THREAD of is_message_queue/1.
TARGETS = [
    "test/core_lang/test_sync10121_queue.jl",
    "test/core_lang/test_thr_t7_class_a_swipl.jl",
    "test/core_lang/test_thra26_swipl.jl",
    "test/core_lang/test_thr_a15_swipl.jl",
]
T = 'src/pl-thread.jl'


def m(id, old, new):
    return dict(id=id, file=T, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m('SYJ-Q1 get_message takes a claimed message (KILL qu01)', '            if msgp.claimed                             # another', '            if false                             # another'),
    m('SYJ-Q2 peek_message sees a claimed message (KILL qu01)', '        if msgp.claimed ||   ', '        if false ||   '),
    m('SYJ-Q3 a pinned queue is freed (KILL qu02)', ' || queue.pins != 0) &&', ') &&'),
    m('SYJ-Q4 unpinning does not free (KILL qu02)', '    release_message_queue(queue)                        # may free the queue', '    unlock(queue.mutex)'),
    m('SYJ-Q5 the collector frees a pinned queue (KILL qu03)', '            qq.pins != 0 && return false                # see', '            # see'),
    m('SYJ-Q6 a bound taken away wakes nobody (KILL qu04)', '                if (mx == 0 || mx % UInt > omax % UInt) &&', '                if mx % UInt > omax % UInt &&'),
    m('SYJ-Q7 one writer is woken (KILL qu04)', '                    cv_broadcast(q.drain_var)                    # Queue drained', '                    cv_signal(q.drain_var)                    # Queue drained'),
    m('SYJ-Q8 a writer waits on a queue without a bound (KILL qu04)', '        while queue.max_size != 0 && queue.size', '        while queue.size'),
    m('SYJ-E1 the enumeration does not pin (KILL qu05)', '                            found = q\n                            pin_message_queue(q)\n', '                            found = q\n                            q.pins += 0\n'),
    m('SYJ-E2 a destroyed queue is enumerated (KILL qu05)', '                        if !q.destroyed\n                            found = q', '                        if true\n                            found = q'),
    m('SYJ-E3 the last queue stays pinned (KILL qu05)', '        unpin_message_queue(q::message_queue{T})\n        state.q = nothing', '        state.q = nothing'),
    m('SYJ-E4 a cut releases nothing (KILL qu06)', '        done_qstate(ld, PL_foreign_context_address(PL__ctx))     # free', '        # free'),
    m('SYJ-E5 the queue of the first argument is not pinned (KILL qu06)', '            pin_message_queue(q0)                                # the', '            # the'),
    m('SYJ-S1 the class of a thread that ended is set (KILL qu07)',
      '''                tld = info === ld.thread_info ? ld : _acquire_ldata(ld, info)
                if tld === nothing                  # the thread may exit
                    return if PL_error(ld, ERR_EXISTENCE, mk_sym(T, :thread), A1)
                        FTRUE
                    else
                        FFALSE
                    end
                end
                return if set_thread_class''',
      '''                tld = ld
                return if set_thread_class'''),
    m('SYJ-S2 the alias goes to the calling thread (KILL qu07)', 'return if aliasThread!(ld, info.pl_tid, mk_sym(T, :thread), alias::T)', 'return if aliasThread!(ld, PL_thread_self(ld), mk_sym(T, :thread), alias::T)'),
    m('SYJ-X1 a detached thread is joined (KILL qu08)', '!info.is_engine && info.has_tid && !info.detached &&', '!info.is_engine && info.has_tid &&'),
    m('SYJ-X2 an engine is joined (KILL qu08)', '!info.is_engine && info.has_tid && !info.detached &&', 'info.has_tid && !info.detached &&'),
    m('SYJ-X3 a thread that succeeded is not joined (KILL qu08)', '            if st == PL_THREAD_SUCCEEDED || st == PL_THREAD_FAILED', '            if st == PL_THREAD_FAILED'),
]
