# I²C Master–Slave Controller | Verilog RTL

## I²C (Inter-Integrated Circuit)?

I²C (Inter-Integrated Circuit) is a synchronous, serial communication protocol used to transfer data between integrated circuits such as microcontrollers, sensors, EEPROMs, and other peripheral devices. It uses only two communication lines: **SDA (Serial Data Line)** for transferring data and **SCL (Serial Clock Line)** for synchronizing communication. I²C follows a master-slave architecture, where the master generates the clock and initiates communication, while slave devices respond to the master's requests. Each slave is identified by a unique 7-bit or 10-bit address, allowing multiple slaves to share the same SDA and SCL bus. Communication begins with a **START condition**, followed by the slave address and a Read/Write (R/W) bit. The addressed slave responds with an **ACK (Acknowledge)** or **NACK (Not Acknowledge)** bit. Data is transferred in 8-bit bytes, with an acknowledgment bit after each byte. A **STOP condition** terminates the transaction, while a repeated START allows the master to begin another transaction without releasing the bus. I²C uses open-drain outputs with pull-up resistors, enabling multiple devices to share the bus safely. Common I²C operating speeds include Standard Mode (100 kHz), Fast Mode (400 kHz), and Fast Mode Plus (1 MHz). Its simple wiring, address-based communication, and support for multiple devices make I²C widely used in embedded systems and ASIC designs.
## 1. Project Overview

This project implements a **memory-mapped I²C communication system** using Verilog HDL. It contains an I²C Master, an I²C Slave, and a self-checking simulation testbench.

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
| System clock period | 20 ns |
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

sda0_sync <= sda;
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
    inout sda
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

### Expected Console Output

```text
===== I2C WRITE TEST =====

--------------------------------
Transaction completed
RW        = 0
Reg Addr  = 10
TX Data   = a5
ACK Error = 0
--------------------------------

PASS: slave memory write successful

======= I2C READ TEST =====

--------------------------------
Transaction completed
RW        = 1
Reg Addr  = 10
TX Data   = 00
RX Data   = a5
ACK Error = 0
--------------------------------

PASS: Master received correct data
pass: no ack error

---------- tests completed -----------
```

*This is the expected output format. Actual simulation output must be checked against the compiled RTL and simulator run.*

---

## 14. Important Corner Cases and RTL Improvements

The current implementation demonstrates basic single-byte write and read functionality. The following points should be reviewed before treating it as a complete or production-ready I²C controller.

### 14.1 Slave Memory Initialization

The current loop is:

```verilog
for (i = 0; i < 255; i = i + 1)
    mem[i] <= 8'h00;
```

This initializes addresses 0 through 254, but not address 255.

Recommended correction:

```verilog
for (i = 0; i < 256; i = i + 1)
    mem[i] <= 8'h00;
```

### 14.2 Slave Read ACK/NACK Handling

The current `WAIT_MASTER_ACK` state observes the master's response but does not implement another byte transfer.

Therefore, the current slave supports a single-byte read response rather than a complete multi-byte read sequence.

### 14.3 Master NACK Generation

The master releases SDA during `SEND_ACK`.

This represents a NACK, which is appropriate for terminating a single-byte read.

For multi-byte reads, the master must pull SDA LOW to ACK intermediate bytes and release SDA only after the final byte.

### 14.4 Clock Stretching

The master generates SCL using an internal divider and observes the resolved SCL input.

However, the divider does not fully implement clock-stretch-aware timing. If a slave holds SCL LOW, the master must wait for the physical bus to become HIGH before proceeding with the HIGH phase and sampling data.

A production implementation should explicitly handle this condition.

### 14.5 Bus Busy Detection

The master should check whether SDA and SCL are both HIGH before starting a new transaction.

This avoids generating START while another device is using the bus.

### 14.6 Reset and Bus Recovery

Consider reset occurring during an active transaction.

The design should safely release SDA and SCL and return to a known state. Bus recovery should also be considered if SDA remains LOW.

### 14.7 Address Selection

The master contains:

```verilog
localparam slave0_addr = 7'h40;
localparam slave1_addr = 7'h42;
```

The testbench uses `slave_sel = 0`, selecting slave address `7'h40`.

Only the slave configured with `SLAVE_ADDR = 7'h40` is instantiated in the supplied testbench.

