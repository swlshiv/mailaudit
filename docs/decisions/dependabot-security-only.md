# Dependabot opens security fixes only, as in claude-settings

Owner, 2026-12-06 13:02 CST, waiting-page item 170 (answer "none of these", note "you should jsut follow what claude-settings does"): mailaudit follows claude-settings' Dependabot setting. Claude-settings' own ruling is `dependabot-security-only` (owner, 2026-10-16): security updates only.

- `.github/dependabot.yml` allows no version update pull request for GitHub Actions (`open-pull-requests-limit: 0`), so only a security fix opens a PR. The form is this repo's own: a byte copy of claude-settings' file counts as a copied file in the compliance check.
- Dependabot alerts and security updates stay on in the repo settings.
- PR 447 (zizmor-action 0.8.1 to 0.9.2) was a version update, so it was closed under this record.

**Holds while:** claude-settings' `.github/dependabot.yml` still lets no version update open a pull request.

**No check:** no test reads `.github/dependabot.yml`; the file itself sets `open-pull-requests-limit: 0`.

Kind: process

Home: .github/dependabot.yml
