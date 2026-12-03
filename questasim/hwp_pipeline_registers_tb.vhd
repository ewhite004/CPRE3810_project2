library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

--Compile order: dffg.vhd dffg_N.vhd hwp_pipe_reg.vhd hwp_pipeline_registers_tb.vhd

-- hwp: Tests all four independent pipeline registers, throughput, stalls and flushes
entity hwp_pipeline_registers_tb is
end entity;

architecture test of hwp_pipeline_registers_tb is
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal stall : std_logic_vector(3 downto 0) := (others => '0');
  signal flush : std_logic_vector(3 downto 0) := (others => '0');
  signal input_data : std_logic_vector(31 downto 0) := (others => '0');
  signal q0, q1, q2, q3 : std_logic_vector(31 downto 0);
  signal cycles : integer := 0;
begin
  clk <= not clk after 5 ns;
  r0:entity work.hwp_pipe_reg generic map(N => 32)
    port map(i_CLK => clk, i_RST => rst, i_STALL => stall(0), i_FLUSH => flush(0), i_D => input_data, o_Q => q0);
  r1:entity work.hwp_pipe_reg generic map(N => 32)
    port map(i_CLK => clk, i_RST => rst, i_STALL => stall(1), i_FLUSH => flush(1), i_D => q0, o_Q => q1);
  r2:entity work.hwp_pipe_reg generic map(N => 32)
    port map(i_CLK => clk, i_RST => rst, i_STALL => stall(2), i_FLUSH => flush(2), i_D => q1, o_Q => q2);
  r3:entity work.hwp_pipe_reg generic map(N => 32)
    port map(i_CLK => clk, i_RST => rst, i_STALL => stall(3), i_FLUSH => flush(3), i_D => q2, o_Q => q3);

  process
    variable held : std_logic_vector(31 downto 0);
    procedure tick is
    begin
      wait until rising_edge(clk);
      wait for 1 ns;
    end procedure;
  begin
    tick;
    assert q0 = x"00000000" and q1 = x"00000000" and
           q2 = x"00000000" and q3 = x"00000000"
      report "Reset failed" severity failure;
    wait until falling_edge(clk);
    rst <= '0';
    for i in 1 to 7 loop
      input_data <= std_logic_vector(to_unsigned(i, 32));
      tick;
      if i >= 4 then
        assert q3 = std_logic_vector(to_unsigned(i-3, 32))
          report "Four-register pipeline latency/throughput failed" severity failure;
      end if;
      wait until falling_edge(clk);
    end loop;
    -- hwp: Each register is individually held while other stages advance
    for i in 0 to 3 loop
      stall <= (others => '0');
      stall(i) <= '1';
      input_data <= x"000000AA";
      case i is
        when 0 => held := q0;
        when 1 => held := q1;
        when 2 => held := q2;
        when others => held := q3;
      end case;
      tick;
      case i is
        when 0 => assert q0 = held report "IF/ID stall failed" severity failure;
        when 1 => assert q1 = held report "ID/EX stall failed" severity failure;
        when 2 => assert q2 = held report "EX/MEM stall failed" severity failure;
        when others => assert q3 = held report "MEM/WB stall failed" severity failure;
      end case;
      wait until falling_edge(clk);
    end loop;
    stall <= (others => '0');
    -- hwp: Flush each stage individually, including simultaneous stall/flush
    for i in 0 to 3 loop
      flush <= (others => '0');
      stall <= (others => '0');
      flush(i) <= '1';
      stall(i) <= '1';
      tick;
      case i is
        when 0 => assert q0 = x"00000000" report "IF/ID flush failed" severity failure;
        when 1 => assert q1 = x"00000000" report "ID/EX flush failed" severity failure;
        when 2 => assert q2 = x"00000000" report "EX/MEM flush failed" severity failure;
        when others => assert q3 = x"00000000" report "MEM/WB flush failed" severity failure;
      end case;
      wait until falling_edge(clk);
    end loop;
    report "PASS: pipeline register smoke test" severity note;
    wait;
  end process;
end architecture;
