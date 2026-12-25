% The rows of test_s13snowsuf_swipl.jl: every suffix of the tables (`struct among`) of the 16 stemmers of
% packages/nlp/libstemmer_c/src_c at 7e3802e5d8ae, behind four stems. ONE program for swipl and the kernel. x/2 is taken from the
% C's `static const symbol s_N_M[]` by a script; test_s13snowsuf_swipl.out is swipl 10.1.20's, with the foreign library built from
% packages/nlp (swipl-ld -shared snowball.c, libstemmer_utf8.c, api.c, utilities.c, stem_UTF_8_*.c), a line `NAME STEMS` per row:
%   swipl -f none -F none -q -p foreign=DIR -p library=packages/nlp -g "consult(test_s13snowsuf_swipl),out" -t halt
:- encoding(utf8).
:- use_module(library(snowball)).

stem(russian, 1, 'работат') :- !.
stem(russian, 2, 'элиза') :- !.
stem(russian, 3, 'мыс') :- !.
stem(_, 1, laborat).
stem(_, 2, eliza).
stem(_, 3, mis).
stem(_, 4, '').

% row N, numbered from 1: the language and the stem
row(N, Lang, Stem) :-
    findall(L-K, (x(L, _), member(K, [1, 2, 3, 4])), Rows),
    nth1(N, Rows, Lang-K),
    stem(Lang, K, Stem).

t(N, Line) :-
    row(N, Lang, Stem),
    x(Lang, Suffixes),
    findall(S, (member(X, Suffixes), atom_concat(Stem, X, W), snowball(Lang, W, S)), Ss),
    format(atom(Line), "~w-~w ~q", [Lang, Stem, Ss]).

out :- forall(between(1, 64, N), (t(N, Line), writeln(Line))).

x(danish, [
    'hed', 'ethed', 'ered', 'e', 'erede', 'ende', 'erende', 'ene', 'erne', 'ere', 'en', 'heden', 'eren', 'er', 'heder',
    'erer', 's', 'heds', 'es', 'endes', 'erendes', 'enes', 'ernes', 'eres', 'ens', 'hedens', 'erens', 'ers', 'ets',
    'erets', 'et', 'eret', 'gd', 'dt', 'gt', 'kt', 'ig', 'lig', 'elig', 'els', 'løst']).
x(dutch, [
    'á', 'ä', 'é', 'ë', 'í', 'ï', 'ó', 'ö', 'ú', 'ü', 'I', 'Y', 'dd', 'kk', 'tt', 'ene', 'se', 'en', 'heden', 's',
    'end', 'ig', 'ing', 'lijk', 'baar', 'bar', 'aa', 'ee', 'oo', 'uu']).
x(english, [
    'arsen', 'commun', 'gener', '\'', '\'s\'', '\'s', 'ied', 's', 'ies', 'sses', 'ss', 'us', 'bb', 'dd', 'ff', 'gg',
    'bl', 'mm', 'nn', 'pp', 'rr', 'at', 'tt', 'iz', 'ed', 'eed', 'ing', 'edly', 'eedly', 'ingly', 'anci', 'enci', 'ogi',
    'li', 'bli', 'abli', 'alli', 'fulli', 'lessli', 'ousli', 'entli', 'aliti', 'biliti', 'iviti', 'tional', 'ational',
    'alism', 'ation', 'ization', 'izer', 'ator', 'iveness', 'fulness', 'ousness', 'icate', 'ative', 'alize', 'iciti',
    'ical', 'ful', 'ness', 'ic', 'ance', 'ence', 'able', 'ible', 'ate', 'ive', 'ize', 'iti', 'al', 'ism', 'ion', 'er',
    'ous', 'ant', 'ent', 'ment', 'ement', 'e', 'l', 'succeed', 'proceed', 'exceed', 'canning', 'inning', 'earring',
    'herring', 'outing', 'andes', 'atlas', 'bias', 'cosmos', 'dying', 'early', 'gently', 'howe', 'idly', 'lying',
    'news', 'only', 'singly', 'skies', 'skis', 'sky', 'tying', 'ugly']).
