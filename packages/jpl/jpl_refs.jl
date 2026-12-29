# UPSTREAM: swipl-devel packages/jpl/src/main/c/jpl.c @ 4acce94b5e80
# CLASS: code
# COPYRIGHT: Copyright (c)  2004-2026, Paul Singleton
#
# S13JPL3 (packages/jpl/src/main/c/jpl.c, lines 459-547 and 1034-1481): the `jref` blob, the Java strings as atoms,
# the table of the interned references and its three predicates.
#
# The differences from upstream, cited by number below:
# (1) jpl.c is not compiled: the JVM is reached by `ccall` through the function table of the `JNIEnv`.
# (2) the C statics are `jpl_statics`, the first argument; `ld` is the second one where terms or atoms are touched.
# (3) a C out-argument with a boolean result is the result, or `nothing` for FALSE.
# (4) the fixed-arity predicates use the varargs convention; atoms and functors are made where they are used.
# (5) the `DEBUG()` messages are not written.
# (6) a buffer is a `Vector` of the size needed: no stack buffer of `FASTJCHAR` and no `malloc` that can fail.
# (7) NOT RUN with a JVM.

#                    ******************************
#                    *         JREF SYMBOL        *
#                    ******************************

# ORIGINAL (S13JPL3): upstream's `PL_blob_data(jref, NULL, NULL)->iref`: the `jref_handle` is the blob's bytes.
"The reference that the blob bytes `b` of a `jref` hold."
function _iref_of_bytes(b::Vector{UInt8})::jpl_pointer
    return reinterpret(jpl_pointer, b)[1]
end

# PORT: jpl.c write_jref_handle
"Write the `jref` blob `aref` as `<jref>(0x...)`."
function write_jref_handle(
    ld::PL_local_data{T}, s::IOSTREAM, aref::word, flags::Int
)::Bool where {T}
    iref = _iref_of_bytes(PL_blob_data(ld.atoms, aref)[1]::Vector{UInt8})
    Sfprintf(s, "<jref>(%p)", iref)
    return true
end

# PORT: jpl.c release_jref_handle
# DIVERGES: (5)
"The atom garbage collector's hook: drop the interned reference of the `jref` blob `aref`."
function release_jref_handle(ld::PL_local_data{T}, aref::word)::Bool where {T}
    jpl = _query_gd(ld).jpl
    iref = _iref_of_bytes(PL_blob_data(ld.atoms, aref)[1]::Vector{UInt8})
    env = jni_env(jpl)
    if env != C_NULL
        jni_free_iref(jpl, ld, env, iref)
    end
    return true
end

# PORT: jpl.c save_jref
"A `jref` cannot be saved: warn and fail."
function save_jref(ld::PL_local_data{T}, aref::word, fd::IOSTREAM)::Bool where {T}
    iref = _iref_of_bytes(PL_blob_data(ld.atoms, aref)[1]::Vector{UInt8})
    address = string("0x", string(reinterpret(UInt, iref); base=16))
    return PL_warning(
        _query_gd(ld), ld, string("Cannot save reference to <jref>(", address, ")")
    )
end

# PORT: jpl.c load_jref
"The `load` hook of a `jref`: the text atom `<saved-jref-handle>`."
function load_jref(ld::PL_local_data, fd::IOSTREAM)::word
    return lookupAtom(_query_gd(ld).atoms, Vector{UInt8}(codeunits("<saved-jref-handle>")))
end

# PORT: jpl.c jref_blob
# SYNC: 10.1.21 (packages-jpl 1c86cd0)
# DIVERGES: `PL_BLOB_MAGIC` is the Julia type.
"""
The blob type of a reference to a Java object: unique by the reference, named `jref`. References are thread-local
blobs: the thread that creates them reclaims them in its own sweep, which also runs the release hook in a thread that is
attached to the JVM. Another thread that refers to the same Java object finds the blob and promotes it.
"""
const jref_blob = PL_blob_t(
    PL_BLOB_UNIQUE | PL_BLOB_LOCAL, "jref", release_jref_handle, nothing, write_jref_handle,
    nothing,
    save_jref, load_jref
)

