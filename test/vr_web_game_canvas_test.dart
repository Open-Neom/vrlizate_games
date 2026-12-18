@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:flutter_test/flutter_test.dart';
import 'package:vrlizate_games/src/web/vr_web_game_bridge.dart';
import 'package:vrlizate_games/src/web/vr_web_game_canvas.dart';

@JS('eval')
external JSAny? _eval(String code);

void main() {
  test('headless viewport uses game dimensions rather than the phone size', () {
    final result =
        _eval('''
      (() => {
        const window = {
          innerWidth:720, innerHeight:960, devicePixelRatio:2.8125,
          visualViewport:{width:720,height:384}
        };
        $vrGameViewportScript
        return [window.visualViewport.width,window.visualViewport.height,
                window.devicePixelRatio].join('x');
      })()
    ''')
            as JSString;
    expect(result.toDart, '720x960x1');
  });

  test('the pointer and the game use the same CSS pixel coordinates', () {
    // Keep the host script (event listeners and gamepad) out of the runner.
    final result =
        _eval('''
      (() => {
        const frame = document.createElement('iframe');
        frame.width = 640;
        frame.height = 480;
        document.body.appendChild(frame);
        try {
          const w = frame.contentWindow;
          w.postMessage = () => {};
          w.document.body.style.margin = '0';
          const game = w.document.createElement('flutter-view');
          game.style.cssText = 'display:block;width:100vw;height:100vh';
          w.document.body.appendChild(game);
          w.eval(`$vrGameViewportScript
            ${vrWebGameBridgeScript(const {}, 'pointer')}`);
          const seen = [];
          for (const name of ['pointermove','pointerdown','pointerup','click']) {
            game.addEventListener(name, e => seen.push(e.view === w &&
              Math.abs(e.offsetX - 240) < 0.5 && Math.abs(e.offsetY - 120) < 0.5
              ? e.type : 'offset error'));
          }
          const input = w.__vrlizateHost.input;
          input({buttons:{}});
          for (const pointerClick of [true,false]) {
            input({buttons:{},pointerX:0.375,pointerY:0.25,pointerClick});
          }
          return seen.join(',');
        } finally { frame.remove(); }
      })()
    ''')
            as JSString;
    expect(
      result.toDart,
      'pointermove,pointerdown,pointermove,pointerup,click',
    );
  });

  for (final flutter in [true, false]) {
    test(
      'captures ${flutter ? 'Flutter' : 'DOM'} canvas and skips empty stages',
      () {
        // Use a private document so the test runner canvas cannot be captured.
        final result =
            _eval('''
        (() => {
          const document = globalThis.document.implementation.createHTMLDocument();
          const window = {};
          const innerWidth = 640, innerHeight = 480;
          const capture = () => ${vrGameCanvasScript(320, 240)};
          if (capture() !== null) return 'missing root';
          const host = document.createElement('${flutter ? 'flt-glass-pane' : 'div'}');
          host.id = 'game';
          document.body.append(host);
          const root = ${flutter ? 'host.attachShadow({mode:"open"})' : 'host'};
          if (capture() !== null) return 'empty stage';
          const layer = document.createElement('canvas');
          layer.width = 640;
          layer.height = 480;
          layer.getBoundingClientRect = () => ({x:0,y:0,width:640,height:480});
          layer.checkVisibility = () => true;
          const ctx = layer.getContext('2d');
          ctx.fillStyle = 'red';
          ctx.fillRect(0,0,640,480);
          root.append(layer);
          if (!capture()?.startsWith('/9j/')) return 'bad JPEG';
          const out = window.__vrFrame;
          if (out.width !== 320 || out.height !== 240) return 'wrong size';
          const pixel = out.getContext('2d').getImageData(319,239,1,1).data;
          if (pixel[0] !== 255 || pixel[1] !== 0) return 'clipped';
          layer.checkVisibility = () => false;
          return capture() === null ? 'ok' : 'stale frame';
        })()
      ''')
                as JSString;
        expect(result.toDart, 'ok');
      },
    );
  }
}
