/*  pruebas.pl
    Pruebas automáticas del conocimiento y del motor (sin interacción).

    Uso:
        swipl -g correr_y_salir pruebas.pl
*/
:- encoding(utf8).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(aggregate)).
:- use_module(operadores).
:- use_module(conocimiento).
:- use_module(motor).

:- dynamic fallo/1.

% ---------- utilidades ----------
simbolos(A y B, L) :- !,
    simbolos(A, LA),
    simbolos(B, LB),
    append(LA, LB, L).
simbolos(no(S), [S]) :- !.
simbolos(S, [S]).

usado(S) :-
    conocimiento:regla(_ con _ si Cond),
    simbolos(Cond, Ss),
    memberchk(S, Ss), !.

tiene_regla(C) :-
    conocimiento:regla(C con _ si _), !.

con_respuestas(Pares) :-
    limpiar_respuestas,
    forall(member(S-V, Pares), registrar(S, V)).

casi(X, Y) :- abs(X - Y) < 1.0e-9.

% ---------- pruebas de consistencia de la base de conocimiento ----------
test_sintomas_existen :-
    forall(( conocimiento:regla(_ con _ si Cond), simbolos(Cond, Ss), member(S, Ss) ),
           conocimiento:sintoma(S, _)).

test_causas_existen :-
    forall(conocimiento:regla(C con _ si _),
           conocimiento:causa(C, _, _, _, _, _)).

test_todo_sintoma_se_usa :-
    forall(conocimiento:sintoma(S, _), usado(S)).

test_toda_causa_tiene_regla :-
    forall(conocimiento:causa(C, _, _, _, _, _), tiene_regla(C)).

test_certezas_validas :-
    forall(conocimiento:regla(_ con CF si _),
           ( number(CF), CF > 0, CF =< 1 )).

test_causas_validas :-
    forall(conocimiento:causa(_, A, _, _, D, K),
           ( conocimiento:area(A, _), between(1, 5, D), integer(K), K >= 0 )).

% ---------- pruebas del motor ----------
test_fuente_de_poder :-
    con_respuestas([no_enciende-s, sin_luces-s, cable_ok-s, luz_placa-n]),
    ranking(encendido, [C-Causa|_]),
    Causa == fuente_poder,
    casi(C, 0.85).

test_combinacion_de_certezas :-
    con_respuestas([no_enciende-s, sin_luces-s, cable_ok-s, luz_placa-n,
                    olor_quemado-s]),
    ranking(encendido, [C-Causa|_]),
    Causa == fuente_poder,
    casi(C, 0.94).           % 0.85 + 0.60 * (1 - 0.85)

test_cable_o_toma :-
    con_respuestas([no_enciende-s, cable_ok-n]),
    ranking(encendido, [C-Causa|_]),
    Causa == cable_o_toma,
    casi(C, 0.90).

test_dns :-
    con_respuestas([ping_ok-s, paginas_abren-n]),
    ranking(red, [_-Causa|_]),
    Causa == problema_dns.

test_ranking_vacio :-
    limpiar_respuestas,
    ranking(encendido, []).

test_primera_pregunta :-
    limpiar_respuestas,
    siguiente_pregunta(encendido, S),
    S == no_enciende.

test_pregunta_descarta :-
    con_respuestas([no_enciende-n]),
    siguiente_pregunta(encendido, S),
    \+ memberchk(S, [cable_ok, sin_luces, luz_placa]).

test_no_se_repite_pregunta :-
    con_respuestas([no_enciende-s]),
    siguiente_pregunta(encendido, S),
    S \== no_enciende.

test_sin_preguntas_al_final :-
    findall(S-n, conocimiento:sintoma(S, _), Pares),
    con_respuestas(Pares),
    \+ siguiente_pregunta(todas, _).

test_porque :-
    limpiar_respuestas,
    porque(no_enciende, encendido, Causas),
    memberchk(fuente_poder, Causas),
    memberchk(cable_o_toma, Causas).

test_arbol_de_demostracion :-
    con_respuestas([no_enciende-s, sin_luces-s, cable_ok-s, luz_placa-n]),
    pruebas_de(fuente_poder, [por(CF, Arbol)]),
    casi(CF, 0.85),
    arbol_lista(Arbol, Hojas),
    Hojas == [presente(no_enciende), presente(sin_luces),
              presente(cable_ok), ausente(luz_placa)].

test_plan_ordenado :-
    plan_reparacion([0.9-fuente_poder, 0.8-cable_o_toma, 0.2-boton_encendido],
                    0.4, Plan),
    Plan = [t(_, _, Primera, _, _), t(_, _, Segunda, _, _)],
    Primera == cable_o_toma,
    Segunda == fuente_poder.

test_frecuencias :-
    frecuencias([a, b, a, c, a, b], Pares),
    msort(Pares, [1-c, 2-b, 3-a]).

test_registrar_reemplaza :-
    limpiar_respuestas,
    registrar(no_enciende, s),
    registrar(no_enciende, n),
    findall(V, respuesta(no_enciende, V), [n]).

% ---------- ejecución ----------
prueba(sintomas_existen,          test_sintomas_existen).
prueba(causas_existen,            test_causas_existen).
prueba(todo_sintoma_se_usa,       test_todo_sintoma_se_usa).
prueba(toda_causa_tiene_regla,    test_toda_causa_tiene_regla).
prueba(certezas_validas,          test_certezas_validas).
prueba(causas_validas,            test_causas_validas).
prueba(fuente_de_poder,           test_fuente_de_poder).
prueba(combinacion_de_certezas,   test_combinacion_de_certezas).
prueba(cable_o_toma,              test_cable_o_toma).
prueba(dns,                       test_dns).
prueba(ranking_vacio,             test_ranking_vacio).
prueba(primera_pregunta,          test_primera_pregunta).
prueba(pregunta_descarta,         test_pregunta_descarta).
prueba(no_se_repite_pregunta,     test_no_se_repite_pregunta).
prueba(sin_preguntas_al_final,    test_sin_preguntas_al_final).
prueba(porque,                    test_porque).
prueba(arbol_de_demostracion,     test_arbol_de_demostracion).
prueba(plan_ordenado,             test_plan_ordenado).
prueba(frecuencias,               test_frecuencias).
prueba(registrar_reemplaza,       test_registrar_reemplaza).

ejecutar(Nombre, Meta) :-
    (   catch(Meta, Error, ( print_message(error, Error), fail ))
    ->  format("[OK]     ~w~n", [Nombre])
    ;   format("[FALLO]  ~w~n", [Nombre]),
        assertz(fallo(Nombre))
    ).

correr :-
    retractall(fallo(_)),
    forall(prueba(N, G), ejecutar(N, G)),
    aggregate_all(count, fallo(_), NF),
    aggregate_all(count, prueba(_, _), NT),
    (   NF =:= 0
    ->  format("~nTodas las pruebas pasaron (~d).~n", [NT])
    ;   format("~n~d de ~d pruebas fallaron.~n", [NF, NT])
    ).

correr_y_salir :-
    correr,
    (   fallo(_) -> halt(1) ; halt(0) ).
