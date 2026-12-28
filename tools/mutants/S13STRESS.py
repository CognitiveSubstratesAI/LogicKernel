# ORIGINAL: S13STRESS's mutant list, locks taken away from the tables that threads share - no swipl-devel counterpart. NOTHING was run
# when this list was written.
#   tools/mutate.sh run tools/mutants/S13STRESS.py
# S13R1110I: the targets are white-box tests that hold the lock while a second task calls the function that must take it, so each row fails
# in every run. The stress files (test/thread/test_s13stress_swipl.jl, test/library/test_s13stresspkg_swipl.jl) are no target: only two threads
# that meet kill a row there, so a survivor proved nothing. The id names the stress row that should see it.
#   tools/mutate.sh run tools/mutants/S13STRESS.py
T = "test/thread/test_th1b_locks.jl"
TR = "test/library/test_s13rdf13_wb.jl"
TY = "test/library/test_yaml_events.jl"
TC = "test/library/test_pcre_blob.jl"
TARGETS = [T, TR, TY, TC]
TH = "src/pl-thread.jl"
I = "src/pl-incl.jl"
F = "src/pl-funct.jl"
RT = "packages/semweb/rdf_db_types.jl"
RS = "packages/semweb/snapshot.jl"
Y = "packages/yaml/yaml4pl.jl"
P = "packages/pcre/pcre4pl.jl"


def m(id, row, file, old, new, target=T):
    return dict(id="S13STRESS-" + id + " (LIKELY " + row + ")", file=file, old=old, new=new, targets=[target])


def unlocked(lock, body, indent="    "):
    old = indent + "lock(" + lock + ")\n" + indent + "try\n" + body + indent + "finally\n" + indent + "    unlock(" + lock + ")\n" + indent + "end\n"
    return old, body


# PL_LOCK, PL_TRYLOCK and PL_UNLOCK (src/pl-thread.jl); `skip` makes the three do nothing for one lock
def primitives(lock):
    skip = "    id == " + lock + " && return " if lock else None
    return (
        "function PL_LOCK(gd::PL_global_data, id::Int)::Nothing\n" + (skip + "nothing\n" if skip else "")
        + "    (id == L_THREAD || gd.thread_enabled) && countingMutexLock(gd.mutexes[id + 1])\n"
        "    return nothing\n"
        "end\n"
        "\n"
        "# PORT: pl-thread.h PL_TRYLOCK\n"
        "# SYNC: 10.1.21\n"
        "\"`PL_TRYLOCK(id)`: take the L_* mutex `id` under the same condition as `PL_LOCK`; false when it is held (pl-thread.h).\"\n"
        "function PL_TRYLOCK(gd::PL_global_data, id::Int)::Bool\n" + (skip + "true\n" if skip else "")
        + "    (id == L_THREAD || gd.thread_enabled) || return true\n"
        "    return countingMutexTryLock(gd.mutexes[id + 1])\n"
        "end\n"
        "\n"
        "# PORT: pl-thread.h PL_UNLOCK\n"
        "# (pl-thread.h:326 at the pin)\n"
        "\"`PL_UNLOCK(id)`: release the L_* mutex `id` under the same condition as `PL_LOCK` (pl-thread.h).\"\n"
        "function PL_UNLOCK(gd::PL_global_data, id::Int)::Nothing\n" + (skip + "nothing\n" if skip else "")
        + "    (id == L_THREAD || gd.thread_enabled) && countingMutexUnlock(gd.mutexes[id + 1])\n"
    )


def dead(n, lock, rows):
    return m(str(n) + " the lock " + lock + " does nothing", rows, TH, primitives(None), primitives(lock))


