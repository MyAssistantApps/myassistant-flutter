#!/usr/bin/env bash
# Send an APK to one Firebase App Distribution group (CI only).
#
#   tool/app_distribute.sh <apk> <group-alias> "<Group name>" <notes-file>
#
#   development push → testers   (tester-build.yml)
#   production push  → users     (in-app-update.yml)
#
# Needs GOOGLE_APPLICATION_CREDENTIALS pointing at the service-account JSON
# (repo secret FIREBASE_SERVICE_ACCOUNT, with the Firebase App Distribution
# Admin role). The group is created the first time if it does not exist;
# people are added to it in the Firebase console (App Distribution →
# Testers & Groups).
set -euo pipefail

APK="$1"; ALIAS="$2"; NAME="$3"; NOTES="$4"
APP_ID="${FIREBASE_APP_ID:-1:134941649419:android:1cf295485ff4efbc0af50e}"
FB=(npx --yes firebase-tools@latest)
PROJECT="${APP_ID#*:}"; PROJECT="${PROJECT%%:*}"   # project number

# Create the group once; "already exists" is fine.
if "${FB[@]}" appdistribution:groups:create "$NAME" "$ALIAS" --project "$PROJECT" 2>create.log; then
  echo "created App Distribution group '$ALIAS'"
elif grep -qiE "already exists|ALREADY_EXISTS|409" create.log; then
  echo "group '$ALIAS' already exists"
else
  cat create.log >&2
  echo "::warning::could not create group '$ALIAS' (it may need creating in the Firebase console)"
fi
rm -f create.log

"${FB[@]}" appdistribution:distribute "$APK" \
  --app "$APP_ID" \
  --groups "$ALIAS" \
  --release-notes-file "$NOTES"
echo "✓ sent to the '$ALIAS' group"
