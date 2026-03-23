/**
 * Big-endian bit-level output stream.
 * Minimal port of DSI Utils OutputBitStream — only the methods used by Chimp.
 */
export class OutputBitStream {
  private readonly buf: number[] = [];
  private current = 0;
  private free = 8;

  private writeInCurrent(b: number, len: number): void {
    this.current |= (b & ((1 << len) - 1)) << (this.free -= len);
    if (this.free === 0) {
      this.buf.push(this.current);
      this.free = 8;
      this.current = 0;
    }
  }

  writeBit(bit: boolean): void {
    this.writeInCurrent(bit ? 1 : 0, 1);
  }

  /** Writes the lower `count` bits of `x` (most significant bit first). Max ~30 bits. */
  writeInt(x: number, count: number): void {
    if (count <= this.free) {
      this.writeInCurrent(x, count);
      return;
    }

    let i = count - this.free;
    const queue = i & 7;

    if (this.free !== 0) this.writeInCurrent(x >>> i, this.free);

    if (queue !== 0) {
      i -= queue;
      this.writeInCurrent(x, queue);
      x >>>= queue;
    }

    if (i === 32) this.buf.push((x >>> 24) & 0xFF);
    if (i > 23) this.buf.push((x >>> 16) & 0xFF);
    if (i > 15) this.buf.push((x >>> 8) & 0xFF);
    if (i > 7) this.buf.push(x & 0xFF);
  }

  /** Writes the lower `count` bits of `x` (most significant bit first). Up to 64 bits. */
  writeLong(x: bigint, count: number): void {
    if (count <= this.free) {
      this.writeInCurrent(Number(x & BigInt((1 << count) - 1)), count);
      return;
    }

    let i = count - this.free;
    const queue = i & 7;

    if (this.free !== 0) {
      this.writeInCurrent(Number((x >> BigInt(i)) & 0xFFn), this.free);
    }

    if (queue !== 0) {
      i -= queue;
      this.writeInCurrent(Number(x & 0xFFn), queue);
      x >>= BigInt(queue);
    }

    if (i === 64) this.buf.push(Number((x >> 56n) & 0xFFn));
    if (i > 55) this.buf.push(Number((x >> 48n) & 0xFFn));
    if (i > 47) this.buf.push(Number((x >> 40n) & 0xFFn));
    if (i > 39) this.buf.push(Number((x >> 32n) & 0xFFn));
    if (i > 31) this.buf.push(Number((x >> 24n) & 0xFFn));
    if (i > 23) this.buf.push(Number((x >> 16n) & 0xFFn));
    if (i > 15) this.buf.push(Number((x >> 8n) & 0xFFn));
    if (i > 7) this.buf.push(Number(x & 0xFFn));
  }

  flush(): void {
    if (this.free !== 8) {
      this.writeInCurrent(0, this.free);
    }
  }

  get bytes(): Uint8Array {
    return new Uint8Array(this.buf);
  }
}
