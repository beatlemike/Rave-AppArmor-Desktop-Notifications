#!/bin/zsh --no-rcs

####################################################################################################
#
# Post Install Rave AppArmor
#
####################################################################################################
#
# Description
#
#   Writes the RAVE AppArmor Desktop Notifications LaunchAgent and starts it for the logged in
#   user, or leaves it to start at next login if no one is logged in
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
# Variable Types
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# AppArmor server and app locations
server_url="https://example.apparmor.com"
app_location="/Applications/Desktop Notifications.app"
app_binary="$app_location/Contents/MacOS/Desktop Notifications"

# LaunchAgent label and plist path
agent_label="com.cutcom.apparmor.apparmordesktopmac"
agent_plist="/Library/LaunchAgents/${agent_label}.plist"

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
log_name="Post Install Rave AppArmor $(/bin/date "+%Y-%m-%d %H.%M.%S").log"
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
		logMe " ✅ Post Install Rave AppArmor Complete" "banner"
	else
		logMe " ❌ Post Install Rave AppArmor Failed ($1)" "banner"
	fi
	logMe "================================================================" "banner"

	exit "$1"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# LaunchAgent
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Writes the LaunchAgent plist with the AppArmor settings
writeAgent() {
	/bin/cat > "$agent_plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Disabled</key>
	<false/>
	<key>EnvironmentVariables</key>
	<dict>
		<key>apparmor_serverurl</key>
		<string>${server_url}</string>
		<key>apparmor_groups</key>
		<string></string>
		<key>apparmor_additionalgroups</key>
		<string></string>
		<key>apparmor_profile</key>
		<string></string>
		<key>apparmor_multiinstance</key>
		<string></string>
	</dict>
	<key>Label</key>
	<string>${agent_label}</string>
	<key>ProgramArguments</key>
	<array>
		<string>${app_binary}</string>
	</array>
	<key>RunAtLoad</key>
	<true/>
	<key>KeepAlive</key>
	<true/>
</dict>
</plist>
EOF

	# launchd ignores LaunchAgents that aren't root owned
	/usr/sbin/chown root:wheel "$agent_plist"
	/bin/chmod 644 "$agent_plist"
}

# Loads and starts (or restarts) the LaunchAgent in the logged in user's GUI session
startAgent() {
	local user_id
	user_id=$(/usr/bin/id -u "$logged_in_user")

	# Re-enable in case a previous install disabled it
	if /bin/launchctl enable "gui/$user_id/$agent_label" 2>/dev/null; then
		logSuccess "Enabled $agent_label"
	else
		logWarn "Couldn't enable $agent_label, continuing"
	fi

	# Load it into the user's session
	if /bin/launchctl bootstrap "gui/$user_id" "$agent_plist" 2>/dev/null; then
		logSuccess "Bootstrapped $agent_label"
	else
		logWarn "$agent_label already loaded, continuing"
	fi

	# Kick it to start or restart
	if /bin/launchctl kickstart -k "gui/$user_id/$agent_label" 2>/dev/null; then
		logSuccess "Started $agent_label for $logged_in_user"
	else
		logError "Couldn't start $agent_label for $logged_in_user"
		exitScript 1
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
logMe " Post Install Rave AppArmor" "banner"
logMe "================================================================" "banner"
logMe ""

logSuccess "Logged in user: $logged_in_user"
logSuccess "User home: $user_home"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Write LaunchAgent
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Write LaunchAgent" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# No app means the agent would just crash loop
if [[ ! -x "$app_binary" ]]; then
	logError "Desktop Notifications.app not found at $app_location"
	exitScript 1
fi

logSuccess "Found Desktop Notifications.app"

writeAgent

# Make sure the plist is valid before launchd sees it
if /usr/bin/plutil -lint "$agent_plist" >/dev/null 2>&1; then
	logSuccess "Wrote $agent_plist"
else
	logError "LaunchAgent plist failed validation"
	exitScript 1
fi

logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Start RAVE AppArmor
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Start RAVE AppArmor" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# No one logged in means launchd picks it up at next login
if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
	logWarn "No logged in user, LaunchAgent will start at next login"
	exitScript 0
fi

startAgent

####################################################################################################
#
# Exit
#
####################################################################################################

exitScript 0
