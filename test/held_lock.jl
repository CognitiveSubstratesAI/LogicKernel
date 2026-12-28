# ORIGINAL: LK-ONLY — a helper of the white-box tests of shared tables: whether an operation waits for a lock that another task holds.
# No fixed sleep: the holder goes on as soon as somebody waits for its lock or the operation is over.
"Whether a task waits for the lock `l` (Julia's base/lock.jl: the `PARKED_BIT` of `havelock`)."
lock_awaited(l::ReentrantLock)::Bool = (@atomic :acquire l.havelock) & 0x02 != 0x00

"""
Call `f()` while another task holds the locks `ls`: (whether `f` waited for one of them, its value). The holder gives them up when `f`
waits, when `f` is over, or after a minute.
"""
function while_held(f, ls::ReentrantLock...)
    ready = Threads.Event()
    over = Threads.Atomic{Bool}(false)
    holder = Threads.@spawn begin
        foreach(lock, ls)
        notify(ready)
        try
            timedwait(() -> over[] || any(lock_awaited, ls), 60.0; pollint=0.001)
            any(lock_awaited, ls)
        finally
            foreach(unlock, ls)
        end
    end
    wait(ready)
    value = try
        f()
    finally
        over[] = true
    end
    return fetch(holder)::Bool, value
end
