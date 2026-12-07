# U is UTC seconds
# T is UTC seconds offset from p(epoch)
# S is a solar cycle (noon = 0.0)
#
# longitude is positive West, the reverse of standard usage
# this keeps rotation and orbital motion positive with respect
# to increasing time
#
# invariant: lon == [sun-position noon]
# rate is the number of seconds in the current solar day

namespace eval ::solar {

# set bracket for specified time at current location
# recalculate table if more than 10 days from previous epoch
#
proc set-bracket T {
	upvar p p
	variable day

	if {abs($T) > 10 * $day} {
		set U [expr {$T + $p(epoch)}]
		reset-time $U [list $p(lat) $p(lon)] $p(planet)
		set T 0.0
	}

	# establish the invariant
	set orbit	[orbit-position $T]
	set ssl		[sun-position $T $orbit]
	set S		[expr {wrap($p(lon) - $ssl)}]

	# find noon and the previous and next midnight
	lassign [get-time $S $T $ssl $p(msd)]	p(noon) p(noond) rate
	lassign [get-time -0.5 $p(noon) $p(lon) $rate]	p(prev) p(prevd)
	lassign [get-time +0.5 $p(noon) $p(lon) $rate]	p(next) p(nextd)

	set p(rate)	[expr {$p(next) - $p(prev)}]
}

# set lat/lon in degrees
#
proc set-loc {param loc} {
	upvar 1 $param	p

	lassign [new-loc $loc] p(lat) p(lon)
	set-bracket $p(noon)
}

# change degrees to internal format: lat = radians, lon = negative cycle
#
proc new-loc loc {
	lassign $loc lat lon
	list [expr {rad(wrap(degree($lat)))}] [expr {wrap(-degree($lon))}]
}

# convert utc time to solar
#
proc get-solar {param utc} {
	upvar 1 $param	p

	set T	[expr {$utc - $p(epoch)}]

	if {$T < $p(prev) || $T > $p(next)} {
		set-bracket $T
		set T	[expr {$utc - $p(epoch)}]
	}

	set S	[expr {[T-to-S $T] + 0.5}]
	set D	[expr {int(([S-to-T 0.0] + $p(epoch)) / $p(msd))}]

	expr {$D + $S}
}

# convert the solar time to utc
#
proc get-utc {param solar} {
	upvar 1 $param	p

	set T	[expr {$solar * $p(msd) - $p(epoch)}]

	if {$T < $p(prev) || $T > $p(next)} {
		set-bracket	$T
	}

	set S	[expr {wrap($solar - 0.5)}]

	expr {round([S-to-T $S] + $p(epoch))}
}

# calculate utc seconds for offset of solar seconds
# only works for relatively small number of seconds
# (i.e. stays mostly within the bracket)
# this will be approximately $seconds * $t(rate) / $t(msd)
#
proc solar-seconds {param solar seconds} {
	upvar 1 $param	p
	variable day

	set S [expr {fmod($solar, 1.0) - 0.5}]
	expr {[S-to-T [expr {$S + $seconds / $day}]] - [S-to-T $S]}
}

#
# return array of current bracket values
#
proc day-info param {
	upvar 1 $param	p
	variable day
	const round	[expr {60.0 * 60.0 * 100.0}]

	set lat		[expr {radian($p(lat))}]
	set lon		[expr {-$p(lon)}]

	set ddd	[expr {round(abs(cyc($lat) * $round)) / $round}]
	set mm	[expr {fmod($ddd, 1.0) * 60.0}]
	set ss	[expr {fmod($mm,  1.0) * 60.0}]
	set dir	[expr {$ddd == 0 ? " " : $lat < 0 ? "S" : "N"}]
	set ddd	[expr {int($ddd)}]
	set mm	[expr {int($mm)}]

	set loc	[format {%3d° %02d' %05.2f" %s} $ddd $mm $ss $dir]\

	set ddd	[expr {round(abs(cyc($lon) * $round)) / $round}]
	set mm	[expr {fmod($ddd, 1.0) * 60.0}]
	set ss	[expr {fmod($mm,  1.0) * 60.0}]
	set dir	[expr {$ddd == 0 ? " " : $lon < 0 ? "W" : "E"}]
	set ddd	[expr {int($ddd)}]
	set mm	[expr {int($mm)}]

	append loc "   " [format {%3d° %02d' %05.2f" %s} $ddd $mm $ss $dir]

	set lat		[expr {cyc($lat)}]
	set lon		[expr {cyc($lon)}]

	dict create\
		planet	$p(planet)\
		msd	$p(msd)\
		lat	$lat\
		lon	$lon\
		loc	$loc\
		tz	[get-tz $lon]\
		noon	[expr {round($p(noon) + $p(epoch))}]\
		day	[expr {int(($p(noon) + $p(epoch)) / $p(msd))}]\
		rate	$p(rate)\
		seconds	$day
}

#
# find the sunrise/sunset from current bracket
#
proc sun-info {param {hor {}}} {
	upvar 1 $param	p
	variable day

	if {$hor eq {}} {
		set hor	$p(hor)
	}

	set H0	[horizon $hor $p(lat) $p(noond)]

	if {$H0 < 0.0} {
		set Hp		0.5
		set sunrise	"no sun"
		set riseT	$p(noon)
		set utcrise	"down"

		set Hn		0.5
		set sunset	"no sun"
		set setT	$p(noon)
		set utcset	"down"
	} else {
		set Hp		[horizon $hor $p(lat) $p(prevd)]
		set Hn		[horizon $hor $p(lat) $p(nextd)]

		if {$Hp > 0.5} {
			set Hp		0.0
			set sunrise	"already up"
			set utcrise	"up"
			set riseT	$p(prev)
		} else {
			if {$Hp < 0} {
				set Hp	$H0
			} else {
				set avg		[expr {($H0 + $Hp) / 2.0}]
				set Hp		[expr {((0.5 - $avg) * $H0
							+ $avg * $Hp) * 2.0}]
			}

			set riseT	[S-to-T [expr {-$Hp}]]
			set Hp		[expr {0.5 - $Hp}]
			set time	[expr {round($Hp * $day)}]

			set sunrise	[clock format $time\
						-format {%I:%M:%S %P}\
						-timezone +0000
					]

			set utcrise	[expr {round($p(epoch) + $riseT)}]
		}

		if {$Hn > 0.5} {
			set Hn		+1.0
			set sunset	"stays up"
			set utcset	"up"
			set setT	$p(next)
		} else {
			if {$Hn < 0} {
				set Hn	$H0
			} else {
				set avg		[expr {($H0 + $Hn) / 2.0}]
				set Hn		[expr {((0.5 - $avg) * $H0
							+ $avg * $Hn) * 2.0}]
			}

			set setT	[S-to-T $Hn]
			set Hn		[expr {0.5 + $Hn}]
			set time	[expr {round($Hn * $day)}]

			set sunset	[clock format $time\
						-format {%I:%M:%S %P}\
						-timezone +0000
					]

			set utcset	[expr {round($p(epoch) + $setT)}]
		}
	}

	dict create\
		sunrise		$Hp\
		sunset		$Hn\
		sunsolar	[expr {($Hn - $Hp) * $day}]\
		sunlight	[expr {$setT - $riseT}]\
		suntimes	[list $sunrise $sunset]\
		utc-rise	$utcrise\
		utc-set		$utcset
}

#
# return an array of values for the specified utc time
#
proc time-info {param utc} {
	upvar 1 $param p
	variable day

	set solar	[get-solar p $utc]
	set time	[expr {int($solar * $day)}]

	dict create\
		solar	$solar\
		utc	[expr {int($utc)}]\
		date	[clock format $time\
				-format {%Y-%m-%d}\
				-timezone +0000
			]\
		time	[clock format $time\
				-format {%I:%M:%S %P}\
				-timezone +0000
			]
}

# convert solar cycle S to T based on current bracket
# 0.0 = noon of current bracket
# S should be in range [-0.5 .. +0.5]
#
proc S-to-T S {
	upvar p p

	set rate [expr {2.0 * ($S < 0 ?
		$p(noon) - $p(prev) : $p(next) - $p(noon))}]

	expr {$p(noon) + $S * $rate}
}

# convert T to solar cycle
# T should be within current bracket
#
proc T-to-S T {
	upvar p p

	set rate [expr {2.0 * ($T < $p(noon) ?
		$p(noon) - $p(prev) : $p(next) - $p(noon))}]

	expr {($T - $p(noon)) / $rate}
}

# get +hhmm style timezone based on current longitude
#
proc get-tz lon {
	set hh		[expr {wrap(degree($lon)) * 24.0}]
	set sign	[expr {$hh < 0 ? "-" : "+"}]
	set mm		[expr {abs(int(fmod($hh, 1.0) * 60.0))}]
	set hh		[expr {abs(int($hh))}]
	format {%s%.2d%.2d} $sign $hh $mm
}}
