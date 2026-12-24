# UVM Implementation Explanation

## Sequence Item (`axi_transaction.sv`)

The `axi_seq_item` class extends `uvm_sequence_item` and defines the AXI4-Lite transaction fields:

### Fields
- **`addr`** (32-bit): Transaction address
- **`data`** (32-bit): Write data (for write transactions)
- **`we`** (1-bit): Operation selector — `1'b1` = write, `1'b0` = read

### Constraints
- **`c_align`**: `addr[1:0] == 2'b00` — enforces 4-byte alignment (lower 2 bits = 0)
- **`c_range`**: `addr inside {[32'h0000_0000 : 32'h0000_00FC]}` — restricts address to the valid 0x0000–0x00FC range

### Factory Registration
The `` `uvm_object_utils(axi_seq_item) `` macro registers the class with the UVM factory, enabling:
- Factory overrides via `type_id::set_type_override()`
- Object creation via `type_id::create()`
- Automatic field automation for copy/compare/print

### `convert2string()`
Required for `uvm_info` logging and scoreboard mismatch reporting. Formats the transaction as:
```
addr=0x00000004 data=0xDEADBEEF WR
```

---

## Sequences (`axi_sequences.sv`)

Two sequence classes generate constrained transactions:

### `axi_write_seq`
Generates 5 write transactions (`we == 1'b1`):

```systemverilog
repeat (count) begin
    req = axi_seq_item::type_id::create("req");
    start_item(req);
    if (!req.randomize() with { we == 1'b1; })
        `uvm_fatal("RAND", "Write transaction randomize failed")
    `uvm_info("SEQ", $sformatf("Generated: %s", req.convert2string()), UVM_LOW)
    finish_item(req);
end
```

### `axi_read_seq`
Generates 5 read transactions (`we == 1'b0`):

```systemverilog
repeat (count) begin
    req = axi_seq_item::type_id::create("req");
    start_item(req);
    if (!req.randomize() with { we == 1'b0; })
        `uvm_fatal("RAND", "Read transaction randomize failed")
    `uvm_info("SEQ", $sformatf("Generated: %s", req.convert2string()), UVM_LOW)
    finish_item(req);
end
```

### Key Patterns Used

1. **`type_id::create()`** — Factory creation (not `new()`) enables overrides
2. **`start_item(req)`** — Signals sequencer that a new item is starting
3. **`randomize() with {...}`** — Late randomization with inline constraints; return value **always checked**
4. **`uvm_fatal` on failure** — Constraint conflicts are fatal errors, never ignored
5. **`finish_item(req)`** — Sends item to driver and blocks until `item_done()`
6. **`uvm_info` logging** — Uses `convert2string()` for human-readable output

---

## How the Sequence Item Reaches the Sequencer

```
Sequence (body)                          Sequencer (driver side)
─────────────────────────────────────────────────────────────────────
1. create() item                         4. get_next_item() returns item
2. start_item(req)  ──────────────────►  (blocks until item available)
3. randomize()                           5. driver drives the transaction
4. finish_item(req)  ────────────────►  6. item_done() releases sequence
                                         7. driver calls item_done()
```

**Flow:**
1. Sequence creates item via factory
2. `start_item()` registers the item with the sequencer
3. Sequence randomizes with inline constraints
4. `finish_item()` sends item to sequencer's `seq_item_export`
5. Driver (connected to `seq_item_port`) calls `get_next_item()` and receives the item
6. Driver drives protocol signals on the virtual interface
7. Driver calls `seq_item_port.item_done()` — **critical**, otherwise sequence stalls forever

---

## Validation Checklist (from skill)

- [x] `` `uvm_object_utils `` on sequence item
- [x] Factory creation via `type_id::create()`
- [x] `convert2string()` implemented
- [x] `randomize()` return value checked with `uvm_fatal` on failure
- [x] Constraints enforce 4-byte alignment and 0x0000–0x00FC range
- [x] Both read and write sequences generate 5 transactions each
- [x] Each generated transaction printed via `uvm_info`
- [x] No driver, monitor, scoreboard, agent, or environment created (per spec)