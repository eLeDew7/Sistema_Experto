/*  interfaz.pl
    Menú interactivo, preguntas al usuario, explicaciones, historial en archivo
    y modo experto (aprendizaje de reglas con assert).

    Toda la entrada/salida del sistema vive aquí; el razonamiento está en motor.pl.
*/
:- module(interfaz, [menu_principal/0]).
:- encoding(utf8).
:- use_module(library(readutil)).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(aggregate)).
:- use_module(operadores).
:- use_module(conocimiento).
:- use_module(motor).

% consulta(Fecha, Area, Causa, PorcentajeCerteza)   historial de diagnósticos
% aprendido(Termino)                                 conocimiento agregado por el experto
:- dynamic consulta/4, aprendido/1, cargado/0, dir_base/1.

% Carpeta donde está este archivo: allí se guardan historial.pl y aprendido.pl
:- prolog_load_context(directory, Dir), assertz(dir_base(Dir)).

archivo(Nombre, Ruta) :-
    (   dir_base(D) -> true ; D = '.' ),
    atomic_list_concat([D, '/', Nombre], Ruta).

% ===============================================================
% Entrada
% ===============================================================
% leer_linea/1: línea en minúsculas y sin espacios sobrantes. En fin de
% archivo devuelve "q" para que ningún bucle se quede esperando.
leer_linea(Linea) :-
    read_line_to_string(user_input, L0),
    (   L0 == end_of_file
    ->  Linea = "q"
    ;   normalize_space(string(L1), L0),
        string_lower(L1, Linea)
    ).

leer_opcion(Linea) :-
    format("> ", []),
    flush_output,
    leer_linea(Linea).

% pedir/2: texto libre (conserva mayúsculas). Falla si la línea está vacía
% o se acabó la entrada: así se cancela el modo experto.
pedir(Prompt, Texto) :-
    format("~w", [Prompt]),
    flush_output,
    read_line_to_string(user_input, L0),
    L0 \== end_of_file,
    normalize_space(string(Texto), L0),
    Texto \== "".

pedir_atomo(Prompt, Atomo) :-
    pedir(Prompt, Texto),
    atom_string(Atomo, Texto).

pedir_entero(Prompt, Min, Max, N) :-
    pedir(Prompt, S),
    (   catch(number_string(N0, S), _, fail),
        integer(N0), N0 >= Min, N0 =< Max
    ->  N = N0
    ;   format("Escribe un numero entero entre ~d y ~d.~n", [Min, Max]),
        pedir_entero(Prompt, Min, Max, N)
    ).

pedir_certeza(CF) :-
    pedir('Certeza de la regla (entre 0.05 y 1, ej. 0.7): ', S),
    split_string(S, ",", "", Partes),
    atomic_list_concat(Partes, '.', Atomo),     % acepta 0,7 como 0.7
    (   atom_number(Atomo, N), number(N), N >= 0.05, N =< 1
    ->  CF is round(N * 100) / 100.0
    ;   format("Escribe un numero entre 0.05 y 1.~n", []),
        pedir_certeza(CF)
    ).

% ===============================================================
% Menú principal
% ===============================================================
menu_principal :-
    prompt(_, ''),
    cargar_datos,
    format("~n=============================================~n", []),
    format("  SISTEMA EXPERTO DE DIAGNOSTICO DE PC~n", []),
    format("  Programacion declarativa en Prolog~n", []),
    format("=============================================~n", []),
    bucle_menu.

bucle_menu :-
    format("~n--- MENU PRINCIPAL ---~n", []),
    format("  1. Diagnosticar un problema~n", []),
    format("  2. Historial y estadisticas~n", []),
    format("  3. Modo experto: agregar una regla~n", []),
    format("  4. Ver la base de conocimiento~n", []),
    format("  0. Salir~n", []),
    leer_opcion(Op),
    (   memberchk(Op, ["0", "q", "salir"])
    ->  format("~nHasta pronto.~n", [])
    ;   opcion(Op, Meta)
    ->  ejecutar(Meta),
        bucle_menu
    ;   format("Opcion no valida.~n", []),
        bucle_menu
    ).

