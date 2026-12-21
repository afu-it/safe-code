# Contributing to Safe Code

Use a feature branch and a pull request. Describe the affected versions, behavior and rollback steps. Use fictional examples and temporary projects. Keep user-specific settings, real session data and machine paths out of commits.

Run these checks from the repository root with Git, Bash and Python 3 installed.

```sh
bash scripts/check-version.sh
bash scripts/check-privacy.sh
python3 -I -B tests/scripts/public.py
python3 -I -B tests/scripts/recovery.py
python3 -I -B tests/scripts/migration-gate.py
bash tests/scripts/run.sh -v
```

The privacy check scans the working tree including docs, CI and tests. It skips Git metadata and .DS_Store. Review staged changes manually too. Pattern matching cannot detect every secret. A deliberate path or email example can use an inline `privacy-lint: allow` after review. Use synthetic values for credential tests.

For bugs, include the Safe Code version, OS, Bash version, steps in a fresh project, expected outcome and actual result. See SECURITY.md for sensitive issues.
