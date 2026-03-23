import Foundation

// MARK: - UInt16 encoding

/// Compresses a sequence of 16-bit unsigned integers using the Chimp algorithm.
///
/// Chimp is a lossless XOR-based compression algorithm designed for time series data.
/// It exploits similarity between consecutive values by encoding the XOR difference
/// compactly using leading and trailing zero tracking.
///
/// This variant XORs each value against the immediately previous value.
/// For data with repeating patterns, consider ``chimpEncode128(_:)-6k4cq`` which
/// searches a window of 128 previous values for a better match.
///
/// - Parameter values: The values to compress.
/// - Returns: The compressed data. The format is a 4-byte big-endian count header
///   followed by the Chimp-encoded bitstream.
public func chimpEncode(_ values: [UInt16]) -> Data {
    let header = makeHeader(count: values.count)
    guard !values.isEmpty else { return header }

    var compressor = Chimp16Compressor(capacity: values.count * 4 + 16)
    for value in values {
        compressor.addValue(value)
    }
    compressor.close()

    return header + compressor.toData()
}

/// Compresses a sequence of 16-bit unsigned integers using the Chimp128 algorithm.
///
/// This variant maintains a sliding window of 128 previous values and uses a
/// hash-based index to find the best matching reference value for XOR compression.
/// This can significantly improve compression when the data contains repeating
/// patterns or periodic signals.
///
/// - Parameter values: The values to compress.
/// - Returns: The compressed data. The format is a 4-byte big-endian count header
///   followed by the ChimpN-encoded bitstream.
public func chimpEncode128(_ values: [UInt16]) -> Data {
    let header = makeHeader(count: values.count)
    guard !values.isEmpty else { return header }

    var compressor = ChimpN16Compressor(previousValues: 128, capacity: values.count * 4 + 16)
    for value in values {
        compressor.addValue(value)
    }
    compressor.close()

    return header + compressor.toData()
}

// MARK: - Float encoding

/// Compresses a sequence of single-precision floats using the Chimp algorithm.
///
/// Each float is converted to its IEEE 754 bit pattern (``Float/bitPattern``)
/// and compressed as a 32-bit integer. The compression is lossless — the exact
/// bit patterns are preserved, including signed zeros and NaNs.
///
/// This variant XORs each value against the immediately previous value.
/// For data with repeating patterns, consider ``chimpEncode128(_:)-3xsxe`` which
/// searches a window of 128 previous values for a better match.
///
/// - Parameter values: The float values to compress.
/// - Returns: The compressed data. The format is a 4-byte big-endian count header
///   followed by the Chimp-encoded bitstream.
public func chimpEncode(_ values: [Float]) -> Data {
    let header = makeHeader(count: values.count)
    guard !values.isEmpty else { return header }

    var compressor = Chimp32Compressor(capacity: values.count * 6 + 16)
    for value in values {
        compressor.addValue(value.bitPattern)
    }
    compressor.close()

    return header + compressor.toData()
}

/// Compresses a sequence of single-precision floats using the Chimp128 algorithm.
///
/// Each float is converted to its IEEE 754 bit pattern and compressed as a 32-bit
/// integer. This variant maintains a sliding window of 128 previous values and uses
/// a hash-based index to find the best matching reference value for XOR compression.
///
/// - Parameter values: The float values to compress.
/// - Returns: The compressed data. The format is a 4-byte big-endian count header
///   followed by the ChimpN-encoded bitstream.
public func chimpEncode128(_ values: [Float]) -> Data {
    let header = makeHeader(count: values.count)
    guard !values.isEmpty else { return header }

    var compressor = ChimpN32Compressor(previousValues: 128, capacity: values.count * 6 + 16)
    for value in values {
        compressor.addValue(value.bitPattern)
    }
    compressor.close()

    return header + compressor.toData()
}

// MARK: - UInt64 encoding

/// Compresses a sequence of 64-bit unsigned integers using the Chimp algorithm.
///
/// This variant XORs each value against the immediately previous value.
/// For data with repeating patterns, consider ``chimpEncode128(_:)-8xk2f`` which
/// searches a window of 128 previous values for a better match.
///
/// - Parameter values: The values to compress.
/// - Returns: The compressed data. The format is a 4-byte big-endian count header
///   followed by the Chimp-encoded bitstream.
public func chimpEncode(_ values: [UInt64]) -> Data {
    let header = makeHeader(count: values.count)
    guard !values.isEmpty else { return header }

    var compressor = Chimp64Compressor(capacity: values.count * 10 + 16)
    for value in values {
        compressor.addValue(value)
    }
    compressor.close()

    return header + compressor.toData()
}

/// Compresses a sequence of 64-bit unsigned integers using the Chimp128 algorithm.
///
/// This variant maintains a sliding window of 128 previous values and uses a
/// hash-based index to find the best matching reference value for XOR compression.
/// This can significantly improve compression when the data contains repeating
/// patterns or periodic signals.
///
/// - Parameter values: The values to compress.
/// - Returns: The compressed data. The format is a 4-byte big-endian count header
///   followed by the ChimpN-encoded bitstream.
public func chimpEncode128(_ values: [UInt64]) -> Data {
    let header = makeHeader(count: values.count)
    guard !values.isEmpty else { return header }

    var compressor = ChimpN64Compressor(previousValues: 128, capacity: values.count * 10 + 16)
    for value in values {
        compressor.addValue(value)
    }
    compressor.close()

    return header + compressor.toData()
}

// MARK: - Double encoding

/// Compresses a sequence of double-precision floats using the Chimp algorithm.
///
/// Each double is converted to its IEEE 754 bit pattern (``Double/bitPattern``)
/// and compressed as a 64-bit integer. The compression is lossless — the exact
/// bit patterns are preserved, including signed zeros and NaNs.
///
/// - Parameter values: The double values to compress.
/// - Returns: The compressed data. The format is a 4-byte big-endian count header
///   followed by the Chimp-encoded bitstream.
public func chimpEncode(_ values: [Double]) -> Data {
    let header = makeHeader(count: values.count)
    guard !values.isEmpty else { return header }

    var compressor = Chimp64Compressor(capacity: values.count * 10 + 16)
    for value in values {
        compressor.addValue(value.bitPattern)
    }
    compressor.close()

    return header + compressor.toData()
}

/// Compresses a sequence of double-precision floats using the Chimp128 algorithm.
///
/// Each double is converted to its IEEE 754 bit pattern and compressed as a 64-bit
/// integer. This variant maintains a sliding window of 128 previous values and uses
/// a hash-based index to find the best matching reference value for XOR compression.
///
/// - Parameter values: The double values to compress.
/// - Returns: The compressed data. The format is a 4-byte big-endian count header
///   followed by the ChimpN-encoded bitstream.
public func chimpEncode128(_ values: [Double]) -> Data {
    let header = makeHeader(count: values.count)
    guard !values.isEmpty else { return header }

    var compressor = ChimpN64Compressor(previousValues: 128, capacity: values.count * 10 + 16)
    for value in values {
        compressor.addValue(value.bitPattern)
    }
    compressor.close()

    return header + compressor.toData()
}

// MARK: - Private helpers

private func makeHeader(count: Int) -> Data {
    let c = UInt32(count)
    return Data([
        UInt8((c >> 24) & 0xFF),
        UInt8((c >> 16) & 0xFF),
        UInt8((c >> 8) & 0xFF),
        UInt8(c & 0xFF),
    ])
}
