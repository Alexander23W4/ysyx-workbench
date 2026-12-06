module sdram_chip(
  input        clk,
  input        cke,

  input        cs,
  input        ras,
  input        cas,
  input        we,

  input [12:0] a,   // addr   行地址是13bit, 列地址是9bit
  input [1:0]  ba,  // bank addr (储存体地址)
  input [1:0]  dqm,
  inout [15:0] dq
  
);

  reg [15:0] memory [0:3][0:8191][0:511];  


  localparam IDLE = 0, MODE = 1, READ_WAIT = 2, READ = 3, WRITE = 4;

  reg [2:0] state, next;
  reg [12:0] Mode_Reg;
  reg [2:0] cas_counter;
  reg [3:0] burst_counter; 


  wire [3:0] ctrl = {cs, ras, cas, we};


  function [3:0] calc_burst_len;
    input [2:0] len;
    begin
      case (len)
        3'd0: calc_burst_len = 4'd1;
        3'd1: calc_burst_len = 4'd2;
        3'd2: calc_burst_len = 4'd4;
        default: calc_burst_len = 4'd8;
      endcase
    end
  endfunction



  reg [15:0] dq_out;
  reg        dq_oe;    // 是SDRAM输出
  reg [ 8:0] cur_a;    // 突发传输的当前列地址
  reg [ 1:0] cur_ba;

  reg [12:0] active_row [0:3];  // ACTIVE 命令激活的行, 每个 bank 一行

  assign dq = dq_oe ? dq_out : 16'bz;

  always @(*) begin
    next = state;

    case (state)

      IDLE: begin
        if (ctrl == 4'b0101) begin   // READ
          next = READ_WAIT;
        end 
        else if (ctrl == 4'b0100) begin   // WRITE
          next = WRITE;
        end
      end


      READ_WAIT: begin
        // 最后一个等待周期: 再下一拍(寄存器输出)正好是 CAS latency 到达的拍
        if (cas_counter <= 3'd1) begin
          next = READ;
        end
      end

      READ: begin
        if (ctrl == 4'b0110 || burst_counter == 4'd0) begin   // burst terminate
          next = IDLE;
        end else begin
          next = READ;
        end
      end

      WRITE: begin
        if (ctrl == 4'b0110 || burst_counter == 4'd0) begin   // burst terminate
          next = IDLE;
        end else begin
          next = WRITE;
        end
      end

    endcase
  end

  always @(posedge clk) begin
    if (!cke) begin
      state <= IDLE;

      Mode_Reg <= 13'b0;
      cas_counter <= 3'b0;
      burst_counter <= 4'b0;
      cur_a <= 9'b0;
      cur_ba <= 2'b0;
      dq_out <= 16'b0;
      dq_oe <= 1'b0;

    end else begin
      state <= next;

/*
    CS#	RAS#	CAS#	WE#	    命令名称	               命令含义
    1	   X	    X	    X	    COMMAND INHIBIT	         无命令
    0	   1	    1	    1	    NO OPERATION	           NOP

    0	   0	    1	    1	    ACTIVE	                激活目标存储体的一行    @@

    0	   1	    0	    1	    READ	                  读出目标存储体的一列    @@
    0	   1	    0	    0	    WRITE	                  写入目标存储体的一列    @@

    0	   1	    1	    0	    BURST TERMINATE	        停止当前的突发传输      @@

    0	   0	    1	    0	    PRECHARGE	              关闭存储体中已激活的行(预充电)  (NOP)
    0	   0	    0	    1	    AUTO REFRESH	          刷新   (NOP)
    
    0	   0	    0	    0	    LOAD MODE REGISTER	    设置Mode寄存器        @@


    burst_length = Mode_Reg[2:0];   // 要支持111, 整页burst
    burst_type = Mode_Reg[3];   // 只承认0, 不然卡死
    cas_latency = Mode_Reg[6:4];
    op_mode = Mode_Reg[8:7];    // 只承认0, 不然卡死
    burst_mode = Mode_Reg[9];   // 只承认0, 不然卡死

*/

      case(state)
        IDLE: begin
            if (ctrl == 4'b0000) begin  // MODE
            Mode_Reg <= a;                        
            end 
            else if (ctrl == 4'b0011) begin     // ACTIVE 读行地址
            active_row[ba] <= a;                  
            end
            else if (ctrl == 4'b0101) begin       // READ  读列地址
            cas_counter <= Mode_Reg[6:4] - 3'd1;  
            cur_a <= a[8:0];
            cur_ba <= ba;
            // ⭐ 强制单字访问: 颗粒每次 READ 只输出 1 个字就回 IDLE,
            //    因为 AXI 控制器是"每个 beat 发一次 READ", 颗粒若自己再突发
            //    就会和控制器抢总线/被丢命令 -> burst 数据部分错乱
            burst_counter <= 4'd1;
            dq_oe <= 1'b0;
            end 
            else if (ctrl == 4'b0100) begin    // WRITE
            // WRITE 命令与第一个数据同拍出现在总线上, 这里就要写下去
            if (!dqm[0]) memory[ba][active_row[ba]][a[8:0]][7:0]  <= dq[7:0];
            if (!dqm[1]) memory[ba][active_row[ba]][a[8:0]][15:8] <= dq[15:8];
            cur_a <= a[8:0] + 9'd1;
            cur_ba <= ba;
            // ⭐ 同上: 写也只写 1 个字就回 IDLE
            burst_counter <= 4'd0;
            end
        end

        READ_WAIT: begin
            if (cas_counter <= 3'd1) begin
            dq_oe <= 1'b1;
            dq_out <= memory[cur_ba][active_row[cur_ba]][cur_a];
            cur_a <= cur_a + 9'd1;
            burst_counter <= burst_counter - 4'd1;
            end else begin
            cas_counter <= cas_counter - 3'd1;
            end
        end

        READ: begin
            if (ctrl == 4'b0110 || burst_counter == 4'd0) begin
            dq_oe <= 1'b0;
            dq_out <= 16'b0;
            end else begin
            dq_oe <= 1'b1;
            dq_out <= memory[cur_ba][active_row[cur_ba]][cur_a];
            cur_a <= cur_a + 9'd1;
            burst_counter <= burst_counter - 4'd1;
            end
        end

        WRITE: begin
            if (ctrl != 4'b0110 && burst_counter != 4'd0) begin
            if (!dqm[0]) memory[cur_ba][active_row[cur_ba]][cur_a][7:0]  <= dq[7:0];
            if (!dqm[1]) memory[cur_ba][active_row[cur_ba]][cur_a][15:8] <= dq[15:8];
            cur_a <= cur_a + 9'd1;
            burst_counter <= burst_counter - 4'd1;
            end
        end

      endcase

    end
  end
endmodule
