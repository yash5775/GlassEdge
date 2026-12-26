/// Messages of DDC/CI, the protocol monitors use to accept settings over the display cable.
public enum DDC {
    public static let brightness: UInt8 = 0x10
    /// The monitor's address on the I²C bus.
    public static let chip: UInt32 = 0x37
    /// The address messages are sent from. It leads every message, so it is passed separately.
    public static let host: UInt32 = 0x51
    public static let replyLength = 11

    public static func set(_ code: UInt8, to value: UInt16) -> [UInt8] {
        let body: [UInt8] = [0x84, 0x03, code, UInt8(value >> 8), UInt8(value & 0xFF)]
        return body + [checksum(body, seed: 0x6E ^ 0x51)]
    }

    public static func get(_ code: UInt8) -> [UInt8] {
        let body: [UInt8] = [0x82, 0x01, code]
        // Requests leave the host address out of the checksum on Apple silicon.
        return body + [checksum(body, seed: 0x6E)]
    }

    /// Reads the answer to `get`. Returns `nil` for a damaged or unrelated reply.
    public static func value(in reply: [UInt8], for code: UInt8) -> (current: UInt16, maximum: UInt16)? {
        guard reply.count >= replyLength, reply[2] == 0x02, reply[3] == 0, reply[4] == code,
              checksum(Array(reply[0..<10]), seed: 0x50) == reply[10]
        else { return nil }
        let maximum = UInt16(reply[6]) << 8 | UInt16(reply[7])
        let current = UInt16(reply[8]) << 8 | UInt16(reply[9])
        return maximum > 0 ? (min(current, maximum), maximum) : nil
    }

    private static func checksum(_ bytes: [UInt8], seed: UInt8) -> UInt8 {
        bytes.reduce(seed, ^)
    }
}