opcion("1", diagnosticar).
opcion("2", historial).
opcion("3", modo_experto).
opcion("4", ver_conocimiento).

% Un error en una opción no debe cerrar el programa.
ejecutar(Meta) :-
    (   catch(Meta, Error, print_message(error, Error))
    ->  true
    ;   true
    ).

% ===============================================================
% Elegir área
% ===============================================================
% elegir_area(+Modo, -Area): Modo = con_todas | sin_todas.
% Devuelve un id de área, todas (solo con_todas) o cancelar.
elegir_area(Modo, Area) :-
    findall(Id-Desc, area(Id, Desc), Areas),
    length(Areas, N),
    format("~nAreas:~n", []),
    forall(nth1(I, Areas, _-Desc), format("  ~d. ~w~n", [I, Desc])),
    N1 is N + 1,
    (   Modo == con_todas
    ->  format("  ~d. No se / revisar todas las areas~n", [N1])
    ;   true
    ),
    format("  0. Volver~n", []),
    leer_opcion(O),
    (   memberchk(O, ["0", "q"])
    ->  Area = cancelar
    ;   catch(number_string(K, O), _, fail), integer(K), K >= 1, K =< N
    ->  nth1(K, Areas, Area-_)
    ;   Modo == con_todas, catch(number_string(K2, O), _, fail), K2 =:= N1
    ->  Area = todas
    ;   format("Opcion no valida.~n", []),
        elegir_area(Modo, Area)
    ).

% ===============================================================
% Diagnóstico
% ===============================================================
diagnosticar :-
    elegir_area(con_todas, Area),
    (   Area == cancelar
    ->  true
    ;   limpiar_respuestas,
        format("~nResponde cada pregunta con:~n", []),
        format("  s = si   n = no   ? = no se~n", []),
        format("  p = por que me preguntas esto   r = ranking parcial   t = terminar ya~n", []),
        interrogar(Area, inicio),
        resultado(Area)
    ).

% Bucle de preguntas. Avisado = inicio | avisado (si ya se ofreció parar
% por haber una causa con certeza alta).
interrogar(Area, Avisado) :-
    (   siguiente_pregunta(Area, S)
    ->  preguntar(S, Area, Resp),
        (   Resp == terminar
        ->  true
        ;   Avisado == inicio,
            certeza_alta(Area, Causa, Cert)
        ->  (   quiere_seguir(Causa, Cert)
            ->  interrogar(Area, avisado)
            ;   true
            )
        ;   interrogar(Area, Avisado)
        )
    ;   true
    ).

certeza_alta(Area, Causa, Cert) :-
    ranking(Area, [Cert-Causa|_]),
    Cert >= 0.85.

quiere_seguir(Causa, Cert) :-
    nombre_causa(Causa, Nombre),
    P is round(Cert * 100),
    format("~nYa hay una causa con certeza alta: ~w (~d%).~n", [Nombre, P]),
    format("¿Quieres seguir con mas preguntas para afinar? (s/n)~n", []),
    leer_opcion(R),
    memberchk(R, ["s", "si", "sí", "y"]).

preguntar(S, Area, Resp) :-
    texto_sintoma(S, Texto),
    format("~n~w~n  [s / n / ? / p / r / t]~n", [Texto]),
    leer_opcion(R),
    (   respuesta_usuario(R, Tipo)
    ->  atender(Tipo, S, Area, Resp)
    ;   format("  No entendi. Responde s, n, ?, p, r o t.~n", []),
        preguntar(S, Area, Resp)
    ).

respuesta_usuario(R, s)        :- memberchk(R, ["s", "si", "sí", "y", "yes"]).
respuesta_usuario(R, n)        :- memberchk(R, ["n", "no"]).
respuesta_usuario(R, ns)       :- memberchk(R, ["?", "ns", "no se", "no sé"]).
respuesta_usuario(R, por_que)  :- memberchk(R, ["p", "por que", "por qué", "porque"]).
respuesta_usuario(R, parcial)  :- memberchk(R, ["r", "ranking"]).
respuesta_usuario(R, terminar) :- memberchk(R, ["t", "q", "terminar", "salir"]).

