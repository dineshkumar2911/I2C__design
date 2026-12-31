`timescale 1ns/1ps
module i2c_master #(
   parameter clk_freq = 50000000,
   parameter i2c_freq = 100000

)(

  input clk , reset , start ,slave_sel , rw ,
  input [7:0] reg_addr,
  input [7:0] tx_data,
  output reg [7:0] rx_data,
  output reg busy ,
  output reg done ,
  output reg ack_error ,
   inout sda ,
  inout  scl
);

  // slave address 
 localparam slave0_addr = 7'h40;
 localparam slave1_addr = 7'h42;

  // clk divider
localparam half_period = clk_freq / (2 * i2c_freq);

 reg [31:0] clk_count;
 reg scl_internal;
 reg scl_enable;

 // -----open drain control 

reg sda_drive_low;
reg scl_drive_low;
wire sda_in;
wire scl_in;

assign sda = sda_drive_low ? 1'b0 : 1'bz;
assign scl = scl_drive_low ? 1'b0 : 1'bz;
assign sda_in = sda;
assign scl_in = scl;

localparam IDLE                = 4'd0;
localparam START_STATE         = 4'd1;
localparam SEND_ADD_W          = 4'd2;
localparam ACK_ADDR_W          = 4'd3;
localparam SEND_REG            = 4'd4;
localparam ACK_REG             = 4'd5;
localparam SEND_DATA           = 4'd6;
localparam ACK_DATA            = 4'd7;
localparam RESTART_STATE       = 4'd8;
localparam SEND_ADDR_R         = 4'd9;
localparam ACK_ADDR_R          = 4'd10;
localparam RECEIVE_DATA        = 4'd11;
localparam SEND_ACK            = 4'd12;
localparam STOP_ACK            = 4'd13;
localparam ERROR_STATE         = 4'd14;

reg [3:0] state;
reg [7:0] selected_address;
reg [7:0] shift_reg;
reg [7:0] receive_reg;
reg [3:0] bit_count;
reg [1:0] phase;
reg [7:0] saved_tx_data;
reg [7:0] saved_reg_addr;
reg selected_rw;

always @(posedge clk or posedge reset) begin
       if(reset) begin
          clk_count <= 0;
          scl_internal <= 1'b1;
       end
       else if (scl_enable) begin
            if(clk_count == half_period - 1) begin
               clk_count <= 0;
               scl_internal <= ~scl_internal;
             end 
             else begin
                clk_count <= clk_count + 1'b1;
              end
        end
        else begin
              clk_count <= 0;
              scl_internal <= 1'b1;
        end
end

always @(*) begin
      if (scl_enable && scl_internal == 1'b0)
          scl_drive_low = 1'b1;
      else 
          scl_drive_low = 1'b0;
      end

always @(posedge clk or posedge reset) begin
       if (reset) begin
          state        <= IDLE;
          sda_drive_low <= 1'b0;
          scl_enable     <= 1'b0;
          shift_reg     <= 8'h00;
          receive_reg   <= 8'h00;
          rx_data       <= 8'h00;
          bit_count     <= 0;
          phase         <= 0;
          selected_rw   <= 0;
          selected_address <= 8'h00;
          saved_reg_addr   <= 8'h00;
          saved_tx_data   <= 8'h00;
          busy             <= 1'b0;
          done             <= 1'b0;
          ack_error        <= 1'b0;
        end
        else begin
          done <= 1'b0;
          case(state)
               IDLE: begin
                   
                   sda_drive_low <= 1'b0;
		   scl_enable    <= 1'b0;
                   busy          <= 1'b0;
                   if(start) begin
 		      busy <= 1'b1;
		      ack_error <= 1'b0;
		      selected_rw <= rw;
  		      saved_reg_addr <= reg_addr;
		      saved_tx_data  <= tx_data;
 		      
                       if (slave_sel == 1'b0)
                           selected_address <= { slave0_addr , 1'b0 }; // slave 0 + write		  	   
	                else 
                            selected_address <= { slave1_addr , 1'b0 }; // slave 1 + write
                              


                            scl_enable <= 1'b1;
                            state      <= START_STATE;
                        end
                 end


                 START_STATE: begin
                   
                        if(scl_in == 1'b1) begin
                               
                           sda_drive_low <= 1'b1;
                           phase <= 0;
                           state  <= SEND_ADD_W;
                            shift_reg <= selected_address;
 			   bit_count <= 0;
                         end
                    end
                   
                 SEND_ADD_W: begin
	                 case (phase)
		               
			    0: begin
			       scl_enable <= 1'b1;
			       phase      <= 1 ;
			     end
	    		     	
                             1: begin
				if(scl_in == 1'b0) begin
                                sda_drive_low <= ~shift_reg[7];
 				phase <= 2;
   			        end
                              end
			     
			      2: begin
                                 if(scl_in == 1'b1) begin
                                     phase <= 3;
 				end
			     end 
			       3: begin
			          if(scl_in == 1'b0) begin
                                     
				     shift_reg <= {shift_reg[6:0], 1'b0};
				     bit_count <= bit_count + 1'b1;
 				     phase      <= 1;

					if(bit_count == 7) begin
					   sda_drive_low <= 1'b0 ;
                                           bit_count     <= 0;
					   phase         <= 0;
                                           state          <= ACK_ADDR_W;
      					 end
				    end
			       end							
                           endcase
                   end 

                  ACK_ADDR_W: begin
                          
                          case (phase) 
                              0: begin
                                   sda_drive_low <= 1'b0;
				    phase <= 1;
                              end
                               1: begin
                                    if(scl_in == 1'b0)
                                        phase <= 2;
			      end
			       2: begin
                                     if (scl_in == 1'b1) begin
                                         if(sda_in == 1'b1) begin
                                            ack_error <= 1'b1;
                                            state     <= ERROR_STATE;
 		                      end 
				      else begin
 					     phase <= 3;
                                       end
				    end
 				end
				3: begin
				    if(scl_in == 1'b0) begin
  					  phase  <= 0;
					  bit_count <= 0;
					  shift_reg <= saved_reg_addr;
					  state    <= SEND_REG;
  				    end
			          end
				endcase
			end
				
                   SEND_REG: begin
	                 case (phase)
		               
			    0: begin
			        phase      <= 1 ;
			     end
	    		     	
                             1: begin
				if(scl_in == 1'b0) begin
                                sda_drive_low <= ~shift_reg[7];
 				phase <= 2;
   			        end
                              end
			     
			      2: begin
                                 if(scl_in == 1'b1) begin
                                     phase <= 3; end
 				end
			
			       3: begin
			          if(scl_in == 1'b0) begin
                                     
				     shift_reg <= {shift_reg[6:0], 1'b0};
				     bit_count <= bit_count + 1'b1;
 				     phase      <= 1;

					if(bit_count == 7) begin
					   sda_drive_low <= 1'b0 ;
                                           bit_count     <= 0;
					   phase         <= 0;
                                           state          <= ACK_REG;
      					 end
				    end
			       end							
                           endcase
                   end 
			
	           ACK_REG: begin
                          
                          case (phase) 
                              0: begin
                                   sda_drive_low <= 1'b0;
				    phase <= 1;
                              end
                               1: begin
                                    if(scl_in == 1'b0)
                                        phase <= 2;
			      end
			       2: begin
                                     if (scl_in == 1'b1) begin
                                         if(sda_in == 1'b1) begin
                                            ack_error <= 1'b1;
                                            state     <= ERROR_STATE;
 		                      end 
				      else begin
 					     phase <= 3;
                                       end
				    end
 				end
				3: begin
				    if(scl_in == 1'b0) begin
  					  phase  <= 0;
					  bit_count <= 0;
				           if( selected_rw == 1'b0 ) begin
						shift_reg <= saved_tx_data;
						state     <= SEND_DATA;
					    end
				            else begin
						 state <= RESTART_STATE;
					    end
				   end
			        end
                             endcase
		   end


                     SEND_DATA: begin
	                 case (phase)
		               
			    0: begin
			       phase   <= 1 ;
			     end
	    		     	
                             1: begin
				if(scl_in == 1'b0) begin
                                sda_drive_low <= ~shift_reg[7];
 				phase <= 2;
   			        end
                              end
			     
			      2: begin
                                 if(scl_in == 1'b1) begin
                                     phase <= 3;
 				end
			      end 
			       3: begin
			          if(scl_in == 1'b0) begin
                                     
				     shift_reg <= {shift_reg[6:0], 1'b0};
				     bit_count <= bit_count + 1'b1;
 				     phase      <= 1;

					if(bit_count == 7) begin
					   sda_drive_low <= 1'b0 ;
                                           bit_count     <= 0;
					   phase         <= 0;
                                           state          <= ACK_DATA;
      					 end
				    end
			       end							
                           endcase
                   end 
           
                       ACK_DATA: begin
                          
                          case (phase) 
                              0: begin
                                   sda_drive_low <= 1'b0;
				    phase <= 1;
                              end
                               1: begin
                                    if(scl_in == 1'b0)
                                        phase <= 2;
			      end
			       2: begin
                                     if (scl_in == 1'b1) begin
                                         if(sda_in == 1'b1) begin
                                            ack_error <= 1'b1;
                                            state     <= ERROR_STATE;
 		                      end 
				      else begin
 					     phase <= 3;
                                       end
				    end
 				end
				3: begin
				    if(scl_in == 1'b0) begin
					  phase <= 0;
  					 state <= STOP_ACK;
                                    end
				end
   			    endcase
                          end
		     
			RESTART_STATE: begin                          
                          case (phase) 
                              0: begin
                                   sda_drive_low <= 1'b0;
				    phase <= 1;
                              end
                               1: begin
                                    if(scl_in == 1'b1)
                                        phase <= 2;
			      end
			       2: begin
                                   sda_drive_low <= 1'b1;
				   phase <= 0;
				   selected_address <= {selected_address[7:1], 1'b1};
				   shift_reg <=  {selected_address[7:1], 1'b1};
				   bit_count <= 0;
				   state <= SEND_ADDR_R;
				end
			   endcase
			 end


                         SEND_ADDR_R: begin
				case (phase)
			       0: begin
				    phase <= 1;
				  end
			       1: begin
				  if(scl_in == 1'b0) begin
				      sda_drive_low <= ~shift_reg[7];
				       phase <= 2;
				      end
				  end
                               2: begin
                                 if(scl_in == 1'b1) begin
                                     phase <= 3;
 				end 
                              end
			
			       3: begin
			          if(scl_in == 1'b0) begin
                                     
				     shift_reg <= {shift_reg[6:0], 1'b0};
				     bit_count <= bit_count + 1'b1;
 				     phase      <= 1;

					if(bit_count == 7) begin
					   sda_drive_low <= 1'b0 ;
                                           bit_count     <= 0;
					   phase         <= 0;
                                           state          <= ACK_ADDR_R;
      					 end
				    end
			       end							
                           endcase
                   end 


                     ACK_ADDR_R: begin
                          
                          case (phase) 
                              0: begin
                                   sda_drive_low <= 1'b0;
				    phase <= 1;
                              end
                               1: begin
                                    if(scl_in == 1'b0)
                                        phase <= 2;
			      end
			       2: begin
                                     if (scl_in == 1'b1) begin
                                         if(sda_in == 1'b1) begin
                                            ack_error <= 1'b1;
                                            state     <= ERROR_STATE;
 		                      end 
				      else begin
 					     phase <= 3;
                                       end
				    end
 				end
				3: begin
				    if(scl_in == 1'b0) begin
					  phase  <= 0;
					  bit_count <= 0;
					  receive_reg <= 8'h00;
					  state  <= RECEIVE_DATA;
				     end 
 				 end
			   endcase
			end
                   
	             RECEIVE_DATA: begin
	                 case (phase)
		               
			    0: begin
			       sda_drive_low <= 1'b0;
			       phase         <= 1 ;
			     end
	    		     	
                             1: begin
				if(scl_in == 1'b0) begin
 				phase <= 2;
   			        end
                              end
			     
			      2: begin
                                 if(scl_in == 1'b1) begin
				   receive_reg <= {receive_reg[6:0] , sda_in};
				   bit_count <= bit_count + 1'b1;
                                    phase <= 3;
				  end 
 				end
			
			       3: begin
			          if(scl_in == 1'b0) begin
				        phase    <= 0;
					if(bit_count == 8) begin
					  rx_data <= receive_reg;			
                                           state          <= SEND_ACK;
      					 end
				    end
			       end							
                           endcase
                   end 
   

                     SEND_ACK: begin
                          
                          case (phase) 
                              0: begin
                                   sda_drive_low <= 1'b0;
				    phase <= 1;
                              end
                               1: begin
                                    if(scl_in == 1'b0)
                                        phase <= 2;
			      end
			       2: begin
                                     if (scl_in == 1'b1) begin
                                           phase <= 3;
				    end
 				end
				3: begin
				    if(scl_in == 1'b0) begin
					  phase <= 0;
  					 state <= STOP_ACK;
                                   end
				 end
   			    endcase
                          end
     
		      STOP_ACK: begin
			    
                            case (phase)
				0: begin
				    scl_enable <= 1'b0;
				    sda_drive_low <= 1'b1;
				     phase <= 1; 
			            end
				1: begin
				     sda_drive_low <= 1'b0;
				     phase <= 0;
				     state <= IDLE;
				     busy  <= 1'b0;
				     done   <= 1'b1;
				   end
			     endcase
		         end

                        ERROR_STATE: begin
   			
				scl_enable <= 1'b0;
				sda_drive_low <= 1'b0;
				phase     <= 0;
				state     <= STOP_ACK;
           		  end


                  default : begin
 			 state  <= IDLE;
			 scl_enable <= 1'b0;
			 sda_drive_low <=  1'b0;
                       end
                  endcase       
       end
     end 
endmodule

					   






















                      					






				



















