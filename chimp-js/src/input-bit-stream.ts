/**
 * Big-endian bit-level input stream.
 * Minimal port of DSI Utils InputBitStream — only the methods used by Chimp.
 */
export class InputBitStream {
  private readonly buffer: Uint8Array;
  private pos = 0;
  private current = 0;
  private fill = 0;

  constructor(bytes: Uint8Array) {
    this.buffer = bytes;
  }

  private read(): number {
    return this.buffer[this.pos++]!;
  }

  private refill(): number {
    this.current = (this.current << 8) | this.read();
    this.fill += 8;
    this.current = (this.current << 8) | this.read();
    this.fill += 8;
    return this.fill;
  }

  private readFromCurrent(len: number): number {
    if (this.fill === 0) {
      this.current = this.read();
      this.fill = 8;
    }
    return (this.current >>> (this.fill -= len)) & ((1 << len) - 1);
  }

  readBit(): number {
    return this.readFromCurrent(1);
  }

  /** Reads `count` bits into a number (max 32 bits) */
  readInt(count: number): number {
    if (this.fill < 16) this.refill();
    if (count <= this.fill) return this.readFromCurrent(count);

    count -= this.fill;
    let x = this.readFromCurrent(this.fill);

    let i = count >> 3;
    while (i-- !== 0) x = (x << 8) | this.read();

    count &= 7;
    return (x << count) | this.readFromCurrent(count);
  }

  /** Reads `count` bits into a bigint (up to 64 bits) */
  readLong(count: number): bigint {
    if (this.fill < 16) this.refill();
    if (count <= this.fill) return BigInt(this.readFromCurrent(count));

    count -= this.fill;
    let x = BigInt(this.readFromCurrent(this.fill));

    let i = count >> 3;
    while (i-- !== 0) x = (x << 8n) | BigInt(this.read());

    count &= 7;
    return (x << BigInt(count)) | BigInt(this.readFromCurrent(count));
  }
}
