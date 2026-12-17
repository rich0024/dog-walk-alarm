#!/usr/bin/env bash
# Builds the browser preview of the app into build/web_preview: the app runs
# inside a phone frame with a "Turn phone sideways" button. Alarms only ring
# while the page is open. Needs ffmpeg.
set -euo pipefail
cd "$(dirname "$0")/.."
out=build/web_preview

flutter build web --release --no-web-resources-cdn
rm -rf "$out" && cp -r build/web "$out"
cd "$out"

# Keep only what the preview loads, in file types any static host serves.
rm -rf canvaskit/*.symbols canvaskit/*/*.symbols canvaskit/skwasm* canvaskit/wimp* \
  canvaskit/webparagraph flutter.js.map flutter_service_worker.js manifest.json icons \
  .last_build_id assets/AssetManifest.bin assets/NOTICES assets/shaders \
  assets/packages/material_ui/shaders
find assets -name '*.caf' -delete
# Sounds as .mp3 (see lib/audio_ext.dart).
find assets -name '*.m4a' | while read -r f; do
  ffmpeg -nostdin -y -loglevel error -i "$f" -b:a 128k "${f%.m4a}.mp3" && rm "$f"
done

# Load the app into the phone frame, without the service worker.
python3 - <<'PY'
s = open('flutter_bootstrap.js').read()
s = s[:s.index('_flutter.loader.load({')] + '''_flutter.loader.load({
  onEntrypointLoaded: async (engine) => {
    const app = await engine.initializeEngine({ hostElement: document.getElementById('phone') });
    await app.runApp();
  },
});
'''
open('flutter_bootstrap.js', 'w').write(s)
PY
cp ../../tool/web_preview_index.html index.html
echo "Preview ready in $out"
