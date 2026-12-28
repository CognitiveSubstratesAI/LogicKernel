% ORIGINAL: loaded before packages/sgml/test_sgml_write.pl by test_s13plt_sgml.jl. swipl 11.1.0's own answer to
% test_sgml_write/0 is the error below, raised at utf8-ru.xml: xml_name/1 takes ASCII names. The files after it are not
% reached, so sgml_write_others/0 asks every other file, as fp/1 of the test file does.
sgml_write_raises :-
    catch(user:test_sgml_write, error(E, _), true),
    E == domain_error(xml_name, 'Человек').

sgml_write_others :-
    expand_file_name('Test/*', Files),
    findall(File,
            ( member(File, Files),
              file_name_extension(_, Ext, File),
              test_sgml_write:ml_file(Ext),
              file_base_name(File, Base),
              \+ test_sgml_write:blocked(Base),
              \+ test_sgml_write:utf8(Base)
            ), Asked),
    length(Asked, N),
    N >= 37,
    retractall(test_sgml_write:failed(_, _)),
    forall(( member(File, Asked), member(Encoding, [iso_latin_1, utf8]) ),
           test_sgml_write:fixed_point(File, Encoding)),
    \+ test_sgml_write:failed(_, _).
