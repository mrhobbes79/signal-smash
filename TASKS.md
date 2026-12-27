# TASKS: SIGNAL SMASH

Única lista de estado del repo. Solo `organizer` la escribe.
Base: `main` en `fdeb222`. Los números de línea son de ese commit y se mueven conforme avanza la cadena de `fight_test.gd`: ubicarse por nombre de función.

**Objetivo (default del orquestador, el dueño puede cambiarlo):** que el juego de 2 jugadores quede sólido. Pelea real de 4 y torneo jugado no entran aquí; ver "Necesita al dueño".

## Reglas para todas las tareas

- El dueño autorizó arreglar el juego el 2026-12-26: commits locales sí, push no. Un commit por tarea, con rutas explícitas, sobre `main`.
- Escribir solo los archivos listados en la tarea. Si hace falta otro, parar y reportarlo.
- Reproducir antes de arreglar y repetir la misma reproducción después. Si algo no se reproduce, no se cambia y se dice.
- Puerta mínima de cada tarea: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/jmedina/developer/signal-smash --import` sin `Parse Error` ni `SCRIPT ERROR`.
- Correr el juego escribe la partida real del dueño. Antes de probar, copiar `signal_smash_save.json` y `signal_smash_unlockables.json` de `~/Library/Application Support/Godot/app_userdata/SIGNAL SMASH/`, y restaurarlos al terminar.
- Lo visual se comprueba con captura a 1920x1080, no leyendo código.
- Los pads sin hardware se simulan con eventos; el reporte dice qué no se probó con un pad físico.
- Una prueba que existe pero se salta cuenta como no corrida.

## Orden

1. `SS-01` primero: sin ella la puerta de importación sale sucia para todas las demás.
2. Cadena de `fight_test.gd`, estrictamente en serie:
   `SS-07 > SS-08 > SS-09 > SS-10 > SS-11 > SS-12 > SS-13 > SS-23 > SS-24 > SS-25 > SS-26 > SS-27 > SS-30`
3. Después de `SS-01`, sin archivos en común entre sí: `SS-02 SS-03 SS-04 SS-05 SS-06 SS-14 SS-17 SS-18 SS-19 SS-20 SS-21`.
4. Fuera de la cadena pero con dependencias: `SS-15 SS-16 SS-22 SS-28 SS-29`.
5. Cierre en serie: `SS-31 > SS-32 > SS-33`.

En paralelo solo con worktrees separados: `.godot/` y la carpeta de partidas son compartidas. Con un solo ejecutor, seguir el orden numérico; respeta todas las dependencias.

| Archivo compartido | Orden de escritura |
|---|---|
| `scenes/fighters/fight_test.gd` | la cadena del punto 2 |
| `scripts/fighters/fighter_base.gd` | SS-07, SS-08, SS-11, SS-12, SS-13, SS-26 |
| `scenes/minigames/minigame_test.gd` | SS-02, SS-15 |
| `scenes/main/training_academy.gd` | SS-02, SS-13 |
| `scripts/core/progression_manager.gd` | SS-14, SS-15 |
| `scripts/core/game_manager.gd` | SS-13, SS-16 |
| `scenes/main/arena_select.gd` | SS-15, SS-28, SS-29 |
| `scenes/main/victory_screen.gd` | SS-15, SS-29 |
| `scenes/main/character_select.gd` | SS-13, SS-29 |
| `scenes/ui/spectator_hud.gd` | SS-23, SS-30 |
| `data/localization/messages.csv` y `.translation` | SS-22, SS-29, SS-30 |

---

## Fase 1: bloquea el juego

### SS-01 Error de tipeo que rompe la importación
For: debugger
Status: Pending
Depends on: nada
Files: `scenes/art_test/character_blockout.gd`

Línea 1 dice `qclass_name`. `art_style_test.gd` usa esa clase, así que también falla.

Acceptance:
- La importación headless termina con cero `Parse Error` y cero `SCRIPT ERROR`.
- `art_style_test.tscn` abre sin errores.

### SS-02 Minijuegos: que se vean, que arranquen desde la academia y que ESC salga
For: debugger
Status: Pending
Depends on: SS-01
Files: `scenes/minigames/minigame_test.gd`, `scenes/main/training_academy.gd`

Junta tres puntos que tocan las mismas líneas:
- `training_academy.gd:145` abre el minijuego sin llamar `start()` y ahí ESC no hace nada. Pasar por la rejilla con el minijuego ya elegido (basta una `static var` en `minigame_test.gd`).
- `minigame_test.gd:95-98,113`: el fondo opaco (capa 10) no se oculta al jugar. Tapa Antenna Align (3D), WiFi 7 y CBRS (capa 5).
- La música sigue después de salir con ESC o R (184-199). Viene de la fase 3.

La academia lista 10 de 12 minijuegos: agregar WiFi 7 y CBRS.

Acceptance:
- Los 12 minijuegos se ven y corren desde la rejilla y desde la academia (captura de Antenna Align, WiFi 7 y CBRS).
- ESC y R durante un minijuego regresan a la rejilla, con el fondo visible y sin música del minijuego.
- Al terminar un minijuego por tiempo se regresa a la rejilla.

### SS-03 Tower Climb se puede ganar
For: debugger
Status: Pending
Depends on: SS-01
Files: `scenes/minigames/tower_climb.gd`

En 20 el siguiente paso llega a 25 y castiga por checkpoint sin asegurar (línea 97), pero solo se puede asegurar a 3 de distancia (línea 126). Nunca se pasa de 20.

Acceptance:
- Subiendo con ritmo y asegurando en cada checkpoint, P1 y P2 llegan a 100 dentro de los 45 s.
- Saltarse un checkpoint sin asegurar sigue castigando.
- Golpear demasiado rápido sigue haciendo resbalar.

### SS-04 IP Puzzle alcanza en el tiempo
For: debugger
Status: Pending
Depends on: SS-01
Files: `scenes/minigames/ip_puzzle.gd`

El primer puzzle pide 361 pasos a 0.08 s: unos 30.1 s de un juego de 30 (líneas 15 y 45).

Acceptance:
- El primer puzzle se resuelve en 10 s o menos manteniendo la tecla.
- Un toque corto sigue moviendo exactamente 1.
- Los 5 puzzles caben en la duración con entradas simuladas sin error; el reporte da el tiempo medido.

### SS-05 Los textos cargan en el juego exportado y el idioma se guarda
For: debugger
Status: Pending
Depends on: SS-01
Files: `scripts/core/locale_manager.gd`

`locale_manager.gd:13` lee el CSV crudo, que no va en el exportado: carga 0 llaves. Incluye "guardar el idioma" de la fase 4, por ser el mismo archivo.

Ojo: `export_presets.cfg` y `*.import` están en `.gitignore`, así que un `include_filter` no quedaría versionado. Los `messages.*.translation` sí están en git y son la vía sugerida.

Acceptance:
- Desde un `.pck` exportado a una carpeta temporal, el log `[LOCALE] Loaded N keys` da el mismo N que en el editor.
- Cambiar a PT, cerrar y abrir: arranca en PT. Un valor guardado inválido cae en ES sin error.
- El idioma se guarda en un archivo propio, no en la partida (`LocaleManager` carga antes que `Progression`).

### SS-06 Pads: asignación y menús
For: debugger
Status: Pending
Depends on: SS-01
Files: `project.godot`, `scripts/core/input_manager.gd`

Las acciones aceptan cualquier pad (device -1) y además `InputManager` asigna ese pad a P2, así que uno mueve a los dos. El segundo pad cae en P3, que no existe (`input_manager.gd:51,57-60`). Los menús solo leen teclado.

Regla: [default: primer pad = P2, segundo = P1, los demás se ignoran].

Menús: resolver en `InputManager` traduciendo cruceta/stick, A, B y Start a las teclas que los menús ya leen. No editar las 13 pantallas.
Interfaz con la pelea: esta tarea define cómo se apaga esa traducción durante el combate; SS-07 solo la usa.

Acceptance:
- Un pad mueve solo a P2; P1 responde solo al teclado.
- Con dos pads, cada uno mueve a su jugador. Un tercero no causa error.
- Solo con pad se llega de menú principal a selección, equipo, arena y pelea, y se regresa.
- Al desconectar, la asignación se libera y se emite `controller_disconnected`.
- Reportar si los minijuegos responden al pad con esta traducción. Si no, no ampliar: se abre tarea aparte.

### SS-07 Pads dentro de la pelea
For: debugger
Status: Pending
Depends on: SS-06
Files: `scenes/fighters/fight_test.gd`, `scripts/fighters/fighter_base.gd`, `scripts/fighters/states/idle_state.gd`, `run_state.gd`, `jump_state.gd`, `fall_state.gd`

- Al desconectar el pad, P2 queda muerto: `_assign_controllers()` solo corre al inicio.
- No hay botón de combo. [default: B; A salta, X ataca, Y especial]
- `jump_state.gd:32` (de la fase 2): los botones se leen como "sostenido", así que un salto gasta también el doble salto. Arreglar la lectura en un solo lugar (`is_device_button_pressed`), no estado por estado.

Acceptance:
- A una vez: un salto y el doble salto sigue disponible. A de nuevo en el aire: doble salto.
- B con el medidor lleno activa el combo; sin llenar, nada.
- Desconectar el pad de P2 a media pelea: P2 responde a flechas sin reiniciar. Reconectar: vuelve al pad.
- Lo mismo para P1 cuando tiene pad.

---

## Fase 2: combate

### SS-08 Conteo inicial y control de P2
For: debugger
Status: Pending
Depends on: SS-07
Files: `scenes/fighters/fight_test.gd`, `scripts/fighters/fighter_base.gd`, `scripts/fighters/state_machine.gd`

- 1666-1674: el conteo corta `_process` antes de leer a P2, que se queda caminando con la última dirección y puede caer y perder la ronda. El mismo corte existe en la cinemática del combo (1677-1679).
- 1665: los peleadores se pueden mover durante el conteo.
- 2145-2155: P2 en teclado salta y ataca aunque esté aturdido o en KO.

Acceptance:
- Durante 3-2-1 nadie se mueve, salta ni ataca, con teclas sostenidas por ambos.
- Sostener una flecha en el conteo y soltarla: P2 no se mueve al empezar. Igual en el combo.
- P2 con `hitstun_timer > 0` o en KO no cambia de estado al presionar salto, ataque, especial o combo.
- P1 y P2 siguen las mismas reglas.

### SS-09 Pausa de impacto y velocidad del juego
For: debugger
Status: Pending
Depends on: SS-08
Files: `scenes/fighters/fight_test.gd`

Van juntas: si la pausa empieza a funcionar sin restaurar `time_scale` al salir, el menú queda en cámara lenta (1650-1663, 1651, 2123).

Acceptance:
- La pausa dura 50 ms reales, con tolerancia de un cuadro, a 60 fps y a 30 fps (medida con `Time.get_ticks_msec()`).
- Dos golpes seguidos no dejan el juego lento.
- Al salir de la escena por cualquier vía, incluso a media pausa, `Engine.time_scale` es 1.0.

### SS-10 Daño del combo y victoria perfecta
For: debugger
Status: Pending
Depends on: SS-09
Files: `scenes/fighters/fight_test.gd`

- 1866: el daño depende de `delta * 2` y puede aplicarse dos veces.
- 2060: "perfecta" solo mira el daño de la última ronda.

Acceptance:
- El combo pega exactamente una vez con cuadros irregulares (probar deltas de 8, 16 y 50 ms).
- Recibir daño en la ronda 1 y ganar 2-1 o 2-0 no da perfecta. Ganar sin daño en todas las rondas sí.

### SS-11 Plataformas que se atraviesan desde abajo
For: debugger
Status: Pending
Depends on: SS-10
Files: `scripts/fighters/fighter_base.gd`, `scenes/fighters/fight_test.gd`

`_add_one_way_platform` (1225-1246) usa una caja sólida: bloquea desde abajo. La máscara de capa 9 ya se maneja en `fighter_base.gd:94-99`; ese es el lugar.

Acceptance:
- En Monterrey, saltar debajo de la plataforma de x=5 la atraviesa y se aterriza encima.
- Parado encima no se cae ni vibra. S (P1) y flecha abajo (P2) siguen bajando.
- Ser lanzado hacia arriba por un golpe también la atraviesa.

### SS-12 Especiales: sin acumularse y con alcance real
For: debugger
Status: Pending
Depends on: SS-11
Files: `scripts/fighters/fighter_base.gd`, `scenes/fighters/fight_test.gd`

- `fighter_base.gd:228`: `reset_fighter()` pone el temporizador en 0 sin quitar el bono, que se queda para las rondas siguientes.
- `fighter_base.gd:272`: el especial de Rico sube `equip_range_mod`, pero la caja solo se escala en `_apply_equipment`.
- `_deactivate_special()` apaga `is_invincible` sin ver si lo puso el conteo o el combo (343).

Acceptance:
- Especial activo al terminar la ronda: en la siguiente los modificadores son los de base, con y sin equipo, para P1 y P2.
- El especial de Rico agranda la caja 3 s, golpea a un rival fuera del alcance normal y luego regresa.
- Que venza un especial no quita la invencibilidad del conteo ni del combo.

---

## Fase 3: contenido

### SS-13 Las estadísticas de personaje cuentan
For: programmer
Status: Pending
Depends on: SS-12, SS-02
Files: `scripts/core/game_manager.gd`, `scenes/main/character_select.gd`, `scenes/main/training_academy.gd`, `scenes/fighters/fight_test.gd`, `scripts/fighters/fighter_base.gd`, `scripts/fighters/states/jump_state.gd`, `fall_state.gd`

SPD/PWR/RNG/DEF solo se dibujan, y están duplicadas en dos pantallas. Dejarlas una vez en `GameMgr.CHARACTER_DATA`.
[default: 5 = valor actual, cada punto suma o resta 4 %; constante única para que el dueño ajuste]

`_deactivate_special()` recalcula solo desde el equipo: debe conservar la estadística. En el aire se usa `MOVE_SPEED` fijo, que ignora velocidad.

Acceptance:
- MORXEL recorre más distancia que Don Aurelio en el mismo tiempo, en piso y en aire.
- Don Aurelio pega más y recibe menos que MORXEL; Vero alcanza más lejos que Don Aurelio.
- Tras usar y vencer un especial, los valores vuelven a estadística más equipo.
- Selección y academia muestran los mismos números, leídos de un solo lugar.

### SS-14 Partida guardada robusta
For: programmer
Status: Pending
Depends on: SS-01
Files: `scripts/core/progression_manager.gd`, `scripts/systems/unlockables.gd`

`load_game()` (276-291) acepta cualquier valor y `save_game()` escribe encima del archivo. `unlockables.gd` tiene el mismo patrón. Ahí mismo: se guarda `rio_de_janeiro` pero la condición busca `rio`.

Acceptance:
- La partida actual del dueño carga con los mismos valores.
- Fase 99, SP negativo, texto donde va número o arreglo donde va diccionario: carga valores válidos sin error.
- Archivo truncado o vacío: recupera del respaldo. Sin respaldo, arranca de cero y conserva el dañado.
- Se escribe a un temporal y luego se renombra; el anterior queda como respaldo.
- Visitar Rio desbloquea `uniform_rio`, también con una partida que ya tenga `rio_de_janeiro`.

### SS-15 Rangos y desbloqueos alcanzables
For: programmer
Status: Pending
Depends on: SS-02, SS-14
Files: `scenes/minigames/minigame_test.gd`, `scenes/main/arena_select.gd`, `scenes/main/victory_screen.gd`, `scripts/core/progression_manager.gd`

`record_minigame_result` y `record_arena_visit` no tienen llamadas, y `check_unlocks()` solo corre al abrir el juego. Sin KT no se pasa de Técnico.

- El perfil es el de P1, igual que en las peleas. Usar las llaves de la academia (`antenna_align`, etc.).
- "Perfecto" se da con 95 puntos, pero los minijuegos dan cientos. [default: no dar "perfecto" en minijuegos hasta fijar un umbral por juego]

Acceptance:
- Terminar un minijuego sube el contador, los KT y el mejor puntaje que muestra la academia. Salir con ESC no registra nada.
- Confirmar una arena registra la visita.
- Un desbloqueo nuevo aparece con su nombre en resultados o al volver a la rejilla, sin reiniciar.
- Una simulación con victorias y minijuegos llega a Leyenda.

### SS-16 El peligro anunciado es el que hay
For: programmer
Status: Pending
Depends on: SS-13
Files: `scripts/core/game_manager.gd`

Las 10 arenas usan la antena giratoria, pero `ARENA_DATA` anuncia 8 peligros distintos. [default: corregir el dato; hacer peligros distintos es decisión D-3]

Acceptance:
- La selección muestra en las 10 arenas el peligro que realmente aparece en la pelea.

### SS-17 Escribir W y S en el nombre de la crew
For: debugger
Status: Pending
Depends on: SS-01
Files: `scenes/main/crew_creator.gd`

Líneas 69 y 74: W y S cambian de campo en lugar de escribirse.

Acceptance:
- Se puede escribir "WISP SWAT". Las flechas siguen cambiando de campo.
- En color y emblema, WASD sigue navegando.

### SS-18 Jefe de campaña con reto
For: programmer
Status: Pending
Depends on: SS-01
Files: `scenes/campaign/campaign_chapter.gd`

Un toque de SPACE deja la instalación encendida y gana en 2 s (359, 583); el comentario dice "mantener SPACE". Además, perder también marca el capítulo como completo (235-243).
[default: hay que mantener SPACE, no se puede mover mientras se instala, cada golpe quita avance; el cambio de "perder no completa" aplica solo al capítulo 7]

Acceptance:
- Presionar SPACE una vez y soltar no gana. Mantener SPACE sin esquivar durante los 60 s tampoco.
- Alternando esquivar e instalar se gana dentro de los 60 s (demostrado con entradas simuladas).
- Perder no completa el capítulo ni da premio; se puede reintentar.

### SS-19 Tres fallas de minijuegos
For: debugger
Status: Pending
Depends on: SS-01
Files: `scenes/minigames/weather_dodge.gd`, `scenes/minigames/spectrum_sniper.gd`, `scripts/minigames/minigame_base.gd`

Acceptance:
- Weather Dodge (97, 135, 273): el clima entra por el borde derecho y afecta al enlace cuando la banda dibujada toca su línea, para P1 y P2.
- Spectrum Sniper (110): 10 toques cortos de P2 mueven 10 canales, igual que P1.
- `minigame_base.gd:128`: con -20 y -40 gana el de -20; con -20 y -20 es empate.

### SS-20 Música sin trabar el juego
For: programmer
Status: Pending
Depends on: SS-01
Files: `scripts/core/audio_manager.gd`

Cada `play_music_*` genera la pista completa en el hilo principal y sin caché. No cambiar las firmas públicas.

Acceptance:
- Medir antes y después: ninguna llamada a `play_music_*` detiene el hilo principal más de 20 ms.
- La segunda vez que se pide una pista no se vuelve a generar.
- `stop_music()` antes de que termine la generación: no suena nada después.
- Pedir dos pistas seguidas: suena solo la última.

### SS-21 Probar un minijuego en el editor
For: programmer
Status: Pending
Depends on: SS-01
Files: `scenes/community/minigame_editor.gd`

F7 solo muestra un mensaje (266-268). `_mode = 3` ya está reservado para esto.
[default: probar "race" y "collect" con un jugador sobre la rejilla; quitar "survive", porque el editor no tiene peligros que colocar]

Acceptance:
- F7 en "race": moverse, chocar con obstáculos y ganar al llegar a la meta.
- F7 en "collect": ganar al juntar todos los objetos. Sin objetos, avisa y no inicia.
- ESC regresa a editar con la rejilla intacta. Un archivo guardado como "survive" abre sin error.

---

## Fase 4: interfaz

### SS-22 Menú principal y textos que no prometen de más
For: frontend-developer
Status: Pending
Depends on: SS-05
Files: `scenes/main/main_menu.gd`, `scenes/main/conference_mode.gd`, `data/localization/messages.csv`, `data/localization/messages.{en,es,pt}.translation`

- Logo encimado (106-107): medir el texto en lugar de usar posiciones fijas.
- Quitar la prueba de arte del menú. La escena se queda.
- Agregar `MENU_ACADEMY`, `MENU_CAMPAIGN`, `MENU_CREW`.
- El "torneo" es un versus de 2 y el modo conferencia simula peleas al azar. [default: "VERSUS (2 JUGADORES)" y "DEMO DE CONFERENCIA", con aviso de que las peleas son simuladas]

Acceptance:
- "SIGNAL SMASH" se lee completo y centrado; captura en EN, ES y PT.
- El menú tiene 7 opciones, ninguna muestra una llave cruda y cada una abre su pantalla.
- En menú, subtítulo y conferencia no queda texto que prometa 4 jugadores ni torneo jugado.
- Los `.translation` regenerados van en el mismo commit que el CSV.

### SS-23 Barras siempre visibles
For: frontend-developer
Status: Pending
Depends on: SS-13
Files: `scenes/fighters/fight_test.gd`, `scenes/ui/spectator_hud.gd`

Mostrar siempre las barras de `spectator_hud.gd:258-259` y quitar el texto de depuración (`fight_test.gd:1626-1633,1962-1968`). El HUD tiene "ROUND 1" fijo en la 287.

Acceptance:
- Desde el primer cuadro se ven nombre, señal, daño, medidor de combo, rondas ganadas y número de ronda correcto.
- No aparece texto de depuración ni el estado interno.
- TAB muestra y oculta solo el panel NOC extra.
- Las barras no tapan a los peleadores en ninguna de las 10 arenas.

### SS-24 Menú de pausa
For: frontend-developer
Status: Pending
Depends on: SS-23, SS-09
Files: `scenes/fighters/fight_test.gd`, `scenes/ui/pause_menu.gd` (nuevo, con su `.uid`)

ESC hoy abandona la pelea (2123-2126) y R la reinicia (2097).

Acceptance:
- ESC o Start pausa: se detienen peleadores, conteo, peligro y temporizadores.
- Opciones: continuar, controles y salir al menú; se usa con teclado y con pad.
- R no hace nada durante la pelea.
- Al salir desde pausa, el menú corre a velocidad normal, sin pausa y sin música de pelea.
- Pausar durante el conteo, la pausa de impacto, el combo y el KO no rompe la ronda.

### SS-25 KO anunciado y "FIGHT!" centrado
For: frontend-developer
Status: Pending
Depends on: SS-24
Files: `scenes/fighters/fight_test.gd`

Hoy el KO solo se imprime en consola (2015-2021). "FIGHT!" sale descentrado (94).
Límite: `KOState` revive al peleador a los 3 s; el anuncio debe durar menos.

Acceptance:
- Al KO se ve quién ganó la ronda y la cámara se acerca al ganador; luego vuelve a la normal.
- Doble KO: lo dice y la cámara no elige a nadie.
- Fin de partida: anuncia al ganador antes de ir a resultados.
- 3, 2, 1 y "FIGHT!" quedan centrados, con tolerancia de 10 px.

### SS-26 Rico con casco naranja y peleadores viendo al rival
For: frontend-developer
Status: Pending
Depends on: SS-25
Files: `scenes/fighters/fight_test.gd`, `scripts/fighters/fighter_base.gd`

`7a62152` cambió a Rico por un `.glb` (2168-2206). Regresar al modelo procedural; el casco hoy es amarillo (2303-2308).
Los modelos miran a la cámara (+Z) y se giran 0 o 180, así que nunca ven al rival. En la ronda 1, P2 ni siquiera se gira (1257). No borrar el `.glb`: ver D-5.

Acceptance:
- Rico aparece con el modelo procedural y casco naranja.
- Los 4 personajes, como P1 y como P2, ven al rival al iniciar cada ronda y al cambiar de lado (capturas).
- La caja de golpe sigue pegando igual hacia ambos lados.

### SS-27 Cielo propio de cada arena
For: frontend-developer
Status: Pending
Depends on: SS-26
Files: `scenes/fighters/fight_test.gd`

`_build_lighting` usa el mismo color para todas (1498). `ARENA_DATA` ya trae `sky_top` y `sky_bot`.

Acceptance:
- Con clima normal, las 10 arenas muestran sus colores (10 capturas).
- Noche y tormenta se ven como hoy, incluido el relámpago.
- Los peleadores se distinguen del fondo en todas.

### SS-28 Las 10 arenas en pantalla
For: frontend-developer
Status: Pending
Depends on: SS-15
Files: `scenes/main/arena_select.gd`

`rows` está fijo en 2 (101): las arenas 9 y 10 quedan fuera.

Acceptance:
- Las 10 tarjetas se ven completas, sin encimarse con la barra inferior.
- Las flechas llegan a las 10; la seleccionada siempre es visible y es la que se juega.

### SS-29 Traducir tutorial, selección y resultados
For: frontend-developer
Status: Pending
Depends on: SS-13, SS-15, SS-22, SS-28
Files: `scenes/main/tutorial.gd`, `scenes/main/character_select.gd`, `scenes/main/loadout_screen.gd`, `scenes/main/arena_select.gd`, `scenes/main/victory_screen.gd`, `data/localization/messages.csv`, `data/localization/messages.{en,es,pt}.translation`

Solo el menú usa `LocaleManager`. Incluye el aviso "P2: presiona SHIFT para unirte" en selección de personaje. [default: es solo el aviso; P2 sigue siendo obligatorio porque no hay rival de CPU]
El tutorial manda al "Tournament mode" (58): usar el nombre nuevo de SS-22.

Acceptance:
- En EN, ES y PT no queda texto fijo en otro idioma en esas 5 pantallas, salvo nombres propios, ni llaves crudas (15 capturas).
- Nada se corta ni se encima en el idioma más largo.
- El aviso de P2 se ve mientras P2 no está listo y desaparece al estarlo.

### SS-30 Traducir el combate
For: frontend-developer
Status: Pending
Depends on: SS-27, SS-29
Files: `scenes/fighters/fight_test.gd`, `scenes/ui/spectator_hud.gd`, `scenes/ui/pause_menu.gd`, `data/localization/messages.csv`, `data/localization/messages.{en,es,pt}.translation`

Acceptance:
- Conteo, barras, KO, combo, comentarios, panel NOC y pausa salen en el idioma elegido, en los tres.
- Sin llaves crudas ni texto cortado.

---

## Fase 5: verificación

### SS-31 Autoprueba del juego
For: tester
Status: Pending
Depends on: SS-01 a SS-30
Files: `tests/self_check.gd`, `tests/self_check.tscn` (nuevos, con sus `.uid`)

Una escena que corre en headless y termina con código distinto de 0 si algo falla. Sin dependencias nuevas. No escribe la partida real.

Acceptance:
- Cubre: carga de todas las escenas, llaves completas en EN/ES/PT, ganador con puntajes negativos, combo con un solo golpe, especiales sin acumularse, `time_scale` al salir, recuperación de partida dañada y Tower Climb ganable.
- Se corrió completa y sin saltos; el reporte pega la salida.
- Al romper a propósito una de esas reglas, la prueba falla.

### SS-32 El exportado carga sus textos
For: tester
Status: Pending
Depends on: SS-31
Files: ninguno del repo; exportar a una carpeta temporal, no a `build/`

Plantillas 4.6.1 ya instaladas, misma versión que Godot.

Acceptance:
- `--export-pack "macOS"` termina sin errores.
- Al correr ese `.pck` fuera del repo, `[LOCALE] Loaded N keys` tiene N igual al número de llaves del CSV.
- El menú abre en ES, EN y PT desde el `.pck`.

### SS-33 Revisión final
For: enforcer
Status: Pending
Depends on: SS-32
Files: ninguno, solo lectura

Acceptance:
- Cada criterio de SS-01 a SS-32 contrastado con evidencia; lo que falte se nombra y regresa a su dueño.
- Importación limpia, árbol limpio, commits solo locales y partida del dueño restaurada.

---

## Necesita al dueño

Nada de esto se empieza sin su respuesta.

- **D-1 Pelea real de 4 jugadores.** Función nueva y grande: cámara, HUD, controles, equipo y reglas asumen 2. Recomendación: después de cerrar esta lista.
- **D-2 Torneo jugado.** Hoy el modo conferencia decide al azar. Opción menor: llaves de 4 con peleas reales de 2 en 2, sin depender de D-1. Recomendación: empezar por esa.
- **D-3 Peligros distintos por arena.** (a) dejar la antena en todas y decirlo, que es SS-16; (b) variar velocidad, altura y daño de la antena; (c) crear los 7 que faltan. Recomendación: (a) ahora y (b) después.
- **D-4 Publicar.** Push, builds nuevos y subirlos al sitio. Los de `build/` son anteriores a estos arreglos.
- **D-5 Modelo `.glb` de Rico.** Queda sin uso tras SS-26. Recomendación: conservarlo hasta que el dueño apruebe el procedural, luego borrarlo.
- **D-6 Bailes, uniformes y emotes.** Se desbloquean pero no existen en el juego. SS-15 solo muestra el nombre. Recomendación: ocultarlos o darles contenido en otra tanda.
