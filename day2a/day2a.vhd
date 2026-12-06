library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity AddBCD is
	port (
		a : in unsigned(3 downto 0);
		b : in unsigned(3 downto 0);
		cin : in std_logic;
		result : out unsigned(3 downto 0);
		cout : out std_logic
	);
end AddBCD;

architecture Advent of AddBCD is
	signal sum : unsigned(4 downto 0);
begin
	sum <= ('0' & a) + ('0' & b) + ("0000" & cin);
	result <=
		sum(3 downto 0) + "0110" when sum > 9 else
		sum(3 downto 0);
	cout <=
		'1' when sum > 9 else
		'0';
end Advent;

library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

library UNISIM;
use UNISIM.vcomponents.all;

use std.textio.all;
use work.all;

entity Day2a_top is
	port (
		CLK_32MHz : in std_logic;

		VGA_HSYNC : out std_logic;
		VGA_VSYNC : out std_logic;
		VGA_BLANKING : out std_logic;

		VGA_RED   : out std_logic_vector(3 downto 0);
		VGA_GREEN : out std_logic_vector(3 downto 0);
		VGA_BLUE  : out std_logic_vector(3 downto 0);

		ARDUINO_RESET : out std_logic
	);
end Day2a_top;

architecture Advent of Day2a_top is
	constant RomSize : integer := 2048;
	type InputROMType is array(0 to RomSize-1) of std_logic_vector(7 downto 0);

	impure function InitROMFromFile( fileName : in string ) return InputROMType is
		FILE romFile : text is in fileName;
		variable ROMvar : InputROMType;
		variable fileLine : line;
		variable c : character;
		variable valid : boolean := true;
	begin
		report "reading ROM: " & fileName;
		ReadLine(romFile, fileLine);
		for i in InputROMType'range loop
			read(fileLine, c, valid);
			if valid then
				ROMvar(i) := std_logic_vector(to_unsigned(character'pos(c),8));
			else
				ROMvar(i) := x"ff";
			end if;
		end loop;
		return ROMvar;
	end function;

	signal inputROM : InputROMType := InitROMFromFile("input.txt");

	constant FontROMSize : integer := 8*10;
	type FontType is array(0 to FontROMSize-1) of std_logic_vector(7 downto 0);
	constant font : FontType := (
		-- 0
		"00111100",
		"01100110",
		"01101110",
		"01110110",
		"01100110",
		"01100110",
		"00111100",
		"00000000",
		-- 1
		"00011000",
		"00011000",
		"00111000",
		"00011000",
		"00011000",
		"00011000",
		"01111110",
		"00000000",
		-- 2
		"00111100",
		"01100110",
		"00000110",
		"00001100",
		"00110000",
		"01100000",
		"01111110",
		"00000000",
		-- 3
		"00111100",
		"01100110",
		"00000110",
		"00011100",
		"00000110",
		"01100110",
		"00111100",
		"00000000",
		-- 4
		"00000110",
		"00001110",
		"00011110",
		"01100110",
		"01111111",
		"00000110",
		"00000110",
		"00000000",
		-- 5
		"01111110",
		"01100000",
		"01111100",
		"00000110",
		"00000110",
		"01100110",
		"00111100",
		"00000000",
		-- 6
		"00111100",
		"01100110",
		"01100000",
		"01111100",
		"01100110",
		"01100110",
		"00111100",
		"00000000",
		-- 7
		"01111110",
		"01100110",
		"00001100",
		"00011000",
		"00011000",
		"00011000",
		"00011000",
		"00000000",
		-- 8
		"00111100",
		"01100110",
		"01100110",
		"00111100",
		"01100110",
		"01100110",
		"00111100",
		"00000000",
		-- 9
		"00111100",
		"01100110",
		"01100110",
		"00111110",
		"00000110",
		"01100110",
		"00111100",
		"00000000"
	);

	signal inputPos : unsigned(10 downto 0) := "00000000000";
	signal nextChar : unsigned(3 downto 0) := "0000";
	signal distance : unsigned(15 downto 0);
	signal nextDistance : unsigned(15 downto 0);
	signal distanceC0 : std_logic;
	signal distanceC1 : std_logic;
	signal distanceC2 : std_logic;
	signal distance_v : std_logic_vector(15 downto 0);
	signal step : unsigned(3 downto 0);
	signal zero : unsigned(3 downto 0) := "0000";

	signal inputChar : std_logic_vector(7 downto 0);
	signal inputNum : unsigned(2 downto 0);
	signal currentNum : unsigned(2 downto 0) := "000";

	signal pixelClock : std_logic;
	signal hcounter : unsigned (10 downto 0) := "00000000000";
	signal vcounter : unsigned (9 downto 0) := "0000000000";
	signal hsync : std_logic := '0';
	signal vsync : std_logic := '0';
	signal red : std_logic_vector (3 downto 0) := "0000";
	signal green : std_logic_vector (3 downto 0) := "0000";
	signal blue : std_logic_vector (3 downto 0) := "0000";
	signal hDisplayEnable : std_logic := '0';
	signal vDisplayEnable : std_logic := '0';
	signal hDigitsEnable : std_logic := '0';
	signal vDigitsEnable : std_logic := '0';

	signal displayIndex : unsigned(1 downto 0);
	signal displayDigit : std_logic_vector(3 downto 0);
	signal digitX : unsigned(2 downto 0);
	signal digitY : unsigned(2 downto 0);
	signal fontIndex : std_logic_vector(6 downto 0);
	signal pixelRow : std_logic_vector(7 downto 0);
	signal pixel : std_logic;

begin
	CLOCK_MULTIPLIER_INST : DCM_SP
	generic map( CLKFX_DIVIDE => 4, CLKFX_MULTIPLY => 5 )
	port map ( CLKIN => CLK_32MHz, CLKFX => pixelClock );

	process (pixelClock)
	begin
		if rising_edge(pixelClock) then
			if inputChar /= x"ff" then
				distance <= nextDistance;
				currentNum <= inputNum;
				inputPos <= inputPos + 1;
			end if;
		end if;
	end process;

	step <=
		to_unsigned(to_integer(inputNum) - to_integer(currentNum), 4) when inputNum > currentNum else
		to_unsigned(6 + to_integer(inputNum) - to_integer(currentNum), 4);

	add0: entity work.AddBCD port map (
		a => distance(3 downto 0), b => step, cin => '0',
		result => nextDistance(3 downto 0), cout => distanceC0);
	add1: entity work.AddBCD port map (
		a => distance(7 downto 4), b => zero, cin => distanceC0,
		result => nextDistance(7 downto 4), cout => distanceC1);
	add2: entity work.AddBCD port map (
		a => distance(11 downto 8), b => zero, cin => distanceC1,
		result => nextDistance(11 downto 8), cout => distanceC2);
	add3: entity work.AddBCD port map (
		a => distance(15 downto 12), b => zero, cin => distanceC2,
		result => nextDistance(15 downto 12));

	inputChar <= inputROM(to_integer(inputPos));
	inputNum <=
		"000" when inputChar = std_logic_vector(to_unsigned(character'pos('r'),8)) else
		"001" when inputChar = std_logic_vector(to_unsigned(character'pos('o'),8)) else
		"010" when inputChar = std_logic_vector(to_unsigned(character'pos('y'),8)) else
		"011" when inputChar = std_logic_vector(to_unsigned(character'pos('g'),8)) else
		"100" when inputChar = std_logic_vector(to_unsigned(character'pos('b'),8)) else
		"101" when inputChar = std_logic_vector(to_unsigned(character'pos('v'),8)) else
		"000";

	process (pixelClock)
	begin
		if (pixelClock'event and pixelClock='1') then
			hcounter <= hcounter + 1;
			case to_integer(hcounter) is
				when 127 => hDigitsEnable <= '1';
				when 255 => hDigitsEnable <= '0';
				when 800 =>
					hDisplayEnable <= '0';
				when 840 =>
					hsync <= '1';
				when 968 =>
					hsync <= '0';
				when 1055 =>
					hcounter <= to_unsigned( 0, 11 );
					hDisplayEnable <= '1';
					vcounter <= vcounter + 1;
					case to_integer(vcounter) is
						when 127 => vDigitsEnable <= '1';
						when 159 => vDigitsEnable <= '0';
						when 600 =>
							vDisplayEnable <= '0';
						when 601 =>
							vsync <= '1';
						when 605 =>
							vsync <= '0';
						when 627 =>
							vcounter <= to_unsigned( 0, 10 );
							vDisplayEnable <= '1';
						when others =>
					end case;
				when others =>
			end case;
			if hDigitsEnable = '1' and vDigitsEnable = '1' and pixel = '1' then
				red <= "0000";
				green <= "0000";
				blue <= "0000";
			elsif hDisplayEnable = '1' and vDisplayEnable = '1' then
				red <= "1111";
				green <= "1110";
				blue <= "1100";
			else
				red <= "0000";
				green <= "0000";
				blue <= "0000";
			end if;
		end if;
	end process;

	digitX <= hCounter(4 downto 2);
	digitY <= vCounter(4 downto 2);
	displayIndex <= hCounter(6 downto 5);
	distance_v <= std_logic_vector(distance);
	displayDigit <=
		distance_v(15 downto 12) when displayIndex = to_unsigned(0,2) else
		distance_v(11 downto 8) when displayIndex = to_unsigned(1,2) else
		distance_v(7 downto 4) when displayIndex = to_unsigned(2,2) else
		distance_v(3 downto 0);
	fontIndex <= displayDigit & std_logic_vector(digitY);
	pixelRow <= font(to_integer(unsigned(fontIndex)));
	pixel <= pixelRow(7 - to_integer(digitX));

	VGA_HSYNC <= hsync;
	VGA_VSYNC <= vsync;
	VGA_RED <= red;
	VGA_GREEN <= green;
	VGA_BLUE <= blue;

	ARDUINO_RESET <= '1';
end Advent;