MUTANTS = [
    dead(1, "L_FLAG", "flag_counter"),
    dead(2, "L_RECORD", "record, record_erase"),
    dead(3, "L_MODULE", "module, import"),
    dead(4, "L_OP", "op_shared"),
    dead(5, "L_FILE", "stream_alias"),
    dead(6, "L_OS", "tmp_file"),
    dead(7, "L_LOCALE", "locale"),
    dead(8, "L_UMUTEX", "mutex_alias, mutex_own"),
    dead(9, "L_SRCFILE", "load_once, reload"),
    dead(10, "L_PREDICATE", "dyn_add, dyn_index, dyn_retract"),
    dead(11, "L_GENERATION", "dyn_add, dyn_retract"),
    m("12 name_table: a value is stored without the lock", "module, load_once", I,
      ")::name_table{K, P} where {K, P}\n" + unlocked("t.lock", "        _procedure_put!(t, name, value)\n")[0],
      ")::name_table{K, P} where {K, P}\n        _procedure_put!(t, name, value)\n"),
    m("13 registry_add!: the number is read without the lock", "stream_alias", I,
      *unlocked("a.lock", "        push!(a, x)\n        return @atomic :monotonic a.count\n")),
    m("14 lookupFunctorDef makes a functor without the lock", "functor", F,
      *unlocked("functors.lock", "        f = find_functor_locked(functors, atom, arity)\n"
                "        if f !== nothing\n"
                "            @atomic f.references |= FUNCTOR_PERMANENT_REF\n"
                "        else\n"
                "            f = create_functor(functors, atom, arity, FUNCTOR_PERMANENT_REF, ld)\n"
                "        end\n")),
    m("15 a volatile functor is made without the lock", "functor", F,
      *unlocked("functors.lock", "        f = find_functor_locked(functors, atom, arity)\n"
                "        if f === nothing\n"
                "            f = create_functor(functors, atom, arity, UInt32(0), ld)\n"
                "            new = true\n"
                "        end\n"
                "        publish_volatile_functor(ld, f.functor)\n")),
    # the repairs of S13THIN9 and S13THIN10, as their own lists take them back
    m("20 rdf alloc_foreign_state!: no lock (S13THIN9-1)", "rdf_add, rdf_same", RT,
      *unlocked("p.lock", "        return alloc_foreign_state!(p.pool)\n"), TR),
    m("21 rdf free_foreign_state!: no lock (S13THIN9-2)", "rdf_add, rdf_same", RT,
      *unlocked("p.lock", "        return free_foreign_state!(p.pool, i)\n"), TR),
    m("22 rdf_state: no lock (S13THIN9-3)", "rdf_add, rdf_same", RT,
      *unlocked("p.lock", "        return p.pool.states[i]\n"), TR),
    m("23 rdf_set_state!: no lock (S13THIN9-4)", "rdf_add, rdf_same", RT,
      *unlocked("p.lock", "        p.pool.states[i] = s\n        return nothing\n"), TR),
    m("24 new_snapshot: the number is taken before the lock (S13THIN9-5)", "rdf_trans", RS,
      "    lock(db.lock_misc)\n    try\n        # the number is taken under the lock: two threads must not get one number\n"
      "        id = length(db.snapshots.table) + 1\n",
      "    id = length(db.snapshots.table) + 1\n    lock(db.lock_misc)\n    try\n", TR),
    m("25 yaml_emitter_add!: no lock (S13THIN10-1)", "yaml", Y, *unlocked("gd.yaml_emitters_lock", "        gd.yaml_emitters[ref.emitter] = ref\n"), TY),
    m("26 yaml_emitter_at: no lock (S13THIN10-2)", "yaml", Y, *unlocked("gd.yaml_emitters_lock", "        return gd.yaml_emitters[bytes]\n"), TY),
    m("27 yaml_emitter_drop!: no lock (S13THIN10-3)", "yaml", Y, *unlocked("gd.yaml_emitters_lock", "        delete!(gd.yaml_emitters, bytes)\n"), TY),
    m("28 re_blob_bytes: the number is the length, no lock (S13THIN10-4)", "pcre", P,
      "    re.serial = registry_add!(gd.pcre_regexes, re) ", "    re.serial = length(push!(gd.pcre_regexes, re)) ", TC),
]
