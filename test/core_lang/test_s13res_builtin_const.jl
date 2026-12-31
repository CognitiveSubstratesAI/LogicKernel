# ORIGINAL: upstream writes a built-in atom or functor as the constant `ATOM_x`/`FUNCTOR_xn` (pl-atom.ih, pl-funct.ih); the kernel's
# `builtin_atom`/`builtin_functor` by id search a table of thousands of ids, so a call with a literal id must be folded away.
using Test
using LogicKernel
const LK = LogicKernel

res_atom() = LK.builtin_atom("term_t_free")
res_functor() = LK.builtin_functor("colon", 2)

"Whether the body of `f` is only the return of a constant."
function folded(f)::Bool
    code = only(code_typed(f, ())).first.code
    return length(code) == 1 && code[1] isa Core.ReturnNode && code[1].val isa UInt64
end

@testset "a built-in constant costs no search (S13RES)" begin
    @test folded(res_atom)
    @test folded(res_functor)
    i = findfirst(==("term_t_free"), LK._BUILTIN_ATOM_IDS)
    @test res_atom() == (UInt64(i) << LK.LMASK_BITS) | LK.TAG_ATOM
    @test_throws ArgumentError LK.builtin_atom("no_such_built_in_atom")
end
