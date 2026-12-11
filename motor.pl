/*  motor.pl
    Motor de inferencia del sistema experto. No lee ni escribe en pantalla:
    toda la entrada/salida está en interfaz.pl.

    Piezas:
      - Memoria de trabajo dinámica: respuesta(Sintoma, s|n|ns)  (assert/retract)
      - Metaintérprete (estilo "vainilla" de la Conferencia 6) que demuestra las
        condiciones de una regla y CONSTRUYE el árbol de la demostración,
        base de las explicaciones "¿cómo?".
      - Factores de certeza: las reglas de una misma causa se combinan con
        C = C1 + C2*(1-C1), usando foldl/4 (orden superior).
      - Preguntas inteligentes: se pregunta el síntoma que aparece en más
        reglas todavía sin resolver (findall + length).
      - Ranking de causas con setof/findall y plan de reparación ordenado.
*/
:- module(motor, [
    respuesta/2,          % memoria de trabajo (dinámico)
    registrar/2,
    limpiar_respuestas/0,
    siguiente_pregunta/2,
    porque/3,
    pruebas_de/2,
    combinar_cf/2,
    ranking/2,
    plan_reparacion/3,
    arbol_lista/2,
    frecuencias/2,
    texto_sintoma/2,
    nombre_causa/2
]).
:- encoding(utf8).
:- use_module(operadores).
:- use_module(conocimiento).

:- dynamic respuesta/2.

% ---------------------------------------------------------------
% Memoria de trabajo
% ---------------------------------------------------------------
% Una respuesta por síntoma: s (sí), n (no) o ns (no sé).
registrar(Sintoma, Valor) :-
    retractall(respuesta(Sintoma, _)),
    assertz(respuesta(Sintoma, Valor)).

limpiar_respuestas :-
    retractall(respuesta(_, _)).

% ---------------------------------------------------------------
% Acceso a las reglas mediante clause/2 (metapredicado, Conferencia 6)
% ---------------------------------------------------------------
regla_base(Causa, CF, Cond) :-
    clause(conocimiento:regla(Causa con CF si Cond), true).

en_area(_, todas) :- !.
en_area(Causa, Area) :-
    conocimiento:causa(Causa, Area, _, _, _, _).

% ---------------------------------------------------------------
% Metaintérprete con árbol de demostración
%   demostrar(+Condicion, -Arbol)
% Arbol puede ser: true | presente(S) | ausente(S) | (A y B)
% ---------------------------------------------------------------
demostrar(true, true) :- !.
demostrar(A y B, PA y PB) :- !,
    demostrar(A, PA),
    demostrar(B, PB).
demostrar(no(S), ausente(S)) :- !,
    respuesta(S, n).
demostrar(S, presente(S)) :-
    respuesta(S, s).

% Aplana el árbol en una lista de hojas (para mostrarlo).
arbol_lista(true, []).
arbol_lista(presente(S), [presente(S)]).
arbol_lista(ausente(S), [ausente(S)]).
arbol_lista(A y B, L) :-
    arbol_lista(A, LA),
    arbol_lista(B, LB),
    append(LA, LB, L).

% pruebas_de(+Causa, -Pruebas): una prueba por cada regla de la causa que se
% cumple con las respuestas dadas. Falla si ninguna regla se cumple.
pruebas_de(Causa, Pruebas) :-
    findall(por(CF, Arbol),
            ( regla_base(Causa, CF, Cond),
              demostrar(Cond, Arbol) ),
            Pruebas),
    Pruebas \== [].

% ---------------------------------------------------------------
% Factores de certeza
% ---------------------------------------------------------------
combinar_cf(Pruebas, Total) :-
    foldl(acumula_cf, Pruebas, 0.0, Total).

acumula_cf(por(CF, _), Previo, Nuevo) :-
    Nuevo is Previo + CF * (1 - Previo).

% ---------------------------------------------------------------
% Ranking de causas posibles en un área (o en todas)
% ---------------------------------------------------------------
ranking(Area, Ranking) :-
    (   setof(C, CF^Cond^( regla_base(C, CF, Cond), en_area(C, Area) ), Causas)
    ->  true
    ;   Causas = []
    ),
    findall(Cert-Causa,
            ( member(Causa, Causas),
              pruebas_de(Causa, Pruebas),
              combinar_cf(Pruebas, Cert) ),
            Pares),
    sort(0, @>=, Pares, Ranking).          % de mayor a menor certeza

