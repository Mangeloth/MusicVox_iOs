# MusicVox para iOS (iOS 12 o superior)

Reproductor de música de uso personal que junta en una sola biblioteca la música sincronizada desde iTunes o Finder y los archivos que pasas a la app. App nativa (Swift + UIKit), un solo proyecto para iPhone y iPad.

Equipos de prueba: iPhone 14 Plus, iPhone 6 (iOS 12) y iPad mini 2 (iOS 12).

## Compilar
1. Actions → «MusicVox iOS» → Run workflow (también corre solo con cada push a `main`).
2. Descarga el artefacto `MusicVox-ipa`, saca el `.ipa` y fírmalo con Sideloadly.
3. Si falla el compilado, el mismo artefacto trae `build.log`.

## Versiones

### 1.4.8 — Listas propias y fondo con colores de la portada
- **Listas normales, hechas a mano:**
  - Crear: Listas › «+ Nueva» › Lista normal.
  - Cada lista tiene su propia portada: una foto tuya (recorte cuadrado) o, si no eliges ninguna, un mosaico con las carátulas de sus primeros 4 álbumes.
  - Toca la portada o el nombre para cambiarlos.
  - «+ Agregar» abre la biblioteca con buscador para elegir varias canciones a la vez.
  - En «Editar» puedes reordenar canciones arrastrándolas, quitarlas o borrar la lista.
- **Agregar a una lista** desde cualquier lugar: desliza una canción a la izquierda › «Lista», o en Reproduciendo › ⋯ › «Agregar a una lista…».
- Las listas propias también aparecen en la barra lateral del iPad y en el carrusel.
- **Fondo, colores de la portada:** opción nueva en Apariencia. La animación toma los dos colores principales de la carátula que suena y cambia suave en cada canción.
- **Fondo, graves y agudos por separado:** con «Reactivo» activado, los graves mueven las luces grandes y los agudos (platillos, voces brillantes) encienden destellos chicos.

### 1.4.7 — Fondo: Nada, Animación o Portada
- Ajustes › Apariencia: el interruptor «Fondo animado» ahora es un menú **Fondo** con tres opciones:
  - **Nada:** solo el color del tema.
  - **Animación:** las luces de siempre.
  - **Portada:** la carátula de la canción que suena, desenfocada, con un movimiento lento. Cambia con un fundido en cada canción.
- Con «Reactivo a la música» activado, la portada late con los graves. En modo ligero se queda quieta, para ahorrar batería.

### 1.4.6 — Botón de pausa sin sonido
- **Arreglado:** al cambiar de canción, el botón mostraba «pausa» pero no sonaba nada. Ahora, si el motor de audio se queda parado mientras el botón dice que está sonando, se reanuda solo en el mismo punto en menos de un segundo y medio.
- La medición de volumen («Volumen parejo») ya no frena el arranque de cada canción: se mide aparte y el ajuste se aplica en cuanto termina.

### 1.4.5 — Siguiente canción automática y portada interactiva
- **Arreglado:** al terminar una canción ya entra sola la siguiente. Si la siguiente no alcanza a prepararse a tiempo, se arranca al terminar la actual; las canciones protegidas de iTunes también avanzan.
- Reproductor vertical: **desliza la portada** a la izquierda o derecha para cambiar de canción, con las portadas vecinas entrando como carrusel.
- **Toca la portada** y se voltea para mostrar la información: álbum, año, género, pista, duración, formato, cuántas veces la has escuchado y la última vez. Otro toque la regresa.

### 1.4.4 — Aleatorio de toda la biblioteca
- Biblioteca › Canciones: botones «Reproducir todo» y «Aleatorio» arriba de la lista. Si estás buscando, tocan solo los resultados.

### 1.4.3 — Botones encimados (causa real)
- Los botones acomodados a mano traían una regla de tamaño automático que los mandaba a la esquina superior izquierda. Corregido en: panel del álbum del carrusel (Reproducir, Aleatorio, voltear), pestañas y ⋯ de Reproduciendo en iPad, botón cerrar y «‹ Panel».

