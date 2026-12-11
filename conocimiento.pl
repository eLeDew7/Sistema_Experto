/*  conocimiento.pl
    Base de conocimiento del sistema experto de diagnóstico de PC.

    Contiene SOLO conocimiento positivo y declarativo (hechos y reglas):
      area/2      area(Id, Descripcion)
      sintoma/2   sintoma(Id, PreguntaAlUsuario)
      causa/6     causa(Id, Area, Nombre, AccionRecomendada, Dificultad1a5, CostoUSD)
      regla/1     regla(Causa con Certeza si Condiciones)

    Una condición es un síntoma (cierto si el usuario respondió "sí") o
    "no Sintoma" (cierto si respondió "no"). Se unen con el operador y.
    Dos reglas distintas para la misma causa se combinan en el motor.
*/
:- module(conocimiento, [
    area/2,
    sintoma/2,
    causa/6,
    regla/1
]).
:- encoding(utf8).
:- use_module(operadores).

% Dinámicos para que el modo experto pueda agregar conocimiento (assert).
:- dynamic sintoma/2, causa/6, regla/1.

% ---------------------------------------------------------------
% Áreas de diagnóstico
% ---------------------------------------------------------------
area(encendido,   'La computadora no enciende o se apaga sola').
area(lentitud,    'La computadora va lenta').
area(red,         'No hay internet o la red falla').
area(video,       'El monitor no muestra imagen o se ve mal').
area(temperatura, 'Se calienta demasiado').
area(ruidos,      'Hace ruidos extraños').

