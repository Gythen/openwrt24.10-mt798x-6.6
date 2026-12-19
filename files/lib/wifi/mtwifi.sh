#!/bin/sh
#
# Copyright (C) 2023, hanwckf <hanwckf@vip.qq.com>
#

append DRIVERS "mtwifi"

# cfg_or <section> <option> <default>
# Echo the value already present in uci, or the default when it is still unset.
# "wifi config" runs on every boot, so anything the user changed in LuCI must
# never be rewritten with a factory default here.
cfg_or() {
	local v
	v="$(uci -q get "wireless.$1.$2")"
	[ -n "$v" ] && printf '%s' "$v" || printf '%s' "$3"
}

detect_mtwifi() {
	local idx ifname
	local band hwmode htmode htbsscoex ssid dbdc_main channel txpower
	if [ -d "/sys/module/mt_wifi" ]; then
		dev_list="$(l1util list)"
		for dev in $dev_list; do
			# Already configured: leave the section untouched, otherwise the
			# user's SSID, key, channel and width get reset on every boot.
			[ "$(uci -q get "wireless.${dev}.type")" = "mtwifi" ] && continue

			ifname="$(l1util get ${dev} main_ifname)"
			idx="$(l1util get ${dev} subidx)"
			if [ "$idx" = "1" ]; then
				band="2g"
				hwmode="11g"
				htmode="HE40"
				htbsscoex="1"
				ssid="OpenWrt-AX3000T"
				dbdc_main="1"
				txpower="100"
				channel="auto"
			else
				band="5g"
				hwmode="11a"
				htmode="HE160"
				htbsscoex="0"
				ssid="OpenWrt-AX3000T_5G"
				channel="36"
				txpower="100"
				dbdc_main="0"
			fi
			uci -q batch <<-EOF
				set wireless.${dev}=wifi-device
				set wireless.${dev}.type=mtwifi
				set wireless.${dev}.phy=${ifname}
				set wireless.${dev}.hwmode=$(cfg_or ${dev} hwmode ${hwmode})
				set wireless.${dev}.band=${band}
				set wireless.${dev}.dbdc_main=${dbdc_main}
				set wireless.${dev}.channel=$(cfg_or ${dev} channel ${channel})
				set wireless.${dev}.txpower=$(cfg_or ${dev} txpower ${txpower})
				set wireless.${dev}.htmode=$(cfg_or ${dev} htmode ${htmode})
				set wireless.${dev}.country=$(cfg_or ${dev} country CN)
				set wireless.${dev}.mu_beamformer=$(cfg_or ${dev} mu_beamformer 1)
				set wireless.${dev}.noscan=$(cfg_or ${dev} noscan ${htbsscoex})
				set wireless.${dev}.wapp=$(cfg_or ${dev} wapp 0)
				set wireless.${dev}.serialize=$(cfg_or ${dev} serialize 1)

				set wireless.default_${dev}=wifi-iface
				set wireless.default_${dev}.device=${dev}
				set wireless.default_${dev}.network=$(cfg_or default_${dev} network lan)
				set wireless.default_${dev}.mode=$(cfg_or default_${dev} mode ap)
				set wireless.default_${dev}.ssid=$(cfg_or default_${dev} ssid ${ssid})
				set wireless.default_${dev}.encryption=$(cfg_or default_${dev} encryption none)
			EOF
			uci -q commit wireless
		done
	fi
}
