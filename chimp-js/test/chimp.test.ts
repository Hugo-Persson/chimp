import { test, expect, describe } from "bun:test";
import { ChimpEncoder } from "../src/chimp-encoder.ts";
import { ChimpDecoder } from "../src/chimp-decoder.ts";
import { readTimeseriesBlocks } from "./timeseries-reader.ts";

const FIXTURES = [
  "city_temperature.csv.gz",
  "Stocks-Germany-sample.txt.gz",
  "SSD_HDD_benchmarks.csv.gz",
];

const MINIMUM_TOTAL_BLOCKS = 50;

describe("Chimp encoder/decoder", () => {
  test("round-trip with simple values", () => {
    const values = [1.0, 2.0, 3.0, 4.0, 5.0, 1.0, 2.0, 3.0];
    const encoder = new ChimpEncoder();
    for (const v of values) encoder.addValue(v);
    encoder.close();

    const decoder = new ChimpDecoder(encoder.bytes);
    const decoded = decoder.readAll();
    expect(decoded).toEqual(values);
  });

  test("round-trip with all same values", () => {
    const values = Array.from({ length: 100 }, () => 42.0);
    const encoder = new ChimpEncoder();
    for (const v of values) encoder.addValue(v);
    encoder.close();

    const decoder = new ChimpDecoder(encoder.bytes);
    const decoded = decoder.readAll();
    expect(decoded).toEqual(values);
  });

  test("round-trip with zeros", () => {
    const values = [0.0, 0.0, 0.0, 0.0, 0.0];
    const encoder = new ChimpEncoder();
    for (const v of values) encoder.addValue(v);
    encoder.close();

    const decoder = new ChimpDecoder(encoder.bytes);
    expect(decoder.readAll()).toEqual(values);
  });

  test("round-trip with negative numbers", () => {
    const values = [-1.5, -2.5, -3.5, 1.5, 2.5, -100.0, 0.0];
    const encoder = new ChimpEncoder();
    for (const v of values) encoder.addValue(v);
    encoder.close();

    const decoder = new ChimpDecoder(encoder.bytes);
    expect(decoder.readAll()).toEqual(values);
  });

  test("round-trip with infinity", () => {
    const values = [1.0, Infinity, -Infinity, 0.0, 42.0];
    const encoder = new ChimpEncoder();
    for (const v of values) encoder.addValue(v);
    encoder.close();

    const decoder = new ChimpDecoder(encoder.bytes);
    expect(decoder.readAll()).toEqual(values);
  });

  test("round-trip with single value", () => {
    const encoder = new ChimpEncoder();
    encoder.addValue(3.14159);
    encoder.close();

    const decoder = new ChimpDecoder(encoder.bytes);
    expect(decoder.readAll()).toEqual([3.14159]);
  });

  test("round-trip with large dataset", () => {
    const values = Array.from({ length: 10000 }, (_, i) => Math.sin(i * 0.01));
    const encoder = new ChimpEncoder();
    for (const v of values) encoder.addValue(v);
    encoder.close();

    const decoder = new ChimpDecoder(encoder.bytes);
    const decoded = decoder.readAll();
    expect(decoded.length).toBe(values.length);
    for (let i = 0; i < values.length; i++) {
      expect(decoded[i]).toBe(values[i]);
    }
  });

  for (const filename of FIXTURES) {
    test(`round-trip with CSV dataset: ${filename}`, async () => {
      const filepath = `${import.meta.dir}/fixtures/${filename}`;

      for await (const block of readTimeseriesBlocks(filepath, MINIMUM_TOTAL_BLOCKS)) {
        const encoder = new ChimpEncoder();
        for (const value of block) encoder.addValue(value);
        encoder.close();

        const decoder = new ChimpDecoder(encoder.bytes);
        const decoded = decoder.readAll();

        expect(decoded.length).toBe(block.length);
        for (let i = 0; i < block.length; i++) {
          expect(decoded[i]).toBe(block[i]);
        }
      }
    });
  }
});
