# UPSTREAM: swipl-devel packages/cpp/likes.cpp @ 264f8d3b74d5
# CLASS: code
# COPYRIGHT: This example code is in the public domain
# The example program of the C++ interface: queries on the facts of likes.pl, over SWI-cpp2.jl.
#
#   likes            prints how it is called
#   likes x          prints what is liked by x
#   likes x y        tests whether x likes y
#   likes -happy     sees who is happy
#
# Differences from upstream: a program that embeds Prolog starts it (`PlEngine e(argv[0])`); here the caller hands over a started engine with
# likes.pl loaded, and the two streams `cout` and `cerr`. The status that `main` returns or gives to `exit()` is the value.

# No twin in likes.cpp: `PlExceptionBase::what()` of the classes `main` can meet (SWI-cpp2.h).
"The text of the exception `ex`."
_cpp_what(::PL_local_data{T}, ::PlFail) where {T} = Vector{UInt8}("PlFail")
_cpp_what(::PL_local_data{T}, ::PlExceptionFail) where {T} =
    Vector{UInt8}("PlExceptionFailBase")
_cpp_what(ld::PL_local_data{T}, ex::PlException{T}) where {T} =
    PlException_as_string(ld, ex)

# PORT: likes.cpp body as likes_body
"Answer the question the arguments `argv` ask, on `cout`: 0 (likes.cpp)."
function likes_body(ld::PL_local_data{T}, argv::Vector{String}, cout::IO)::Int where {T}
    argc = length(argv)
    if argc == 1
        if argv[1] == "-happy"
            av = PlTermv(ld, 1)                             # likes -happy
            println(cout, "Happy people:")
            PlQuery_scope(ld, PlQuery_open(ld, "happy", av)) do q
                while PlWrap(ld, PlQuery_next_solution(ld, q)) != 0
                    write(cout, "\t", PlTerm_as_string(ld, PlTermv_at(ld, av, 0)), "\n")
                end
            end
        else
            whom = PlTerm_var(ld)
            args = PlTermv(ld, (PlTerm_atom(ld, argv[1]), whom))
            PlQuery_scope(ld, PlQuery_open(ld, "likes", args)) do q
                println(cout, argv[1], " likes:")
                while PlWrap(ld, PlQuery_next_solution(ld, q)) != 0
                    # the argument vector holds a copy of `whom`, bound with it
                    write(cout, "\t", PlTerm_as_string(ld, whom), "\n")
                end
            end
        end
    elseif argc == 2
        likes = PlCall(
            ld, "likes", PlTermv(ld, (PlTerm_atom(ld, argv[1]), PlTerm_atom(ld, argv[2])))
        )
        println(cout, likes != 0 ? "yes" : "no")
    else
        println(cout, "Usage: likes x [y] or likes -happy")
    end
    return 0
end

# PORT: likes.cpp main as likes_main
"`likes_body`, an exception of the interface told on `cerr`: the exit status (likes.cpp)."
function likes_main(
    ld::PL_local_data{T}, argv::Vector{String}, cout::IO, cerr::IO
)::Int where {T}
    try
        return likes_body(ld, argv, cout)
    catch ex
        ex isa Union{PlFail, PlExceptionFail, PlException{T}} || rethrow()
        write(cerr, "Exception thrown: ", _cpp_what(ld, ex), "\n")
        return 1
    end
end
