% ORIGINAL: no swipl-devel counterpart. The Prolog half of test/core_lang/up_tests_runner.jl: what upstream's driver tests/test.pl
% (af9e2e7e, lines 39 to 56) sets before it runs the files of a directory. Its TZ is not set: no vendored file reads the local time.

:- set_prolog_flag(optimise_debug, false).
:- set_prolog_flag(xpce, false).
:- set_prolog_flag(agc_close_streams, true).

:- use_module(library(plunit)).
:- use_module(library(lists)).
:- use_module(library(option)).
:- use_module(library(error)).
:- use_module(library(thread)).

:- set_test_options([load(always)]).

% What swipl's start has done before it runs the driver ('$initialise', boot/toplevel.pl initialise_prolog): the flags of the toplevel and
% the debugger. iso_message//1 of boot/messages.pl reads print_write_options for a culprit; without the flag it fails.
:- '$toplevel':init_debug_flags.
