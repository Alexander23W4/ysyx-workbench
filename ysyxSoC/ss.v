

module axi4_delayer(
  input         clock,
  input         reset,

  output reg        in_arready,
  input         in_arvalid,
  input  [3:0]  in_arid,
  input  [31:0] in_araddr,
  input  [7:0]  in_arlen,
  input  [2:0]  in_arsize,
  input  [1:0]  in_arburst,
  input         in_rready,
  output reg        in_rvalid,
  output reg [3:0]  in_rid,
  output reg [31:0] in_rdata,
  output reg [1:0]  in_rresp,
  output reg        in_rlast,
  output reg        in_awready,
  input         in_awvalid,
  input  [3:0]  in_awid,
  input  [31:0] in_awaddr,
  input  [7:0]  in_awlen,
  input  [2:0]  in_awsize,
  input  [1:0]  in_awburst,
  output reg        in_wready,
  input         in_wvalid,
  input  [31:0] in_wdata,
  input  [3:0]  in_wstrb,
  input         in_wlast,
  input         in_bready,
  output reg        in_bvalid,
  output reg [3:0]  in_bid,
  output reg [1:0]  in_bresp,

  input         out_arready,
  output reg        out_arvalid,
  output reg [3:0]  out_arid,
  output reg [31:0] out_araddr,
  output reg [7:0]  out_arlen,
  output reg [2:0]  out_arsize,
  output reg [1:0]  out_arburst,
  output reg        out_rready,
  input         out_rvalid,
  input  [3:0]  out_rid,
  input  [31:0] out_rdata,
  input  [1:0]  out_rresp,
  input         out_rlast,
  input         out_awready,
  output reg        out_awvalid,
  output reg [3:0]  out_awid,
  output reg [31:0] out_awaddr,
  output reg [7:0]  out_awlen,
  output reg [2:0]  out_awsize,
  output reg [1:0]  out_awburst,
  input         out_wready,
  output reg        out_wvalid,
  output reg [31:0] out_wdata,
  output reg [3:0]  out_wstrb,
  output reg        out_wlast,
  output reg        out_bready,
  input         out_bvalid,
  input  [3:0]  out_bid,
  input  [1:0]  out_bresp
);

  parameter R = 10;
  parameter SDRAM_LOW = 32'ha0000000, SDRAM_HIGH = 32'hbfffffff;


  localparam R_IDLE  = 2'b00, R_READ  = 2'b01, R_DELAY = 2'b10;
  reg [1:0]  r_state, r_next;

  reg [31:0] r_counter;
  reg [31:0] rdata_save;
  reg [1:0]  rresp_save;

  always @(posedge clock or posedge reset) begin
    if (reset) begin
      r_state <= R_IDLE;
      r_counter <= 32'b0;

    end else begin
      r_state <= r_next;

      case (r_state)

        R_READ: begin
          r_counter <= r_counter + (R - 1);

          if (out_rvalid && out_rlast) begin
            rresp_save <= out_rresp;
            rdata_save <= out_rdata;
          end
        end

        R_DELAY: begin
          if (r_counter != 32'b0)
            r_counter <= r_counter - 32'b1;
        end

        default: ;
      endcase
    end
  end


  always @(*) begin
    r_next = r_state;

    in_arready  = out_arready;
    out_arvalid = in_arvalid;
    out_arid    = in_arid;
    out_araddr  = in_araddr;
    out_arlen   = in_arlen;   //
    out_arsize  = in_arsize;
    out_arburst = in_arburst;

    out_rready = in_rready;
    in_rvalid  = out_rvalid;   //
    in_rid     = out_rid;
    in_rdata   = out_rdata;   //
    in_rresp   = out_rresp;   //
    in_rlast   = out_rlast;   //

    case (r_state)
      R_IDLE: begin
        if (in_arvalid && out_arready && in_araddr >= SDRAM_LOW && in_araddr <= SDRAM_HIGH) begin
          r_next = R_READ;
        end
      end

      R_READ: begin
        out_rready = 1'b1;      

        if (out_rvalid && out_rlast)
          r_next = R_DELAY;
      end

      R_DELAY: begin
        in_rvalid = 1'b0;

        if (r_counter == 32'b0) begin
          in_rvalid = 1'b1;
          in_rid    = r_rid;
          in_rdata  = r_rdata;
          in_rresp  = r_rresp;
          in_rlast  = 1'b1;

          if (in_rready)
            r_next = R_IDLE;
        end
      end
    endcase
  end


  // ------------------------------------------------------------------
  // 写通道状态
  // ------------------------------------------------------------------
  localparam W_IDLE  = 2'b00, W_WRITE = 2'b01, W_DELAY = 2'b10;

  reg [1:0]  w_state, w_next;
  reg [31:0] w_counter;
  reg [1:0]  bresp;
  reg [3:0]  bid;

  always @(posedge clock or posedge reset) begin
    if (reset) begin
      w_state   <= W_IDLE;
      w_counter <= 32'b0;
      w_bresp   <= 2'b0;
      w_bid     <= 4'b0;
    end else begin
      w_state <= w_next;

      case (w_state)
        W_IDLE:  w_counter <= 32'b0;

        W_WRITE: begin
          w_counter <= w_counter + (R - 1);
          if (out_bvalid) begin
            w_bresp <= out_bresp;
            w_bid   <= out_bid;
          end
        end

        W_DELAY: begin
          if (w_counter != 32'b0)
            w_counter <= w_counter - 32'b1;
        end
      endcase
    end
  end


  // ------------------------------------------------------------------
  // 组合逻辑: 写通道
  // ------------------------------------------------------------------
  always @(*) begin
    w_next = w_state;

    // 默认: 不接收新的 AW, 地址通道透传
    in_awready  = 1'b0;
    out_awvalid = 1'b0;
    out_awid    = in_awid;
    out_awaddr  = in_awaddr;
    out_awlen   = in_awlen;
    out_awsize  = in_awsize;
    out_awburst = in_awburst;

    // W 通道一直透传 (单拍写; 即使 AW 先到、W 后到也不会丢)
    in_wready  = out_wready;
    out_wvalid = in_wvalid;
    out_wdata  = in_wdata;
    out_wstrb  = in_wstrb;
    out_wlast  = in_wlast;

    // 默认: B 通道透传
    out_bready = in_bready;
    in_bvalid  = out_bvalid;
    in_bid     = out_bid;
    in_bresp   = out_bresp;

    case (w_state)
      W_IDLE: begin
        in_awready  = out_awready;
        out_awvalid = in_awvalid;

        if (in_awvalid && out_awready &&
            in_awaddr >= SDRAM_LOW && in_awaddr <= SDRAM_HIGH)
          w_next = W_WRITE;
      end

      W_WRITE: begin
        out_bready = 1'b1;      // 收下 B
        in_bvalid  = 1'b0;

        if (out_bvalid)
          w_next = W_DELAY;
      end

      W_DELAY: begin
        in_bvalid = 1'b0;

        if (w_counter == 32'b0) begin
          in_bvalid = 1'b1;
          in_bid    = w_bid;
          in_bresp  = w_bresp;

          if (in_bready)
            w_next = W_IDLE;
        end
      end
    endcase
  end

endmodule
