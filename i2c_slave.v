`timescale 1ns/1ps
module i2c_slave #(
    parameter SLAVE_ADDR = 7'H40
)(

  input wire  clk ,
  input wire reset ,
  input wire   scl,
  input wire sda_in,
  output reg sda_drive_low  
);


// --------- synchronizer
reg scl0_sync;   // 1st sync
reg scl1_sync;   // 2nd 
reg scl_prev;    // high or low detect 
reg sda0_sync;   // 1st sync
reg sda1_sync;   // 2nd 
reg sda_prev;    // high or low detect 


wire scl_rise = scl1_sync & ~scl_prev; //scl rising   after sync
wire scl_fall = ~scl1_sync & scl_prev;  // scl falling

wire start_detect = sda_prev & ~sda1_sync & scl1_sync;
wire stop_detect = ~sda_prev & sda1_sync & scl1_sync;

//---------- SLAVE FSM STATES -------

localparam IDLE                 = 4'd0 ;
localparam RX_ADDR              = 4'd1 ;
localparam ACK_ADDR    	 	= 4'd2 ;
localparam RX_REG      		= 4'd3 ;
localparam ACK_REG      	= 4'd4 ;
localparam RX_DATA      	= 4'd5 ;
localparam ACK_DATA     	= 4'd6 ;
localparam TX_DATA      	= 4'd7 ;
localparam WAIT_MASTER_ACK      = 4'd8 ;


reg [3:0] state;
reg [7:0] shift_reg;
reg [7:0] register_addr;
reg [3:0] bit_count;
reg [1:0] ack_phase;
reg rw;
reg address_match;
reg tx_byte_done;
 

reg [7:0] mem [0: 255];
integer i;

wire [7:0] incoming_byte = {shift_reg[6:0], sda1_sync};

always @(posedge clk or posedge reset) begin
      if (reset) begin
          scl0_sync  <= 1'b1;
	  scl1_sync  <= 1'b1;
	  scl_prev  <= 1'b1;
	  sda0_sync  <= 1'b1;
          sda1_sync  <= 1'b1;
  	  sda_prev  <= 1'b1;
	  sda_drive_low <= 1'b0;
	  state     <= IDLE;
          shift_reg  <= 8'h00;
	  register_addr <= 8'h00;
          bit_count     <= 0;
	  rw            <= 0;
	  address_match <= 0;
          ack_phase     <= 0;
  	  tx_byte_done  <= 0;
       for (i = 0; i < 256 ; i = i +1 )
            mem[i] <= 8'h00;
    end

       else begin 
           scl0_sync <= scl;
 	   scl1_sync <= scl0_sync;
 	   scl_prev  <= scl1_sync;
	   sda0_sync <= sda_in;
	   sda1_sync <= sda0_sync;
           sda_prev  <= sda1_sync;


         if (start_detect) begin
            state <= RX_ADDR;
 	    bit_count <= 0;
	    shift_reg <= 8'h00;
	    sda_drive_low <=  1'b0;
          end

        else if (stop_detect) begin
         	state <= IDLE;
		bit_count <= 0;
		ack_phase <= 0;
		sda_drive_low <= 1'b0;
	end

 	else begin
 		case(state)
		   IDLE: begin
			sda_drive_low <= 1'b0;
		    end

	RX_ADDR: begin
		sda_drive_low <= 1'b0;
		if(scl_rise) begin
		   if(bit_count == 7) begin
			shift_reg <= incoming_byte;
			rw 	  <= incoming_byte[0];
			
			  if (incoming_byte[7:1] == SLAVE_ADDR)
				address_match <= 1'b1;
			   else
				address_match <= 1'b0;
				bit_count     <= 0 ;
				ack_phase      <= 0 ;
				state          <= ACK_ADDR;
			   end
			   else begin
				shift_reg <= incoming_byte;
				bit_count <= bit_count + 1'b1;
		           end
			end
		   end

	ACK_ADDR: begin
	       case(ack_phase)
		  0: begin
			 if(scl_fall) begin
			   sda_drive_low <= address_match;
			    ack_phase    <= 1'b1;
			 end 
		     end

		  1: begin
                       if (scl_rise)
		          ack_phase <= 2;
			end
		   2: begin
			if(scl_fall) begin
 				sda_drive_low <= 1'b0;
				ack_phase <= 0;
				   if (address_match) begin
					bit_count <= 0;
				        shift_reg <= 8'h00;
				   if (rw == 1'b0)
					state <= RX_REG;
				   else begin
					shift_reg <= mem[register_addr];
					sda_drive_low <= 1'b0;
					bit_count <= 0 ;
					tx_byte_done <= 0;
					state <= TX_DATA;
		        	end
    		      end
   		         else begin
				state <= IDLE ;
			    end
			end
		   end
		endcase
	      end 


           RX_REG: begin
		sda_drive_low <= 1'b0;
  		if(scl_rise) begin
			if (bit_count == 7) begin
			   register_addr <= incoming_byte;
			   shift_reg     <= incoming_byte;
			   bit_count     <= 0;
			   ack_phase     <= 0;
		           state         <= ACK_REG;
			end
		 	else begin
			   shift_reg <= incoming_byte;
			   bit_count <= bit_count + 1'b1;
 			end
		end
 	 end 

	  ACK_REG : begin
	       case(ack_phase)
		  0: begin
			 if(scl_fall) begin
			   sda_drive_low <= address_match;
			    ack_phase    <= 1'b1;
			 end 
		     end

		  1: begin
                       if (scl_rise)
		          ack_phase <= 2;
			end
		   2: begin
			if(scl_fall) begin
 				sda_drive_low <= 1'b0;
				ack_phase <= 0;
				bit_count <= 0;
				shift_reg <= 8'h00;
				state     <= RX_DATA;

			end
		   end

                endcase
           end


         RX_DATA: begin

		sda_drive_low <= 1'b0;
  		if(scl_rise) begin
			if (bit_count == 7) begin
			   mem[register_addr] <= incoming_byte;
			   shift_reg     <= incoming_byte;
			   bit_count     <= 0;
			   ack_phase     <= 0;
		           state         <= ACK_DATA;
			end
		 	else begin
			   shift_reg <= incoming_byte;
			   bit_count <= bit_count + 1'b1;
 			end
		end
 	 end 
  
          ACK_DATA : begin
	       case(ack_phase)
		  0: begin
			 if(scl_fall) begin
			   sda_drive_low <= 1'b1;
			    ack_phase    <= 1'b1;
			 end 
		     end

		  1: begin
                       if (scl_rise)
		          ack_phase <= 2;
			end
		   2: begin
			if(scl_fall) begin
 				sda_drive_low <= 1'b0;
				ack_phase <= 0;
				state     <= RX_DATA;

			end
		   end

                endcase
           end


  TX_DATA: begin

    // Drive current data bit while SCL is LOW
    if (scl_fall) begin
        sda_drive_low <= ~shift_reg[7];
    end

    // Count each transmitted bit on SCL rising edge
    if (scl_rise) begin
        if (bit_count == 7) begin
            tx_byte_done <= 1'b1;
        end
        else begin
            bit_count <= bit_count + 1'b1;
            shift_reg <= {shift_reg[6:0], 1'b0};
        end
    end

    // After 8 bits, release SDA for master's ACK/NACK
    if (tx_byte_done && scl_fall) begin
        sda_drive_low <= 1'b0;
        bit_count <= 0;
        state <= WAIT_MASTER_ACK;
    end

end

           WAIT_MASTER_ACK: begin 
          		sda_drive_low  <= 1'b0;
			if (scl_rise) begin
				if ( sda_in == 1'b0) begin
                                // Master wants another byte.
                                // This simple Slave sends only one byte per read.
                                // A further byte is not implemented here.
                         end
                     end
 		       if(scl_fall) begin
			    sda_drive_low  <= 1'b0;
 			     state         <= IDLE;
			end
		  end
            
 	   default: begin
 			state <= IDLE;
			sda_drive_low <= 1'b0;
			bit_count     <= 0;
			ack_phase     <= 0;
                    end
           endcase
        end
      end 
    end 
endmodule 