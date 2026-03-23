"""CLI for Chimp encoding/decoding."""

from __future__ import annotations

import argparse
import struct
import sys

from chimp_encoding.chimp import ChimpDecoder, ChimpEncoder
from chimp_encoding.chimp32 import Chimp32Decoder, Chimp32Encoder
from chimp_encoding.chimp_n import ChimpNDecoder, ChimpNEncoder
from chimp_encoding.chimp_n32 import ChimpN32Decoder, ChimpN32Encoder


def _parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        prog="chimp",
        description="Chimp time-series floating point compression",
    )
    subparsers = parser.add_subparsers(dest="command", required=True)

    # Encode command
    encode_parser = subparsers.add_parser("encode", help="Compress floating point values")
    encode_parser.add_argument(
        "values",
        nargs="+",
        type=float,
        help="Floating point values to compress",
    )
    encode_parser.add_argument(
        "-o",
        "--output",
        type=str,
        default=None,
        help="Output file (default: stdout as hex)",
    )
    encode_parser.add_argument(
        "--variant",
        choices=["chimp", "chimp128", "chimp32", "chimpn32"],
        default="chimp",
        help="Compression variant (default: chimp)",
    )
    encode_parser.add_argument(
        "-n",
        "--previous-values",
        type=int,
        default=128,
        help="Number of previous values for history-based variants (default: 128)",
    )

    # Decode command
    decode_parser = subparsers.add_parser("decode", help="Decompress floating point values")
    decode_parser.add_argument(
        "input",
        type=str,
        help="Input file with compressed data, or hex string with --hex",
    )
    decode_parser.add_argument(
        "--hex",
        action="store_true",
        help="Treat input as hex string instead of file path",
    )
    decode_parser.add_argument(
        "--variant",
        choices=["chimp", "chimp128", "chimp32", "chimpn32"],
        default="chimp",
        help="Compression variant (default: chimp)",
    )
    decode_parser.add_argument(
        "-n",
        "--previous-values",
        type=int,
        default=128,
        help="Number of previous values for history-based variants (default: 128)",
    )

    return parser.parse_args()


def _encode(args: argparse.Namespace) -> None:
    values: list[float] = args.values
    variant: str = args.variant

    if variant == "chimp":
        encoder = ChimpEncoder()
        for v in values:
            encoder.add_value(v)
        encoder.close()
        data = encoder.get_bytes()
        bits = encoder.get_size()
    elif variant == "chimp128":
        encoder_n = ChimpNEncoder(args.previous_values)
        for v in values:
            encoder_n.add_value(v)
        encoder_n.close()
        data = encoder_n.get_bytes()
        bits = encoder_n.get_size()
    elif variant == "chimp32":
        encoder_32 = Chimp32Encoder()
        for v in values:
            encoder_32.add_value(v)
        encoder_32.close()
        data = encoder_32.get_bytes()
        bits = encoder_32.get_size()
    elif variant == "chimpn32":
        encoder_n32 = ChimpN32Encoder(args.previous_values)
        for v in values:
            encoder_n32.add_value(v)
        encoder_n32.close()
        data = encoder_n32.get_bytes()
        bits = encoder_n32.get_size()
    else:
        print(f"Unknown variant: {variant}", file=sys.stderr)
        sys.exit(1)
        return  # unreachable, for type checker

    output: str | None = args.output
    if output:
        with open(output, "wb") as f:
            f.write(data)
        print(
            f"Encoded {len(values)} values ({bits} bits, {len(data)} bytes) -> {output}",
            file=sys.stderr,
        )
    else:
        print(data.hex())
        print(
            f"Encoded {len(values)} values ({bits} bits, {len(data)} bytes)",
            file=sys.stderr,
        )


def _decode(args: argparse.Namespace) -> None:
    variant: str = args.variant
    is_hex: bool = args.hex

    if is_hex:
        data = bytes.fromhex(args.input)
    else:
        with open(args.input, "rb") as f:
            data = f.read()

    if variant == "chimp":
        decoder = ChimpDecoder(data)
        values = decoder.get_values()
    elif variant == "chimp128":
        decoder_n = ChimpNDecoder(data, args.previous_values)
        values = decoder_n.get_values()
    elif variant == "chimp32":
        decoder_32 = Chimp32Decoder(data)
        values = decoder_32.get_values()
    elif variant == "chimpn32":
        decoder_n32 = ChimpN32Decoder(data, args.previous_values)
        values = decoder_n32.get_values()
    else:
        print(f"Unknown variant: {variant}", file=sys.stderr)
        sys.exit(1)
        return  # unreachable

    for v in values:
        # Use repr to preserve full precision
        print(struct.unpack(">d", struct.pack(">d", v))[0])

    print(f"Decoded {len(values)} values", file=sys.stderr)


def main() -> None:
    args = _parse_args()
    if args.command == "encode":
        _encode(args)
    elif args.command == "decode":
        _decode(args)


if __name__ == "__main__":
    main()