### 14.8 ACK Error Recovery

The current error path disables SCL and releases SDA before moving to the STOP state.

Review this behavior against the required STOP timing and ensure that the bus is released cleanly after a NACK.

### 14.9 Input Synchronization and Timing

The slave uses two-stage synchronizers for SCL and SDA. Verify that:
- START and STOP are detected reliably.
- SCL pulses are not missed.
- Synchronizer latency is accounted for in the FSM.
- The selected system-clock frequency is sufficient for the I²C frequency and input pulse widths.

---

## 15. ASIC Design Considerations

### 15.1 Area

The main hardware resources are:
- Master and slave FSM registers.
- Clock divider counter.
- Transmit and receive shift registers.
- Bit counters and phase counters.
- Two-stage synchronizer registers.
- 256 × 8-bit slave memory.

The memory contains 2,048 bits of storage. Depending on the target ASIC library and synthesis configuration, it may map to standard-cell registers or a memory macro.

### 15.2 Power

Potential power-reduction techniques include:
- Clock-enable logic for inactive FSMs.
- Avoiding unnecessary counter toggling.
- Limiting memory writes to valid write transactions.
- Keeping the SCL generator disabled while the master is idle.

The supplied master already disables SCL generation in `IDLE`.

### 15.3 Timing

The primary system-clock timing domain is 50 MHz.

The master divider generates the slower I²C bus timing.

The slave synchronizes asynchronous bus inputs before using them in its FSM.

Timing analysis should include:
- System-clock setup and hold checks.
- Synchronizer placement.
- Input delay assumptions for SCL and SDA.
- Output timing for SDA relative to SCL.
- Clock-domain and asynchronous-input constraints.

### 15.4 Metastability

SCL and SDA are asynchronous relative to the 50 MHz system clock.

Two-stage synchronizers reduce the probability that metastability propagates into the FSM.

The synchronizer registers should be identified and protected appropriately during implementation using the target flow's synchronizer attributes or constraints.

### 15.5 Open-Drain Physical Implementation

The RTL uses `Z` to model bus release in simulation.

At ASIC implementation level, the physical interface must use appropriate open-drain-capable I/O cells or equivalent implementation support, with external or otherwise properly designed pull-up resistors.

The internal RTL should not be interpreted as an ordinary push-pull output.

---

## 16. Simulation and Tools

Suggested simulation flow:

1. Compile the master RTL.
2. Compile the slave RTL.
3. Compile the testbench.
4. Run the simulation.
5. Inspect console PASS/FAIL messages.
6. Open the VCD waveform.
7. Verify START, address, ACK, register, data, repeated START, read data, NACK, and STOP.

Example using Icarus Verilog:

```bash
iverilog -g2012 -o i2c_sim \
    i2c_master.v \
    i2c_slave.v \
    i2c_tb.v

vvp i2c_sim

gtkwave i2c_waveform.vcd
```

---

## 17. Suggested GitHub Repository Structure

```text
i2c-master-slave/
|
|-- rtl/
|   |-- i2c_master.v
|   |-- i2c_slave.v
|
|-- tb/
|   |-- i2c_tb.v
|
|-- waveform/
|   |-- i2c_waveform.vcd
|
|-- docs/
|   |-- i2c_timing.md
|
|-- README.md
|
|-- .gitignore
```

Generated simulation files can be excluded from version control if they are reproducible.

---

## 18. Future Improvements

Potential extensions to this project:

- Multi-byte read support.
- Multi-byte write support.
- Full master ACK/NACK handling.
- Clock stretching support.
- Bus busy detection.
- Arbitration-loss detection for multi-master operation.
- Configurable slave address.
- Support for additional I²C speed modes.
- More comprehensive self-checking testbench.
- Assertions for protocol timing and state transitions.
- Synthesis and static timing analysis.

---

## 19. Conclusion

This project demonstrates a Verilog-based I²C Master–Slave communication system operating with a 50 MHz system clock and a 100 kHz I²C bus.

The master implements address transmission, register selection, write-data transmission, repeated START, read-data reception, ACK checking, and STOP generation.

The slave implements address recognition, register-address reception, memory writes, read-data transmission, and ACK generation.

The testbench verifies a basic register write and read operation using a shared open-drain SDA/SCL bus model.

