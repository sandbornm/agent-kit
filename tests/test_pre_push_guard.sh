#!/usr/bin/env bash
# Proves the pre-push guard against real `git push` into throwaway repos.
set -euo pipefail
# shellcheck source=tests/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

GOOD=123+sampledev@users.noreply.github.com
BAD=someone-else@example.invalid

# A bare "remote" and a working clone with the guard installed as its pre-push hook.
# The remote URL is a local path; the config below maps it to the sampledev identity.
setup() {
  git init -q --bare -b main "$TMP/remote.git"
  git init -q -b main "$TMP/work"
  cd "$TMP/work"
  git config user.name Tester
  git config user.email "$GOOD"
  git remote add origin "$TMP/remote.git"
  ln -s "$ROOT/bin/pre-push-guard" .git/hooks/pre-push
  cat >"$TMP/identities.conf" <<CONF
identity sampledev *sampledev@users.noreply.github.com
remote */remote sampledev
CONF
  export AGENTKIT_IDENTITY_CONF=$TMP/identities.conf
}
commit() { # <file> [content]
  printf '%s\n' "${2:-$1}" >"$1"
  git add "$1"
  git commit -q -m "add $1"
}
remote_head() { git --git-dir="$TMP/remote.git" rev-parse --verify -q "refs/heads/$1" || echo none; }

test_clean_push_is_allowed() {
  setup
  commit a.txt
  capture git push origin main
  assert_eq 0 "$status" "exit status ($out)"
  assert_eq "$(git rev-parse main)" "$(remote_head main)" "remote main"
}

test_wrong_author_is_blocked() {
  setup
  commit a.txt
  git push -q origin main
  git -c user.email="$BAD" commit -q --allow-empty -m "wrong author"
  capture git push origin main
  assert_eq 1 "$status" "exit status"
  assert_contains "$out" "author is not an allowed identity" "message"
  assert_eq "$(git rev-parse main~1)" "$(remote_head main)" "remote main unchanged"
}

test_wrong_committer_is_blocked() {
  setup
  commit a.txt
  git push -q origin main
  GIT_COMMITTER_EMAIL=$BAD git commit -q --allow-empty -m "wrong committer"
  capture git push origin main
  assert_eq 1 "$status" "exit status"
  assert_contains "$out" "committer is not an allowed identity" "message"
}

test_wrong_identity_on_a_new_branch_is_blocked() {
  setup
  commit a.txt
  git push -q origin main
  git checkout -q -b feature
  git -c user.email="$BAD" commit -q --allow-empty -m "wrong author"
  capture git push origin feature
  assert_eq 1 "$status" "exit status"
  assert_eq none "$(remote_head feature)" "feature not pushed"
}

test_remote_with_no_config_line_skips_identity() {
  setup
  printf 'identity sampledev *sampledev@users.noreply.github.com\nremote */elsewhere sampledev\n' >"$TMP/identities.conf"
  git config user.email "$BAD"
  commit a.txt
  capture git push origin main
  assert_eq 0 "$status" "exit status ($out)"
  assert_contains "$out" "no identity rule for remote" "visible warning"
}

test_multiple_allowed_identities_are_accepted() {
  setup
  printf 'identity sampledev *sampledev@users.noreply.github.com\nidentity other *+other@users.noreply.github.com\nremote */remote other sampledev\n' >"$TMP/identities.conf"
  commit a.txt
  git -c user.email=9+other@users.noreply.github.com commit -q --allow-empty -m "second identity"
  capture git push origin main
  assert_eq 0 "$status" "exit status ($out)"
}

test_missing_identity_config_is_blocked() {
  setup
  export AGENTKIT_IDENTITY_CONF=$TMP/does-not-exist.conf
  commit a.txt
  capture git push origin main
  assert_eq 1 "$status" "exit status"
  assert_contains "$out" "identity config not readable" "message"
}

test_planted_secret_is_blocked() {
  setup
  commit a.txt
  git push -q origin main
  commit notes.txt "token = $(fake_secret)"
  capture git push origin main
  assert_eq 1 "$status" "exit status"
  assert_contains "$out" "gitleaks found a possible secret" "message"
  assert_contains "$out" "leaks found: 1" "gitleaks's own finding"
  assert_contains "$out" "github-pat" "gitleaks rule that fired"
  assert_not_contains "$out" "$(fake_secret)" "output (secret must be redacted)"
  assert_eq "$(git rev-parse main~1)" "$(remote_head main)" "remote main unchanged"
}