atender(s,  S, _, s)   :- registrar(S, s).
atender(n,  S, _, n)   :- registrar(S, n).
atender(ns, S, _, ns)  :- registrar(S, ns).
atender(por_que, S, Area, Resp) :-
    explicar_porque(S, Area),
    preguntar(S, Area, Resp).
atender(parcial, S, Area, Resp) :-
    ranking_parcial(Area),
    preguntar(S, Area, Resp).
atender(terminar, _, _, terminar).

% ¿Por qué me preguntas esto?  -> causas cuyas reglas pendientes usan el síntoma
explicar_porque(S, Area) :-
    porque(S, Area, Causas),
    (   Causas == []
    ->  format("  Esta pregunta ya no afecta a ninguna causa pendiente.~n", [])
    ;   format("  Te pregunto esto porque la respuesta ayuda a confirmar o descartar:~n", []),
        forall(member(C, Causas),
               (   nombre_causa(C, N),
                   format("    - ~w~n", [N])
               ))
    ).

ranking_parcial(Area) :-
    ranking(Area, R),
    (   R == []
    ->  format("  Todavia ninguna causa tiene una regla completa.~n", [])
    ;   format("  Ranking parcial:~n", []),
        mostrar_ranking(R, "    ")
    ).

% ===============================================================
% Resultado, plan de reparación y explicación "¿cómo?"
% ===============================================================
resultado(Area) :-
    ranking(Area, Ranking),
    format("~n=== RESULTADO DEL DIAGNOSTICO ===~n", []),
    (   Ranking == []
    ->  format("Con las respuestas dadas no se pudo identificar ninguna causa.~n", []),
        format("Prueba con otra area o consulta a un tecnico.~n", [])
    ;   format("Causas probables, de mayor a menor certeza:~n", []),
        mostrar_ranking(Ranking, "  "),
        Ranking = [Cert-Causa|_],
        guardar_consulta(Area, Causa, Cert),
        plan(Ranking),
        menu_explicaciones(Ranking)
    ).

mostrar_ranking(Ranking, Sangria) :-
    forall(nth1(I, Ranking, Cert-Causa),
           (   nombre_causa(Causa, Nombre),
               P is round(Cert * 100),
               format("~w~d. ~w - ~d%~n", [Sangria, I, Nombre, P])
           )).

plan(Ranking) :-
    plan_reparacion(Ranking, 0.40, Plan),
    (   Plan == []
    ->  true
    ;   format("~n=== PLAN DE REPARACION (de lo mas facil a lo mas dificil) ===~n", []),
        forall(nth1(I, Plan, t(Dif, Costo, Causa, Cert, Accion)),
               (   nombre_causa(Causa, Nombre),
                   P is round(Cert * 100),
                   dificultad_texto(Dif, DifTxt),
                   format("~d. ~w (certeza ~d%)~n", [I, Nombre, P]),
                   format("   Que hacer:  ~w~n", [Accion]),
                   format("   Dificultad: ~w   Costo estimado: ~d USD~n", [DifTxt, Costo])
               ))
    ).

dificultad_texto(Dif, Texto) :-
    Resto is 5 - Dif,
    format(atom(Texto), "~*c~*c (~d/5)", [Dif, 0'#, Resto, 0'-, Dif]).

menu_explicaciones(Ranking) :-
    format("~nEscribe el numero de una causa para ver COMO llegue a esa conclusion~n", []),
    format("(enter para terminar):~n", []),
    leer_opcion(L),
    (   memberchk(L, ["", "0", "q"])
    ->  true
    ;   catch(number_string(N, L), _, fail), integer(N), N >= 1,
        nth1(N, Ranking, Cert-Causa)
    ->  explicar_como(Causa, Cert),
        menu_explicaciones(Ranking)
    ;   format("Numero no valido.~n", []),
        menu_explicaciones(Ranking)
    ).

