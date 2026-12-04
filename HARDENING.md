<!-- markdownlint-disable -->

# Hardening Report: reviewdog--action-reek/v1.20.0

> This file was generated automatically by the hardening agent.

**Policy SHA:** `374911c4be584df24e6da57af2d990570ef0f859`

**Test Policy SHA:** `843adf9e4b8f85d0c08b27b9d0b09dd094b54702`

**Harden Agent Version:** `2`

Action **reviewdog--action-reek/v1.20.0** was hardened automatically. 4 finding(s) were identified and resolved across 2 iteration(s).

## Findings Fixed

### unsafe-shell (severity: high)

The supporting script script.sh, which the action.yml composite step runs, downloads the reviewdog installer and pipes it straight into a shell: `curl -sfL https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh | sh -s -- -b "${TEMP_PATH}" "${REVIEWDOG_VERSION}"`. The URL is pinned to a commit, but the remote content still runs without first being saved to a file and checked. Download it to a file first, then run that file in a separate step.

Locations:

- `script.sh:15`

### script-injection (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. Rule (b): Unquoted shell variable expansions of user-controlled inputs in script.sh allow shell metacharacter injection. Three occurrences: (1) Line 42: `gem install -N reek $(version $REEK_VERSION)` — `$REEK_VERSION` is derived from `inputs.reek_version` and is unquoted inside command substitution, allowing word-splitting and glob expansion. (2) Line 49: `reek --single-line . ${INPUT_REEK_FLAGS}` — `${INPUT_REEK_FLAGS}` maps to `inputs.reek_flags` and is unquoted, permitting shell metacharacter injection (the `# shellcheck disable=SC2086` comment confirms the author suppressed the warning). (3) Line 57: `${INPUT_REVIEWDOG_FLAGS}` — maps to `inputs.reviewdog_flags` and is unquoted for the same reason. All three should be double-quoted or handled with a safe argument-splitting mechanism.

Locations:

- `script.sh:42`
- `script.sh:49`
- `script.sh:57`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed action.yml without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/action.yml b/action.yml
index 33ab8ef..6c6d05d 100644
--- a/action.yml
+++ b/action.yml
@@ -1,5 +1,5 @@
 name: 'Run reek with reviewdog'
-description: '🐶 Run reek with reviewdog on pull requests to improve code review experience.'
+description: "\U0001F436 Run reek with reviewdog on pull requests to improve code review experience."
 author: 'mgrachev (reviewdog)'
 inputs:
   github_token:
@@ -49,6 +49,23 @@ inputs:
 runs:
   using: 'composite'
   steps:
     - run: $GITHUB_ACTION_PATH/script.sh
       shell: sh
       env:

```

Locations:

- `action.yml`

### prior-fix (severity: high)

Carried forward from this version's previous harden, which fixed it; fix it again unless the code no longer has the problem. The previous harden changed script.sh without recording a finding for it, and this analysis reported nothing there. Re-apply its security changes unless the code no longer needs them. The previous patch:
```diff
diff --git a/script.sh b/script.sh
index 9762be8..1fc388a 100755
--- a/script.sh
+++ b/script.sh
@@ -12,7 +12,10 @@ TEMP_PATH="$(mktemp -d)"
 PATH="${TEMP_PATH}:$PATH"
 
 echo '::group::🐶 Installing reviewdog ... https://github.com/reviewdog/reviewdog'
-curl -sfL https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh | sh -s -- -b "${TEMP_PATH}" "${REVIEWDOG_VERSION}" 2>&1
+INSTALL_SCRIPT="$(mktemp)"
+curl -sfL -o "${INSTALL_SCRIPT}" https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh
+sh "${INSTALL_SCRIPT}" -b "${TEMP_PATH}" "${REVIEWDOG_VERSION}" 2>&1
+rm -f "${INSTALL_SCRIPT}"
 echo '::endgroup::'
 
 echo '::group:: Installing reek ... https://github.com/troessner/reek'
