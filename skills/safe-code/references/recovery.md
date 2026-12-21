# Project note health and recovery

Run from the intended project root with Python 3.9+ on Linux or macOS. Set S to the installed skill's scripts directory. Run status first. Ask the owner before writing a snapshot or applying a restore.

```bash
S="$HOME/.agents/skills/safe-code/scripts"
python3 -I -B "$S/health.py" status
python3 -I -B "$S/health.py" snapshot
# Set ID to the full 64-character value printed by snapshot.
python3 -I -B "$S/health.py" restore "$ID"
# Review WOULD RESTORE and KEEP before approving.
python3 -I -B "$S/health.py" restore "$ID" --apply
```

Status prints JSON with a count and missing or empty filenames. Exit 0 means all twelve notes are present and nonempty. Exit 1 means review the notes. Exit 2 indicates invalid input or an operational error. Use check.sh separately for Git hygiene and tracker checks.

Coverage is limited to the six standard session notes and six required context notes. Each must be UTF-8 and at most 1 MiB. Custom files, security reports, current issues, source code and Git history are excluded. Use a separate full backup before migrations.

Snapshots require Git to ignore /.safe-code/backups/ and a private backup directory owned by you (0700). Keep this directory out of commits, cloud sync and public artifacts. Notes may be sensitive. The JSON file is plaintext. Keep the original snapshot ID separately. A checksum detects changes relative to that ID. Only use IDs from your own trusted backups.

Restore previews by default. Apply recreates missing files only. Existing files, even empty ones, stay untouched. Review differences manually. Stop concurrent editors first. Each file is published separately using a hard link. A failure can leave a partial restore. Resolve the cause and preview again before retrying. No automatic cleanup or remote transmission occurs.
