# I²C Master–Slave Controller | Verilog RTL

## I²C (Inter-Integrated Circuit)?

  I²C (Inter-Integrated Circuit) is a synchronous, serial communication protocol used to transfer data between integrated circuits such as microcontrollers, sensors, EEPROMs, and other peripheral devices. It uses only two communication lines: **SDA (Serial Data Line)** for transferring data and **SCL (Serial Clock Line)** for synchronizing communication. 
  
  I²C follows a master-slave architecture, where the master generates the clock and initiates communication, while slave devices respond to the master's requests. Each slave is identified by a unique 7-bit or 10-bit address, allowing multiple slaves to share the same SDA and SCL bus. Communication begins with a START condition, followed by the slave address and a Read/Write (R/W) bit. The addressed slave responds with an ACK (Acknowledge) or NACK (Not Acknowledge) bit. 
  
  Data is transferred in 8-bit bytes, with an acknowledgment bit after each byte. A STOP condition terminates the transaction, while a repeated START allows the master to begin another transaction without releasing the bus. I²C uses open-drain outputs with pull-up resistors, enabling multiple devices to share the bus safely. Common I²C operating speeds include Standard Mode (100 kHz), Fast Mode (400 kHz), and Fast Mode Plus (1 MHz). Its simple wiring, address-based communication, and support for multiple devices make I²C widely used in embedded systems and ASIC designs.
  
## 1. Project Overview

This project implements a **memory-mapped I²C communication system** using Verilog HDL. 

The master supports:
- I²C START and STOP generation.
- 7-bit slave addressing.
- Write and read transactions.
- Register-address transmission.
- Data transmission and reception.
- ACK/NACK detection.
- Repeated START for register-read transactions.
- Programmable clock-frequency parameters.

The slave supports:
- START and STOP detection.
- Slave-address matching.
- Register-address reception.
- Data reception and memory writes.
- Data transmission from internal memory.
- ACK generation.
- Master ACK/NACK detection after a transmitted byte.

### Project Configuration

| Parameter | Value |
|---|---:|
| System clock | 50 MHz |
| I²C clock | 100 kHz |
| I²C SCL period | 10 µs |
| SCL HIGH time | 5 µs |
| SCL LOW time | 5 µs |
| Slave address | `7'h40` |
| Register address | `8'h10` |
| Write data | `8'hA5` |
| Data width | 8 bits |
| Address width | 7 bits |
| Clock mode | Standard-mode I²C timing |

---

## 2. I²C Protocol Fundamentals

I²C is a synchronous, two-wire serial communication protocol.

It uses two bidirectional signals:

| Signal | Description |
|---|---|
| SCL | Serial Clock Line |
| SDA | Serial Data Line |

### 2.1 Open-Drain Architecture

I²C uses open-drain or open-collector signaling.

Neither the master nor the slave actively drives the bus HIGH. Each device can either:
- Pull the signal LOW.
- Release the signal and allow the pull-up resistor to make it HIGH.

The RTL implements this behavior using: 

```verilog
assign sda = sda_drive_low ? 1'b0 : 1'bz;
assign scl = scl_drive_low ? 1'b0 : 1'bz;
```

The testbench declares:

```verilog
tri1 sda;
tri1 scl;
```

`tri1` models a weak pull-up in simulation.

** NOTE: tristate  logic have minimum support for yosys (synthesis) convert to netlist , so i changed the tristate logic  for synthesis purpose**
### 2.2 SDA and SCL Conditions

| SDA transition | SCL condition | Meaning |
|---|---|---|
| HIGH → LOW | HIGH | START |
| LOW → HIGH | HIGH | STOP |
| Changes | LOW | Normal data transition |
| Stable | HIGH | Data is sampled |
| LOW during ninth clock | HIGH | ACK |
| HIGH during ninth clock | HIGH | NACK |

**Important protocol rule:** SDA must remain stable while SCL is HIGH during normal data transfer. START and STOP are the exceptions.

### 2.3 ACK and NACK

After every eight transmitted data bits, the receiver responds during the ninth clock.

- ACK = `0`: Receiver pulls SDA LOW.
- NACK = `1`: Receiver releases SDA HIGH.

For a write transaction, the slave generates ACK.