x(finnish, [
    'pa', 'sti', 'kaan', 'han', 'kin', 'hän', 'kään', 'ko', 'pä', 'kö', 'lla', 'na', 'ssa', 'ta', 'lta', 'sta', 'llä',
    'nä', 'ssä', 'tä', 'ltä', 'stä', 'lle', 'ine', 'nsa', 'mme', 'nne', 'ni', 'si', 'an', 'en', 'än', 'nsä', 'aa', 'ee',
    'ii', 'oo', 'uu', 'ää', 'öö', 'a', 'tta', 'ksi', 'n', 'den', 'seen', 'hen', 'tten', 'hin', 'siin', 'hon', 'hön',
    'ä', 'ttä', 'eja', 'mma', 'imma', 'mpa', 'impa', 'mmi', 'immi', 'mpi', 'impi', 'ejä', 'mmä', 'immä', 'mpä', 'impä',
    'i', 'j']).
x(french, [
    'col', 'par', 'tap', 'I', 'U', 'Y', 'iqU', 'abl', 'Ièr', 'ièr', 'eus', 'iv', 'ic', 'abil', 'iqUe', 'atrice', 'ance',
    'ence', 'logie', 'able', 'isme', 'euse', 'iste', 'ive', 'if', 'usion', 'ation', 'ution', 'ateur', 'iqUes',
    'atrices', 'ances', 'ences', 'logies', 'ables', 'ismes', 'euses', 'istes', 'ives', 'ifs', 'usions', 'ations',
    'utions', 'ateurs', 'ments', 'ements', 'issements', 'ités', 'ment', 'ement', 'issement', 'amment', 'emment', 'aux',
    'eaux', 'eux', 'ité', 'ira', 'ie', 'isse', 'issante', 'i', 'irai', 'ir', 'iras', 'ies', 'îmes', 'isses', 'issantes',
    'îtes', 'is', 'irais', 'issais', 'irions', 'issions', 'irons', 'issons', 'issants', 'it', 'irait', 'issait',
    'issant', 'iraIent', 'issaIent', 'irent', 'issent', 'iront', 'ît', 'iriez', 'issiez', 'irez', 'issez', 'a', 'era',
    'asse', 'ante', 'ée', 'ai', 'erai', 'er', 'as', 'eras', 'âmes', 'asses', 'antes', 'âtes', 'ées', 'ais', 'erais',
    'ions', 'erions', 'assions', 'erons', 'ants', 'és', 'ait', 'erait', 'ant', 'aIent', 'eraIent', 'èrent', 'assent',
    'eront', 'ât', 'ez', 'iez', 'eriez', 'assiez', 'erez', 'é', 'e', 'Ière', 'ière', 'ion', 'Ier', 'ier', 'ë', 'ell',
    'eill', 'enn', 'onn', 'ett']).
x(german, [
    'U', 'Y', 'ä', 'ö', 'ü', 'e', 'em', 'en', 'ern', 'er', 's', 'es', 'st', 'est', 'ig', 'lich', 'end', 'ung', 'isch',
    'ik', 'heit', 'keit']).
x(hungarian, [
    'cs', 'dzs', 'gy', 'ly', 'ny', 'sz', 'ty', 'zs', 'á', 'é', 'bb', 'cc', 'dd', 'ff', 'gg', 'jj', 'kk', 'll', 'mm',
    'nn', 'pp', 'rr', 'ccs', 'ss', 'zzs', 'tt', 'vv', 'ggy', 'lly', 'nny', 'tty', 'ssz', 'zz', 'al', 'el', 'ba', 'ra',
    'be', 're', 'ig', 'nak', 'nek', 'val', 'vel', 'ul', 'nál', 'nél', 'ból', 'ról', 'tól', 'bõl', 'rõl', 'tõl', 'ül',
    'n', 'an', 'ban', 'en', 'ben', 'képpen', 'on', 'ön', 'képp', 'kor', 't', 'at', 'et', 'ként', 'anként', 'enként',
    'onként', 'ot', 'ért', 'öt', 'hez', 'hoz', 'höz', 'vá', 'vé', 'án', 'én', 'ánként', 'stul', 'astul', 'ástul',
    'stül', 'estül', 'éstül', 'k', 'ak', 'ek', 'ok', 'ák', 'ék', 'ök', 'éi', 'áéi', 'ééi', 'ké', 'aké', 'eké', 'oké',
    'áké', 'éké', 'öké', 'éé', 'a', 'ja', 'd', 'ad', 'ed', 'od', 'ád', 'éd', 'öd', 'e', 'je', 'nk', 'unk', 'ánk', 'énk',
    'ünk', 'uk', 'juk', 'ájuk', 'ük', 'jük', 'éjük', 'm', 'am', 'em', 'om', 'ám', 'ém', 'o', 'id', 'aid', 'jaid', 'eid',
    'jeid', 'áid', 'éid', 'i', 'ai', 'jai', 'ei', 'jei', 'ái', 'itek', 'eitek', 'jeitek', 'éitek', 'ik', 'aik', 'jaik',
    'eik', 'jeik', 'áik', 'éik', 'ink', 'aink', 'jaink', 'eink', 'jeink', 'áink', 'éink', 'aitok', 'jaitok', 'áitok',
    'im', 'aim', 'jaim', 'eim', 'jeim', 'áim', 'éim']).