test_secret_already_on_the_remote_is_not_rescanned() {
  setup
  commit a.txt
  commit notes.txt "token = $(fake_secret)"
  AGENTKIT_SKIP_GITLEAKS=1 git push -q origin main 2>/dev/null
  commit b.txt
  capture git push origin main
  assert_eq 0 "$status" "exit status ($out)"
}

test_missing_gitleaks_fails_closed() {
  setup
  commit a.txt
  export AGENTKIT_GITLEAKS_BIN=gitleaks-that-is-not-installed
  capture git push origin main
  assert_eq 1 "$status" "exit status"
  assert_contains "$out" "gitleaks is not installed" "message"
  assert_eq none "$(remote_head main)" "nothing pushed"
}

test_skip_gitleaks_override_is_explicit_and_loud() {
  setup
  commit a.txt
  export AGENTKIT_GITLEAKS_BIN=gitleaks-that-is-not-installed
  AGENTKIT_SKIP_GITLEAKS=1 capture git push origin main
  assert_eq 0 "$status" "exit status ($out)"
  assert_contains "$out" "not scanning for secrets" "warning"
}

test_force_push_to_main_is_blocked() {
  setup
  commit a.txt
  commit b.txt
  git push -q origin main
  local before
  before=$(remote_head main)
  git reset -q --hard HEAD~1
  commit c.txt
  capture git push --force origin main
  assert_eq 1 "$status" "exit status"
  assert_contains "$out" "force-push to refs/heads/main is blocked" "message"
  assert_eq "$before" "$(remote_head main)" "remote main unchanged"
}

test_force_push_when_remote_tip_is_unknown_is_blocked() {
  setup
  commit a.txt
  git push -q origin main
  git clone -q "$TMP/remote.git" "$TMP/other"
  (
    cd "$TMP/other"
    git config user.name Tester
    git config user.email "$GOOD"
    commit theirs.txt
    git push -q origin main 2>/dev/null
  )
  commit mine.txt
  capture git push --force origin main
  assert_eq 1 "$status" "exit status"
  assert_contains "$out" "fetch first" "message"
}

test_delete_main_is_blocked() {
  setup
  commit a.txt
  git push -q origin main
  capture git push origin :main
  assert_eq 1 "$status" "exit status"
  assert_contains "$out" "deleting refs/heads/main is blocked" "message"
  assert_eq "$(git rev-parse main)" "$(remote_head main)" "remote main still there"
}

test_remote_default_branch_is_protected() {
  setup
  git checkout -q -b trunk
  commit a.txt
  commit b.txt
  git push -q origin trunk
  git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/trunk
  git reset -q --hard HEAD~1
  commit c.txt
  capture git push --force origin trunk
  assert_eq 1 "$status" "exit status"
  assert_contains "$out" "force-push to refs/heads/trunk is blocked" "message"
}

test_force_push_to_a_feature_branch_is_allowed() {
  setup
  commit a.txt
  git push -q origin main
  git checkout -q -b feature
  commit b.txt
  git push -q origin feature
  git reset -q --hard HEAD~1
  commit c.txt
  capture git push --force origin feature
  assert_eq 0 "$status" "exit status ($out)"
  assert_eq "$(git rev-parse feature)" "$(remote_head feature)" "remote feature"
}

test_fast_forward_to_main_is_allowed() {
  setup
  commit a.txt
  git push -q origin main
  commit b.txt
  capture git push origin main
  assert_eq 0 "$status" "exit status ($out)"
}

test_protected_rewrite_override_is_explicit() {
  setup
  commit a.txt
  commit b.txt
  git push -q origin main
  git reset -q --hard HEAD~1
  commit c.txt
  AGENTKIT_ALLOW_PROTECTED_REWRITE=1 capture git push --force origin main
  assert_eq 0 "$status" "exit status ($out)"
  assert_contains "$out" "allowing protected-branch rewrite" "warning"
}

# Drives the hook directly with a chosen push URL and the fictional example config.
# Usage: guard_push <url> <email-of-the-commit>; sets $out and $status.
guard_push() {
  cd "$TMP"
  rm -rf "$TMP/work" "$TMP/remote.git"
  setup
  export AGENTKIT_IDENTITY_CONF=$ROOT/config/identities.example.conf
  export AGENTKIT_SKIP_GITLEAKS=1
  git -c user.email="$2" commit -q --allow-empty -m probe
  local sha
  sha=$(git rev-parse HEAD)
  # shellcheck disable=SC2016 # $1..$3 belong to the inner bash, on purpose
  capture bash -c 'printf "refs/heads/probe %s refs/heads/probe 0000000000000000000000000000000000000000\n" "$1" | "$2/bin/pre-push-guard" origin "$3"' _ "$sha" "$ROOT" "$1"
}

