import { bitsToDouble } from "./bit-utils.ts";
import { LEADING_DECODED } from "./leading-zero-tables.ts";
import { InputBitStream } from "./input-bit-stream.ts";

const NAN_LONG = 0x7FF8_0000_0000_0000n;

/** ChimpN (Chimp128) time series decompression decoder with history buffer */
export class ChimpNDecoder {
  private storedLeadingZeros = Number.MAX_SAFE_INTEGER;
  private storedTrailingZeros = 0;
  private storedValue = 0n;
  private readonly storedValues: bigint[];
  private current = 0;
  private first = true;
  private endOfStream = false;
  private readonly input: InputBitStream;
  private readonly previousValues: number;
  private readonly previousValuesLog2: number;
  private readonly initialFill: number;

  constructor(bytes: Uint8Array, previousValues = 128) {
    this.input = new InputBitStream(bytes);
    this.previousValues = previousValues;
    this.previousValuesLog2 = Math.log2(previousValues) | 0;
    this.initialFill = this.previousValuesLog2 + 9;
    this.storedValues = new Array<bigint>(previousValues).fill(0n);
  }

  readValue(): number | null {
    if (this.first) {
      this.first = false;
      this.storedValue = this.input.readLong(64);
      this.storedValues[this.current] = this.storedValue;
      if (this.storedValue === NAN_LONG) {
        this.endOfStream = true;
        return null;
      }
    } else {
      this.nextValue();
    }

    if (this.endOfStream) return null;
    return bitsToDouble(this.storedValue);
  }

  readAll(): number[] {
    const values: number[] = [];
    let value = this.readValue();
    while (value !== null) {
      values.push(value);
      value = this.readValue();
    }
    return values;
  }

  private nextValue(): void {
    const flag = this.input.readInt(2);

    switch (flag) {
      case 3: {
        this.storedLeadingZeros = LEADING_DECODED[this.input.readInt(3)]!;
        const value =
          this.storedValue ^ this.input.readLong(64 - this.storedLeadingZeros);
        if (value === NAN_LONG) {
          this.endOfStream = true;
        } else {
          this.storedValue = value;
          this.current = (this.current + 1) % this.previousValues;
          this.storedValues[this.current] = this.storedValue;
        }
        break;
      }
      case 2: {
        const value =
          this.storedValue ^ this.input.readLong(64 - this.storedLeadingZeros);
        if (value === NAN_LONG) {
          this.endOfStream = true;
        } else {
          this.storedValue = value;
          this.current = (this.current + 1) % this.previousValues;
          this.storedValues[this.current] = this.storedValue;
        }
        break;
      }
      case 1: {
        let fill = this.initialFill;
        const temp = this.input.readInt(fill);
        const index =
          (temp >>> (fill -= this.previousValuesLog2)) &
          ((1 << this.previousValuesLog2) - 1);
        this.storedLeadingZeros =
          LEADING_DECODED[(temp >>> (fill -= 3)) & ((1 << 3) - 1)]!;
        let significantBits =
          (temp >>> (fill -= 6)) & ((1 << 6) - 1);
        this.storedValue = this.storedValues[index]!;
        if (significantBits === 0) significantBits = 64;
        this.storedTrailingZeros =
          64 - significantBits - this.storedLeadingZeros;
        let readValue = this.input.readLong(
          64 - this.storedLeadingZeros - this.storedTrailingZeros,
        );
        readValue <<= BigInt(this.storedTrailingZeros);
        const value = this.storedValue ^ readValue;
        if (value === NAN_LONG) {
          this.endOfStream = true;
        } else {
          this.storedValue = value;
          this.current = (this.current + 1) % this.previousValues;
          this.storedValues[this.current] = this.storedValue;
        }
        break;
      }
      default: {
        // case 0: retrieve value from history
        this.storedValue =
          this.storedValues[
            Number(this.input.readLong(this.previousValuesLog2))
          ]!;
        this.current = (this.current + 1) % this.previousValues;
        this.storedValues[this.current] = this.storedValue;
        break;
      }
    }
  }
}
