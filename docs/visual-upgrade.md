# Signal Smash: mejora visual

Spec de implementación. Capturas y mediciones hechas sobre `4f0d0a1` (rama `fix/playability`). `hooks.patch` también se aplicó y corrió sobre `2959294`, con el mismo resultado de juego.
Al cerrar, el repo tenía cambios sin commit en `fight_test.gd`, `fighter_base.gd` y `ko_state.gd` que chocan con el parche (fallan 8 de 18 bloques). Ver "Choque con el trabajo en curso", al final de la sección 5.
Las herramientas de captura y medición están en `tools/visual/`.

## Estado: construido hasta V-18

Las secciones siguientes son la spec original. Hecho: V-01 a V-18, las diez arenas. Falta la prueba en laptop (V-19). Los nombres de las
arenas 7, 8 y 9 siguen por decidir: sus sets solo llevan iconos y palabras genéricas ("EXPO", "DEMO").
Esto es lo que quedó distinto de la spec:

- **Contorno:** tinta, color del jugador (más saturado que el del HUD) y otra línea de tinta, en lugar de tinta y blanco.
- **Peleadores y especiales:** `crew_models.gd` y `special_fx.gd`. Cada especial tiene su propio final.
- **Golpe del especial:** el rival sale lanzado a tiempo, pero su dibujo espera 0.12 s en el lugar.
- **Cámara:** la del juego. No persigue a un peleador a más de 12 m del centro; el HUD lo señala en la orilla.
- **Selección automática:** es el primer valor de "Calidad". El límite es 15 ms o 1.25 cuadros de la pantalla, lo que sea mayor.
- **Destellos:** todos comparten un límite de tres por segundo (`FxPool.claim_flash`), también el relámpago de Dallas.
- **Nivel Bajo:** lo que está detrás de la pelea se dibuja sin textura ni sombras encima.

### Agregar o cambiar una arena

1. Datos (luz, cielo, bruma, polvo, superficies y set): su fila de `LOOKS` en `scripts/visual/arena_look.gd`.
2. Escenografía: `scripts/visual/sets/<nombre>_set.gd`, que extiende `SetKit`. Plataformas y peligro se quedan en `fight_test.gd`.
3. Revisar: `tools/visual/checks.sh after sets` (nada tapa a los peleadores), `parity.sh` (mismas reglas), `read_all.sh` con
   `readability.py` (contraste de 55 o más) y `bench.sh metal bench after:0:0 after:0:<arena>` (Bajo a 10% o menos de Monterrey).
4. Miniatura: `tools/render_ui_art.tscn -- arenas <arena>`.

### Público y luces que siguen la pelea (arenas 7, 8 y 9)

- **Público:** `add_audience(lugares, ropa, ...)` en `set_kit.gd`. Un solo dibujo; se anima en `crowd.gdshader`. En BAJO se dibuja el 40%.
- **Reacción:** `cheer(0.6)` en un golpe fuerte y al empezar el especial, `cheer(1.0)` en un KO y en el golpe final del especial. La llaman
  `_trigger_push()` de `fight_test.gd` y `visual_director.gd`. Sirve en cualquier set; sin público no hace nada.
- **Movimiento reducido:** el público levanta los brazos sin saltar, y menos personas; las luces lo siguen más lento y no suben de brillo.
- **Peligro:** la antena se deja de dibujar al terminar la ronda; su posición, su giro y su golpe siguen igual.
- **Luces:** `add_show_light(...)`. Dos siguen a P1 (cian) y dos a P2 (rosa). `watch()` las termina detrás del peleador más lejano, así
  ningún haz cruza un cuerpo. Su subida de brillo pide permiso a `FxPool.claim_flash`, como todo destello.
- **Plataforma sin patas:** `add_deck(..., thickness 0.0, ..., more)`. `more` agrega la pared, las columnas o la armadura en la misma malla.
  Lo que sostiene va en los 0.3 m de atrás de la plataforma o en los 0.3 m bajo su canto: ahí lo busca `_find_occluders` para volverlo translúcido.

## 1. Dirección

**El set vive en la luz, los peleadores viven en el contorno.** Todo lo que no pelea recibe atmósfera: sol bajo, bruma, nubes, materiales gastados. Los dos peleadores no reciben bruma, tienen su propia luz y llevan un borde de calcomanía (tinta por dentro, blanco por fuera), igual que el arte clave del sitio.

