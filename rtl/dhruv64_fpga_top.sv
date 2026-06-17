`timescale 1ns/1ps

// ============================================================================
// DHRUV64 CORE V2 - FPGA TOP WRAPPER + ARCHITECTURE DEMO INSTANCES
//
// Use this as Vivado synthesis / implementation top:
//     dhruv64_fpga_top
//
// Keep the 55k main file in Design Sources too:
//     dhruv64_core_v2_60_features_single_file.sv
//
// Why this wrapper?
// - Instantiates full SoC: dhruv64_soc_top
// - Also instantiates architecture-demo blocks so Vivado schematic shows:
//   pipeline registers, hazard unit, forwarding unit, cache stub,
//   BRAM controller, AXI master stub, and load/store unit.
// - Keeps external I/O small, so implementation can pass on xc7z020clg400-1.
// ============================================================================

(* keep_hierarchy = "yes" *)
module dhruv64_fpga_top (
    input  logic clk,
    input  logic rst_n,

    input  logic spi_miso,

    output logic uart_tx,
    output logic spi_mosi,
    output logic spi_sclk,
    output logic spi_cs_n,

    output logic i2c_scl,
    output logic i2c_sda_out,
    output logic i2c_sda_oe,

    output logic pwm_out,

    output logic [7:0] led_debug
);

    // =========================================================================
    // Main SoC internal signals
    // =========================================================================
    logic [31:0] gpio_in;
    logic [31:0] gpio_out;
    logic [31:0] gpio_dir;

    logic [63:0] debug_pc;
    logic [31:0] debug_instr;
    logic [63:0] debug_status0;
    logic [63:0] debug_status1;

    logic [7:0]  s_axi_awaddr;
    logic        s_axi_awvalid;
    logic        s_axi_awready;

    logic [31:0] s_axi_wdata;
    logic [3:0]  s_axi_wstrb;
    logic        s_axi_wvalid;
    logic        s_axi_wready;

    logic [1:0]  s_axi_bresp;
    logic        s_axi_bvalid;
    logic        s_axi_bready;

    logic [7:0]  s_axi_araddr;
    logic        s_axi_arvalid;
    logic        s_axi_arready;

    logic [31:0] s_axi_rdata;
    logic [1:0]  s_axi_rresp;
    logic        s_axi_rvalid;
    logic        s_axi_rready;

    logic [31:0] boot_counter;
    logic        init_write_done;

    assign gpio_in = 32'h1234_5678;

    // =========================================================================
    // Internal AXI-Lite control pulse to activate SoC features
    // =========================================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            boot_counter    <= 32'd0;
            init_write_done <= 1'b0;

            s_axi_awaddr    <= 8'd0;
            s_axi_awvalid   <= 1'b0;

            s_axi_wdata     <= 32'd0;
            s_axi_wstrb     <= 4'hF;
            s_axi_wvalid    <= 1'b0;

            s_axi_bready    <= 1'b0;

            s_axi_araddr    <= 8'd0;
            s_axi_arvalid   <= 1'b0;
            s_axi_rready    <= 1'b0;
        end else begin
            boot_counter <= boot_counter + 32'd1;

            s_axi_awvalid <= 1'b0;
            s_axi_wvalid  <= 1'b0;
            s_axi_bready  <= 1'b1;

            s_axi_arvalid <= 1'b0;
            s_axi_rready  <= 1'b1;

            // One-time write to DHRUV64 control register
            if (!init_write_done && boot_counter == 32'd20) begin
                s_axi_awaddr  <= 8'h00;
                s_axi_awvalid <= 1'b1;

                // bit0 DMA, bit1 UART, bit2 SPI, bit3 I2C,
                // bit4 GPIO write, bit5 GPIO dir write, bit6 PWM,
                // bit7 watchdog enable, bit8 watchdog kick
                s_axi_wdata   <= 32'b0000_0000_0000_0000_0000_0001_1111_1111;
                s_axi_wstrb   <= 4'hF;
                s_axi_wvalid  <= 1'b1;

                init_write_done <= 1'b1;
            end
        end
    end

    // =========================================================================
    // Full DHRUV64 SoC
    // =========================================================================
    (* keep_hierarchy = "yes", dont_touch = "yes" *)
    dhruv64_soc_top u_soc (
        .clk(clk),
        .rst_n(rst_n),

        .gpio_in(gpio_in),
        .gpio_out(gpio_out),
        .gpio_dir(gpio_dir),

        .uart_tx(uart_tx),

        .spi_miso(spi_miso),
        .spi_mosi(spi_mosi),
        .spi_sclk(spi_sclk),
        .spi_cs_n(spi_cs_n),

        .i2c_scl(i2c_scl),
        .i2c_sda_out(i2c_sda_out),
        .i2c_sda_oe(i2c_sda_oe),

        .pwm_out(pwm_out),

        .s_axi_awaddr(s_axi_awaddr),
        .s_axi_awvalid(s_axi_awvalid),
        .s_axi_awready(s_axi_awready),

        .s_axi_wdata(s_axi_wdata),
        .s_axi_wstrb(s_axi_wstrb),
        .s_axi_wvalid(s_axi_wvalid),
        .s_axi_wready(s_axi_wready),

        .s_axi_bresp(s_axi_bresp),
        .s_axi_bvalid(s_axi_bvalid),
        .s_axi_bready(s_axi_bready),

        .s_axi_araddr(s_axi_araddr),
        .s_axi_arvalid(s_axi_arvalid),
        .s_axi_arready(s_axi_arready),

        .s_axi_rdata(s_axi_rdata),
        .s_axi_rresp(s_axi_rresp),
        .s_axi_rvalid(s_axi_rvalid),
        .s_axi_rready(s_axi_rready),

        .debug_pc(debug_pc),
        .debug_instr(debug_instr),
        .debug_status0(debug_status0),
        .debug_status1(debug_status1)
    );

    // =========================================================================
    // Architecture-demo signals
    // These make important scaffold blocks visible in Vivado hierarchy/schematic.
    // =========================================================================
    logic        demo_stall;
    logic        demo_flush;

    logic [63:0] demo_pc_in;
    logic [31:0] demo_instr_in;

    logic [63:0] if_id_pc_out;
    logic [31:0] if_id_instr_out;

    logic [63:0] id_ex_pc_out;
    logic [63:0] id_ex_rs1_data_out;
    logic [63:0] id_ex_rs2_data_out;
    logic [63:0] id_ex_imm_out;
    logic [4:0]  id_ex_rs1_out;
    logic [4:0]  id_ex_rs2_out;
    logic [4:0]  id_ex_rd_out;
    logic [3:0]  id_ex_alu_op_out;
    logic        id_ex_reg_write_out;
    logic        id_ex_mem_read_out;
    logic        id_ex_mem_write_out;
    logic        id_ex_mem_to_reg_out;
    logic        id_ex_alu_src_imm_out;

    logic [63:0] ex_mem_alu_result_out;
    logic [63:0] ex_mem_store_data_out;
    logic [4:0]  ex_mem_rd_out;
    logic        ex_mem_reg_write_out;
    logic        ex_mem_mem_read_out;
    logic        ex_mem_mem_write_out;
    logic        ex_mem_mem_to_reg_out;

    logic [63:0] mem_wb_mem_data_out;
    logic [63:0] mem_wb_alu_result_out;
    logic [4:0]  mem_wb_rd_out;
    logic        mem_wb_reg_write_out;
    logic        mem_wb_mem_to_reg_out;

    logic        hazard_stall;
    logic [1:0]  forward_a;
    logic [1:0]  forward_b;

    logic [63:0] lsu_mem_addr;
    logic [63:0] lsu_store_data_out;
    logic        lsu_mem_read_out;
    logic        lsu_mem_write_out;

    logic [63:0] bram_rdata;
    logic        bram_ready;

    logic [63:0] cache_rdata;
    logic        cache_valid;
    logic        cache_hit;

    logic [63:0] axi_master_rdata;
    logic        axi_master_busy;
    logic        axi_master_done;

    // Keep vector prevents demo logic from being optimized away.
    (* keep = "true", dont_touch = "yes" *)
    logic [127:0] architecture_keep_bus;

    assign demo_pc_in    = debug_pc ^ {32'd0, boot_counter};
    assign demo_instr_in = debug_instr ^ boot_counter;

    assign demo_stall = hazard_stall;
    assign demo_flush = debug_status1[0];

    // =========================================================================
    // 1) IF/ID Pipeline Register
    // =========================================================================
    (* keep_hierarchy = "yes", dont_touch = "yes" *)
    dhruv64_if_id_reg u_demo_if_id (
        .clk(clk),
        .rst_n(rst_n),
        .stall(demo_stall),
        .flush(demo_flush),
        .pc_in(demo_pc_in),
        .instr_in(demo_instr_in),
        .pc_out(if_id_pc_out),
        .instr_out(if_id_instr_out)
    );

    // =========================================================================
    // 2) ID/EX Pipeline Register
    // =========================================================================
    (* keep_hierarchy = "yes", dont_touch = "yes" *)
    dhruv64_id_ex_reg u_demo_id_ex (
        .clk(clk),
        .rst_n(rst_n),
        .flush(demo_flush),

        .pc_in(if_id_pc_out),
        .rs1_data_in({32'd0, gpio_out}),
        .rs2_data_in({32'd0, gpio_dir}),
        .imm_in({32'd0, if_id_instr_out}),
        .rs1_in(if_id_instr_out[19:15]),
        .rs2_in(if_id_instr_out[24:20]),
        .rd_in(if_id_instr_out[11:7]),
        .alu_op_in(if_id_instr_out[3:0]),

        .reg_write_in(if_id_instr_out[0]),
        .mem_read_in(if_id_instr_out[1]),
        .mem_write_in(if_id_instr_out[2]),
        .mem_to_reg_in(if_id_instr_out[3]),
        .alu_src_imm_in(if_id_instr_out[4]),

        .pc_out(id_ex_pc_out),
        .rs1_data_out(id_ex_rs1_data_out),
        .rs2_data_out(id_ex_rs2_data_out),
        .imm_out(id_ex_imm_out),
        .rs1_out(id_ex_rs1_out),
        .rs2_out(id_ex_rs2_out),
        .rd_out(id_ex_rd_out),
        .alu_op_out(id_ex_alu_op_out),
        .reg_write_out(id_ex_reg_write_out),
        .mem_read_out(id_ex_mem_read_out),
        .mem_write_out(id_ex_mem_write_out),
        .mem_to_reg_out(id_ex_mem_to_reg_out),
        .alu_src_imm_out(id_ex_alu_src_imm_out)
    );

    // =========================================================================
    // 3) EX/MEM Pipeline Register
    // =========================================================================
    (* keep_hierarchy = "yes", dont_touch = "yes" *)
    dhruv64_ex_mem_reg u_demo_ex_mem (
        .clk(clk),
        .rst_n(rst_n),

        .alu_result_in(id_ex_rs1_data_out + id_ex_rs2_data_out + id_ex_imm_out),
        .store_data_in(id_ex_rs2_data_out),
        .rd_in(id_ex_rd_out),
        .reg_write_in(id_ex_reg_write_out),
        .mem_read_in(id_ex_mem_read_out),
        .mem_write_in(id_ex_mem_write_out),
        .mem_to_reg_in(id_ex_mem_to_reg_out),

        .alu_result_out(ex_mem_alu_result_out),
        .store_data_out(ex_mem_store_data_out),
        .rd_out(ex_mem_rd_out),
        .reg_write_out(ex_mem_reg_write_out),
        .mem_read_out(ex_mem_mem_read_out),
        .mem_write_out(ex_mem_mem_write_out),
        .mem_to_reg_out(ex_mem_mem_to_reg_out)
    );

    // =========================================================================
    // 4) MEM/WB Pipeline Register
    // =========================================================================
    (* keep_hierarchy = "yes", dont_touch = "yes" *)
    dhruv64_mem_wb_reg u_demo_mem_wb (
        .clk(clk),
        .rst_n(rst_n),

        .mem_data_in(bram_rdata),
        .alu_result_in(ex_mem_alu_result_out),
        .rd_in(ex_mem_rd_out),
        .reg_write_in(ex_mem_reg_write_out),
        .mem_to_reg_in(ex_mem_mem_to_reg_out),

        .mem_data_out(mem_wb_mem_data_out),
        .alu_result_out(mem_wb_alu_result_out),
        .rd_out(mem_wb_rd_out),
        .reg_write_out(mem_wb_reg_write_out),
        .mem_to_reg_out(mem_wb_mem_to_reg_out)
    );

    // =========================================================================
    // 5) Hazard Detection Unit
    // =========================================================================
    (* keep_hierarchy = "yes", dont_touch = "yes" *)
    dhruv64_hazard_unit u_demo_hazard (
        .id_ex_mem_read(id_ex_mem_read_out),
        .id_ex_rd(id_ex_rd_out),
        .if_id_rs1(if_id_instr_out[19:15]),
        .if_id_rs2(if_id_instr_out[24:20]),
        .stall(hazard_stall)
    );

    // =========================================================================
    // 6) Forwarding Unit
    // =========================================================================
    (* keep_hierarchy = "yes", dont_touch = "yes" *)
    dhruv64_forwarding_unit u_demo_forwarding (
        .ex_mem_reg_write(ex_mem_reg_write_out),
        .ex_mem_rd(ex_mem_rd_out),
        .mem_wb_reg_write(mem_wb_reg_write_out),
        .mem_wb_rd(mem_wb_rd_out),
        .id_ex_rs1(id_ex_rs1_out),
        .id_ex_rs2(id_ex_rs2_out),
        .forward_a(forward_a),
        .forward_b(forward_b)
    );

    // =========================================================================
    // 7) Load/Store Unit
    // =========================================================================
    (* keep_hierarchy = "yes", dont_touch = "yes" *)
    dhruv64_load_store_unit u_demo_lsu (
        .base_addr(id_ex_rs1_data_out),
        .imm(id_ex_imm_out),
        .store_data_in(id_ex_rs2_data_out),
        .mem_read_in(id_ex_mem_read_out),
        .mem_write_in(id_ex_mem_write_out),
        .mem_addr(lsu_mem_addr),
        .store_data_out(lsu_store_data_out),
        .mem_read_out(lsu_mem_read_out),
        .mem_write_out(lsu_mem_write_out)
    );

    // =========================================================================
    // 8) BRAM Controller
    // =========================================================================
    (* keep_hierarchy = "yes", dont_touch = "yes" *)
    dhruv64_bram_controller #(
        .DEPTH(256)
    ) u_demo_bram_ctrl (
        .clk(clk),
        .en(lsu_mem_read_out | lsu_mem_write_out | boot_counter[4]),
        .we(lsu_mem_write_out),
        .addr(lsu_mem_addr),
        .wdata(lsu_store_data_out),
        .rdata(bram_rdata),
        .ready(bram_ready)
    );

    // =========================================================================
    // 9) Cache Stub
    // =========================================================================
    (* keep_hierarchy = "yes", dont_touch = "yes" *)
    dhruv64_cache_stub #(
        .LINES(16)
    ) u_demo_cache (
        .clk(clk),
        .rst_n(rst_n),
        .cache_enable(1'b1),
        .req_valid(boot_counter[3]),
        .req_addr(lsu_mem_addr ^ debug_pc),
        .req_wdata(lsu_store_data_out ^ debug_status0),
        .req_write(boot_counter[5]),
        .resp_rdata(cache_rdata),
        .resp_valid(cache_valid),
        .hit(cache_hit)
    );

    // =========================================================================
    // 10) AXI Master Stub
    // =========================================================================
    (* keep_hierarchy = "yes", dont_touch = "yes" *)
    dhruv64_axi_master_stub u_demo_axi_master (
        .clk(clk),
        .rst_n(rst_n),
        .start(boot_counter[6]),
        .write_en(boot_counter[7]),
        .addr(lsu_mem_addr ^ 64'h0000_0000_0000_A000),
        .wdata(lsu_store_data_out ^ 64'hA5A5_A5A5_A5A5_A5A5),
        .rdata(axi_master_rdata),
        .busy(axi_master_busy),
        .done(axi_master_done)
    );

    // =========================================================================
    // Keep important demo outputs alive and visible.
    // =========================================================================
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            architecture_keep_bus <= 128'd0;
        end else begin
            architecture_keep_bus <= {
                mem_wb_mem_data_out[15:0],
                mem_wb_alu_result_out[15:0],
                cache_rdata[15:0],
                axi_master_rdata[15:0],
                bram_rdata[15:0],
                ex_mem_alu_result_out[15:0],
                id_ex_pc_out[7:0],
                if_id_pc_out[7:0],
                forward_a,
                forward_b,
                hazard_stall,
                bram_ready,
                cache_valid,
                cache_hit,
                axi_master_busy,
                axi_master_done
            };
        end
    end

    // LEDs mix real SoC activity + architecture-demo activity.
    assign led_debug = {
        architecture_keep_bus[0],
        architecture_keep_bus[1],
        architecture_keep_bus[2],
        architecture_keep_bus[3],
        debug_pc[4],
        debug_pc[3],
        debug_status1[2],
        debug_status1[0]
    };

endmodule
