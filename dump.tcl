# additional display routines
#
namespace eval ::solar {

# dump display routines
# just display the string
proc show-string s {
	format {%s} $s
}

# value is a UTC Unix time value, display as a UTC date/time
proc show-date v {
	clock format [expr {round($v)}]\
		-format {%Y-%m-%d %H:%M:%S} -gmt true
}

#value is a UTC offset from epoch - display as YYYY/MM/DD HH:MM:SS +zzzz
proc show-date-time v {
	upvar p p

	clock format [expr {round($p(epoch) + $v)}]\
		-timezone [get-tz $p(lon)] -format {%Y-%m-%d %H:%M:%S %z}
}

#value is a solar time
proc show-solar v {
	upvar p p
	variable day

	clock format [expr {round($v * $day)}]\
		-format {%Y-%m-%d %H:%M:%S}\
		-timezone +0000
}

# value is a UTC offset from epoch, display as UTC date/time
proc show-delta delta {
	upvar p p

	show-date [expr {$p(epoch) + $delta}]
}

# value is a UTC interval, display as +HH:MM:SS.SSS
proc show-time v {
	set sign [expr {($v < 0) ? "-" : "+"}]
	set v [expr {abs($v)}]
	set seconds [expr {fmod($v, 60)}]
	set v [expr {int($v) / 60}]
	set minutes [expr {$v % 60}]
	set hours [expr {$v / 60}]

	format {%s%.2d:%.2d:%06.3f} $sign $hours $minutes $seconds
}

# show HH:MM:SS difference from local noon
proc show-offset v {
	upvar p p

	show-time [expr {$v - $p(noon)}]
}

# value is a UTC interval, display as solar days
# display as standard 24-hour days as well if different
proc show-days v {
	upvar p p
	variable day

	if {$p(msd) != $day} {
		format {%.3f (%.3f)}\
			[expr {$v / $p(msd)}]\
			[expr {$v / $day}
		]
	} {
		format {%.3f} [expr {$v / $p(msd)}]
	}
}


# just a number
proc show-number v {
	format {%f} $v
}

# value is in cycles, convert to degrees in range [0 ..360)
proc show-degree v {
	format {%f} [expr {deg($v)}]
}

# value is in cycles, convert to degrees in range [-180 .. 180]
proc show-cycle v {
	format {%f} [expr {wrap($v) * 360.0}]
}

# value is in radians, convert to degrees
proc show-radian v {
	format {%f} [expr {cyc(radian($v))}]
}

# value is in cycles, normalize and display
proc show-frac v {
	format {%f} [expr {wrap($v)}]
}

proc dump {{param p}} {
	upvar $param p

	foreach {name conv} {
		version	string
		epoch	date
		planet	string
		orbit	days
		msd	time
		sidereal time
		e	number

		obl	degree
		peri	degree
		M0	cycle
		W	frac

		hor	radian

		prev	offset
		noon	delta
		next	offset
		prevd	radian
		noond	radian
		nextd	radian
		rate	time
		lat	radian
		lon	cycle
	} {
		if {[info exists p($name)]} {
			set display [show-$conv $p($name)]
		} {
			set display -----
		}
		puts [format {%-10s%s} $name $display]
	}
}}
