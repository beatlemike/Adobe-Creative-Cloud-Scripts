#!/bin/zsh --no-rcs

####################################################################################################
#
# Install Adobe NUL
#
####################################################################################################
#
# Description
#
#   Creates the Adobe ServiceConfig.xml file for Named User Licensing and removes any previous
#   licensing.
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
log_name="Install Adobe NUL $(/bin/date "+%Y-%m-%d %H.%M.%S").log"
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

# Logs the closing banner and exits with the given code
exitScript() {
	logMe ""
	logMe "================================================================" "banner"
	if [[ "$1" -eq 0 ]]; then
		logMe " ✅ Install Adobe NUL Complete" "banner"
	else
		logMe " ❌ Install Adobe NUL Failed ($1)" "banner"
	fi
	logMe "================================================================" "banner"

	exit "$1"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Adobe ServiceConfig
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Writes the NUL ServiceConfig.xml and locks it down
writeServiceConfig() {
	logMe "Writing Adobe ServiceConfig.xml..."

	# Make sure the Configs folder exists
	/bin/mkdir -p "${service_config_path:h}" || fail "Unable to create Adobe OOBE Configs directory"

	# Unlock the file in case a previous run locked it
	/usr/bin/chflags nouchg "$service_config_path" 2>/dev/null

	# Write the config (everything on for NUL)
	/bin/cat > "$service_config_path" <<'EOF' || fail "Unable to write Adobe ServiceConfig.xml"
<?xml version="1.0" encoding="UTF-8"?>
<config>
    <panel>
        <name>AppsPanel</name>
        <visible>true</visible>
    </panel>
    <panel>
        <name>FilesPanel</name>
        <visible>true</visible>
    </panel>
    <panel>
        <name>MarketPanel</name>
        <visible>true</visible>
    </panel>
    <feature>
        <name>SelfServeInstalls</name>
        <enabled>true</enabled>
    </feature>
    <feature>
        <name>BrowserBasedAuthentication</name>
        <enabled>true</enabled>
    </feature>
    <feature>
        <name>SelfServePluginsInstall</name>
        <enabled>true</enabled>
    </feature>
    <feature>
        <name>AppsAutoUpdate</name>
        <enabled>true</enabled>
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
# Adobe Licensing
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
logMe " Install Adobe NUL" "banner"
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
# Remove Previous Licenses
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Remove Previous Licenses" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

removeOperatingConfigs

####################################################################################################
#
# Exit
#
####################################################################################################

exitScript 0