x(italian, [
    'qu', 'á', 'é', 'í', 'ó', 'ú', 'I', 'U', 'la', 'cela', 'gliela', 'mela', 'tela', 'vela', 'le', 'cele', 'gliele',
    'mele', 'tele', 'vele', 'ne', 'cene', 'gliene', 'mene', 'sene', 'tene', 'vene', 'ci', 'li', 'celi', 'glieli',
    'meli', 'teli', 'veli', 'gli', 'mi', 'si', 'ti', 'vi', 'lo', 'celo', 'glielo', 'melo', 'telo', 'velo', 'ando',
    'endo', 'ar', 'er', 'ir', 'ic', 'abil', 'os', 'iv', 'ica', 'logia', 'osa', 'ista', 'iva', 'anza', 'enza', 'ice',
    'atrice', 'iche', 'logie', 'abile', 'ibile', 'usione', 'azione', 'uzione', 'atore', 'ose', 'ante', 'mente',
    'amente', 'iste', 'ive', 'anze', 'enze', 'ici', 'atrici', 'ichi', 'abili', 'ibili', 'ismi', 'usioni', 'azioni',
    'uzioni', 'atori', 'osi', 'anti', 'amenti', 'imenti', 'isti', 'ivi', 'ico', 'ismo', 'oso', 'amento', 'imento',
    'ivo', 'ità', 'istà', 'istè', 'istì', 'isca', 'enda', 'ata', 'ita', 'uta', 'ava', 'eva', 'erebbe', 'irebbe', 'isce',
    'ende', 'are', 'ere', 'ire', 'asse', 'ate', 'avate', 'evate', 'ivate', 'ete', 'erete', 'irete', 'ite', 'ereste',
    'ireste', 'ute', 'erai', 'irai', 'isci', 'endi', 'erei', 'irei', 'assi', 'ati', 'iti', 'eresti', 'iresti', 'uti',
    'avi', 'evi', 'isco', 'Yamo', 'iamo', 'avamo', 'evamo', 'ivamo', 'eremo', 'iremo', 'assimo', 'ammo', 'emmo',
    'eremmo', 'iremmo', 'immo', 'ano', 'iscano', 'avano', 'evano', 'ivano', 'eranno', 'iranno', 'ono', 'iscono',
    'arono', 'erono', 'irono', 'erebbero', 'irebbero', 'assero', 'essero', 'issero', 'ato', 'ito', 'uto', 'avo', 'evo',
    'erà', 'irà', 'erò', 'irò']).
x(norwegian, [
    'a', 'e', 'ede', 'ande', 'ende', 'ane', 'ene', 'hetene', 'erte', 'en', 'heten', 'ar', 'er', 'heter', 's', 'as',
    'es', 'edes', 'endes', 'enes', 'hetenes', 'ens', 'hetens', 'ers', 'ets', 'et', 'het', 'ert', 'ast', 'dt', 'vt',
    'leg', 'eleg', 'ig', 'eig', 'lig', 'elig', 'els', 'lov', 'elov', 'slov', 'hetslov']).
