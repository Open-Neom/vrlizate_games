import 'package:vrlizate_games/vrlizate_games.dart';

/// Minimal example configuring the accidental-exit hold policy for VR games.
VrHomeHoldExitPolicy buildExitPolicy() {
  return VrHomeHoldExitPolicy(requiredHoldMs: 3500);
}

void main() {
  final policy = buildExitPolicy();
  assert(!policy.isHolding && policy.requiredHoldMs == 3500);
}
