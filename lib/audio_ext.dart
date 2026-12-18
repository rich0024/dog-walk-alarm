import 'package:flutter/foundation.dart';

/// File extension of in-app sounds. Phones use the bundled .m4a files; the
/// browser preview (tool/build_web_preview.sh) ships .mp3 copies instead,
/// because its host can't serve .m4a.
const String audioExt = kIsWeb ? 'mp3' : 'm4a';