x(porter, [
    's', 'ies', 'sses', 'ss', 'bb', 'dd', 'ff', 'gg', 'bl', 'mm', 'nn', 'pp', 'rr', 'at', 'tt', 'iz', 'ed', 'eed',
    'ing', 'anci', 'enci', 'abli', 'eli', 'alli', 'ousli', 'entli', 'aliti', 'biliti', 'iviti', 'tional', 'ational',
    'alism', 'ation', 'ization', 'izer', 'ator', 'iveness', 'fulness', 'ousness', 'icate', 'ative', 'alize', 'iciti',
    'ical', 'ful', 'ness', 'ic', 'ance', 'ence', 'able', 'ible', 'ate', 'ive', 'ize', 'iti', 'al', 'ism', 'ion', 'er',
    'ous', 'ant', 'ent', 'ment', 'ement', 'ou']).
x(portuguese, [
    'ã', 'õ', 'a~', 'o~', 'ic', 'ad', 'os', 'iv', 'ante', 'avel', 'ível', 'abil', 'ica', 'ância', 'ência', 'ira',
    'adora', 'osa', 'ista', 'iva', 'eza', 'logía', 'idade', 'mente', 'amente', 'ável', 'ución', 'ico', 'ismo', 'oso',
    'amento', 'imento', 'ivo', 'aça~o', 'ador', 'icas', 'ências', 'iras', 'adoras', 'osas', 'istas', 'ivas', 'ezas',
    'logías', 'idades', 'uciones', 'adores', 'antes', 'aço~es', 'icos', 'ismos', 'osos', 'amentos', 'imentos', 'ivos',
    'ada', 'ida', 'ia', 'aria', 'eria', 'iria', 'ara', 'era', 'ava', 'asse', 'esse', 'isse', 'aste', 'este', 'iste',
    'ei', 'arei', 'erei', 'irei', 'am', 'iam', 'ariam', 'eriam', 'iriam', 'aram', 'eram', 'iram', 'avam', 'em', 'arem',
    'erem', 'irem', 'assem', 'essem', 'issem', 'ado', 'ido', 'ando', 'endo', 'indo', 'ara~o', 'era~o', 'ira~o', 'ar',
    'er', 'ir', 'as', 'adas', 'idas', 'ias', 'arias', 'erias', 'irias', 'aras', 'eras', 'avas', 'es', 'ardes', 'erdes',
    'irdes', 'ares', 'eres', 'ires', 'asses', 'esses', 'isses', 'astes', 'estes', 'istes', 'is', 'ais', 'eis', 'areis',
    'ereis', 'ireis', 'áreis', 'éreis', 'íreis', 'ásseis', 'ésseis', 'ísseis', 'áveis', 'íeis', 'aríeis', 'eríeis',
    'iríeis', 'ados', 'idos', 'amos', 'áramos', 'éramos', 'íramos', 'ávamos', 'íamos', 'aríamos', 'eríamos', 'iríamos',
    'emos', 'aremos', 'eremos', 'iremos', 'ássemos', 'êssemos', 'íssemos', 'imos', 'armos', 'ermos', 'irmos', 'ámos',
    'arás', 'erás', 'irás', 'eu', 'iu', 'ou', 'ará', 'erá', 'irá', 'a', 'i', 'o', 'á', 'í', 'ó', 'e', 'ç', 'é', 'ê']).
