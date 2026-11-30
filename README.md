# rebuild.sh - A Shell Script To Rebuild Core Files Needed By PowerBI To Update Our Dashboard

Rebuilds the price and cost data that feeds the Power BI dashboard, for a single business date or for a range of dates.

## Overview

`rebuild.sh` is a POSIX `sh` wrapper that runs the full data rebuild for each date you give it. For each date, it runs six step scripts in a fixed order from `/opt/bi`:

| Order | Script            | Purpose                           |
|-------|-------------------|-----------------------------------|
| 1     | `items.sh`        | Item master data                  |
| 2     | `vendors.sh`      | Vendor master data                |
| 3     | `vendor_items.sh` | Vendor-to-item relationships      |
| 4     | `categ.sh`        | Category / merchandise hierarchy  |
| 5     | `price.sh`        | Price data                        |
| 6     | `cost.sh`         | Cost data                         |

The order matters. The master data (items, vendors, vendor-items, categories) is rebuilt before the price and cost data that depends on it.

## Requirements

- A POSIX-compatible shell (`/bin/sh`)
- `expr` and `printf` (standard on Linux/Unix)
- The step scripts listed above, present and executable in `/opt/bi`
- The Groovy runtime used by the step scripts
- `rebuild.conf`, the specialized configuration file for the Groovy step scripts

## Usage

```sh
# The script is located on the sg-as400g server in the /opt/bi directory, and it places the processed file in the directory named "Results"
# Rebuild a single date
./rebuild.sh 20261130

# Rebuild every date in a range (inclusive)
./rebuild.sh 20261101 20261130
```

| Argument      | Required | Description                                                  |
|---------------|----------|--------------------------------------------------------------|
| `START_DATE`  | Yes      | First date to rebuild, format `YYYYMMDD`                     |
| `END_DATE`    | No       | Last date to rebuild, format `YYYYMMDD`. Defaults to `START_DATE` |

The start date must be on or before the end date.

## How it works

1. **Configuration.** Sets `CONFIG=rebuild.conf` and exports it, so the Groovy step scripts load the rebuild-specific configuration instead of their default one.
2. **Argument checks.** Requires one or two arguments, and stops if the start date is after the end date. A `YYYYMMDD` value compares correctly as a number, so a plain numeric check is enough.
3. **Working directory.** Changes to `/opt/bi`, and exits if that directory is not available.
4. **Date loop.** Starting at the start date, it runs all six steps for the current date. Then it moves to the next calendar day, until it has processed the end date.

### Date handling

The script uses its own helper functions instead of GNU `date`, so it runs on any POSIX system:

- `days_in_month` returns the number of days in a month, using the Gregorian leap-year rules (divisible by 4, except century years not divisible by 400).
- `next_date` advances a `YYYYMMDD` value by one day, rolling over month and year boundaries correctly (for example `20241231` → `20250101`, `20240228` → `20240229`).
- `valid_date` checks that a value is exactly 8 digits and is a real calendar date. **This check is currently commented out** (see Known issues).

## Exit codes

| Code | Meaning                                                          |
|------|------------------------------------------------------------------|
| `0`  | All requested dates were processed                               |
| `1`  | Wrong number of arguments, start date after end date, or `/opt/bi` not found |

The step scripts' own exit codes are **not** checked. See Known issues.

## Known issues

- **Date validation is disabled.** The `valid_date` calls are commented out. If the end date is not a real date (for example `20260231`), the loop never reaches it and runs forever. Re-enable the validation block, or always double-check the dates you pass in.
- **Step failures are not detected.** If one step script fails, the next steps still run, and the script still exits `0`. Price and cost data could then be built from incomplete master data. To stop on the first failure, add `|| exit 1` to each step in `rebuild()`, or add `set -e` at the top of the script.
- **Relative config path.** `CONFIG` is set to the relative name `rebuild.conf`. It is resolved from wherever the step scripts run, which is `/opt/bi` after the `cd`. Keep `rebuild.conf` in that directory, or change `CONFIG` to an absolute path.

## Example: backfill a month

```sh
./rebuild.sh 20261101 20261130 > rebuild_202611.log 2>&1
```

This rebuilds all 30 days of November 2026, one date at a time, and writes all output to a log file.
