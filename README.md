# SIGNAL SMASH

[Español](#español) | [English](#english)

## Español

Juego de pelea en 3D para dos jugadores: la gente de un WISP se enfrenta en 10 arenas con su equipo de red. Incluye la campaña de Don Aurelio en siete capítulos, doce minijuegos, academia, editor de minijuegos, creador de crew y una demo para pantallas de conferencia. En español, inglés y portugués. Hecho por Rigel Open Labs con Godot.

### Controles

| Acción | P1 | P2 | Mando |
|---|---|---|---|
| Moverse | W A S D | Flechas | Stick o cruceta |
| Saltar (dos veces: doble salto) | Espacio | Shift | A |
| Atacar | J | L o Ctrl | X |
| Especial | Q | K | Y |
| Combo con la barra llena | E | O | B |
| Bajar de una plataforma | S | Flecha abajo | Cruceta abajo |
| Pausa | Esc | Esc | Start |
| Panel NOC | Tab | | |

En los menús: flechas o W/S para moverse, Enter o Espacio para elegir, Esc para volver, F10 en el menú principal para cambiar de idioma. El primer mando es el de P2 y el segundo el de P1. Cada minijuego muestra sus propios controles.

### Cómo correrlo

Con Godot 4.6: `godot --path .` en la carpeta del proyecto, o abrir `project.godot` en el editor y presionar F5.

Para publicar en macOS: `tools/release_macos.sh` crea `build/final/SignalSmash-macos.dmg` firmado y notarizado (`--dry`: solo firma); requiere `export_presets.cfg` y la firma de Mesquite Tech.

### Pruebas

`tests/run.sh` corre todo; `tests/run.sh quick` no abre ventanas. Necesita Godot 4.6 y `rsync`. Trabajan sobre una copia, sin tocar la partida guardada.

### Licencia

Copyright 2026 Mesquite Tech S.A. de C.V. (Rigel Open Labs)

[PolyForm Strict License 1.0.0](LICENSE.md). En palabras simples (lo que vale es el texto de la licencia):

- Puedes jugarlo gratis, para fines no comerciales.
- No puedes redistribuirlo, ni hacer versiones modificadas, ni usarlo con fines comerciales sin permiso por escrito.
- Para pedir permiso: https://github.com/mrhobbes79

El juego usa Godot Engine. Su licencia y las de sus componentes se leen en el juego (Opciones, Licencias) y en el archivo `THIRD-PARTY-NOTICES.txt` que acompaña a cada versión descargable.

## English

A 3D fighting game for two players: the people of a WISP face each other in 10 arenas with their network gear. It has Don Aurelio's campaign in seven chapters, twelve mini-games, an academy, a mini-game editor, a crew creator and a demo for conference screens. In Spanish, English and Portuguese. Made by Rigel Open Labs with Godot.

### Controls

| Action | P1 | P2 | Gamepad |
|---|---|---|---|
| Move | W A S D | Arrows | Stick or d-pad |
| Jump (twice: double jump) | Space | Shift | A |
| Attack | J | L or Ctrl | X |
| Special | Q | K | Y |
| Combo with a full meter | E | O | B |
| Drop from a platform | S | Down arrow | D-pad down |
| Pause | Esc | Esc | Start |
| NOC panel | Tab | | |

In menus: arrows or W/S to move, Enter or Space to choose, Esc to go back, F10 in the main menu to change the language. The first gamepad is P2's and the second one P1's. Each mini-game shows its own controls.

### How to run it

With Godot 4.6: `godot --path .` in the project folder, or open `project.godot` in the editor and press F5.

To release on macOS: `tools/release_macos.sh` writes a signed and notarized `build/final/SignalSmash-macos.dmg` (`--dry`: sign only); it needs `export_presets.cfg` and the Mesquite Tech signing identity.

### Tests

`tests/run.sh` runs everything; `tests/run.sh quick` opens no windows. It needs Godot 4.6 and `rsync`. It works on a copy and never touches your saved game.

### License

Copyright 2026 Mesquite Tech S.A. de C.V. (Rigel Open Labs)

[PolyForm Strict License 1.0.0](LICENSE.md). In plain words (the license text is what counts):

- Free to play for noncommercial use.
- No redistribution, no modified versions and no commercial use without written permission.
- To ask for permission: https://github.com/mrhobbes79

The game uses Godot Engine. Its license and those of its components can be read in the game (Options, Licenses) and in the `THIRD-PARTY-NOTICES.txt` file shipped with each build.
