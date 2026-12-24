`default_nettype none

// ============================================================================
// Optimized ALU — Single-Cycle Operations Only
// ============================================================================
// Supported operations (all single-cycle):
//   ADD, SUB, MUL, AND, OR, XOR, SHL, SHR
// Division and modulo are EXCLUDED — they require multi-cycle implementation.
// See divider_iterative.sv for a separate multi-cycle divider module.
// ============================================================================

module alu_optimized #(
    parameter int DATA_W = 8,
    parameter int RESULT_W = 2 * DATA_W   // Full precision for multiply
) (
    input  logic                  clk,
    input  logic                  rst_n,       // Asynchronous active-low reset
    input  logic                  valid_in,    // Input handshake
    input  logic [DATA_W-1:0]     a,
    input  logic [DATA_W-1:0]     b,
    input  logic [3:0]            opcode,      // Operation select
    output logic [RESULT_W-1:0]   result,
    output logic                  valid_out,   // Output handshake (1-cycle latency)
    output logic                  overflow     // Overflow flag for add/sub
);

    // -------------------------------------------------------------------------
    // Opcode Encoding
    // -------------------------------------------------------------------------
    typedef enum logic [3:0] {
        OP_ADD  = 4'h0,
        OP_SUB  = 4'h1,
        OP_MUL  = 4'h2,
        OP_AND  = 4'h3,
        OP_OR   = 4'h4,
        OP_XOR  = 4'h5,
        OP_SHL  = 4'h6,
        OP_SHR  = 4'h7,
        OP_NOP  = 4'hF
    } opcode_e;

    // -------------------------------------------------------------------------
    // Combinational ALU Core
    // -------------------------------------------------------------------------
    // Default assignments prevent latch inference on all outputs
    logic [RESULT_W-1:0] result_comb;
    logic                overflow_comb;

    always_comb begin
        // Defaults — critical for latch prevention
        result_comb   = '0;
        overflow_comb = 1'b0;

        unique case (opcode_e'(opcode))
            OP_ADD: begin
                // Sign-extend for signed overflow detection
                logic signed [DATA_W:0] a_ext, b_ext, sum_ext;
                a_ext   = {a[DATA_W-1], a};
                b_ext   = {b[DATA_W-1], b};
                sum_ext = a_ext + b_ext;
                result_comb   = sum_ext[DATA_W-1:0];
                overflow_comb = sum_ext[DATA_W] ^ sum_ext[DATA_W-1]; // Signed overflow
            end

            OP_SUB: begin
                logic signed [DATA_W:0] a_ext, b_ext, diff_ext;
                a_ext    = {a[DATA_W-1], a};
                b_ext    = {b[DATA_W-1], b};
                diff_ext = a_ext - b_ext;
                result_comb   = diff_ext[DATA_W-1:0];
                overflow_comb = diff_ext[DATA_W] ^ diff_ext[DATA_W-1];
            end

            OP_MUL: begin
                // Force DSP inference where available
                // $signed ensures signed multiply; for unsigned, use a * b directly
                (* use_dsp = "yes" *)
                logic signed [RESULT_W-1:0] product_signed;
                product_signed = $signed(a) * $signed(b);
                result_comb = product_signed;
            end

            OP_AND: begin
                result_comb = a & b;
            end

            OP_OR: begin
                result_comb = a | b;
            end

            OP_XOR: begin
                result_comb = a ^ b;
            end

            OP_SHL: begin
                // Shift left by b[2:0] (max 7 for 8-bit)
                result_comb = a << b[2:0];
            end

            OP_SHR: begin
                // Logical shift right
                result_comb = a >> b[2:0];
            end

            OP_NOP: begin
                result_comb = '0;
            end

            default: begin
                // Synthesis pragmas: unique case ensures all legal opcodes covered
                // Default catches illegal opcodes — outputs zero
                result_comb = '0;
            end
        endcase
    end

    // -------------------------------------------------------------------------
    // Output Register Stage (1-cycle latency)
    // -------------------------------------------------------------------------
    // Canonical async active-low reset form
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            result     <= '0;
            valid_out  <= 1'b0;
            overflow   <= 1'b0;
        end else begin
            result     <= result_comb;
            valid_out  <= valid_in;
            overflow   <= overflow_comb;
        end
    end

endmodule

`default_nettype wire


