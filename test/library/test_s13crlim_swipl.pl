% The rows of test_s13crlim_swipl.jl: library(rlimit), library(syslog) and library(mallocinfo) (packages/clib). ONE
% program on both sides. No row changes a limit (a soft limit is read, set to its present value, or refused), and the
% system log gets debug-priority lines only.
:- use_module(library(rlimit)).
:- use_module(library(syslog)).
:- use_module(library(mallocinfo)).

r(Goal, T, Line) :-
    catch(( call(Goal) -> R = yes(T) ; R = no ), error(F, C), R = ex(F, C)),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

same(Res) :-
    rlimit(Res, Old, Old),
    ( integer(Old) -> true ; Old == unlimited ),
    rlimit(Res, Now, Old),
    Now == Old.

% rlimit/3: a soft limit set to its present value
t(t01, L) :- r(same(cpu), ok, L).
t(t02, L) :- r(same(fsize), ok, L).
t(t03, L) :- r(same(data), ok, L).
t(t04, L) :- r(same(stack), ok, L).
t(t05, L) :- r(same(core), ok, L).
t(t06, L) :- r(same(rss), ok, L).
t(t07, L) :- r(same(as), ok, L).
t(t08, L) :- r(same(memlock), ok, L).
t(t09, L) :- r(same(nproc), ok, L).
t(t10, L) :- r(same(nofile), ok, L).
% rlimit/3: errors; an Old that is not the limit fails before New is read
t(t11, L) :- r(rlimit(no_such_resource, _, 1), x, L).
t(t12, L) :- r(rlimit(1, _, 1), x, L).
t(t13, L) :- r(rlimit(_, _, 1), x, L).
t(t14, L) :- r(rlimit(nofile, _, _), x, L).
t(t15, L) :- r(rlimit(nofile, _, abc), x, L).
t(t16, L) :- r(rlimit(nofile, _, 1.5), x, L).
t(t17, L) :- r(rlimit(nofile, -5, abc), x, L).
t(t18, L) :- r(rlimit(nofile, _, unlimited), x, L).
% syslog: open, one debug line, close
t(t19, L) :- r(( openlog(lk_s13crlim, [pid, cons, ndelay, nowait, odelay], user),
                 syslog(debug, 'LogicKernel S13CRLIM test line'), closelog ), ok, L).
t(t20, L) :- r(( openlog(lk_s13crlim, [], local7), syslog(debug, f(_, "s", 1)),
                 syslog(debug, '~w S13CRLIM', [test]), closelog ), ok, L).
t(t21, L) :- r(( openlog(lk_s13crlim, [], user), syslog:syslog(X), closelog,
                 \+ syslog:syslog(_) ), X, L).
t(t22, L) :- r(openlog(lk, [no_such_option], user), x, L).
t(t23, L) :- r(openlog(lk, [1], user), x, L).
t(t24, L) :- r(openlog(lk, pid, user), x, L).
t(t25, L) :- r(openlog(lk, [pid|_], user), x, L).
t(t26, L) :- r(openlog(lk, [], no_such_facility), x, L).
t(t27, L) :- r(openlog(lk, [], 1), x, L).
t(t28, L) :- r(openlog(1, [], user), x, L).
t(t29, L) :- r(openlog(_, [], user), x, L).
t(t30, L) :- r(syslog(no_such_priority, m), x, L).
t(t31, L) :- r(syslog(1, m), x, L).
t(t32, L) :- r(syslog(_, m), x, L).
t(t33, L) :- r(syslog(no_such_priority, '~w', [a]), x, L).
t(t34, L) :- r(closelog, ok, L).
% mallocinfo
t(t35, L) :- r(( malloc_info:'$mallinfo'(List), findall(K-I, (member(K=V, List), (integer(V) -> I = int ; I = V)), Ks) ),
                Ks, L).
t(t36, L) :- r(( mallinfo(D), is_dict(D, Tag), dict_pairs(D, _, Ps), findall(K, member(K-_, Ps), Ks) ), Tag-Ks, L).
t(t37, L) :- r(malloc_info:'$mallinfo'(abc), x, L).
t(t38, L) :- r(( malloc_info:'$malloc_info'(XML), string(XML), sub_string(XML, 0, _, _, "<malloc version=") ), ok, L).
t(t39, L) :- r(malloc_info:'$malloc_info'(abc), x, L).