test_example_config_guards_every_spelling_of_a_remote_url() {
  local url
  for url in \
    https://github.com/sampledev/x.git \
    https://someuser:not-a-real-token@github.com/sampledev/x \
    git@github.com:sampledev/x.git \
    ssh://git@github.com/sampledev/x.git \
    ssh://git@ssh.github.com:443/sampledev/x.git \
    ssh://git@SSH.github.com:443/sampledev/x.git \
    ssh://git@github.com:22/sampledev/x.git \
    https://GitHub.com/SampleDev/x.git/ \
    https://github.com/example-team/x.git; do
    guard_push "$url" "$BAD"
    assert_eq 1 "$status" "exit status for $url ($out)"
    assert_contains "$out" "is not an allowed identity" "message for $url"
    assert_not_contains "$out" "not-a-real-token" "output for $url"
  done
}

test_example_config_accepts_both_noreply_forms() {
  guard_push git@github.com:sampledev/x.git 123+sampledev@users.noreply.github.com
  assert_eq 0 "$status" "id+login form ($out)"
  guard_push git@github.com:sampledev/x.git sampledev@users.noreply.github.com
  assert_eq 0 "$status" "bare login form ($out)"
  guard_push https://github.com/example-team/x.git 123+sampledev@users.noreply.github.com
  assert_eq 0 "$status" "example-team repo ($out)"
}

test_example_config_separates_personal_and_team_identities() {
  guard_push git@github.com:sampledev/x.git dev@example.invalid
  assert_eq 0 "$status" "personal repo ($out)"
  guard_push git@github.com:example-team/x.git dev@example.invalid
  assert_eq 0 "$status" "shared repo ($out)"
  guard_push git@github.com:example-team/x.git teammate@work.example.invalid
  assert_eq 0 "$status" "team repo ($out)"
  guard_push git@github.com:sampledev/x.git teammate@work.example.invalid
  assert_eq 1 "$status" "team email on personal repo ($out)"
  assert_not_contains "$out" "teammate@work.example.invalid" "email in log"
  local wrong
  for wrong in dev@outside.invalid dev@dept.example.invalid dev@example.invalid.evil.invalid xdev@example.invalid; do
    guard_push git@github.com:sampledev/x.git "$wrong"
    assert_eq 1 "$status" "personal identity ($out)"
    guard_push git@github.com:example-team/x.git "$wrong"
    assert_eq 1 "$status" "team identity ($out)"
  done
}

test_private_config_is_required_even_if_example_exists() {
  setup
  unset AGENTKIT_IDENTITY_CONF
  commit a.txt
  capture git push origin main
  assert_eq 1 "$status" "missing config"
  assert_contains "$out" "identity config not readable" "message"
  mkdir -p "$HOME/.config/agent-kit"
  cp "$TMP/identities.conf" "$HOME/.config/agent-kit/identities.conf"
  capture git push origin main
  assert_eq 0 "$status" "private config ($out)"
}

test_extra_protection_applies_to_the_matching_remote_only() {
  setup
  export XDG_CONFIG_HOME="$TMP/policy"
  mkdir -p "$XDG_CONFIG_HOME/agent-kit"
  cp "$TMP/identities.conf" "$XDG_CONFIG_HOME/agent-kit/identities.conf"
  printf 'protect */remote stable release\nprotect */elsewhere feature\n' >>"$XDG_CONFIG_HOME/agent-kit/identities.conf"
  unset AGENTKIT_IDENTITY_CONF
  commit a.txt
  git push -q origin main:release main:feature
  capture git push origin :release
  assert_eq 1 "$status" "blocked deletion"
  assert_contains "$out" "deleting refs/heads/release is blocked" "release"
  capture git push origin :feature
  assert_eq 0 "$status" "unrelated remote ($out)"
}

test_extra_protection_uses_exact_branch_case() {
  setup
  printf 'protect */remote release\n' >>"$AGENTKIT_IDENTITY_CONF"
  commit a.txt
  git push -q origin main:RELEASE
  capture git push origin :RELEASE
  assert_eq 0 "$status" "distinct uppercase branch ($out)"
}

test_empty_config_is_rejected() {
  setup
  : >"$AGENTKIT_IDENTITY_CONF"
  commit a.txt
  capture git push origin main
  assert_eq 1 "$status" "empty config"
  assert_contains "$out" "no remote rules" "message"
}

