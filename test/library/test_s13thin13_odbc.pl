% The rows of test_s13thin13_odbc.jl: the foreign library odbc4pl (packages/odbc/odbc.c) with the driver of
% test_s13thin13_odbc_driver.c, whose head comment says what a statement means. ONE program on both sides.
% PL_warning starts the tracer under the flag debug_on_error, true in an engine without a toplevel (pl-init.c vwarning)
:- set_prolog_flag(debug_on_error, false).
% odbc.c's predicates are those of the module odbc: a foreign library is installed once, in the module that loads it first
:- use_module(library(odbc)).
:- add_import_module(user, odbc, end).
:- discontiguous row/3.

t(Name, Line) :-
    row(Name, T, Goal),
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), E, R0 = ex(E)),
    ( R0 = ex(error(F, _)) -> handle(F, F1), R1 = ex(F1) ; R1 = R0 ),
    copy_term(R1, R),
    numbervars(R, 0, _),
    format(atom(Line), "~W", [R, [quoted(true), numbervars(true)]]).

% a statement is a number of its own on each side
handle(permission_error(A, T, '$odbc_statement'(_)), permission_error(A, T, handle)) :- !.
handle(context_error('$odbc_statement'(_), A, T), context_error(handle, A, T)) :- !.
handle(F, F).

c(C, O) :- odbc_connect(src, C, [open(multiple)|O]).
q(SQL, O, Rs) :- q(SQL, [], O, Rs).
q(SQL, CO, O, Rs) :-
    c(C, CO),
    findall(R, odbc_query(C, SQL, R, O), Rs0),
    odbc_disconnect(C),
    Rs = Rs0.
% prepare with Ps, execute with As, all rows
x(SQL, Ps, As, Rs) :- x(SQL, Ps, As, [], [], Rs).
x(SQL, Ps, As, CO, O, Rs) :-
    c(C, CO),
    odbc_prepare(C, SQL, Ps, S, O),
    findall(R, odbc_execute(S, As, R), Rs0),
    odbc_free_statement(S),
    odbc_disconnect(C),
    Rs = Rs0.
% the statement S of SQL opened for odbc_fetch/3
f(SQL, S) :- c(C, []), odbc_prepare(C, SQL, [], S, [fetch(fetch)]), odbc_execute(S, [], _).
fs(_, [], []).
fs(S, [O|Os], [R|Rs]) :- odbc_fetch(S, R, O), fs(S, Os, Rs).
info(D, O, L) :- odbc_connect(D, C, O), odbc_get_connection(C, database_name(L)), odbc_disconnect(C).

