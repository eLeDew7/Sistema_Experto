/*  operadores.pl
    Operadores propios para escribir el conocimiento casi en español
    (Conferencia 5: op/3, precedencia, posición y asociatividad).

    Ejemplo de regla escrita con ellos:

        regla(fuente_poder con 0.85 si no_enciende y sin_luces y no luz_placa).

    Para el intérprete es el término:

        regla( si( con(fuente_poder, 0.85),
                   y(no_enciende, y(sin_luces, no(luz_placa))) ) )

    Precedencias (menor número = se agrupa primero):
        no   600  fy   prefijo, negación de un síntoma
        y    700  xfy  conjunción de condiciones (asocia a la derecha)
        con  800  xfx  "causa con certeza"
        si   950  xfx  "cabeza si cuerpo" (menor que 999 para poder
                       usarlo directamente como argumento de regla/1)
*/
:- module(operadores, [
    op(950, xfx, si),
    op(800, xfx, con),
    op(700, xfy, y),
    op(600, fy,  no)
]).
