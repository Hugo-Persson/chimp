"""ChimpN encoder/decoder for 32-bit floats (history-based variant)."""

from __future__ import annotations

import math
import struct

from chimp_encoding._bit_stream import InputBitStream, OutputBitStream
from chimp_encoding._tables import (
    LEADING_REPRESENTATION_DECODE,
    LEADING_REPRESENTATION_ENCODE,
    LEADING_ROUND,
)

_NAN_INT = 0x7FC00000
_MASK_32 = 0xFFFFFFFF


def _float_to_int_bits(value: float) -> int:
    return struct.unpack(">I", struct.pack(">f", value))[0]


def _int_bits_to_float(bits: int) -> float:
    return struct.unpack(">f", struct.pack(">I", bits & _MASK_32))[0]


def _leading_zeros_32(x: int) -> int:
    if x == 0:
        return 32
    return 32 - x.bit_length()


def _trailing_zeros_32(x: int) -> int:
    if x == 0:
        return 32
    return (x & -x).bit_length() - 1


class ChimpN32Encoder:
    """Compresses a series of 32-bit floats using ChimpN (history-based)."""

    def __init__(self, previous_values: int = 64) -> None:
        self._out = OutputBitStream()
        self._previous_values = previous_values
        self._previous_values_log2 = int(math.log2(previous_values))
        self._threshold = 5 + self._previous_values_log2
        self._set_lsb = (1 << (self._threshold + 1)) - 1
        self._indices: list[int] = [0] * (1 << (self._threshold + 1))
        self._stored_values: list[int] = [0] * previous_values
        self._stored_leading_zeros: int = 33
        self._first: bool = True
        self._size: int = 0
        self._index: int = 0
        self._current: int = 0

    def add_value(self, value: float) -> None:
        bits = _float_to_int_bits(value)
        if self._first:
            self._write_first(bits)
        else:
            self._compress_value(bits)

    def _write_first(self, value: int) -> None:
        self._first = False
        self._stored_values[self._current] = value
        self._out.write_int(value, 32)
        self._indices[value & self._set_lsb] = self._index
        self._size += 32

    def _compress_value(self, value: int) -> None:
        key = value & self._set_lsb
        curr_index = self._indices[key]

        if (self._index - curr_index) < self._previous_values:
            temp_xor = (value ^ self._stored_values[curr_index % self._previous_values]) & _MASK_32
            trailing_zeros = _trailing_zeros_32(temp_xor)
            if trailing_zeros > self._threshold:
                previous_index = curr_index % self._previous_values
                xor = temp_xor
            else:
                previous_index = self._index % self._previous_values
                xor = (self._stored_values[previous_index] ^ value) & _MASK_32
                trailing_zeros = _trailing_zeros_32(xor)
        else:
            previous_index = self._index % self._previous_values
            xor = (self._stored_values[previous_index] ^ value) & _MASK_32
            trailing_zeros = _trailing_zeros_32(xor)

        if xor == 0:
            self._out.write_bit(False)
            self._out.write_bit(False)
            self._out.write_int(previous_index, self._previous_values_log2)
            self._size += 2 + self._previous_values_log2
            self._stored_leading_zeros = 33
        else:
            leading_zeros = _leading_zeros_32(xor)

            if trailing_zeros > self._threshold:
                significant_bits = 32 - LEADING_ROUND[leading_zeros] - trailing_zeros
                packed = (
                    256 * (self._previous_values + previous_index)
                    + 32 * LEADING_REPRESENTATION_ENCODE[leading_zeros]
                    + significant_bits
                )
                self._out.write_int(packed, self._previous_values_log2 + 10)
                self._out.write_int(xor >> trailing_zeros, significant_bits)
                self._size += 10 + significant_bits + self._previous_values_log2
                self._stored_leading_zeros = 33
            elif LEADING_ROUND[leading_zeros] == self._stored_leading_zeros:
                self._out.write_bit(True)
                self._out.write_bit(False)
                significant_bits = 32 - LEADING_ROUND[leading_zeros]
                self._out.write_int(xor, significant_bits)
                self._size += 2 + significant_bits
            else:
                self._stored_leading_zeros = LEADING_ROUND[leading_zeros]
                significant_bits = 32 - LEADING_ROUND[leading_zeros]
                self._out.write_int(16 + 8 + LEADING_REPRESENTATION_ENCODE[leading_zeros], 5)
                self._out.write_int(xor, significant_bits)
                self._size += 5 + significant_bits

        self._current = (self._current + 1) % self._previous_values
        self._stored_values[self._current] = value
        self._index += 1
        self._indices[key] = self._index

    def close(self) -> None:
        self.add_value(float("nan"))
        self._out.write_bit(False)
        self._out.flush()

    def get_size(self) -> int:
        return self._size

    def get_bytes(self) -> bytes:
        return self._out.buffer


