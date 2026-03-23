import { gunzipSync } from "bun";

const BLOCK_SIZE = 1000;
const DELIMITER = ",";
const VALUE_POSITION = 2;

/** Parses all double values from a gzipped CSV file */
export const parseTimeseriesFile = async (
  filepath: string,
): Promise<number[]> => {
  const compressed = await Bun.file(filepath).arrayBuffer();
  const decompressed = gunzipSync(new Uint8Array(compressed));
  const text = new TextDecoder().decode(decompressed);
  const lines = text.split("\n");
  const values: number[] = [];

  for (const line of lines) {
    const parts = line.split(DELIMITER);
    const raw = parts[VALUE_POSITION];
    if (raw === undefined) continue;
    const value = parseFloat(raw);
    if (Number.isNaN(value)) continue;
    values.push(value);
  }

  return values;
};

/** Yields blocks of values, looping the dataset until minBlocks is reached */
export async function* readTimeseriesBlocks(
  filepath: string,
  minBlocks: number,
  blockSize = BLOCK_SIZE,
): AsyncGenerator<number[]> {
  const allValues = await parseTimeseriesFile(filepath);
  let yielded = 0;
  let offset = 0;

  while (yielded < minBlocks) {
    const block: number[] = [];
    for (let i = 0; i < blockSize; i++) {
      block.push(allValues[offset % allValues.length]!);
      offset++;
    }
    yield block;
    yielded++;
  }
}
