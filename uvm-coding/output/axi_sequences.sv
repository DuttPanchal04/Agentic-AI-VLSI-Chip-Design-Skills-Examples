class axi_write_seq extends uvm_sequence #(axi_seq_item);
    `uvm_object_utils(axi_write_seq)

    int unsigned count = 5;

    function new(string name = "axi_write_seq");
        super.new(name);
    endfunction

    task body();
        axi_seq_item req;
        repeat (count) begin
            req = axi_seq_item::type_id::create("req");
            start_item(req);
            if (!req.randomize() with { we == 1'b1; })
                `uvm_fatal("RAND", "Write transaction randomize failed")
            `uvm_info("SEQ", $sformatf("Generated: %s", req.convert2string()), UVM_LOW)
            finish_item(req);
        end
    endtask
endclass


class axi_read_seq extends uvm_sequence #(axi_seq_item);
    `uvm_object_utils(axi_read_seq)

    int unsigned count = 5;

    function new(string name = "axi_read_seq");
        super.new(name);
    endfunction

    task body();
        axi_seq_item req;
        repeat (count) begin
            req = axi_seq_item::type_id::create("req");
            start_item(req);
            if (!req.randomize() with { we == 1'b0; })
                `uvm_fatal("RAND", "Read transaction randomize failed")
            `uvm_info("SEQ", $sformatf("Generated: %s", req.convert2string()), UVM_LOW)
            finish_item(req);
        end
    endtask
endclass