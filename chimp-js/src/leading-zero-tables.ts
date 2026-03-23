/** Maps a leading-zero count (0-63) to a 3-bit representation code (0-7) */
export const LEADING_REPRESENTATION = [
  0, 0, 0, 0, 0, 0, 0, 0,
  1, 1, 1, 1, 2, 2, 2, 2,
  3, 3, 4, 4, 5, 5, 6, 6,
  7, 7, 7, 7, 7, 7, 7, 7,
  7, 7, 7, 7, 7, 7, 7, 7,
  7, 7, 7, 7, 7, 7, 7, 7,
  7, 7, 7, 7, 7, 7, 7, 7,
  7, 7, 7, 7, 7, 7, 7, 7,
] as const;

/** Rounds a leading-zero count (0-63) to the nearest bucket */
export const LEADING_ROUND = [
  0, 0, 0, 0, 0, 0, 0, 0,
  8, 8, 8, 8, 12, 12, 12, 12,
  16, 16, 18, 18, 20, 20, 22, 22,
  24, 24, 24, 24, 24, 24, 24, 24,
  24, 24, 24, 24, 24, 24, 24, 24,
  24, 24, 24, 24, 24, 24, 24, 24,
  24, 24, 24, 24, 24, 24, 24, 24,
  24, 24, 24, 24, 24, 24, 24, 24,
] as const;

/** Decodes a 3-bit code back to a leading-zero count */
export const LEADING_DECODED = [0, 8, 12, 16, 18, 20, 22, 24] as const;
