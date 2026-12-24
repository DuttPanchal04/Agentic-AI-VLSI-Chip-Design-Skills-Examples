# Tcl script to dump waveform data from VCD
puts "=== Pipeline Waveform Data ==="
puts ""

# Get all signals in the design
set signals [gtkwave::getSignals]
foreach sig $signals {
    puts "Signal: $sig"
}

# Dump specific signals of interest
set clk [gtkwave::getSignalByName "clk"]
set rst_n [gtkwave::getSignalByName "rst_n"]
set valid_in [gtkwave::getSignalByName "valid_in"]
set data_in [gtkwave::getSignalByName "data_in"]
set valid_out [gtkwave::getSignalByName "valid_out"]
set data_out [gtkwave::getSignalByName "data_out"]

puts "\n=== Key Signal Values Over Time ==="
foreach t [gtkwave::getTimePoints] {
    set cv [gtkwave::getValueAtTime $clk $t]
    set rv [gtkwave::getValueAtTime $rst_n $t]
    set vvi [gtkwave::getValueAtTime $valid_in $t]
    set di [gtkwave::getValueAtTime $data_in $t]
    set vvo [gtkwave::getValueAtTime $valid_out $t]
    set do [gtkwave::getValueAtTime $data_out $t]
    puts "Time $t: clk=$cv rst_n=$rv valid_in=$vvi data_in=$di valid_out=$vvo data_out=$do"
}

exit