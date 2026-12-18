#!/bin/zsh --no-rcs

####################################################################################################
#
# Uninstall Old Adobe Versions
#
####################################################################################################
#
# Description
#
#   Scans the Applications folder for Adobe apps with multiple major versions installed
#   and removes all but the newest, along with any matching uninstall payloads and
#   Utilities wrappers.
#
#   Also removes any Adobe Creative Cloud apps not in the All Apps product list.
#
####################################################################################################
#
# HISTORY
#
#   Version 1.0.0, 12.17.2026, Mike Fredette (@beatlemike)
#
####################################################################################################

####################################################################################################
#
# Global Variables
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Jamf Parameters
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

dry_run="${4:-no}"                   # Parameter 4: yes | no
required_apps_override="${5:-}"      # Parameter 5: Photoshop,Illustrator,Premiere Pro

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Paths
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

uninstall_root="/Library/Application Support/Adobe/Uninstall"
util_installers="/Applications/Utilities/Adobe Installers"

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Required Apps
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Default required apps — folders not matching any entry here will be removed
required_apps=(
  "Creative Cloud"
  "Acrobat"
  "After Effects"
  "Audition"
  "Bridge"
  "Character Animator"
  "Dimension"
  "Dreamweaver"
  "Illustrator"
  "InCopy"
  "InDesign"
  "Lightroom Classic"
  "Media Encoder"
  "Photoshop"
  "Premiere Pro"
  "Premiere Rush"
  "XD"
)

# Override required_apps if a comma-separated list was passed via Parameter 5
if [[ -n "$required_apps_override" ]]; then
  required_apps=("${(@s:,:)required_apps_override}")
fi

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

log_dir="/Library/Logs/ORG"
log_name="Uninstall Old Adobe Versions $(/bin/date "+%Y-%m-%d %H.%M.%S").log"
logfile="$log_dir/$log_name"

####################################################################################################
#
# Functions
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Logs a timestamped message to terminal and log file
logMe() {
	local msg="$1"
	local notimestamp="$2"

	if [[ -z "$msg" || -n "$notimestamp" ]]; then
		echo "$msg"
		[[ -n "$logfile" ]] && echo "$msg" >> "$logfile"
		return
	fi

	local ts
	ts=$(date "+%b %e %T")

	echo "$ts $msg"
	[[ -n "$logfile" ]] && echo "$ts $msg" >> "$logfile"
}

# Logs a success message
logSuccess() {
	logMe "✅ $1"
}

# Logs a warning message
logWarn() {
	logMe "⚠️ $1"
}

# Logs an error message
logError() {
	logMe "❌ $1"
}