% ---------------------------------------------------------------
% Síntomas (la pregunta que se le hace al usuario)
% ---------------------------------------------------------------
% -- encendido
sintoma(no_enciende,     '¿La computadora no enciende en absoluto al presionar el botón?').
sintoma(sin_luces,       '¿No se enciende ninguna luz ni gira ningún ventilador?').
sintoma(cable_ok,        '¿El cable de corriente está bien conectado y el enchufe tiene corriente?').
sintoma(luz_placa,       '¿Se ve encendida alguna luz pequeña (LED) en la placa base?').
sintoma(olor_quemado,    '¿Hay olor a quemado?').
sintoma(pitidos,         '¿Se escuchan pitidos al arrancar?').
sintoma(ram_reciente,    '¿Se instaló o movió la memoria RAM recientemente?').
sintoma(enciende_y_apaga,'¿Enciende unos segundos y se apaga sola?').
% -- lentitud
sintoma(lento_arranque,  '¿Tarda más de 2 minutos en arrancar el sistema?').
sintoma(lento_siempre,   '¿Va lenta incluso con pocos programas abiertos?').
sintoma(disco_100,       '¿El uso del disco está al 100% en el administrador de tareas?').
sintoma(ram_llena,       '¿La memoria RAM está casi llena (más del 90%)?').
sintoma(disco_hdd,       '¿El equipo usa un disco duro mecánico (HDD) y no un SSD?').
sintoma(muchos_inicio,   '¿Hay muchos programas que se abren solos al iniciar?').
sintoma(virus_sospecha,  '¿Aparecen ventanas emergentes, publicidad o programas desconocidos?').
sintoma(cpu_100,         '¿El procesador está al 100% sin que estés haciendo nada pesado?').
sintoma(disco_lleno,     '¿Al disco le queda menos del 10% de espacio libre?').
% -- red
sintoma(solo_esta_pc,    '¿Solo esta computadora tiene problemas (otros dispositivos sí navegan)?').
sintoma(luces_router,    '¿Las luces del router están encendidas con normalidad?').
sintoma(ping_ok,         '¿El comando ping a 8.8.8.8 responde correctamente?').
sintoma(paginas_abren,   '¿Se abren las páginas web escribiendo su nombre (por ejemplo google.com)?').
sintoma(ip_169,          '¿La dirección IP del equipo empieza por 169.254?').
sintoma(wifi_conectado,  '¿Aparece conectada a una red Wi-Fi o por cable?').
sintoma(usa_cable,       '¿Se conecta con cable de red (Ethernet)?').
sintoma(cable_danado,    '¿El cable de red está dañado, doblado o suelto?').
% -- video
sintoma(sin_imagen,      '¿El monitor no muestra ninguna imagen?').
sintoma(ventiladores_giran,'¿Los ventiladores de la computadora giran con normalidad?').
sintoma(sin_senal,       '¿El monitor muestra el mensaje de "sin señal"?').
sintoma(cable_video_ok,  '¿El cable de video está bien conectado en ambos extremos?').
sintoma(otro_monitor_ok, '¿Con otro monitor o TV sí aparece imagen? (si no lo has probado, responde "no sé")').
sintoma(artefactos,      '¿Se ven líneas, colores raros o parpadeos en la pantalla?').
sintoma(driver_reciente, '¿Se instaló o actualizó un controlador (driver) de video recientemente?').
% -- temperatura
sintoma(temp_alta,       '¿El equipo está muy caliente al tacto o marca más de 85 °C?').
sintoma(ventilador_ruidoso,'¿El ventilador gira muy rápido y hace mucho ruido?').
sintoma(polvo,           '¿Hace más de un año que no se limpia el interior o se ve mucho polvo?').
sintoma(pasta_vieja,     '¿Hace más de 3 años que no se cambia la pasta térmica del procesador?').
sintoma(apaga_carga,     '¿Se apaga o se congela al usar programas pesados o juegos?').
sintoma(ventilador_parado,'¿Algún ventilador está parado o gira muy lento?').
sintoma(superficie_blanda,'¿Se usa sobre una cama, sofá u otra superficie blanda que tape las rejillas?').
sintoma(entorno_caluroso,'¿El equipo está en un lugar cerrado o con mucho calor ambiental?').
% -- ruidos
sintoma(ruido_clic,      '¿Se oyen clics repetitivos o golpeteos desde el interior?').
sintoma(ruido_zumbido,   '¿Se oye un zumbido o una vibración constante?').
sintoma(ruido_chillido,  '¿Se oye un chirrido agudo que parece de algo que gira?').
sintoma(ruido_aumenta_carga,'¿El ruido aumenta cuando el equipo trabaja más?').
sintoma(lectora,         '¿El ruido sale de la lectora de CD/DVD?').

% ---------------------------------------------------------------
% Causas y su plan de reparación
% causa(Id, Area, Nombre, Accion, Dificultad(1-5), CostoUSD)
% ---------------------------------------------------------------
% -- encendido
causa(cable_o_toma, encendido, 'Cable o toma de corriente defectuosos',
      'Revisar el cable, probar otro enchufe o regleta y cambiar el cable si hace falta.', 1, 5).
causa(fuente_poder, encendido, 'Fuente de poder averiada',
      'Probar con otra fuente compatible y reemplazar la dañada.', 3, 45).
causa(boton_encendido, encendido, 'Botón de encendido o conector del panel frontal',
      'Revisar el conector del botón en la placa base y reemplazar el botón si es necesario.', 3, 10).
causa(ram_mal_puesta, encendido, 'Memoria RAM mal colocada o defectuosa',
      'Retirar y volver a colocar los módulos de RAM, probándolos de uno en uno.', 2, 15).
causa(cortocircuito_placa, encendido, 'Cortocircuito o daño en la placa base',
      'Desconectar el equipo, revisar componentes quemados y llevarlo a servicio técnico.', 5, 120).
causa(fuente_inestable, encendido, 'Fuente de poder inestable o insuficiente',
      'Medir voltajes o probar con una fuente de mayor capacidad.', 3, 45).
% -- lentitud
causa(disco_hdd_lento, lentitud, 'Disco duro mecánico lento o con fallos',
      'Cambiar el HDD por un SSD y clonar el sistema.', 3, 40).
