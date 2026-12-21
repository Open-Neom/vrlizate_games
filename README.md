# vrlizate_games

![Arquitectura de vrlizate_games](doc/overview.png)

Contratos, cargador multi-origen, persistencia transaccional de partidas, gabinetes arcade 3D y runtime aislado de videojuegos `.vrlz` (`vrlizate.nes.v1`, `vrlizate.retro2d.v1` y `vrlizate.webgame.v1`) para el **VRlizate SDK** (`v1.0.0`).

> Versión actual: **1.0.0**. Consulta [CHANGELOG.md](CHANGELOG.md). Permite cargar un mismo archivo `.vrlz` de videojuego con las mismas reglas desde **assets internos**, **carpeta local** o **catálogo HTTPS**.

---

## ¿Qué resuelve y cuándo usarlo?

- **Separación limpia entre apps y juegos:** `vrlizate_apps` maneja el contenedor general `.vrlz`/`.vrlw`; `vrlizate_games` añade contratos propios de juegos (`VrlzGamePackage`, `VrArcadeCabinetSpec`, `VrGameSaveStore`, `VrHomeHoldExitPolicy` y el runtime web aislado).
- **Carga idéntica desde 3 orígenes (`VrlzGameSourceLoader`):** valida y ejecuta el mismo paquete desde `AssetBundle`, carpeta local (`VrlzDirectoryStore`) o nube HTTPS (`VrlzWebCatalogLoader`) con verificación SHA-256.
- **Guardado transaccional a prueba de corrupción (`VrGameSaveStore`):** copias defensivas de `stateBytes` y restauración atómica en mapa temporal (un JSON truncado o corrupto lanza `FormatException` sin borrar jamás las partidas previas).
- **Juegos web HTML5/JS/WASM aislados (`vrlizate_games_web_runtime.dart`):** servidor loopback por juego con token efímero, CSP estricta, bloqueo de Service/Shared Workers, aislamiento de `IndexedDB` por editor y puente directo de gamepad/mando VR.

---

## Instalación

```yaml
dependencies:
  vrlizate_games: ^1.0.0
```

---

## Historias por objetivos

Usa `VrStory` para describir un episodio y `VrStoryProgress` para avanzar en el orden de los objetivos. El texto se puede traducir sin cambiar los identificadores. La partida se guarda con `VrGameSaveStore`, que también admite los demás juegos del SDK.

```dart
import 'package:vrlizate_games/vrlizate_games.dart';

VrStoryProgress openEpisode(
  VrGameSaveStore store,
  String profileKey,
  void Function(String snapshot) enqueueSave,
) {
  final story = VrStory(
    id: 'signal',
    title: 'La señal',
    objectives: {
      'align': 'Orienta la antena hacia la isla.',
      'reply': 'Contesta con las tres luces.',
    },
    ending: 'El barco ha recibido la señal.',
  );
  return VrStoryProgress(
    story: story,
    store: store,
    scope: profileKey,
    onSaved: () => enqueueSave(store.toJsonString()),
  );
}
```

1. Restaura el almacén con `restoreFromJsonString` antes de abrir el episodio. Mantén una sesión por perfil e historia y muestra `progress.message` para conocer la siguiente acción o el final.
2. Convierte los botones, gestos o toques en acciones de juego. Cuando la simulación confirme el objetivo, llama una sola vez a `progress.advance('align')`. Un evento repetido o adelantado devuelve `false`. La actualización ocurre fuera del pintado estereoscópico.
3. Tras `progress.advance('reply')`, comprueba `progress.completed`. Si el modo incluye una contrarreloj, llama a `progress.recordTime(milliseconds)` solo al finalizar una partida válida. Gana el menor tiempo positivo.
4. Escribe los snapshots en orden y espera la última escritura al cerrar. El SDK gestiona el estado de la historia en memoria. El host elige el almacenamiento, la identidad y el momento de entrega de las recompensas.

Los identificadores y la clave de perfil admiten hasta 64 caracteres alfanuméricos ASCII, guiones, puntos y guiones bajos. Usa una clave de perfil opaca y estable. Se pueden añadir objetivos al final de una secuencia existente. Si cambias su significado u orden, utiliza otro ID de historia. Una partida sin objetivos reconocibles comienza desde el principio. Los archivos de mundo y sus versiones no cambian.

