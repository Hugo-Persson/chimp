"""Tests for bit-level I/O streams."""

from chimp_encoding._bit_stream import InputBitStream, OutputBitStream


class TestOutputInputRoundtrip:
    def test_single_bits(self) -> None:
        out = OutputBitStream()
        out.write_bit(True)
        out.write_bit(False)
        out.write_bit(True)
        out.write_bit(True)
        out.write_bit(False)
        out.write_bit(False)
        out.write_bit(True)
        out.write_bit(False)
        out.flush()

        inp = InputBitStream(out.buffer)
        assert inp.read_bit() == 1
        assert inp.read_bit() == 0
        assert inp.read_bit() == 1
        assert inp.read_bit() == 1
        assert inp.read_bit() == 0
        assert inp.read_bit() == 0
        assert inp.read_bit() == 1
        assert inp.read_bit() == 0

    def test_write_int_various_lengths(self) -> None:
        out = OutputBitStream()
        out.write_int(0b101, 3)
        out.write_int(0b11001, 5)
        out.write_int(0xFF, 8)
        out.write_int(0xABCD, 16)
        out.write_int(0x12345678, 32)
        out.flush()

        inp = InputBitStream(out.buffer)
        assert inp.read_int(3) == 0b101
        assert inp.read_int(5) == 0b11001
        assert inp.read_int(8) == 0xFF
        assert inp.read_int(16) == 0xABCD
        assert inp.read_int(32) == 0x12345678

    def test_write_long_64_bits(self) -> None:
        out = OutputBitStream()
        val = 0xDEADBEEFCAFEBABE
        out.write_long(val, 64)
        out.flush()

        inp = InputBitStream(out.buffer)
        assert inp.read_long(64) == val

    def test_cross_byte_boundary(self) -> None:
        out = OutputBitStream()
        out.write_int(0b111, 3)
        out.write_int(0b10101010101, 11)
        out.flush()

        inp = InputBitStream(out.buffer)
        assert inp.read_int(3) == 0b111
        assert inp.read_int(11) == 0b10101010101

    def test_mixed_bits_and_ints(self) -> None:
        out = OutputBitStream()
        out.write_bit(True)
        out.write_int(42, 6)
        out.write_bit(False)
        out.write_long(0x123456789ABCDEF0, 64)
        out.flush()

        inp = InputBitStream(out.buffer)
        assert inp.read_bit() == 1
        assert inp.read_int(6) == 42
        assert inp.read_bit() == 0
        assert inp.read_long(64) == 0x123456789ABCDEF0

    def test_zero_values(self) -> None:
        out = OutputBitStream()
        out.write_int(0, 8)
        out.write_long(0, 64)
        out.flush()

        inp = InputBitStream(out.buffer)
        assert inp.read_int(8) == 0
        assert inp.read_long(64) == 0

    def test_max_values(self) -> None:
        out = OutputBitStream()
        out.write_int(0xFFFFFFFF, 32)
        out.write_long(0xFFFFFFFFFFFFFFFF, 64)
        out.flush()

        inp = InputBitStream(out.buffer)
        assert inp.read_int(32) == 0xFFFFFFFF
        assert inp.read_long(64) == 0xFFFFFFFFFFFFFFFF

    def test_one_bit_int(self) -> None:
        out = OutputBitStream()
        out.write_int(1, 1)
        out.write_int(0, 1)
        out.flush()

        inp = InputBitStream(out.buffer)
        assert inp.read_int(1) == 1
        assert inp.read_int(1) == 0

    def test_many_small_writes(self) -> None:
        out = OutputBitStream()
        values = [i % 8 for i in range(100)]
        for v in values:
            out.write_int(v, 3)
        out.flush()

        inp = InputBitStream(out.buffer)
        for v in values:
            assert inp.read_int(3) == v

    def test_buffer_property_before_flush(self) -> None:
        out = OutputBitStream()
        out.write_int(0xFF, 8)
        buf = out.buffer
        assert len(buf) >= 1
        assert buf[0] == 0xFF