causa(ram_insuficiente, lentitud, 'Memoria RAM insuficiente',
      'Ampliar la RAM o cerrar los programas que más memoria consumen.', 2, 30).
causa(malware, lentitud, 'Malware o programas no deseados',
      'Ejecutar un antivirus completo y desinstalar los programas sospechosos.', 2, 0).
causa(programas_inicio, lentitud, 'Demasiados programas al inicio',
      'Desactivar programas de inicio desde el administrador de tareas.', 1, 0).
causa(disco_casi_lleno, lentitud, 'Disco casi lleno',
      'Liberar espacio (temporales, descargas, programas que no uses) o ampliar el almacenamiento.', 1, 0).
% -- red
causa(router_falla, red, 'Router o módem apagado o averiado',
      'Reiniciar el router (desenchufar 30 segundos), revisar cables y luces.', 1, 0).
causa(isp_caido, red, 'Falla del proveedor de internet',
      'Consultar con el proveedor si hay una avería en la zona y reportarla.', 1, 0).
causa(problema_dns, red, 'Problema de DNS',
      'Cambiar los servidores DNS (por ejemplo 8.8.8.8 y 1.1.1.1) y vaciar la caché DNS.', 2, 0).
causa(driver_adaptador, red, 'Adaptador de red o su controlador con fallo',
      'Reinstalar o actualizar el controlador; probar con un adaptador USB.', 2, 10).
causa(dhcp_falla, red, 'El router no asigna dirección IP (DHCP)',
      'Reiniciar el router, activar el DHCP o configurar una IP manual.', 2, 0).
causa(cable_red_danado, red, 'Cable de red dañado',
      'Probar con otro cable Ethernet y con otro puerto del router.', 1, 5).
% -- video
causa(monitor_defectuoso, video, 'Monitor defectuoso',
      'Probar el monitor con otro equipo; repararlo o reemplazarlo.', 2, 80).
causa(cable_video_suelto, video, 'Cable de video suelto o dañado',
      'Reconectar o reemplazar el cable HDMI, DisplayPort o VGA.', 1, 8).
causa(tarjeta_video, video, 'Tarjeta de video averiada',
      'Reasentar la tarjeta, limpiar los contactos y probar otra; reemplazarla si persiste.', 4, 120).
causa(driver_video, video, 'Controlador de video con problemas',
      'Entrar en modo seguro y reinstalar o revertir el controlador de video.', 2, 0).
% -- temperatura
causa(polvo_acumulado, temperatura, 'Polvo acumulado en disipadores y ventiladores',
      'Limpiar el interior con aire comprimido y una brocha.', 2, 5).
causa(pasta_termica_seca, temperatura, 'Pasta térmica seca',
      'Limpiar el procesador y aplicar pasta térmica nueva.', 3, 8).
causa(ventilador_danado, temperatura, 'Ventilador dañado o detenido',
      'Reemplazar el ventilador averiado.', 2, 15).
causa(ventilacion_deficiente, temperatura, 'Ventilación deficiente del entorno',
      'Usar una superficie rígida o base refrigerante y mejorar la ventilación del lugar.', 1, 15).
% -- ruidos
causa(disco_danado, ruidos, 'Disco duro con fallo mecánico',
      'Hacer una copia de seguridad de inmediato y reemplazar el disco.', 3, 40).
causa(ventilador_desgastado, ruidos, 'Ventilador desgastado',
      'Lubricar o reemplazar el ventilador.', 2, 15).
causa(fuente_zumbido, ruidos, 'Fuente de poder con zumbido',
      'Revisar o reemplazar la fuente de poder.', 3, 45).
causa(lectora_danada, ruidos, 'Lectora de CD/DVD dañada',
      'Desconectar o reemplazar la lectora.', 1, 20).
