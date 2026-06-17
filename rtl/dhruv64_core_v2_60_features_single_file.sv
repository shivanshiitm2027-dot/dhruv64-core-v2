// ============================================================================
// DHRUV64 CORE V2 - 60 Feature Single-File SystemVerilog Project
// Author/Project: Shivanshu Yadav - DHRUV64 CORE V2
// Description:
//   Educational/portfolio 64-bit RISC-style CPU/SoC RTL scaffold.
//   This single file contains CPU core, datapath, control, memory, AXI/DMA
//   scaffold, peripherals, interrupt/CSR/watchdog/debug blocks.
//
// IMPORTANT:
//   This is a complete synthesizable learning scaffold, not a commercial
//   verified processor. Start simulation/synthesis from this file, then improve
//   each module one-by-one.
//
// Suggested Vivado top module:
//   dhruv64_soc_top
// ============================================================================

`timescale 1ns/1ps

// ============================================================================
// Feature Map: 60 Planned/Represented Features
// ============================================================================
// 01 64-bit datapath
// 02 32 x 64-bit register file
// 03 2 read ports + 1 write port
// 04 x0 hardwired zero
// 05 64-bit ALU
// 06 ADD
// 07 SUB
// 08 AND
// 09 OR
// 10 XOR
// 11 SLL
// 12 SRL
// 13 SRA
// 14 SLT
// 15 SLTU
// 16 Zero flag
// 17 Carry flag
// 18 Overflow flag
// 19 Negative flag
// 20 Basic core top
// 21 Instruction decoder
// 22 Control unit
// 23 ALU operation control
// 24 Register write enable control
// 25 Immediate generator
// 26 Opcode decode
// 27 funct3 decode
// 28 funct7 decode
// 29 Program counter
// 30 PC + 4 logic
// 31 Instruction memory
// 32 Data memory
// 33 Load support
// 34 Store support
// 35 Memory address generation
// 36 BRAM-style memory interface
// 37 Branch decision logic
// 38 Jump support
// 39 Branch target calculation
// 40 PC select mux
// 41 5-stage pipeline scaffold
// 42 IF/ID pipeline register
// 43 ID/EX pipeline register
// 44 EX/MEM pipeline register
// 45 MEM/WB pipeline register
// 46 Stall control
// 47 Flush control
// 48 Hazard detection unit
// 49 Forwarding unit
// 50 Instruction cache concept
// 51 Data cache concept
// 52 Cache enable/disable control
// 53 BRAM controller interface
// 54 AXI4-Lite slave interface
// 55 AXI4 master scaffold
// 56 AXI interconnect support concept
// 57 AXI DMA support
// 58 DMA read channel
// 59 DMA write channel
// 60 Memory-mapped peripheral system
//
// Extra SoC blocks included:
// UART debug, SPI master stub, I2C master stub, GPIO, PWM, timer,
// interrupt controller, CSR/status registers, watchdog, debug/status block,
// FPGA timing/STA-ready top ports.
// ============================================================================


// ============================================================================
// Common Definitions
// ============================================================================
package dhruv64_pkg;
    parameter int XLEN       = 64;
    parameter int REG_COUNT  = 32;
    parameter int REG_AW     = 5;
    parameter int IMEM_DEPTH = 256;
    parameter int DMEM_DEPTH = 256;

    localparam logic [3:0] ALU_ADD  = 4'd0;
    localparam logic [3:0] ALU_SUB  = 4'd1;
    localparam logic [3:0] ALU_AND  = 4'd2;
    localparam logic [3:0] ALU_OR   = 4'd3;
    localparam logic [3:0] ALU_XOR  = 4'd4;
    localparam logic [3:0] ALU_SLL  = 4'd5;
    localparam logic [3:0] ALU_SRL  = 4'd6;
    localparam logic [3:0] ALU_SRA  = 4'd7;
    localparam logic [3:0] ALU_SLT  = 4'd8;
    localparam logic [3:0] ALU_SLTU = 4'd9;
    localparam logic [3:0] ALU_PASS = 4'd10;

    localparam logic [6:0] OPCODE_RTYPE  = 7'b0110011;
    localparam logic [6:0] OPCODE_ITYPE  = 7'b0010011;
    localparam logic [6:0] OPCODE_LOAD   = 7'b0000011;
    localparam logic [6:0] OPCODE_STORE  = 7'b0100011;
    localparam logic [6:0] OPCODE_BRANCH = 7'b1100011;
    localparam logic [6:0] OPCODE_JAL    = 7'b1101111;
    localparam logic [6:0] OPCODE_JALR   = 7'b1100111;
    localparam logic [6:0] OPCODE_LUI    = 7'b0110111;
    localparam logic [6:0] OPCODE_AUIPC  = 7'b0010111;
endpackage


// ============================================================================
// 1) 32 x 64 Register File: 2R1W, x0 zero, bypass read-after-write
// ============================================================================
module dhruv64_register_file #(
    parameter DATA_WIDTH = 64,
    parameter ADDR_WIDTH = 5,
    parameter REG_COUNT  = 32
)(
    input  logic                  clk,
    input  logic                  rst_n,

    input  logic                  we,
    input  logic [ADDR_WIDTH-1:0] waddr,
    input  logic [DATA_WIDTH-1:0] wdata,

    input  logic [ADDR_WIDTH-1:0] raddr1,
    input  logic [ADDR_WIDTH-1:0] raddr2,

    output logic [DATA_WIDTH-1:0] rdata1,
    output logic [DATA_WIDTH-1:0] rdata2
);
    logic [DATA_WIDTH-1:0] regs [0:REG_COUNT-1];
    integer i;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < REG_COUNT; i = i + 1) regs[i] <= '0;
        end else begin
            if (we && (waddr != '0)) regs[waddr] <= wdata;
            regs[0] <= '0;
        end
    end

    always_comb begin
        if (raddr1 == '0) rdata1 = '0;
        else if (we && (waddr == raddr1) && (waddr != '0)) rdata1 = wdata;
        else rdata1 = regs[raddr1];
    end

    always_comb begin
        if (raddr2 == '0) rdata2 = '0;
        else if (we && (waddr == raddr2) && (waddr != '0)) rdata2 = wdata;
        else rdata2 = regs[raddr2];
    end
endmodule


// ============================================================================
// 2) 64-bit ALU with arithmetic/logic/shift/compare and flags
// ============================================================================
module dhruv64_alu (
    input  logic [63:0] a,
    input  logic [63:0] b,
    input  logic [3:0]  alu_op,

    output logic [63:0] result,
    output logic        zero,
    output logic        carry,
    output logic        overflow,
    output logic        negative
);
    import dhruv64_pkg::*;

    logic [64:0] add_ext;
    logic [64:0] sub_ext;

    always_comb begin
        add_ext  = {1'b0, a} + {1'b0, b};
        sub_ext  = {1'b0, a} - {1'b0, b};

        result   = 64'd0;
        carry    = 1'b0;
        overflow = 1'b0;

        unique case (alu_op)
            ALU_ADD: begin
                result   = add_ext[63:0];
                carry    = add_ext[64];
                overflow = (~(a[63] ^ b[63])) & (a[63] ^ add_ext[63]);
            end
            ALU_SUB: begin
                result   = sub_ext[63:0];
                carry    = sub_ext[64];
                overflow = (a[63] ^ b[63]) & (a[63] ^ sub_ext[63]);
            end
            ALU_AND:  result = a & b;
            ALU_OR:   result = a | b;
            ALU_XOR:  result = a ^ b;
            ALU_SLL:  result = a << b[5:0];
            ALU_SRL:  result = a >> b[5:0];
            ALU_SRA:  result = $signed(a) >>> b[5:0];
            ALU_SLT:  result = ($signed(a) < $signed(b)) ? 64'd1 : 64'd0;
            ALU_SLTU: result = (a < b) ? 64'd1 : 64'd0;
            ALU_PASS: result = b;
            default:  result = 64'd0;
        endcase
    end

    assign zero     = (result == 64'd0);
    assign negative = result[63];
endmodule


// ============================================================================
// 3) Program Counter with stall/flush/redirect
// ============================================================================
module dhruv64_pc (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        stall,
    input  logic        redirect_en,
    input  logic [63:0] redirect_pc,
    output logic [63:0] pc,
    output logic [63:0] pc_plus4
);
    assign pc_plus4 = pc + 64'd4;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) pc <= 64'd0;
        else if (!stall) begin
            if (redirect_en) pc <= redirect_pc;
            else             pc <= pc_plus4;
        end
    end
endmodule


// ============================================================================
// 4) Immediate Generator for RISC-style formats
// ============================================================================
module dhruv64_imm_gen (
    input  logic [31:0] instr,
    output logic [63:0] imm_i,
    output logic [63:0] imm_s,
    output logic [63:0] imm_b,
    output logic [63:0] imm_u,
    output logic [63:0] imm_j
);
    assign imm_i = {{52{instr[31]}}, instr[31:20]};
    assign imm_s = {{52{instr[31]}}, instr[31:25], instr[11:7]};
    assign imm_b = {{51{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
    assign imm_u = {{32{instr[31]}}, instr[31:12], 12'd0};
    assign imm_j = {{43{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0};
endmodule


// ============================================================================
// 5) Control Unit / Instruction Decoder
// ============================================================================
module dhruv64_control_unit (
    input  logic [31:0] instr,

    output logic [6:0]  opcode,
    output logic [4:0]  rd,
    output logic [2:0]  funct3,
    output logic [4:0]  rs1,
    output logic [4:0]  rs2,
    output logic [6:0]  funct7,

    output logic        reg_write,
    output logic        mem_read,
    output logic        mem_write,
    output logic        mem_to_reg,
    output logic        alu_src_imm,
    output logic        branch,
    output logic        jump,
    output logic [3:0]  alu_op,
    output logic [1:0]  imm_sel
);
    import dhruv64_pkg::*;

    assign opcode = instr[6:0];
    assign rd     = instr[11:7];
    assign funct3 = instr[14:12];
    assign rs1    = instr[19:15];
    assign rs2    = instr[24:20];
    assign funct7 = instr[31:25];

    always_comb begin
        reg_write   = 1'b0;
        mem_read    = 1'b0;
        mem_write   = 1'b0;
        mem_to_reg  = 1'b0;
        alu_src_imm = 1'b0;
        branch      = 1'b0;
        jump        = 1'b0;
        alu_op      = ALU_ADD;
        imm_sel     = 2'd0;

        unique case (opcode)
            OPCODE_RTYPE: begin
                reg_write = 1'b1;
                unique case ({funct7, funct3})
                    {7'b0000000, 3'b000}: alu_op = ALU_ADD;
                    {7'b0100000, 3'b000}: alu_op = ALU_SUB;
                    {7'b0000000, 3'b111}: alu_op = ALU_AND;
                    {7'b0000000, 3'b110}: alu_op = ALU_OR;
                    {7'b0000000, 3'b100}: alu_op = ALU_XOR;
                    {7'b0000000, 3'b001}: alu_op = ALU_SLL;
                    {7'b0000000, 3'b101}: alu_op = ALU_SRL;
                    {7'b0100000, 3'b101}: alu_op = ALU_SRA;
                    {7'b0000000, 3'b010}: alu_op = ALU_SLT;
                    {7'b0000000, 3'b011}: alu_op = ALU_SLTU;
                    default: alu_op = ALU_ADD;
                endcase
            end

            OPCODE_ITYPE: begin
                reg_write   = 1'b1;
                alu_src_imm = 1'b1;
                imm_sel     = 2'd0;
                unique case (funct3)
                    3'b000: alu_op = ALU_ADD;
                    3'b111: alu_op = ALU_AND;
                    3'b110: alu_op = ALU_OR;
                    3'b100: alu_op = ALU_XOR;
                    3'b010: alu_op = ALU_SLT;
                    3'b011: alu_op = ALU_SLTU;
                    3'b001: alu_op = ALU_SLL;
                    3'b101: alu_op = (funct7 == 7'b0100000) ? ALU_SRA : ALU_SRL;
                    default: alu_op = ALU_ADD;
                endcase
            end

            OPCODE_LOAD: begin
                reg_write   = 1'b1;
                mem_read    = 1'b1;
                mem_to_reg  = 1'b1;
                alu_src_imm = 1'b1;
                imm_sel     = 2'd0;
                alu_op      = ALU_ADD;
            end

            OPCODE_STORE: begin
                mem_write   = 1'b1;
                alu_src_imm = 1'b1;
                imm_sel     = 2'd1;
                alu_op      = ALU_ADD;
            end

            OPCODE_BRANCH: begin
                branch  = 1'b1;
                imm_sel = 2'd2;
                alu_op  = ALU_SUB;
            end

            OPCODE_JAL, OPCODE_JALR: begin
                reg_write = 1'b1;
                jump      = 1'b1;
                imm_sel   = (opcode == OPCODE_JAL) ? 2'd3 : 2'd0;
                alu_op    = ALU_ADD;
            end

            OPCODE_LUI, OPCODE_AUIPC: begin
                reg_write   = 1'b1;
                alu_src_imm = 1'b1;
                imm_sel     = 2'd3;
                alu_op      = ALU_PASS;
            end

            default: begin
                reg_write = 1'b0;
            end
        endcase
    end
endmodule


// ============================================================================
// 6) Branch / Jump Unit
// ============================================================================
module dhruv64_branch_unit (
    input  logic [63:0] pc,
    input  logic [63:0] rs1_data,
    input  logic [63:0] rs2_data,
    input  logic [63:0] imm_b,
    input  logic [63:0] imm_j,
    input  logic [63:0] imm_i,
    input  logic [2:0]  funct3,
    input  logic        branch,
    input  logic        jump,
    input  logic        jalr,
    output logic        redirect_en,
    output logic [63:0] redirect_pc
);
    logic branch_taken;

    always_comb begin
        branch_taken = 1'b0;
        unique case (funct3)
            3'b000: branch_taken = (rs1_data == rs2_data);                  // BEQ
            3'b001: branch_taken = (rs1_data != rs2_data);                  // BNE
            3'b100: branch_taken = ($signed(rs1_data) < $signed(rs2_data)); // BLT
            3'b101: branch_taken = ($signed(rs1_data) >= $signed(rs2_data));// BGE
            3'b110: branch_taken = (rs1_data < rs2_data);                   // BLTU
            3'b111: branch_taken = (rs1_data >= rs2_data);                  // BGEU
            default: branch_taken = 1'b0;
        endcase

        redirect_en = (branch && branch_taken) || jump;

        if (jump && jalr)      redirect_pc = (rs1_data + imm_i) & ~64'd1;
        else if (jump)         redirect_pc = pc + imm_j;
        else if (branch_taken) redirect_pc = pc + imm_b;
        else                   redirect_pc = pc + 64'd4;
    end
endmodule


// ============================================================================
// 7) Instruction Memory - BRAM-style ROM/RAM scaffold
// ============================================================================
module dhruv64_instruction_memory #(
    parameter DEPTH = 256
)(
    input  logic        clk,
    input  logic [63:0] addr,
    output logic [31:0] instr
);
    logic [31:0] mem [0:DEPTH-1];
    logic [$clog2(DEPTH)-1:0] word_addr;

    assign word_addr = addr[2 +: $clog2(DEPTH)];

    initial begin
        integer k;
        for (k = 0; k < DEPTH; k = k + 1) mem[k] = 32'h0000_0013; // NOP: ADDI x0,x0,0
    end

    always_ff @(posedge clk) begin
        instr <= mem[word_addr];
    end
endmodule


// ============================================================================
// 8) Data Memory - BRAM-style, 64-bit word memory
// ============================================================================
module dhruv64_data_memory #(
    parameter DEPTH = 256
)(
    input  logic        clk,
    input  logic        mem_read,
    input  logic        mem_write,
    input  logic [63:0] addr,
    input  logic [63:0] write_data,
    output logic [63:0] read_data
);
    logic [63:0] mem [0:DEPTH-1];
    logic [$clog2(DEPTH)-1:0] word_addr;

    assign word_addr = addr[3 +: $clog2(DEPTH)];

    initial begin
        integer k;
        for (k = 0; k < DEPTH; k = k + 1) mem[k] = 64'd0;
    end

    always_ff @(posedge clk) begin
        if (mem_write) mem[word_addr] <= write_data;
        if (mem_read)  read_data <= mem[word_addr];
    end
endmodule


// ============================================================================
// 9) Load/Store Unit - address generation + memory controls
// ============================================================================
module dhruv64_load_store_unit (
    input  logic [63:0] base_addr,
    input  logic [63:0] imm,
    input  logic [63:0] store_data_in,
    input  logic        mem_read_in,
    input  logic        mem_write_in,
    output logic [63:0] mem_addr,
    output logic [63:0] store_data_out,
    output logic        mem_read_out,
    output logic        mem_write_out
);
    assign mem_addr       = base_addr + imm;
    assign store_data_out = store_data_in;
    assign mem_read_out   = mem_read_in;
    assign mem_write_out  = mem_write_in;
endmodule


// ============================================================================
// 10) Pipeline Registers - IF/ID, ID/EX, EX/MEM, MEM/WB scaffold
// ============================================================================
module dhruv64_if_id_reg (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        stall,
    input  logic        flush,
    input  logic [63:0] pc_in,
    input  logic [31:0] instr_in,
    output logic [63:0] pc_out,
    output logic [31:0] instr_out
);
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n || flush) begin
            pc_out <= 64'd0;
            instr_out <= 32'h0000_0013;
        end else if (!stall) begin
            pc_out <= pc_in;
            instr_out <= instr_in;
        end
    end
endmodule

module dhruv64_id_ex_reg (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        flush,
    input  logic [63:0] pc_in,
    input  logic [63:0] rs1_data_in,
    input  logic [63:0] rs2_data_in,
    input  logic [63:0] imm_in,
    input  logic [4:0]  rs1_in,
    input  logic [4:0]  rs2_in,
    input  logic [4:0]  rd_in,
    input  logic [3:0]  alu_op_in,
    input  logic        reg_write_in,
    input  logic        mem_read_in,
    input  logic        mem_write_in,
    input  logic        mem_to_reg_in,
    input  logic        alu_src_imm_in,

    output logic [63:0] pc_out,
    output logic [63:0] rs1_data_out,
    output logic [63:0] rs2_data_out,
    output logic [63:0] imm_out,
    output logic [4:0]  rs1_out,
    output logic [4:0]  rs2_out,
    output logic [4:0]  rd_out,
    output logic [3:0]  alu_op_out,
    output logic        reg_write_out,
    output logic        mem_read_out,
    output logic        mem_write_out,
    output logic        mem_to_reg_out,
    output logic        alu_src_imm_out
);
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n || flush) begin
            pc_out <= 0; rs1_data_out <= 0; rs2_data_out <= 0; imm_out <= 0;
            rs1_out <= 0; rs2_out <= 0; rd_out <= 0; alu_op_out <= 0;
            reg_write_out <= 0; mem_read_out <= 0; mem_write_out <= 0;
            mem_to_reg_out <= 0; alu_src_imm_out <= 0;
        end else begin
            pc_out <= pc_in; rs1_data_out <= rs1_data_in; rs2_data_out <= rs2_data_in;
            imm_out <= imm_in; rs1_out <= rs1_in; rs2_out <= rs2_in; rd_out <= rd_in;
            alu_op_out <= alu_op_in; reg_write_out <= reg_write_in;
            mem_read_out <= mem_read_in; mem_write_out <= mem_write_in;
            mem_to_reg_out <= mem_to_reg_in; alu_src_imm_out <= alu_src_imm_in;
        end
    end
endmodule

module dhruv64_ex_mem_reg (
    input  logic        clk,
    input  logic        rst_n,
    input  logic [63:0] alu_result_in,
    input  logic [63:0] store_data_in,
    input  logic [4:0]  rd_in,
    input  logic        reg_write_in,
    input  logic        mem_read_in,
    input  logic        mem_write_in,
    input  logic        mem_to_reg_in,

    output logic [63:0] alu_result_out,
    output logic [63:0] store_data_out,
    output logic [4:0]  rd_out,
    output logic        reg_write_out,
    output logic        mem_read_out,
    output logic        mem_write_out,
    output logic        mem_to_reg_out
);
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            alu_result_out <= 0; store_data_out <= 0; rd_out <= 0;
            reg_write_out <= 0; mem_read_out <= 0; mem_write_out <= 0; mem_to_reg_out <= 0;
        end else begin
            alu_result_out <= alu_result_in; store_data_out <= store_data_in; rd_out <= rd_in;
            reg_write_out <= reg_write_in; mem_read_out <= mem_read_in;
            mem_write_out <= mem_write_in; mem_to_reg_out <= mem_to_reg_in;
        end
    end
endmodule

module dhruv64_mem_wb_reg (
    input  logic        clk,
    input  logic        rst_n,
    input  logic [63:0] mem_data_in,
    input  logic [63:0] alu_result_in,
    input  logic [4:0]  rd_in,
    input  logic        reg_write_in,
    input  logic        mem_to_reg_in,

    output logic [63:0] mem_data_out,
    output logic [63:0] alu_result_out,
    output logic [4:0]  rd_out,
    output logic        reg_write_out,
    output logic        mem_to_reg_out
);
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_data_out <= 0; alu_result_out <= 0; rd_out <= 0;
            reg_write_out <= 0; mem_to_reg_out <= 0;
        end else begin
            mem_data_out <= mem_data_in; alu_result_out <= alu_result_in; rd_out <= rd_in;
            reg_write_out <= reg_write_in; mem_to_reg_out <= mem_to_reg_in;
        end
    end
endmodule


// ============================================================================
// 11) Hazard Detection Unit
// ============================================================================
module dhruv64_hazard_unit (
    input  logic        id_ex_mem_read,
    input  logic [4:0]  id_ex_rd,
    input  logic [4:0]  if_id_rs1,
    input  logic [4:0]  if_id_rs2,
    output logic        stall
);
    always_comb begin
        stall = 1'b0;
        if (id_ex_mem_read && (id_ex_rd != 5'd0) &&
           ((id_ex_rd == if_id_rs1) || (id_ex_rd == if_id_rs2))) begin
            stall = 1'b1;
        end
    end
endmodule


// ============================================================================
// 12) Forwarding Unit
// ============================================================================
module dhruv64_forwarding_unit (
    input  logic        ex_mem_reg_write,
    input  logic [4:0]  ex_mem_rd,
    input  logic        mem_wb_reg_write,
    input  logic [4:0]  mem_wb_rd,
    input  logic [4:0]  id_ex_rs1,
    input  logic [4:0]  id_ex_rs2,
    output logic [1:0]  forward_a,
    output logic [1:0]  forward_b
);
    always_comb begin
        forward_a = 2'b00;
        forward_b = 2'b00;

        if (ex_mem_reg_write && (ex_mem_rd != 0) && (ex_mem_rd == id_ex_rs1)) forward_a = 2'b10;
        else if (mem_wb_reg_write && (mem_wb_rd != 0) && (mem_wb_rd == id_ex_rs1)) forward_a = 2'b01;

        if (ex_mem_reg_write && (ex_mem_rd != 0) && (ex_mem_rd == id_ex_rs2)) forward_b = 2'b10;
        else if (mem_wb_reg_write && (mem_wb_rd != 0) && (mem_wb_rd == id_ex_rs2)) forward_b = 2'b01;
    end
endmodule


// ============================================================================
// 13) BRAM Controller Interface
// ============================================================================
module dhruv64_bram_controller #(
    parameter DEPTH = 256
)(
    input  logic        clk,
    input  logic        en,
    input  logic        we,
    input  logic [63:0] addr,
    input  logic [63:0] wdata,
    output logic [63:0] rdata,
    output logic        ready
);
    logic [63:0] bram [0:DEPTH-1];
    logic [$clog2(DEPTH)-1:0] word_addr;

    assign word_addr = addr[3 +: $clog2(DEPTH)];

    always_ff @(posedge clk) begin
        ready <= en;
        if (en) begin
            if (we) bram[word_addr] <= wdata;
            rdata <= bram[word_addr];
        end
    end
endmodule


// ============================================================================
// 14) Cache Concept Stub - I-cache/D-cache style direct-mapped placeholder
// ============================================================================
module dhruv64_cache_stub #(
    parameter LINES = 16
)(
    input  logic        clk,
    input  logic        rst_n,
    input  logic        cache_enable,
    input  logic        req_valid,
    input  logic [63:0] req_addr,
    input  logic [63:0] req_wdata,
    input  logic        req_write,
    output logic [63:0] resp_rdata,
    output logic        resp_valid,
    output logic        hit
);
    logic [63:0] data [0:LINES-1];
    logic [63:0] tag  [0:LINES-1];
    logic        valid[0:LINES-1];
    logic [$clog2(LINES)-1:0] index;

    assign index = req_addr[3 +: $clog2(LINES)];

    integer i;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < LINES; i = i + 1) begin
                data[i] <= 0;
                tag[i] <= 0;
                valid[i] <= 0;
            end
            resp_rdata <= 0;
            resp_valid <= 0;
            hit <= 0;
        end else begin
            resp_valid <= req_valid;
            hit <= cache_enable && req_valid && valid[index] && (tag[index] == req_addr[63:8]);

            if (req_valid && cache_enable) begin
                if (req_write) begin
                    data[index] <= req_wdata;
                    tag[index] <= req_addr[63:8];
                    valid[index] <= 1'b1;
                end
                resp_rdata <= data[index];
            end
        end
    end
endmodule


// ============================================================================
// 15) AXI4-Lite Slave Register Block
// ============================================================================
module dhruv64_axi_lite_slave #(
    parameter ADDR_WIDTH = 8,
    parameter DATA_WIDTH = 32
)(
    input  logic                  ACLK,
    input  logic                  ARESETn,

    input  logic [ADDR_WIDTH-1:0] S_AXI_AWADDR,
    input  logic                  S_AXI_AWVALID,
    output logic                  S_AXI_AWREADY,

    input  logic [DATA_WIDTH-1:0] S_AXI_WDATA,
    input  logic [(DATA_WIDTH/8)-1:0] S_AXI_WSTRB,
    input  logic                  S_AXI_WVALID,
    output logic                  S_AXI_WREADY,

    output logic [1:0]            S_AXI_BRESP,
    output logic                  S_AXI_BVALID,
    input  logic                  S_AXI_BREADY,

    input  logic [ADDR_WIDTH-1:0] S_AXI_ARADDR,
    input  logic                  S_AXI_ARVALID,
    output logic                  S_AXI_ARREADY,

    output logic [DATA_WIDTH-1:0] S_AXI_RDATA,
    output logic [1:0]            S_AXI_RRESP,
    output logic                  S_AXI_RVALID,
    input  logic                  S_AXI_RREADY,

    output logic [31:0]           ctrl_reg,
    output logic [31:0]           status_reg
);
    logic [31:0] regs [0:15];

    assign status_reg = regs[1];
    assign S_AXI_BRESP = 2'b00;
    assign S_AXI_RRESP = 2'b00;

    always_ff @(posedge ACLK or negedge ARESETn) begin
        if (!ARESETn) begin
            S_AXI_AWREADY <= 0; S_AXI_WREADY <= 0; S_AXI_BVALID <= 0;
            S_AXI_ARREADY <= 0; S_AXI_RVALID <= 0; S_AXI_RDATA <= 0;
            ctrl_reg <= 0;
            regs[0] <= 0; regs[1] <= 32'hD064_0002;
        end else begin
            S_AXI_AWREADY <= S_AXI_AWVALID && S_AXI_WVALID && !S_AXI_BVALID;
            S_AXI_WREADY  <= S_AXI_AWVALID && S_AXI_WVALID && !S_AXI_BVALID;

            if (S_AXI_AWVALID && S_AXI_WVALID && !S_AXI_BVALID) begin
                regs[S_AXI_AWADDR[5:2]] <= S_AXI_WDATA;
                if (S_AXI_AWADDR[5:2] == 4'd0) ctrl_reg <= S_AXI_WDATA;
                S_AXI_BVALID <= 1'b1;
            end else if (S_AXI_BREADY) begin
                S_AXI_BVALID <= 1'b0;
            end

            S_AXI_ARREADY <= S_AXI_ARVALID && !S_AXI_RVALID;
            if (S_AXI_ARVALID && !S_AXI_RVALID) begin
                S_AXI_RDATA <= regs[S_AXI_ARADDR[5:2]];
                S_AXI_RVALID <= 1'b1;
            end else if (S_AXI_RREADY) begin
                S_AXI_RVALID <= 1'b0;
            end
        end
    end
endmodule


// ============================================================================
// 16) AXI4 Master Scaffold - request generator interface
// ============================================================================
module dhruv64_axi_master_stub (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        start,
    input  logic        write_en,
    input  logic [63:0] addr,
    input  logic [63:0] wdata,
    output logic [63:0] rdata,
    output logic        busy,
    output logic        done
);
    typedef enum logic [1:0] {M_IDLE, M_REQ, M_WAIT, M_DONE} state_t;
    state_t state;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= M_IDLE; busy <= 0; done <= 0; rdata <= 0;
        end else begin
            done <= 0;
            unique case (state)
                M_IDLE: begin
                    busy <= 0;
                    if (start) begin
                        busy <= 1;
                        state <= M_REQ;
                    end
                end
                M_REQ: begin
                    rdata <= write_en ? 64'd0 : (addr ^ 64'hA5A5_A5A5_A5A5_A5A5);
                    state <= M_WAIT;
                end
                M_WAIT: state <= M_DONE;
                M_DONE: begin
                    done <= 1;
                    busy <= 0;
                    state <= M_IDLE;
                end
                default: state <= M_IDLE;
            endcase
        end
    end
endmodule


// ============================================================================
// 17) AXI DMA Engine Scaffold - read/write channel model
// ============================================================================
module dhruv64_dma_engine (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        start,
    input  logic [63:0] src_addr,
    input  logic [63:0] dst_addr,
    input  logic [31:0] length_words,
    output logic        busy,
    output logic        done,
    output logic [31:0] words_moved,

    output logic        rd_req,
    output logic [63:0] rd_addr,
    input  logic        rd_ready,
    input  logic [63:0] rd_data,

    output logic        wr_req,
    output logic [63:0] wr_addr,
    output logic [63:0] wr_data,
    input  logic        wr_ready
);
    typedef enum logic [2:0] {D_IDLE, D_READ, D_WRITE, D_DONE} dstate_t;
    dstate_t state;
    logic [63:0] buffer;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= D_IDLE; busy <= 0; done <= 0; words_moved <= 0;
            rd_req <= 0; rd_addr <= 0; wr_req <= 0; wr_addr <= 0; wr_data <= 0; buffer <= 0;
        end else begin
            done <= 0;
            rd_req <= 0;
            wr_req <= 0;

            unique case (state)
                D_IDLE: begin
                    busy <= 0;
                    words_moved <= 0;
                    if (start) begin
                        busy <= 1;
                        state <= D_READ;
                    end
                end

                D_READ: begin
                    rd_req  <= 1;
                    rd_addr <= src_addr + {words_moved, 3'b000};
                    if (rd_ready) begin
                        buffer <= rd_data;
                        state <= D_WRITE;
                    end
                end

                D_WRITE: begin
                    wr_req  <= 1;
                    wr_addr <= dst_addr + {words_moved, 3'b000};
                    wr_data <= buffer;
                    if (wr_ready) begin
                        words_moved <= words_moved + 1;
                        if (words_moved + 1 >= length_words) state <= D_DONE;
                        else state <= D_READ;
                    end
                end

                D_DONE: begin
                    done <= 1;
                    busy <= 0;
                    state <= D_IDLE;
                end

                default: state <= D_IDLE;
            endcase
        end
    end
endmodule


// ============================================================================
// 18) UART Debug Transmitter - simple TX byte engine
// ============================================================================
module dhruv64_uart_debug #(
    parameter CLKS_PER_BIT = 868
)(
    input  logic       clk,
    input  logic       rst_n,
    input  logic       tx_start,
    input  logic [7:0] tx_byte,
    output logic       tx,
    output logic       tx_busy,
    output logic       tx_done
);
    typedef enum logic [2:0] {U_IDLE, U_START, U_DATA, U_STOP, U_DONE} ustate_t;
    ustate_t state;
    logic [15:0] clk_cnt;
    logic [2:0]  bit_idx;
    logic [7:0]  shifter;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= U_IDLE; tx <= 1; tx_busy <= 0; tx_done <= 0;
            clk_cnt <= 0; bit_idx <= 0; shifter <= 0;
        end else begin
            tx_done <= 0;
            unique case (state)
                U_IDLE: begin
                    tx <= 1; tx_busy <= 0;
                    if (tx_start) begin
                        shifter <= tx_byte; tx_busy <= 1; clk_cnt <= 0; state <= U_START;
                    end
                end
                U_START: begin
                    tx <= 0;
                    if (clk_cnt == CLKS_PER_BIT-1) begin clk_cnt <= 0; bit_idx <= 0; state <= U_DATA; end
                    else clk_cnt <= clk_cnt + 1;
                end
                U_DATA: begin
                    tx <= shifter[bit_idx];
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= 0;
                        if (bit_idx == 7) state <= U_STOP;
                        else bit_idx <= bit_idx + 1;
                    end else clk_cnt <= clk_cnt + 1;
                end
                U_STOP: begin
                    tx <= 1;
                    if (clk_cnt == CLKS_PER_BIT-1) begin clk_cnt <= 0; state <= U_DONE; end
                    else clk_cnt <= clk_cnt + 1;
                end
                U_DONE: begin
                    tx_done <= 1; state <= U_IDLE;
                end
                default: state <= U_IDLE;
            endcase
        end
    end
endmodule


// ============================================================================
// 19) SPI Master Stub - 8-bit transfer
// ============================================================================
module dhruv64_spi_master_stub (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       start,
    input  logic [7:0] tx_data,
    input  logic       miso,
    output logic       sclk,
    output logic       mosi,
    output logic       cs_n,
    output logic [7:0] rx_data,
    output logic       busy,
    output logic       done
);
    logic [2:0] bit_cnt;
    logic [7:0] shifter;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sclk <= 0; mosi <= 0; cs_n <= 1; rx_data <= 0; busy <= 0; done <= 0; bit_cnt <= 0; shifter <= 0;
        end else begin
            done <= 0;
            if (start && !busy) begin
                busy <= 1; cs_n <= 0; bit_cnt <= 7; shifter <= tx_data; sclk <= 0;
            end else if (busy) begin
                sclk <= ~sclk;
                if (!sclk) begin
                    mosi <= shifter[bit_cnt];
                    rx_data[bit_cnt] <= miso;
                    if (bit_cnt == 0) begin
                        busy <= 0; cs_n <= 1; done <= 1;
                    end else bit_cnt <= bit_cnt - 1;
                end
            end
        end
    end
endmodule


// ============================================================================
// 20) I2C Master Stub - simple start/done placeholder
// ============================================================================
module dhruv64_i2c_master_stub (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       start,
    input  logic [6:0] dev_addr,
    input  logic [7:0] data_byte,
    output logic       scl,
    output logic       sda_out,
    output logic       sda_oe,
    output logic       busy,
    output logic       done
);
    logic [7:0] cnt;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            scl <= 1; sda_out <= 1; sda_oe <= 1; busy <= 0; done <= 0; cnt <= 0;
        end else begin
            done <= 0;
            if (start && !busy) begin
                busy <= 1; cnt <= 0; sda_out <= 0; scl <= 1;
            end else if (busy) begin
                cnt <= cnt + 1;
                scl <= ~scl;
                if (cnt == 8'd40) begin
                    busy <= 0; done <= 1; sda_out <= 1; scl <= 1;
                end
            end
        end
    end
endmodule


// ============================================================================
// 21) GPIO
// ============================================================================
module dhruv64_gpio (
    input  logic        clk,
    input  logic        rst_n,
    input  logic [31:0] gpio_in,
    input  logic [31:0] gpio_wdata,
    input  logic [31:0] gpio_dir_wdata,
    input  logic        gpio_we,
    input  logic        gpio_dir_we,
    output logic [31:0] gpio_out,
    output logic [31:0] gpio_dir,
    output logic [31:0] gpio_read
);
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            gpio_out <= 0; gpio_dir <= 0;
        end else begin
            if (gpio_we) gpio_out <= gpio_wdata;
            if (gpio_dir_we) gpio_dir <= gpio_dir_wdata;
        end
    end

    assign gpio_read = gpio_in;
endmodule


// ============================================================================
// 22) PWM
// ============================================================================
module dhruv64_pwm (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        enable,
    input  logic [15:0] period,
    input  logic [15:0] duty,
    output logic        pwm_out
);
    logic [15:0] counter;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            counter <= 0; pwm_out <= 0;
        end else if (enable) begin
            if (counter >= period) counter <= 0;
            else counter <= counter + 1;
            pwm_out <= (counter < duty);
        end else begin
            counter <= 0; pwm_out <= 0;
        end
    end
endmodule


// ============================================================================
// 23) Timer / Counter
// ============================================================================
module dhruv64_timer (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        enable,
    input  logic [63:0] compare_value,
    output logic [63:0] counter,
    output logic        irq
);
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            counter <= 0; irq <= 0;
        end else if (enable) begin
            counter <= counter + 1;
            irq <= (counter == compare_value);
        end else begin
            irq <= 0;
        end
    end
endmodule


// ============================================================================
// 24) Interrupt Controller
// ============================================================================
module dhruv64_interrupt_controller (
    input  logic        clk,
    input  logic        rst_n,
    input  logic [15:0] irq_sources,
    input  logic [15:0] irq_mask,
    output logic        irq_pending,
    output logic [3:0]  irq_id
);
    logic [15:0] pending;

    assign pending = irq_sources & ~irq_mask;
    assign irq_pending = |pending;

    always_comb begin
        irq_id = 4'd0;
        for (int i = 0; i < 16; i = i + 1) begin
            if (pending[i]) irq_id = i[3:0];
        end
    end
endmodule


// ============================================================================
// 25) CSR Register Block
// ============================================================================
module dhruv64_csr (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        csr_we,
    input  logic [11:0] csr_addr,
    input  logic [63:0] csr_wdata,
    output logic [63:0] csr_rdata,
    input  logic        irq_pending,
    input  logic [3:0]  irq_id
);
    logic [63:0] mstatus;
    logic [63:0] mtvec;
    logic [63:0] mepc;
    logic [63:0] mcause;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mstatus <= 0; mtvec <= 0; mepc <= 0; mcause <= 0;
        end else begin
            if (irq_pending) mcause <= {60'd0, irq_id};
            if (csr_we) begin
                unique case (csr_addr)
                    12'h300: mstatus <= csr_wdata;
                    12'h305: mtvec   <= csr_wdata;
                    12'h341: mepc    <= csr_wdata;
                    12'h342: mcause  <= csr_wdata;
                    default: ;
                endcase
            end
        end
    end

    always_comb begin
        unique case (csr_addr)
            12'h300: csr_rdata = mstatus;
            12'h305: csr_rdata = mtvec;
            12'h341: csr_rdata = mepc;
            12'h342: csr_rdata = mcause;
            default: csr_rdata = 64'd0;
        endcase
    end
endmodule


// ============================================================================
// 26) Watchdog Timer
// ============================================================================
module dhruv64_watchdog (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        enable,
    input  logic        kick,
    input  logic [31:0] timeout_value,
    output logic        reset_request
);
    logic [31:0] counter;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            counter <= 0; reset_request <= 0;
        end else if (!enable) begin
            counter <= 0; reset_request <= 0;
        end else if (kick) begin
            counter <= 0; reset_request <= 0;
        end else begin
            if (counter >= timeout_value) reset_request <= 1;
            else counter <= counter + 1;
        end
    end
endmodule


// ============================================================================
// 27) Debug/Status Block
// ============================================================================
module dhruv64_debug_status (
    input  logic        clk,
    input  logic        rst_n,
    input  logic [63:0] pc,
    input  logic [63:0] alu_result,
    input  logic        zero,
    input  logic        irq_pending,
    input  logic        dma_busy,
    input  logic        watchdog_reset,
    output logic [63:0] debug0,
    output logic [63:0] debug1
);
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            debug0 <= 0; debug1 <= 0;
        end else begin
            debug0 <= pc;
            debug1 <= {alu_result[63:8], watchdog_reset, dma_busy, irq_pending, zero, 4'hD};
        end
    end
endmodule


// ============================================================================
// 28) Single-cycle CPU Core using PC, IMEM, decoder, RF, ALU, DMEM, branch
// ============================================================================
module dhruv64_cpu_core (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        ext_stall,
    output logic [63:0] dbg_pc,
    output logic [31:0] dbg_instr,
    output logic [63:0] dbg_alu_result,
    output logic        dbg_zero
);
    import dhruv64_pkg::*;

    logic [63:0] pc, pc_plus4, redirect_pc;
    logic redirect_en;
    logic [31:0] instr;

    logic [6:0] opcode, funct7;
    logic [4:0] rd, rs1, rs2;
    logic [2:0] funct3;
    logic reg_write, mem_read, mem_write, mem_to_reg, alu_src_imm, branch, jump;
    logic [3:0] alu_op;
    logic [1:0] imm_sel;

    logic [63:0] imm_i, imm_s, imm_b, imm_u, imm_j, selected_imm;
    logic [63:0] rs1_data, rs2_data, alu_b, alu_result;
    logic zero, carry, overflow, negative;
    logic [63:0] mem_rdata, wb_data;

    dhruv64_pc u_pc (
        .clk(clk), .rst_n(rst_n), .stall(ext_stall),
        .redirect_en(redirect_en), .redirect_pc(redirect_pc),
        .pc(pc), .pc_plus4(pc_plus4)
    );

    dhruv64_instruction_memory u_imem (
        .clk(clk), .addr(pc), .instr(instr)
    );

    dhruv64_control_unit u_ctrl (
        .instr(instr), .opcode(opcode), .rd(rd), .funct3(funct3), .rs1(rs1),
        .rs2(rs2), .funct7(funct7), .reg_write(reg_write),
        .mem_read(mem_read), .mem_write(mem_write), .mem_to_reg(mem_to_reg),
        .alu_src_imm(alu_src_imm), .branch(branch), .jump(jump),
        .alu_op(alu_op), .imm_sel(imm_sel)
    );

    dhruv64_imm_gen u_imm (
        .instr(instr), .imm_i(imm_i), .imm_s(imm_s), .imm_b(imm_b),
        .imm_u(imm_u), .imm_j(imm_j)
    );

    always_comb begin
        unique case (imm_sel)
            2'd0: selected_imm = imm_i;
            2'd1: selected_imm = imm_s;
            2'd2: selected_imm = imm_b;
            2'd3: selected_imm = (opcode == OPCODE_JAL) ? imm_j : imm_u;
            default: selected_imm = imm_i;
        endcase
    end

    dhruv64_register_file u_rf (
        .clk(clk), .rst_n(rst_n),
        .we(reg_write), .waddr(rd), .wdata(wb_data),
        .raddr1(rs1), .raddr2(rs2),
        .rdata1(rs1_data), .rdata2(rs2_data)
    );

    assign alu_b = alu_src_imm ? selected_imm : rs2_data;

    dhruv64_alu u_alu (
        .a(rs1_data), .b(alu_b), .alu_op(alu_op),
        .result(alu_result), .zero(zero), .carry(carry),
        .overflow(overflow), .negative(negative)
    );

    dhruv64_data_memory u_dmem (
        .clk(clk), .mem_read(mem_read), .mem_write(mem_write),
        .addr(alu_result), .write_data(rs2_data), .read_data(mem_rdata)
    );

    dhruv64_branch_unit u_branch (
        .pc(pc), .rs1_data(rs1_data), .rs2_data(rs2_data),
        .imm_b(imm_b), .imm_j(imm_j), .imm_i(imm_i), .funct3(funct3),
        .branch(branch), .jump(jump), .jalr(opcode == OPCODE_JALR),
        .redirect_en(redirect_en), .redirect_pc(redirect_pc)
    );

    assign wb_data = jump ? pc_plus4 : (mem_to_reg ? mem_rdata : alu_result);

    assign dbg_pc = pc;
    assign dbg_instr = instr;
    assign dbg_alu_result = alu_result;
    assign dbg_zero = zero;
endmodule


// ============================================================================
// 29) DHRUV64 SoC Top - integrates CPU + AXI/DMA/Peripherals/System Control
// ============================================================================
module dhruv64_soc_top (
    input  logic        clk,
    input  logic        rst_n,

    // GPIO
    input  logic [31:0] gpio_in,
    output logic [31:0] gpio_out,
    output logic [31:0] gpio_dir,

    // UART
    output logic        uart_tx,

    // SPI
    input  logic        spi_miso,
    output logic        spi_mosi,
    output logic        spi_sclk,
    output logic        spi_cs_n,

    // I2C style outputs
    output logic        i2c_scl,
    output logic        i2c_sda_out,
    output logic        i2c_sda_oe,

    // PWM
    output logic        pwm_out,

    // Minimal AXI-Lite Slave Ports
    input  logic [7:0]  s_axi_awaddr,
    input  logic        s_axi_awvalid,
    output logic        s_axi_awready,
    input  logic [31:0] s_axi_wdata,
    input  logic [3:0]  s_axi_wstrb,
    input  logic        s_axi_wvalid,
    output logic        s_axi_wready,
    output logic [1:0]  s_axi_bresp,
    output logic        s_axi_bvalid,
    input  logic        s_axi_bready,
    input  logic [7:0]  s_axi_araddr,
    input  logic        s_axi_arvalid,
    output logic        s_axi_arready,
    output logic [31:0] s_axi_rdata,
    output logic [1:0]  s_axi_rresp,
    output logic        s_axi_rvalid,
    input  logic        s_axi_rready,

    // Debug
    output logic [63:0] debug_pc,
    output logic [31:0] debug_instr,
    output logic [63:0] debug_status0,
    output logic [63:0] debug_status1
);
    logic [63:0] cpu_alu_result;
    logic cpu_zero;
    logic [31:0] ctrl_reg;
    logic [31:0] status_reg;

    logic timer_irq;
    logic [63:0] timer_counter;
    logic irq_pending;
    logic [3:0] irq_id;
    logic [63:0] csr_rdata;

    logic watchdog_reset;

    logic dma_start, dma_busy, dma_done;
    logic dma_rd_req, dma_wr_req;
    logic [63:0] dma_rd_addr, dma_wr_addr, dma_wr_data, dma_rd_data;
    logic [31:0] dma_words_moved;

    logic uart_start, uart_busy, uart_done;
    logic spi_start, spi_busy, spi_done;
    logic i2c_start, i2c_busy, i2c_done;

    logic [31:0] gpio_read;

    // CPU core
    dhruv64_cpu_core u_cpu (
        .clk(clk), .rst_n(rst_n), .ext_stall(1'b0),
        .dbg_pc(debug_pc), .dbg_instr(debug_instr),
        .dbg_alu_result(cpu_alu_result), .dbg_zero(cpu_zero)
    );

    // AXI-Lite control/status register block
    dhruv64_axi_lite_slave u_axi_lite (
        .ACLK(clk), .ARESETn(rst_n),
        .S_AXI_AWADDR(s_axi_awaddr), .S_AXI_AWVALID(s_axi_awvalid), .S_AXI_AWREADY(s_axi_awready),
        .S_AXI_WDATA(s_axi_wdata), .S_AXI_WSTRB(s_axi_wstrb), .S_AXI_WVALID(s_axi_wvalid), .S_AXI_WREADY(s_axi_wready),
        .S_AXI_BRESP(s_axi_bresp), .S_AXI_BVALID(s_axi_bvalid), .S_AXI_BREADY(s_axi_bready),
        .S_AXI_ARADDR(s_axi_araddr), .S_AXI_ARVALID(s_axi_arvalid), .S_AXI_ARREADY(s_axi_arready),
        .S_AXI_RDATA(s_axi_rdata), .S_AXI_RRESP(s_axi_rresp), .S_AXI_RVALID(s_axi_rvalid), .S_AXI_RREADY(s_axi_rready),
        .ctrl_reg(ctrl_reg), .status_reg(status_reg)
    );

    assign dma_start  = ctrl_reg[0];
    assign uart_start = ctrl_reg[1];
    assign spi_start  = ctrl_reg[2];
    assign i2c_start  = ctrl_reg[3];

    // DMA scaffold loopback-ready handshake
    assign dma_rd_data = 64'hDADA_0000_0000_0001;

    dhruv64_dma_engine u_dma (
        .clk(clk), .rst_n(rst_n), .start(dma_start),
        .src_addr(64'h0000_1000), .dst_addr(64'h0000_2000), .length_words(32'd16),
        .busy(dma_busy), .done(dma_done), .words_moved(dma_words_moved),
        .rd_req(dma_rd_req), .rd_addr(dma_rd_addr), .rd_ready(1'b1), .rd_data(dma_rd_data),
        .wr_req(dma_wr_req), .wr_addr(dma_wr_addr), .wr_data(dma_wr_data), .wr_ready(1'b1)
    );

    // Peripherals
    dhruv64_uart_debug u_uart (
        .clk(clk), .rst_n(rst_n), .tx_start(uart_start), .tx_byte(8'h44),
        .tx(uart_tx), .tx_busy(uart_busy), .tx_done(uart_done)
    );

    dhruv64_spi_master_stub u_spi (
        .clk(clk), .rst_n(rst_n), .start(spi_start), .tx_data(8'hA5), .miso(spi_miso),
        .sclk(spi_sclk), .mosi(spi_mosi), .cs_n(spi_cs_n),
        .rx_data(), .busy(spi_busy), .done(spi_done)
    );

    dhruv64_i2c_master_stub u_i2c (
        .clk(clk), .rst_n(rst_n), .start(i2c_start), .dev_addr(7'h42), .data_byte(8'h5A),
        .scl(i2c_scl), .sda_out(i2c_sda_out), .sda_oe(i2c_sda_oe),
        .busy(i2c_busy), .done(i2c_done)
    );

    dhruv64_gpio u_gpio (
        .clk(clk), .rst_n(rst_n),
        .gpio_in(gpio_in), .gpio_wdata(ctrl_reg), .gpio_dir_wdata(32'hFFFF_FFFF),
        .gpio_we(ctrl_reg[4]), .gpio_dir_we(ctrl_reg[5]),
        .gpio_out(gpio_out), .gpio_dir(gpio_dir), .gpio_read(gpio_read)
    );

    dhruv64_pwm u_pwm (
        .clk(clk), .rst_n(rst_n), .enable(ctrl_reg[6]),
        .period(16'd1000), .duty(16'd250), .pwm_out(pwm_out)
    );

    dhruv64_timer u_timer (
        .clk(clk), .rst_n(rst_n), .enable(1'b1), .compare_value(64'd100000),
        .counter(timer_counter), .irq(timer_irq)
    );

    dhruv64_interrupt_controller u_irq (
        .clk(clk), .rst_n(rst_n),
        .irq_sources({11'd0, watchdog_reset, dma_done, uart_done, spi_done, timer_irq}),
        .irq_mask(16'd0),
        .irq_pending(irq_pending), .irq_id(irq_id)
    );

    dhruv64_csr u_csr (
        .clk(clk), .rst_n(rst_n), .csr_we(1'b0), .csr_addr(12'h342), .csr_wdata(64'd0),
        .csr_rdata(csr_rdata), .irq_pending(irq_pending), .irq_id(irq_id)
    );

    dhruv64_watchdog u_watchdog (
        .clk(clk), .rst_n(rst_n), .enable(ctrl_reg[7]), .kick(ctrl_reg[8]),
        .timeout_value(32'd500000), .reset_request(watchdog_reset)
    );

    dhruv64_debug_status u_debug (
        .clk(clk), .rst_n(rst_n), .pc(debug_pc), .alu_result(cpu_alu_result),
        .zero(cpu_zero), .irq_pending(irq_pending), .dma_busy(dma_busy),
        .watchdog_reset(watchdog_reset), .debug0(debug_status0), .debug1(debug_status1)
    );
endmodule


// ============================================================================
// 30) Simple Testbench for Single File
// ============================================================================
module tb_dhruv64_soc_top;
    logic clk;
    logic rst_n;

    logic [31:0] gpio_in;
    logic [31:0] gpio_out;
    logic [31:0] gpio_dir;
    logic uart_tx;
    logic spi_miso;
    logic spi_mosi, spi_sclk, spi_cs_n;
    logic i2c_scl, i2c_sda_out, i2c_sda_oe;
    logic pwm_out;

    logic [7:0]  awaddr;
    logic        awvalid;
    logic        awready;
    logic [31:0] wdata;
    logic [3:0]  wstrb;
    logic        wvalid;
    logic        wready;
    logic [1:0]  bresp;
    logic        bvalid;
    logic        bready;
    logic [7:0]  araddr;
    logic        arvalid;
    logic        arready;
    logic [31:0] rdata;
    logic [1:0]  rresp;
    logic        rvalid;
    logic        rready;
    logic [63:0] debug_pc;
    logic [31:0] debug_instr;
    logic [63:0] debug_status0;
    logic [63:0] debug_status1;

    dhruv64_soc_top dut (
        .clk(clk), .rst_n(rst_n), .gpio_in(gpio_in), .gpio_out(gpio_out), .gpio_dir(gpio_dir),
        .uart_tx(uart_tx), .spi_miso(spi_miso), .spi_mosi(spi_mosi), .spi_sclk(spi_sclk), .spi_cs_n(spi_cs_n),
        .i2c_scl(i2c_scl), .i2c_sda_out(i2c_sda_out), .i2c_sda_oe(i2c_sda_oe), .pwm_out(pwm_out),
        .s_axi_awaddr(awaddr), .s_axi_awvalid(awvalid), .s_axi_awready(awready),
        .s_axi_wdata(wdata), .s_axi_wstrb(wstrb), .s_axi_wvalid(wvalid), .s_axi_wready(wready),
        .s_axi_bresp(bresp), .s_axi_bvalid(bvalid), .s_axi_bready(bready),
        .s_axi_araddr(araddr), .s_axi_arvalid(arvalid), .s_axi_arready(arready),
        .s_axi_rdata(rdata), .s_axi_rresp(rresp), .s_axi_rvalid(rvalid), .s_axi_rready(rready),
        .debug_pc(debug_pc), .debug_instr(debug_instr),
        .debug_status0(debug_status0), .debug_status1(debug_status1)
    );

    always #5 clk = ~clk;

    task axi_write(input [7:0] addr, input [31:0] data);
        begin
            @(negedge clk);
            awaddr = addr; wdata = data; awvalid = 1; wvalid = 1; bready = 1;
            @(negedge clk);
            awvalid = 0; wvalid = 0;
            wait (bvalid);
            @(negedge clk);
            bready = 0;
        end
    endtask

    initial begin
        clk = 0;
        rst_n = 0;
        gpio_in = 32'h1234_5678;
        spi_miso = 0;

        awaddr = 0; awvalid = 0; wdata = 0; wstrb = 4'hF; wvalid = 0; bready = 0;
        araddr = 0; arvalid = 0; rready = 0;

        #50;
        rst_n = 1;

        // Enable DMA, UART, SPI, I2C, GPIO write, GPIO direction write, PWM, watchdog
        axi_write(8'h00, 32'b0000_0000_0000_0000_0000_0001_1111_1111);

        repeat (300) @(posedge clk);

        $display("DHRUV64 CORE V2 60-feature scaffold test completed.");
        $display("PC=%h INSTR=%h DEBUG0=%h DEBUG1=%h GPIO_OUT=%h",
                 debug_pc, debug_instr, debug_status0, debug_status1, gpio_out);
        $finish;
    end
endmodule

// ============================================================================
// End of DHRUV64 CORE V2 single-file RTL project
// ============================================================================