% ¿Cómo llegaste a esta conclusión?  -> usa el árbol del metaintérprete
explicar_como(Causa, Cert) :-
    nombre_causa(Causa, Nombre),
    P is round(Cert * 100),
    format("~nConclusion: ~w (certeza ~d%)~n", [Nombre, P]),
    pruebas_de(Causa, Pruebas),
    length(Pruebas, NP),
    format("Se cumplieron ~d regla(s) para esta causa:~n", [NP]),
    forall(nth1(I, Pruebas, por(CF, Arbol)),
           (   CFp is round(CF * 100),
               format("~n  Regla ~d (certeza base ~d%):~n", [I, CFp]),
               arbol_lista(Arbol, Hojas),
               forall(member(H, Hojas), explicar_hoja(H))
           )),
    (   NP > 1
    ->  format("~nComo hay varias reglas, se combinan con C = C1 + C2 x (1 - C1):~n", []),
        format("certeza final = ~d%~n", [P])
    ;   true
    ).

explicar_hoja(presente(S)) :-
    texto_sintoma(S, T),
    format("    - Respondiste SI a: ~w~n", [T]).
explicar_hoja(ausente(S)) :-
    texto_sintoma(S, T),
    format("    - Respondiste NO a: ~w~n", [T]).

% ===============================================================
% Historial (archivo historial.pl)
% ===============================================================
guardar_consulta(Area, Causa, Cert) :-
    get_time(Ahora),
    format_time(atom(Fecha), '%Y-%m-%d %H:%M', Ahora),
    Pct is round(Cert * 100),
    assertz(consulta(Fecha, Area, Causa, Pct)),
    guardar_historial.

guardar_historial :-
    archivo('historial.pl', Ruta),
    catch(
        setup_call_cleanup(
            open(Ruta, write, S, [encoding(utf8)]),
            forall(consulta(F, A, C, P),
                   format(S, "~q.~n", [consulta(F, A, C, P)])),
            close(S)),
        Error,
        print_message(warning, Error)).

cargar_historial :-
    archivo('historial.pl', Ruta),
    (   exists_file(Ruta)
    ->  catch(
            setup_call_cleanup(
                open(Ruta, read, S, [encoding(utf8)]),
                leer_historial(S),
                close(S)),
            Error,
            print_message(warning, Error))
    ;   true
    ).

leer_historial(S) :-
    read(S, T),
    (   T == end_of_file
    ->  true
    ;   T = consulta(_, _, _, _)
    ->  assertz(T),
        leer_historial(S)
    ;   leer_historial(S)
    ).

historial :-
    findall(C, consulta(_, _, C, _), Causas),
    (   Causas == []
    ->  format("~nAun no hay consultas guardadas.~n", [])
    ;   length(Causas, N),
        format("~nConsultas realizadas: ~d~n", [N]),
        frecuencias(Causas, Pares),
        sort(0, @>=, Pares, Orden),
        format("~nFallas diagnosticadas con mas frecuencia:~n", []),
        forall(member(K-Cs, Orden),
               (   nombre_causa(Cs, Nom),
                   format("  ~d x ~w~n", [K, Nom])
               )),
        findall(A, consulta(_, A, _, _), Areas),
        frecuencias(Areas, ParesA),
        sort(0, @>=, ParesA, OrdenA),
        format("~nConsultas por area:~n", []),
        forall(member(KA-Ar, OrdenA),
               format("  ~d x ~w~n", [KA, Ar])),
        ultimas_consultas
    ).

ultimas_consultas :-
    findall(c(F, A, C, P), consulta(F, A, C, P), Todas),
    reverse(Todas, Rev),
    length(Rev, L),
    (   L > 5
    ->  length(Cinco, 5),
        append(Cinco, _, Rev)
    ;   Cinco = Rev
    ),
    format("~nUltimas consultas:~n", []),
    forall(member(c(F1, A1, C1, P1), Cinco),
           (   nombre_causa(C1, N),
               format("  ~w  [~w]  ~w (~d%)~n", [F1, A1, N, P1])
           )).

% ===============================================================
% Ver la base de conocimiento
% ===============================================================
ver_conocimiento :-
    forall(area(A, Desc),
           (   format("~n[~w] ~w~n", [A, Desc]),
               forall(causa(C, A, Nombre, _, _, _),
                      (   format("  * ~w (~w)~n", [Nombre, C]),
                          forall(clause(conocimiento:regla(C con CF si Cond), true),
                                 (   cond_texto(Cond, Txt),
                                     P is round(CF * 100),
                                     format("      ~d%  si ~w~n", [P, Txt])
                                 ))
                      ))
           )),
    aggregate_all(count, clause(conocimiento:regla(_ con _ si _), true), NR),
    aggregate_all(count, sintoma(_, _), NS),
    format("~nTotal: ~d reglas y ~d sintomas.~n", [NR, NS]).

