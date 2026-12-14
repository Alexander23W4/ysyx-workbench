`timescale 1ns / 10ps

// Refer to the data sheet for the flash instructions at
// https://www.winbond.com/hq/product/code-storage-flash-memory/serial-nor-flash/?__locale=zh

// 这个模块包括SPI slave 和 flash内部的控制逻辑, 正常说是集成在flash芯片内部的逻辑

// flash结构: Block -> Sector -> Page
// flash的写这里不实现, 写flash是写0直接写, 写1要先读取整个Sector到RAM, 写RAM, 然后擦除Sector(这时全部变成1), 然后从RAAM写回到flash

// flash不采用并行片间通信(类似SDRAM) 而是采用SPI/类SPI通信 是因为flash本身读取速度就满, 这么高的带宽完全是浪费

import "DPI-C" function void flash_read(input int addr, output int data);

module flash (
  input  sck,
  input  ss,
  input  mosi,
  output reg miso
);
  wire reset = ss;

  localparam [2:0] CMD = 2'b00, ADDR = 2'b01, DATA = 2'b10;

  reg [6:0] counter;
  reg [7:0] cmd;
  reg [23:0] addr;
  reg [31:0] data;

  wire [6:0] data_cnt = counter - 7'd33;
  wire [31:0] data_m = data << data_cnt;

  reg [2:0] state, next;


  always @(posedge sck or posedge reset) begin   // 因为ss是低有效, 所以判断negedge, 证明从没选上到选上了, 这是状态机才启动
    if(reset) begin
      state <= CMD;
      cmd <= 8'b0;
      addr <= 24'b0;
      counter <= 7'b0;

    end else begin
      state <= next;

      case(state)
        CMD: begin
          if(counter != 7'd8) begin
            cmd <= {cmd[6:0], mosi};
          end else begin
            addr <= {23'b0, mosi};  // 这一拍收到地址最高位 A23
          end
          counter <= counter + 7'd1;
        end
        ADDR: begin
          if(counter != 7'd32) begin
            addr <= {addr[22:0], mosi};
          end
          counter <= counter + 7'd1;
        end
        DATA: begin   // MSB
          if(counter != 7'd64) begin
            counter <= counter + 7'd1;
          end
        end
      endcase
    end
  end

  always @(*) begin
    next = state;
    miso = 1'b0;
    
    case(state)
      CMD: begin    // MOSI发是MSB, 所以左移
        if(counter == 7'd8) begin
          next = ADDR;
        end
      end
      ADDR: begin
        if(counter == 7'd32) begin
          next = DATA;
        end
      end
      DATA: begin
        flash_read({8'b0, addr}, data);
        miso = data_m[31];
      end
    endcase
  end




endmodule



