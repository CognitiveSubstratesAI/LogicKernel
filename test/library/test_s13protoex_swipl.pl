% The rows of test_s13protoex_swipl.jl: the parts of packages/protobufs/{demo,interop,bootstrap} that need no protoc.
% ONE program on both sides. NOT here: interop/addressbook.pl and interop/test_interop.pl import modules that `protoc`
% generates, so they are only read (rows r01..r07), never loaded.
:- use_module('../../packages/protobufs/protobufs').
:- use_module('../../packages/protobufs/demo/vector_demo').
:- use_module('../../packages/protobufs/interop/test_templates').
:- use_module('../../packages/protobufs/bootstrap/descriptor_proto').
:- use_module('../../packages/protobufs/bootstrap/descriptor_proto_expand').
:- use_module('../../packages/protobufs/bootstrap/parse_descriptor_proto_dump').
:- discontiguous t/2.
:- dynamic here/1.
:- prolog_load_context(directory, D), retractall(here(D)), assertz(here(D)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), E, R0 = ex(E)),
    norm(R0, R),
    copy_term(R, R2, _),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% errors: the formal term only
norm(ex(error(F, _)), R) :- !, R = ex(F).
norm(R, R).

% demo/vector_demo.pl
usage(Keys, Vals) :-
    vector_demo:test_basic_usage(L),
    !,
    findall(K-V, ( member(K, Keys), memberchk(K=V, L) ), Vals).

xml(Key, V) :- vector_demo:test_xml(L), !, memberchk(Key=V, L).

round_trip(V) :-
    vector_demo:write_as_proto(double([1.5, -2.25, 0.0])),
    vector_demo:read_from_proto(V),
    delete_file('tmp99.tmp').

t(t01, L) :- r(usage(['WireCodes', 'CommandCode', 'OpCode', 'Xseg', 'Yseg', 'X2', 'Y2', 'Command2', 'Op2'], V), V, L).
t(t02, L) :- r(vector_demo:vector(double([1, 22, 3, 4]), W), W, L).
t(t03, L) :- r(vector_demo:vector(integer32([-1, 0, 2147483647]), W), W, L).
t(t04, L) :- r(vector_demo:vector(string(["a", "bc"]), W), W, L).
t(t05, L) :- r(( vector_demo:vector(atom([x, 'Y z']), W), vector_demo:vector(V, W) ), V, L).
t(t06, L) :- r(vector_demo:test_send_command(W), W, L).
t(t07, L) :- r(vector_demo:test_send_precompiled_command(W), W, L).
t(t08, L) :- r(findall(C-W, vector_demo:precompiled_message(C, W, []), Ms), Ms, L).
t(t09, L) :- r(vector_demo:protobuf_bag([], W), W, L).
t(t10, L) :- r(vector_demo:protobuf_bag([integer(7)], W), W, L).
t(t11, L) :- r(xml('WireCodes', W), W, L).
t(t12, L) :- r(xml('Template', T), T, L).
t(t13, L) :- r(vector_demo:test_xml_xlate(D), D, L).
t(t14, L) :- r(round_trip(V), V, L).

% interop/test_templates.pl
% the values: V_double .. V_value of a template
values([1.5, 2.5, -3, -4, 5, 6, -7, -8, 9, 10, -11, -12, true, "s", [1, 2], 'Enum2', [97, 8364], "k", "v"]).
% a repeated or packed template: two of each of the first 17 values, then the embedded pairs
repeats(Vs) :-
    values(Vs0),
    append(Init, [_, _], Vs0),
    findall([X, X], member(X, Init), Lists),
    append(Lists, [[protobuf([string(15, "k"), string(128, "v")]), protobuf([string(15, "foo"), string(128, "")])]], Vs).

vals(scalars1_template, Vs) :- values(Vs).
vals(repeated1a_template, Vs) :- repeats(Vs).
vals(packed1a_template, Vs) :- repeats(Vs).

ser(Name, W) :- call(test_templates:Name, T, Vars), vals(Name, Vars), protobuf_message(T, W).

