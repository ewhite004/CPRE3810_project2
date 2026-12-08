library IEEE;
use IEEE.std_logic_1164.all;

library work;
use work.RISCV_types.all;

entity RISCV_Processor is
  generic(N : integer := DATA_WIDTH);
  port(iCLK            : in std_logic;
       iRST            : in std_logic;
       iInstLd         : in std_logic;
       iInstAddr       : in std_logic_vector(N-1 downto 0);
       iInstExt        : in std_logic_vector(N-1 downto 0);
       oALUOut         : out std_logic_vector(N-1 downto 0));
end  RISCV_Processor;


architecture structure of RISCV_Processor is

  -- Required skeleton signals
  signal s_DMemWr       : std_logic;                          -- MEM: dm write enable
  signal s_DMemAddr     : std_logic_vector(N-1 downto 0);     -- MEM: dmem address
  signal s_DMemData     : std_logic_vector(N-1 downto 0);     -- MEM: dmem write data
  signal s_DMemOut      : std_logic_vector(N-1 downto 0);     -- MEM: dmem read data

  signal s_RegWr        : std_logic;                          -- WB: register file write enable
  signal s_RegWrAddr    : std_logic_vector(4 downto 0);       -- WB: destination register
  signal s_RegWrData    : std_logic_vector(N-1 downto 0);     -- WB: write back data

  signal s_IMemAddr     : std_logic_vector(N-1 downto 0);     -- Imem address 
  signal s_PC           : std_logic_vector(N-1 downto 0);     -- IF: PC
  signal s_Inst         : std_logic_vector(N-1 downto 0);     -- ID: instruction (IF/ID register output)

  signal s_Halt         : std_logic;
  signal s_Ovfl         : std_logic;

  -- IF stage
  signal s_PC_q, s_PC_d     : std_logic_vector(N-1 downto 0); -- PC register out 
  signal s_PC_WE            : std_logic;                      -- PC write enable / Harzard TODO
  signal s_IF_Inst          : std_logic_vector(N-1 downto 0); -- imem out
  signal s_PC_Increment     : std_logic_vector(N-1 downto 0); -- PC+4
  signal s_NextPC           : std_logic_vector(N-1 downto 0); -- PC+4 or branch from MEM

  -- IF/ID register
  signal s_IF_ID_WE         : std_logic;                      -- IF/ID write enable / Hazard TODO
  signal s_IF_ID_PC         : std_logic_vector(N-1 downto 0);
  signal s_IF_ID_PC4        : std_logic_vector(N-1 downto 0);
  signal s_IF_ID_Inst       : std_logic_vector(N-1 downto 0);
  signal s_IF_ID_valid_d    : std_logic_vector(0 downto 0);   -- '0' = bubble
  signal s_IF_ID_valid_q    : std_logic_vector(0 downto 0);

  -- ID stage
  signal s_RegRead1, s_RegRead2 : std_logic_vector(N-1 downto 0);
  signal s_imm_gen_res          : std_logic_vector(N-1 downto 0);
  signal s_ALU_OP               : std_logic_vector(1 downto 0);
  signal s_control_auipc, s_control_jal, s_control_jalr : std_logic;
  signal s_control_branch_EN, s_control_memRead_EN, s_control_memToReg_sel : std_logic;
  signal s_control_AluSrc_sel, s_control_useImm_sel : std_logic;
  signal s_ID_MemWrite, s_ID_RegWrite : std_logic;
  signal s_ID_halt, s_ID_useAlt, s_ID_go : std_logic;          -- s_ID_go = valid and not flushed

  -- control groups going into ID/EX (zeroed when the ID instruction is a bubble)
  signal s_ID_WB_in   : std_logic_vector(7 downto 0);          -- 3 halt, 2 useAlt, 1 memToReg, 0 regWrite
  signal s_ID_M_in    : std_logic_vector(5 downto 0);          -- 4 jalr, 3 jal, 2 branch, 1 memRead, 0 memWrite
  signal s_ID_EX_in   : std_logic_vector(5 downto 0);          -- 5 funct7(30), 4 auipc, 3 useImm, 2 ALUSrc, 1:0 ALUOp

  -- ID/EX register
  signal s_ID_EX_WB   : std_logic_vector(7 downto 0);
  signal s_ID_EX_M    : std_logic_vector(5 downto 0);
  signal s_ID_EX_EX   : std_logic_vector(5 downto 0);
  signal s_ID_EX_PC, s_ID_EX_PC4   : std_logic_vector(N-1 downto 0);
  signal s_ID_EX_rs1, s_ID_EX_rs2  : std_logic_vector(N-1 downto 0);
  signal s_ID_EX_imm               : std_logic_vector(N-1 downto 0);
  signal s_ID_EX_f3                : std_logic_vector(2 downto 0);
  signal s_ID_EX_rd                : std_logic_vector(4 downto 0);
  signal s_ID_EX_rs1Addr, s_ID_EX_rs2Addr : std_logic_vector(4 downto 0); -- todo: forwarding

  -- EX stage
  signal s_EX_ALU_A, s_EX_rs2_fwd, s_ALU_B_in : std_logic_vector(N-1 downto 0);
  signal s_ALU_CONTROL_IN         : std_logic_vector(3 downto 0);
  signal s_EX_ALU_out             : std_logic_vector(N-1 downto 0);
  signal s_EX_ALU_zero            : std_logic;
  signal s_EX_PC_Branch_Res       : std_logic_vector(N-1 downto 0); -- PC + imm
  signal s_EX_JalrTarget          : std_logic_vector(N-1 downto 0); -- (rs1 + imm) with bit 0 cleared
  signal s_EX_Target              : std_logic_vector(N-1 downto 0); -- branch/jal target or jalr target
  signal s_EX_Alt0, s_EX_Alt      : std_logic_vector(N-1 downto 0); -- lui imm / auipc PC+imm / link PC+4
  signal s_EX_WB_in               : std_logic_vector(7 downto 0);   -- zeroed if killed by MEM branch/jump
  signal s_EX_M_in                : std_logic_vector(5 downto 0);
  signal s_EX_zero_vec            : std_logic_vector(0 downto 0);
  signal s_MEM_aluZero_vec        : std_logic_vector(0 downto 0);

  -- EX/MEM register
  signal s_EX_MEM_WB   : std_logic_vector(7 downto 0);
  signal s_EX_MEM_M    : std_logic_vector(5 downto 0);
  signal s_MEM_ALU_out : std_logic_vector(N-1 downto 0);
  signal s_MEM_Alt     : std_logic_vector(N-1 downto 0);
  signal s_MEM_Target  : std_logic_vector(N-1 downto 0);
  signal s_MEM_rs2     : std_logic_vector(N-1 downto 0);
  signal s_MEM_f3      : std_logic_vector(2 downto 0);
  signal s_MEM_rd      : std_logic_vector(4 downto 0);
  signal s_MEM_aluZero : std_logic;

  -- MEM stage
 
  signal s_DMEM_BE        : std_logic_vector(3 downto 0);
  signal s_MEM_LoadData   : std_logic_vector(N-1 downto 0);
  signal s_MEM_branch_inv, s_MEM_branch_cond, s_MEM_branch_taken : std_logic;
  signal s_MEM_jump       : std_logic;                         -- jal or jalr
  signal s_MEM_PCSrc      : std_logic;                         -- redirect PC (also flushes IF, ID, EX)

  -- MEM/WB register
  signal s_MEM_WB_WB    : std_logic_vector(7 downto 0);
  signal s_MEM_WB_Load  : std_logic_vector(N-1 downto 0);
  signal s_MEM_WB_ALU   : std_logic_vector(N-1 downto 0);
  signal s_MEM_WB_Alt   : std_logic_vector(N-1 downto 0);
  signal s_MEM_WB_rd    : std_logic_vector(4 downto 0);

  -- WB stage
  signal s_Logical_out  : std_logic_vector(N-1 downto 0);      -- ALU result or load data

  -- hwp: Load-use interlock and independent pipeline register controls
  signal s_LoadUseStall, s_ID_EX_Flush, s_EX_MEM_Flush : std_logic;
  signal s_IF_ID_Flush : std_logic;
  signal s_ID_EX_WE, s_EX_MEM_WE, s_MEM_WB_WE : std_logic;
  signal s_ID_uses_rs1, s_ID_uses_rs2 : std_logic;
  signal s_EX_MEM_forward, s_MEM_WB_forward : std_logic;
  signal s_MEM_forward_data : std_logic_vector(N-1 downto 0);
  signal s_EX_rs1_mem, s_EX_rs2_mem : std_logic_vector(N-1 downto 0);
  signal s_ID_opcode : std_logic_vector(6 downto 0);

  --hazard detection signals TODO

  -- hwp: EX forwarding selects from MEM (ALU/alternate) and WB (final result)
  --forwarding signals TODO

  -- Components
  component mem is
    generic(ADDR_WIDTH : integer;
            DATA_WIDTH : integer);
    port(
          clk          : in std_logic;
          addr         : in std_logic_vector((ADDR_WIDTH-1) downto 0);
          data         : in std_logic_vector((DATA_WIDTH-1) downto 0);
          be           : in std_logic_vector (3 downto 0);
          we           : in std_logic := '1';
          q            : out std_logic_vector((DATA_WIDTH -1) downto 0));
  end component;

  component adder_N is
    generic(N : integer := 16);
    port(i_C          : in std_logic;
         i_A          : in std_logic_vector(N-1 downto 0);
         i_B          : in std_logic_vector(N-1 downto 0);
         o_F          : out std_logic_vector(N-1 downto 0);
         o_C          : out std_logic);
  end component;

  component mux2t1_N is
    generic(N : integer := 16);
    port(i_S          : in std_logic;
         i_D0         : in std_logic_vector(N-1 downto 0);
         i_D1         : in std_logic_vector(N-1 downto 0);
         o_O          : out std_logic_vector(N-1 downto 0));
  end component;

  component RegFile is
    port(i_CLK, RST          : in std_logic;
         i_RegWr             : in std_logic;
         i_WrEN_sel,i_sel_rs1,i_sel_rs2: in std_logic_vector(5-1 downto 0);
         i_DATA              : in std_logic_vector(32-1 downto 0);
         o_DATA1,o_DATA2     : out std_logic_vector(32-1 downto 0));
  end component;

  component control is
    port(Opcode   : in std_logic_vector(7-1 downto 0);
         auipc, jal, jalr: out std_logic;
         ALU_Op: out std_logic_vector(2-1 downto 0);
         -- changed: Match the existing control entity's dMem_be port
         dMem_be : out std_logic_vector(3 downto 0);
         branch, MemRead, memToReg , memWrite,ALU_Src, regWrite, useImm: out std_logic);
  end component;

  component imm_gen is
    port(inst_in: in std_logic_vector(32-1 downto 0);
         imm_out: out std_logic_vector(32-1 downto 0));
  end component;

  component andg2 is
    port(i_A : in std_logic; i_B : in std_logic; o_F : out std_logic);
  end component;

  component org2 is
    port(i_A : in std_logic; i_B : in std_logic; o_F : out std_logic);
  end component;

  component xorg2 is
    port(i_A : in std_logic; i_B : in std_logic; o_F : out std_logic);
  end component;

  component invg is
    port(i_A : in std_logic; o_F : out std_logic);
  end component;

  component load_ext is
    port(i_Data   : in std_logic_vector(32-1 downto 0);
         i_Addr   : in std_logic_vector(2-1 downto 0);
         i_Funct3 : in std_logic_vector(3-1 downto 0);
         o_Data   : out std_logic_vector(32-1 downto 0));
  end component;

  component store_ext is
    port(i_Addr   : in std_logic_vector(2-1 downto 0);
         i_Funct3 : in std_logic_vector(3-1 downto 0);
         o_BE     : out std_logic_vector(4-1 downto 0));
  end component;

  component dffg_N is
    generic(N : integer := 32);
    port(i_CLK : in std_logic;
         i_RST : in std_logic;
         i_WE  : in std_logic;
         i_D   : in std_logic_vector(N-1 downto 0);
         o_Q   : out std_logic_vector(N-1 downto 0));
  end component;

  -- hwp: Register wrapper provides stall and synchronous flush with flush priority
  component hwp_pipe_reg is
    generic(N : integer := 32);
    port(i_CLK, i_RST, i_STALL, i_FLUSH : in std_logic;
         i_D : in std_logic_vector(N-1 downto 0);
         o_Q : out std_logic_vector(N-1 downto 0));
  end component;

  component ALUControl is
    port(i_ALUOp      : in std_logic_vector(1 downto 0);
         i_Funct3     : in std_logic_vector(2 downto 0);
         i_Funct7Bit  : in std_logic;
         o_ALUControl : out std_logic_vector(3 downto 0));
  end component;

  component ALU is
    generic(N : integer := 32);
    port(i_A          : in std_logic_vector(N-1 downto 0);
         i_B          : in std_logic_vector(N-1 downto 0);
         i_ALUControl : in std_logic_vector(3 downto 0);
         o_Result     : out std_logic_vector(N-1 downto 0);
         o_Zero       : out std_logic);
  end component;

