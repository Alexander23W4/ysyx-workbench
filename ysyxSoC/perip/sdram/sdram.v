/*

CS#	RAS#	CAS#	WE#	    命令名称	               命令含义
1	   X	    X	    X	    COMMAND INHIBIT	         无命令
0	   1	    1	    1	    NO OPERATION	           NOP

0	   0	    1	    1	    ACTIVE	                激活目标存储体的一行

0	   1	    0	    1	    READ	                  读出目标存储体的一列
0	   1	    0	    0	    WRITE	                  写入目标存储体的一列

0	   1	    1	    0	    BURST TERMINATE	        停止当前的突发传输

0	   0	    1	    0	    PRECHARGE	              关闭存储体中已激活的行(预充电)  (NOP)
0	   0	    0	    1	    AUTO REFRESH	          刷新   (NOP)
  
0	   0	    0	    0	    LOAD MODE REGISTER	    设置Mode寄存器

CAS: 接收到READ命令, 把数据放到DQ总线上, 之间的时间延迟 delay

你需要实现SDRAM控制器会发送的命令, 其中PRECHARGE和AUTO REFRESH命令与存储单元的电气特性相关, 在仿真环境中不必考虑, 因此可以将其实现成NOP. 
此外, Mode寄存器只需要实现CAS Latency 和 Burst Length, 其他字段可忽略.



SDRAM总线接口中部分信号的位宽

如果你使用Verilog
相反, 你可以在ysyxSoC/Makefile中添加一些命令, 这些命令可以在生成ysyxSoC/build/ysyxSoCFull.v后自动修改信号的位宽

SDRAM控制器的内部实现
实现位扩展后, 就不需要通过突发传输模式来访问SDRAM颗粒了, 经过一个CAS latency后, 就可以从扩展后的颗粒中读出32位数据. 

尝试运行一些benchmark, 对比位扩展前后的性能变化.

*/


module sdram(

  input clk,
  input cke,

  input cs,    // 这几个都是低有效
  input ras,
  input cas,
  input we,

  input [12:0] a,   // addr
  input [1:0] ba,   // bank addr (储存体地址)

  input [3:0] dqm,    // 数据掩码  位扩展: 2 片 x16, 每片 2 个 DQM
  inout [31:0] dq,    // 数据     位扩展: 32 位数据总线

  input sel      // Rank select for the current command (byte address bit 26)

);

  // Mode register loads, refresh, and all-bank precharge select both ranks.
  wire mode_or_refresh = !cs && !ras && !cas;
  wire precharge_all   = !cs && !ras && cas && !we && a[10];
  wire broadcast_cmd   = mode_or_refresh || precharge_all;

  sdram_cmb cmb0(
    .clk(clk), .cke(cke), .cs(cs | ( sel & ~broadcast_cmd)), .ras(ras), .cas(cas), .we(we),
    .a(a), .ba(ba), .dqm(dqm), .dq(dq)
  );

  sdram_cmb cmb1(
    .clk(clk), .cke(cke), .cs(cs | (~sel & ~broadcast_cmd)), .ras(ras), .cas(cas), .we(we),
    .a(a), .ba(ba), .dqm(dqm), .dq(dq)
  );

endmodule