% ---------------------------------------------------------------
% Preguntas inteligentes
% ---------------------------------------------------------------
% Estado de un literal de condición según las respuestas conocidas:
%   ok            se cumple
%   muerto        ya no puede cumplirse (respuesta contraria o "no sé")
%   pendiente(S)  falta preguntar el síntoma S
estado_lit(no(S), Estado) :- !,
    (   respuesta(S, V)
    ->  (   V == n -> Estado = ok ; Estado = muerto )
    ;   Estado = pendiente(S)
    ).
estado_lit(S, Estado) :-
    (   respuesta(S, V)
    ->  (   V == s -> Estado = ok ; Estado = muerto )
    ;   Estado = pendiente(S)
    ).

cond_lista(true, []) :- !.
cond_lista(A y B, L) :- !,
    cond_lista(A, LA),
    cond_lista(B, LB),
    append(LA, LB, L).
cond_lista(X, [X]).

% Estado de una regla: muerta | cumplida | pendiente(ListaDeSintomas)
estado_regla(Cond, Estado) :-
    cond_lista(Cond, Literales),
    maplist(estado_lit, Literales, Estados),
    (   memberchk(muerto, Estados)
    ->  Estado = muerta
    ;   findall(S, member(pendiente(S), Estados), Pend),
        (   Pend == []
        ->  Estado = cumplida
        ;   Estado = pendiente(Pend)
        )
    ).

% Número de veces que aparece cada elemento: lista de N-Elemento.
frecuencias(Lista, Pares) :-
    sort(Lista, Unicos),
    findall(N-E,
            ( member(E, Unicos),
              include(==(E), Lista, Iguales),
              length(Iguales, N) ),
            Pares).

% siguiente_pregunta(+Area, -Sintoma): el síntoma desconocido que interviene
% en más reglas pendientes (el que más ayuda a confirmar o descartar causas).
% Si dos empatan, gana el que se declaró antes en sintoma/2 (de lo más
% general a lo más específico). Falla si ya no queda nada útil que preguntar.
siguiente_pregunta(Area, Sintoma) :-
    findall(S,
            ( regla_base(C, _, Cond),
              en_area(C, Area),
              estado_regla(Cond, pendiente(Ss)),
              member(S, Ss) ),
            Todos),
    Todos \== [],
    frecuencias(Todos, Pares),
    findall(Id, conocimiento:sintoma(Id, _), Declarados),
    findall(N-NegPos-S,
            ( member(N-S, Pares),
              nth1(Pos, Declarados, S),
              NegPos is -Pos ),
            Claves),
    sort(0, @>=, Claves, [_-_-Sintoma|_]).

% porque(+Sintoma, +Area, -Causas): causas cuyas reglas pendientes usan el
% síntoma. Sirve para responder "¿por qué me preguntas esto?".
porque(Sintoma, Area, Causas) :-
    (   setof(C, CF^Cond^Ss^( regla_base(C, CF, Cond),
                              en_area(C, Area),
                              estado_regla(Cond, pendiente(Ss)),
                              memberchk(Sintoma, Ss) ),
              Lista)
    ->  Causas = Lista
    ;   Causas = []
    ).

% ---------------------------------------------------------------
% Plan de reparación: causas con certeza >= Umbral, de lo más fácil a lo
% más difícil (y a igual dificultad, de lo más barato a lo más caro).
% ---------------------------------------------------------------
plan_reparacion(Ranking, Umbral, Plan) :-
    findall(t(Dif, Costo, Causa, Cert, Accion),
            ( member(Cert-Causa, Ranking),
              Cert >= Umbral,
              conocimiento:causa(Causa, _, _, Accion, Dif, Costo) ),
            Ts),
    sort(Ts, Plan).

% ---------------------------------------------------------------
% Textos
% ---------------------------------------------------------------
texto_sintoma(S, Texto) :-
    (   conocimiento:sintoma(S, T) -> Texto = T ; Texto = S ).

nombre_causa(C, Nombre) :-
    (   conocimiento:causa(C, _, N, _, _, _) -> Nombre = N ; Nombre = C ).