# PORT: jpl.c jni_tag_to_iref
# DIVERGES: (2), (3)
"The reference of the `jref` blob `a`; `nothing` if `a` is not one."
function jni_tag_to_iref(
    jpl::jpl_statics, ld::PL_local_data{T}, a::T
)::Union{Nothing, jpl_pointer} where {T}
    data, _, type = PL_blob_data(ld.atoms, _atom_word!(ld, a))
    if data !== nothing && type === jref_blob
        return _iref_of_bytes(data)
    end
    return nothing
end

#                    ******************************
#                    *     REFERENCES, STRINGS    *
#                    ******************************

# PORT: jpl.c jni_free_iref
# DIVERGES: (2), (5); the failure of `jni_tidy_iref_type_cache` is only reported by `DEBUG()`.
"Delete the interned reference `iref` and what Prolog cached of it; false if it is not in the table."
function jni_free_iref(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}, iref::jpl_pointer
)::Bool where {T}
    if jni_hr_del(jpl, env, iref)
        jni_tidy_iref_type_cache(jpl, ld, iref)
        jpl.hr_del_count += 1
        return true
    end
    return false
end

# PORT: jpl.c jni_String_to_text
# SYNC: 10.1.21 (packages-jpl 1c86cd0)
# DIVERGES: (2), (3), (6). Upstream's `a` that is not NULL is `t == 0` here, and the atom is the second result.
"""
Convert the Java String `s` to an atom. If `t` is 0 the atom is the second result, else `t` is unified with it, which
makes a new atom thread-local, and the second result is `nothing`. The first result is false if `s` is null.
"""
function jni_String_to_text(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}, s::jobject, t::term_t
)::Tuple{Bool, Union{Nothing, T}} where {T}
    s == C_NULL && return (false, nothing)

    len = Int(
        ccall(
            jni_function(env, jni_env_slot.GetStringLength),
            jsize,
            (Ptr{Cvoid}, jobject),
            env,
            s
        )
    )
    jcp = ccall(
        jni_function(env, jni_env_slot.GetStringChars), Ptr{jchar},
        (Ptr{Cvoid}, jobject, Ptr{jboolean}), env, s, C_NULL
    )

    wp = Vector{UInt32}(undef, len)
    wpi = 0
    jcpi = 1
    while jcpi <= len
        c = Int(unsafe_load(jcp, jcpi))
        if IS_UTF16_LEAD(c) && jcpi < len && IS_UTF16_TRAIL(Int(unsafe_load(jcp, jcpi + 1)))
            wp[wpi += 1] = utf16_decode(c, Int(unsafe_load(jcp, jcpi + 1))) % UInt32
            jcpi += 1
        else
            wp[wpi += 1] = c % UInt32
        end
        jcpi += 1
    end
    resize!(wp, wpi)
    a::Union{Nothing, T} = nothing
    if t == 0
        a = PL_new_atom_wchars(ld, wpi, wp)
        rc = a !== nothing
    else
        rc = PL_unify_wchars(ld, t, PL_ATOM, wpi, wp)
    end

    ccall(
        jni_function(env, jni_env_slot.ReleaseStringChars), Cvoid,
        (Ptr{Cvoid}, jobject, Ptr{jchar}), env, s, jcp
    )
    return (rc, a)
end

# PORT: jpl.c jni_String_to_atom
# DIVERGES: (2), (3)
"The atom of the Java String `s`; `nothing` if `s` is null."
function jni_String_to_atom(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}, s::jobject
)::Union{Nothing, T} where {T}
    return jni_String_to_text(jpl, ld, env, s, 0)[2]
end

