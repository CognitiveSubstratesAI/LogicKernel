# UPSTREAM: swipl-devel packages/yaml/yaml4pl.c @ 0ce45ecf6180
# CLASS: code
# COPYRIGHT: Copyright (c)  2018-2023, VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# The records of yaml4pl.c that libyaml hands back to the read and write handlers, included before pl-global.jl (which
# holds the emitters of a database). The DIVERGES numbers are those of yaml4pl.jl.

# PORT: yaml4pl.c yaml_input
# SYNC: 10.1.21 1ce2eb4
# DIVERGES: (19): `thrown` keeps what the handler threw until libyaml has returned.
"The stream a YAML parser reads, and the UTF-8 bytes of a character not yet returned (yaml4pl.c)."
mutable struct yaml_input
    const stream::IOSTREAM
    const pending::Vector{UInt8}                                # UTF-8 bytes not yet returned
    pending_len::Int
    pending_at::Int
    const thrown::Vector{Exception}
end
yaml_input(fd::IOSTREAM) = yaml_input(fd, zeros(UInt8, 4), 0, 0, Exception[])

# PORT: yaml4pl.c emitter_ref
# SYNC: 10.1.21 1ce2eb4
# DIVERGES: (19). `emitter` is the byte vector that holds the `yaml_emitter_t`, which is also the blob's data.
"An emitter, its output stream (alias or blob; 0: none yet) and that stream while it is locked (yaml4pl.c)."
mutable struct emitter_ref
    const emitter::Vector{UInt8}                                # The libyaml emitter
    stream::word                                                # Output stream (alias or blob)
    fd::Union{Nothing, IOSTREAM}                                # Locked stream while emitting
    const thrown::Vector{Exception}
end
