`timescale 1ns/1ps

module i2c_tb;
reg clk;
reg reset;
reg start;
reg slave_sel;
reg rw;
reg [7:0] reg_addr;
reg [7:0] tx_data;
wire busy;
wire done;
wire ack_error;
wire [7:0] rx_data;
tri1 sda;
tri1 scl;  //bidirectional data

//---------MASTER_I2C-----------

i2c_master #(
   .clk_freq(50000000),
   .i2c_freq(100000)
) m_master (
   .clk(clk),
   .reset(reset),
   .start(start),
   .slave_sel(slave_sel),
   .rw(rw),
   .reg_addr(reg_addr),
   .tx_data(tx_data),
   .rx_data(rx_data),
   .busy(busy),
   .done(done),
   .ack_error(ack_error),
   .sda(sda),
   .scl(scl)
);

//--------SLAVE_I2C----------
wire slave_sda_drive_low;

assign sda = slave_sda_drive_low ? 1'b0 : 1'bz;

 i2c_slave #(
    .SLAVE_ADDR(7'h40)
) s_slave (
    .clk(clk),
    .reset(reset),
    .sda_in(sda),
    .sda_drive_low(slave_sda_drive_low),
    .scl(scl)
);

initial begin 
 clk = 1'b0;
 forever #10 clk = ~clk;
end


//------transmit task-----------
task run_transaction;
  input rw_value;
  input [7:0]reg_value;
  input [7:0]data_value;
   
  integer countt;
begin
    @(negedge clk);

    rw       = rw_value;
    reg_addr = reg_value;
    tx_data  = data_value;
    start    = 1'b1;

    countt = 0;

    @(negedge clk);
    start = 1'b0;

    while ((done !== 1'b1) &&
           (countt < 100000)) begin

        @(posedge clk);
        countt = countt + 1;
    end                                   //   Drive DUT inputs	-  negedge
                                               //   DUT captures inputs  - posedge                                                                                                                                                                                                                                                                                                                                 
 if(done !== 1'b1) begin
    $display("ERROR: transmit timeout!");
    $display("DEBUG INFORMATION:");
    $display("busy      = %b", busy);
    $display("done      = %b", done);
    $display("ack_error = %b", ack_error);
    $display("state     = %d", m_master.state);
    $display("phase     = %d", m_master.phase);
    $display("SCL       = %b", scl);
    $display("SDA       = %b", sda);
    $fatal;
end
   @(negedge clk);

            $display("--------------------------------");
            $display("Transaction completed");
            $display("RW        = %b", rw_value);
            $display("Reg Addr  = %h", reg_value);
            $display("TX Data   = %h", data_value);
            $display("RX Data   = %h", rx_data);
            $display("ACK Error = %b", ack_error);
            $display("--------------------------------");
end 

endtask


initial begin  //--------- apply reset  and drive  dut datas at  negedge 
  reset = 1'b1;
  start = 1'b0;
  slave_sel = 1'b0;
  rw     = 1'b0;
  reg_addr = 8'h00;
  tx_data  = 8'h00;
  
  $dumpfile("i2c_waveform.vcd");
  $dumpvars(0, i2c_tb);
  
  repeat (10) @(negedge clk);
  

  //---------- release reset 
   reset = 1'b0;
  repeat (10) @(negedge clk);
    
  $display("\n===== I2C WRITE TEST =====");

   run_transaction( 
   1'b0, 8'h10 , 8'hA5 );

if (s_slave.mem[8'h10] ==  8'hA5) begin
    $display("PASS: slave memory write successful");
end 
 else begin
    $display("FAIL: slave memory write incorrect");
    $display("actual memory = %h ", s_slave.mem[8'h10]);
    $fatal;
end 


   $display("\n======= I2C READ TEST =====");

      run_transaction(
       1'b1, 8'h10, 8'h00  //TX DATA UNUSED FOR READ
);
  

   if (rx_data === 8'hA5) begin  // "===" case equality is used for compare x ,z 
        $display("PASS: Master received correct data");
   end 
   else begin 
        $display("FAIL: read data mismatch");
        $display("expected:  A5");
        $display("actual = %h" , rx_data);
        $fatal;
end
  
   if (ack_error == 1'b0 ) begin 
      $display ("pass: no ack error");
   end 
    else begin
       $display("fail: ack error detected");
       $fatal;
    end
    

   $display("---------- tests completed -----------");
 #100;
 $finish;
 end 
reg [3:0] prev_slave_state;

initial prev_slave_state = 4'hF;

always @(posedge clk) begin
    if (s_slave.state !== prev_slave_state) begin

        $display(
            "SLAVE STATE CHANGE: time=%0t old=%0d new=%0d rw=%b addr=%h mem=%h",
            $time,
            prev_slave_state,
            s_slave.state,
            s_slave.rw,
            s_slave.register_addr,
            s_slave.mem[8'h10]
        );

        prev_slave_state = s_slave.state;
    end
end
endmodule

    