x(romanian, [
    'I', 'U', 'ea', 'aţia', 'aua', 'iua', 'aţie', 'ele', 'ile', 'iile', 'iei', 'atei', 'ii', 'ului', 'ul', 'elor',
    'ilor', 'iilor', 'icala', 'iciva', 'ativa', 'itiva', 'icale', 'aţiune', 'iţiune', 'atoare', 'itoare', 'ătoare',
    'icitate', 'abilitate', 'ibilitate', 'ivitate', 'icive', 'ative', 'itive', 'icali', 'atori', 'icatori', 'itori',
    'ători', 'icitati', 'abilitati', 'ivitati', 'icivi', 'ativi', 'itivi', 'icităi', 'abilităi', 'ivităi', 'icităţi',
    'abilităţi', 'ivităţi', 'ical', 'ator', 'icator', 'itor', 'ător', 'iciv', 'ativ', 'itiv', 'icală', 'icivă', 'ativă',
    'itivă', 'ica', 'abila', 'ibila', 'oasa', 'ata', 'ita', 'anta', 'ista', 'uta', 'iva', 'ic', 'ice', 'abile', 'ibile',
    'isme', 'iune', 'oase', 'ate', 'itate', 'ite', 'ante', 'iste', 'ute', 'ive', 'ici', 'abili', 'ibili', 'iuni', 'osi',
    'ati', 'itati', 'iti', 'anti', 'isti', 'uti', 'işti', 'ivi', 'ităi', 'oşi', 'ităţi', 'abil', 'ibil', 'ism', 'os',
    'at', 'it', 'ant', 'ist', 'ut', 'iv', 'ică', 'abilă', 'ibilă', 'oasă', 'ată', 'ită', 'antă', 'istă', 'ută', 'ivă',
    'ia', 'esc', 'ăsc', 'ind', 'ând', 'are', 'ere', 'ire', 'âre', 'se', 'ase', 'sese', 'ise', 'use', 'âse', 'eşte',
    'ăşte', 'eze', 'ai', 'eai', 'iai', 'sei', 'eşti', 'ăşti', 'ui', 'ezi', 'aşi', 'seşi', 'aseşi', 'seseşi', 'iseşi',
    'useşi', 'âseşi', 'işi', 'uşi', 'âşi', 'âi', 'aţi', 'eaţi', 'iaţi', 'eţi', 'iţi', 'arăţi', 'serăţi', 'aserăţi',
    'seserăţi', 'iserăţi', 'userăţi', 'âserăţi', 'irăţi', 'urăţi', 'ârăţi', 'âţi', 'am', 'eam', 'iam', 'em', 'asem',
    'sesem', 'isem', 'usem', 'âsem', 'im', 'ăm', 'arăm', 'serăm', 'aserăm', 'seserăm', 'iserăm', 'userăm', 'âserăm',
    'irăm', 'urăm', 'ârăm', 'âm', 'au', 'eau', 'iau', 'indu', 'ându', 'ez', 'ească', 'ară', 'seră', 'aseră', 'seseră',
    'iseră', 'useră', 'âseră', 'iră', 'ură', 'âră', 'ează', 'a', 'e', 'ie', 'i', 'ă']).
x(russian, [
    'вшись', 'ывшись', 'ившись', 'в', 'ыв', 'ив', 'вши', 'ывши', 'ивши', 'ему', 'ому', 'ых', 'их', 'ую', 'юю', 'ею',
    'ою', 'яя', 'ая', 'ые', 'ее', 'ие', 'ое', 'ыми', 'ими', 'ый', 'ей', 'ий', 'ой', 'ым', 'ем', 'им', 'ом', 'его',
    'ого', 'вш', 'ывш', 'ивш', 'щ', 'ющ', 'ующ', 'нн', 'сь', 'ся', 'ыт', 'ют', 'уют', 'ят', 'ет', 'ует', 'ит', 'ны',
    'ены', 'ть', 'ыть', 'ить', 'ешь', 'ишь', 'ю', 'ла', 'ыла', 'ила', 'на', 'ена', 'ете', 'ите', 'йте', 'уйте', 'ейте',
    'ли', 'ыли', 'или', 'й', 'уй', 'л', 'ыл', 'ил', 'н', 'ен', 'ло', 'ыло', 'ило', 'но', 'ено', 'нно', 'у', 'ях', 'иях',
    'ах', 'ы', 'ь', 'ью', 'ию', 'я', 'ья', 'ия', 'а', 'ев', 'ов', 'е', 'ье', 'и', 'еи', 'ии', 'ями', 'иями', 'ами',
    'ией', 'ям', 'иям', 'ам', 'ием', 'о', 'ост', 'ость', 'ейш', 'ейше']).
