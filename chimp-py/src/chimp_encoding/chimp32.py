"""Chimp encoder/decoder for 32-bit floats (base variant)."""

from __future__ import annotations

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


class Chimp32Encoder:
    """Compresses a series of 32-bit floats using the Chimp algorithm."""

    THRESHOLD: int = 5

    def __init__(self) -> None:
        self._out = OutputBitStream()
        self._stored_leading_zeros: int = 33
        self._stored_val: int = 0
        self._first: bool = True
        self._size: int = 0

    def add_value(self, value: float) -> None:
        bits = _float_to_int_bits(value)
        if self._first:
            self._write_first(bits)
        else:
            self._compress_value(bits)

    def _write_first(self, value: int) -> None:
        self._first = False
        self._stored_val = value
        self._out.write_int(value, 32)
        self._size += 32

    def _compress_value(self, value: int) -> None:
        xor = (self._stored_val ^ value) & _MASK_32

        if xor == 0:
            self._out.write_bit(False)
            self._out.write_bit(False)
            self._size += 2
            self._stored_leading_zeros = 33
        else:
            leading_zeros = LEADING_ROUND[_leading_zeros_32(xor)]
            trailing_zeros = _trailing_zeros_32(xor)

            if trailing_zeros > self.THRESHOLD:
                significant_bits = 32 - leading_zeros - trailing_zeros
                self._out.write_bit(False)
                self._out.write_bit(True)
                self._out.write_int(LEADING_REPRESENTATION_ENCODE[leading_zeros], 3)
                self._out.write_int(significant_bits, 5)
                self._out.write_int(xor >> trailing_zeros, significant_bits)
                self._size += 10 + significant_bits
                self._stored_leading_zeros = 33
            elif leading_zeros == self._stored_leading_zeros:
                self._out.write_bit(True)
                self._out.write_bit(False)
                significant_bits = 32 - leading_zeros
                self._out.write_int(xor, significant_bits)
                self._size += 2 + significant_bits
            else:
                self._stored_leading_zeros = leading_zeros
                significant_bits = 32 - leading_zeros
                self._out.write_int(24 + LEADING_REPRESENTATION_ENCODE[leading_zeros], 5)
                self._out.write_int(xor, significant_bits)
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


class Chimp32Decoder:
    """Decompresses a Chimp-compressed stream of 32-bit floats."""

    def __init__(self, data: bytes) -> None:
        self._in = InputBitStream(data)
        self._stored_leading_zeros: int = 33
        self._stored_trailing_zeros: int = 0
        self._stored_val: int = 0
        self._first: bool = True
        self._end_of_stream: bool = False

    def read_value(self) -> float | None:
        if self._first:
            self._first = False
            self._stored_val = self._in.read_int(32)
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

        elif self._in.read_bit() == 1:
            # Trailing zeros > threshold
            self._stored_leading_zeros = LEADING_REPRESENTATION_DECODE[self._in.read_int(3)]
            significant_bits = self._in.read_int(5)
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

        # else: identical value, nothing to do

    def get_values(self) -> list[float]:
        result: list[float] = []
        value = self.read_value()
        while value is not None:
            result.append(value)
            value = self.read_value()
        return result
