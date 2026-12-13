`timescale 1ns/1ns

module top;

    parameter CLK_HALF  = 5;                 
    parameter ADDR_WIDTH = 20;               // RAM 容量 = 2^20 字节(1MB)
    parameter MEM_FILE   = "ram_init.hex";   
    parameter WAVE_EN    = 0;                
    parameter WAVE_START = 0;                
    parameter WAVE_END   = 0;              
    parameter DEBUG_CYC  = 0;                

    reg clock = 1'b0;
    reg reset = 1'b1;
    always #CLK_HALF clock = ~clock;



    wire [31:0] m_araddr, m_awaddr, m_wdata, m_rdata;
    wire [3:0]  m_arid, m_awid, m_wstrb, m_rid, m_bid;
    wire [7:0]  m_arlen, m_awlen;
    wire [2:0]  m_arsize, m_awsize;
    wire [1:0]  m_arburst, m_awburst, m_rresp, m_bresp;
    wire        m_arvalid, m_arready, m_rvalid, m_rready, m_rlast;
    wire        m_awvalid, m_awready, m_wvalid, m_wready, m_wlast;
    wire        m_bvalid, m_bready;

    ysyx_26040135 dut (
        .clock        (clock),
        .reset        (reset),
        .io_interrupt (1'b0),

        .io_master_awvalid (m_awvalid),
        .io_master_awready (m_awready),
        .io_master_awid    (m_awid),
        .io_master_awaddr  (m_awaddr),
        .io_master_awlen   (m_awlen),
        .io_master_awsize  (m_awsize),
        .io_master_awburst (m_awburst),

        .io_master_wvalid  (m_wvalid),
        .io_master_wready  (m_wready), 
        .io_master_wdata   (m_wdata),
        .io_master_wstrb   (m_wstrb),
        .io_master_wlast   (m_wlast),

        .io_master_bvalid  (m_bvalid),
        .io_master_bready  (m_bready),
        .io_master_bid     (m_bid),
        .io_master_bresp   (m_bresp),

        .io_master_arvalid (m_arvalid),
        .io_master_arready (m_arready),
        .io_master_arid    (m_arid),
        .io_master_araddr  (m_araddr),
        .io_master_arlen   (m_arlen),
        .io_master_arsize  (m_arsize),
        .io_master_arburst (m_arburst),

        .io_master_rvalid  (m_rvalid),
        .io_master_rready  (m_rready),
        .io_master_rid     (m_rid),
        .io_master_rdata   (m_rdata),
        .io_master_rresp   (m_rresp),
        .io_master_rlast   (m_rlast),

        // slave 口不用: 输入给 0, 输出悬空
        .io_slave_awvalid  (1'b0),
        .io_slave_awready  (),
        .io_slave_awid     (4'b0),
        .io_slave_awaddr   (32'b0),
        .io_slave_awlen    (8'b0),
        .io_slave_awsize   (3'b0),
        .io_slave_awburst  (2'b0),

        .io_slave_wvalid   (1'b0),
        .io_slave_wready   (),
        .io_slave_wdata    (32'b0),
        .io_slave_wstrb    (4'b0),
        .io_slave_wlast    (1'b0),

        .io_slave_bvalid   (),
        .io_slave_bready   (1'b0),
        .io_slave_bid      (),
        .io_slave_bresp    (),

        .io_slave_arvalid  (1'b0),
        .io_slave_arready  (),
        .io_slave_arid     (4'b0),
        .io_slave_araddr   (32'b0),
        .io_slave_arlen    (8'b0),
        .io_slave_arsize   (3'b0),
        .io_slave_arburst  (2'b0),

        .io_slave_rvalid   (),
        .io_slave_rready   (1'b0),
        .io_slave_rid      (),
        .io_slave_rdata    (),
        .io_slave_rresp    (),
        .io_slave_rlast    ()
    );

    ysyx_26040135_AXI_RAM #(
        .ADDR_WIDTH (ADDR_WIDTH),
        .MEM_INIT   (1),
        .MEM_FILE   (MEM_FILE)
    ) u_ram (
        .clock      (clock),
        .reset      (reset),

        .bus_araddr (m_araddr),
        .bus_arid   (m_arid),
        .bus_arlen  (m_arlen),
        .bus_arsize (m_arsize),
        .bus_arburst(m_arburst),
        .bus_arvalid(m_arvalid),
        .bus_arready(m_arready),
        .bus_rdata  (m_rdata),
        .bus_rid    (m_rid),
        .bus_rresp  (m_rresp),
        .bus_rlast  (m_rlast),
        .bus_rvalid (m_rvalid),
        .bus_rready (m_rready),

        .bus_awaddr (m_awaddr),
        .bus_awid   (m_awid),
        .bus_awlen  (m_awlen),
        .bus_awsize (m_awsize),
        .bus_awburst(m_awburst),
        .bus_awvalid(m_awvalid),
        .bus_awready(m_awready),
        .bus_wdata  (m_wdata),
        .bus_wstrb  (m_wstrb),
        .bus_wlast  (m_wlast),
        .bus_wvalid (m_wvalid),
        .bus_wready (m_wready),
        .bus_bid    (m_bid),
        .bus_bresp  (m_bresp),
        .bus_bvalid (m_bvalid),
        .bus_bready (m_bready)
    );

    integer cyc = 0;

    initial begin
        if (WAVE_EN) begin
            $dumpfile("wave.vcd");
            $dumpvars(0, top);
        end
        #(CLK_HALF*8) reset = 1'b0;
    end

    // 网表里层次被拍平, 用 splitnets 之后的线网名(转义标识符)读内部信号
    // 当前旧版 flatten 网表的内部名（转义标识符，带 /，GPR 是 gpr[10][bit]）
    wire [31:0] tb_pc_save = dut.\exu/pc_save ;
    wire [31:0] tb_x10 = {
        dut.\GPR/gpr[10][31] ,
        dut.\GPR/gpr[10][30] ,
        dut.\GPR/gpr[10][29] ,
        dut.\GPR/gpr[10][28] ,
        dut.\GPR/gpr[10][27] ,
        dut.\GPR/gpr[10][26] ,
        dut.\GPR/gpr[10][25] ,
        dut.\GPR/gpr[10][24] ,
        dut.\GPR/gpr[10][23] ,
        dut.\GPR/gpr[10][22] ,
        dut.\GPR/gpr[10][21] ,
        dut.\GPR/gpr[10][20] ,
        dut.\GPR/gpr[10][19] ,
        dut.\GPR/gpr[10][18] ,
        dut.\GPR/gpr[10][17] ,
        dut.\GPR/gpr[10][16] ,
        dut.\GPR/gpr[10][15] ,
        dut.\GPR/gpr[10][14] ,
        dut.\GPR/gpr[10][13] ,
        dut.\GPR/gpr[10][12] ,
        dut.\GPR/gpr[10][11] ,
        dut.\GPR/gpr[10][10] ,
        dut.\GPR/gpr[10][9] ,
        dut.\GPR/gpr[10][8] ,
        dut.\GPR/gpr[10][7] ,
        dut.\GPR/gpr[10][6] ,
        dut.\GPR/gpr[10][5] ,
        dut.\GPR/gpr[10][4] ,
        dut.\GPR/gpr[10][3] ,
        dut.\GPR/gpr[10][2] ,
        dut.\GPR/gpr[10][1] ,
        dut.\GPR/gpr[10][0]
    };
    wire tb_ebreak_save = dut.\exu/ebreak_save ;
    wire tb_state_2 = dut.\exu/state [2];
    wire tb_state_1 = dut.\exu/state [1];
    wire tb_state_0 = dut.\exu/state [0];

    always @(posedge clock) begin
        if (!reset && (tb_state_2 === 1'b0) && (tb_state_1 === 1'b1) && (tb_state_0 === 1'b0)
                   && (tb_ebreak_save === 1'b1)) begin
            $display("[TB] ebreak: pc_save=%08x  x10(a0)=%08x  -> %s",
                     tb_pc_save, tb_x10,
                     (tb_x10 === 32'd0) ? "PASS (x10==0)" : "FAIL (x10!=0)");
            $finish;
        end
    end

    always @(posedge clock) begin
        if (!reset) begin
            cyc <= cyc + 1;
            // $display("[TB] cyc=%0d  pc=%08x  instr=%08x", cyc, dut.ifu.pc, dut.ifu.out_instr);
            
            if (DEBUG_CYC != 0 && cyc < DEBUG_CYC)
                $display("[TB] cyc=%0d pc=%08x", cyc, tb_pc_save);
            // 只有开波形时, WAVE_END 才作为"波形窗口结束"并停仿真
            if (WAVE_EN != 0 && WAVE_END != 0 && cyc >= WAVE_END) begin
                $display("[TB] 到达 WAVE_END=%0d, 结束仿真", WAVE_END);
                $finish;
            end
        end
    end

endmodule