class ChimpN32Decoder:
    """Decompresses a ChimpN-compressed stream of 32-bit floats."""

    def __init__(self, data: bytes, previous_values: int = 64) -> None:
        self._in = InputBitStream(data)
        self._previous_values = previous_values
        self._previous_values_log2 = int(math.log2(previous_values))
        self._stored_values: list[int] = [0] * previous_values
        self._stored_leading_zeros: int = 33
        self._stored_trailing_zeros: int = 0
        self._stored_val: int = 0
        self._current: int = 0
        self._first: bool = True
        self._end_of_stream: bool = False

    def read_value(self) -> float | None:
        if self._first:
            self._first = False
            self._stored_val = self._in.read_int(32)
            self._stored_values[self._current] = self._stored_val
            if self._stored_val == _NAN_INT:
                self._end_of_stream = True
                return None
        else:
            self._next_value()

        if self._end_of_stream:
            return None
        return _int_bits_to_float(self._stored_val)

    def _next_value(self) -> None:
        if self._in.read_bit() == 1:
            if self._in.read_bit() == 1:
                # New leading zeros
                self._stored_leading_zeros = LEADING_REPRESENTATION_DECODE[self._in.read_int(3)]

            significant_bits = 32 - self._stored_leading_zeros
            if significant_bits == 0:
                significant_bits = 32
            value = self._in.read_int(32 - self._stored_leading_zeros)
            value = (self._stored_val ^ value) & _MASK_32
            if value == _NAN_INT:
                self._end_of_stream = True
            else:
                self._stored_val = value
                self._current = (self._current + 1) % self._previous_values
                self._stored_values[self._current] = self._stored_val

        elif self._in.read_bit() == 1:
            # History match with trailing zeros
            fill = self._previous_values_log2 + 8
            temp = self._in.read_int(fill)
            fill -= self._previous_values_log2
            index = (temp >> fill) & ((1 << self._previous_values_log2) - 1)
            fill -= 3
            self._stored_leading_zeros = LEADING_REPRESENTATION_DECODE[
                (temp >> fill) & ((1 << 3) - 1)
            ]
            fill -= 5
            significant_bits = (temp >> fill) & ((1 << 5) - 1)
            self._stored_val = self._stored_values[index]
            if significant_bits == 0:
                significant_bits = 32
            self._stored_trailing_zeros = 32 - significant_bits - self._stored_leading_zeros
            value = self._in.read_int(32 - self._stored_leading_zeros - self._stored_trailing_zeros)
            value = (value << self._stored_trailing_zeros) & _MASK_32
            value = (self._stored_val ^ value) & _MASK_32
            if value == _NAN_INT:
                self._end_of_stream = True
            else:
                self._stored_val = value
                self._current = (self._current + 1) % self._previous_values
                self._stored_values[self._current] = self._stored_val

        else:
            # Exact match from history
            index = self._in.read_int(self._previous_values_log2)
            self._stored_val = self._stored_values[index]
            self._current = (self._current + 1) % self._previous_values
            self._stored_values[self._current] = self._stored_val

    def get_values(self) -> list[float]:
        result: list[float] = []
        value = self.read_value()
        while value is not None:
            result.append(value)
            value = self.read_value()
        return result
