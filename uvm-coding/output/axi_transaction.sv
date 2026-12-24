class axi_seq_item extends uvm_sequence_item;
    `uvm_object_utils(axi_seq_item)

    rand logic [31:0] addr;
    rand logic [31:0] data;
    rand logic        we;

    constraint c_align { addr[1:0] == 2'b00; }
    constraint c_range { addr inside {[32'h0000_0000 : 32'h0000_00FC]}; }

    function new(string name = "axi_seq_item");
        super.new(name);
    endfunction

    function string convert2string();
        return $sformatf("addr=0x%08h data=0x%08h %s", addr, data, we ? "WR" : "RD");
    endfunction
endclass