# Logs the closing banner and exits with the given code
exitScript() {
	logMe ""
	logMe "================================================================" "banner"
	if [[ "$1" -eq 0 ]]; then
		logMe " ✅ Uninstall Old Adobe Versions Complete" "banner"
	else
		logMe " ❌ Uninstall Old Adobe Versions Failed ($1)" "banner"
	fi
	logMe "================================================================" "banner"

	exit "$1"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Safe removal with guard against dangerous targets
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

safeRm() {
  local target="$1"

  # Refuse obviously dangerous paths
  if [[ -z "$target" || "$target" == "/" || "$target" == "/Applications" ]]; then
    logError "Refusing unsafe delete target: $target"
    return
  fi

  if [[ "$dry_run" == "yes" ]]; then
    logWarn "DRY RUN: would remove $target"
  else
    logSuccess "Removing: $target"
    /bin/rm -rf "$target"
  fi
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Read internal major version number from app bundle plist
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

getInternalMajor() {
  local version
  version=$(defaults read "$1/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || true)
  echo "${version%%.*}"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Check if a base product name matches anything in the required apps list
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

isApproved() {
  local base="$1"
  for app in "${required_apps[@]}"; do
    [[ "$base" == *"$app"* ]] && return 0
  done
  return 1
}

####################################################################################################
#
# Do The Thing
#
####################################################################################################

/bin/mkdir -p "$log_dir"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Begin Log
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "================================================================" "banner"
logMe " Uninstall Old Adobe Versions" "banner"
logMe "================================================================" "banner"
logMe ""

if [[ "$dry_run" == "yes" ]]; then
  logWarn "DRY RUN enabled — no files will be removed"
  logMe ""
fi

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Scan /Applications for Adobe apps with year-based versioning
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Scanning /Applications" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

typeset -A product_map

while IFS= read -r app; do
  name=$(basename "$app" .app)
  parent_dir=$(dirname "$app")
  parent_name=$(basename "$parent_dir")

  # Try year from app name first, fall back to parent folder name
  year=$(echo "$name" | grep -oE '[0-9]{4}' || true)
  [[ -z "$year" ]] && year=$(echo "$parent_name" | grep -oE '[0-9]{4}' || true)
  [[ -z "$year" ]] && continue

  # Use app name for base if it contains the year, otherwise use parent folder name
  if echo "$name" | grep -qE '[0-9]{4}'; then
    base=$(echo "$name" | sed -E 's/[[:space:]]+[0-9]{4}//')
  else
    base=$(echo "$parent_name" | sed -E 's/[[:space:]]+[0-9]{4}//')
  fi

  logMe "Found: $name in $parent_name (Year $year)"
  product_map["$base"]+="${year}|${parent_dir};"

done < <(find /Applications -maxdepth 2 -type d -name "Adobe *.app" 2>/dev/null | sort)

logMe ""

if [[ ${#product_map[@]} -eq 0 ]]; then
  logWarn "No Adobe major-version apps detected."
  exitScript 0
fi

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Remove unapproved Adobe apps (year-versioned)
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Checking for unapproved Adobe apps" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

for base in "${(@k)product_map}"; do
  isApproved "$base" && continue

  entries=("${(@s:;:)product_map[$base]}")
  for e in "${entries[@]}"; do
    [[ -z "$e" ]] && continue
    folder="${e#*|}"
    logMe "Unapproved product: $base"
    logMe "  Folder: $folder"
    safeRm "$folder"
  done

  # Remove from map so it is skipped in the version comparison loop
  unset "product_map[$base]"
done

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Remove unapproved Adobe apps (no year-based versioning)
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

while IFS= read -r folder; do
  folder_name=$(basename "$folder")

  # Skip year-versioned folders (handled above) and the Creative Cloud system folder
  echo "$folder_name" | grep -qE '[0-9]{4}' && continue
  [[ "$folder" == "/Applications/Adobe Creative Cloud" ]] && continue

  base="${folder_name#Adobe }"
  if ! isApproved "$base"; then
    logMe "Unapproved product: $folder_name"
    logMe "  Folder: $folder"
    safeRm "$folder"
  fi
done < <(find /Applications -maxdepth 1 -type d -name "Adobe *" 2>/dev/null | sort)

logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Compare versions and remove older installs
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Checking for older major versions" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

for base in "${(@k)product_map}"; do

  logMe "----"
  logMe "Product: $base"

  entries=("${(@s:;:)product_map[$base]}")
  years=()

  for e in "${entries[@]}"; do
    [[ -z "$e" ]] && continue
    years+=("${e%%|*}")
  done

  logMe "Installed years: ${years[*]}"

  if [[ ${#years[@]} -le 1 ]]; then
    logMe "Only one version installed. Nothing to remove."
    logMe ""
    continue
  fi

  newest=$(printf "%s\n" "${years[@]}" | sort -n | tail -1)
  logMe "Newest year detected: $newest"

  for e in "${entries[@]}"; do
    [[ -z "$e" ]] && continue

    year="${e%%|*}"
    folder="${e#*|}"

    [[ "$year" -ge "$newest" || ! -d "$folder" ]] && continue

    # Build expected app bundle path to read internal version
    internal_major=$(getInternalMajor "$folder/${base} ${year}.app")

    logMe "Removing older version:"
    logMe "  Folder: $folder"
    logMe "  Internal major: $internal_major"
    safeRm "$folder"

    # Check for matching uninstall payloads
    logMe "Checking uninstall payloads..."
    found_payload=0
    for payload in "$uninstall_root"/*.app; do
      [[ -e "$payload" ]] || continue
      if [[ "$(basename "$payload")" == *_${internal_major}_* ]]; then
        logSuccess "Found matching uninstall payload: $(basename "$payload")"
        safeRm "$payload"
        found_payload=1
      fi
    done
    [[ "$found_payload" -eq 0 ]] && logMe "  No matching uninstall payloads found."

    # Check for matching Utilities wrappers
    logMe "Checking Utilities wrappers..."
    found_wrapper=0
    for wrapper in "$util_installers"/*; do
      [[ -e "$wrapper" ]] || continue
      if strings "$wrapper" 2>/dev/null | grep -q "_${internal_major}_"; then
        logSuccess "Found matching Utilities item: $(basename "$wrapper")"
        safeRm "$wrapper"
        found_wrapper=1
      fi
    done
    [[ "$found_wrapper" -eq 0 ]] && logMe "  No matching Utilities wrappers found."

  done

  logMe ""

done

####################################################################################################
#
# Exit
#
####################################################################################################

exitScript 0