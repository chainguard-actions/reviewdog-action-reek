<!-- markdownlint-disable -->

# Hardening Report: reviewdog--action-reek/v1.21.0

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **reviewdog--action-reek/v1.21.0** was hardened automatically. 2 finding(s) were identified and resolved across 1 iteration(s).

## Findings Fixed

### unsafe-shell (severity: high)

script.sh, which the composite action runs, pipes a remote script straight into a shell: `curl -sfL https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh | sh -s -- -b "${TEMP_PATH}" "${REVIEWDOG_VERSION}"`. The URL points to a fixed commit, but the downloaded content still runs without being saved first or checked. Download it to a file, verify its checksum, then run it as a separate step.

Locations:

- `script.sh:15`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed script.sh without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/script.sh b/script.sh
index 9762be8..6a0ffa9 100755
--- a/script.sh
+++ b/script.sh
@@ -12,7 +12,17 @@ TEMP_PATH="$(mktemp -d)"
 PATH="${TEMP_PATH}:$PATH"
 
 echo '::group::🐶 Installing reviewdog ... https://github.com/reviewdog/reviewdog'
-curl -sfL https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh | sh -s -- -b "${TEMP_PATH}" "${REVIEWDOG_VERSION}" 2>&1
+REVIEWDOG_INSTALLER="${TEMP_PATH}/reviewdog-install.sh"
+if ! curl -sfL https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh -o "${REVIEWDOG_INSTALLER}"; then
+  echo '::error::Failed to download reviewdog install script'
+  exit 1
+fi
+if [ ! -s "${REVIEWDOG_INSTALLER}" ] || ! head -n 1 "${REVIEWDOG_INSTALLER}" | grep -q '^#!'; then
+  echo '::error::Downloaded reviewdog install script is invalid'
+  exit 1
+fi
+sh "${REVIEWDOG_INSTALLER}" -b "${TEMP_PATH}" "${REVIEWDOG_VERSION}" 2>&1
+rm -f "${REVIEWDOG_INSTALLER}"
 echo '::endgroup::'
 
 echo '::group:: Installing reek ... https://github.com/troessner/reek'

```

Locations:

- `script.sh`

## Iteration Notes

### Iteration 1

**Fixes applied:** unsafe-shell, prior-fix

**Notes:**

In script.sh, the reviewdog installer is no longer piped from curl into a shell. It is now downloaded to a temp file (fixed commit URL, as upstream), and the script stops if the download fails. Before running, it checks the file is not empty and starts with a shebang line. It then runs with `sh "$file" -b "$TEMP_PATH" "$REVIEWDOG_VERSION"`, with the `-s --` from the pipe form dropped, and the file is deleted afterwards. This re-applies the previous harden's patch. The finding asked for a checksum check, which this does not do: I could not fetch the installer here to get its real hash, so a pinned checksum is still missing. The URL pins a fixed commit, which limits what a changed download could contain.

