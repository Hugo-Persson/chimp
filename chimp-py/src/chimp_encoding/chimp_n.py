"""ChimpN encoder/decoder for 64-bit doubles (history-based variant)."""

from __future__ import annotations

import math
import struct

from chimp_encoding._bit_stream import InputBitStream, OutputBitStream
from chimp_encoding._tables import (
    LEADING_REPRESENTATION_DECODE,
    LEADING_REPRESENTATION_ENCODE,
    LEADING_ROUND,
)

_NAN_LONG = 0x7FF8000000000000
_MASK_64 = 0xFFFFFFFFFFFFFFFF


def _double_to_long_bits(value: float) -> int:
    return struct.unpack(">Q", struct.pack(">d", value))[0]


def _long_bits_to_double(bits: int) -> float:
    return struct.unpack(">d", struct.pack(">Q", bits & _MASK_64))[0]


def _leading_zeros_64(x: int) -> int:
    if x == 0:
        return 64
    return 64 - x.bit_length()


def _trailing_zeros_64(x: int) -> int:
    if x == 0:
        return 64
    return (x & -x).bit_length() - 1


class ChimpNEncoder:
    """Compresses a series of 64-bit doubles using ChimpN (history-based)."""

    def __init__(self, previous_values: int = 128) -> None:
        self._out = OutputBitStream()
        self._previous_values = previous_values
        self._previous_values_log2 = int(math.log2(previous_values))
        self._threshold = 6 + self._previous_values_log2
        self._set_lsb = (1 << (self._threshold + 1)) - 1
        self._indices: list[int] = [0] * (1 << (self._threshold + 1))
        self._stored_values: list[int] = [0] * previous_values
        self._stored_leading_zeros: int = 65
        self._first: bool = True
        self._size: int = 0
        self._index: int = 0
        self._current: int = 0
        self._flag_zero_size = self._previous_values_log2 + 2
        self._flag_one_size = self._previous_values_log2 + 11

    def add_value(self, value: float) -> None:
        bits = _double_to_long_bits(value)
        if self._first:
            self._write_first(bits)
        else:
            self._compress_value(bits)

    def _write_first(self, value: int) -> None:
        self._first = False
        self._stored_values[self._current] = value
        self._out.write_long(value, 64)
        self._indices[value & self._set_lsb] = self._index
        self._size += 64

    def _compress_value(self, value: int) -> None:
        key = value & self._set_lsb
        curr_index = self._indices[key]
        trailing_zeros = 0

        if (self._index - curr_index) < self._previous_values:
            temp_xor = (value ^ self._stored_values[curr_index % self._previous_values]) & _MASK_64
            trailing_zeros = _trailing_zeros_64(temp_xor)
            if trailing_zeros > self._threshold:
                previous_index = curr_index % self._previous_values
                xor = temp_xor
            else:
                previous_index = self._index % self._previous_values
                xor = (self._stored_values[previous_index] ^ value) & _MASK_64
        else:
            previous_index = self._index % self._previous_values
            xor = (self._stored_values[previous_index] ^ value) & _MASK_64

        if xor == 0:
            self._out.write_int(previous_index, self._flag_zero_size)
            self._size += self._flag_zero_size
            self._stored_leading_zeros = 65
        else:
            leading_zeros = LEADING_ROUND[_leading_zeros_64(xor)]

            if trailing_zeros > self._threshold:
                significant_bits = 64 - leading_zeros - trailing_zeros
                packed = (
                    512 * (self._previous_values + previous_index)
                    + 64 * LEADING_REPRESENTATION_ENCODE[leading_zeros]
                    + significant_bits
                )
                self._out.write_int(packed, self._flag_one_size)
                self._out.write_long(xor >> trailing_zeros, significant_bits)
                self._size += significant_bits + self._flag_one_size
                self._stored_leading_zeros = 65
            elif leading_zeros == self._stored_leading_zeros:
                self._out.write_int(2, 2)
                significant_bits = 64 - leading_zeros
                self._out.write_long(xor, significant_bits)
                self._size += 2 + significant_bits
            else:
                self._stored_leading_zeros = leading_zeros
                significant_bits = 64 - leading_zeros
                self._out.write_int(24 + LEADING_REPRESENTATION_ENCODE[leading_zeros], 5)
                self._out.write_long(xor, significant_bits)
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