### 1.4.2 — iPad: más arreglos de botones
- Álbum abierto en el carrusel: «Reproducir», «Aleatorio» y el botón de voltear ya no se enciman sobre la portada (el panel se acomodaba con un tamaño viejo).
- Barra lateral con íconos reales (inicio, canciones, disco, artista, carpeta, carrusel, listas, estadísticas, ajustes).
- Vertical: «☰ MusicVox» ya no se repite con el logo al abrir la barra, ni tapa el botón «Atrás»; el fondo detrás de la barra se oscurece más.

### 1.4.1 — iPad más prolijo
- Carrusel en vertical: ya no aparecen dos filas; siempre una sola, centrada, con el nombre correcto debajo. Portadas más grandes en vertical.
- Carrusel: si los filtros y el mini reproductor no caben en la misma línea, el mini baja a una segunda línea en lugar de taparlos.
- Álbum abierto en el carrusel: el botón de voltear ya no queda encima de la portada; la portada se ajusta para no chocar con los botones. En vertical el panel es más ancho y alto.
- Reproduciendo en iPad: AirPlay y ⋯ pasan arriba a la derecha; las pestañas se reparten el ancho («Cola» si hay poco espacio).

### 1.4.0 — Música en la nube
- Ajustes › «Música en la nube»: conecta Dropbox, Google Drive, OneDrive o WebDAV (Nextcloud, ownCloud, discos en red).
- Eliges una carpeta; sus canciones (y subcarpetas) aparecen en la biblioteca con una nube ☁. Los datos se leen bajando solo el inicio de cada archivo; si no traen etiquetas se sacan de las carpetas (Artista/Álbum/01 - Canción).
- Al tocar una canción se descarga y suena con todo el motor (ecualizador, fundido, volumen parejo).
- Caché con límite (500 MB a 20 GB); lo escuchado hace más tiempo se borra primero.
- Botón «Dejar sin conexión» en álbumes y listas con canciones de la nube.
- Las cuentas se guardan en el llavero del equipo. Cada servicio pide registrar una clave gratis; los pasos vienen en la app. Google: publica la app en su consola o pedirá entrar cada 7 días.
### 1.3.0 · Versión pro para iPad
- iPad en horizontal: barra lateral (biblioteca, listas, carrusel, estadísticas, ajustes), contenido al centro y panel de reproducción con «A continuación». El panel se oculta y queda una barra abajo. En vertical la barra lateral sale con «☰».
- Álbum a dos columnas: portada grande y datos a la izquierda, canciones a la derecha.
- Reproduciendo a pantalla completa: letra, cola o ecualizador a la derecha, y ecualizador siempre a la mano abajo.
- Carrusel pro: portadas grandes, filtros (Álbumes, Artistas, Listas, Recientes), barra A–Z, mini reproductor y álbum que se abre como libro. Se abre desde la barra lateral, el botón «Carrusel» o pellizcando la cuadrícula de álbumes.
- Atajos con teclado: espacio (pausa), ← → (canción), ⌘F (buscar), ⌘L (reproduciendo).
- iPhone sin cambios.

### 1.2.1
- «Volver a leer la biblioteca» ahora relee todo desde cero y avisa: cuántas canciones hay, cuántas nuevas y cuántas ya no están.

### 1.2.0 · Todas las fuentes de carátulas
- Búsqueda en Deezer, iTunes en 8 países, MusicBrainz (Cover Art Archive) y, con clave gratis, Discogs y Last.fm (Ajustes › Fuentes de carátulas).
- Paso 3 · Carátula: Fotos, Cámara (con recorte cuadrado), Archivos, Pegar (imagen o enlace copiado), «De una canción» (la que trae incrustada) y «Buscar imagen en Google».
- «Completar biblioteca» usa todas las fuentes y, si el mejor resultado no trae carátula, prueba con los demás.

### 1.1.1
- Artistas: al entrar a un artista se ven sus álbumes en cuadrícula (los más recientes primero), con Reproducir, Aleatorio y «Ver todas las canciones».

