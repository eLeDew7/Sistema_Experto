# Sistema experto de diagnóstico de fallas de PC (Prolog)

Proyecto final de Programación Declarativa. Un "médico de computadoras": el usuario
responde preguntas de sí/no y el sistema deduce la causa más probable de la falla,
explica su razonamiento y propone un plan de reparación.

## Cómo ejecutarlo

Requiere SWI-Prolog 9 o superior (https://www.swi-prolog.org).

    swipl principal.pl            # abre el menú interactivo
    swipl -g correr_y_salir pruebas.pl   # pruebas automáticas

Si los acentos se ven mal en Windows, usa `swipl-win` en lugar de la consola `cmd`.

## Archivos

| Archivo           | Contenido |
|-------------------|-----------|
| `operadores.pl`   | Operadores propios (`si`, `con`, `y`, `no`) para escribir reglas casi en español |
| `conocimiento.pl` | Base de conocimiento: 6 áreas, 45 síntomas, 30 causas, 40 reglas y plan de reparación |
| `motor.pl`        | Motor de inferencia: metaintérprete con árbol de demostración, factores de certeza, preguntas inteligentes, ranking |
| `interfaz.pl`     | Menú, preguntas, explicaciones ¿cómo? y ¿por qué?, historial y modo experto |
| `principal.pl`    | Punto de entrada |
| `pruebas.pl`      | 20 pruebas automáticas (coherencia de la base y comportamiento del motor) |

Se crean al usar el programa: `historial.pl` (consultas guardadas) y `aprendido.pl`
(reglas agregadas en el modo experto). Se cargan solos al volver a abrirlo.

## Cómo se escribe el conocimiento

    regla(fuente_poder con 0.85 si no_enciende y sin_luces y cable_ok y no luz_placa).

Se lee: "la causa *fuente_poder* con certeza 0.85 si no enciende, no hay luces, el
cable está bien y NO hay luz en la placa". Los síntomas se responden con sí/no/no sé.

## Funcionalidades

1. **Factores de certeza.** Cada regla aporta una certeza; si varias reglas apoyan la
   misma causa se combinan con `C = C1 + C2 * (1 - C1)` (por ejemplo 0.85 y 0.60 dan 0.94).
2. **Seis áreas de diagnóstico:** encendido, lentitud, red, video, temperatura y ruidos.
3. **Preguntas inteligentes.** En cada paso se pregunta el síntoma que aparece en más
   reglas aún no descartadas; las respuestas descartan reglas y acortan la consulta.
4. **Modo experto.** Agrega causas, síntomas y reglas nuevas desde el menú con `assert`,
   sin tocar el código. Quedan guardadas en `aprendido.pl`.
5. **Historial.** Cada diagnóstico se guarda y se pueden ver estadísticas de las fallas más frecuentes.
6. **Plan de reparación** ordenado de lo más fácil y barato a lo más difícil, con costo estimado.
7. **Explicaciones.** `p` durante una pregunta responde "¿por qué me preguntas esto?";
   al final se puede pedir "¿cómo llegaste a esta conclusión?" de cada causa. `r` muestra el ranking parcial.

## Conceptos del curso que demuestra

- Hechos, reglas y objetivos; unificación y backtracking (Conferencias 1 a 3; todo el sistema).
- Listas y recursión (Conferencia 1): trazas, condiciones, ranking.
- Corte (Conferencia 4): fija la cláusula que se aplica en `demostrar/2`, `en_area/2` y `datos_causa/2`.
- Negación (Conferencia 4): `no síntoma` en una regla significa que el usuario respondió "no".
  No es negación como fracaso, porque no contestar no equivale a que el síntoma no exista.
  `\+` se usa solo en validaciones (`contradiccion/1`, `identificador/2`).
- Aritmética y operadores definidos con `op/3` (Conferencia 5): `operadores.pl`, `is` en las certezas.
- Metaprogramación (Conferencia 6): `clause/2` para leer las reglas, metaintérprete `demostrar/2`,
  `=..`, `functor/3` y `arg/3` para construir y validar condiciones.
- Base de datos dinámica (Conferencia 6): `assert`/`retract` para las respuestas, el historial y el aprendizaje.
- Segundo orden (Conferencia 6): `findall/3` y `setof/3`.
- Módulos (Conferencia 6): operadores, conocimiento, motor e interfaz separados.

Además se usan predicados de la biblioteca de SWI-Prolog que las conferencias no tratan:
`foldl/4`, `maplist/3`, `include/3`, `exclude/3`, `nth1/3`, `format/2` y `read_term/3`.

## Limitaciones conocidas

- Una respuesta "no sé" descarta las reglas que dependen de ese síntoma (no se estima).
- Las certezas son valores razonables elegidos a mano, no calculados con datos reales.
- El modo experto no permite editar ni borrar reglas; para eso se edita `conocimiento.pl` o `aprendido.pl`.
