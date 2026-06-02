module toppings (
    input  clk,
    input  rst,
    input  s1, s2, s3, s4, s5,
    output [2:0] cmd,
    output [1:0] spd,
    output valid,
    output uart_tx_pin
);

wire [2:0] fsm_state;
wire [2:0] fsm_cmd;
wire [1:0] fsm_spd;
wire rst_n;

assign rst_n = ~rst;  // ✅ fixed

line_follower_fsm fsm (
    .clk(clk),
    .rst(rst_n),  // ✅ fixed
    .s1(s1), .s2(s2), .s3(s3), .s4(s4), .s5(s5),
    .state_out(fsm_state),
    .cmd(cmd),
    .spd(spd),
    .valid(valid)
);

telemetry_sender telem (
    .clk(clk),
    .rst(rst_n),  // ✅ fixed
    .state_in(fsm_state),
    .ir_in({s1, s2, s3, s4, s5}),
    .cmd_in(fsm_cmd),
    .spd_in(fsm_spd),
    .tx(uart_tx_pin)
);

assign fsm_cmd = cmd;
assign fsm_spd = spd;

endmodule

module line_follower_fsm (
    input clk,
    input rst,
    input s1, s2, s3, s4, s5,
    output [2:0] state_out,
    output reg [2:0] cmd,
    output reg [1:0] spd,
    output reg valid
);

// FSM State encoding
parameter STOP        = 3'd0;
parameter FORWARD     = 3'd1;
parameter TURN_LEFT   = 3'd2;
parameter HARD_LEFT   = 3'd3;
parameter TURN_RIGHT  = 3'd4;
parameter HARD_RIGHT  = 3'd5;
parameter SEARCH      = 3'd6;
parameter INTERSECT   = 3'd7;

reg [2:0] state, next_state;
reg [19:0] hold_counter = 0;
parameter HOLD_CYCLES = 500000;

// State register
always @(posedge clk or posedge rst) begin
    if (rst) begin
        state        <= STOP;
        hold_counter <= 0;
    end else begin
        if (state == FORWARD) begin
            if (hold_counter < HOLD_CYCLES) begin
                hold_counter <= hold_counter + 1;
            end else begin
                hold_counter <= 0;
                state        <= next_state;
            end
        end else begin
            hold_counter <= 0;
            state        <= next_state;
        end
    end
end

// Next state logic
always @(*) begin
    case (state)
        STOP: begin
            next_state = FORWARD;
        end

        FORWARD: begin
            if (s1==0 && s2==0 && s3==0 && s4==0 && s5==0)
                next_state = INTERSECT;
            else if (s3 == 0)
                next_state = FORWARD;
            else if (s2 == 0)
                next_state = TURN_LEFT;
            else if (s4 == 0)
                next_state = TURN_RIGHT;
            else if (s1 == 0)
                next_state = HARD_LEFT;
            else if (s5 == 0)
                next_state = HARD_RIGHT;
            else
                next_state = SEARCH;
        end

        TURN_LEFT: begin
            if (s3 == 0)        next_state = FORWARD;
            else if (s1 == 0)   next_state = HARD_LEFT;
            else if (s2 == 0)   next_state = TURN_LEFT;
            else if (s4 == 0)   next_state = TURN_RIGHT;
            else if (s5 == 0)   next_state = HARD_RIGHT;
            else                next_state = SEARCH;
        end

        HARD_LEFT: begin
            if (s3 == 0)        next_state = FORWARD;
            else if (s1 == 0)   next_state = HARD_LEFT;
            else if (s2 == 0)   next_state = TURN_LEFT;
            else if (s4 == 0)   next_state = TURN_RIGHT;
            else if (s5 == 0)   next_state = HARD_RIGHT;
            else                next_state = SEARCH;
        end

        TURN_RIGHT: begin
            if (s3 == 0)        next_state = FORWARD;
            else if (s5 == 0)   next_state = HARD_RIGHT;
            else if (s4 == 0)   next_state = TURN_RIGHT;
            else if (s2 == 0)   next_state = TURN_LEFT;
            else if (s1 == 0)   next_state = HARD_LEFT;
            else                next_state = SEARCH;
        end

        HARD_RIGHT: begin
            if (s3 == 0)        next_state = FORWARD;
            else if (s5 == 0)   next_state = HARD_RIGHT;
            else if (s4 == 0)   next_state = TURN_RIGHT;
            else if (s2 == 0)   next_state = TURN_LEFT;
            else if (s1 == 0)   next_state = HARD_LEFT;
            else                next_state = SEARCH;
        end

        INTERSECT: begin
            if (s1==0 && s2==0 && s3==0 && s4==0 && s5==0)
                next_state = INTERSECT;
            else
                next_state = FORWARD;
        end

        SEARCH: begin
            if (s3 == 0)        next_state = FORWARD;
            else if (s2 == 0)   next_state = TURN_LEFT;
            else if (s1 == 0)   next_state = HARD_LEFT;
            else if (s4 == 0)   next_state = TURN_RIGHT;
            else if (s5 == 0)   next_state = HARD_RIGHT;
            else                next_state = SEARCH;
        end

        default: next_state = STOP;
    endcase
