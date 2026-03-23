import { test, expect, describe } from "bun:test";
import { OutputBitStream } from "../src/output-bit-stream.ts";
import { InputBitStream } from "../src/input-bit-stream.ts";

describe("OutputBitStream + InputBitStream round-trip", () => {
  test("single bits", () => {
    const out = new OutputBitStream();
    out.writeBit(true);
    out.writeBit(false);
    out.writeBit(true);
    out.writeBit(true);
    out.writeBit(false);
    out.writeBit(false);
    out.writeBit(true);
    out.writeBit(false);
    out.flush();

    const bytes = out.bytes;
    expect(bytes.length).toBe(1);
    expect(bytes[0]).toBe(0b10110010);

    const inp = new InputBitStream(bytes);
    expect(inp.readBit()).toBe(1);
    expect(inp.readBit()).toBe(0);
    expect(inp.readBit()).toBe(1);
    expect(inp.readBit()).toBe(1);
    expect(inp.readBit()).toBe(0);
    expect(inp.readBit()).toBe(0);
    expect(inp.readBit()).toBe(1);
    expect(inp.readBit()).toBe(0);
  });

  test("writeInt / readInt", () => {
    const out = new OutputBitStream();
    out.writeInt(5, 3); // 101
    out.writeInt(0, 2); // 00
    out.writeInt(7, 3); // 111
    out.writeInt(255, 8); // 11111111
    out.writeInt(0, 8); // 00000000
    out.flush();

    const inp = new InputBitStream(out.bytes);
    expect(inp.readInt(3)).toBe(5);
    expect(inp.readInt(2)).toBe(0);
    expect(inp.readInt(3)).toBe(7);
    expect(inp.readInt(8)).toBe(255);
    expect(inp.readInt(8)).toBe(0);
  });

  test("writeLong / readLong with full 64-bit value", () => {
    const out = new OutputBitStream();
    const value = 0xDEAD_BEEF_CAFE_BABEn;
    out.writeLong(value, 64);
    out.flush();

    const inp = new InputBitStream(out.bytes);
    expect(inp.readLong(64)).toBe(value);
  });

  test("writeLong with partial bits", () => {
    const out = new OutputBitStream();
    out.writeLong(0xABn, 8);
    out.writeLong(0xCDEFn, 16);
    out.flush();

    const inp = new InputBitStream(out.bytes);
    expect(inp.readLong(8)).toBe(0xABn);
    expect(inp.readLong(16)).toBe(0xCDEFn);
  });

  test("mixed writeInt and writeLong", () => {
    const out = new OutputBitStream();
    out.writeInt(3, 2);
    out.writeLong(0x1234_5678_9ABC_DEF0n, 64);
    out.writeInt(5, 4);
    out.flush();

    const inp = new InputBitStream(out.bytes);
    expect(inp.readInt(2)).toBe(3);
    expect(inp.readLong(64)).toBe(0x1234_5678_9ABC_DEF0n);
    expect(inp.readInt(4)).toBe(5);
  });

  test("byte boundary alignment", () => {
    const out = new OutputBitStream();
    out.writeBit(true);
    out.writeBit(true);
    out.writeBit(true);
    out.flush();

    const bytes = out.bytes;
    expect(bytes.length).toBe(1);
    // 111 followed by 5 zero-pad bits = 11100000 = 0xE0
    expect(bytes[0]).toBe(0xE0);
  });
});