x(spanish, [
    'á', 'é', 'í', 'ó', 'ú', 'la', 'sela', 'le', 'me', 'se', 'lo', 'selo', 'las', 'selas', 'les', 'los', 'selos', 'nos',
    'ando', 'iendo', 'yendo', 'ándo', 'iéndo', 'ar', 'er', 'ir', 'ár', 'ér', 'ír', 'ic', 'ad', 'os', 'iv', 'able',
    'ible', 'ante', 'abil', 'ica', 'ancia', 'encia', 'adora', 'osa', 'ista', 'iva', 'anza', 'logía', 'idad', 'mente',
    'amente', 'ación', 'ución', 'ico', 'ismo', 'oso', 'amiento', 'imiento', 'ivo', 'ador', 'icas', 'ancias', 'encias',
    'adoras', 'osas', 'istas', 'ivas', 'anzas', 'logías', 'idades', 'ables', 'ibles', 'aciones', 'uciones', 'adores',
    'antes', 'icos', 'ismos', 'osos', 'amientos', 'imientos', 'ivos', 'ya', 'ye', 'yan', 'yen', 'yeron', 'yo', 'yas',
    'yes', 'yais', 'yamos', 'yó', 'aba', 'ada', 'ida', 'ara', 'iera', 'ía', 'aría', 'ería', 'iría', 'ed', 'id', 'ase',
    'iese', 'aste', 'iste', 'an', 'aban', 'aran', 'ieran', 'ían', 'arían', 'erían', 'irían', 'en', 'asen', 'iesen',
    'aron', 'ieron', 'arán', 'erán', 'irán', 'ado', 'ido', 'as', 'abas', 'adas', 'idas', 'aras', 'ieras', 'ías',
    'arías', 'erías', 'irías', 'es', 'ases', 'ieses', 'abais', 'arais', 'ierais', 'íais', 'aríais', 'eríais', 'iríais',
    'aseis', 'ieseis', 'asteis', 'isteis', 'áis', 'éis', 'aréis', 'eréis', 'iréis', 'ados', 'idos', 'amos', 'ábamos',
    'áramos', 'iéramos', 'íamos', 'aríamos', 'eríamos', 'iríamos', 'emos', 'aremos', 'eremos', 'iremos', 'ásemos',
    'iésemos', 'imos', 'arás', 'erás', 'irás', 'ís', 'ará', 'erá', 'irá', 'aré', 'eré', 'iré', 'ió', 'a', 'e', 'o']).
x(swedish, [
    'a', 'arna', 'erna', 'heterna', 'orna', 'ad', 'e', 'ade', 'ande', 'arne', 'are', 'aste', 'en', 'anden', 'aren',
    'heten', 'ern', 'ar', 'er', 'heter', 'or', 's', 'as', 'arnas', 'ernas', 'ornas', 'es', 'ades', 'andes', 'ens',
    'arens', 'hetens', 'erns', 'at', 'andet', 'het', 'ast', 'dd', 'gd', 'nn', 'dt', 'gt', 'kt', 'tt', 'ig', 'lig',
    'els', 'fullt', 'löst']).
x(turkish, [
    'm', 'n', 'miz', 'niz', 'muz', 'nuz', 'mız', 'nız', 'müz', 'nüz', 'leri', 'ları', 'ni', 'nu', 'nı', 'nü', 'in',
    'un', 'ın', 'ün', 'a', 'e', 'na', 'ne', 'da', 'ta', 'de', 'te', 'nda', 'nde', 'dan', 'tan', 'den', 'ten', 'ndan',
    'nden', 'la', 'le', 'ca', 'ce', 'im', 'um', 'ım', 'üm', 'sin', 'sun', 'sın', 'sün', 'iz', 'uz', 'ız', 'üz', 'siniz',
    'sunuz', 'sınız', 'sünüz', 'lar', 'ler', 'dir', 'tir', 'dur', 'tur', 'dır', 'tır', 'dür', 'tür', 'casına', 'cesine',
    'di', 'ti', 'dik', 'tik', 'duk', 'tuk', 'dık', 'tık', 'dük', 'tük', 'dim', 'tim', 'dum', 'tum', 'dım', 'tım', 'düm',
    'tüm', 'din', 'tin', 'dun', 'tun', 'dın', 'tın', 'dün', 'tün', 'du', 'tu', 'dı', 'tı', 'dü', 'tü', 'sa', 'se',
    'sak', 'sek', 'sam', 'sem', 'san', 'sen', 'miş', 'muş', 'mış', 'müş', 'b', 'c', 'd', 'ğ']).
