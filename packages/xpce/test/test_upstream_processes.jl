# ORIGINAL: upstream's own tests of xpce, third part: classes process and socket. The files are byte for byte upstream's and open no window
# (test/upstream_tests.jl says how they run).
#
# NOT RUN when written (edit-only, S13XSYNCP): what each file answers on the kernel is UNVERIFIED.
include("upstream_tests.jl")

@testset "upstream's tests of xpce: processes and sockets" begin
    # the clients and servers of test_socket.pl are Prolog threads that wait on a socket while xpce dispatches
    pk_enough_threads(2, "upstream's test_socket.pl") &&
        up_run_files(["process_encoding", "process_exit", "socket"])
end