causa(vibracion_carcasa, ruidos, 'Vibración de la carcasa o tornillos flojos',
      'Apretar los tornillos y acomodar paneles o cables que vibren.', 1, 0).

% ---------------------------------------------------------------
% Reglas de diagnóstico:  regla(Causa con Certeza si Condiciones)
% ---------------------------------------------------------------
% -- encendido
regla(cable_o_toma      con 0.90 si no_enciende y no cable_ok).
regla(fuente_poder      con 0.85 si no_enciende y sin_luces y cable_ok y no luz_placa).
regla(fuente_poder      con 0.60 si no_enciende y olor_quemado).
regla(boton_encendido   con 0.55 si no_enciende y sin_luces y cable_ok y luz_placa).
regla(ram_mal_puesta    con 0.80 si pitidos y ram_reciente).
regla(ram_mal_puesta    con 0.50 si pitidos y no ram_reciente).
regla(cortocircuito_placa con 0.70 si enciende_y_apaga y olor_quemado).
regla(fuente_inestable  con 0.50 si enciende_y_apaga y no olor_quemado).
% -- lentitud
regla(disco_hdd_lento   con 0.80 si lento_arranque y disco_hdd y disco_100).
regla(disco_hdd_lento   con 0.50 si disco_hdd y lento_siempre).
regla(ram_insuficiente  con 0.75 si ram_llena y lento_siempre).
regla(malware           con 0.85 si virus_sospecha y cpu_100).
regla(malware           con 0.50 si virus_sospecha).
regla(programas_inicio  con 0.70 si muchos_inicio y lento_arranque).
regla(disco_casi_lleno  con 0.60 si disco_lleno y lento_siempre).
regla(disco_casi_lleno  con 0.50 si disco_lleno y disco_100).
% -- red
regla(router_falla      con 0.85 si no solo_esta_pc y no luces_router).
regla(isp_caido         con 0.65 si no solo_esta_pc y luces_router).
regla(problema_dns      con 0.85 si ping_ok y no paginas_abren).
regla(dhcp_falla        con 0.80 si ip_169).
regla(driver_adaptador  con 0.65 si solo_esta_pc y no wifi_conectado y no usa_cable).
regla(cable_red_danado  con 0.80 si usa_cable y cable_danado).
% -- video
regla(monitor_defectuoso con 0.90 si sin_imagen y otro_monitor_ok).
regla(cable_video_suelto con 0.85 si sin_imagen y sin_senal y no cable_video_ok).
regla(tarjeta_video     con 0.60 si sin_imagen y ventiladores_giran y no otro_monitor_ok y cable_video_ok).
regla(tarjeta_video     con 0.60 si artefactos y no driver_reciente).
regla(driver_video      con 0.70 si artefactos y driver_reciente).
% -- temperatura
regla(polvo_acumulado   con 0.80 si temp_alta y polvo).
regla(polvo_acumulado   con 0.60 si ventilador_ruidoso y polvo).
regla(pasta_termica_seca con 0.75 si temp_alta y pasta_vieja y apaga_carga).
regla(pasta_termica_seca con 0.50 si temp_alta y pasta_vieja).
regla(ventilador_danado con 0.85 si temp_alta y ventilador_parado).
regla(ventilacion_deficiente con 0.70 si temp_alta y superficie_blanda).
regla(ventilacion_deficiente con 0.50 si temp_alta y entorno_caluroso).
% -- ruidos
regla(disco_danado      con 0.85 si ruido_clic y disco_hdd).
regla(ventilador_desgastado con 0.70 si ruido_chillido).
regla(ventilador_desgastado con 0.60 si ruido_aumenta_carga y ruido_zumbido).
regla(fuente_zumbido    con 0.50 si ruido_zumbido y no ruido_aumenta_carga).
regla(lectora_danada    con 0.70 si lectora y ruido_clic).
regla(vibracion_carcasa con 0.40 si ruido_zumbido y no ruido_clic y no ruido_chillido).
