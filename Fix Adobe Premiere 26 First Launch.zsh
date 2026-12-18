#!/bin/zsh --no-rcs

####################################################################################################
#
# Fix Adobe Premiere 26 First Launch
#
####################################################################################################
#
# Description
#
#   Premiere 26.x hangs while initializing a specific microphone or audio interface driver, this
#   script sets the audio default input to "No Input" (until the user changes it) along with
#   disabling UI GPU acceleration before the user ever clicks the Premiere icon.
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
# User
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Get the logged in user and their home folder
logged_in_user=$(/usr/bin/stat -f %Su /dev/console)
user_home=$(/usr/bin/dscl . -read "/Users/$logged_in_user" NFSHomeDirectory | /usr/bin/awk '{print $2}')

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Premiere Paths
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Premiere 26 directories and prefs file
adobe_dir="$user_home/Documents/Adobe"
prem_version_dir="$adobe_dir/Premiere Pro/26.0"
profile_dir="$prem_version_dir/Profile-$logged_in_user"
prefs_file="$profile_dir/Adobe Premiere Pro Prefs"

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Use the user's Logs folder if someone's logged in, otherwise the system Logs folder
if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
	log_dir="/Library/Logs/ORG"
else
	log_dir="$user_home/Library/Logs/ORG"
fi
log_name="Fix Adobe Premiere 26 First Launch $(/bin/date "+%Y-%m-%d %H.%M.%S").log"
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

# Logs the closing banner and exits with the given code
exitScript() {
	logMe ""
	logMe "================================================================" "banner"
	if [[ "$1" -eq 0 ]]; then
		logMe " ✅ Fix Adobe Premiere 26 First Launch Complete" "banner"
	else
		logMe " ❌ Fix Adobe Premiere 26 First Launch Failed ($1)" "banner"
	fi
	logMe "================================================================" "banner"

	exit "$1"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Premiere Preferences
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Writes the Premiere prefs file to bypass the Audio & UI GPU freezes (overwrites any existing prefs file)
writePremierePrefs() {
	cat << 'EOF' > "$prefs_file"
<?xml version="1.0" encoding="UTF-8"?>
<PremiereData Version="3">
	<Preferences Version="1">
		<!-- Prevent driver initialization freeze by forcing No Default Input -->
		<Pref.Audio.Hardware.DefaultInputName></Pref.Audio.Hardware.DefaultInputName>
		<Pref.Audio.Hardware.DefaultInputDeviceIsNone>true</Pref.Audio.Hardware.DefaultInputDeviceIsNone>
		
		<!-- Prevent splash layout thread locking by disabling UI GPU Render -->
		<Pref.General.RenderUIWithGPU>false</Pref.General.RenderUIWithGPU>
	</Preferences>
</PremiereData>
EOF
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
logMe " Fix Adobe Premiere 26 First Launch" "banner"
logMe "================================================================" "banner"
logMe ""

# Make sure someone is actually logged in, skip quietly if not
if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
	logWarn "No user logged in, skipping"
	exitScript 0
fi

logSuccess "Logged in user: $logged_in_user"
logSuccess "User home: $user_home"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Create Premiere Preferences
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Creating Premiere Preferences" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# Create the directories if they don't already exist
logMe "Creating Premiere directories"
/bin/mkdir -p "$profile_dir" || { logError "Couldn't create $profile_dir" && exitScript 1 }
logSuccess "Directories ready"

# Write the prefs file
logMe "Creating Premiere preference file"
writePremierePrefs || { logError "Couldn't write $prefs_file" && exitScript 1 }
logSuccess "Preference file written"

# Give the user ownership of the Adobe folder
logMe "Applying ownership"
/usr/sbin/chown -R "$logged_in_user":staff "$adobe_dir" || { logError "Couldn't set ownership on $adobe_dir" && exitScript 1 }
logSuccess "Ownership set to $logged_in_user"

####################################################################################################
#
# Exit
#
####################################################################################################

exitScript 0