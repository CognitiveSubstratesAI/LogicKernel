# UPSTREAM: swipl-devel packages/swipy/janus/hash.c @ 96e02ac79f99
# CLASS: code
# COPYRIGHT: Copyright (c)  2023, SWI-Prolog Solutions b.v.
#
# The table of imported Python modules. The differences from upstream are difference 3 of janus.jl.

# PORT: hash.c py_free_hashmap
"Empty the table `t`; its keys are Strings, so no atom is released."
function py_free_hashmap(t::Dict{String, PyObjectPtr})::Nothing
    empty!(t)
    return nothing
end

# PORT: hash.c py_add_hashmap
# Difference 3. `TRUE` in C on every path but a failed allocation, so the answer here is `old`.
"Set `name` to `obj` in the table `t`; the object it replaced, `C_NULL` when `name` is new or already holds `obj`."
function py_add_hashmap(
    t::Dict{String, PyObjectPtr}, name::String, obj::PyObjectPtr
)::PyObjectPtr
    old = PyObjectPtr(C_NULL)
    object = get(t, name, nothing)
    if object !== nothing
        if object != obj
            old = object
            t[name] = obj
        end
        return old
    end
    t[name] = obj
    return old
end

# PORT: hash.c py_lookup_hashmap
# Difference 3.
"The object of `name` in the table `t`, or `C_NULL`."
py_lookup_hashmap(t::Dict{String, PyObjectPtr}, name::String)::PyObjectPtr =
    get(t, name, PyObjectPtr(C_NULL))