// ============================================================================
// Multi-Cycle Iterative Divider (Separate Module)
// ============================================================================
// Restoring division algorithm — 1 cycle per bit
// Latency: DATA_W cycles for DIV, DATA_W cycles for MOD
// ============================================================================

module divider_iterative #(
    parameter int DATA_W = 8
) (
    input  logic                  clk,
    input  logic                  rst_n,
    input  logic                  req_valid,    // Request handshake
    input  logic [DATA_W-1:0]     dividend,
    input  logic [DATA_W-1:0]     divisor,
    input  logic                  is_modulo,    // 1 = modulo, 0 = divide
    output logic                  req_ready,    // Ready to accept new request
    output logic                  resp_valid,   // Response handshake
    output logic [DATA_W-1:0]     quotient,
    output logic [DATA_W-1:0]     remainder,
    output logic                  div_by_zero   // Asserted when divisor == 0
);

    typedef enum logic [1:0] {
        S_IDLE   = 2'b00,
        S_COMPUTE = 2'b01,
        S_DONE   = 2'b10
    } state_e;

    state_e state, state_n;

    logic [$clog2(DATA_W+1)-1:0] bit_cnt, bit_cnt_n;
    logic [2*DATA_W-1:0]         rem_reg, rem_reg_n;   // Double-width remainder
    logic [DATA_W-1:0]           quot_reg, quot_reg_n;
    logic [DATA_W-1:0]           div_reg;

    // Combinational next-state logic
    always_comb begin
        state_n     = state;
        bit_cnt_n   = bit_cnt;
        rem_reg_n   = rem_reg;
        quot_reg_n  = quot_reg;
        req_ready   = 1'b0;
        resp_valid  = 1'b0;
        div_by_zero = 1'b0;

        unique case (state)
            S_IDLE: begin
                req_ready = 1'b1;
                if (req_valid) begin
                    if (divisor == '0) begin
                        div_by_zero = 1'b1;
                        resp_valid  = 1'b1;
                        state_n     = S_IDLE;
                    end else begin
                        // Initialize: remainder = dividend, quotient = 0
                        rem_reg_n  = {{DATA_W{1'b0}}, dividend};
                        quot_reg_n = '0;
                        div_reg    = divisor;
                        bit_cnt_n  = DATA_W;
                        state_n    = S_COMPUTE;
                    end
                end
            end

            S_COMPUTE: begin
                // Restoring division step: trial subtraction
                logic [2*DATA_W-1:0] trial_rem;
                logic                subtract_ok;

                trial_rem   = {rem_reg[2*DATA_W-2:0], 1'b0} - { {DATA_W{1'b0}}, div_reg };
                subtract_ok = ~trial_rem[2*DATA_W-1];  // MSB = 0 means positive

                if (subtract_ok) begin
                    rem_reg_n  = trial_rem;
                    quot_reg_n = {quot_reg[DATA_W-2:0], 1'b1};
                end else begin
                    rem_reg_n  = {rem_reg[2*DATA_W-2:0], 1'b0};
                    quot_reg_n = {quot_reg[DATA_W-2:0], 1'b0};
                end

                bit_cnt_n = bit_cnt - 1;

                if (bit_cnt == 1) begin
                    state_n = S_DONE;
                end
            end

            S_DONE: begin
                resp_valid = 1'b1;
                if (is_modulo) begin
                    // For modulo, return remainder
                    quotient  = '0;
                    remainder = rem_reg[DATA_W-1:0];
                end else begin
                    // For divide, return quotient
                    quotient  = quot_reg;
                    remainder = rem_reg[DATA_W-1:0];
                end
                state_n = S_IDLE;
            end

            default: state_n = S_IDLE;
        endcase
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= S_IDLE;
            bit_cnt   <= '0;
            rem_reg   <= '0;
            quot_reg  <= '0;
            div_reg   <= '0;
        end else begin
            state     <= state_n;
            bit_cnt   <= bit_cnt_n;
            rem_reg   <= rem_reg_n;
            quot_reg  <= quot_reg_n;
            if (state == S_IDLE && req_valid && divisor != '0) begin
                div_reg <= divisor;
            end
        end
    end

    assign quotient  = (state == S_DONE && !is_modulo) ? quot_reg : '0;
    assign remainder = (state == S_DONE) ? rem_reg[DATA_W-1:0] : '0;

endmodule

`default_nettype wire