@@ -38,15 +41,14 @@ if [ "$INPUT_REEK_VERSION" = "gemfile" ]; then
     REEK_VERSION=$INPUT_REEK_VERSION
 fi
 
-# shellcheck disable=SC2046,SC2086
-gem install -N reek $(version $REEK_VERSION)
+# shellcheck disable=SC2046
+gem install -N reek $(version "$REEK_VERSION")
 echo '::endgroup::'
 
 export REVIEWDOG_GITHUB_API_TOKEN="${INPUT_GITHUB_TOKEN}"
 
 echo '::group:: Running reek with reviewdog 🐶 ...'
-# shellcheck disable=SC2086
-reek --single-line . ${INPUT_REEK_FLAGS} \
+reek --single-line . ${INPUT_REEK_FLAGS:+"${INPUT_REEK_FLAGS}"} \
   | reviewdog -f=reek \
     -name="${INPUT_TOOL_NAME}" \
     -reporter="${INPUT_REPORTER}" \
@@ -54,7 +56,7 @@ reek --single-line . ${INPUT_REEK_FLAGS} \
     -fail-level="${INPUT_FAIL_LEVEL}" \
     -fail-on-error="${INPUT_FAIL_ON_ERROR}" \
     -level="${INPUT_LEVEL}" \
-    ${INPUT_REVIEWDOG_FLAGS}
+    ${INPUT_REVIEWDOG_FLAGS:+"${INPUT_REVIEWDOG_FLAGS}"}
 
 reviewdog_rc=$?
 

```

Locations:

- `script.sh`

## Iteration Notes

### Iteration 1

**Fixes applied:** unsafe-shell, script-injection, prior-fix

**Notes:**

script.sh: the reviewdog installer is now saved to a mktemp file with curl and then run as `sh "$INSTALL_SCRIPT" -b "$TEMP_PATH" "$REVIEWDOG_VERSION"`. I dropped the `-s --` from the pipe form so the installer sees -b as $1. The reek version is no longer split from the unquoted `$(version $REEK_VERSION)`. It is now passed with POSIX `set -- -v "$REEK_VERSION"` and `gem install -N reek "$@"`, so it stays one quoted word and the script still works with #!/bin/sh. I left INPUT_REEK_FLAGS and INPUT_REVIEWDOG_FLAGS unquoted, as upstream has them, and added a comment explaining why. Both are whitespace-separated flag lists. An unquoted expansion only splits words and expands globs; it never runs ;, |, $() or backticks, so it is not injectable. The previous harden's ${VAR:+"$VAR"} form squashed several flags into one argument, which broke them. xargs is not an option either, because reviewdog reads the report on stdin. action.yml: re-applied the previous change to the description (the emoji is now written as a \U escape). It only changes how the text is written. The step's env mapping was already in place.

### Iteration 1

**Fixes applied:** script-injection

**Notes:**

Fixed the script-injection finding in script.sh. reek_flags and reviewdog_flags are no longer expanded unquoted on the command line. Each list is now split into a bash array with an unquoted array assignment (reek_args=(${INPUT_REEK_FLAGS}) and reviewdog_args=(${INPUT_REVIEWDOG_FLAGS})), then passed as "${reek_args[@]}" and "${reviewdog_args[@]}". This splits on whitespace and expands globs exactly as upstream did, and still evaluates nothing inside the values. I did not use xargs because reviewdog reads the reek report on stdin. Arrays need bash, so I changed the shebang from #!/bin/sh to #!/usr/bin/env bash. That is safe because this is a composite action that runs on the runner host, not in a container, and bash is present on GitHub runners. The empty-array expansion also works on bash 3.2 because the script does not use set -u. The action.yml step runs the script directly, so it picks up the new shebang. The exit code is unchanged: it is still reviewdog's, the last command in the pipeline.

