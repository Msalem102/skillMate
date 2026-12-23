#!/bin/sh
# Export only the project and reproducible inputs. Exclude credentials and local state.
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
file="$(mktemp -d build/export-XXXXXXXX)/SkillMate-source.zip"
zip -qr "$file" .gitignore .metadata analysis_options.yaml pubspec.yaml pubspec.lock README.md RUNNING.md SkillMate.pdf run-demo.sh assets docs lib android ios web test tool server/analysis_options.yaml server/pubspec.yaml server/pubspec.lock server/package.json server/package-lock.json server/bin server/sql server/tool \
 -x 'docs/learning-journal.md' 'docs/backend-priority-queue.md' '*/.DS_Store' '*/.dart_tool/*' '*/.gradle/*' '*/Pods/*' '*/ephemeral/*' '*/.symlinks/*' '*/xcuserdata/*' '*Generated.xcconfig' '*flutter_export_environment.sh' '*/local.properties' '*.iml' '*/GeneratedPluginRegistrant*' '*/build/*' '*.log' '*.keystore' '*.jks'
mv "$file" build/SkillMate-source.zip
rmdir "$(dirname "$file")"
unzip -tq build/SkillMate-source.zip
# A valid ZIP can still omit the instructions or an entry point.
for item in README.md RUNNING.md SkillMate.pdf run-demo.sh lib/main.dart server/bin/demo.dart server/tool/start.mjs server/package-lock.json; do
  unzip -Z1 build/SkillMate-source.zip "$item" >/dev/null
done
