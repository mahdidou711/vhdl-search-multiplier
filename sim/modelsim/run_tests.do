# Self-checking regression for searchx and mult_shift_add, for ModelSim.
#
# Usage, from the repository root:
#   vsim -c -do sim/modelsim/run_tests.do
#
# A test fails when its testbench raises an assertion of severity "error" or
# higher; the run stops at the first one. The exit code is 0 when both tests
# pass, 1 on a test or tool failure, and 2 when the script is not started from
# the repository root.

onerror {quit -f -code 1}

if {![file exists rtl/searchx.vhd]} {
    echo "error: run this script from the repository root"
    quit -f -code 2
}

if {[file exists work]} {
    vdel -lib work -all
}
vlib work
vmap work work

# RTL, testbenches, then the DE1 wrappers (compiled only, not simulated)
foreach source_file {
    rtl/searchx.vhd
    rtl/mult_shift_add.vhd
    tb/tb_searchx.vhd
    tb/tb_mult_shift_add.vhd
    fpga/de1/search/search_de1_top.vhd
    fpga/de1/multiplier/multiplier_de1_top.vhd
} {
    vcom -93 -work work $source_file
}

set tests {tb_searchx tb_mult_shift_add}
set failed {}

foreach test $tests {
    echo "=== $test ==="
    vsim -quiet work.$test

    # Break on severity "error" and above, then continue with this script
    set BreakOnAssertion 2
    set test_failed 0
    onbreak {set test_failed 1; resume}
    run -all
    quit -sim

    if {$test_failed} {
        lappend failed $test
        echo "\[FAIL\] $test"
    } else {
        echo "\[PASS\] $test"
    }
}

set total [llength $tests]
set errors [llength $failed]
echo "Summary: [expr {$total - $errors}] passed, $errors failed"

if {$errors != 0} {
    echo "RESULT: FAIL ($failed)"
    quit -f -code 1
}
echo "RESULT: OK"
quit -f -code 0
