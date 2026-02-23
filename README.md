# large-folder-finder

An interactive command-line tool for exploring and identifying large folders on macOS.

## Usage

```bash
./large-folder-finder.sh [start_path] [depth]
```

### Examples

```bash
./large-folder-finder.sh ~ 1
./large-folder-finder.sh /Volumes 1
```

If no arguments are provided, it defaults to your home directory at depth 1.

## Environment Variables

| Variable  | Default                   | Description                          |
|-----------|---------------------------|--------------------------------------|
| `TOP_N`   | `25`                      | Number of largest folders to display |
| `FILES_N` | `20`                      | Number of biggest files shown in [F] |
| `LOGFILE` | `large-folder-finder.log` | Path to the log file                 |

### Example with env vars

```bash
TOP_N=10 FILES_N=5 ./large-folder-finder.sh /Users
```

## Interactive Commands

| Key     | Action                                        |
|---------|-----------------------------------------------|
| `1`–`N` | Drill into the numbered folder                |
| `B`     | Go back to the previous directory             |
| `R`     | Refresh the current directory listing         |
| `F`     | Show the biggest files under the current path |
| `Q`     | Quit                                          |

## Requirements

- macOS (uses `du -d` flag; GNU coreutils users may need to adjust)
- Bash 4+

## Logging

All navigation actions and file lookups are appended to `large-folder-finder.log` (or the path set via `$LOGFILE`) with timestamps.
