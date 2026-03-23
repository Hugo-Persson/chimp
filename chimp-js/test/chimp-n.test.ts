import { test, expect, describe } from "bun:test";
import { ChimpEncoder } from "../src/chimp-encoder.ts";
import { ChimpNEncoder } from "../src/chimp-n-encoder.ts";
import { ChimpNDecoder } from "../src/chimp-n-decoder.ts";
import { readTimeseriesBlocks } from "./timeseries-reader.ts";

const FIXTURES = [
  "city_temperature.csv.gz",
  "Stocks-Germany-sample.txt.gz",
  "SSD_HDD_benchmarks.csv.gz",
];

const MINIMUM_TOTAL_BLOCKS = 50;

describe("ChimpN (Chimp128) encoder/decoder", () => {
  test("round-trip with simple values", () => {
    const values = [1.0, 2.0, 3.0, 4.0, 5.0, 1.0, 2.0, 3.0];
    const encoder = new ChimpNEncoder(128);
    for (const v of values) encoder.addValue(v);
    encoder.close();

    const decoder = new ChimpNDecoder(encoder.bytes, 128);
    const decoded = decoder.readAll();
    expect(decoded).toEqual(values);
  });

  test("round-trip with all same values", () => {
    const values = Array.from({ length: 100 }, () => 42.0);
    const encoder = new ChimpNEncoder(128);
    for (const v of values) encoder.addValue(v);
    encoder.close();

    const decoder = new ChimpNDecoder(encoder.bytes, 128);
    expect(decoder.readAll()).toEqual(values);
  });

  test("round-trip with zeros", () => {
    const values = [0.0, 0.0, 0.0, 0.0, 0.0];
    const encoder = new ChimpNEncoder(128);
    for (const v of values) encoder.addValue(v);
    encoder.close();

    const decoder = new ChimpNDecoder(encoder.bytes, 128);
    expect(decoder.readAll()).toEqual(values);
  });

  test("round-trip with negative numbers", () => {
    const values = [-1.5, -2.5, -3.5, 1.5, 2.5, -100.0, 0.0];
    const encoder = new ChimpNEncoder(128);
    for (const v of values) encoder.addValue(v);
    encoder.close();

    const decoder = new ChimpNDecoder(encoder.bytes, 128);
    expect(decoder.readAll()).toEqual(values);
  });

  test("round-trip with repeating pattern exploiting history", () => {
    // Values that repeat within 128-window should benefit from history lookup
    const pattern = [10.0, 20.0, 30.0, 40.0, 50.0];
    const values = Array.from({ length: 500 }, (_, i) => pattern[i % pattern.length]!);
    const encoder = new ChimpNEncoder(128);
    for (const v of values) encoder.addValue(v);
    encoder.close();

    const decoder = new ChimpNDecoder(encoder.bytes, 128);
    const decoded = decoder.readAll();
    expect(decoded).toEqual(values);
  });

  test("round-trip with single value", () => {
    const encoder = new ChimpNEncoder(128);
    encoder.addValue(3.14159);
    encoder.close();

    const decoder = new ChimpNDecoder(encoder.bytes, 128);
    expect(decoder.readAll()).toEqual([3.14159]);
  });

  test("ChimpN produces smaller output than Chimp on real-world data", async () => {
    const filepath = `${import.meta.dir}/fixtures/city_temperature.csv.gz`;
    let chimpTotalSize = 0;
    let chimpNTotalSize = 0;
    let blocks = 0;

    for await (const block of readTimeseriesBlocks(filepath, 20)) {
      const chimpEncoder = new ChimpEncoder();
      for (const v of block) chimpEncoder.addValue(v);
      chimpEncoder.close();
      chimpTotalSize += chimpEncoder.size;

      const chimpNEncoder = new ChimpNEncoder(128);
      for (const v of block) chimpNEncoder.addValue(v);
      chimpNEncoder.close();
      chimpNTotalSize += chimpNEncoder.size;

      blocks++;
    }

    expect(blocks).toBe(20);
    expect(chimpNTotalSize).toBeLessThan(chimpTotalSize);
  });

  test("round-trip with large dataset", () => {
    const values = Array.from({ length: 10000 }, (_, i) => Math.sin(i * 0.01));
    const encoder = new ChimpNEncoder(128);
    for (const v of values) encoder.addValue(v);
    encoder.close();

    const decoder = new ChimpNDecoder(encoder.bytes, 128);
    const decoded = decoder.readAll();
    expect(decoded.length).toBe(values.length);
    for (let i = 0; i < values.length; i++) {
      expect(decoded[i]).toBe(values[i]);
    }
  });

  test("round-trip with different previousValues (64)", () => {
    const values = [1.0, 2.0, 3.0, 4.0, 5.0, 1.0, 2.0, 3.0];
    const encoder = new ChimpNEncoder(64);
    for (const v of values) encoder.addValue(v);
    encoder.close();

    const decoder = new ChimpNDecoder(encoder.bytes, 64);
    expect(decoder.readAll()).toEqual(values);
  });

  for (const filename of FIXTURES) {
    test(`round-trip with CSV dataset: ${filename}`, async () => {
      const filepath = `${import.meta.dir}/fixtures/${filename}`;

      for await (const block of readTimeseriesBlocks(filepath, MINIMUM_TOTAL_BLOCKS)) {
        const encoder = new ChimpNEncoder(128);
        for (const value of block) encoder.addValue(value);
        encoder.close();

        const decoder = new ChimpNDecoder(encoder.bytes, 128);
        const decoded = decoder.readAll();

        expect(decoded.length).toBe(block.length);
        for (let i = 0; i < block.length; i++) {
          expect(decoded[i]).toBe(block[i]);
        }
      }
    });
  }
});