The project provides a foundation for understanding serial protocol RTL design, FSM-based control, clock division, open-drain signaling, synchronization, and ASIC implementation considerations.

## 1. I2C Slave SDA Interface Refactoring – Tri-State Logic Issue in Yosys

### 1.1 Problem Description

Initially, the I2C slave RTL used a bidirectional `inout` port to handle both SDA data reception and transmission.

**Original RTL implementation:**

```verilog
module i2c_slave #(
    parameter SLAVE_ADDR = 7'h40
)(
    input wire clk,
    input wire reset,
    input wire scl,
    inout wire sda
);

reg sda_drive_low;
wire sda_in;

// Open-drain SDA control
assign sda = sda_drive_low ? 1'b0 : 1'bz;

// SDA input observation
assign sda_in = sda;
```

The design followed the I2C open-drain communication principle:

- `sda_drive_low = 1`: Slave pulls SDA LOW.
- `sda_drive_low = 0`: Slave releases SDA (High-Impedance state).
- When SDA is released, the pull-up resistor keeps the bus HIGH, provided no other device pulls it LOW.

### 1.2 Synthesis Problem Observed in Yosys

During synthesis, Yosys reported the following warning:

```text
Warning: Yosys has only limited support for tri-state
logic at the moment.
```

The initial synthesized netlist showed that the SDA signal was simplified unexpectedly:

```verilog
assign sda = 1'h0;
assign sda_in = 1'h0;
```

The synthesis flow also reported zero cells in the final statistics of the original run.

This raised concerns about how the bidirectional tri-state interface was being handled during synthesis.

**Root cause investigation:** The tri-state warning indicated a limitation in Yosys support. It was treated as a likely contributor to the problem, rather than assuming it was the only cause without further stage-by-stage investigation.

### 1.3 Solution: Separate SDA Input and Output Control

To improve synthesis compatibility, the internal slave interface was changed from one bidirectional `inout` port into two separate signals:

1. `sda_in` – Receives the physical SDA bus value.
2. `sda_drive_low` – Controls whether the slave should pull SDA LOW or release it.

**Updated RTL module declaration:**

```verilog
module i2c_slave #(
    parameter SLAVE_ADDR = 7'h40
)(
    input wire clk,
    input wire reset,
    input wire scl,
    input wire sda_in,
    output reg sda_drive_low
);
```

The following internal tri-state assignments were removed from the slave core:

```verilog
assign sda = sda_drive_low ? 1'b0 : 1'bz;
assign sda_in = sda;
```

The SDA synchronizer was also updated:

**Before:**

```verilog
sda0_sync <= sda;
```

**After:**

```verilog
sda0_sync <= sda_in;
```

The slave now receives the bus value through `sda_in` and generates an output-enable control through `sda_drive_low`.

### 1.4 Where Was the Tri-State Logic Moved?

The tri-state assignment was moved outside the slave core and placed in the testbench wrapper.

**Testbench implementation:**

```verilog
tri1 sda;

wire slave_sda_drive_low;

// External open-drain bus driver
assign sda = slave_sda_drive_low ? 1'b0 : 1'bz;

i2c_slave #(
    .SLAVE_ADDR(7'h40)
) s_slave (
    .clk(clk),
    .reset(reset),
    .scl(scl),
    .sda_in(sda),
    .sda_drive_low(slave_sda_drive_low)
);
```

Here:

- `tri1 sda` models an SDA bus with a pull-up in simulation.
- `slave_sda_drive_low` receives the slave's output control.
- The wrapper drives SDA LOW when the slave requests it.
- Otherwise, the wrapper releases SDA by driving `Z`.
- The pull-up makes the released bus HIGH if no other device drives LOW.

**Important:** The tri-state assignment was not deleted from the overall simulation architecture. It was moved from the slave RTL core to the external wrapper.

In an actual ASIC implementation, the corresponding open-drain behavior must be implemented at the I/O pad or top-level interface using the appropriate technology-specific pad circuitry.

### 1.5 Before and After Architecture

**Before modification:**

```text
              I2C Slave
        +----------------------+
SCL --->|                      |
SDA <==>|  Inout SDA           |
        |                      |
        |  Tri-State Logic     |
        |  SDA Input Logic     |
        |  SDA Output Control  |
        +----------------------+
```

The slave core handled both SDA input and output through the same bidirectional port.