For a read transaction, the master generates ACK or NACK after receiving a byte.

---

## 3. System Architecture

The project consists of three main blocks:

1. I²C Master Controller
2. I²C Slave Controller
3. I²C Testbench

### 3.1 Block Diagram

```text
                  50 MHz System Clock
                          |
                          |
                  +---------------+
                  |   I2C MASTER  |
                  |               |
                  | Clock Divider |
                  | Master FSM    |
                  | TX Shift Reg  |
                  | RX Shift Reg  |
                  +---------------+
                     |         |
                     | SDA     | SCL
                     |         |
          +----------+---------+----------+
          |          I2C BUS              |
          |                               |
          |       Open-Drain Lines        |
          |       Pull-up Resistors       |
          +----------+---------+----------+
                     |         |
                     | SDA     | SCL
                  +---------------+
                  |   I2C SLAVE   |
                  |               |
                  | Synchronizers |
                  | Slave FSM     |
                  | RX Shift Reg  |
                  | TX Shift Reg  |
                  | Memory [256]  |
                  +---------------+
```

### 3.2 Master Responsibilities

The master controls the complete transaction.

It:
- Generates SCL.
- Generates START and STOP.
- Sends the slave address and R/W bit.
- Sends the register address.
- Sends write data.
- Receives read data.
- Checks slave ACK responses.
- Generates a repeated START during a read transaction.

### 3.3 Slave Responsibilities

The slave monitors the shared bus.

It:
- Detects START and STOP.
- Receives the address byte.
- Compares the received address against `SLAVE_ADDR`.
- Receives the register address.
- Writes incoming data into memory.
- Reads data from memory.
- Drives SDA during ACK and read-data transmission.

---

## 4. Clock Divider and Timing Calculations

The system clock is 50 MHz, while the required I²C clock is 100 kHz.

### 4.1 System Clock Period

\[
T_{sys}=\frac{1}{50\,MHz}=20\,ns
\]

### 4.2 I²C Clock Period

\[
T_{SCL}=\frac{1}{100\,kHz}=10\,\mu s
\]

### 4.3 SCL Half-Period

The SCL signal requires equal HIGH and LOW intervals.

\[
T_{half}=\frac{1}{2\times100000}=5\,\mu s
\]

The number of system-clock cycles per half-period is:

\[
N_{half}=\frac{50,000,000}{2\times100,000}
\]

\[
\boxed{N_{half}=250}
\]

### 4.4 Timing Summary

| Timing event | System clock cycles | Time |
|---|---:|---:|
| SCL LOW | 250 | 5 µs |
| SCL HIGH | 250 | 5 µs |
| Complete SCL period | 500 | 10 µs |
| One data bit | 500 | 10 µs |
| Eight data bits | 4,000 | 80 µs |
| Eight bits + ACK | 4,500 | 90 µs |

** TIMING MAY VARY ON  ANALYSIS**

### 4.5 Clock Divider RTL

```verilog
localparam half_period =
    clk_freq / (2 * i2c_freq);
```

The divider toggles the internal SCL signal after the required number of system-clock cycles.

```verilog
if (clk_count == half_period - 1) begin
    clk_count <= 0;
    scl_internal <= ~scl_internal;
end
else begin
    clk_count <= clk_count + 1'b1;
end
```

The master pulls SCL LOW when `scl_internal` is LOW and releases it when `scl_internal` is HIGH.

---

## 5. I²C Write Transaction

### 5.1 Write Operation

The master writes `8'hA5` into slave register `8'h10`.

Configuration:

| Field | Value |
|---|---|
| Slave address | `7'h40` |
| R/W bit | `0` |
| Address byte | `8'h80` |
| Register address | `8'h10` |
| Write data | `8'hA5` |

The address byte is calculated as:

