import { bitsToDouble } from "./bit-utils.ts";
import { LEADING_DECODED } from "./leading-zero-tables.ts";
import { InputBitStream } from "./input-bit-stream.ts";

const NAN_LONG = 0x7FF8_0000_0000_0000n;

/** Chimp time series decompression decoder for 64-bit doubles */
export class ChimpDecoder {
  private storedLeadingZeros = Number.MAX_SAFE_INTEGER;
  private storedTrailingZeros = 0;
  private storedValue = 0n;
  private first = true;
  private endOfStream = false;
  private readonly input: InputBitStream;

  constructor(bytes: Uint8Array) {
    this.input = new InputBitStream(bytes);
  }

  readValue(): number | null {
    if (this.first) {
      this.first = false;
      this.storedValue = this.input.readLong(64);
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
        }
        break;
      }
      case 1: {
        this.storedLeadingZeros = LEADING_DECODED[this.input.readInt(3)]!;
        let significantBits = this.input.readInt(6);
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
        }
        break;
      }
      default:
        // case 0: same value as before
        break;
    }
  }
}
