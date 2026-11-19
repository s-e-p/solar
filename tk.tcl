package require solar
package require Tk

namespace eval ::display {
	namespace path ::solar

	const label	38
	const text	32
	variable scale	1.0

proc update-loc {lat lon} {
	variable p

	set-loc p $lat $lon
	show-day
}

proc suntimes {rise set sunrise sunset sunlight} {
	if {[string is integer $sunrise]} {
		set sunrise	[clock format $sunrise -format {%I:%M:%S %P}]
	}

	if {[string is integer $sunset]} {
		set sunset	[clock format $sunset -format {%I:%M:%S %P}]
	}

	format "Solar: %11s   %-18s\nLocal: %11s   %-18s\nDaylight: %s"\
		$rise $set $sunrise $sunset [hours $sunlight]
}

proc hours seconds {
	set hh [expr {$seconds / 3600.0}]
	set mm [expr {fmod($hh, 1.0) * 60.0}]
	set ss [expr {int(fmod($mm, 1.0) * 60.0)}]
	set mm [expr {int($mm)}]
	set hh [expr {int($hh)}]

	format {%d:%.2d:%.2d} $hh $mm $ss
}

proc show-time {} {
	variable t
	variable time
	variable local
	variable mean
	variable utc
	variable day
	variable lat
	variable lon

	set time $t(time)
	set local [format {%-35s} [clock format $t(utc)\
		-format {%a %D %I:%M:%S %P %Z}
	]]

	set mean [format {%-35s} [clock format $t(utc) -timezone $t(tz)\
		-format {SMT %D %I:%M:%S %P %Z}
	]]

	set utc [format {%-35s} [clock format $t(utc) -timezone UTC\
		-format {%Z %Y-%m-%d %H:%M:%S}
	]]

	if {$day != $t(day)} {
		show-day
	}
}

proc show-day {} {
	variable p
	variable t
	variable date
	variable loc
	variable sun
	variable noon
	variable day
	variable lat
	variable lon

	array set t [day-info p]
	array set s [sun-info p]

	set day $t(day)
	set lat $t(lat)
	set lon $t(lon)
	set date $t(date)
	set noon\
	"[clock format $t(noon)\
		-format {Local %H:%M:%S %P %Z}
	]\n[clock format $t(noon) -timezone $t(tz)\
		-format {SMT   %H:%M:%S %P %Z}
	]\nHours [hours $t(rate)]"
	set sun [suntimes {*}$s(suntimes) $s(utc-rise) $s(utc-set)\
		$s(sunlight)
	]
	set loc $t(loc)
}

proc set-scale {w h} {
	variable label
	variable text
	variable width
	variable height
	variable reqw
	variable reqh
	variable scale

	if {$w == $width && $h == $height} return

	set width	$w
	set height	$h

	set reqw	[expr {1.05 * [winfo reqwidth .main]}]
	set reqh	[expr {1.20 * [winfo reqheight .main]}]

	set s	[expr {$scale * min($w / $reqw, $h / $reqh)}]

	if {$s == $scale} return

	set tsize	[expr {int($s * $text)}]
	set lsize	[expr {int($s * $label)}]

	if {$lsize < 6 || $lsize > 100} return

	if {$tsize != int($scale * $text)
			|| $lsize != int($scale * $label)} {
		font configure Label -size $lsize
		font configure Solar -size $tsize

		set scale $s
	}
}

proc tick {} {
	variable p
	variable t

	set time [clock milliseconds]
	array set t [time-info p [expr {$time / 1000.0}]]
	show-time

	# calculate next utc second offset
	set tick	[expr {1050 - ($time % 1000)}]

	# calculate next solar second offset
	set solar	[expr {fmod($t(solar), 1.0)}]
	set seconds	[expr {1.05 - fmod($solar * $t(seconds), 1.0)}]
	set next	[solar-seconds p $solar $seconds]
	set tock	[expr {int($next * 1000.0)}]

	# delay until whichever is next
	set msec	[expr {min($tick, $tock)}]
	after $msec ::display::tick
}}

apply {{{lat +40.11206925115134} {lon -88.22634304261705}} {
	variable p
	variable t
	variable text
	variable label
	variable width
	variable height
	variable reqw
	variable reqh
	variable scale

	set-init-loc p $lat $lon
	array set t [time-info p [clock seconds]]

	show-day
	show-time

	tk appname solar
	wm title . {Solar Time}
	wm forget .

	font create Solar {*}[font configure TkFixedFont]\
		-size $text
	font create Label {*}[font configure TkHeadingFont]\
		-size $label -weight bold


	frame .main
	label .main.date -textvariable ::display::date\
		-font Solar -justify left
	label .main.time -textvariable ::display::time\
		-font Solar -justify left
	label .main.sun -textvariable ::display::sun\
		-font Solar -justify left
	label .main.loc -textvariable ::display::loc\
		-font Solar -justify left
	label .main.local -textvariable ::display::local\
		-font Solar -justify left
	label .main.mean -textvariable ::display::mean\
		-font Solar -justify left
	label .main.utc -textvariable ::display::utc\
		-font Solar -justify left
	label .main.noon -textvariable ::display::noon\
		-font Solar -justify left

	label .main.ltime -text "Solar time" -font Label
	label .main.lnoon -text "\nSolar noon" -font Label
	label .main.lsun -text "\nSunrise    |   Sunset  " -font Label
	label .main.llocal -text "\nStandard time" -font Label

	pack .main.ltime .main.date .main.time -side top
	pack .main.llocal -side top
	pack .main.local .main.mean .main.utc -side top
	pack .main.lnoon .main.noon -side top
	pack .main.lsun .main.sun -side top
	pack .main.loc -side bottom

	pack .main -fill both -expand true

	update

	set width	0
	set height	0

	set w		[expr {([winfo screenwidth .] - 100) * .95}]
	set h		[expr {([winfo screenheight .] - 100) * .95}]

	set-scale $w $h

	set s		[expr {min($width / $reqw, $height / $reqh)}]

	set width	[expr {int($s * $reqw)}]
	set height	[expr {int($s * $reqh)}]

	wm manage .
	wm geometry . ${width}x${height}

	update

	bind .main <Configure> {::display::set-scale %w %h}
	bind .main <Destroy> {foreach task [after info] {after cancel $task}}

	tick
} ::display} {*}$::argv
