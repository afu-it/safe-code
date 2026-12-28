# Migration gate

Before a deployment involving a database, check the project toolchain, changed migration history and the actual deploy entry point. Never edit shipped SQL or apply remote migrations for this check. Verify the backup and rollback plan. Run existing checks first. Stop the release on failure, missing tools, partial history or an unsupported engine.

For a trusted SQLite or Cloudflare D1 directory with ordered numbered SQL at its top level (a subfolder without SQL, such as Drizzle's meta/, is fine), run the bundled script from the project root using Python 3.9 or later.

    python3 -I -B <skill-dir>/scripts/check-migrations.py migrations

Wire it into the actual deploy command before remote access, with owner authorization. For standalone CI, vendor a reviewed copy inside the project and run it in a clean, offline job without credentials. For example, in a shell deployment script use the following before the first remote command.

    python3 -I -B scripts/check-migrations.py migrations || exit 1

An npm predeploy hook only covers npm run deploy. Gate alternate release paths separately. Verify a failing fixture prevents a mock deployment. Re-run after any migration edit. The skill does not register machine-wide hooks.

This replays a fresh in-memory SQLite database, with one transaction per migration, enabled foreign keys and integrity checks. Transactions, attached databases, extension loading and most pragmas are restricted. Treat the input as code and run it in isolation. For upgrade paths, separately test representative data preservation, interrupted migrations, schema drift and a second run through the project migration ledger. A clean replay cannot prove production readiness, remote D1 limits, application compatibility or idempotence.

For PostgreSQL, MySQL, nested migration trees or non-SQL migrations, use the project's native runner with a disposable matching database. Require equivalent checks or report the release blocked. Do not silently skip.

### Automatic npm entry point

For SQLite/D1 projects with no existing predeploy hook, vendor both scripts together under scripts/ and add this package.json script after approval.

    "predeploy": "bash scripts/predeploy.sh"

If predeploy already exists, prepend the check with && and preserve the existing command. This detects migrations, db/migrations, database/migrations or drizzle. Missing or ambiguous roots block the run. Pass a relative directory to check it explicitly. Use the same step before any direct CI deployment that bypasses npm.