class ChimpNDecoder:
    """Decompresses a ChimpN-compressed stream of 64-bit doubles."""

    def __init__(self, data: bytes, previous_values: int = 128) -> None:
        self._in = InputBitStream(data)
        self._previous_values = previous_values
        self._previous_values_log2 = int(math.log2(previous_values))
        self._initial_fill = self._previous_values_log2 + 9
        self._stored_values: list[int] = [0] * previous_values
        self._stored_leading_zeros: int = 65
        self._stored_trailing_zeros: int = 0
        self._stored_val: int = 0
        self._current: int = 0
        self._first: bool = True
        self._end_of_stream: bool = False

    def read_value(self) -> float | None:
        if self._first:
            self._first = False
            self._stored_val = self._in.read_long(64)
            self._stored_values[self._current] = self._stored_val
            if self._stored_val == _NAN_LONG:
                self._end_of_stream = True
                return None
        else:
            self._next_value()

        if self._end_of_stream:
            return None
        return _long_bits_to_double(self._stored_val)

    def _next_value(self) -> None:
        flag = self._in.read_int(2)

        if flag == 3:
            # New leading zeros
            self._stored_leading_zeros = LEADING_REPRESENTATION_DECODE[self._in.read_int(3)]
            value = self._in.read_long(64 - self._stored_leading_zeros)
            value = (self._stored_val ^ value) & _MASK_64
            if value == _NAN_LONG:
                self._end_of_stream = True
            else:
                self._stored_val = value
                self._current = (self._current + 1) % self._previous_values
                self._stored_values[self._current] = self._stored_val

        elif flag == 2:
            # Same leading zeros
            value = self._in.read_long(64 - self._stored_leading_zeros)
            value = (self._stored_val ^ value) & _MASK_64
            if value == _NAN_LONG:
                self._end_of_stream = True
            else:
                self._stored_val = value
                self._current = (self._current + 1) % self._previous_values
                self._stored_values[self._current] = self._stored_val

        elif flag == 1:
            # History match with trailing zeros
            fill = self._initial_fill
            temp = self._in.read_int(fill)
            fill -= self._previous_values_log2
            index = (temp >> fill) & ((1 << self._previous_values_log2) - 1)
            fill -= 3
            self._stored_leading_zeros = LEADING_REPRESENTATION_DECODE[
                (temp >> fill) & ((1 << 3) - 1)
            ]
            fill -= 6
            significant_bits = (temp >> fill) & ((1 << 6) - 1)
            self._stored_val = self._stored_values[index]
            if significant_bits == 0:
                significant_bits = 64
            self._stored_trailing_zeros = 64 - significant_bits - self._stored_leading_zeros
            value = self._in.read_long(
                64 - self._stored_leading_zeros - self._stored_trailing_zeros
            )
            value = (value << self._stored_trailing_zeros) & _MASK_64
            value = (self._stored_val ^ value) & _MASK_64
            if value == _NAN_LONG:
                self._end_of_stream = True
            else:
                self._stored_val = value
                self._current = (self._current + 1) % self._previous_values
                self._stored_values[self._current] = self._stored_val

        else:
            # flag == 0: exact match from history
            idx = self._in.read_long(self._previous_values_log2)
            self._stored_val = self._stored_values[idx]
            self._current = (self._current + 1) % self._previous_values
            self._stored_values[self._current] = self._stored_val

    def get_values(self) -> list[float]:
        result: list[float] = []
        value = self.read_value()
        while value is not None:
            result.append(value)
            value = self.read_value()
        return result