### 1.1.0 · Carrusel completo, datos del álbum en 3 pasos
- Carrusel: tocar la portada del centro la voltea y muestra sus canciones; al elegir una aparece el reproductor horizontal estilo iPod (portada con reflejo, controles, letra, cola y AirPlay). «Reproduciendo ›» arriba a la derecha lo abre; deslizar a la derecha vuelve a las portadas; girar a vertical abre la pantalla normal.
- Datos del álbum: 1 · buscar en internet con términos de búsqueda propios («Usar todo» o «Solo carátula»), 2 · editar a mano álbum, artista, año, género y cada canción (número y título), 3 · carátula (Fotos o quitar la tuya). Todo se guarda solo en MusicVox. Botón «Editar datos y carátula» dentro de cada álbum.
- Ecualizador con barras verticales arrastrables, como en la maqueta. Velocidad y tono con botones − / +.

### 1.0.1
- Botón «Importar» para traer canciones desde la app Archivos.

### 1.0.0 · App completa
- Motor de audio propio: ecualizador de 10 bandas con 12 presets + Personal, canciones sin pausas (gapless), fundido de 2 a 12 s, volumen parejo, velocidad (0.75–1.5×) y tono (±6 semitonos), temporizador para dormir.
- Fondos reactivos con la energía real de la música (graves).
- Letras sincronizadas: LRCLIB, archivo .lrc junto a la canción o letra incrustada. Tocar una línea salta a ese momento.
- Gestor de metadatos: buscar carátula y datos por álbum (Deezer + iTunes), editar a mano, carátula desde Fotos, restaurar. «Completar biblioteca» por lotes. En música de iTunes los cambios son solo de la app.
- Carrusel de portadas tipo iPod al girar el iPhone (en iPad, botón «Carrusel»).
- Listas inteligentes con reglas + listas sincronizadas de iTunes. Vista de carpetas. Cola editable, «Siguiente» y «A la cola» deslizando.
- Estadísticas (minutos por día, lo más escuchado) y mezclas automáticas en Inicio. AirPlay desde Reproduciendo.

### 0.2.0 · Biblioteca y reproductor
- Fondos v2: Aurora, Nebulosa, Ondas, Cortina, Órbitas, Lava, Prisma y Núcleo, con las 7 paletas STG.
- Biblioteca unificada: lo sincronizado desde iTunes/Finder + archivos en la carpeta de la app (Archivos). Vistas por canciones, álbumes (cuadrícula) y artistas, con buscador.
- Reproductor: pantalla Reproduciendo, mini reproductor, aleatorio y repetir, pantalla bloqueada y Centro de control, música en segundo plano. Las canciones con DRM se tocan con el reproductor del sistema.
- Inicio: resumen, aleatorio de toda la biblioteca y agregadas recientemente.

### 0.1.0 · Primera compilación
- Fondo animado STG a pantalla completa (incluida la zona del notch) con las 7 paletas y las 8 animaciones de la tira LED.
- Superficies de cristal, tema oscuro y claro.
- Ajustes › Apariencia: fondo animado encendido/apagado, reactivo a la música (vista previa a 120 BPM), intensidad, paleta, animación y modo ligero.
- Modo ligero automático en equipos de 1 GB de RAM (iPhone 6, iPad mini 2): menos cuadros por segundo y cristal sin desenfoque.
- Inicio muestra el modelo, la versión de iOS y la RAM del equipo, para confirmar que abre bien en cada uno.

## Plan
1. **0.1** Base visual (esta versión).
2. **0.2** Biblioteca unificada: iTunes/Finder + archivos locales (Finder y app Archivos).
3. **0.3** Reproductor: cola, sin pausas, crossfade, ecualizador de 10 bandas, velocidad y tono, volumen nivelado, pantalla de bloqueo y AirPlay.
4. **0.4** Letras sincronizadas y gestor de metadatos y carátulas (por álbum, por lotes y capa solo-app para lo de iTunes).
5. **0.5** Carrusel de portadas, playlists inteligentes, carpetas, estadísticas y fondo reactivo real.
