# Security policy

PR Babysitter is local automation that can read GitHub PR data, run Claude Code in a checkout, commit changes, and push to branches it checks out. Treat it like a developer workstation tool, not a hosted bot.

## Trust model

- The tool runs on your Mac under your user account via `launchd` or a foreground `babysitter run`.
- It uses your local `gh` authentication and Claude Code authentication.
- It clones/reuses a working copy under `BABYSITTER_DATA_DIR` and may run configured install, verify, test, and lint commands there.
- It only scans open PRs matching `BABYSITTER_AUTHOR` in `BABYSITTER_REPO`.
- It must never be configured with commands that deploy, reset data, seed production, start long-running services, publish packages, force-push, or run destructive cleanup.

## GitHub token scopes

Use the least-privileged GitHub token or `gh auth login` account that can do the work in the target repository:

- `repo` for private repositories, or `public_repo` for public repositories.
- Permission to read pull requests, checks, labels, and review threads.
- Permission to push to the PR branches you expect the babysitter to modify.
- Permission to create/edit labels and resolve review threads.

Avoid running with organization-owner credentials unless branch permissions require it.

## Log sensitivity

Logs are written under `BABYSITTER_DATA_DIR` and may include:

- Repository names, PR numbers, branch names, commit SHAs, and check output.
- Review comment text injected into prompts.
- Command output from install, lint, verify, and test commands.
- Claude Code progress text.

The scripts intentionally do not print `GH_TOKEN`, but downstream tools can still echo sensitive values. Do not configure commands that print secrets. Restrict permissions on `BABYSITTER_DATA_DIR` and do not upload logs publicly without reviewing them.

## Revocation and rotation

If a token or workstation is compromised:

1. Stop automation: `babysitter stop`.
2. Revoke or rotate the GitHub token used by `gh` from GitHub settings.
3. Re-authenticate with `gh auth login`.
4. Review recent pushes and label/review-thread activity in the repository.
5. Clear or archive sensitive logs under `BABYSITTER_DATA_DIR`.
6. Run `babysitter doctor` before restarting.

## Reporting vulnerabilities

Please open a private security advisory or contact the maintainer privately if possible. Include reproduction steps and the affected command or configuration.