**After modification:**

```text
                  I2C Slave Core
              +---------------------+
SCL --------->|                     |
              |                     |
SDA Bus ----->| sda_in              |
              |                     |
              |              sda_drive_low
              +---------------------+
                            |
                            v
                  External Wrapper
              +---------------------+
              | Open-Drain Driver   |
              |                     |
              | 0 -> Release (Z)    |
              | 1 -> Drive LOW      |
              +---------------------+
                            |
                            v
                       SDA Bus
                            |
                       Pull-up
```

The physical SDA bus remains a single shared bidirectional communication line. Only the internal RTL interface has been separated.

### 1.6 Does the SDA Control Logic Change?

**No. The SDA control polarity remains exactly the same.**

The original tri-state assignment:

```verilog
assign sda = sda_drive_low ? 1'b0 : 1'bz;
```

was moved to the external wrapper without changing its logic.

Therefore:

| `sda_drive_low` | Wrapper output | Physical SDA |
|---|---|---|
| 0 | Z (Released) | HIGH (through pull-up) |
| 1 | 0 (Driven LOW) | LOW |

The `sda_drive_low` signal is an active-high LOW-drive enable. It is not the actual SDA data bit.

### 1.7 Slave Data Transmission After Modification

The data transmission logic inside the slave remains unchanged.

For example:

```verilog
sda_drive_low <= ~send_address[bit_count];
```

The inversion is required because I2C uses open-drain signaling:

- To transmit data bit `0`, the slave must pull SDA LOW.
- To transmit data bit `1`, the slave must release SDA.

Example:

| Transmitted Data | `sda_drive_low` | Physical SDA |
|---|---|---|
| 0 | 1 | LOW |
| 1 | 0 | HIGH (released) |

For an example byte `1010_0000`, the slave generates the corresponding LOW-drive control sequence:

```text
Data:             1 0 1 0 0 0 0 0
sda_drive_low:    0 1 0 1 1 1 1 1
Physical SDA:     H L H L L L L L
```

The external wrapper translates this control sequence into physical SDA bus behavior.

### 1.8 ACK and NACK Handling

I2C uses the ninth clock pulse for acknowledgement.

The slave's ACK/NACK control follows the same open-drain convention:

```verilog
// ACK: Pull SDA LOW
sda_drive_low <= 1'b1;

// NACK: Release SDA
sda_drive_low <= 1'b0;
```

This behavior was not inverted or changed during the interface refactoring.

### 1.9 Synthesis Verification

After modifying the slave interface, the following Yosys command was executed:

```bash
yosys -p "read_verilog i2c_slave.v; hierarchy -check -top i2c_slave; synth -top i2c_slave; stat; write_verilog i2c_slave_netlist_new.v"
```

The updated synthesis completed and generated a netlist.

**Observed final synthesis statistics:**

```text
Number of wires:              15772
Number of wire bits:          19407
Number of public wires:         276
Number of memories:               0
Number of processes:              0
Number of cells:              19395
```

The mapped netlist contained sequential and combinational cells, including:

```text
$_DFF_PP0_       2082
$_DFF_PP1_          8
$_MUX_          12405
$_ANDNOT_           44
$_OR_             1479
$_NOT_            2050
```

This confirmed that the updated slave RTL retained substantial logic through the synthesis flow.

**Note:** Successful synthesis does not by itself prove functional correctness. Simulation and protocol-level verification are still required.

### 1.10 Key Learnings

1. Yosys has limitations in handling internal tri-state logic.
2. Separating bidirectional input and output control signals can improve RTL synthesis compatibility.
3. `sda_in` is used to observe the physical SDA bus.
4. `sda_drive_low` controls whether the slave pulls SDA LOW or releases it.
5. The control polarity did not change during refactoring.
6. I2C open-drain signaling allows multiple devices to share the SDA bus without actively driving HIGH.
7. In a real ASIC, the external open-drain behavior must be implemented using the appropriate I/O pad circuitry.

**Final Conclusion:**

The I2C slave interface was refactored by separating the bidirectional SDA port into an input signal (`sda_in`) and an output control signal (`sda_drive_low`). The tri-state assignment was moved outside the slave core into the simulation wrapper. This improved compatibility with the Yosys synthesis flow while preserving the original I2C open-drain control behavior.
