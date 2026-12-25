% The rows of the test_s13plpk_*_upstream.jl runners: each consults a package's upstream test files, unchanged, in
% their own directory (they name their data relatively) and calls the file's own entry. ONE program on both sides.
% t(Name, PackagesDir, Line).

run_in(Base, Sub, Files, Goal, Line) :-
    atomic_list_concat([Base, '/', Sub], Dir),
    catch(( working_directory(Old, Dir),
            setup_call_cleanup(true,
                               ( consult(Files), ( call(Goal) -> R = true ; R = false ) ),
                               working_directory(_, Old)) ),
          E, R = ex(E)),
    format(atom(Line), "~q", [R]).

% packages/RDF: suite/1 of test_rdf.pl over suite/t*.rdf, and the plunit unit of test_write.pl
t(rdf_suite, Base, Line) :- run_in(Base, 'RDF', [test_rdf], test_rdf:test_rdf, Line).
t(rdf_write, Base, Line) :- run_in(Base, 'RDF', [test_write], test_rdf_write:test_write, Line).
% packages/pengines: local, remote (over a local HTTP server) and application units
t(pengines, Base, Line) :- run_in(Base, pengines, [test_pengines], test_pengines:test_pengines, Line).
% packages/mqi: the units run python/test_prologserver.py against a spawned swipl, so only the load is run
t(mqi, Base, Line) :- run_in(Base, mqi, [test_mqi], current_predicate(test_mqi:test_mqi/0), Line).
% packages/paxos: the files under test/ are a scenario harness that spawns node processes; only the load is run
t(paxos, Base, Line) :-
    run_in(Base, 'paxos/test', [scenario, paxos_node],
           ( current_module(paxos), current_module(scenario), current_module(paxos_node) ), Line).