# PORT: jpl.c jni_unify_String
# SYNC: 10.1.21 (packages-jpl 1c86cd0)
# DIVERGES: (2)
"Unify `t` with the atom of the Java String `s`; false if `s` is null."
function jni_unify_String(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}, s::jobject, t::term_t
)::Bool where {T}
    return jni_String_to_text(jpl, ld, env, s, t)[1]
end

# ORIGINAL (S13JPL3): upstream's `(*env)->NewString` call, made in four places.
"A new Java String of the UTF-16 units `js`; `nothing` if the JVM gives null."
function _NewString(env::Ptr{Cvoid}, js::Vector{jchar})::Union{Nothing, jobject}
    obj = ccall(
        jni_function(env, jni_env_slot.NewString), jobject,
        (Ptr{Cvoid}, Ptr{jchar}, jsize), env, js, length(js) % jsize
    )
    return obj == C_NULL ? nothing : obj
end

# PORT: jpl.c jni_new_string
# DIVERGES: (2), (3), (6)
"A new Java String of the first `len` bytes of `s`, each one a character."
function jni_new_string(
    jpl::jpl_statics, env::Ptr{Cvoid}, s::AbstractVector{UInt8}, len::Int
)::Union{Nothing, jobject}
    js = Vector{jchar}(undef, len)
    for i in 1:len
        js[i] = jchar(s[i])
    end
    return _NewString(env, js)
end

# PORT: jpl.c jni_new_wstring
# DIVERGES: (2), (3), (6)
"A new Java String of the first `len` code points of `s`."
function jni_new_wstring(
    jpl::jpl_statics, env::Ptr{Cvoid}, s::AbstractVector{UInt32}, len::Int
)::Union{Nothing, jobject}
    js = sizehint!(jchar[], len * 2)
    for i in 1:len
        utf16_put_jchar(js, Int(s[i]))
    end
    return _NewString(env, js)
end

# PORT: jpl.c jni_atom_to_String
# DIVERGES: (2), (3)
"A new Java String of the text of the atom `a`; `nothing` if it has none."
function jni_atom_to_String(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}, a::T
)::Union{Nothing, jobject} where {T}
    narrow = PL_atom_nchars(ld, a)
    if narrow !== nothing
        return jni_new_string(jpl, env, narrow[2], narrow[1])
    end
    wide = PL_atom_wchars(ld, a)
    if wide !== nothing
        return jni_new_wstring(jpl, env, wide[2], wide[1])
    end
    return nothing
end

# PORT: jpl.c jni_string_to_String
# DIVERGES: (2), (3)
"A new Java String of the atom or string `t`; `nothing` if `t` is neither."
function jni_string_to_String(
    jpl::jpl_statics, ld::PL_local_data{T}, env::Ptr{Cvoid}, t::term_t
)::Union{Nothing, jobject} where {T}
    narrow = PL_get_nchars(ld, t, CVT_ATOM | CVT_STRING)
    if narrow !== nothing
        return jni_new_string(jpl, env, narrow[2], narrow[1])
    end
    wide = PL_get_wchars(ld, t, CVT_ATOM | CVT_STRING)
    if wide !== nothing
        return jni_new_wstring(jpl, env, wide, length(wide))
    end
    return nothing
end

# PORT: jpl.c jni_tag_to_iref_plc
# DIVERGES: (4)
"`jni_tag_to_iref(+Tag, -Iref)`."
function jni_tag_to_iref_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    a = PL_get_atom(ld, PL__t0)
    a === nothing && return FFALSE
    iref = jni_tag_to_iref(_query_gd(ld).jpl, ld, a)
    iref === nothing && return FFALSE
    return PL_unify_integer(ld, PL__t0 + 1, iref) ? FTRUE : FFALSE
end

#                    ******************************
#                    *        "HASHED REF"        *
#                    ******************************

