#!/bin/sh
#
# rebuild.sh - rebuild price and cost data for a date or date range.
#
# Usage:
#   rebuild.sh YYYYMMDD              rebuild for a single date
#   rebuild.sh YYYYMMDD YYYYMMDD     rebuild for every date in the range
#                                    (inclusive, first <= last)
#
# The CONFIG environment variable is exported so the underlying Groovy
# script picks up the specialized configuration file.

CONFIG="rebuild.conf"
export CONFIG

# ---------------------------------------------------------------------------
# Validate that a value is an 8-digit YYYYMMDD date and a real calendar date.
# ---------------------------------------------------------------------------
valid_date() {
  d="$1"

  # Must be exactly 8 digits.
  case "$d" in
    *[!0-9]* | "") return 1 ;;
  esac
  [ ${#d} -eq 8 ] || return 1

  y=`expr "$d" : '\(....\)'`
  m=`expr "$d" : '....\(..\)'`
  day=`expr "$d" : '......\(..\)'`

  # Strip any leading zero so arithmetic does not treat values as octal.
  y=`expr $y + 0`
  m=`expr $m + 0`
  day=`expr $day + 0`

  [ $m -ge 1 ] && [ $m -le 12 ] || return 1
  [ $day -ge 1 ] || return 1

  dim=`days_in_month $y $m`
  [ $day -le $dim ] || return 1

  return 0
}

# ---------------------------------------------------------------------------
# Echo the number of days in a given year/month (handles leap years).
# ---------------------------------------------------------------------------
days_in_month() {
  diy_y=$1
  diy_m=$2
  case $diy_m in
    1|3|5|7|8|10|12) echo 31 ;;
    4|6|9|11)        echo 30 ;;
    2)
      if [ `expr $diy_y % 4` -eq 0 ] && { [ `expr $diy_y % 100` -ne 0 ] || [ `expr $diy_y % 400` -eq 0 ]; }; then
        echo 29
      else
        echo 28
      fi
      ;;
  esac
}

# ---------------------------------------------------------------------------
# Echo the date (YYYYMMDD) that follows the supplied YYYYMMDD value.
# ---------------------------------------------------------------------------
next_date() {
  nd=$1
  ny=`expr "$nd" : '\(....\)'`
  nm=`expr "$nd" : '....\(..\)'`
  nday=`expr "$nd" : '......\(..\)'`

  ny=`expr $ny + 0`
  nm=`expr $nm + 0`
  nday=`expr $nday + 0`

  nday=`expr $nday + 1`
  if [ $nday -gt `days_in_month $ny $nm` ]; then
    nday=1
    nm=`expr $nm + 1`
    if [ $nm -gt 12 ]; then
      nm=1
      ny=`expr $ny + 1`
    fi
  fi

  # Zero-pad month and day back to two digits.
  printf '%04d%02d%02d\n' $ny $nm $nday
}

# ---------------------------------------------------------------------------
# The actual rebuild step for a single date.
# ---------------------------------------------------------------------------
rebuild() {
  ./items.sh $1
  ./vendors.sh $1
  ./vendor_items.sh $1
  ./categ.sh $1
  ./price.sh $1
  ./cost.sh $1
}

# ---------------------------------------------------------------------------
# Argument handling.
# ---------------------------------------------------------------------------
if [ $# -lt 1 ] || [ $# -gt 2 ]; then
  echo "Usage: $0 YYYYMMDD [YYYYMMDD]" >&2
  exit 1
fi

start="$1"
end="${2:-$1}"

#if ! valid_date "$start"; then
#  echo "Invalid start date: $start (expected YYYYMMDD)" >&2
#  exit 1
#fi
#if ! valid_date "$end"; then
#  echo "Invalid end date: $end (expected YYYYMMDD)" >&2
#  exit 1
#fi

# Numeric comparison works because YYYYMMDD sorts chronologically.
if [ `expr $start + 0` -gt `expr $end + 0` ]; then
  echo "Start date $start is after end date $end" >&2
  exit 1
fi

cd /opt/bi || exit 1

# ---------------------------------------------------------------------------
# Loop the (inclusive) range, rebuilding each day.
# ---------------------------------------------------------------------------
current="$start"
while : ; do
  rebuild "$current"
  [ "$current" = "$end" ] && break
  current=`next_date "$current"`
done