% connections
row(a01, x, odbc_set_option(connection_pooling(foo))).
row(a02, x, odbc_set_option(connection_pooling(true))).
row(a03, L, info(src, [user(u), password("p")], L)).
row(a04, L, info('\u0416dsn', [], L)).
row(a05, L, info('caf\u00e9', [], L)).
row(a06, L, info(src, [driver_string("DRIVER=x")], L)).
row(a07, L, info(src, [driver_string("DRIVER=x"), user(u)], L)).
row(a08, x, odbc_connect(bad, _, [])).
row(a09, x, odbc_connect(src, _, [mars(true)])).
row(a10, L, info(info, [silent(true), connection_pool_mode(strict)], L)).
row(a11, x, odbc_connect(src, _, [open(multiple), cursor_type(dynamic)])).
row(a12, x, odbc_connect(src, _, [odbc_version('4.0')])).
row(a13, x, odbc_connect(src, _, [encoding(foo)])).
row(a14, x, odbc_connect("src", _, [])).
row(a15, x, odbc_connect(src, _, [foo(bar)])).
row(a16, x, odbc_connect(src, _, [user('\u0416')])).
row(a17, C, odbc_connect(src2, C, [alias(al)])).
row(a18, C, odbc_connect(src2, C, [open(once)])).
row(a19, x, odbc_connect(src3, _, [alias(al)])).
row(a20, L, odbc_current_connections(al, _, L)).
row(a21, N-E, (odbc_get_connection(al, active_statements(N)), odbc_get_connection(al, encoding(E)))).
row(a22, x, odbc_get_connection(al, dbms_version(_))).
row(a23, x, odbc_get_connection(al, foo(_))).
row(a24, x, odbc_end_transaction(al, commit)).
row(a25, x, odbc_end_transaction(al, rollback)).
row(a26, x, odbc_end_transaction(al, foo)).
row(a27, x, odbc_set_connection(al, wide_column_threshold(foo))).
row(a28, x, odbc_set_connection(al, auto_commit(maybe))).
row(a29, x, odbc_disconnect(al)).
row(a30, x, odbc_disconnect(al)).
row(a31, L, odbc_data_sources(L)).
% queries: the types of a column
row(b01, L, q('A5', [], L)).
row(b02, L, q('R2 C12,20,v# C4,4,#', [], L)).
row(b03, L, q('R1 C2,8,1.5 C8,8,2.5 C-5,8,12345678901 C-7,1,1', [], L)).
row(b04, L, q('R1 C9,8,2026-1-2 C91,8,2026-1-2 C10,8,3-4-5 C92,8,3-4-5', [], L)).
row(b05, L, q('R1 C11,8,2026-1-2-3-4-5-6 C93,8,-1-1-2-3-4-5-4000000000', [], L)).
row(b06, L, q('R1 C-2,8,\u00e9b C-3,4,xy C-9,8,wide C-8,9,~^x', [], L)).
row(b07, L, q('R1 C-9,8,a~^b~ C12,8,x', [encoding(unicode)], [], L)).
row(b08, L, q('R1 C12,20,!', [], L)).
row(b09, L, q('R1 C12,20,! C4,4,!', [null(null(_))], L)).
row(b10, L, q('R1 C12,20,! C4,4,!', [null(X), findall(f(A,B,X), row(A,B))], L)).
row(b11, L, q('R1 C12,20,!', [null(n(1,x))], L)).
row(b12, L, q('R1 C12,20,!', [null(none)], [], L)).
% the types option
row(c01, L, q('R1 C12,20,7 C12,20,7 C12,20,7 C12,20,7', [types([atom,string,codes,integer])], L)).
row(c02, L, q('R1 C4,4,7 C4,4,7 C4,4,7 C4,4,7', [types([atom,string,float,default])], L)).
row(c03, L, q('R1 C4,4,7', [types([])], L)).
row(c04, L, q('A5', [types([])], L)).
row(c05, L, q('R1 C4,4,7', [types([atom,atom])], L)).
row(c06, L, q('R1 C4,4,7', [types([foo])], L)).
row(c07, L, q('R1 C4,4,7', [types([1])], L)).
row(c08, L, q('R1 C4,4,7', [types([atom|_])], L)).
row(c09, L, q('R1 C11,8,2026-7-2-3-4-5-6', [types([integer]), findall(ok, row(_))], L)).
% 40000 types: the C's SQLSMALLINT is negative, its malloc refuses the size (odbc.c set_column_types; read, not run in swipl)
row(c98, L, (length(Ts, 40000), maplist(=(atom), Ts), q('R1 C4,4,7', [types(Ts)], L))).
row(c10, L, q('R1 C99,4,7', [silent(true)], [], L)).
% the other options
row(d01, L, q('R2 C12,20,v# C4,4,#', [source(true)], L)).
row(d02, L, q('R2 C12,20,v# C4,4,#', [findall(r(Y,X,Y,[k,"s",1.5,3|_]), row(X,Y))], L)).
row(d03, L, q('R1 C4,4,1', [findall(a, row(b))], L)).
row(d04, L, q('R1 C4,4,1', [findall(9223372036854775808, row(_))], L)).
row(d05, L, q('R1 C4,4,1', [fetch(foo)], L)).
row(d06, L, q('R1 C4,4,1', [foo], L)).
row(d07, L, q('R1 C4,4,1', [source(maybe)], L)).
row(d08, L, q('R1 C4,4,1'-x, [], L)).
row(d09, L, q('R1 C4,4,~d'-[42], [], L)).
row(d10, L, q('R1 C-9,30,~w'-[z], [encoding(unicode)], [], L)).
row(d11, L, q(f(x), [], L)).
row(d12, L, q('E', [], L)).
row(d13, L, q('F2 R3 C4,4,#', [], L)).
row(d14, L, q('F2 R3 C4,4,#', [findall(X, row(X))], L)).
row(d15, V, (c(C, []), odbc_query(C, 'R3 C4,4,#', row(V), []), V >= 2, !)).
row(d16, x, (c(C, []), odbc_query(C, 'R3 C4,4,#', row(3), []))).
row(d17, x, (c(C, []), odbc_query(C, 'R3 C4,4,#', row(_,_), []))).
% wide columns: SQLGetData
row(e01, N, (q('R1 C12,5000,*300', [], [row(A)]), atom_length(A, N))).
row(e02, N, (q('R1 C12,5000,*1500', [], [row(A)]), atom_length(A, N))).
row(e03, N, (q('R1 C12,5000,*255', [types([string])], [row(A)]), string_length(A, N))).
row(e04, N, (q('R1 C-9,5000,*700', [encoding(unicode)], [], [row(A)]), atom_length(A, N))).
row(e05, N, (q('R1 C-4,5000,*256', [], [row(A)]), atom_length(A, N))).
row(e06, L, q('R1 C12,5000,! C12,0,abc C-1,0,def', [], L)).
row(e07, L, q('G R1 C12,5000,x', [], L)).
row(e08, L, q('R1 C12,20,abc', [wide_column_threshold(5)], L)).
row(e09, L, q('R1 C-3,2,abcdefghijklmnop C4,4,1', [], L)).
row(e10, L, q('G R1 C-3,2,abcdefghijklmnop', [], L)).
row(e11, L, q('R1 C12,20,abc C-1,3,def', [wide_column_threshold(-1)], L)).
% parameters
row(f01, L, x('? R1 C12,200,$1', [integer], [42], L)).
row(f02, L, x('? R1 C12,200,$1', [integer], [9223372036854775807], L)).
row(f03, L, x('? R1 C12,200,$1', [bigint], [9223372036854775807], L)).
row(f04, L, x('? R1 C12,200,$1', [bigint], [9223372036854775808], L)).
row(f05, L, x('? R1 C12,200,$1', [double], [2], L)).
row(f06, L, x('? R1 C12,200,$1', [varchar(5)], [abcde], L)).
row(f07, L, x('? R1 C12,200,$1', [char(2)], [abcdefghi], L)).
row(f08, L, x('? R1 C12,200,$1', [decimal(4,2)], ['12.34'], L)).
row(f09, L, x('? R1 C12,200,$1', [char(-5)], [abc], L)).
row(f10, L, x('? R1 C12,200,$1', [char(-1)], [abc], L)).
row(f11, L, x('? R1 C12,200,$1', [varchar], [abc], L)).
row(f12, L, x('? R1 C12,200,$1', [varchar], ['$null$'], L)).
row(f13, L, x('? R1 C12,200,$1', [varchar], [f(x)], L)).
row(f14, L, x('? ? R1 C12,200,$1 C12,200,$2', [date, time], [date(2026,1,2), time(3,4,5)], L)).
row(f15, L, x('? R1 C12,200,$1', [timestamp], [timestamp(2026,1,2,3,4,5,6)], L)).
row(f16, L, x('? R1 C12,200,$1', [timestamp], [x], L)).
row(f17, L, x('? R1 C12,200,$1', [varchar(40)], [timestamp(2026,1,2,3,4,5,600)], L)).
row(f18, L, x('? R1 C12,200,$1', [codes>varchar(4)], ["ab"], L)).
row(f19, L, x('? R1 C12,200,$1', [codes>varchar(4)], [`ab`], L)).
row(f20, L, x('? R1 C12,200,$1', [atom>integer], [7], L)).
row(f21, L, x('P4,10 ? R1 C12,200,$1', [default], [7], L)).
row(f22, D-L, x('P12,6 ? R1 C12,200,$1', [D], [abc], L)).
row(f23, L, x('? R1 C12,200,$1', [default], [7], L)).
row(f24, L, x('? R1 C12,200,$1', [foo], [7], L)).
row(f25, L, x('? R1 C12,200,$1', [1], [7], L)).
row(f26, L, x('? R1 C12,200,$1', [], [7], L)).
row(f27, L, x('? R1 C12,200,$1', [integer], [7,8], L)).
row(f28, L, x('? R1 C12,200,$1', [integer], x, L)).
row(f29, L, x('? R1 C12,200,$1', [nvarchar(4)], ['a\U0001F600'], [encoding(unicode)], [], L)).
row(f30, L, x('? R1 C12,200,$1', [nvarchar(2)], ['a\U0001F600'], [encoding(unicode)], [], L)).
row(f31, L, x('? R1 C12,200,$1', [nvarchar], ['a\U0001F600'], [encoding(unicode)], [], L)).
row(f32, L, x('? R1 C12,200,$1', [varbinary(3)], ['\u00e9b'], L)).
row(f33, L, x('? R1 C12,200,$1', [varbinary(3)], ['\u0416'], L)).
row(f34, L, x('? R1 C12,200,$1', [varchar(3)], ['\u0416b'], L)).
row(f35, L, x('? R1 C12,200,$1', [integer], [none], [], [null(none)], L)).
row(f36, L, x('? R1 C12,200,$1', [varchar(3)], ['\u0416b'], [encoding(iso_latin_1)], [], L)).
row(f37, L, x('? R1 C12,200,$1', [longvarbinary], ['\u00e9b'], L)).
row(f38, L, x('? ? R1 C12,200,$1 C12,200,$2', [varchar, varchar], [abc, def], L)).
% statements
row(g01, Rs, (f('R3 C4,4,#', S), fs(S, [[], next, prior, last, first, absolute(2), relative(1), []], Rs))).
row(g02, x, (f('R3 C4,4,#', S), odbc_fetch(S, _, foo))).
row(g03, x, (f('R3 C4,4,#', S), odbc_fetch(S, _, 1))).
row(g04, x, (f('R3 C4,4,#', S), odbc_fetch(S, _, absolute(x)))).
row(g05, x, (f('R3 C4,4,#', S), odbc_fetch(S, _, [next|_]))).
row(g06, R, (f('A3', S), odbc_fetch(S, R, []))).
row(g07, A-B-N, (f('M1 R1 C4,4,#', S), odbc_fetch(S, A, []), odbc_next_result_set(S), odbc_fetch(S, B, []),
    ( odbc_next_result_set(S) -> N = more ; N = no ))).