\[
AddressByte=(7'h40 \ll 1)|0
\]

\[
\boxed{AddressByte=8'h80}
\]

### 5.2 Complete Write Sequence

```text
START
  |
  v
Slave Address + WRITE (0x80)
  |
  v
Slave ACK
  |
  v
Register Address (0x10)
  |
  v
Slave ACK
  |
  v
Write Data (0xA5)
  |
  v
Slave ACK
  |
  v
STOP
```

### 5.3 Write Transaction Timing Table

| Step | SCL clock | SDA data | SDA driver | Operation |
|---|---:|---|---|---|
| START | 0 | HIGH → LOW | Master | Slave detects START |
| Address bit 7 | 1 | 1 | Master | Address MSB |
| Address bit 6 | 2 | 0 | Master | Address |
| Address bit 5 | 3 | 0 | Master | Address |
| Address bit 4 | 4 | 0 | Master | Address |
| Address bit 3 | 5 | 0 | Master | Address |
| Address bit 2 | 6 | 0 | Master | Address |
| Address bit 1 | 7 | 0 | Master | Address |
| Address bit 0 | 8 | 0 | Master | Write direction |
| Address ACK | 9 | 0 | Slave | Address accepted |
| Register bits 7–0 | 10–17 | `00010000` | Master | Sends `0x10` |
| Register ACK | 18 | 0 | Slave | Register accepted |
| Data bits 7–0 | 19–26 | `10100101` | Master | Sends `0xA5` |
| Data ACK | 27 | 0 | Slave | Data accepted |
| STOP | 0 | LOW → HIGH | Master | Ends transaction |

START and STOP are bus conditions, not additional SCL data clocks.

### 5.4 Detailed Data-Bit Timing

For each transmitted bit:

| Event | SCL | SDA | Master action | Slave action |
|---|---|---|---|---|
| 1 | LOW | Sets next bit | Drives LOW or releases SDA | Waits |
| 2 | Rising | Stable | Holds SDA | Samples bit |
| 3 | HIGH | Stable | Holds SDA | Maintains stable sampling |
| 4 | Falling | Stable | Prepares next bit | Waits |

This sequence repeats for all eight bits.

### 5.5 ACK Timing

After the eighth data bit:

| Event | SCL | SDA | Master | Slave |
|---|---|---|---|---|
| Last data bit | HIGH | Data bit 0 | Holds data | Samples data |
| Falling edge | LOW | Released | Releases SDA | Prepares ACK |
| ACK setup | LOW | LOW | Releases SDA | Pulls SDA LOW |
| Rising edge | HIGH | LOW | Samples ACK | Holds ACK |
| Falling edge | LOW | Released | Continues | Releases SDA |

The master must release SDA during the ACK clock so the slave can drive it.

### 5.6 Expected Write Result

After a successful transaction:

```verilog
s_slave.mem[8'h10] == 8'hA5
```

The testbench checks this condition and reports PASS or FAIL.

---

## 6. I²C Read Transaction

### 6.1 Read Operation

The master reads register `8'h10`, which contains `8'hA5`.

This is a combined transaction using a repeated START.

The master first performs a write-direction transaction to select the register. It then generates a repeated START and requests read mode.

### 6.2 Address Bytes

Write address:

\[
(7'h40 \ll 1)|0=8'h80
\]

Read address:

\[
(7'h40 \ll 1)|1=8'h81
\]

| Field | Value |
|---|---|
| Slave address | `7'h40` |
| Write address byte | `8'h80` |
| Read address byte | `8'h81` |
| Register address | `8'h10` |
| Expected read data | `8'hA5` |

### 6.3 Complete Read Sequence

```text
START
  |
  v
0x80  (Slave Address + WRITE)
  |
  v
SLAVE ACK
  |
  v
0x10  (Register Address)
  |
  v
SLAVE ACK
  |
  v
REPEATED START
  |
  v
0x81  (Slave Address + READ)
  |
  v
SLAVE ACK
  |
  v
0xA5  (Slave Transmits Data)
  |
  v
MASTER NACK
  |
  v
STOP
```

### 6.4 Read Transaction Timing Table

| Step | SCL clocks | SDA | SDA driver | Operation |
|---|---:|---|---|---|
| START | 0 | HIGH → LOW | Master | Begins transaction |
| Address + W | 1–8 | `0x80` | Master | Selects slave for write |
| ACK | 9 | LOW | Slave | Address accepted |
| Register | 10–17 | `0x10` | Master | Selects register |
| ACK | 18 | LOW | Slave | Register accepted |
| Repeated START | 0 | HIGH → LOW | Master | Begins read phase |
| Address + R | 19–26 | `0x81` | Master | Requests read |
| ACK | 27 | LOW | Slave | Address accepted |
| Data | 28–35 | `0xA5` | Slave | Transmits register data |
| NACK | 36 | HIGH | Master releases SDA | Indicates final byte |
| STOP | 0 | LOW → HIGH | Master | Ends transaction |

### 6.5 Repeated START

A repeated START allows the master to change transaction direction without releasing the bus using a STOP condition.

The sequence is:

1. Master releases SDA.
2. SCL is HIGH.
3. Master pulls SDA LOW.
4. The slave detects START.
5. The master sends the read address byte.

The master changes the R/W bit from `0` to `1`.

### 6.6 Read Data Timing

During a read operation, the slave drives the eight data bits.

| Event | SCL | SDA | Master | Slave |
|---|---|---|---|---|
| Data setup | LOW | Sets next data bit | Releases SDA | Drives data |
| Rising edge | HIGH | Stable | Samples data | Holds data |
| HIGH period | HIGH | Stable | Receives data | Maintains data |
| Falling edge | LOW | Changes next bit | Waits | Prepares next bit |

After receiving eight bits, the master sends NACK to indicate that it does not require another byte.

**Important:** The supplied master currently releases SDA during `SEND_ACK`, so its read response is a NACK. The supplied slave implements only a single-byte read response.

---

## 7. Transaction Clock-Cycle Calculations

Each complete SCL period requires 500 system-clock cycles.

### 7.1 Write Transaction

The write transaction contains:

- 8 address bits.
- 1 address ACK.
- 8 register-address bits.
- 1 register ACK.
- 8 data bits.
- 1 data ACK.

Total:

\[
N_{SCL}=27
\]

\[
N_{sys}=27\times500
\]

\[
\boxed{N_{sys}=13,500\ cycles}
\]

Nominal bus-clock duration:

\[
27\times10\,\mu s=270\,\mu s
\]

### 7.2 Read Transaction

The combined read transaction contains:

- 8 write-address bits.
- 1 address ACK.
- 8 register-address bits.
- 1 register ACK.
- 8 read-address bits.
- 1 address ACK.
- 8 read-data bits.
- 1 master NACK.

Total:

\[
N_{SCL}=36
\]

\[
N_{sys}=36\times500
\]

\[
\boxed{N_{sys}=18,000\ cycles}
\]

Nominal bus-clock duration:

\[
36\times10\,\mu s=360\,\mu s
\]

### 7.3 Summary

| Transaction | SCL pulses | System cycles | Nominal bus time |
|---|---:|---:|---:|
| Write | 27 | 13,500 | 270 µs |
| Read | 36 | 18,000 | 360 µs |

These values count SCL data and ACK/NACK pulses. START, repeated START, STOP, and implementation-specific phase delays add time to the complete transaction.

---

## 8. Master FSM Architecture

The master uses a 4-bit FSM with 15 defined states.

| State encoding | State name | Function |
|---:|---|---|
| 0 | `IDLE` | Waits for transaction request |
| 1 | `START_STATE` | Generates START |
| 2 | `SEND_ADD_W` | Sends write address |
| 3 | `ACK_ADDR_W` | Checks address ACK |
| 4 | `SEND_REG` | Sends register address |
| 5 | `ACK_REG` | Checks register ACK |
| 6 | `SEND_DATA` | Sends write data |
| 7 | `ACK_DATA` | Checks data ACK |
| 8 | `RESTART_STATE` | Generates repeated START |
| 9 | `SEND_ADDR_R` | Sends read address |
| 10 | `ACK_ADDR_R` | Checks read-address ACK |
| 11 | `RECEIVE_DATA` | Receives data from slave |
| 12 | `SEND_ACK` | Releases SDA for master response |
| 13 | `STOP_ACK` | Generates STOP and completes transaction |
| 14 | `ERROR_STATE` | Handles missing ACK |

### 8.1 IDLE

Actions:
- Releases SDA.
- Disables SCL generation.
- Clears `busy`.
- Waits for `start`.

When `start` is asserted:
- Sets `busy`.
- Clears `ack_error`.
- Saves the register address.
- Saves transmit data.
- Saves the requested R/W direction.
- Selects the slave address.
- Enables SCL generation.
- Moves to `START_STATE`.

### 8.2 START_STATE

Actions:
- Waits until SCL is HIGH.
- Pulls SDA LOW while SCL is HIGH.
- Initializes the phase counter.
- Loads the selected address into `shift_reg`.
- Clears `bit_count`.

Transition: `SEND_ADD_W`.

### 8.3 SEND_ADD_W

This state sends the slave address and write bit.

It uses four internal phases:

| Phase | Operation |
|---|---|
| 0 | Initializes the transfer phase |
| 1 | Waits for SCL LOW and sets SDA to the MSB |
| 2 | Waits for SCL HIGH |
| 3 | Waits for SCL LOW, shifts the register, and increments `bit_count` |

The output expression is:

```verilog
sda_drive_low <= ~shift_reg[7];
```

A transmitted zero pulls SDA LOW. A transmitted one releases SDA.

After eight bits, the FSM releases SDA and transitions to `ACK_ADDR_W`.

### 8.4 ACK_ADDR_W

Actions:
- Releases SDA so the slave can respond.
- Waits for SCL LOW.
- Waits for SCL HIGH.
- Samples SDA.
- SDA LOW indicates ACK.
- SDA HIGH indicates NACK.

On NACK:
- Sets `ack_error`.
- Transitions to `ERROR_STATE`.

On ACK:
- Loads the saved register address.
- Transitions to `SEND_REG` after the ACK clock finishes.

### 8.5 SEND_REG

Actions:
- Sends the eight-bit register address.
- Sets SDA during SCL LOW.
- Allows the slave to sample during SCL HIGH.
- Shifts the data after the falling edge.
- Counts eight transmitted bits.

Transition: `ACK_REG`.

### 8.6 ACK_REG

Actions:
- Releases SDA.
- Waits for the ninth clock.
- Samples the slave ACK.

On NACK: transitions to `ERROR_STATE`.

On ACK:
- If `selected_rw == 0`, loads the saved transmit data and enters `SEND_DATA`.
- If `selected_rw == 1`, enters `RESTART_STATE`.

### 8.7 SEND_DATA

Actions:
- Sends eight bits from `shift_reg`.
- Drives SDA LOW for zero.
- Releases SDA for one.
- Shifts the register on SCL falling edges.
- Counts eight bits.

Transition: `ACK_DATA`.

### 8.8 ACK_DATA

Actions:
- Releases SDA.
- Samples the slave response on SCL HIGH.

On ACK: moves to `STOP_ACK`.

On NACK: moves to `ERROR_STATE`.

### 8.9 RESTART_STATE

Actions:
- Releases SDA.
- Waits for SCL HIGH.
- Pulls SDA LOW while SCL is HIGH.
- Changes the R/W bit to one.
- Reloads the read-address byte.
- Clears the bit counter.

Transition: `SEND_ADDR_R`.

### 8.10 SEND_ADDR_R

Actions:
- Sends the read address byte.
- Uses the same four-phase bit transmission process as the write-address state.
- Shifts the register after each bit.
- Counts eight bits.

Transition: `ACK_ADDR_R`.

### 8.11 ACK_ADDR_R

Actions:
- Releases SDA.
- Samples the slave ACK.
- On NACK, sets `ack_error` and enters `ERROR_STATE`.
- On ACK, clears the receive register and enters `RECEIVE_DATA`.

### 8.12 RECEIVE_DATA

Actions:
- Releases SDA.
- Waits for SCL rising edges.
- Samples SDA into `receive_reg`.
- Shifts the received bit into the register.
- Counts eight bits.
- Transfers the completed byte into `rx_data`.

Transition: `SEND_ACK`.

### 8.13 SEND_ACK

Actions:
- Releases SDA during the ninth clock.
- Allows the slave to observe NACK.
- Waits for the falling edge.

Transition: `STOP_ACK`.

### 8.14 STOP_ACK

Actions:
- Disables SCL generation.
- Pulls SDA LOW.
- Releases SDA while SCL is HIGH.
- Clears `busy`.
- Pulses `done`.
- Returns to `IDLE`.

### 8.15 ERROR_STATE

Actions:
- Disables SCL generation.
- Releases SDA.
- Clears the internal phase.
- Moves to `STOP_ACK`.

This provides an error exit when a slave does not acknowledge a transmitted byte.

---

## 9. Slave FSM Architecture

The slave uses a 4-bit FSM with nine defined states.

| State encoding | State name | Function |
|---:|---|---|
| 0 | `IDLE` | Waits for START |
| 1 | `RX_ADDR` | Receives slave address and R/W bit |
| 2 | `ACK_ADDR` | Generates address ACK |
| 3 | `RX_REG` | Receives register address |
| 4 | `ACK_REG` | Generates register ACK |
| 5 | `RX_DATA` | Receives write data |
| 6 | `ACK_DATA` | Generates data ACK |
| 7 | `TX_DATA` | Transmits read data |
| 8 | `WAIT_MASTER_ACK` | Waits for master response |

### 9.1 IDLE

Actions:
- Releases SDA.
- Waits for a START condition.
- On START, clears the bit counter and shift register.
- Moves to `RX_ADDR`.

### 9.2 RX_ADDR

Actions:
- Receives eight address bits.
- Samples SDA on synchronized SCL rising edges.
- Shifts incoming bits into `shift_reg`.
- Extracts the R/W bit.
- Compares the upper seven bits with `SLAVE_ADDR`.

Address comparison:

```verilog
if (incoming_byte[7:1] == SLAVE_ADDR)
    address_match <= 1'b1;
else
    address_match <= 1'b0;
```

After eight bits, moves to `ACK_ADDR`.

### 9.3 ACK_ADDR

Actions:
- Waits for SCL falling edge.
- Drives SDA LOW when the address matches.
- Holds ACK during the ninth SCL HIGH period.
- Releases SDA on the following falling edge.

If the address matches:
- For write mode, enters `RX_REG`.
- For read mode, loads the selected memory byte and enters `TX_DATA`.

If the address does not match:
- Returns to `IDLE`.

### 9.4 RX_REG

Actions:
- Receives eight register-address bits.
- Samples on SCL rising edges.
- Stores the completed byte in `register_addr`.
- Clears the bit counter.

Transition: `ACK_REG`.

### 9.5 ACK_REG

Actions:
- Pulls SDA LOW for the register ACK.
- Holds ACK through the ninth clock.
- Releases SDA on SCL falling edge.
- Clears the shift register and bit counter.

Transition: `RX_DATA`.

### 9.6 RX_DATA

Actions:
- Receives eight data bits.
- Samples SDA on SCL rising edges.
- Shifts the incoming bits into `shift_reg`.
- Writes the completed byte into memory.

Memory write:

```verilog
mem[register_addr] <= incoming_byte;
```

Transition: `ACK_DATA`.

### 9.7 ACK_DATA

Actions:
- Pulls SDA LOW during the ninth clock.
- Holds ACK during SCL HIGH.
- Releases SDA during SCL LOW.

The current implementation returns to `RX_DATA` to allow another write-data byte.

### 9.8 TX_DATA

Actions:
- Loads the selected memory byte.
- Drives the first data bit.
- Updates SDA on SCL falling edges.
- Allows the master to sample on SCL rising edges.
- Counts eight transmitted bits.
- Releases SDA after the eighth bit.

Transition: `WAIT_MASTER_ACK`.

### 9.9 WAIT_MASTER_ACK

Actions:
- Releases SDA.
- Observes the master's ACK/NACK response.
- The supplied implementation supports a single-byte read response.
- Returns to `IDLE` on the following SCL falling edge.

---

## 10. Slave Clock and Data Synchronization

The slave operates using the 50 MHz system clock, while SCL is an external bus signal.

The design uses two-stage synchronizers for SCL and SDA.

```verilog
reg scl0_sync;
reg scl1_sync;
reg scl_prev;

reg sda0_sync;
reg sda1_sync;
reg sda_prev;
```

### 10.1 Synchronizer Operation

```verilog
scl0_sync <= scl;
scl1_sync <= scl0_sync;
scl_prev  <= scl1_sync;

sda0_sync <= sda_in;
sda1_sync <= sda0_sync;
sda_prev  <= sda1_sync;
```

The first register samples the asynchronous signal. The second register provides a synchronized signal for the slave FSM.

### 10.2 Edge Detection

```verilog
wire scl_rise = scl1_sync & ~scl_prev;
wire scl_fall = ~scl1_sync & scl_prev;
```

START detection:

```verilog
wire start_detect =
    sda_prev & ~sda1_sync & scl1_sync;
```

STOP detection:

```verilog
wire stop_detect =
    ~sda_prev & sda1_sync & scl1_sync;
```

These conditions detect SDA transitions while synchronized SCL is HIGH.

**ASIC consideration:** Two-flop synchronizers reduce metastability propagation probability but do not eliminate metastability. Synchronizer placement and timing constraints should be considered during implementation.

---

## 11. RTL Implementation

### 11.1 Master Module Interface

```verilog
module i2c_master #(
    parameter clk_freq = 50000000,
    parameter i2c_freq = 100000
)(
    input clk,
    input reset,
    input start,
    input slave_sel,
    input rw,
    input [7:0] reg_addr,
    input [7:0] tx_data,

    output reg [7:0] rx_data,
    output reg busy,
    output reg done,
    output reg ack_error,

    inout sda,
    inout scl
);
```

### 11.2 Slave Module Interface

```verilog
module i2c_slave #(
    parameter SLAVE_ADDR = 7'h40
)(
    input clk,
    input reset,
    input scl,
    input sda_in
    output sda_drive_low
);
```

### 11.3 Slave Memory

The slave contains a 256-byte register memory.

```verilog
reg [7:0] mem [0:255];
```

Memory addressing uses the received register address:

```verilog
mem[register_addr] <= incoming_byte;
```

For a read, the slave loads:

```verilog
shift_reg <= mem[register_addr];
```

### 11.4 Master Open-Drain Driver

```verilog
assign sda = sda_drive_low ? 1'b0 : 1'bz;
assign scl = scl_drive_low ? 1'b0 : 1'bz;
```

The master never drives either bus signal HIGH.

---

## 12. Testbench Architecture

The testbench instantiates the master and slave and connects them through shared SDA and SCL lines.

### 12.1 Testbench Configuration

```verilog
tri1 sda;
tri1 scl;
```

Master configuration:

```verilog
i2c_master #(
    .clk_freq(50000000),
    .i2c_freq(100000)
) m_master (...);
```

Slave configuration:

```verilog
i2c_slave #(
    .SLAVE_ADDR(7'h40)
) s_slave (...);
```

### 12.2 System Clock Generation

```verilog
initial begin
    clk = 1'b0;
    forever #10 clk = ~clk;
end
```

This produces a 20 ns clock period:

\[
f=\frac{1}{20\,ns}=50\,MHz
\]

### 12.3 Transaction Task

The `run_transaction` task:
1. Waits for a falling system-clock edge.
2. Drives R/W, register address, and transmit data.
3. Asserts `start`.
4. Deasserts `start` on the next falling edge.
5. Waits for `done`.
6. Uses a timeout to detect a stalled transaction.
7. Prints transaction information.

The task drives inputs on the falling edge so the DUT can capture them on a rising edge.

### 12.4 Write Test

```verilog
run_transaction(
    1'b0,
    8'h10,
    8'hA5
);
```

Expected result:

```verilog
s_slave.mem[8'h10] == 8'hA5
```

The testbench checks the slave memory to verify that the write was successful.

### 12.5 Read Test

```verilog
run_transaction(
    1'b1,
    8'h10,
    8'h00
);
```

Expected result:

```verilog
rx_data == 8'hA5
```

The testbench checks the received data and the ACK error status.

### 12.6 Timeout and Debug

The testbench uses:

```verilog
while ((done !== 1'b1) &&
       (countt < 100000)) begin

    @(posedge clk);
    countt = countt + 1;

end
```

If the transaction does not complete, the testbench prints:
- `busy`
- `done`
- `ack_error`
- Master FSM state
- Master phase
- SCL value
- SDA value

This helps identify FSM deadlocks and bus-level timing problems.

### 12.7 Waveform Dump

```verilog
$dumpfile("i2c_waveform.vcd");
$dumpvars(0, i2c_tb);
```

The generated VCD file can be opened using GTKWave.

---

## 13. Verification Plan

| Test ID | Test case | Expected result |
|---|---|---|
| TC01 | Apply reset | Master and slave enter IDLE |
| TC02 | Write `0xA5` to register `0x10` | Slave memory stores `0xA5` |
| TC03 | Read register `0x10` | Master receives `0xA5` |
| TC04 | Address ACK | `ack_error = 0` |
| TC05 | Register ACK | `ack_error = 0` |
| TC06 | Data ACK | `ack_error = 0` |
| TC07 | Read address ACK | `ack_error = 0` |
| TC08 | Transaction completion | `done` pulses HIGH |
| TC09 | Busy indication | `busy` remains HIGH during transfer |
| TC10 | Transaction timeout | Testbench reports an error |


### 14 Slave Read ACK/NACK Handling

The current `WAIT_MASTER_ACK` state observes the master's response but does not implement another byte transfer.

Therefore, the current slave supports a single-byte read response rather than a complete multi-byte read sequence.

### 14.1 Master NACK Generation

The master releases SDA during `SEND_ACK`.

This represents a NACK, which is appropriate for terminating a single-byte read.

For multi-byte reads, the master must pull SDA LOW to ACK intermediate bytes and release SDA only after the final byte.

### 15 Open-Drain Physical Implementation

The RTL uses `Z` to model bus release in simulation.

At ASIC implementation level, the physical interface must use appropriate open-drain-capable I/O cells or equivalent implementation support, with external or otherwise properly designed pull-up resistors.

The internal RTL should not be interpreted as an ordinary push-pull output.

---

##  Conclusion

This project demonstrates a Verilog-based I²C Master–Slave communication system operating with a 50 MHz system clock and a 100 kHz I²C bus.

The master implements address transmission, register selection, write-data transmission, repeated START, read-data reception, ACK checking, and STOP generation.

The slave implements address recognition, register-address reception, memory writes, read-data transmission, and ACK generation.

The testbench verifies a basic register write and read operation using a shared open-drain SDA/SCL bus model.

The project provides a foundation for understanding serial protocol RTL design, FSM-based control, clock division, open-drain signaling, synchronization, and ASIC implementation considerations.

 I2C Slave SDA Interface Refactoring – Tri-State Logic Issue in Yosys

 

### 1.1 Problem  Overcomed 

## I2C Slave SDA Interface Refactoring – Yosys Tri-State Issue

### Problem
The original I2C slave used an `inout` SDA port with internal tri-state logic (`0` / `Z`) to support bidirectional communication.

Yosys reported limited support for tri-state logic, which caused unexpected simplification of the SDA signals during synthesis.

### Solution
Refactored the SDA interface by separating the bidirectional port into two signals:

- **`sda_in`** – Reads the physical SDA bus value.
- **`sda_drive_low`** – Controls whether the slave pulls SDA LOW or releases the bus.

**Updated RTL interface:**
```verilog
input  wire sda_in,
output reg  sda_drive_low
```

The internal tri-state assignments were removed from the slave core.

The SDA tri-state logic was moved to the external testbench wrapper:

```verilog
tri1 sda;

assign sda = slave_sda_drive_low ? 1'b0 : 1'bz;
```

Here, `tri1` models the I2C pull-up resistor.

### Main Concept: I2C Open-Drain Signaling

I2C devices never actively drive SDA HIGH. They either pull the bus LOW or release it.

| `sda_drive_low` | Bus behavior | SDA value |
|---|---|---|
| 0 | Release (Z) | HIGH through pull-up |
| 1 | Drive LOW | LOW |

For data transmission:

```verilog
sda_drive_low <= ~send_address[bit_count];
```

The inversion is necessary because:
- Data `0` → Pull SDA LOW.
- Data `1` → Release SDA.

The same control convention is maintained for ACK and NACK:
- ACK → Pull LOW (`1`).
- NACK → Release (`0`).

### Before vs After

**Before:** The slave core handled SDA input and tri-state output through a single `inout` port.

**After:** The slave core uses separate input and output-control signals. The external wrapper handles the physical open-drain bus behavior.

### Key Learnings

1. Yosys has limitations with internal tri-state logic.
2. Separating SDA input and output control improves synthesis compatibility.
3. I2C uses open-drain signaling with an external pull-up.
4. `sda_drive_low` is an active-high LOW-drive enable, not an SDA data output.
5. The original data, ACK, and NACK control polarity remains unchanged.
6. In ASIC implementation, open-drain behavior must be supported by appropriate I/O pad circuitry.

