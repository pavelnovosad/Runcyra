import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('document')
external JSObject get _document;

/// Adjusts the `<model-viewer>` camera orbit in-place on Flutter Web without
/// remounting the element or reloading the `.glb` asset.
bool adjustWebModelViewerOrbit({
  required String elementId,
  required String cameraOrbit,
  String? cameraTarget,
}) {
  try {
    JSObject? viewer = _document
        .callMethod<JSAny?>('getElementById'.toJS, elementId.toJS)
        ?.letAsObject();

    if (viewer == null) {
      final hostList = _document.callMethod<JSObject?>(
        'querySelectorAll'.toJS,
        'flt-platform-view'.toJS,
      );
      final length =
          (hostList?.getProperty<JSNumber?>('length'.toJS)?.toDartInt) ?? 0;
      for (var i = 0; i < length && viewer == null; i++) {
        final host = hostList
            ?.callMethod<JSAny?>('item'.toJS, i.toJS)
            ?.letAsObject();
        final shadowRoot = host?.getProperty<JSObject?>('shadowRoot'.toJS);
        if (shadowRoot != null) {
          viewer =
              shadowRoot
                  .callMethod<JSAny?>('getElementById'.toJS, elementId.toJS)
                  ?.letAsObject() ??
              shadowRoot
                  .callMethod<JSAny?>('querySelector'.toJS, 'model-viewer'.toJS)
                  ?.letAsObject();
        }
      }
    }

    viewer ??= _document
        .callMethod<JSAny?>('querySelector'.toJS, 'model-viewer'.toJS)
        ?.letAsObject();

    if (viewer == null) return false;

    viewer.setProperty('cameraOrbit'.toJS, cameraOrbit.toJS);
    if (cameraTarget != null) {
      viewer.setProperty('cameraTarget'.toJS, cameraTarget.toJS);
    }
    return true;
  } catch (_) {
    return false;
  }
}

extension _JSAnyObjectX on JSAny {
  JSObject? letAsObject() => isA<JSObject>() ? this as JSObject : null;
}