row(g08, x, (f('R1 C4,4,#', S), odbc_next_result_set(S))).
row(g09, x, (c(C, []), odbc_prepare(C, 'R1 C4,4,#', [], S, []), odbc_fetch(S, _, []))).
row(g10, x, (f('R1 C4,4,#', S), odbc_execute(S, [], _))).
row(g11, L, (c(C, []), odbc_prepare(C, '? R2 C12,200,$1/#', [varchar(5)], S, []),
    findall(A-B, (odbc_execute(S, [x], A), odbc_execute(S, [yy], B)), L), odbc_free_statement(S))).
row(g12, L, (c(C, []), odbc_prepare(C, '? R1 C12,200,$1', [integer], S, []), odbc_clone_statement(S, S2),
    findall(A, (odbc_execute(S2, [3], A) ; odbc_execute(S, [4], A)), L),
    odbc_free_statement(S), odbc_free_statement(S2))).
row(g13, x, (c(C, []), odbc_prepare(C, 'A1', [], S, []), odbc_free_statement(S), S = '$odbc_statement'(P),
    catch(odbc_free_statement('$odbc_statement'(foo)), error(type_error(T, '$odbc_statement'(foo)), _), true),
    T == odbc_statement_handle, nonvar(P))).
row(g14, x, (f('A3', S), odbc_close_statement(S), odbc_execute(S, [], _), odbc_close_statement(S))).
row(g15, x, x('F1 R1 C4,4,#', [], [], _)).
row(g16, L, x('R2 C4,4,#', [], [], [], [findall(X, row(X))], L)).
row(g17, L, x('R2 C4,4,#', [], [], [], [types([]), source(true)], L)).
row(g18, L, x('A2', [], [], [], [types([])], L)).
row(g19, x, (thread_self(M), odbc_cancel_thread(M))).
% the catalog
row(h01, L, (c(C, []), findall(R, odbc_tables(C, R), L))).
row(h02, L, (c(C, []), findall(R, odbc_column(C, mytab, R), L))).
row(h03, x, (c(C, []), odbc_column(C, bad, _))).
row(h04, x, (c(C, []), odbc_column(C, f(x), _))).
row(h05, L, (c(C, []), findall(R, odbc_primary_key(C, "mytab", R), L))).
row(h06, L, (c(C, []), findall(R, odbc_foreign_key(C, a, _, R), L))).
row(h07, x, (c(C, []), odbc_foreign_key(C, _, _, _))).
row(h08, L, (c(C, []), findall(T-R, (member(T, [12, varchar, all_types]), odbc_types(C, T, R)), L))).
row(h09, x, (c(C, []), odbc_types(C, foo, _))).
row(h10, x, odbc_types(nocon, 1, _)).
row(i01, D, ('$odbc_statistics'(statements(A, B)), D is A-B)).
% 116 in swipl without row c98, whose statement is made and freed before the error (odbc.c pl_odbc_query)
row(i02, A, '$odbc_statistics'(statements(A, _))).
% the messages of odbc_debug/1; they go to the error stream of the process, whose lines are in the .jl
debugged :-
    odbc_debug(3),
    catch(debugged_, _, true),
    odbc_debug(0).
debugged_ :-
    c(C, [auto_commit(true), wide_column_threshold(12)]),
    odbc_prepare(C, '? ? ? R1 C12,8,$1 C-1,40,long C-2,0,b', [integer, decimal(4,1), varchar], S, []),
    odbc_execute(S, [1, '2.5', x], _),
    odbc_clone_statement(S, S2),
    catch(odbc_execute(S2, [1, '1234567890123456789012345678901234567890123456789', x], _), _, true),
    odbc_execute(S2, [1, y, x], R), R = row(_, long, b),
    odbc_query(C, 'G R1 C12,0,x', _, []).
row(z02, x, debugged).
% not asked of swipl: with the option unbound its C reads an argument of a term that is none
row(z01, L, (c(C, []), findall(X, odbc_get_connection(C, X), L))).