end

// Output logic
always @(*) begin
    valid = 1;
    case (state)
        STOP: begin
            cmd = 3'b000; spd = 2'b00;
        end
        FORWARD: begin
            cmd = 3'b001; spd = 2'b01;
        end
        TURN_LEFT: begin
            cmd = 3'b010; spd = 2'b10;
        end
        HARD_LEFT: begin
            cmd = 3'b011; spd = 2'b11;
        end
        TURN_RIGHT: begin
            cmd = 3'b100; spd = 2'b10;
        end
        HARD_RIGHT: begin
            cmd = 3'b101; spd = 2'b11;
        end
        SEARCH: begin
            cmd = 3'b110; spd = 2'b10;
        end
        INTERSECT: begin
            cmd = 3'b001; spd = 2'b01;
        end
        default: begin
            cmd = 3'b000; spd = 2'b00;
        end
    endcase
end

assign state_out = state;

endmodule

module uart_tx (
    input clk,          // 50MHz
    input rst,
    input send,         // pulse high to send
    input [7:0] data,   // byte to send
    output reg tx,      // UART TX line
    output reg busy     // high while transmitting
);

// 50MHz / 9600 baud = 5208 clocks per bit
parameter CLKS_PER_BIT = 5208;

reg [12:0] clk_count = 0;
reg [3:0]  bit_index  = 0;
reg [9:0]  tx_shift   = 10'b1111111111; // idle high

parameter IDLE    = 2'd0;
parameter LOAD    = 2'd1;
parameter SENDING = 2'd2;
parameter DONE    = 2'd3;

reg [1:0] state = IDLE;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        state     <= IDLE;
        tx        <= 1;
        busy      <= 0;
        clk_count <= 0;
        bit_index <= 0;
    end else begin
        case (state)
            IDLE: begin
                tx   <= 1;
                busy <= 0;
                if (send) begin
                    state <= LOAD;
                end
            end

            LOAD: begin
                // start bit + 8 data bits + stop bit
                tx_shift  <= {1'b1, data, 1'b0};
                bit_index <= 0;
                clk_count <= 0;
                busy      <= 1;
                state     <= SENDING;
            end

            SENDING: begin
                tx <= tx_shift[bit_index];
                if (clk_count < CLKS_PER_BIT - 1) begin
                    clk_count <= clk_count + 1;
                end else begin
                    clk_count <= 0;
                    if (bit_index < 9) begin
                        bit_index <= bit_index + 1;
                    end else begin
                        state <= DONE;
                    end
                end
            end

            DONE: begin
                tx    <= 1;
                busy  <= 0;
                state <= IDLE;
            end
        endcase
    end
end

endmodule

