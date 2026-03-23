import { doubleToBits, clz64, ctz64 } from "./bit-utils.ts";
import { LEADING_REPRESENTATION, LEADING_ROUND } from "./leading-zero-tables.ts";
import { OutputBitStream } from "./output-bit-stream.ts";

const THRESHOLD = 6;

/** Chimp time series compression encoder for 64-bit doubles */
export class ChimpEncoder {
  private storedLeadingZeros = 65;
  private storedValue = 0n;
  private first = true;
  private bitSize = 0;
  private readonly output = new OutputBitStream();

  addValue(value: number): void {
    const bits = doubleToBits(value);
    if (this.first) {
      this.first = false;
      this.storedValue = bits;
      this.output.writeLong(bits, 64);
      this.bitSize += 64;
    } else {
      this.compressValue(bits);
    }
  }

  close(): void {
    this.addValue(NaN);
    this.output.writeBit(false);
    this.output.flush();
  }

  get size(): number {
    return this.bitSize;
  }

  get bytes(): Uint8Array {
    return this.output.bytes;
  }

  private compressValue(value: bigint): void {
    const xor = this.storedValue ^ value;

    if (xor === 0n) {
      this.output.writeBit(false);
      this.output.writeBit(false);
      this.bitSize += 2;
      this.storedLeadingZeros = 65;
    } else {
      const leadingZeros = LEADING_ROUND[clz64(xor)]!;
      const trailingZeros = ctz64(xor);

      if (trailingZeros > THRESHOLD) {
        const significantBits = 64 - leadingZeros - trailingZeros;
        this.output.writeBit(false);
        this.output.writeBit(true);
        this.output.writeInt(LEADING_REPRESENTATION[leadingZeros]!, 3);
        this.output.writeInt(significantBits, 6);
        this.output.writeLong(xor >> BigInt(trailingZeros), significantBits);
        this.bitSize += 11 + significantBits;
        this.storedLeadingZeros = 65;
      } else if (leadingZeros === this.storedLeadingZeros) {
        this.output.writeBit(true);
        this.output.writeBit(false);
        const significantBits = 64 - leadingZeros;
        this.output.writeLong(xor, significantBits);
        this.bitSize += 2 + significantBits;
      } else {
        this.storedLeadingZeros = leadingZeros;
        const significantBits = 64 - leadingZeros;
        this.output.writeBit(true);
        this.output.writeBit(true);
        this.output.writeInt(LEADING_REPRESENTATION[leadingZeros]!, 3);
        this.output.writeLong(xor, significantBits);
        this.bitSize += 5 + significantBits;
      }
    }
    this.storedValue = value;
  }
}
