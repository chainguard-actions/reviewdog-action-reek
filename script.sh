#!/usr/bin/env bash

cd "${GITHUB_WORKSPACE}/${INPUT_WORKDIR}" || exit

TEMP_PATH="$(mktemp -d)"
PATH="${TEMP_PATH}:$PATH"

echo '::group::🐶 Installing reviewdog ... https://github.com/reviewdog/reviewdog'
INSTALL_SCRIPT="$(mktemp)"
curl -sfL -o "${INSTALL_SCRIPT}" https://raw.githubusercontent.com/reviewdog/reviewdog/fd59714416d6d9a1c0692d872e38e7f8448df4fc/install.sh
sh "${INSTALL_SCRIPT}" -b "${TEMP_PATH}" "${REVIEWDOG_VERSION}" 2>&1
rm -f "${INSTALL_SCRIPT}"
echo '::endgroup::'

echo '::group:: Installing reek ... https://github.com/troessner/reek'
# if 'gemfile' reek version selected
if [ "$INPUT_REEK_VERSION" = "gemfile" ]; then
  # if Gemfile.lock is here
  if [ -f 'Gemfile.lock' ]; then
    # grep for reek version
    REEK_GEMFILE_VERSION=$(grep -oP '^\s{4}reek\s\(\K.*(?=\))' Gemfile.lock)

    # if reek version found, then pass it to the gem install
    # left it empty otherwise, so no version will be passed
    if [ -n "$REEK_GEMFILE_VERSION" ]; then
      REEK_VERSION=$REEK_GEMFILE_VERSION
      else
        printf "Cannot get the reek's version from Gemfile.lock. The latest version will be installed."
    fi
    else
      printf 'Gemfile.lock not found. The latest version will be installed.'
  fi
  else
    # set desired reek version
    REEK_VERSION=$INPUT_REEK_VERSION
fi

set --
if [ -n "$REEK_VERSION" ]; then
  set -- -v "$REEK_VERSION"
fi
gem install -N reek "$@"
echo '::endgroup::'

export REVIEWDOG_GITHUB_API_TOKEN="${INPUT_GITHUB_TOKEN}"

echo '::group:: Running reek with reviewdog 🐶 ...'
# reek_flags / reviewdog_flags are whitespace-separated flag lists. Split them
# into arrays with an unquoted array assignment: same word splitting and
# globbing as upstream's unquoted expansion, nothing evaluated. reviewdog reads
# the report on stdin, so the flags must not be routed through xargs.
# shellcheck disable=SC2206
reek_args=(${INPUT_REEK_FLAGS})
# shellcheck disable=SC2206
reviewdog_args=(${INPUT_REVIEWDOG_FLAGS})

reek --single-line . "${reek_args[@]}" \
  | reviewdog -f=reek \
    -name="${INPUT_TOOL_NAME}" \
    -reporter="${INPUT_REPORTER}" \
    -filter-mode="${INPUT_FILTER_MODE}" \
    -fail-level="${INPUT_FAIL_LEVEL}" \
    -fail-on-error="${INPUT_FAIL_ON_ERROR}" \
    -level="${INPUT_LEVEL}" \
    "${reviewdog_args[@]}"

reviewdog_rc=$?

echo '::endgroup::'

exit $reviewdog_rc
