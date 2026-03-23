# Chimp

A Swift implementation of the [Chimp](https://www.vldb.org/pvldb/vol15/p3058-liakos.pdf) lossless time series compression algorithm, distributed as a Swift Package.

Chimp compresses sequences of numeric values by XOR-ing consecutive entries and encoding the differences compactly using leading and trailing zero tracking. It works well on time series data where consecutive values tend to be similar.

Two algorithm variants are provided:

- **Chimp** — XORs each value against the immediately previous value.
- **Chimp128** — Maintains a sliding window of 128 previous values and uses a hash-based index to find the best matching reference. This typically achieves better compression on data with repeating patterns or periodic signals.

Both variants support `[UInt16]` and `[Float]` inputs.

## Installation

Add the package to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/your-org/chimp-swift.git", from: "1.0.0"),
]
```

Then add `"Chimp"` to your target's dependencies:

```swift
.target(
    name: "MyApp",
    dependencies: ["Chimp"]
),
```

## Usage

```swift
import Chimp

// Compress UInt16 sensor readings
let readings: [UInt16] = [1024, 1025, 1023, 1026, 1024, 1025]

let compressed = chimpEncode(readings)
print("Compressed \(readings.count * 2) bytes → \(compressed.count) bytes")

// Or use Chimp128 for data with repeating patterns
let compressed128 = chimpEncode128(readings)

// Compress Float temperature measurements
let temperatures: [Float] = [20.1, 20.3, 20.2, 20.4, 20.3, 20.5]

let compressedTemps = chimpEncode(temperatures)
let compressedTemps128 = chimpEncode128(temperatures)
```

## Output format

The compressed `Data` has the following layout:

| Offset | Size | Description |
|--------|------|-------------|
| 0 | 4 bytes | Value count (UInt32, big-endian) |
| 4 | variable | Chimp-encoded bitstream, byte-aligned |

## When to use Chimp vs Chimp128

| Scenario | Recommended |
|----------|-------------|
| Slowly changing values (e.g. temperature) | `chimpEncode` |
| Periodic or repeating patterns | `chimpEncode128` |
| Unknown data characteristics | Try both, compare sizes |

## License

See [LICENCE.md](LICENCE.md).
