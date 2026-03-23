const buf = new ArrayBuffer(8);
const view = new DataView(buf);

/** Converts a double to its 64-bit IEEE 754 representation as an unsigned BigInt */
export const doubleToBits = (value: number): bigint => {
  view.setFloat64(0, value);
  return view.getBigUint64(0);
};

/** Converts a 64-bit IEEE 754 representation back to a double */
export const bitsToDouble = (bits: bigint): number => {
  view.setBigUint64(0, bits);
  return view.getFloat64(0);
};

/** Counts leading zeros in a 64-bit unsigned BigInt */
export const clz64 = (value: bigint): number => {
  const hi = Number((value >> 32n) & 0xFFFF_FFFFn);
  const lo = Number(value & 0xFFFF_FFFFn);
  if (hi !== 0) return Math.clz32(hi);
  return 32 + Math.clz32(lo);
};

/** Counts trailing zeros in a 64-bit unsigned BigInt */
export const ctz64 = (value: bigint): number => {
  if (value === 0n) return 64;
  const lo = Number(value & 0xFFFF_FFFFn);
  if (lo !== 0) return ctz32(lo);
  const hi = Number((value >> 32n) & 0xFFFF_FFFFn);
  return 32 + ctz32(hi);
};

const ctz32 = (value: number): number => {
  if (value === 0) return 32;
  let n = 0;
  if ((value & 0xFFFF) === 0) {
    n += 16;
    value >>>= 16;
  }
  if ((value & 0xFF) === 0) {
    n += 8;
    value >>>= 8;
  }
  if ((value & 0xF) === 0) {
    n += 4;
    value >>>= 4;
  }
  if ((value & 0x3) === 0) {
    n += 2;
    value >>>= 2;
  }
  if ((value & 0x1) === 0) {
    n += 1;
  }
  return n;
};
