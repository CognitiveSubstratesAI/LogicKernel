# UPSTREAM: swipl-devel packages/xpce/swipl/table.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  2011-2016, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# The two tables between Prolog atoms and xpce names. interface.jl includes this file where interface.c includes table.c.
#
# DIVERGES (named once here): the engine is an argument (`ld`); an atom is kept as its word in the atom table, C's `atom_t`; the memory is Julia's, so
# a cell is not taken with `pceAlloc`.

# PORT: table.c asymbol
"One pair of an atom and a name, in a chain of a table."
mutable struct asymbol
    atom::word
    name::Name
    next::Union{Nothing, asymbol}
end

# PORT: table.c table as atom_name_table
# (fmt/table.c has a `Table` too)
"A hash table of `asymbol` chains, on the atom or on the name."
mutable struct atom_name_table
    symbols::Vector{Union{Nothing, asymbol}}
    allocated::Int
    size::Int
    mask::Int
end

"The static variables of table.c."
struct atom_name_tables
    atom_to_name::atom_name_table
    name_to_atom::atom_name_table
end
const S_atom_names = atom_name_tables(
    atom_name_table(Union{Nothing, asymbol}[], 0, 0, 0),
    atom_name_table(Union{Nothing, asymbol}[], 0, 0, 0)
)

# PORT: table.c AtomKey
@inline AtomKey(t::atom_name_table, a::word)::Int = Int((a >> 5) & t.mask)
# PORT: table.c NameKey
@inline NameKey(t::atom_name_table, a::Name)::Int = Int((instance(a).address >> 2) & t.mask)

# PORT: table.c rehashTable
"Double `t`, keyed on the atom if `aton`, else on the name."
function rehashTable(t::atom_name_table, aton::Bool)::Nothing
    old = t.symbols
    oldentries = t.allocated

    t.allocated *= 2
    t.mask = t.allocated - 1
    t.symbols = Vector{Union{Nothing, asymbol}}(nothing, t.allocated)

    for n in 0:(oldentries - 1)
        s = old[n + 1]

        while s !== nothing
            next = s.next

            k = aton ? AtomKey(t, s.atom) : NameKey(t, s.name)

            s.next = t.symbols[k + 1]
            t.symbols[k + 1] = s
            s = next
        end
    end
    return nothing
end

# PORT: table.c atomToName
"The xpce name with the text of the atom `a`."
function atomToName(ld::PL_local_data{T}, a::T)::Name where {T}
    aw = _atom_word!(ld, a)
    t = S_atom_names.atom_to_name
    k = AtomKey(t, aw)
    s = t.symbols[k + 1]

    while s !== nothing
        s.atom == aw && return s.name
        s = s.next
    end

    PL_register_atom(ld, a)
    if (textA = PL_atom_nchars(ld, a)) !== nothing
        name = Name(cToPceName_nA(String(copy(textA[2])), textA[1]))
    elseif (textW = PL_atom_wchars(ld, a)) !== nothing
        name = Name(cToPceName_nW(charW_to_wchar(textW[2]), textW[1]))
    else
        error("atomToName: an atom without a text")             # assert(0)
    end

    t.symbols[k + 1] = asymbol(aw, name, t.symbols[k + 1])
    if (t.size += 1) > 2 * t.allocated
        rehashTable(t, true)
    end

    return name
end

# PORT: table.c CachedNameToAtom
"The atom with the text of `name`, from the table."
function CachedNameToAtom(ld::PL_local_data{T}, name::Name)::T where {T}
    t = S_atom_names.name_to_atom
    k = NameKey(t, name)
    s = t.symbols[k + 1]
    len = Ref(0)

    while s !== nothing
        s.name == name && return _atom_value(ld, s.atom)
        s = s.next
    end

    if (textA = pceCharArrayToCA(name, len)) !== nothing
        a = PL_new_atom_nchars(ld, len[], codeunits(textA))
    elseif (textW = pceCharArrayToCW(name, len)) !== nothing
        a = PL_new_atom_wchars(ld, len[], wchar_to_charW(textW))::T
    else
        error("CachedNameToAtom: a name without a text")        # assert(0)
    end

    PL_register_atom(ld, a)     # the reference `PL_new_atom_nchars` leaves with its caller
    t.symbols[k + 1] = asymbol(_atom_word!(ld, a), name, t.symbols[k + 1])
    if (t.size += 1) > 2 * t.allocated
        rehashTable(t, false)
    end

    return a
end

# PORT: table.c initTable
"Make `t` an empty table of 1024 chains."
function initTable(t::atom_name_table)::Nothing
    t.allocated = 1024
    t.size = 0
    t.mask = t.allocated - 1
    t.symbols = Vector{Union{Nothing, asymbol}}(nothing, t.allocated)
    return nothing
end

# PORT: table.c initNameAtomTable
function initNameAtomTable()::Nothing
    initTable(S_atom_names.atom_to_name)
    initTable(S_atom_names.name_to_atom)
    return nothing
end
