/*
VGA	   0x2100_0000~0x211f_ffff
这段地址空间其实是帧缓冲, 程序往其中写入像素信息, 即可在输出到NVBoard的VGA区域.

ysyxSoC/perip/vga/vga_top_apb.v   VGA控制器

关于帧缓冲, 目前你可以暂时使用SRAM等简单存储器的方式来实现. 
但需要注意, 在真实情况中, 这种实现方案的成本较高: 以上文提到的640x480分辨率为例, 如果每个像素占4字节, 将需要1.17MB的SRAM, 这将占用不少的流片面积
接入NVBoard, 绑定相关引脚

*/

/*
   像素格式 0x00RRGGBB: R = [23:16]  G = [15:8]  B = [7:0]

   标准 640x480 的 VGA 时序, 像素时钟就是 clock:
       x_cnt 数 1..800 : 1..96 是行同步(低), 97..144 后沿, 145..784 有效(640点), 785..800 前沿
       y_cnt 数 1..525 : 1..2 是场同步(低), 3..35 后沿, 36..515 有效(480行), 516..525 前沿

*/

module vga_top_apb(
  input         clock,
  input         reset,

  input  [31:0] in_paddr,
  input         in_psel,
  input         in_penable,

  input  [2:0]  in_pprot,

  input         in_pwrite,
  input  [31:0] in_pwdata,
  input  [3:0]  in_pstrb,

  output reg    in_pready,
  output reg [31:0] in_prdata,
  output reg    in_pslverr,

  output [7:0]  vga_r,
  output [7:0]  vga_g,
  output [7:0]  vga_b,
  output        vga_hsync,
  output        vga_vsync,
  output        vga_valid
);

  // 帧缓冲 0x21000000~0x211fffff, 2MB, 2^19 个 32 位像素
  localparam FB_AW = 19;

  reg [31:0] fb [0:(1<<FB_AW)-1];    // 显存

  wire [FB_AW-1:0] fb_index = in_paddr[FB_AW+1:2];   // 显存字地址转化


  always @(posedge clock) begin
    if(in_penable && in_psel && in_pwrite) begin
      for (int i = 0; i < 4; i++) begin
        if (in_pstrb[i])
          fb[fb_index][8*i +: 8] <= in_pwdata[8*i +: 8];
      end
    end
  end

  
  always @(*) begin
    in_pready  = in_psel & in_penable;
    in_pslverr = 1'b0;
    in_prdata  = 32'h0;

    if(in_psel && in_penable && !in_pwrite) begin
      in_prdata = fb[fb_index];
    end
  end


// VGA output 

  localparam [9:0] H_TOTAL = 10'd800, H_SYNC = 10'd96, H_ACTIVE = 10'd144, H_BACKPORCH = 10'd784;
  localparam [9:0] V_TOTAL = 10'd525, V_SYNC = 10'd2,  V_ACTIVE = 10'd35,  V_BACKPORCH = 10'd515;

  reg [9:0] x_cnt;
  reg [9:0] y_cnt;

  // x, y计数
  always @(posedge clock) begin    
    if (reset) begin
      x_cnt <= 10'd1;
      y_cnt <= 10'd1;
    end 
    else if (x_cnt == H_TOTAL) begin
      x_cnt <= 10'd1;
      y_cnt <= (y_cnt == V_TOTAL) ? 10'd1 : (y_cnt + 10'd1);
    end else begin
      x_cnt <= x_cnt + 10'd1;
    end
  end

  // active -> backporch
  wire h_valid = (x_cnt > H_ACTIVE) & (x_cnt <= H_BACKPORCH);   
  wire v_valid = (y_cnt > V_ACTIVE) & (y_cnt <= V_BACKPORCH);   

  wire [9:0] h_addr = h_valid ? (x_cnt - (H_ACTIVE + 10'd1)) : 10'd0;   // 0..639
  wire [9:0] v_addr = v_valid ? (y_cnt - (V_ACTIVE + 10'd1)) : 10'd0;   // 0..479
  wire [18:0] vga_index = v_addr * 19'd640 + {9'b0, h_addr};


  wire [31:0] pixel = fb[vga_index];
  assign vga_r = pixel[23:16];
  assign vga_g = pixel[15:8];
  assign vga_b = pixel[7:0];

  assign vga_hsync = (x_cnt > H_SYNC);
  assign vga_vsync = (y_cnt > V_SYNC);
  assign vga_valid = h_valid & v_valid;   // ⭐ 接 NVBoard 的 VGA_BLANK_N


endmodule