begin
  s_Ovfl <= '0';

  -- changed: PC and IF/ID hold on load-use hazard; redirects override holds
  --TODO: Stall stuff
  s_PC_WE    <= not s_LoadUseStall or s_MEM_PCSrc;
  s_IF_ID_WE <= not s_LoadUseStall or s_MEM_PCSrc;

  -- hwp: Decode source-register usage so immediate and jump instructions avoid false hazards
  s_ID_opcode <= s_Inst(6 downto 0);
  s_ID_uses_rs1 <= '1' when s_ID_opcode = "0110011" or s_ID_opcode = "0010011" or
                            s_ID_opcode = "0000011" or s_ID_opcode = "0100011" or
                            s_ID_opcode = "1100011" or s_ID_opcode = "1100111" else '0';
  s_ID_uses_rs2 <= '1' when s_ID_opcode = "0110011" or s_ID_opcode = "0100011" or
                            s_ID_opcode = "1100011" else '0';
  s_LoadUseStall <= '1' when s_IF_ID_valid_q(0) = '1' and s_ID_EX_M(1) = '1' and
                             s_ID_EX_WB(0) = '1' and s_ID_EX_rd /= "00000" and
                             ((s_ID_uses_rs1 = '1' and s_ID_EX_rd = s_Inst(19 downto 15)) or
                              (s_ID_uses_rs2 = '1' and s_ID_EX_rd = s_Inst(24 downto 20)))
                    else '0';
  s_IF_ID_Flush <= s_MEM_PCSrc;
  s_ID_EX_Flush <= s_MEM_PCSrc or s_LoadUseStall;
  s_EX_MEM_Flush <= s_MEM_PCSrc;
  s_ID_EX_WE <= '1';
  s_EX_MEM_WE <= '1';
  s_MEM_WB_WE <= '1';


  -- IF STAGE

  with iInstLd select
    s_IMemAddr <= s_PC when '0',
      iInstAddr when others;

  IMem: mem
    generic map(ADDR_WIDTH => ADDR_WIDTH,
                DATA_WIDTH => N)
    port map(clk  => iCLK,
             addr => s_IMemAddr(11 downto 2),
             data => iInstExt,
             be   => "1111",
             we   => iInstLd,
             q    => s_IF_Inst);

  -- PC register. dffg_N resets to 0, so bit 22 is stored inverted, the PC reads 0x00400000 after reset.
  PC_reg:dffg_N
    generic map(N => N)
    port map(i_CLK => iCLK,
             i_RST => iRST,
             i_WE  => s_PC_WE,
             i_D   => s_PC_d,
             o_Q   => s_PC_q);

  s_PC(N-1 downto 23) <= s_PC_q(N-1 downto 23);
  s_PC(21 downto 0)   <= s_PC_q(21 downto 0);
  PC_bit22_out:invg
    port map(i_A => s_PC_q(22), o_F => s_PC(22));

  s_PC_d(N-1 downto 23) <= s_NextPC(N-1 downto 23);
  s_PC_d(21 downto 0)   <= s_NextPC(21 downto 0);
  PC_bit22_in:invg
    port map(i_A => s_NextPC(22), o_F => s_PC_d(22));

  PC_adder:adder_N
    generic map(N => N)
    port map(i_C => '0',
             i_A => s_PC,
             i_B => x"00000004",
             o_F => s_PC_Increment);

  -- Next PC: PC+4 / or branch in MEM stage
  PC_branch_mux:mux2t1_N
    generic map(N => N)
    port map(i_S  => s_MEM_PCSrc,
             i_D0 => s_PC_Increment,
             i_D1 => s_MEM_Target,
             o_O  => s_NextPC);

  -- changed: IF/ID register flushes wrong-path fetch and stalls without losing instruction
  -- IF/ID REGISTER
  IF_ID_PC_reg:hwp_pipe_reg
    generic map(N => N)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_IF_ID_WE, i_FLUSH => s_IF_ID_Flush,
             i_D => s_PC, o_Q => s_IF_ID_PC);

  IF_ID_PC4_reg:hwp_pipe_reg
    generic map(N => N)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_IF_ID_WE, i_FLUSH => s_IF_ID_Flush,
             i_D => s_PC_Increment, o_Q => s_IF_ID_PC4);

  IF_ID_Inst_reg:hwp_pipe_reg
    generic map(N => N)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_IF_ID_WE, i_FLUSH => s_IF_ID_Flush,
             i_D => s_IF_Inst, o_Q => s_IF_ID_Inst);

  -- valid bit: 0 after reset and for the instruction fetched while a
  -- branch/jump is being taken in MEM (wrong path)
  s_IF_ID_valid_d(0) <= not s_MEM_PCSrc;
  IF_ID_valid_reg:hwp_pipe_reg
    generic map(N => 1)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_IF_ID_WE, i_FLUSH => s_IF_ID_Flush,
             i_D => s_IF_ID_valid_d, o_Q => s_IF_ID_valid_q);

  s_Inst <= s_IF_ID_Inst;


  -- ID STAGE
  OP_control:control
    port map(Opcode   => s_Inst(6 downto 0),
             auipc    => s_control_auipc,
             jal      => s_control_jal,
             jalr     => s_control_jalr,
             ALU_Op   => s_ALU_OP,
             -- changed: Unused control byte-enable port mapped open
             dMem_be => open,
             branch   => s_control_branch_EN,
             MemRead  => s_control_memRead_EN,
             memToReg => s_control_memToReg_sel,
             memWrite => s_ID_MemWrite,
             ALU_Src  => s_control_AluSrc_sel,
             regWrite => s_ID_RegWrite,
             useImm   => s_control_useImm_sel);

  immediate_generator: imm_gen
    port map(inst_in => s_Inst,
             imm_out => s_imm_gen_res);

  -- Register file: read in ID, write in WB (see note about same-cycle read/write)
  Registers:RegFile
    port map(i_CLK      => iCLK,
             RST        => iRST,
             i_RegWr    => s_RegWr,
             i_WrEN_sel => s_RegWrAddr,
             i_sel_rs1  => s_Inst(19 downto 15),
             i_sel_rs2  => s_Inst(24 downto 20),
             i_DATA     => s_RegWrData,
             o_DATA1    => s_RegRead1,
             o_DATA2    => s_RegRead2);

  s_ID_halt   <= '1' when s_Inst = x"10500073" else '0'; -- wfi
  s_ID_useAlt <= s_control_useImm_sel or s_control_auipc or s_control_jal or s_control_jalr;

  -- zero out signals when halt instructions
  s_ID_go <= s_IF_ID_valid_q(0) and (not s_MEM_PCSrc);

  s_ID_WB_in <= (others => '0') when s_ID_go = '0' else
                "0000" & s_ID_halt & s_ID_useAlt & s_control_memToReg_sel & s_ID_RegWrite;

  s_ID_M_in  <= (others => '0') when s_ID_go = '0' else
                "0" & s_control_jalr & s_control_jal & s_control_branch_EN & s_control_memRead_EN & s_ID_MemWrite;

  s_ID_EX_in <= (others => '0') when s_ID_go = '0' else
                s_Inst(30) & s_control_auipc & s_control_useImm_sel & s_control_AluSrc_sel & s_ALU_OP;

  -- changed: ID/EX inserts a bubble on load-use hazards and redirects
  -- ID/EX REGISTER
  ID_EX_WB_reg:hwp_pipe_reg
    generic map(N => 8)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_ID_EX_WE, i_FLUSH => s_ID_EX_Flush, i_D => s_ID_WB_in, o_Q => s_ID_EX_WB);

  ID_EX_M_reg:hwp_pipe_reg
    generic map(N => 6)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_ID_EX_WE, i_FLUSH => s_ID_EX_Flush, i_D => s_ID_M_in, o_Q => s_ID_EX_M);

  ID_EX_EX_reg:hwp_pipe_reg
    generic map(N => 6)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_ID_EX_WE, i_FLUSH => s_ID_EX_Flush, i_D => s_ID_EX_in, o_Q => s_ID_EX_EX);

  ID_EX_PC_reg:hwp_pipe_reg
    generic map(N => N)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_ID_EX_WE, i_FLUSH => s_ID_EX_Flush, i_D => s_IF_ID_PC, o_Q => s_ID_EX_PC);

  ID_EX_PC4_reg:hwp_pipe_reg
    generic map(N => N)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_ID_EX_WE, i_FLUSH => s_ID_EX_Flush, i_D => s_IF_ID_PC4, o_Q => s_ID_EX_PC4);

  ID_EX_rs1_reg:hwp_pipe_reg
    generic map(N => N)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_ID_EX_WE, i_FLUSH => s_ID_EX_Flush, i_D => s_RegRead1, o_Q => s_ID_EX_rs1);

  ID_EX_rs2_reg:hwp_pipe_reg
    generic map(N => N)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_ID_EX_WE, i_FLUSH => s_ID_EX_Flush, i_D => s_RegRead2, o_Q => s_ID_EX_rs2);

  ID_EX_imm_reg:hwp_pipe_reg
    generic map(N => N)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_ID_EX_WE, i_FLUSH => s_ID_EX_Flush, i_D => s_imm_gen_res, o_Q => s_ID_EX_imm);

  ID_EX_f3_reg:hwp_pipe_reg
    generic map(N => 3)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_ID_EX_WE, i_FLUSH => s_ID_EX_Flush, i_D => s_Inst(14 downto 12), o_Q => s_ID_EX_f3);

  ID_EX_rd_reg:hwp_pipe_reg
    generic map(N => 5)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_ID_EX_WE, i_FLUSH => s_ID_EX_Flush, i_D => s_Inst(11 downto 7), o_Q => s_ID_EX_rd);

  ID_EX_rs1Addr_reg:hwp_pipe_reg
    generic map(N => 5)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_ID_EX_WE, i_FLUSH => s_ID_EX_Flush, i_D => s_Inst(19 downto 15), o_Q => s_ID_EX_rs1Addr);

  ID_EX_rs2Addr_reg:hwp_pipe_reg
    generic map(N => 5)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_ID_EX_WE, i_FLUSH => s_ID_EX_Flush, i_D => s_Inst(24 downto 20), o_Q => s_ID_EX_rs2Addr);

  -- EX STAGE
  -- changed: Forward operands to EX from MEM or WB; newest matching producer wins
  -- TODO: Forwarding muxes
  s_MEM_forward_data <= s_MEM_Alt when s_EX_MEM_WB(2) = '1' else s_MEM_ALU_out;
  s_EX_MEM_forward <= s_EX_MEM_WB(0) and not s_EX_MEM_M(1);
  s_MEM_WB_forward <= s_MEM_WB_WB(0);

  -- hwp: EX operand A forwarding from MEM then WB
  s_EX_rs1_mem <= s_MEM_forward_data when s_EX_MEM_forward = '1' and
                   s_MEM_rd /= "00000" and s_MEM_rd = s_ID_EX_rs1Addr else
                   s_RegWrData when s_MEM_WB_forward = '1' and
                   s_MEM_WB_rd /= "00000" and s_MEM_WB_rd = s_ID_EX_rs1Addr else
                   s_ID_EX_rs1;
  -- hwp: EX operand B/store-data forwarding from MEM then WB
  s_EX_rs2_mem <= s_MEM_forward_data when s_EX_MEM_forward = '1' and
                   s_MEM_rd /= "00000" and s_MEM_rd = s_ID_EX_rs2Addr else
                   s_RegWrData when s_MEM_WB_forward = '1' and
                   s_MEM_WB_rd /= "00000" and s_MEM_WB_rd = s_ID_EX_rs2Addr else
                   s_ID_EX_rs2;
  s_EX_ALU_A   <= s_EX_rs1_mem;
  s_EX_rs2_fwd <= s_EX_rs2_mem;

  RS2_out_mux:mux2t1_N -- rs2 or immediate
    generic map(N => N)
    port map(i_S  => s_ID_EX_EX(2),
             i_D0 => s_EX_rs2_fwd,
             i_D1 => s_ID_EX_imm,
             o_O  => s_ALU_B_in);

  ALU_Control_Unit: ALUControl
    port map(i_ALUOp      => s_ID_EX_EX(1 downto 0),
             i_Funct3     => s_ID_EX_f3,
             i_Funct7Bit  => s_ID_EX_EX(5),
             o_ALUControl => s_ALU_CONTROL_IN);

  Main_ALU: ALU
    generic map(N => N)
    port map(i_A          => s_EX_ALU_A,
             i_B          => s_ALU_B_in,
             i_ALUControl => s_ALU_CONTROL_IN,
             o_Result     => s_EX_ALU_out,
             o_Zero       => s_EX_ALU_zero);

  oALUOut <= s_EX_ALU_out;

  PC_Branch_adder:adder_N -- PC + imm (branch, jal, auipc)
    generic map(N => N)
    port map(i_C => '0',
             i_A => s_ID_EX_PC,
             i_B => s_ID_EX_imm,
             o_F => s_EX_PC_Branch_Res);

  s_EX_JalrTarget <= s_EX_ALU_out(N-1 downto 1) & '0';

  Target_mux:mux2t1_N -- PC+imm or jalr target
    generic map(N => N)
    port map(i_S  => s_ID_EX_M(4), -- jalr
             i_D0 => s_EX_PC_Branch_Res,
             i_D1 => s_EX_JalrTarget,
             o_O  => s_EX_Target);

  -- Non ALU / non load write back value: PC+4 (jal, jalr), PC+imm (auipc), imm (lui)
  Auipc_mux:mux2t1_N
    generic map(N => N)
    port map(i_S  => s_ID_EX_EX(4), -- auipc
             i_D0 => s_ID_EX_PC4,
             i_D1 => s_EX_PC_Branch_Res,
             o_O  => s_EX_Alt0);

  UseImm_mux:mux2t1_N
    generic map(N => N)
    port map(i_S  => s_ID_EX_EX(3), -- useImm
             i_D0 => s_EX_Alt0,
             i_D1 => s_ID_EX_imm,
             o_O  => s_EX_Alt);

  -- Kill instruction in EX when MEM  branching
  s_EX_WB_in <= (others => '0') when s_MEM_PCSrc = '1' else s_ID_EX_WB;
  s_EX_M_in  <= (others => '0') when s_MEM_PCSrc = '1' else s_ID_EX_M;
  s_EX_zero_vec(0) <= s_EX_ALU_zero;

  -- changed: EX/MEM squashes the younger EX instruction on a MEM redirect
  -- EX/MEM REGISTER
  EX_MEM_WB_reg:hwp_pipe_reg
    generic map(N => 8)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_EX_MEM_WE, i_FLUSH => s_EX_MEM_Flush, i_D => s_EX_WB_in, o_Q => s_EX_MEM_WB);

  EX_MEM_M_reg:hwp_pipe_reg
    generic map(N => 6)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_EX_MEM_WE, i_FLUSH => s_EX_MEM_Flush, i_D => s_EX_M_in, o_Q => s_EX_MEM_M);

  EX_MEM_ALU_reg:hwp_pipe_reg
    generic map(N => N)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_EX_MEM_WE, i_FLUSH => s_EX_MEM_Flush, i_D => s_EX_ALU_out, o_Q => s_MEM_ALU_out);

  EX_MEM_zero_reg:hwp_pipe_reg
    generic map(N => 1)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_EX_MEM_WE, i_FLUSH => s_EX_MEM_Flush, i_D => s_EX_zero_vec, o_Q => s_MEM_aluZero_vec);
  s_MEM_aluZero <= s_MEM_aluZero_vec(0);

  EX_MEM_Target_reg:hwp_pipe_reg
    generic map(N => N)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_EX_MEM_WE, i_FLUSH => s_EX_MEM_Flush, i_D => s_EX_Target, o_Q => s_MEM_Target);

  EX_MEM_Alt_reg:hwp_pipe_reg
    generic map(N => N)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_EX_MEM_WE, i_FLUSH => s_EX_MEM_Flush, i_D => s_EX_Alt, o_Q => s_MEM_Alt);

  EX_MEM_rs2_reg:hwp_pipe_reg
    generic map(N => N)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_EX_MEM_WE, i_FLUSH => s_EX_MEM_Flush, i_D => s_EX_rs2_fwd, o_Q => s_MEM_rs2);

  EX_MEM_f3_reg:hwp_pipe_reg
    generic map(N => 3)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_EX_MEM_WE, i_FLUSH => s_EX_MEM_Flush, i_D => s_ID_EX_f3, o_Q => s_MEM_f3);

  EX_MEM_rd_reg:hwp_pipe_reg
    generic map(N => 5)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_EX_MEM_WE, i_FLUSH => s_EX_MEM_Flush, i_D => s_ID_EX_rd, o_Q => s_MEM_rd);

  -- MEM STAGE
  s_DMemWr   <= s_EX_MEM_M(0);
  s_DMemAddr <= s_MEM_ALU_out;
  -- changed: Align store data with the selected byte lanes for SB and SH
  with s_DMemAddr(1 downto 0) select
    s_DMemData <= s_MEM_rs2                         when "00",
                  s_MEM_rs2(23 downto 0) & x"00"    when "01",
                  s_MEM_rs2(15 downto 0) & x"0000"  when "10",
                  s_MEM_rs2(7 downto 0) & x"000000" when others;

  store_set:store_ext
    port map(i_Addr   => s_DMemAddr(1 downto 0),
             i_Funct3 => s_MEM_f3,
             o_BE     => s_DMEM_BE);

  DMem: mem
    generic map(ADDR_WIDTH => ADDR_WIDTH,
                DATA_WIDTH => N)
    port map(clk  => iCLK,
             addr => s_DMemAddr(11 downto 2),
             data => s_DMemData,
             be   => s_DMEM_BE,
             we   => s_DMemWr,
             q    => s_DMemOut);

  Load_unit:load_ext
    port map(i_Data   => s_DMemOut,
             i_Addr   => s_DMemAddr(1 downto 0),
             i_Funct3 => s_MEM_f3,
             o_Data   => s_MEM_LoadData);

  -- Branching stuff
  branch_inv:xorg2
    port map(i_A => s_MEM_f3(2),
             i_B => s_MEM_f3(0),
             o_F => s_MEM_branch_inv);

  branch_cond:xorg2
    port map(i_A => s_MEM_aluZero,
             i_B => s_MEM_branch_inv,
             o_F => s_MEM_branch_cond);

  andg2_branch:andg2
    port map(i_A => s_EX_MEM_M(2), -- branch
             i_B => s_MEM_branch_cond,
             o_F => s_MEM_branch_taken);

  jump_or:org2
    port map(i_A => s_EX_MEM_M(3), -- jal
             i_B => s_EX_MEM_M(4), -- jalr
             o_F => s_MEM_jump);

  pcsrc_or:org2
    port map(i_A => s_MEM_branch_taken,
             i_B => s_MEM_jump,
             o_F => s_MEM_PCSrc);

  -- changed: MEM/WB retains independent stall and flush controls
  -- MEM/WB REGISTER
  MEM_WB_WB_reg:hwp_pipe_reg
    generic map(N => 8)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_MEM_WB_WE, i_FLUSH => '0', i_D => s_EX_MEM_WB, o_Q => s_MEM_WB_WB);

  MEM_WB_Load_reg:hwp_pipe_reg
    generic map(N => N)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_MEM_WB_WE, i_FLUSH => '0', i_D => s_MEM_LoadData, o_Q => s_MEM_WB_Load);

  MEM_WB_ALU_reg:hwp_pipe_reg
    generic map(N => N)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_MEM_WB_WE, i_FLUSH => '0', i_D => s_MEM_ALU_out, o_Q => s_MEM_WB_ALU);

  MEM_WB_Alt_reg:hwp_pipe_reg
    generic map(N => N)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_MEM_WB_WE, i_FLUSH => '0', i_D => s_MEM_Alt, o_Q => s_MEM_WB_Alt);

  MEM_WB_rd_reg:hwp_pipe_reg
    generic map(N => 5)
    port map(i_CLK => iCLK, i_RST => iRST, i_STALL => not s_MEM_WB_WE, i_FLUSH => '0', i_D => s_MEM_rd, o_Q => s_MEM_WB_rd);

  -- WB STAGE
  Dmem_out_mux:mux2t1_N -- ALU result or load data
    generic map(N => N)
    port map(i_S  => s_MEM_WB_WB(1), -- memToReg
             i_D0 => s_MEM_WB_ALU,
             i_D1 => s_MEM_WB_Load,
             o_O  => s_Logical_out);

  use_imm_mux:mux2t1_N -- ALU/load result or lui/auipc/link value
    generic map(N => N)
    port map(i_S  => s_MEM_WB_WB(2), -- useAlt
             i_D0 => s_Logical_out,
             i_D1 => s_MEM_WB_Alt,
             o_O  => s_RegWrData);

  s_RegWr     <= s_MEM_WB_WB(0);
  s_RegWrAddr <= s_MEM_WB_rd;
  s_Halt      <= s_MEM_WB_WB(3);

end structure;
