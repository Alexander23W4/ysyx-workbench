module sdram_chip(
    input        clk,
    input        cke,

    input        cs,
    input        ras,
    input        cas,
    input        we,

    input [12:0] a,   // addr   行地址是13bit, 列地址是9bit
    input [1:0]  ba,  // bank addr (储存体地址)
    input [1:0]  dqm, // 高有效, 但是这个是掩码, 所以1代表屏蔽, 0代表正常传输
    inout [15:0] dq 

);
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


    burst_length = Mode_Reg[2:0];   // 000：1 拍  001：2 拍  010：4 拍  011：8 拍  111：连续整页，仅支持顺序模式
    burst_type = Mode_Reg[3];       // 只承认0   顺序递增，到突发块末尾后回绕
    cas_latency = Mode_Reg[6:4];    // CL
    op_mode = Mode_Reg[8:7];        // 只承认0   正常工作
    burst_mode = Mode_Reg[9];       // 只承认0   读和写都按 [2:0] 指定的长度传输

*/

    reg [15:0] memory [0:3][0:8191][0:511];  


    localparam IDLE = 1'b0, READ = 1'b1;

    reg state, next;
    reg [12:0] Mode_Reg;
    reg [2:0] cas_counter;

    reg [8:0] cur_a;    // 突发传输的当前列地址
    reg [1:0] cur_ba;
    reg [12:0] active_row [0:3];  // ACTIVE 命令激活的行, 每个 bank 一行


    wire [3:0] ctrl = {cs, ras, cas, we};

    wire dq_oe = cke && (state == READ) && (cas_counter == 3'd0);

    assign dq = dq_oe ? memory[cur_ba][active_row[cur_ba]][cur_a] : 16'hzzzz;

    always @(*) begin
    next = state;

    case (state)

        IDLE: begin
            if (ctrl == 4'b0101) begin   // READ
                next = READ;
            end 
        end

        READ: begin
            if (cas_counter == 3'b0) begin   
                next = IDLE;
            end
        end

        

    endcase
    end

    always @(posedge clk) begin
        if (!cke) begin
            state <= IDLE;

            Mode_Reg <= 13'b0;
            cas_counter <= 3'b0;
            cur_a <= 9'b0;
            cur_ba <= 2'b0;

        end else begin
            state <= next;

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
                end 
                else if (ctrl == 4'b0100) begin    // WRITE
                    if (!dqm[0]) memory[ba][active_row[ba]][a[8:0]][7:0]  <= dq[7:0];
                    if (!dqm[1]) memory[ba][active_row[ba]][a[8:0]][15:8] <= dq[15:8];
                end
            end

            READ: begin
                if(cas_counter != 3'b0) begin
                    cas_counter <= cas_counter - 3'b1;
                end
            end

            endcase

        end
    end
endmodule