module telemetry_sender (
    input clk,
    input rst,
    input [2:0] state_in,
    input [4:0] ir_in,       // s1-s5
    input [2:0] cmd_in,
    input [1:0] spd_in,
    output tx                // to ESP32 RX pin
);

// Send every ~500ms
// 50MHz * 0.5s = 25,000,000 cycles
parameter SEND_INTERVAL = 25_000_000;

reg [24:0] interval_cnt = 0;
reg        send_trigger  = 0;

// Telemetry string: "S:X,IR:XXXXX,C:XXX,P:XX\n"
// We'll send it as raw ASCII bytes
// Max ~25 bytes, we'll use a small buffer

reg [7:0] tx_buffer [0:24];
reg [4:0] tx_index  = 0;
reg [4:0] tx_length = 0;
reg       sending   = 0;
reg [7:0] tx_data   = 0;
reg       tx_send   = 0;
wire      tx_busy;

uart_tx uart_inst (
    .clk(clk),
    .rst(rst),
    .send(tx_send),
    .data(tx_data),
    .tx(tx),
    .busy(tx_busy)
);

// Interval timer
always @(posedge clk or posedge rst) begin
    if (rst) begin
        interval_cnt <= 0;
        send_trigger <= 0;
    end else begin
        if (interval_cnt >= SEND_INTERVAL - 1) begin
            interval_cnt <= 0;
            send_trigger <= 1;
        end else begin
            interval_cnt <= interval_cnt + 1;
            send_trigger <= 0;
        end
    end
end

// Build and send telemetry string
// Format: "S:X,IR:XXXXX,C:X,P:X\n"
// We convert numbers to ASCII manually

reg [4:0] build_index = 0;
reg       building    = 0;

always @(posedge clk or posedge rst) begin
    if (rst) begin
        sending     <= 0;
        tx_send     <= 0;
        tx_index    <= 0;
        tx_length   <= 0;
        building    <= 0;
        build_index <= 0;
    end else begin

        tx_send <= 0; // default

        if (send_trigger && !sending && !building) begin
            // Build packet into buffer
            // "S:X,IR:XXXXX,C:X,P:X\n"
            tx_buffer[0]  <= "S";
            tx_buffer[1]  <= ":";
            tx_buffer[2]  <= 8'h30 + state_in;       // state as ASCII digit
            tx_buffer[3]  <= ",";
            tx_buffer[4]  <= "I";
            tx_buffer[5]  <= "R";
            tx_buffer[6]  <= ":";
            tx_buffer[7]  <= 8'h30 + ir_in[4];       // s1
            tx_buffer[8]  <= 8'h30 + ir_in[3];       // s2
            tx_buffer[9]  <= 8'h30 + ir_in[2];       // s3
            tx_buffer[10] <= 8'h30 + ir_in[1];       // s4
            tx_buffer[11] <= 8'h30 + ir_in[0];       // s5
            tx_buffer[12] <= ",";
            tx_buffer[13] <= "C";
            tx_buffer[14] <= ":";
            tx_buffer[15] <= 8'h30 + cmd_in[2];
            tx_buffer[16] <= 8'h30 + cmd_in[1];
            tx_buffer[17] <= 8'h30 + cmd_in[0];
            tx_buffer[18] <= ",";
            tx_buffer[19] <= "P";
            tx_buffer[20] <= ":";
            tx_buffer[21] <= 8'h30 + spd_in[1];
            tx_buffer[22] <= 8'h30 + spd_in[0];
            tx_buffer[23] <= "\n";
            tx_length      <= 24;
            tx_index       <= 0;
            sending        <= 1;
        end

        if (sending) begin
            if (!tx_busy && !tx_send) begin
                if (tx_index < tx_length) begin
                    tx_data  <= tx_buffer[tx_index];
                    tx_send  <= 1;
                    tx_index <= tx_index + 1;
                end else begin
                    sending <= 0;
                end
            end
        end

    end
end

endmodule

