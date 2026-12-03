library IEEE;
use IEEE.std_logic_1164.all;

-- hwp: Generic N-bit pipeline register with stall and flush; flush takes priority
entity hwp_pipe_reg is
  generic(N : integer := 32);
  port(i_CLK, i_RST, i_STALL, i_FLUSH : in std_logic;
       i_D : in std_logic_vector(N-1 downto 0);
       o_Q : out std_logic_vector(N-1 downto 0));
end hwp_pipe_reg;

architecture structural of hwp_pipe_reg is
  component dffg_N is
    generic(N : integer := 32);
    port(i_CLK, i_RST, i_WE : in std_logic;
         i_D : in std_logic_vector(N-1 downto 0);
         o_Q : out std_logic_vector(N-1 downto 0));
  end component;
  signal s_WE : std_logic;
  signal s_D : std_logic_vector(N-1 downto 0);
begin
  -- hwp: Flush writes zeros even when stalled; otherwise stall holds Q
  s_WE <= not i_STALL or i_FLUSH;
  s_D <= (others => '0') when i_FLUSH = '1' else i_D;
  pipeline_ff:dffg_N
    generic map(N => N)
    port map(i_CLK => i_CLK, i_RST => i_RST, i_WE => s_WE,
             i_D => s_D, o_Q => o_Q);
end structural;
