import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// The browser preview (tool/web_preview_index.html) draws the app in a
/// phone frame; ask the page to turn the frame, as a phone would turn the
/// screen.
void previewOrientation({required bool landscape}) {
  final turn = globalContext['dogWalkOrientation'];
  if (turn.isA<JSFunction>()) {
    (turn as JSFunction).callAsFunction(
      null,
      (landscape ? 'landscape' : 'portrait').toJS,
    );
  }
}