back(Name, Vars2) :-
    ser(Name, W),
    call(test_templates:Name, T2, Vars2),
    protobuf_message(T2, W).

t(t15, L) :- r(ser(scalars1_template, W), W, L).
t(t16, L) :- r(back(scalars1_template, V), V, L).
t(t17, L) :- r(ser(repeated1a_template, W), W, L).
t(t18, L) :- r(back(repeated1a_template, V), V, L).
t(t19, L) :- r(ser(packed1a_template, W), W, L).
t(t20, L) :- r(back(packed1a_template, V), V, L).
t(t21, L) :- r(test_templates:assertion_eq_dict(d{a: 1, b: "x"}, d{b: "x", a: 1}), ok, L).

% bootstrap: the facts the term expansion of descriptor_proto/1 makes, through descriptor_proto_expand.pl
facts(F/A, N) :- functor(H, F, A), aggregate_all(count, protobufs:H, N).

t(t22, L) :- r(facts(proto_meta_package/3, N), N, L).
t(t23, L) :- r(facts(proto_meta_message_type/3, N), N, L).
t(t24, L) :- r(facts(proto_meta_field_name/4, N), N, L).
t(t25, L) :- r(facts(proto_meta_enum_type/3, N), N, L).
t(t26, L) :- r(facts(proto_meta_enum_value/3, N), N, L).
t(t27, L) :- r(findall(K-F-Fq, protobufs:proto_meta_field_name('.google.protobuf.FieldDescriptorProto', K, F, Fq), Fs),
               Fs, L).

% bootstrap/parse_descriptor_proto_dump.pl on text of the form `protoc --decode=...FileDescriptorSet` writes
dump("file {
  name: \"a.proto\"
  package: \"p\"
  message_type {
    name: \"M\"
    field {
      name: \"f\"
      number: 1
      label: LABEL_OPTIONAL
      type: TYPE_INT32
      json_name: \"f\"
    }
  }
}
").

parsed(Term) :-
    dump(S),
    string_codes(S, Cs),
    phrase(parse_descriptor_proto_dump:parse_FileDescriptorSet([], Term), Cs).

written(S) :-
    parsed(T),
    phrase(parse_descriptor_proto_dump:parse_FileDescriptorSet([], T), Cs),
    string_codes(S, Cs).

expanded(Preds) :-
    parsed(T),
    descriptor_proto_expand:descriptor_proto_expand_FileDescriptorSet(T, Preds).

t(t28, L) :- r(parsed(T), T, L).
t(t29, L) :- r(written(S), S, L).
t(t30, L) :- r(expanded(P), P, L).

% the seven files read term by term: the number of terms and the set of the names of their principal functors
read_file(Rel, N-Set) :-
    here(D),
    atom_concat(D, '/../../packages/protobufs/', Base),
    atom_concat(Base, Rel, Path),
    setup_call_cleanup(open(Path, read, In, [encoding(utf8)]), read_all(In, Ks), close(In)),
    length(Ks, N),
    sort(Ks, Set).

read_all(In, Ks) :-
    read_term(In, T, [module(vector_demo)]),
    (   T == end_of_file
    ->  Ks = []
    ;   functor(T, Name, Arity),
        Ks = [Name/Arity|Ks1],
        read_all(In, Ks1)
    ).

t(r01, L) :- r(read_file('demo/vector_demo.pl', V), V, L).
t(r02, L) :- r(read_file('interop/addressbook.pl', V), V, L).
t(r03, L) :- r(read_file('interop/test_interop.pl', V), V, L).
t(r04, L) :- r(read_file('interop/test_templates.pl', V), V, L).
t(r05, L) :- r(read_file('bootstrap/descriptor_proto.pl', V), V, L).
t(r06, L) :- r(read_file('bootstrap/descriptor_proto_expand.pl', V), V, L).
t(r07, L) :- r(read_file('bootstrap/parse_descriptor_proto_dump.pl', V), V, L).

% the oracle side: every row, one line `NAME ANSWER`
rows :-
    forall(clause(t(N, _), _), ( t(N, L) -> format("~w ~w~n", [N, L]) ; format("~w NOROW~n", [N]) )).
