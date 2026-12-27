alias wifi-off='sudo rfkill block wlan'
alias wifi-on='sudo rfkill unblock wlan && sudo systemctl restart hostapd'