# PORT: jpl.c jni_hr_info_plc
# DIVERGES: (4)
"`jni_hr_info(-Count, -Added, -Found, -Deleted)`: the counts of the reference table."
function jni_hr_info_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    jpl = _query_gd(ld).jpl
    table = jpl.hr_table
    ok =
        PL_unify_integer(ld, PL__t0, table === nothing ? 0 : table.count) &&
        PL_unify_int64(ld, PL__t0 + 1, jpl.hr_add_count) &&
        PL_unify_int64(ld, PL__t0 + 2, jpl.hr_old_count) &&
        PL_unify_int64(ld, PL__t0 + 3, jpl.hr_del_count)
    return ok ? FTRUE : FFALSE
end

# PORT: jpl.c jni_hr_table_slot
# DIVERGES: (4)
"Unify `t2` with the list of `Hash-Reference` pairs of the chain `slot`."
function jni_hr_table_slot(
    ld::PL_local_data{T}, t2::term_t, slot::Union{Nothing, Hr_Entry}
)::Bool where {T}
    tp = PL_new_term_ref(ld)

    if slot === nothing
        return PL_unify_nil(ld, t2)
    end
    return PL_unify_list(ld, t2, tp, t2) &&
           PL_unify_termv(
               _query_gd(ld), ld, tp,
               (PL_FUNCTOR_CHARS, codeunits("-"), 2,
                   PL_INT, slot.hash,
                   PL_LONG, reinterpret(jpl_pointer, slot.obj))
           ) &&
           jni_hr_table_slot(ld, t2, slot.next)
end

