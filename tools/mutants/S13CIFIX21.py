# S13CIFIX21's mutant list: the atom without text where names are compared, and the C string of a yaml tag.
TARGETS = [
    "test/library/test_s13cifix21_swipl.jl",
    "test/library/test_yaml_parse_terms.jl",
    "test/library/test_s13yaml_swipl.jl",
]

MUTANTS = [
    dict(id="S13CIFIX21-1 the name of a blob is asked as a text (KILL the blob rows)",
         file="src/os/pl-tai.jl", targets=TARGETS[:1],
         old="_atom_name(a::T) where {T} = (is_blob(a) ? \"\" : sym_text(a))::String\n",
         new="_atom_name(a::T) where {T} = (is_blob(a) ? sym_text(a) : sym_text(a))::String\n"),
    dict(id="S13CIFIX21-2 a yaml tag is cut one byte before its zero byte (KILL the tag rows)",
         file="packages/yaml/yaml4pl.jl", targets=TARGETS[1:3],
         old="    return z === nothing ? s : s[1:prevind(s, z)]\n",
         new="    return z === nothing ? s : s[1:(z - 1)]\n"),
]