test_example_config_rejects_look_alike_logins() {
  guard_push git@github.com:sampledev/x.git 123+notsampledev@users.noreply.github.com
  assert_eq 1 "$status" "suffix look-alike ($out)"
  guard_push git@github.com:sampledev/x.git 123+sampledev@users.noreply.github.com.evil.invalid
  assert_eq 1 "$status" "domain look-alike ($out)"
  guard_push git@github.com:sampledev/x.git 9ab+sampledev@users.noreply.github.com
  assert_eq 1 "$status" "letters in the GitHub id ($out)"
  guard_push git@github.com:sampledev/x.git 1+x+sampledev@users.noreply.github.com
  assert_eq 1 "$status" "junk between the id and +login ($out)"
  guard_push git@github.com:sampledev/x.git +sampledev@users.noreply.github.com
  assert_eq 1 "$status" "no GitHub id ($out)"
  guard_push git@github.com:sampledev/x.git 7+someone-else@users.noreply.github.com
  assert_eq 1 "$status" "another account's noreply address on a personal repo ($out)"
}

test_example_config_covers_only_personal_and_example_team_repos() {
  guard_push git@github.com:sampledev/x.git "$BAD"
  assert_eq 1 "$status" "personal repo ($out)"
  guard_push git@github.com:example-team/x.git "$BAD"
  assert_eq 1 "$status" "example-team repo ($out)"
  guard_push git@github.com:sampledev-other/x.git "$BAD"
  assert_eq 0 "$status" "look-alike owner is not covered ($out)"
  assert_contains "$out" "no identity rule for remote github.com/sampledev-other/x" "warning"
  guard_push git@github.com:SomeOtherOrg/x.git "$BAD"
  assert_eq 0 "$status" "another org is not covered ($out)"
  assert_contains "$out" "no identity rule for remote github.com/SomeOtherOrg/x" "warning"
}

test_last_config_rule_without_a_trailing_newline_still_applies() {
  setup
  printf 'identity sampledev *sampledev@users.noreply.github.com\nremote */remote sampledev' >"$TMP/identities.conf"
  git -c user.email="$BAD" commit -q --allow-empty -m "wrong author"
  capture git push origin main
  assert_eq 1 "$status" "exit status ($out)"
  assert_contains "$out" "is not an allowed identity" "message"
}

test_extra_slashes_and_git_suffix_still_match() {
  # GitHub merges repeated slashes and treats a trailing .git as case-insensitive.
  # Those spellings must not skip the identity check.
  local url
  for url in \
    https://github.com//sampledev/x.git \
    https://github.com/sampledev//x.git \
    git@github.com:sampledev/x.GIT \
    https://github.com/sampledev/x.Git/; do
    guard_push "$url" "$BAD"
    assert_eq 1 "$status" "exit status for $url ($out)"
    assert_contains "$out" "is not an allowed identity" "message for $url"
  done
  assert_not_contains "$out" "no identity rule" "must not skip identity"
}

test_password_containing_at_is_stripped_and_not_printed() {
  guard_push 'https://user:p@ss@github.com/sampledev/x.git' "$BAD"
  assert_eq 1 "$status" "identity still enforced ($out)"
  assert_contains "$out" "is not an allowed identity" "message"
  assert_not_contains "$out" 'p@ss' "password not printed"
  assert_not_contains "$out" 'ss@github' "password fragment not printed"
  assert_not_contains "$out" 'user:' "userinfo not printed"
}

test_mixed_case_ssh_github_host_normalizes_to_github_com() {
  # A case-sensitive prefix strip would leave SSH.github.com in the path and skip the identity rule.
  guard_push ssh://git@SSH.github.com:443/sampledev/x.git "$BAD"
  assert_eq 1 "$status" "identity still enforced ($out)"
  assert_contains "$out" "is not an allowed identity" "message"
  assert_not_contains "$out" "SSH.github.com" "original host is not printed"
  guard_push ssh://git@SSH.github.com:443/OtherOrg/x.git "$BAD"
  assert_eq 0 "$status" "unmapped remote skips identity ($out)"
  assert_contains "$out" "no identity rule for remote github.com/OtherOrg/x" "normalized host in the warning"
}

test_last_identity_rule_without_a_trailing_newline_still_applies() {
  setup
  # identity is last and has no newline; a matching address must still be accepted.
  printf 'remote */remote sampledev\nidentity sampledev *sampledev@users.noreply.github.com' >"$TMP/identities.conf"
  commit a.txt
  capture git push origin main
  assert_eq 0 "$status" "exit status ($out)"
}

test_relative_config_cannot_select_checkout_policy() {
  setup
  cp "$ROOT/config/identities.example.conf" local.conf
  export AGENTKIT_IDENTITY_CONF=local.conf
  commit a.txt
  capture git push origin main
  assert_eq 1 "$status" "relative config rejected"
  assert_contains "$out" "requires an absolute path" "config location"
}

run_tests
