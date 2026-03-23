"""Chimp16 encoder/decoder for 16-bit unsigned integers (base variant)."""

from __future__ import annotations

from chimp_encoding._bit_stream import InputBitStream, OutputBitStream

_LEADING_REPRESENTATION_ENCODE: list[int] = [
    0, 0, 1, 1, 2, 2, 3, 3,
    4, 4, 5, 5, 6, 6, 7, 7,
]

_LEADING_REPRESENTATION_DECODE: list[int] = [0, 2, 4, 6, 8, 10, 12, 14]

_LEADING_ROUND: list[int] = [
    0, 0, 2, 2, 4, 4, 6, 6,
    8, 8, 10, 10, 12, 12, 14, 14,
]

_MASK_16 = 0xFFFF


def _leading_zeros_16(x: int) -> int:
    if x == 0:
        return 16
    return 16 - x.bit_length()


def _trailing_zeros_16(x: int) -> int:
    if x == 0:
        return 16
    return (x & -x).bit_length() - 1


class Chimp16Encoder:
    """Compresses a series of 16-bit unsigned integers using base Chimp."""

    def __init__(self) -> None:
        self._out = OutputBitStream()
        self._stored_leading_zeros: int = 17
        self._stored_val: int = 0
        self._first: bool = True
        self._size: int = 0

    def add_value(self, value: int) -> None:
        value = value & _MASK_16
        if self._first:
            self._first = False
            self._stored_val = value
            self._out.write_int(value, 16)
            self._size += 16
        else:
            self._compress_value(value)

    def _compress_value(self, value: int) -> None:
        xor = (self._stored_val ^ value) & _MASK_16

        if xor == 0:
            # Case 1: identical
            self._out.write_bit(False)
            self._out.write_bit(False)
            self._size += 2
            self._stored_leading_zeros = 17
        else:
            leading = _leading_zeros_16(xor)
            trailing = _trailing_zeros_16(xor)
            rounded_leading = _LEADING_ROUND[leading]

            if trailing > 3:
                # Case 2: trailing zeros
                significant_bits = 16 - rounded_leading - trailing
                self._out.write_bit(False)
                self._out.write_bit(True)
                self._out.write_int(_LEADING_REPRESENTATION_ENCODE[leading], 3)
                self._out.write_int(significant_bits, 4)
                self._out.write_int(xor >> trailing, significant_bits)
                self._size += 2 + 3 + 4 + significant_bits
                self._stored_leading_zeros = 17
            elif rounded_leading == self._stored_leading_zeros:
                # Case 3: same leading zeros
                significant_bits = 16 - rounded_leading
                self._out.write_bit(True)
                self._out.write_bit(False)
                self._out.write_int(xor, significant_bits)
                self._size += 2 + significant_bits
            else:
                # Case 4: new leading zeros
                self._stored_leading_zeros = rounded_leading
                significant_bits = 16 - rounded_leading
                self._out.write_int(24 + _LEADING_REPRESENTATION_ENCODE[leading], 5)
                self._out.write_int(xor, significant_bits)
                self._size += 5 + significant_bits

        self._stored_val = value

    def close(self) -> None:
        self._out.write_bit(False)
        self._out.flush()

    def get_size(self) -> int:
        return self._size

    def get_bytes(self) -> bytes:
        return self._out.buffer


class Chimp16Decoder:
    """Decompresses a Chimp16-encoded stream of 16-bit unsigned integers."""

    def __init__(self, data: bytes) -> None:
        self._in = InputBitStream(data)
        self._stored_leading_zeros: int = 17
        self._stored_val: int = 0
        self._first: bool = True

    def read_value(self) -> int | None:
        if self._first:
            self._first = False
            self._stored_val = self._in.read_int(16)
            return self._stored_val
        return self._next_value()

    def _next_value(self) -> int | None:
        bit1 = self._in.read_bit()

        if bit1 == 1:
            bit2 = self._in.read_bit()
            if bit2 == 1:
                # Case 4: new leading zeros
                self._stored_leading_zeros = _LEADING_REPRESENTATION_DECODE[
                    self._in.read_int(3)
                ]
            significant_bits = 16 - self._stored_leading_zeros
            if significant_bits == 0:
                significant_bits = 16
            value = self._in.read_int(significant_bits)
            self._stored_val = (self._stored_val ^ value) & _MASK_16
            return self._stored_val

        bit2 = self._in.read_bit()
        if bit2 == 1:
            # Case 2: trailing zeros
            self._stored_leading_zeros = _LEADING_REPRESENTATION_DECODE[
                self._in.read_int(3)
            ]
            significant_bits = self._in.read_int(4)
            if significant_bits == 0:
                significant_bits = 16
            trailing_zeros = 16 - significant_bits - self._stored_leading_zeros
            value = self._in.read_int(significant_bits) << trailing_zeros
            self._stored_val = (self._stored_val ^ value) & _MASK_16
            return self._stored_val

        # Case 1: identical
        return self._stored_val

    def get_values(self, count: int) -> list[int]:
        """Decode exactly *count* values."""
        result: list[int] = []
        for _ in range(count):
            v = self.read_value()
            if v is None:
                break
            result.append(v)
        return result

    @property
    def bytes_consumed(self) -> int:
        """Bytes consumed from the input, aligned to byte boundary."""
        return self._in.bytes_consumed
