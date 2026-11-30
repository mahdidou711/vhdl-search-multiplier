Library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity searchx is
  port (
      clk,reset,debut : in std_logic;
      Xinput : in std_logic_vector( 7 downto 0); -- value to search for
      index : out std_logic_vector(3 downto 0);  -- position, valid when non_exist is low
      fini, non_exist : out std_logic  -- search done     value not found
  );
end searchx;

architecture A1 of searchx is

    -- Table of 16 values (8 bits)
    type tab_t is array (0 to 15) of std_logic_vector(7 downto 0);
    constant TAB : tab_t := (
        x"10", x"22", x"35", x"48",
        x"59", x"6A", x"7B", x"8C",
        x"9D", x"AE", x"BF", x"C1",
        x"D2", x"E3", x"F4", x"55"
    );
    -- The value x"22" is one of the 16 table entries.

    -- State machine
    type etat_t is (IDLE, SEARCH, DONE);
    signal etat : etat_t := IDLE;

    -- Table scan index
    signal i_reg : integer range 0 to 15 := 0;

    -- Searched value, captured when the transaction starts
    signal X_reg : std_logic_vector(7 downto 0) := (others => '0');

    -- Internal output registers
    signal index_reg     : std_logic_vector(3 downto 0) := (others => '0');
    signal fini_reg      : std_logic := '0';
    signal non_exist_reg : std_logic := '0';

begin

    -- Output assignments
    index     <= index_reg;
    fini      <= fini_reg;
    non_exist <= non_exist_reg;

    process (clk, reset)
    begin

        -- Asynchronous reset of the FSM and registers when reset = '0'.
        if reset = '0' then
            etat          <= IDLE;
            i_reg         <= 0;
            X_reg         <= (others => '0');
            index_reg     <= (others => '0');
            fini_reg      <= '0';
            non_exist_reg <= '0';

        elsif rising_edge(clk) then

            case etat is

                when IDLE =>
                    -- Idle state: wait for debut = 1
                    fini_reg      <= '0';
                    non_exist_reg <= '0';
                    index_reg     <= (others => '0');

                    if debut = '1' then
                        i_reg <= 0;
                        X_reg <= Xinput;
                        etat  <= SEARCH;
                    end if;

                when SEARCH =>
                    -- Sequential comparison with the captured value
                    if TAB(i_reg) = X_reg then
                        index_reg     <= std_logic_vector(to_unsigned(i_reg, 4));
                        fini_reg      <= '1';
                        non_exist_reg <= '0';
                        etat          <= DONE;

                    else
                        if i_reg = 15 then
                            -- End of table: value not found
                            index_reg     <= (others => '0');
                            fini_reg      <= '1';
                            non_exist_reg <= '1';
                            etat          <= DONE;
                        else
                            i_reg <= i_reg + 1;
                        end if;
                    end if;

                when DONE =>
                    -- Hold the result while debut stays at 1
                    -- (convenient for viewing in simulation / on LEDs)
                    if debut = '0' then
                        fini_reg      <= '0';
                        non_exist_reg <= '0';
                        etat          <= IDLE;
                    end if;

            end case;
        end if;

    end process;
end A1;