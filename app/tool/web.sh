# Builds the website, also on a machine without Flutter such as Vercel's. Usage: sh app/tool/web.sh
set -e
cd "$(dirname "$0")/.."
if grep -q CONTACT_EMAIL web/*.html; then
  echo "Put the public contact email in web/privacy.html and web/delete-account.html first, in place of CONTACT_EMAIL." >&2
  exit 1
fi
if ! command -v flutter > /dev/null; then
  git clone -q --depth 1 -b 3.50.4 https://github.com/flutter/flutter.git /tmp/flutter
  export PATH=/tmp/flutter/bin:$PATH
fi
flutter pub get --enforce-lockfile
flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run
rm -f build/web/canvaskit/*.symbols build/web/canvaskit/*/*.symbols
