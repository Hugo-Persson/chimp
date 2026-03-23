"""ChimpN16 encoder/decoder for 16-bit unsigned integers (history-based variant)."""

from __future__ import annotations

import math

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


class ChimpN16Encoder:
    """Compresses a series of 16-bit unsigned integers using ChimpN (history-based)."""

    def __init__(self, previous_values: int = 128) -> None:
        self._out = OutputBitStream()
        self._previous_values = previous_values
        self._previous_values_log2 = int(math.log2(previous_values))
        self._threshold = 3 + self._previous_values_log2
        self._set_lsb = (1 << (self._threshold + 1)) - 1
        self._indices: list[int] = [0] * (1 << (self._threshold + 1))
        self._stored_values: list[int] = [0] * previous_values
        self._stored_leading_zeros: int = 17
        self._first: bool = True
        self._size: int = 0
        self._index: int = 0
        self._current: int = 0

    def add_value(self, value: int) -> None:
        value = value & _MASK_16
        if self._first:
            self._write_first(value)
        else:
            self._compress_value(value)

    def _write_first(self, value: int) -> None:
        self._first = False
        self._stored_values[self._current] = value
        self._out.write_int(value, 16)
        self._indices[value & self._set_lsb] = self._index
        self._size += 16

    def _compress_value(self, value: int) -> None:
        key = value & self._set_lsb
        curr_index = self._indices[key]

        if (self._index - curr_index) < self._previous_values:
            temp_xor = (value ^ self._stored_values[curr_index % self._previous_values]) & _MASK_16
            temp_trailing = _trailing_zeros_16(temp_xor)
            if temp_trailing > self._threshold:
                previous_index = curr_index % self._previous_values
                xor = temp_xor
                trailing_zeros = temp_trailing
            else:
                previous_index = self._index % self._previous_values
                xor = (self._stored_values[previous_index] ^ value) & _MASK_16
                trailing_zeros = _trailing_zeros_16(xor)
        else:
            previous_index = self._index % self._previous_values
            xor = (self._stored_values[previous_index] ^ value) & _MASK_16
            trailing_zeros = _trailing_zeros_16(xor)

        if xor == 0:
            # Case 1: identical
            self._out.write_bit(False)
            self._out.write_bit(False)
            self._out.write_int(previous_index, self._previous_values_log2)
            self._size += 2 + self._previous_values_log2
            self._stored_leading_zeros = 17
        else:
            leading = _leading_zeros_16(xor)
            rounded_leading = _LEADING_ROUND[leading]

            if trailing_zeros > self._threshold:
                # Case 2: trailing zeros with indexed reference
                significant_bits = 16 - rounded_leading - trailing_zeros
                header = (
                    ((self._previous_values + previous_index) << 7)
                    | (_LEADING_REPRESENTATION_ENCODE[leading] << 4)
                    | significant_bits
                )
                self._out.write_int(header, self._previous_values_log2 + 9)
                self._out.write_int(xor >> trailing_zeros, significant_bits)
                self._size += self._previous_values_log2 + 9 + significant_bits
                self._stored_leading_zeros = 17
            elif rounded_leading == self._stored_leading_zeros:
                # Case 3: same leading zeros
                self._out.write_bit(True)
                self._out.write_bit(False)
                significant_bits = 16 - rounded_leading
                self._out.write_int(xor, significant_bits)
                self._size += 2 + significant_bits
            else:
                # Case 4: new leading zeros
                self._stored_leading_zeros = rounded_leading
                significant_bits = 16 - rounded_leading
                self._out.write_int(24 + _LEADING_REPRESENTATION_ENCODE[leading], 5)
                self._out.write_int(xor, significant_bits)
                self._size += 5 + significant_bits

        self._current = (self._current + 1) % self._previous_values
        self._stored_values[self._current] = value
        self._index += 1
        self._indices[key] = self._index

    def close(self) -> None:
        self._out.write_bit(False)
        self._out.flush()

    def get_size(self) -> int:
        return self._size

    def get_bytes(self) -> bytes:
        return self._out.buffer


class ChimpN16Decoder:
    """Decompresses a ChimpN16-encoded stream of 16-bit unsigned integers."""

    def __init__(self, data: bytes, previous_values: int = 128) -> None:
        self._in = InputBitStream(data)
        self._previous_values = previous_values
        self._previous_values_log2 = int(math.log2(previous_values))
        self._stored_values: list[int] = [0] * previous_values
        self._stored_leading_zeros: int = 17
        self._stored_val: int = 0
        self._current: int = 0
        self._first: bool = True

    def read_value(self) -> int | None:
        if self._first:
            self._first = False
            self._stored_val = self._in.read_int(16)
            self._stored_values[self._current] = self._stored_val
            return self._stored_val
        return self._next_value()

    def _next_value(self) -> int | None:
        bit1 = self._in.read_bit()

        if bit1 == 1:
            # Case 3 or 4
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
            self._current = (self._current + 1) % self._previous_values
            self._stored_values[self._current] = self._stored_val
            return self._stored_val

        bit2 = self._in.read_bit()
        if bit2 == 1:
            # Case 2: trailing zeros with indexed reference
            fill = self._previous_values_log2 + 7
            temp = self._in.read_int(fill)
            shift = fill
            shift -= self._previous_values_log2
            ref_index = (temp >> shift) & ((1 << self._previous_values_log2) - 1)
            shift -= 3
            self._stored_leading_zeros = _LEADING_REPRESENTATION_DECODE[
                (temp >> shift) & 7
            ]
            shift -= 4
            significant_bits = (temp >> shift) & 0xF
            self._stored_val = self._stored_values[ref_index]
            if significant_bits == 0:
                significant_bits = 16
            trailing_zeros = 16 - significant_bits - self._stored_leading_zeros
            value = self._in.read_int(significant_bits) << trailing_zeros
            self._stored_val = (self._stored_val ^ value) & _MASK_16
            self._current = (self._current + 1) % self._previous_values
            self._stored_values[self._current] = self._stored_val
            return self._stored_val

        # Case 1: identical — read index
        ref_index = self._in.read_int(self._previous_values_log2)
        self._stored_val = self._stored_values[ref_index]
        self._current = (self._current + 1) % self._previous_values
        self._stored_values[self._current] = self._stored_val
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
