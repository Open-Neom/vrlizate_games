import 'package:flutter/foundation.dart';
import 'package:vrlizate_games/vrlizate_games.dart';

/// Escenario 1: Persistencia transaccional de récords y partidas (`VrGameSaveStore`)
/// con copia defensiva de bytes y exportación/restauración atómica JSON.
void scenarioTransactionalGameSaves() {
  final store = VrGameSaveStore();

  final saved = store.recordHighScore(
    'org.vrlizate.hexgl',
    14800,
    slotIndex: 0,
    updatedAtIso: '2026-12-17T12:00:00Z',
  );
  // Guardar estado binario en la ranura 1 con copia defensiva automática.
  final originalBytes = Uint8List.fromList([0x56, 0x52, 0x01, 0x2A]);
  store.saveEntry(
    VrGameSaveEntry(
      gameId: 'org.vrlizate.hexgl',
      slotIndex: 1,
      highScore: 14800,
      stateBytes: originalBytes,
      updatedAtIso: '2026-12-17T12:05:00Z',
    ),
  );
  // Mutar el arreglo original jamás altera la partida guardada en memoria.
  originalBytes[0] = 0x00;

  final loaded = store.loadEntry('org.vrlizate.hexgl', slotIndex: 1);
  assert(saved.highScore == 14800);
  assert(loaded != null && loaded.stateBytes.first == 0x56);
  debugPrint(
    '[1] Partida guardada: ${loaded!.gameId} | highScore=${loaded.highScore} | '
    'header=0x${loaded.stateBytes.first.toRadixString(16)}',
  );
}

/// Escenario 2: Configurar un gabinete Arcade 3D para exhibir un juego `.vrlz` en sala VR.
void scenarioArcadeCabinet3D() {
  const cabinet = VrArcadeCabinetSpec(
    gameId: 'org.vrlizate.pulse_survivors',
    style: VrArcadeCabinetStyle.classicUpright,
    widthMeters: 0.72,
    heightMeters: 1.75,
    depthMeters: 0.68,
    screenTiltDegrees: 18.0,
  );

  assert(cabinet.isValid);
  debugPrint(
    '[2] Gabinete Arcade 3D listo para "${cabinet.gameId}" '
    '(${cabinet.widthMeters}×${cabinet.heightMeters} m, estilo=${cabinet.style.name})',
  );
}

/// Escenario 3: Política de salida segura por pulsación sostenida (`VrHomeHoldExitPolicy`)
/// para evitar abandonar una partida por tocar el botón Home por accidente.
void scenarioAccidentalExitHoldPolicy() {
  final exitPolicy = VrHomeHoldExitPolicy(requiredHoldMs: 2500);
  assert(!exitPolicy.isHolding && exitPolicy.requiredHoldMs == 2500);
  debugPrint(
    '[3] Política de salida segura activa: mantener ${exitPolicy.requiredHoldMs} ms para volver a Home',
  );
}

void main() {
  scenarioTransactionalGameSaves();
  scenarioArcadeCabinet3D();
  scenarioAccidentalExitHoldPolicy();
}