% Condición -> texto en la misma sintaxis con operadores del archivo de reglas.
cond_texto(A y B, T) :- !,
    cond_texto(A, TA),
    cond_texto(B, TB),
    format(atom(T), "~w y ~w", [TA, TB]).
cond_texto(no(S), T) :- !,
    format(atom(T), "no ~q", [S]).
cond_texto(S, T) :-
    format(atom(T), "~q", [S]).

% ===============================================================
% Modo experto: aprender una regla nueva (assert)
% ===============================================================
modo_experto :-
    format("~n=== MODO EXPERTO: agregar una regla nueva ===~n", []),
    format("(deja una respuesta vacia y pulsa enter para cancelar)~n~n", []),
    (   aprender
    ->  true
    ;   format("~nOperacion cancelada.~n", [])
    ).

aprender :-
    pedir_id('Identificador de la causa (ej. fuente_poder o una nueva): ', Causa),
    datos_causa(Causa, NuevaCausa),
    listar_sintomas,
    pedir_literales(Lits),
    \+ contradiccion(Lits),
    ids_de_literales(Lits, Ids),
    pedir_sintomas_nuevos(Ids, NuevosSintomas),
    pedir_certeza(CF),
    lista_a_cond(Lits, Cond),
    cond_valida(Cond),
    Regla = regla(Causa con CF si Cond),
    append([NuevaCausa, NuevosSintomas, [Regla]], Nuevos0),
    flatten(Nuevos0, Nuevos),
    agregar(Regla, Nuevos).

contradiccion(Lits) :-
    member(no(S), Lits),
    memberchk(S, Lits),
    format("Contradiccion: '~w' aparece afirmado y negado.~n", [S]).

agregar(Regla, Nuevos) :-
    Regla = regla(Causa con _ si Cond),
    (   clause(conocimiento:regla(Causa con _ si Cond), true)
    ->  format("~nEsa regla ya existe; no se agrego nada.~n", [])
    ;   forall(member(T, Nuevos),
               (   assertz(conocimiento:T),
                   assertz(aprendido(T))
               )),
        guardar_aprendido,
        format("~nRegla agregada. Ya se usa en los diagnosticos y quedo guardada.~n", [])
    ).

% -- datos de la causa --------------------------------------------------
datos_causa(Causa, []) :-
    causa(Causa, _, Nombre, _, _, _), !,
    format("La causa ya existe (~w). Se le agregara una regla mas.~n", [Nombre]).
datos_causa(Causa, [causa(Causa, Area, Nombre, Accion, Dif, Costo)]) :-
    format("Causa nueva. Elige el area a la que pertenece.~n", []),
    elegir_area_concreta(Area),
    pedir_atomo('Nombre de la causa: ', Nombre),
    pedir_atomo('Accion recomendada: ', Accion),
    pedir_entero('Dificultad de la reparacion (1 a 5): ', 1, 5, Dif),
    pedir_entero('Costo estimado en USD (0 o mas): ', 0, 100000, Costo).

elegir_area_concreta(Area) :-
    elegir_area(sin_todas, A),
    A \== cancelar,
    Area = A.

% -- condiciones --------------------------------------------------------
listar_sintomas :-
    findall(Id, sintoma(Id, _), Ids),
    atomic_list_concat(Ids, ', ', Texto),
    format("~nSintomas existentes: ~w~n", [Texto]),
    format("Escribe las condiciones separadas por comas. Usa 'no' para negar.~n", []),
    format("Ejemplo: no_enciende, no cable_ok, sin_luces~n", []),
    format("Si usas un sintoma que no existe, se creara.~n~n", []).

pedir_literales(Lits) :-
    pedir('Condiciones: ', Texto),
    split_string(Texto, ",", " ", T0),
    exclude(==(""), T0, Trozos),
    (   Trozos \== [],
        maplist(literal_desde_texto, Trozos, L0)
    ->  Lits = L0
    ;   format("Formato no valido. Ejemplo: no_enciende, no cable_ok~n", []),
        pedir_literales(Lits)
    ).