## Ejemplos de implementación

Consulta los 3 escenarios verificables en [example/vrlizate_games_example.dart](example/vrlizate_games_example.dart).

### 1. Guardar récords y *save-states* con protección transaccional (`VrGameSaveStore`)

```dart
import 'dart:typed_data';
import 'package:vrlizate_games/vrlizate_games.dart';

final store = VrGameSaveStore();
store.recordHighScore(
  'org.vrlizate.hexgl',
  14800,
  updatedAtIso: '2026-12-17T12:00:00Z',
);

store.saveEntry(
  VrGameSaveEntry(
    gameId: 'org.vrlizate.hexgl',
    slotIndex: 1,
    highScore: 14800,
    stateBytes: Uint8List.fromList([0x56, 0x52, 0x01, 0x2A]),
    updatedAtIso: '2026-12-17T12:05:00Z',
  ),
);
final restored = store.loadEntry('org.vrlizate.hexgl', slotIndex: 1);
```

### 2. Definir un gabinete arcade 3D para exhibir juegos en una sala VR

```dart
const cabinet = VrArcadeCabinetSpec(
  gameId: 'org.vrlizate.pulse_survivors',
  style: VrArcadeCabinetStyle.classicUpright,
  widthMeters: 0.72,
  heightMeters: 1.75,
  depthMeters: 0.68,
  screenTiltDegrees: 18.0,
);
assert(cabinet.isValid);
```

### 3. Evitar salidas accidentales con `VrHomeHoldExitPolicy`

```dart
// Requiere sostener el botón Home/B por 2.5 s para salir de una partida intensa
final exitPolicy = VrHomeHoldExitPolicy(requiredHoldMs: 2500);
```

---

## API principal

| Clase | Función principal |
| --- | --- |
| `VrlzGamePackage` & `VrlzGameKind` | Modelo unificado para paquetes `nes`, `retro2d` y `webgame`. |
| `VrlzGameSourceLoader` | Carga idéntica y validada por SHA-256 desde assets, disco local o catálogo HTTPS. |
| `VrGameSaveStore` & `VrGameSaveEntry` | Almacén de high scores y estados binarios (≤ 1 MiB/ranura, 2 048 entradas) con restauración atómica. |
| `VrArcadeCabinetSpec` & `VrArcadeCabinetStyle` | Especificación métrica y marquesina para gabinetes arcade dentro de salas 3D. |
| `VrHomeHoldExitPolicy` | Temporizador de pulsación sostenida para regresar a Home sin interrumpir partidas. |
| `VrWebGameController` (`vrlizate_games_web_runtime.dart`) | Controlador de sandbox loopback, puente de controles y ciclo de vida para `vrlizate.webgame.v1`. |

---

## Garantías de aislamiento en juegos web (`vrlizate.webgame.v1` beta)

- **Catálogos curados del host:** validado para catálogos confiados donde el host inyecta `catalogOrigin` y `allowedNetworkOrigins` (recomendado `const <Uri>{}` cerrado por defecto).
- **Aislamiento de origen por editor (`VrWebGameOriginStore.portForManifest`):** deriva criptográficamente el puerto loopback desde `(publisherOrigin, manifest.id)` para separar `IndexedDB` / `localStorage` entre editores mientras conserva el progreso en actualizaciones del mismo autor.
- **Defensa en profundidad contra Workers:** servidor loopback con token efímero + cabecera `Host` estricta (`403` ante `Service-Worker`/`SharedWorker`), CSP `worker-src 'none'` (o `blob:` opt-in, nunca `'self'`) y neutralización DOM en `AT_DOCUMENT_START`.
- **Nota de proyección actual:** la captura actual vía WebView JPEG a ~15 Hz es un prototipo de integración; no equivale a los FPS nativos del juego ni del visor y requiere medición térmica/latencia en teléfono físico.

---

## Verificación

```sh
flutter analyze
flutter test
```

## Licencia

Apache License 2.0 — consulta [LICENSE](LICENSE).
