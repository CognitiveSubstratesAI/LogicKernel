# ORIGINAL: upstream writes a built-in atom or functor as the constant `ATOM_x`/`FUNCTOR_xn` (pl-atom.ih, pl-funct.ih); the kernel's
# `builtin_atom`/`builtin_functor` by id search a table of thousands of ids, so a call with a literal id must be folded away.
using Test
using LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "child_run.jl"))

# In a process that counts no coverage: a coverage run (every test job on GitHub) puts its counters into the body and folds nothing.
const _RES_FOLDED = raw"""
using LogicKernel
res_atom() = LogicKernel.builtin_atom("term_t_free")
res_functor() = LogicKernel.builtin_functor("colon", 2)
"Whether the body of `f` is only the return of a constant."
function folded(f)::Bool
    code = only(code_typed(f, ())).first.code
    return length(code) == 1 && code[1] isa Core.ReturnNode && code[1].val isa UInt64
end
print(folded(res_atom), ' ', folded(res_functor))
"""

@testset "a built-in constant costs no search (S13RES)" begin
    child = `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$(Base.active_project()) -e $_RES_FOLDED`
    @test lk_read_child("test_s13res_builtin_const", child) == "true true"
    i = findfirst(==("term_t_free"), LK._BUILTIN_ATOM_IDS)
    @test LK.builtin_atom("term_t_free") == (UInt64(i) << LK.LMASK_BITS) | LK.TAG_ATOM
    @test_throws ArgumentError LK.builtin_atom("no_such_built_in_atom")
end
