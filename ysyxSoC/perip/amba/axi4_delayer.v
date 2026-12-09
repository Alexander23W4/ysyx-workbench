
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

  localparam IDLE = 2'b00, READ = 2'b01, WRITE = 2'b10, DELAY = 2'b11;
  reg [1:0] state, next;

  reg [31:0] counter;
  reg [1:0]  rresp_save;            
  reg [1:0]  bresp_save;
  reg [31:0] rdata_save;

  reg io;   // 这周期是读还是写  0 read, 1 write


  always @(posedge clock or posedge reset) begin
    if(reset) begin
      state <= IDLE;

      counter <= 32'b0;

    end else begin
      state <= next;

      case(state) 

        READ: begin
          counter <= counter + R - 1;
          io <= 1'b0;
          if(out_rvalid && out_rlast) begin
            rresp_save <= out_rresp;
            rdata_save <= out_rdata;
          end
        end

        WRITE: begin
          counter <= counter + R - 1;
          io <= 1'b1;
          if(out_bvalid) begin
            bresp_save <= out_bresp;
          end
         end

        DELAY: begin
          if(counter != 0) begin
            counter <= counter - 32'b1;
          end
        end

        default: ;
      endcase


      if(state == WRITE) begin
        // B 还没回来就继续攒(回来的那一拍不算), 回来了就开始泄(含回来的那一拍)
        if(!b_received && !b_arriving) begin
          write_counter <= write_counter + STEP;
        end else if(write_counter != 0) begin
          write_counter <= write_counter - 1'b1;
        end

        // 收 B
        if(b_arriving) begin
          b_received <= 1'b1;
          bid_save   <= out_bid;
          bresp_save <= out_bresp;
        end
      end

    end
  end

  always @(*) begin
    next = state;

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

    in_awready  = out_awready;
    out_awvalid = in_awvalid;
    out_awid    = in_awid;
    out_awaddr  = in_awaddr;
    out_awlen   = in_awlen;
    out_awsize  = in_awsize;
    out_awburst = in_awburst;

    in_wready  = out_wready;
    out_wvalid = in_wvalid;
    out_wdata  = in_wdata;
    out_wstrb  = in_wstrb;
    out_wlast  = in_wlast;

    out_bready = in_bready;   
    in_bvalid  = out_bvalid;  //
    in_bid     = out_bid;
    in_bresp   = out_bresp;

    case (state)
      IDLE: begin
        if(in_arvalid && in_araddr >= SDRAM_LOW && in_araddr <= SDRAM_HIGH) begin
          if(out_arready) begin
            next = READ;
          end
        end
        else if(in_awvalid && in_awaddr >= SDRAM_LOW && in_awaddr <= SDRAM_HIGH) begin
          if(out_awready) begin
            next = WRITE;
          end
        end
      end

      READ: begin

        out_rready = 1'b1;

        in_rvalid  = 1'b0;
        in_rdata   = 32'b0;
        in_rresp   = 2'b00;
        in_rlast   = 1'b0;

        if(out_rvalid && out_rlast) begin
          next = DELAY;
        end
      end

      WRITE: begin
        out_bready = 1'b1;

        in_bvalid  = 1'b0;
        in_bresp   = 2'b00;

        if(out_bvalid) begin
          next = DELAY;
        end
      end

      DELAY: begin
        in_rvalid = 1'b0;
        in_rdata = 32'b0;
        in_rresp = 2'b00;
        in_rlast = 1'b0;
        
        in_bvalid = 1'b0;
        in_bresp = 2'b00;

        if(counter == 32'b0) begin
          if(io) begin
            in_bresp = bresp_save;
            in_bvalid = 1'b1;
          end else begin
            in_rresp = rresp_save;
            in_rdata = rdata_save;
            in_rvalid = 1'b1;
            in_rlast = 1'b1;
          end

          next = IDLE; 
        end
        
      end

      default: ;
    endcase
  end


endmodule
