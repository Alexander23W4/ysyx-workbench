//-----------------------------------------------------------------
// 一对颗粒: 2 片 x16 做位扩展, 拼出一条 32 位数据总线
//-----------------------------------------------------------------
module sdram_cmb(
  input        clk,
  input        cke,

  input        cs,
  input        ras,
  input        cas,
  input        we,

  input [12:0] a,
  input [ 1:0] ba,
  input [ 3:0] dqm,
  inout [31:0] dq
);

  sdram_chip u_chip0(
    .clk(clk), .cke(cke), .cs(cs), .ras(ras), .cas(cas), .we(we),
    .a(a), .ba(ba), .dqm(dqm[1:0]), .dq(dq[15:0])
  );

  sdram_chip u_chip1(
    .clk(clk), .cke(cke), .cs(cs), .ras(ras), .cas(cas), .we(we),
    .a(a), .ba(ba), .dqm(dqm[3:2]), .dq(dq[31:16])
  );

endmodule