// Rohingya Phonetic Keyboard: typing engine.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
// The rules run in the Rust engine (rsk-core, static library RskCore). This file holds the letter classes used
// by the keys and a thin, bounds-checked bridge to the engine. No file, no network, no storage of typed text.
import Foundation
import RskCore

typealias U = UInt32

enum RK {
    static let carrier: U = 0x10D00, sakin: U = 0x10D22, nakhonNa: U = 0x10D23
    static let harBhai: U = 0x10D24, tela: U = 0x10D25, taana: U = 0x10D26, thossi: U = 0x10D27
    static let fullStop: U = 0x06D4, comma: U = 0x060C, semicolon: U = 0x061B, question: U = 0x061F

    @inline(__always) static func isConsonant(_ c: U) -> Bool { c >= 0x10D00 && c <= 0x10D1B }
    @inline(__always) static func isVowel(_ c: U) -> Bool { c >= 0x10D1D && c <= 0x10D21 }
    @inline(__always) static func isTone(_ c: U) -> Bool { c == harBhai || c == tela || c == taana }
    @inline(__always) static func isCombining(_ c: U) -> Bool { isTone(c) || c == thossi }
    @inline(__always) static func isScriptLetter(_ c: U) -> Bool { c >= 0x10D00 && c <= 0x10D27 }
    @inline(__always) static func isScript(_ c: U) -> Bool { c >= 0x10D00 && c <= 0x10D39 }

    /// Permanent rule: these 15 consonants take Sakin at the end of a word.
    static let sakinSet: Set<U> = [0x10D01, 0x10D02, 0x10D03, 0x10D04, 0x10D07, 0x10D08, 0x10D09, 0x10D0A,
                                   0x10D0F, 0x10D10, 0x10D12, 0x10D13, 0x10D16, 0x10D17, 0x10D19]
    static func takesSakin(_ c: U) -> Bool { sakinSet.contains(c) }

    static func isSeparator(_ c: U) -> Bool {
        switch c {
        case 0x20, 0x0A, comma, question, fullStop, semicolon, 0x2E, 0x21, 0x3F, 0x3A, 0x2C: return true
        default: return false
        }
    }

    static let names: [U: String] = [
        0x10D00: "Aa", 0x10D01: "Ba", 0x10D02: "Pa", 0x10D03: "Tha", 0x10D04: "Ta", 0x10D05: "Ja", 0x10D06: "Cha",
        0x10D07: "Ha", 0x10D08: "Kha", 0x10D09: "Fa", 0x10D0A: "Dha", 0x10D0B: "Da", 0x10D0C: "Ra", 0x10D0D: "Rda",
        0x10D0E: "Za", 0x10D0F: "Sa", 0x10D10: "Sha", 0x10D11: "Ka", 0x10D12: "Ga", 0x10D13: "La", 0x10D14: "Ma",
        0x10D15: "Na", 0x10D16: "Wa", 0x10D17: "Kinna Wa", 0x10D18: "Ya", 0x10D19: "Kinna Ya", 0x10D1A: "Nga",
        0x10D1B: "Nya", 0x10D1D: "A", 0x10D1E: "I", 0x10D1F: "U", 0x10D20: "E", 0x10D21: "O", 0x10D22: "Sakin",
        0x10D23: "Nakhon Na", 0x10D24: "Har Bhai", 0x10D25: "Tela", 0x10D26: "Taana", 0x10D27: "Thossi"]
}

struct Edit: Equatable {
    var delete = 0
    var insert: [U] = []
    var blocked: String? = nil
    var sakinAdded = false
}

/// Bridge to the Rust engine. The text before the cursor is passed as UTF-32 values; only its end is needed.
enum Engine {
    static func scalars(_ s: String) -> [U] { s.unicodeScalars.map { $0.value } }
    static func string(_ a: [U]) -> String {
        var s = String.UnicodeScalarView()
        for v in a { if let u = Unicode.Scalar(v) { s.append(u) } }
        return String(s)
    }
    private static func tail(_ a: [U]) -> [U] { a.count > 512 ? Array(a.suffix(512)) : a }

    static func put(_ before: [U], _ input: [U], plain: Bool) -> Edit {
        let b = tail(before)
        var ins = [U](repeating: 0, count: 64), msg = [UInt8](repeating: 0, count: 160)
        let r = b.withUnsafeBufferPointer { bp in input.withUnsafeBufferPointer { ip in
            ins.withUnsafeMutableBufferPointer { op in msg.withUnsafeMutableBufferPointer { mp in
                rsk_put(bp.baseAddress, bp.count, ip.baseAddress, ip.count, plain ? 1 : 0, op.baseAddress, op.count, mp.baseAddress, mp.count)
            } } } }
        // SECURITY: never trust a length from the native side further than the buffer it was given
        // (a wrong length would otherwise stop the keyboard with an out-of-range crash).
        let ml = min(Int(r.message_len), msg.count), il = min(Int(r.insert_len), ins.count)
        let m = ml > 0 ? String(decoding: msg[0..<ml], as: UTF8.self) : nil
        return Edit(delete: min(Int(r.delete_count), b.count), insert: Array(ins[0..<il]), blocked: m, sakinAdded: r.sakin_added != 0)
    }
    /// Result of a sum such as 4+5= at the end of the text, or nil.
    static func calc(_ a: [U]) -> [U]? {
        guard a.last == 0x3D || (a.count > 1 && a.last == 0x20 && a[a.count - 2] == 0x3D) else { return nil }
        let b = tail(a)
        var out = [U](repeating: 0, count: 64)
        let n = b.withUnsafeBufferPointer { bp in out.withUnsafeMutableBufferPointer { op in rsk_calc(bp.baseAddress, bp.count, op.baseAddress, op.count) } }
        return n > 0 ? Array(out[0..<min(n, out.count)]) : nil
    }
    static func deleteLen(_ a: [U]) -> Int { let b = tail(a); return b.withUnsafeBufferPointer { Int(rsk_delete_len($0.baseAddress, $0.count)) } }
    static func stepBack(_ a: [U]) -> Int { let b = tail(a); return b.withUnsafeBufferPointer { Int(rsk_step_back($0.baseAddress, $0.count)) } }
    static func stepForward(_ a: [U]) -> Int {
        let b = a.count > 512 ? Array(a.prefix(512)) : a
        return b.withUnsafeBufferPointer { Int(rsk_step_forward($0.baseAddress, $0.count)) }
    }
}

/// Word suggestions from the word list built into the engine. Matching ignores marks.
final class Suggester {
    init() { _ = rsk_prepare() }
    static func currentWord(_ before: [U]) -> [U] {
        var i = before.count
        while i > 0 && RK.isScriptLetter(before[i - 1]) { i -= 1 }
        return Array(before[i...])
    }
    func suggest(_ before: [U], max: Int) -> [[U]] {
        let b = before.count > 512 ? Array(before.suffix(512)) : before
        var out = [U](repeating: 0, count: 512), lens = [UInt32](repeating: 0, count: 8)
        let n = b.withUnsafeBufferPointer { bp in out.withUnsafeMutableBufferPointer { op in lens.withUnsafeMutableBufferPointer { lp in
            rsk_suggest(bp.baseAddress, bp.count, min(max, 8), op.baseAddress, op.count, lp.baseAddress, lp.count) } } }
        var res: [[U]] = [], at = 0
        // SECURITY: clamp every count and length to the buffers (see put).
        for k in 0..<min(Int(n), lens.count) {
            let l = Int(lens[k]); guard l >= 0, at + l <= out.count else { break }
            res.append(Array(out[at..<(at + l)])); at += l
        }
        return res
    }
}