# PORT: jpl.c jni_hr_table_plc
# DIVERGES: (4); where there is no table yet upstream reads a null pointer, here the list is empty.
"`jni_hr_table(-Slots)`: the reference table as a list of its chains."
function jni_hr_table_plc(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    jpl = _query_gd(ld).jpl
    t1 = PL_copy_term_ref(ld, PL__t0)
    t2 = PL_new_term_ref(ld)

    table = jpl.hr_table
    if table !== nothing
        for i in 1:(table.length)
            if !PL_unify_list(ld, t1, t2, t1) || !jni_hr_table_slot(ld, t2, table.slots[i])
                return FFALSE
            end
        end
    end
    return PL_unify_nil(ld, t1) ? FTRUE : FFALSE
end

# PORT: jpl.c jni_hr_create
"Create an empty table of `length` slots; false if there is one or `length` is not positive."
function jni_hr_create(jpl::jpl_statics, length::Int)::Bool
    jpl.hr_table === nothing || return false            # table already exists
    length <= 0 && return false                         # unsuitable length
    threshold = trunc(Int, length * JNI_HR_LOAD_FACTOR)
    slots = Vector{Union{Nothing, Hr_Entry}}(nothing, length)
    jpl.hr_table = Hr_Table(0, threshold, length, slots)
    return true
end

# PORT: jpl.c jni_hr_create_default
"Create an empty table of 101 slots."
function jni_hr_create_default(jpl::jpl_statics)::Bool
    return jni_hr_create(jpl, 101)
end

# PORT: jpl.c jni_hr_free_chain_entries
# DIVERGES: the entries are unlinked; the garbage collector frees them.
"Free the chain of entries `ep`."
function jni_hr_free_chain_entries(ep::Union{Nothing, Hr_Entry})::Nothing
    if ep !== nothing
        jni_hr_free_chain_entries(ep.next)
        ep.next = nothing
    end
    return nothing
end

# PORT: jpl.c jni_hr_free_table_chains
"Empty the table `t`."
function jni_hr_free_table_chains(t::Hr_Table)::Nothing
    for index in 1:(t.length)
        jni_hr_free_chain_entries(t.slots[index])
        t.slots[index] = nothing
    end
    t.count = 0
    return nothing
end

# PORT: jpl.c jni_hr_free_table
"Free what the table `t` uses; false if there is none."
function jni_hr_free_table(t::Union{Nothing, Hr_Table})::Bool
    t === nothing && return false                       # table does not exist
    jni_hr_free_table_chains(t)
    return true
end

# PORT: jpl.c HASH_INDEX
"The slot of `hash` in `table`, from 0."
function HASH_INDEX(table::Hr_Table, hash::jint)::Int
    return Int(hash & 0x7fffffff) % table.length
end

# PORT: jpl.c jni_hr_rehash
"Replace the table by one of twice the slots, plus one."
function jni_hr_rehash(jpl::jpl_statics)::Bool
    t0 = jpl.hr_table::Hr_Table                         # old table while building new one from it
    jpl.hr_table = nothing
    if !jni_hr_create(jpl, 2 * t0.length + 1)
        jpl.hr_table = t0
        return false
    end
    table = jpl.hr_table::Hr_Table
    for i in 1:(t0.length)                              # for each slot in *former* table
        ep1 = t0.slots[i]
        while ep1 !== nothing
            ep2 = ep1
            ep1 = ep1.next
            index = HASH_INDEX(table, ep2.hash) + 1
            ep2.next = table.slots[index]
            table.slots[index] = ep2
        end
        t0.slots[i] = nothing
    end
    table.count = t0.count
    jni_hr_free_table(t0)
    return true
end

# PORT: jpl.c jni_hr_hash
# DIVERGES: (1) the `...A` form of the variadic call, with the one argument the method takes; (3)
"`System.identityHashCode(obj)`; `nothing` on a Java exception."
function jni_hr_hash(jpl::jpl_statics, env::Ptr{Cvoid}, obj::jobject)::Union{Nothing, jint}
    args = jvalue[reinterpret(jvalue, obj)]
    hash = @jni_waits ccall(
        jni_function(env, jni_env_slot.CallStaticIntMethodA), jint,
        (Ptr{Cvoid}, jobject, jobject, Ptr{jvalue}), env, jpl.sys_class, jpl.sys_ihc, args
    )
    e = ccall(
        jni_function(env, jni_env_slot.ExceptionOccurred), jobject, (Ptr{Cvoid},), env
    )
    return e == C_NULL ? hash : nothing
end

# PORT: jpl.c jni_hr_add_unlocked
# DIVERGES: (2), (3): the result is the code and the interned reference (0 with `JNI_HR_ADD_FAIL`).
"""
Intern the local reference `lref`: `(JNI_HR_ADD_NEW, iref)` if the object is novel, `(JNI_HR_ADD_OLD, iref)` if it is
already in the table, `(JNI_HR_ADD_FAIL, 0)` if something went wrong.
"""
function jni_hr_add_unlocked(
    jpl::jpl_statics, env::Ptr{Cvoid}, lref::jobject
)::Tuple{Int, jpl_pointer}
    if jpl.hr_table === nothing && !jni_hr_create_default(jpl)
        return (JNI_HR_ADD_FAIL, 0)
    end
    hash = jni_hr_hash(jpl, env, lref)
    hash === nothing && return (JNI_HR_ADD_FAIL, 0)     # System.identityHashCode() failed (?)
    table = jpl.hr_table::Hr_Table
    index = HASH_INDEX(table, hash) + 1
    ep = table.slots[index]
    while ep !== nothing
        if ep.hash == hash
            same = ccall(
                jni_function(env, jni_env_slot.IsSameObject), jboolean,
                (Ptr{Cvoid}, jobject, jobject), env, ep.obj, lref
            )
            if same != 0                                # newly referenced object is already interned
                ccall(
                    jni_function(env, jni_env_slot.DeleteLocalRef), Cvoid,
                    (Ptr{Cvoid}, jobject), env, lref
                )
                return (JNI_HR_ADD_OLD, reinterpret(jpl_pointer, ep.obj))
            end
        end
        ep = ep.next
    end
    if table.count >= table.threshold
        jni_hr_rehash(jpl)
        table = jpl.hr_table::Hr_Table
        index = HASH_INDEX(table, hash) + 1
    end
    # referenced object is novel, and we can add it to table
    gref = ccall(
        jni_function(env, jni_env_slot.NewGlobalRef),
        jobject,
        (Ptr{Cvoid}, jobject),
        env,
        lref
    )
    gref == C_NULL && return (JNI_HR_ADD_FAIL, 0)
    ccall(
        jni_function(env, jni_env_slot.DeleteLocalRef),
        Cvoid,
        (Ptr{Cvoid}, jobject),
        env,
        lref
    )
    table.slots[index] = Hr_Entry(gref, hash, table.slots[index])   # insert at front of chain
    table.count += 1
    return (JNI_HR_ADD_NEW, reinterpret(jpl_pointer, gref))
end

# PORT: jpl.c jni_hr_unlink
# SYNC: 10.1.21 (packages-jpl 04a58cf)
# DIVERGES: (5); upstream's `HrEntry **epp` is the table and the slot `index`, from 1.
"Remove the entry of the reference `iref` from the chain of the slot `index`; false if it is not there."
function jni_hr_unlink(
    env::Ptr{Cvoid}, table::Hr_Table, index::Int, iref::jpl_pointer
)::Bool
    prev::Union{Nothing, Hr_Entry} = nothing
    ep = table.slots[index]
    while ep !== nothing
        if reinterpret(jpl_pointer, ep.obj) == iref     # found the sought entry?
            ccall(
                jni_function(env, jni_env_slot.DeleteGlobalRef), Cvoid,
                (Ptr{Cvoid}, jobject),
                env, ep.obj
            )
            if prev === nothing                         # bypass the entry
                table.slots[index] = ep.next
            else
                prev.next = ep.next
            end
            table.count -= 1
            return true                                 # entry found and removed
        end
        prev = ep
        ep = ep.next
    end
    return false
end

# PORT: jpl.c jni_hr_del_unlocked
# SYNC: 10.1.21 (packages-jpl 04a58cf)
# DIVERGES: (2), (5)
"""
Remove the entry of the reference `iref` and delete its global reference; false if it is not in the table. The entry of
a valid reference is in the slot of its object's `identityHashCode()`; if that cannot be computed every slot is searched.
"""
function jni_hr_del_unlocked(jpl::jpl_statics, env::Ptr{Cvoid}, iref::jpl_pointer)::Bool
    table = jpl.hr_table
    (table === nothing || iref == 0) && return false

    hash = jni_hr_hash(jpl, env, reinterpret(jobject, iref))
    if hash !== nothing
        jni_hr_unlink(env, table, HASH_INDEX(table, hash) + 1, iref) && return true
    else
        ccall(jni_function(env, jni_env_slot.ExceptionClear), Cvoid, (Ptr{Cvoid},), env)
        for index in 1:(table.length)                   # for each slot
            jni_hr_unlink(env, table, index, iref) && return true
        end
    end
    return false
end

# PORT: jpl.c jni_hr_add
# DIVERGES: (2), (3)
"`jni_hr_add_unlocked` under `jref_mutex`."
function jni_hr_add(
    jpl::jpl_statics, env::Ptr{Cvoid}, lref::jobject
)::Tuple{Int, jpl_pointer}
    lock(jpl.jref_mutex)
    try
        return jni_hr_add_unlocked(jpl, env, lref)
    finally
        unlock(jpl.jref_mutex)
    end
end

# PORT: jpl.c jni_hr_del
# DIVERGES: (2)
"`jni_hr_del_unlocked` under `jref_mutex`."
function jni_hr_del(jpl::jpl_statics, env::Ptr{Cvoid}, iref::jpl_pointer)::Bool
    lock(jpl.jref_mutex)
    try
        return jni_hr_del_unlocked(jpl, env, iref)
    finally
        unlock(jpl.jref_mutex)
    end
end
