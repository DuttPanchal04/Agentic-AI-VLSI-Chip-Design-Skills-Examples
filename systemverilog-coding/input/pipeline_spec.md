
PROJECT: Parameterized N-Stage Data Pipeline

OBJECTIVE:

Design a reusable SystemVerilog pipeline module whose
number of stages and data width are configurable.

PARAMETERS:

- WIDTH: Data width. Default = 8.
- STAGES: Number of pipeline stages. Default = 4.

INPUTS:

- clk: Clock
- rst_n: Active-low asynchronous reset
- valid_in: Indicates valid input data
- data_in: Input data [WIDTH-1:0]

OUTPUTS:

- valid_out: Indicates valid output data
- data_out: Output data [WIDTH-1:0]

FUNCTIONAL REQUIREMENTS:

1. Data must move through the pipeline on each rising
   clock edge.

2. valid_in must propagate alongside its corresponding
   data through all pipeline stages.

3. After STAGES clock cycles, input data must appear
   at the output with valid_out asserted.

4. When valid_in is low, the corresponding pipeline
   stage must contain invalid data.

5. All pipeline stages must reset when rst_n is low.

6. The number of stages and data width must be
   configurable through parameters.

DESIGN CONSTRAINTS:

- Use SystemVerilog.
- Use a generate-for construct for pipeline stages.
- Use a packed struct to group valid and data fields.
- Use synthesizable RTL.
- Include parameter validation.
- Do not implement ready/backpressure logic.
- Do not use vendor-specific IP.

DESIGN TARGET:

The module must support different WIDTH and STAGES
parameter configurations.
