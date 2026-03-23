import { doubleToBits, clz64, ctz64 } from "./bit-utils.ts";
import { LEADING_REPRESENTATION, LEADING_ROUND } from "./leading-zero-tables.ts";
import { OutputBitStream } from "./output-bit-stream.ts";

/** ChimpN (Chimp128) time series compression encoder with history buffer */
export class ChimpNEncoder {
  private storedLeadingZeros = 65;
  private readonly storedValues: bigint[];
  private first = true;
  private bitSize = 0;
  private readonly output = new OutputBitStream();
  private readonly previousValues: number;
  private readonly previousValuesLog2: number;
  private readonly threshold: number;
  private readonly setLsb: number;
  private readonly indices: Int32Array;
  private index = 0;
  private current = 0;
  private readonly flagOneSize: number;
  private readonly flagZeroSize: number;

  constructor(previousValues = 128) {
    this.previousValues = previousValues;
    this.previousValuesLog2 = Math.log2(previousValues) | 0;
    this.threshold = 6 + this.previousValuesLog2;
    this.setLsb = (1 << (this.threshold + 1)) - 1;
    this.indices = new Int32Array(1 << (this.threshold + 1));
    this.storedValues = new Array<bigint>(previousValues).fill(0n);
    this.flagZeroSize = this.previousValuesLog2 + 2;
    this.flagOneSize = this.previousValuesLog2 + 11;
  }

  addValue(value: number): void {
    const bits = doubleToBits(value);
    if (this.first) {
      this.first = false;
      this.storedValues[this.current] = bits;
      this.output.writeLong(bits, 64);
      this.indices[Number(bits & BigInt(this.setLsb))] = this.index;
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
    const key = Number(value & BigInt(this.setLsb));
    let xor: bigint;
    let previousIndex: number;
    let trailingZeros = 0;
    const currIndex = this.indices[key]!;

    if (this.index - currIndex < this.previousValues) {
      const tempXor =
        value ^ this.storedValues[currIndex % this.previousValues]!;
      trailingZeros = ctz64(tempXor);
      if (trailingZeros > this.threshold) {
        previousIndex = currIndex % this.previousValues;
        xor = tempXor;
      } else {
        previousIndex = this.index % this.previousValues;
        xor = this.storedValues[previousIndex]! ^ value;
      }
    } else {
      previousIndex = this.index % this.previousValues;
      xor = this.storedValues[previousIndex]! ^ value;
    }

    if (xor === 0n) {
      this.output.writeInt(previousIndex, this.flagZeroSize);
      this.bitSize += this.flagZeroSize;
      this.storedLeadingZeros = 65;
    } else {
      const leadingZeros = LEADING_ROUND[clz64(xor)]!;

      if (trailingZeros > this.threshold) {
        const significantBits = 64 - leadingZeros - trailingZeros;
        this.output.writeInt(
          512 * (this.previousValues + previousIndex) +
            64 * LEADING_REPRESENTATION[leadingZeros]! +
            significantBits,
          this.flagOneSize,
        );
        this.output.writeLong(
          xor >> BigInt(trailingZeros),
          significantBits,
        );
        this.bitSize += significantBits + this.flagOneSize;
        this.storedLeadingZeros = 65;
      } else if (leadingZeros === this.storedLeadingZeros) {
        this.output.writeInt(2, 2);
        const significantBits = 64 - leadingZeros;
        this.output.writeLong(xor, significantBits);
        this.bitSize += 2 + significantBits;
      } else {
        this.storedLeadingZeros = leadingZeros;
        const significantBits = 64 - leadingZeros;
        this.output.writeInt(
          24 + LEADING_REPRESENTATION[leadingZeros]!,
          5,
        );
        this.output.writeLong(xor, significantBits);
        this.bitSize += 5 + significantBits;
      }
    }

    this.current = (this.current + 1) % this.previousValues;
    this.storedValues[this.current] = value;
    this.index++;
    this.indices[key] = this.index;
  }
}
