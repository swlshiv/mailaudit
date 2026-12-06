# Dependabot opens security fixes only, as in claude-settings

Owner, 2026-12-06 13:02 CST, waiting-page item 170 (answer "none of these", note "you should jsut follow what claude-settings does"): mailaudit copies claude-settings' Dependabot setting. Claude-settings' own ruling is `dependabot-security-only` (owner, 2026-10-16): security updates only.

- `.github/dependabot.yml` ignores every version update (major, minor, patch) for GitHub Actions, so only a security fix opens a PR.
- Dependabot alerts and security updates stay on in the repo settings.
- PR 447 (zizmor-action 0.8.1 to 0.9.2) was a version update, so it was closed under this record.

**Holds while:** claude-settings' `.github/dependabot.yml` still ignores every version update.

Kind: process

Home: .github/dependabot.yml
