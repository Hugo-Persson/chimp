"""Chimp encoder/decoder for 64-bit doubles (base variant)."""

from __future__ import annotations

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


class ChimpEncoder:
    """Compresses a series of 64-bit doubles using the Chimp algorithm."""

    THRESHOLD: int = 6

    def __init__(self) -> None:
        self._out = OutputBitStream()
        self._stored_leading_zeros: int = 65
        self._stored_val: int = 0
        self._first: bool = True
        self._size: int = 0

    def add_value(self, value: float) -> None:
        bits = _double_to_long_bits(value)
        if self._first:
            self._write_first(bits)
        else:
            self._compress_value(bits)

    def _write_first(self, value: int) -> None:
        self._first = False
        self._stored_val = value
        self._out.write_long(value, 64)
        self._size += 64

    def _compress_value(self, value: int) -> None:
        xor = (self._stored_val ^ value) & _MASK_64

        if xor == 0:
            self._out.write_bit(False)
            self._out.write_bit(False)
            self._size += 2
            self._stored_leading_zeros = 65
        else:
            leading_zeros = LEADING_ROUND[_leading_zeros_64(xor)]
            trailing_zeros = _trailing_zeros_64(xor)

            if trailing_zeros > self.THRESHOLD:
                significant_bits = 64 - leading_zeros - trailing_zeros
                self._out.write_bit(False)
                self._out.write_bit(True)
                self._out.write_int(LEADING_REPRESENTATION_ENCODE[leading_zeros], 3)
                self._out.write_int(significant_bits, 6)
                self._out.write_long(xor >> trailing_zeros, significant_bits)
                self._size += 11 + significant_bits
                self._stored_leading_zeros = 65
            elif leading_zeros == self._stored_leading_zeros:
                self._out.write_bit(True)
                self._out.write_bit(False)
                significant_bits = 64 - leading_zeros
                self._out.write_long(xor, significant_bits)
                self._size += 2 + significant_bits
            else:
                self._stored_leading_zeros = leading_zeros
                significant_bits = 64 - leading_zeros
                self._out.write_bit(True)
                self._out.write_bit(True)
                self._out.write_int(LEADING_REPRESENTATION_ENCODE[leading_zeros], 3)
                self._out.write_long(xor, significant_bits)
                self._size += 5 + significant_bits

        self._stored_val = value

    def close(self) -> None:
        self.add_value(float("nan"))
        self._out.write_bit(False)
        self._out.flush()

    def get_size(self) -> int:
        return self._size

    def get_bytes(self) -> bytes:
        return self._out.buffer


class ChimpDecoder:
    """Decompresses a Chimp-compressed stream of 64-bit doubles."""

    def __init__(self, data: bytes) -> None:
        self._in = InputBitStream(data)
        self._stored_leading_zeros: int = 65
        self._stored_trailing_zeros: int = 0
        self._stored_val: int = 0
        self._first: bool = True
        self._end_of_stream: bool = False

    def read_value(self) -> float | None:
        if self._first:
            self._first = False
            self._stored_val = self._in.read_long(64)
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
            significant_bits = 64 - self._stored_leading_zeros
            if significant_bits == 0:
                significant_bits = 64
            value = self._in.read_long(64 - self._stored_leading_zeros)
            value = (self._stored_val ^ value) & _MASK_64
            if value == _NAN_LONG:
                self._end_of_stream = True
            else:
                self._stored_val = value

        elif flag == 2:
            # Same leading zeros
            significant_bits = 64 - self._stored_leading_zeros
            if significant_bits == 0:
                significant_bits = 64
            value = self._in.read_long(64 - self._stored_leading_zeros)
            value = (self._stored_val ^ value) & _MASK_64
            if value == _NAN_LONG:
                self._end_of_stream = True
            else:
                self._stored_val = value

        elif flag == 1:
            # Trailing zeros > threshold
            self._stored_leading_zeros = LEADING_REPRESENTATION_DECODE[self._in.read_int(3)]
            significant_bits = self._in.read_int(6)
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

        # flag == 0: identical value, nothing to do

    def get_values(self) -> list[float]:
        result: list[float] = []
        value = self.read_value()
        while value is not None:
            result.append(value)
            value = self.read_value()
        return result
