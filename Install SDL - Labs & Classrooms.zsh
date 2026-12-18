#!/bin/zsh --no-rcs

####################################################################################################
#
# Install Adobe SDL - Labs & Classrooms
#
####################################################################################################
#
# Description
#
#   Creates the Adobe ServiceConfig.xml file, downloads the Adobe Licensing Toolkit directly from
#   Adobe, and uses it to precondition, activate, and verify the Shared Device License.
#
#   The embedded preconditioning JSON was generated from Adobe's ngl-preconditioning-data.json
#   file for deployment mode NAMED_USER_EDUCATION_LAB.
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
# Adobe Paths
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Where Adobe keeps its licenses
operating_configs_path="/Library/Application Support/Adobe/OperatingConfigs"

# Controls which Creative Cloud panels and features users get
service_config_path="/Library/Application Support/Adobe/OOBE/Configs/ServiceConfig.xml"

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Adobe Licensing Toolkit
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Staging folder, toolkit binary, download link, and preconditioning JSON
toolkit_dir_path="/Library/Application Support/JAMF/ORG/ORG SDL License"
toolkit_path="$toolkit_dir_path/adobe-licensing-toolkit"
toolkit_download_url="https://www.adobe.com/go/licensing_toolkit_mac"
preconditioning_json_path="$toolkit_dir_path/ngl-preconditioning-data.json"

# Minimum number of active SDL licenses we expect after activation
expected_active_license_count=24

# Flips to 1 if any activation step fails (without stopping the script)
activation_had_errors=0

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# User
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Get the logged in user and their home folder
logged_in_user=$(/usr/bin/stat -f %Su /dev/console)
user_home=$(/usr/bin/dscl . -read "/Users/$logged_in_user" NFSHomeDirectory | /usr/bin/awk '{print $2}')

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Use the user's Logs folder if someone's logged in, otherwise the system Logs folder
if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
	log_dir="/Library/Logs/ORG"
else
	log_dir="$user_home/Library/Logs/ORG"
fi
log_name="Install Adobe SDL - Labs & Classrooms $(/bin/date "+%Y-%m-%d %H.%M.%S").log"
logfile="$log_dir/$log_name"

####################################################################################################
#
# Functions
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Logs a timestamped message to terminal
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

# Logs an error and bails out
fail() {
	logError "$1"
	exitScript 1
}

# Logs an error and flags activation as failed, but keeps going
activationFail() {
	logError "$1"
	activation_had_errors=1
}