Orden de lectura en pantalla:

1. Los dos peleadores.
2. El punto de impacto.
3. El suelo y las plataformas donde se puede pisar.
4. El sol y el hito de la ciudad.
5. El resto.

Reglas que cumple todo set y todo efecto:

| Regla | Valor |
|---|---|
| Nada alto delante del plano de pelea | Delante de `z = -1.8`, máximo 0.5 m de alto |
| Los efectos grandes van detrás de los cuerpos | La tarjeta de impacto se borra al 10% sobre cada peleador |
| La bruma no toca a los peleadores | `fog_disabled` en su shader |
| Sigue siendo low-poly | Las facetas se calculan en el shader; prohibido suavizar normales |
| Contraste del borde | ΔE medio de 55 o más, y 5% o menos del borde por debajo de 20 (sección 9) |
| Sin marcas ni asociaciones reales | Las arenas 7, 8 y 9 se nombran aquí por número; sus nombres los define la tarea de parodias |

## 2. Renderizador: no cambia

Se queda **Forward+**, que es el actual (`config/features`). Motivos, con [la tabla oficial](https://docs.godotengine.org/en/4.6/tutorials/rendering/renderers.html):

- Solo Forward+ agrupa mallas iguales por sí solo ([rendimiento 3D](https://docs.godotengine.org/en/4.6/tutorials/performance/optimizing_3d_performance.html)). De ahí sale la baja de 1079 a 138 llamadas de dibujo.
- Si la máquina no tiene Vulkan ni Direct3D 12, Godot cae solo a Compatibility. El prototipo ya se ve bien ahí: `fallback_compatibility_01_stance.png`.

## 3. Las seis técnicas

Todo lo nuevo vive en `scripts/visual/` y `assets/visual/`.

### 3.1 Geometría procedural

- **Cómo:** `ArrayMesh` armado por código, con chaflán en las cajas, tubos, cables con catenaria y sierras facetadas. La ciudad es un `MultiMesh`: un solo dibujo.
- **Archivos:** `mesh_kit.gd`, `monterrey_set.gd`, `rico_model.gd`, `shaders/skyline.gdshader`, `shaders/ridge.gdshader`.
- **Parámetros:** chaflán = 16% del lado menor, máximo 0.06 m. Cilindros de 8 lados. Sierra de 90 a 120 columnas por 9 filas.
- **Enganche:** `ProceduralMesh.create_box` y `create_platform` devuelven la caja con chaflán. Las 10 arenas lo heredan sin tocarlas.
- **Fuente:** [ArrayMesh](https://docs.godotengine.org/en/4.6/tutorials/3d/procedural_geometry/arraymesh.html), [MultiMesh](https://docs.godotengine.org/en/4.6/tutorials/performance/using_multimesh.html).

### 3.2 Texturas PBR

- **Cómo:** 12 superficies hechas con ruido y matemáticas, horneadas una vez a un `Texture2DArray`. Cada capa trae normal (RG), rugosidad (B) y tono (A). Un solo material para todo el escenario; color, capa, metal y brillo viajan como datos de instancia.
- **Archivos:** `bake_surfaces.gd`, `surfaces.gd`, `shaders/surface.gdshader`, `assets/visual/surfaces.res` (10 MB).
- **Capas:** pintura, concreto, impermeabilizante, metal, lámina, ladrillo, madera, roca, tela, follaje, loseta, plástico.
- **Parámetros:** 512 px por capa, 0.4 repeticiones por metro.
- **Elección de capa:** `Surfaces.guess()` decide por color y tamaño. Cada arena corrige con `Surfaces.palette = {"hex": capa}`.
- **Fuente:** [uniformes por instancia](https://docs.godotengine.org/en/4.6/tutorials/shaders/shader_reference/shading_language.html), [FastNoiseLite](https://docs.godotengine.org/en/4.6/classes/class_noisetexture2d.html).

### 3.3 Dispersión atmosférica

- **Cómo:** shader de cielo propio con Rayleigh, Mie y ozono, resuelto **una vez** al cargar en el cubemap de radiancia y leído de ahí. Es el patrón que documenta Godot. Se mezcla con la paleta de la arena.
- **Por qué no `PhysicalSkyMaterial`:** solo tiene un sol y no admite nubes ni paleta propia.
- **Bruma lejana:** la niebla normal de `Environment` con perspectiva aérea.
- **Archivos:** `arena_look.gd`, `shaders/sky.gdshader`.
- **Parámetros:** los de cada arena están en `ArenaLook.LOOKS`.
- **Fuente:** [sky shaders](https://docs.godotengine.org/en/4.6/tutorials/shaders/shader_reference/sky_shader.html), [PhysicalSkyMaterial](https://docs.godotengine.org/en/4.6/classes/class_physicalskymaterial.html), [Environment](https://docs.godotengine.org/en/4.6/tutorials/3d/environment_and_post_processing.html).

### 3.4 Nubes volumétricas

- **Cómo:** raymarching sobre ruido 3D de 64³, pintado en una textura pequeña que cubre solo la franja de cielo que la cámara puede ver. Se refresca una rebanada vertical por cuadro, así el costo es parejo.
- **Por qué no dentro del cielo:** usar `TIME` en un shader de cielo obliga a recalcular el cubemap en cada cuadro (documentado).
- **Archivos:** `shaders/cloud_strip.gdshader`, `assets/visual/cloud_noise.res` (0.5 MB).
- **Parámetros:** cobertura, base, techo y escala por arena; franja de ±54° de azimut y de -1° a 19° de elevación.

### 3.5 Partículas en GPU

- **Cómo:** `GPUParticles3D` creadas una vez y reutilizadas. Polvo y escombro son trozos facetados **opacos**: sin sobredibujo y con el mismo lenguaje low-poly.
- **Archivos:** `fx_pool.gd`, `shaders/fx_burst.gdshader`, `shaders/fx_chunk.gdshader`.
- **Fuente:** [GPUParticles3D](https://docs.godotengine.org/en/4.6/classes/class_gpuparticles3d.html). `emit_particle()` y las estelas no existen en Compatibility, por eso no se usan.

### 3.6 Desenfoque de movimiento

- **Godot no lo trae en 3D.** No aparece en la lista de funciones ni en las opciones de `Environment`. Se hace con un `CompositorEffect` (marcado experimental) sobre los vectores de movimiento del motor.
- **Diseño:** solo desenfoca al peleador lanzado, y solo hacia atrás. La pose queda nítida, la cámara nunca desenfoca y el rival no se toca.
- **Umbral:** 11 m/s cuando un golpe lo lanza. Si nadie lo golpeó, debe ir de lado 4 m/s más rápido que al correr (una embestida). Correr, saltar y caer quedan nítidos.
- **Primera vez:** los vectores de movimiento obligan al motor a compilar otra versión de cada material. Se hace en la pantalla de carga (`fight_loading.gd`). Si el jugador sube a ALTO a media pelea, el desenfoque empieza en la siguiente.
- **Archivos:** `motion_blur.gd`, `shaders/motion_blur.glsl`.
- **Costo en reposo:** el efecto se apaga cuando nadie va rápido.
- **En MEDIO y BAJO:** queda el corte (`Slash`) que ya tiene el juego.
- **Fuente:** [Compositor](https://docs.godotengine.org/en/4.6/tutorials/rendering/compositor.html), [CompositorEffect](https://docs.godotengine.org/en/4.6/classes/class_compositoreffect.html).

## 4. Trampas ya encontradas

Cada una costó un defecto real en el prototipo.

1. **Hornear con `--headless` guarda texturas vacías.** El comando correcto está en la cabecera de `bake_surfaces.gd`.
2. **Dos materiales encadenados comparten ranuras de instancia.** Sin `instance_index(6)`, la altura del peleador entraba como destello blanco.
3. **La proyección invierte Y en Forward+ y Mobile, no en Compatibility.** El contorno multiplica por `sign(PROJECTION_MATRIX[1][1])`.
4. **El `grow` de `StandardMaterial3D` se abre en mallas de caras duras.** Le pasa al contorno actual de `_add_outline`. El nuevo usa normales desde el centro de cada pieza.
5. **Quitar `_add_outline` es obligatorio.** Escribe `next_pass` en el material, que ahora es compartido: le pondría contorno a todo el escenario.
6. **El motor guarda el vector de movimiento como anterior menos actual.**
7. **`RADIANCE` sale negro en Compatibility** en la pasada de fondo. El shader ya tiene su rama.
8. **Los materiales con stencil se dibujan siempre en la pasada transparente.** Por eso el contorno no usa stencil.

## 5. Inventario de componentes

| Componente | Estado | Qué cambia |
|---|---|---|
| `scripts/utils/procedural_mesh.gd` | Existe | Las piezas pasan por `_dress()`; se borra `_create_material` |
| `scenes/fighters/fight_test.gd` | Existe | Neto: unas 270 líneas menos. Ver `hooks.patch` |
| `Model/Body`, `Slash`, `attack_state._pose` | Existen | No se tocan. El rig cuelga de `Body` y usa `BODY_TURN` |
| HUD, pausa, anuncios | Existen | No se tocan |
| `VisualDirector` | Nuevo | Único punto de entrada: `attach(self)` en `_ready` |
| `ArenaLook` | Nuevo | Reemplaza el cuerpo de `_build_lighting` y `_build_sky` |
| `VisualQuality` | Nuevo | Niveles y movimiento reducido |
| `MeshKit`, `Surfaces`, `FxPool` | Nuevos | Geometría, materiales, efectos |
| `FighterRig` | Nuevo | Seis extremidades animadas. Funciona con los cuatro personajes |
| `RicoModel` | Nuevo | Rico rehecho, con el casco naranja de SS-26 |
| `FighterMotionBlur` | Nuevo | Solo ALTO |
| `MonterreySet` | Nuevo | Referencia para los otros nueve sets |
| Modelos de Vero, Aurelio y MorXel | Existen | Funcionan hoy con el rig; V-07 los sube al nivel de Rico |

### Choque con el trabajo en curso

Leído del árbol sin commit del 27 de diciembre; puede haber cambiado.

| Lo que se está haciendo | Problema con esta spec | Qué hacer |
|---|---|---|
| Contorno con stencil y color por jugador | El stencil manda al peleador a la pasada transparente (trampa 8), donde no contamos con vectores de movimiento para el desenfoque. Además, `_mark_fighter` espera `StandardMaterial3D` y el nuevo material es `ShaderMaterial` | En V-03, usar `outline.gdshader`. El color por jugador es buena idea: pasarlo como `color` de la línea exterior y volver a medir el ΔE, que se midió en blanco |
| Silueta del peleador cuando algo lo tapa | Mi contorno no la trae | Conservarla como un `next_pass` sin stencil, o prescindir de ella: la regla de `z = -1.8` evita casi todos los casos |
| Cámara más cerca y empujón en golpes fuertes | Se cruza con V-09 y con el encuadre del especial | Quedarse con la del programador si cumple los criterios de V-09. El empujón también se apaga con movimiento reducido |

Conviene cerrar ese cambio antes de V-03.

El prototipo tiene líneas muy densas: al integrarlo, pasarlo al formato del repo. `debug_off` y `camera_close` son del prototipo y no deben quedar.

## 6. Las 10 arenas

Cielo, sol, bruma y nubes ya están escritos en `ArenaLook.LOOKS` y se ven en `sheet_3_other_arenas_hook_only.png`. Falta construir los sets: los de esta tabla **no están prototipados**, salvo Monterrey.

| # | Arena | Hora y cielo | Bruma | Nubes | Materiales | Partículas | Props del set |
|---|---|---|---|---|---|---|---|
| 0 | Monterrey | Hora dorada; sol en la silla del cerro | Magenta, media | Cúmulos con borde durazno | Impermeabilizante, ladrillo, lámina, tela | Polvo dorado | **Hecho:** cerro, ciudad, edificio, torres, tinacos, tendedero, monumento con láser |
| 1 | CDMX | Media mañana lechosa | Beige, densa | Capa baja y pareja | Concreto, metal, loseta | Hollín claro | Cúpula de teatro con columnas, puestos con lona, volcanes al fondo, cables enredados |
| 2 | Río | Mediodía limpio | Celeste, ligera | Cúmulos blancos altos | Pintura gastada, ladrillo, follaje | Pétalos amarillos | Casas apiladas con ventanas y escaleras, morro redondo, mar con destello, papalotes |
| 3 | Dallas | Interior; tormenta tras un ventanal | Azul, media | No aplica | Loseta técnica, metal, plástico | Motas cian | Racks con LED, charolas de cable, ventanal con pradera y relámpago lejano |
| 4 | Bogotá | Amanecer frío | Verde agua, muy densa | Mar de nubes bajo la plataforma | Roca con musgo, madera, follaje | Esporas | Árboles con raíces, orquídeas, cascada, santuario en la cresta, torre de enlace |
| 5 | Buenos Aires | Luz de tormenta que se abre | Trigo, ligera | Yunque alto y oscuro | Tierra, madera, metal | Semillas de pasto | Pasto en `MultiMesh`, molino que gira, obelisco lejano, rancho, alambrada |
| 6 | Miami | Anochecer neón | Rosa, ligera | Franjas rosas | Arena, estuco, plástico | Motas cian | Palmeras con hojas, hotel de curvas con tubos de neón, piso mojado, crucero con luces |
| 7 | Convención | Interior de día; luz por tragaluces | Azul pálida, ligera | No aplica | Alfombra, plástico, metal | Motas blancas | **Hecho:** nave con pasillos de stands, armaduras blancas, anillo de letreros que gira, escenario sobre el piso inferior. Plataformas: techo de dos stands y armadura colgante |
| 8 | Convención 2026 | Interior; noche de gala | Violeta, media | No aplica | Mármol, latón, terciopelo | Confeti dorado | **Hecho:** escalinata con trofeo giratorio, abanico de latón, palcos, candiles y mesas de la cena abajo. Plataformas: palcos, barras y balcón sobre columnas |
| 9 | Expo Monterrey | Hora azul; fiesta | Azul violeta, ligera | Bajas y rosadas | Loseta, madera, papel | Confeti multicolor | **Hecho:** plaza sobre el río, papel picado, kiosco con banda, puestos, piñatas y el mismo cerro (`MonterreySet.silla`). Plataformas: puestos, tarima y escenario sobre bocinas |

**Quitar o mover en cada arena** (defectos que ya existen hoy):

- **1 y 4:** borrar las láminas horizontales de esmog y neblina; la bruma real las reemplaza. El prototipo ya las oculta.
- **3:** los tres racks de adelante tapan el piso de pelea. Moverlos detrás de `z = -1.8`.
- **5:** la cerca y los parches de pasto quedan delante de la pelea. Bajarlos a 0.5 m o moverlos.
- **6:** borrar las franjas de atardecer.
- **7 y 8:** mostradores y banquillos a los costados, fuera del plano de pelea.
- **9:** la plataforma blanca central, a 1 m, tapa el torso de los dos. Resuelto: está a 2.2 m.
- **Todas las exteriores:** las plataformas flotan. Darles edificio, patas o roca debajo, y suelo hasta el horizonte.

**Arranque sugerido para sierras y ciudades** (números de partida, sin probar). Las funciones `_ridge` y `_city` de Monterrey se mueven a `scripts/visual/set_kit.gd` cuando las use la segunda arena.

| # | Sierra (distancia, alto) | Ciudad (filas, alto máximo, ventanas encendidas) |
|---|---|---|
| 1 | Dos volcanes, 180 m, 22 m | 4 filas, 18 m, 10% |
| 2 | Morros redondos, 90 m, 16 m | Casas en ladera, 6 m, 15% |
| 4 | Andes en tres planos, 90/130/190 m, 24 m | Ninguna |
| 5 | Ninguna | 1 fila a 120 m, 12 m, 25% |
| 6 | Ninguna; mar | 2 filas a la derecha, 16 m, 55% |
| 9 | La de Monterrey, misma malla | 3 filas, 12 m, 65% |

**Clima.** Noche y tormenta reescriben parte de la fila (`NIGHT`, `STORM`), así que no hace falta arte extra. En interiores no cambian nada: en esas tres arenas, esconder el selector de clima o usarlo como "luces apagadas". Decisión del dueño.

## 7. Efectos de combate

| Momento | Qué se ve | Duración | Estado |
|---|---|---|---|
| Golpe | Estrella y dos anillos octagonales de señal; esquirlas en la dirección del golpe; destello del golpeado; pausa de 50 ms | 0.24 a 0.36 s | Hecho |
| Fuerza del golpe | Tamaño y esquirlas crecen con el daño acumulado, como el empuje | | Hecho |
| Lanzamiento | Pose de golpe y estela hacia atrás | Mientras pase de 11 m/s por el golpe | Hecho |
| KO | Anillo rojo de 7 m, anillo del color del atacante, dos tandas de escombro, caída de espaldas | 0.55 s y 1.1 s | Hecho |
| Aterrizaje | Anillo de polvo del color del piso; aplastado y rebote del cuerpo | 0.6 s | Hecho |
| Salto y pasos | Polvo corto | 0.6 s | Hecho |
| FULL SIGNAL | El set baja a penumbra, los peleadores conservan su luz y la cámara se acerca | 0.8 + 1.0 + 1.0 s | Hecho |
| Rico | Cable y dos arcos entre los dos cuerpos | 1.0 s | Hecho |
| Vero | Tres anillos octagonales cian que barren el set, con distorsión breve | 1.0 s | Por hacer |
| Don Aurelio | Una torre de celosía cae desde 12 m en 0.35 s; polvo y escombro | 1.0 s | Por hacer |
| MorXel | 60 cubos verdes salen de él y convergen en el rival | 1.0 s | Por hacer |
| Especiales de equipo (Q) | Un anillo en los pies con el color del equipo mientras dure; el escudo, además, un octágono frente al cuerpo | Igual al efecto | Por hacer |

Hoy, en el especial, los tres personajes sin efecto propio usan el arco de Rico con su color.

## 8. Niveles y movimiento reducido

| | BAJO | MEDIO (predeterminado) | ALTO |
|---|---|---|---|
| Resolución 3D (el HUD queda nativo) | 75% | 100% | 100% |
| Antialiasing | FXAA | MSAA 2x | MSAA 4x |
| Sombras | 1024, duras | 2048, suaves | 4096, suaves |
| Nubes | Fijas, se pintan al cargar | 16 rebanadas | 8 rebanadas |
| Resplandor | No | Sí | Sí |
| SSAO | No | No | Sí |
| Desenfoque de movimiento | No | No | Sí |
| Tela con viento | No | Sí | Sí |
| Partículas de ambiente | 40% | 80% | 100% |

**BAJO nunca apaga:** cielo, bruma, materiales, contorno, animación ni efectos de golpe. Se ve casi igual: `sheet_2_levels_and_weather.png`.

**Selección automática:** medir el cuadro durante el conteo 3-2-1. Si el percentil 95 pasa de 15 ms, bajar un nivel. No usar el tiempo de GPU del motor: en esta Mac, con Metal, devolvió 0.

**Movimiento reducido** (independiente del nivel):

- Apaga: desenfoque, sacudida, acercamientos del especial y destello blanco de pantalla.
- Atenúa: relámpago.
- Conserva: pausa de impacto, anillos, partículas y destello del cuerpo.
- **Falta en el prototipo:** apagar también el acercamiento al ganador en `_update_camera` y bajar al 40% el brillo de la tarjeta de impacto.

Ambas opciones van en el menú de pausa y en el principal, y se guardan con las preferencias actuales. **No diseñé esa pantalla**: usar los controles de `ui_kit.gd`. Textos: "Calidad: Baja / Media / Alta" y "Movimiento reducido".

## 9. Mediciones

Apple M5 de 10 núcleos gráficos, 1920x1080, GPU a carga completa, sin límite de cuadros. Pelea con golpes continuos en Monterrey. La máquina tenía otros procesos: margen de ±10%.

| | Metal (el normal) | Vulkan | Llamadas de dibujo |
|---|---|---|---|
| Hoy (`4f0d0a1`) | 1.15 ms | 1.83 ms | 1079 |
| BAJO | 1.10 ms | 1.41 ms | 138 |
| MEDIO | 2.47 ms | 3.37 ms | 138 |
| ALTO | 4.65 ms | 4.94 ms | 138 |

- **Fluidez a 120 Hz:** percentil 99 de 9.2 ms en ALTO y 9.5 ms hoy, **con los shaders ya en caché**. La primera pelea de una instalación es otra cosa: ver abajo.
- **Memoria de video:** 437 MB en ALTO, 214 MB hoy.
- **Primera pelea de una instalación** (sin shaders en caché, exportado para macOS, 27 de diciembre): el controlador gráfico compila cada material la primera vez que se dibuja. Antes eso congelaba la pelea; ahora ocurre en la pantalla de carga, con barra. Desde el conteo, ningún cuadro pasó de 50 ms en 12 peleas (siete arenas, los tres niveles, Metal y Vulkan; el peor, 39 ms).

| | Antes: carga congelada | Antes: tirones a media pelea | Pantalla de carga, primera vez | Después |
|---|---|---|---|---|
| ALTO, Metal | 5.6 s | 16.1 s, y otros de 53 a 156 ms | 20 a 23 s | 0.8 s |
| ALTO, Vulkan | 7.5 s | 5.1 s, y otros de 53 a 431 ms | 16 s | sin medir |
| MEDIO, Metal | 5.1 s | 135 ms | 7.5 a 7.7 s | 0.7 s |
| BAJO, Metal | 5.9 s | 233 ms | 7.8 s | 0.7 s |

  Son segundos de una M5 con otros procesos encima; una laptop tardará más. En ALTO, dos tercios de la espera son los vectores de movimiento del desenfoque. Cambiar de nivel en la pausa también pasa por la pantalla de carga.
- **Costo por técnica en ALTO** (versión intermedia, aproximado): MSAA 4x 1.2 ms, sombras 0.9, SSAO 0.8, nubes 0.2. Resplandor y desenfoque quedaron dentro del margen de error.
- **Juego intacto:** con las mismas entradas, posiciones, daño, empuje y medidor de combo salen idénticos en las dos versiones.
- **Exportado:** el `.pck` de macOS carga texturas y shaders, y corre la misma prueba.

**Legibilidad** (`readability.txt`): contraste del borde contra lo que tiene detrás. El peor caso queda igual, 58 contra 57. El promedio **baja** (de 91 a 78), porque antes el fondo era un color plano. Ningún borde se pierde. El mínimo de 55 es criterio de aceptación en cada set nuevo.

### Presupuesto para la laptop de conferencia

Meta: 60 fps a 1080p, o sea 16.6 ms por cuadro. Reparto: 12 ms de GPU, 4 ms de CPU y 0.6 de margen.

**No se probó en ninguna laptop con gráficos integrados.** Lo que sí se puede calcular es cuánto más lenta que esta Mac puede ser y todavía cumplir:

| Nivel | Puede ser hasta |
|---|---|
| BAJO | 10.9 veces más lenta |
| MEDIO | 4.9 veces |
| ALTO | 2.6 veces |

BAJO cuesta lo mismo que el juego actual. Si hoy corre a 60 fps en la laptop del evento, BAJO también debería; hay que comprobarlo.

Si BAJO no llega, en este orden: resolución 3D a 60%, sombras cada dos cuadros, y arrancar con `--rendering-method mobile` (0.79 ms contra 1.08 en esta Mac, mismo aspecto).

## 10. Orden de implementación

Una tarea a la vez sobre `fight_test.gd`. En todas: importación limpia, prueba de juego idéntica (`mode=check`) y captura a 1920x1080.

| Tarea | Qué | Criterios de aceptación |
|---|---|---|
| **V-01** | Base: `mesh_kit`, `surfaces`, horneado y enganche de `procedural_mesh.gd` | Las 10 arenas y los minijuegos cargan sin errores. 200 o menos llamadas de dibujo en Monterrey |
| **V-02** | `ArenaLook` en `_build_lighting`; borrar `_build_sky` | 10 arenas por 3 climas (30 capturas). El relámpago funciona. En Compatibility el cielo no sale negro |
| **V-03** | `FighterRig`, contorno, luz propia y `RicoModel`; borrar `_add_outline` | Los cuatro personajes, como P1 y P2. ΔE de 55 o más en las 10 arenas. Mismo alcance de golpe |
| **V-04** | `FxPool` y `VisualDirector`; borrar el efecto anterior | Golpe, KO, aterrizaje y especial. Ningún efecto tapa a un peleador. No se crean nodos durante la pelea |
| **V-05** | `VisualQuality`, opciones, guardado y selección automática | Cambiar de nivel en pausa surte efecto. Movimiento reducido apaga los cuatro puntos, más los dos que faltan. En tres idiomas |
| **V-06** | `MonterreySet` | Igual a `after_01_stance.png`. Nada alto delante de `z = -1.8` |
| **V-07** | Vero, Aurelio y MorXel al nivel de Rico, y sus especiales | Se reconocen por silueta a 130 px de alto. Tres especiales distintos |
| **V-08** | Desenfoque | Solo en ALTO y sobre 11 m/s. El rival y el fondo no cambian ni un pixel fuera de la estela |
| **V-09** | Cámara cercana (propuesta, abajo) | Ningún peleador sale de cuadro en 10 peleas. El de arriba no queda bajo el HUD |
| **V-10 a V-18** | Los otros nueve sets, uno por tarea. Orden: 6, 2, 9, 5, 4, 1, 3, 8, 7 | Reglas de la sección 1. BAJO a 10% o menos de Monterrey. Sin láminas ni plataformas flotantes |
| **V-19** | Prueba en laptop con gráficos integrados | 60 fps sostenidos en BAJO durante 10 minutos, en la arena más pesada |

**V-19 se puede adelantar:** conviene hacerla después de V-06, antes de construir nueve sets sobre un presupuesto sin confirmar.

**V-09, cámara cercana.** `z = clamp(dist * 0.95 + 6.0, 8.2, 20.0)`, altura 3.1 e inclinación de -12.5°. Peleadores entre 16 y 22% más grandes al pelear de cerca, y el sol y los cerros salen de detrás del HUD. Comparar `after_01_stance.png` con `after_camera_close_01_stance.png`. Toca el juego, por eso va aparte y apagada en el prototipo.

## 11. Lo que no recomiendo

- **Niebla volumétrica.** Probada: cuesta poco (0.3 ms), pero enrojece la ciudad y aplana la profundidad detrás de los peleadores. Tiene alcance corto y solo existe en Forward+.
- **Desenfoque de cámara o de pantalla completa.** Ensucia a los peleadores y marea.
- **`FogVolume` para las nubes.** La niebla volumétrica tiene alcance finito y las nubes van a kilómetros.
- **SDFGI, SSR o VoxelGI.** Caros en gráficos integrados y casi invisibles en un escenario de facetas.
- **TAA o FSR 2.** Dejan fantasmas en movimientos de 30 m/s.
- **Realismo.** Rompe la identidad y compite con los personajes.

## 12. Decisiones que tomé sin que se pidieran

1. Los peleadores ahora se animan (respirar, correr, golpear, caer). Antes se deslizaban rígidos.
2. Rico lleva chaleco reflejante, radio y rollo de cable.
3. El tendedero y los aires acondicionados pasaron detrás de la pelea.
4. En el especial, la cámara se acerca en lugar de alejarse, y el atacante frena a 2.6 m para que se vea el cable. El daño es el mismo.
5. El piso de Monterrey bajó de naranja puro a terracota, para que el casco y el chaleco resalten.
6. La luz que recorta viene de atrás y las sombras caen hacia la cámara.
7. Nivel MEDIO como predeterminado.

## 13. Sin verificar

- Laptop con gráficos integrados, Windows, Direct3D 12 y Linux.
- Pantallas 21:9.
- Una partida completa jugada por personas; todo se manejó con entradas simuladas.
- El aspecto de los minijuegos con los materiales nuevos. Comparten `procedural_mesh.gd`.
- Los sets, especiales y números marcados "por hacer" o "sin probar".
- `CompositorEffect` es experimental: puede cambiar en otra versión de Godot. Si falla, se apaga solo y el juego sigue.

## 14. Cómo reproducirlo

```bash
export SS_VISUAL_WORK=/ruta/temporal
tools/visual/sync.sh before b3109cd        # copia de una versión anterior
tools/visual/sync.sh after                 # copia de los archivos actuales
tools/visual/run.sh after tag=prueba q=2   # q: 0 bajo, 1 medio, 2 alto. Capturas en $SS_VISUAL_WORK/captures
tools/visual/run.sh after tag=noche weather=1 arena=6 only=01_stance
tools/visual/run.sh after mode=check       # juego idéntico
tools/visual/bench.sh metal bench before:-1 after:0 after:1 after:2
```

Todo corre fuera de pantalla, sin tomar el foco y con `HOME` temporal: la partida real no se toca.