literal_desde_texto(Texto, Lit) :-
    split_string(Texto, " ", " ", P0),
    exclude(==(""), P0, Partes),
    (   Partes = [Id]
    ->  identificador(Id, A),
        Lit = A
    ;   Partes = ["no", Id]
    ->  identificador(Id, A),
        Lit =.. [no, A]
    ).

ids_de_literales(Lits, Ids) :-
    maplist(id_literal, Lits, Ids0),
    sort(Ids0, Ids).

id_literal(no(S), S) :- !.
id_literal(S, S).

pedir_sintomas_nuevos([], []).
pedir_sintomas_nuevos([Id|Ids], Nuevos) :-
    (   sintoma(Id, _)
    ->  pedir_sintomas_nuevos(Ids, Nuevos)
    ;   format("El sintoma '~w' es nuevo.~n", [Id]),
        pedir_atomo('Pregunta para el usuario (ej. ¿Se ve humo?): ', Pregunta),
        pedir_sintomas_nuevos(Ids, Resto),
        Nuevos = [sintoma(Id, Pregunta)|Resto]
    ).

% Identificador: minúscula inicial, luego minúsculas, dígitos o _
pedir_id(Prompt, Atomo) :-
    pedir(Prompt, Str),
    (   identificador(Str, A)
    ->  Atomo = A
    ;   format("Identificador no valido (minusculas, digitos y _, empezando por letra).~n", []),
        pedir_id(Prompt, Atomo)
    ).

identificador(Str, Atomo) :-
    \+ memberchk(Str, ["no", "y", "si", "con", "true"]),
    string_codes(Str, [C|Cs]),
    C >= 0'a, C =< 0'z,
    forall(member(X, Cs), codigo_id(X)),
    atom_string(Atomo, Str).

codigo_id(X) :- X >= 0'a, X =< 0'z.
codigo_id(X) :- X >= 0'0, X =< 0'9.
codigo_id(X) :- X =:= 0'_.

% [a, no(b), c]  ->  a y no(b) y c   (construido con =.. )
lista_a_cond([X], X) :- !.
lista_a_cond([X|Xs], Cond) :-
    lista_a_cond(Xs, Resto),
    Cond =.. [y, X, Resto].

% Comprueba con functor/3 y =.. que la condición está bien formada.
cond_valida(Cond) :-
    functor(Cond, y, 2), !,
    Cond =.. [_, A, B],
    cond_valida(A),
    cond_valida(B).
cond_valida(Cond) :-
    functor(Cond, no, 1), !,
    arg(1, Cond, S),
    atom(S).
cond_valida(S) :-
    atom(S).

% -- persistencia del conocimiento aprendido ---------------------------------
guardar_aprendido :-
    archivo('aprendido.pl', Ruta),
    catch(
        setup_call_cleanup(
            open(Ruta, write, S, [encoding(utf8)]),
            (   format(S, "% Conocimiento agregado desde el modo experto~n", []),
                forall(aprendido(T), escribir_termino(S, T))
            ),
            close(S)),
        Error,
        print_message(warning, Error)).

escribir_termino(S, regla(Causa con CF si Cond)) :- !,
    cond_texto(Cond, Txt),
    format(S, "regla(~q con ~w si ~w).~n", [Causa, CF, Txt]).
escribir_termino(S, T) :-
    format(S, "~q.~n", [T]).

cargar_aprendido :-
    archivo('aprendido.pl', Ruta),
    (   exists_file(Ruta)
    ->  catch(
            setup_call_cleanup(
                open(Ruta, read, S, [encoding(utf8)]),
                leer_terminos(S),
                close(S)),
            Error,
            print_message(warning, Error))
    ;   true
    ).

leer_terminos(S) :-
    read_term(S, T, [module(conocimiento)]),
    (   T == end_of_file
    ->  true
    ;   assertz(conocimiento:T),
        assertz(aprendido(T)),
        leer_terminos(S)
    ).

cargar_datos :-
    (   cargado
    ->  true
    ;   cargar_historial,
        cargar_aprendido,
        assertz(cargado)
    ).
