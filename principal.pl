/*  principal.pl
    Punto de entrada del sistema experto de diagnóstico de PC.

    Uso:
        swipl principal.pl
*/
:- use_module(interfaz).

iniciar :-
    menu_principal.

:- initialization(iniciar, main).