# Logs the closing banner and exits with the given code
exitScript() {
	logMe ""
	logMe "================================================================" "banner"
	if [[ "$1" -eq 0 ]]; then
		logMe " ✅ Install Adobe SDL - Labs & Classrooms Complete" "banner"
	else
		logMe " ❌ Install Adobe SDL - Labs & Classrooms Failed ($1)" "banner"
	fi
	logMe "================================================================" "banner"

	exit "$1"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Adobe ServiceConfig
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Writes the Labs & Classrooms ServiceConfig.xml and locks it down
writeServiceConfig() {
	logMe "Writing Adobe ServiceConfig.xml..."

	# Make sure the Configs folder exists
	/bin/mkdir -p "${service_config_path:h}" || fail "Unable to create Adobe OOBE Configs directory"

	# Unlock the file in case a previous run locked it
	/usr/bin/chflags nouchg "$service_config_path" 2>/dev/null

	# Write the config (panels hidden, no self-serve installs or auto updates)
	/bin/cat > "$service_config_path" <<'EOF' || fail "Unable to write Adobe ServiceConfig.xml"
<?xml version="1.0" encoding="UTF-8"?>
<config>
    <panel>
        <name>AppsPanel</name>
        <visible>false</visible>
    </panel>
    <panel>
        <name>FilesPanel</name>
        <visible>false</visible>
    </panel>
    <panel>
        <name>MarketPanel</name>
        <masked>true</masked>
    </panel>
    <feature>
        <name>SelfServeInstalls</name>
        <enabled>false</enabled>
    </feature>
    <feature>
        <name>BrowserBasedAuthentication</name>
        <enabled>true</enabled>
    </feature>
    <feature>
        <name>SelfServePluginsInstall</name>
        <enabled>false</enabled>
    </feature>
    <feature>
        <name>AppsAutoUpdate</name>
        <enabled>false</enabled>
    </feature>
    <feature>
        <name>AdobeFallbackForAUSST</name>
        <enabled>false</enabled>
    </feature>
    <feature>
        <name>AppsCategories</name>
        <enabled>false</enabled>
        <data>
            <categories>
                <category>beta-apps</category>
            </categories>
        </data>
    </feature>
</config>
EOF

	# Make sure it actually has something in it
	[[ -s "$service_config_path" ]] || fail "Adobe ServiceConfig.xml is empty"

	# Owned by root, readable by everyone
	/usr/sbin/chown root:wheel "$service_config_path" || fail "Unable to set ServiceConfig.xml ownership"
	/bin/chmod 644 "$service_config_path" || fail "Unable to set ServiceConfig.xml permissions"

	# Lock it so Adobe installs/updates can't sneak in and overwrite it
	/usr/bin/chflags uchg "$service_config_path" || fail "Unable to set ServiceConfig.xml as immutable"

	# Double-check the lock actually stuck
	[[ $(/bin/ls -lO "$service_config_path") == *uchg* ]] || fail "ServiceConfig.xml lock didn't stick"

	logSuccess "ServiceConfig.xml installed and locked"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Adobe Licensing Toolkit
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Removes any existing Adobe licenses
removeOperatingConfigs() {
	if [[ -e "$operating_configs_path" ]]; then
		/bin/rm -rf "$operating_configs_path" || fail "Unable to remove Operating Configs at $operating_configs_path"
		logSuccess "Existing Operating Configs removed"
	else
		logMe "No existing Operating Configs found"
	fi
}

# Rebuilds the staging folder, then downloads and installs the Adobe Licensing Toolkit
downloadToolkit() {
	local dmg_path="/tmp/adobe-licensing-toolkit.dmg"
	local mount_point
	local toolkit_binary

	logMe "Downloading Adobe Licensing Toolkit..."

	# Start with a clean staging folder
	/bin/rm -rf "$toolkit_dir_path"
	/bin/mkdir -p "$toolkit_dir_path" || fail "Unable to create $toolkit_dir_path"

	# Grab the DMG straight from Adobe
	/usr/bin/curl -L --fail --silent --show-error -o "$dmg_path" "$toolkit_download_url" || fail "Unable to download Adobe Licensing Toolkit from $toolkit_download_url"
	[[ -s "$dmg_path" ]] || fail "Downloaded Adobe Licensing Toolkit file is empty"

	logMe "Mounting Adobe Licensing Toolkit disk image..."

	# Make a temp mount point and mount the DMG quietly
	mount_point=$(/usr/bin/mktemp -d /private/tmp/adobe-toolkit-mount.XXXXXX) || fail "Unable to create mount point directory"
	/usr/bin/hdiutil attach "$dmg_path" -nobrowse -readonly -mountpoint "$mount_point" -quiet || fail "Unable to mount Adobe Licensing Toolkit disk image"

	# Find the toolkit binary inside the DMG
	toolkit_binary=$(/usr/bin/find "$mount_point" -maxdepth 2 -type f -name "adobe-licensing-toolkit" -print -quit)
	if [[ -z "$toolkit_binary" ]]; then
		/usr/bin/hdiutil detach "$mount_point" -quiet
		fail "Unable to locate adobe-licensing-toolkit binary in mounted disk image"
	fi

	# Copy it to the staging folder and make it executable
	/bin/cp "$toolkit_binary" "$toolkit_path" || fail "Unable to copy Adobe Licensing Toolkit to $toolkit_path"
	/bin/chmod +x "$toolkit_path" || fail "Unable to set Adobe Licensing Toolkit as executable"

	# Clean up the DMG and mount point
	/usr/bin/hdiutil detach "$mount_point" -quiet
	/bin/rmdir "$mount_point" 2>/dev/null
	/bin/rm -f "$dmg_path"

	# Trust but verify
	[[ -x "$toolkit_path" ]] || fail "Adobe Licensing Toolkit is not present or not executable after download"
	logSuccess "Adobe Licensing Toolkit installed"
}

# Writes the embedded ngl-preconditioning-data.json to the staging folder
writePreconditioningJson() {
	logMe "Writing Adobe preconditioning JSON..."

	# Decode the embedded payload into the JSON file
	/usr/bin/base64 -D <<'ADOBE_PRECONDITIONING_JSON_PAYLOAD' > "$preconditioning_json_path"
<<base64 version of Preconditioning JSON>>
ADOBE_PRECONDITIONING_JSON_PAYLOAD

	# Make sure it actually has something in it
	[[ -s "$preconditioning_json_path" ]] || fail "Unable to write Adobe preconditioning JSON"

	# Owned by root, readable by everyone
	/usr/sbin/chown root:wheel "$preconditioning_json_path"
	/bin/chmod 644 "$preconditioning_json_path"

	logSuccess "Adobe preconditioning JSON written"
}

# Preconditions the Mac with the SDL JSON and installs it
runPrecondition() {
	local precondition_output
	local precondition_exit_code

	# Run the toolkit and capture output and exit code
	precondition_output=$("$toolkit_path" --precondition --install --filePath "$preconditioning_json_path" 2>&1)
	precondition_exit_code=$?

	# Log the output, minus the toolkit's banner line
	logMe "$(/usr/bin/grep -v '^Adobe Licensing Toolkit' <<< "$precondition_output")"

	if [[ "$precondition_exit_code" -ne 0 ]]; then
		activationFail "Toolkit precondition install failed with exit code $precondition_exit_code"
	else
		logSuccess "Precondition complete"
	fi
}

# Activates the SDL licenses
runActivate() {
	local activate_output
	local activate_exit_code

	# Run the toolkit and capture output and exit code
	activate_output=$("$toolkit_path" --activate 2>&1)
	activate_exit_code=$?

	# Log the output, minus the toolkit's banner line
	logMe "$(/usr/bin/grep -v '^Adobe Licensing Toolkit' <<< "$activate_output")"

	if [[ "$activate_exit_code" -ne 0 ]]; then
		activationFail "Toolkit activate failed with exit code $activate_exit_code"
	else
		logSuccess "Activation complete"
	fi
}

# Counts the active SDL licenses and makes sure we hit the expected number
verifyLicense() {
	local license_output
	local license_exit_code
	local license_count
	local active_count
	local sdl_count

	# Ask the toolkit what's licensed
	license_output=$("$toolkit_path" --licenseInformation 2>&1)
	license_exit_code=$?

	# Bail on verify if the toolkit itself errored
	if [[ "$license_exit_code" -ne 0 ]]; then
		logMe "$license_output"
		activationFail "Toolkit licenseInformation failed with exit code $license_exit_code"
		return
	fi

	# Count total licenses, active ones (marked with *), and SDL deployment ones
	license_count=$(/usr/bin/grep -c '^AppId' <<< "$license_output")
	active_count=$(/usr/bin/grep -c '^NpdId.*(\*)' <<< "$license_output")
	sdl_count=$(/usr/bin/grep -c '^DeploymentMode : NAMED_USER_EDUCATION_LAB' <<< "$license_output")

	# Log the toolkit version line and the counts
	logMe "$(/usr/bin/head -1 <<< "$license_output")"
	logMe "SDL licenses found: $license_count"
	logMe "Active SDL licenses: $active_count"
	logMe "SDL deployment licenses: $sdl_count"

	# Dump the full output if anything looks short
	if [[ "$license_count" -eq 0 || "$active_count" -lt "$expected_active_license_count" || "$sdl_count" -eq 0 ]]; then
		logMe "$license_output"
		activationFail "License verification failed. Expected at least $expected_active_license_count active SDL licenses, found $active_count"
		return
	fi

	logSuccess "$active_count active SDL licenses confirmed"
}

####################################################################################################
#
# Do The Thing
#
####################################################################################################

/bin/mkdir -p "$log_dir"
[[ "$log_dir" == "$user_home"* ]] && /usr/sbin/chown -R "$logged_in_user" "$log_dir"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Begin Log
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "================================================================" "banner"
logMe " Install Adobe SDL - Labs & Classrooms" "banner"
logMe "================================================================" "banner"
logMe ""

logSuccess "Logged in user: $logged_in_user"
logSuccess "User home: $user_home"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# ServiceConfig.xml
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Adobe ServiceConfig.xml" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

writeServiceConfig
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# License Files
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Adobe Shared Device License Files" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

removeOperatingConfigs
downloadToolkit
writePreconditioningJson
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Precondition
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Precondition" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

runPrecondition
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Activate
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Activate" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

runActivate
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Verify License
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Verify License" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

verifyLicense

####################################################################################################
#
# Exit
#
####################################################################################################

# Fail the policy if any activation step tripped
if [[ "$activation_had_errors" -eq 1 ]]; then
	logWarn "There may have been errors activating"
	exitScript 1
fi

exitScript 0