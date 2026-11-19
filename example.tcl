# arguments: lat lon planet
# default location is where the CERL Music Group and PLATO project
# were located on the University of Illinois Campus
#
package require solar

proc ::solar::show-time v {
	set sign [expr {($v < 0) ? "-" : "+"}]
	set v [expr {abs($v)}]
	set seconds [expr {fmod($v, 60)}]
	set v [expr {int($v) / 60}]
	set minutes [expr {$v % 60}]
	set hours [expr {$v / 60}]

	format {%s%.2d:%.2d:%06.3f} $sign $hours $minutes $seconds
}

apply {{{lat	+40.11206925115134}
	{lon	-88.22634304261705}
	{time now}
	{planet earth}} {

	set-init-loc p $lat $lon [clock scan $time] $planet

	puts $p(version)
	puts [clock format $p(epoch) -timezone UTC]

	array set t [time-info p $p(epoch)]
	array set t [day-info p]
	array set t [sun-info p]

	puts [format {%-6s %s} $t(planet) $t(loc)]

	set orbit $p(orbit)
	puts [format {orbit: %3.9f  SSL: %3.9f}\
		[expr {deg(radian($orbit))}]\
		[expr {[sun-position 0 $orbit] * 360.0}]
	]

	puts [format {current solar day: %s}\
		[show-time $t(rate)]
	]

	puts [format {solar day ratio: %1.8f} [expr {$t(rate) / $t(msd)}]]

	puts "current solar time   $t(date) $t(time)"
	puts "local solar noon    [clock format $t(noon)]"
	puts "sunrise/sunset      $t(suntimes)"

	set sunrise	[get-utc p [expr {$t(day) + $t(sunrise)}]]
	set sunset	[get-utc p [expr {$t(day) + $t(sunset)}]]
	set daylight	[expr {($t(sunset) - $t(sunrise)) * $t(seconds)}]

	puts "sunrise             [clock format [expr {round($sunrise)}]]"
	puts "sunset              [clock format [expr {round($sunset)}]]"
	puts "daylight (solar)    [show-time $daylight]"
	puts "daylight (utc)      [show-time $t(sunlight)]"

	puts "noon (solar mean)  \
		[clock format $t(noon) -timezone $t(tz)]"

	puts "current local time \
		[clock format $p(epoch)]"

	puts "current  UTC  time \
		[clock format $p(epoch) -timezone UTC]"
} ::solar} {*}$::argv
