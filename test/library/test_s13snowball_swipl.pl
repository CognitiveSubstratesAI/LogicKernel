% The rows of test_s13snowball_swipl.jl: packages/nlp snowball.c and libstemmer_c. ONE program on both sides.
:- encoding(utf8).
:- use_module(library(snowball)).
:- discontiguous t/2.

r(Goal, T, Line) :-
    catch(( call(Goal) -> R0 = yes(T) ; R0 = no ), E, R0 = ex(E)),
    norm(R0, R),
    copy_term(R, R2),
    numbervars(R2, 0, _),
    format(atom(Line), "~W", [R2, [quoted(true), numbervars(true)]]).

% errors: the formal term only
norm(ex(error(F, _)), R) :- !, R = ex(F).
norm(R, R).

s([], _, []).
s([W|Ws], A, [S|Ss]) :- snowball(A, W, S), s(Ws, A, Ss).

% five words of each algorithm
t(t01, L) :- r(s(['hundene', 'bøgerne', 'undersøgelserne', 'venligheden', 'kærlighedens'], danish, S), S, L).
t(t02, L) :- r(s(['lichamelijke', 'opgelegde', 'huizen', 'boeken', 'mogelijkheden'], dutch, S), S, L).
t(t03, L) :- r(s(['running', 'generously', 'flies', 'communications', 'nationalization'], english, S), S, L).
t(t04, L) :- r(s(['taloissa', 'kauniimpia', 'juoksemassa', 'kirjoittaminen', 'yhteiskunnallinen'], finnish, S), S, L).
t(t05, L) :- r(s(['continuellement', 'chevaux', 'mangeaient', 'nationalité', 'heureusement'], french, S), S, L).
t(t06, L) :- r(s(['häuser', 'aufeinanderfolgenden', 'freundlichkeit', 'gelaufen', 'büchern'], german, S), S, L).
t(t07, L) :- r(s(['házakban', 'könyveket', 'szépségesen', 'barátaimmal', 'gyerekek'], hungarian, S), S, L).
t(t08, L) :- r(s(['abbandonata', 'velocemente', 'mangiavano', 'nazionalità', 'ragazzi'], italian, S), S, L).
t(t09, L) :- r(s(['havnedistriktene', 'bøkene', 'vennligheten', 'opplysningene', 'hestene'], norwegian, S), S, L).
t(t10, L) :- r(s(['caresses', 'ponies', 'relational', 'generously', 'vietnamization'], porter, S), S, L).
t(t11, L) :- r(s(['quilométricas', 'rapidamente', 'falaram', 'nações', 'felicidade'], portuguese, S), S, L).
t(t12, L) :- r(s(['copiilor', 'frumuseţe', 'naţionale', 'mergând', 'cărţilor'], romanian, S), S, L).
t(t13, L) :- r(s(['вавиловского', 'бегающий', 'красивейшие', 'книгами', 'радостность'], russian, S), S, L).
t(t14, L) :- r(s(['corriendo', 'rápidamente', 'nacionalidades', 'comieron', 'habitaciones'], spanish, S), S, L).
t(t15, L) :- r(s(['jaktkarlarne', 'böckerna', 'vänligheten', 'husen', 'hemligheternas'], swedish, S), S, L).
t(t16, L) :- r(s(['kitaplarımızdan', 'evlerinde', 'gözlükçülük', 'arabalar', 'okuyorum'], turkish, S), S, L).
% ISO codes, text forms, the list of algorithms, errors
t(t17, L) :- r(s([running, houses], en, S), S, L).
t(t18, L) :- r(snowball(english, "walking", S), S, L).
t(t19, L) :- r(snowball(english, [w, a, l, k, s], S), S, L).
t(t20, L) :- r(snowball(english, '', S), S, L).
t(t21, L) :- r(snowball(english, walking, walk), yes, L).
t(t22, L) :- r(findall(A, snowball_current_algorithm(A), S), S, L).
t(t23, L) :- r(snowball_current_algorithm(porter), yes, L).
t(t24, L) :- r(snowball(klingon, walking, S), S, L).
t(t25, L) :- r(snowball(_, walking, S), S, L).
t(t26, L) :- r(snowball(f(x), walking, S), S, L).
t(t27, L) :- r(snowball(english, f(x), S), S, L).
t(t28, L) :- r(snowball(english, _, S), S, L).
t(t29, L) :- r(snowball(english, 42, S), S, L).
