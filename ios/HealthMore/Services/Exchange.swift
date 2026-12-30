import CommonCrypto
import CryptoKit
import Foundation

/// Stable semantic keys shared with Android; never persist an SF Symbol name.
enum CustomIconKey {
  static let keys=["default","heart","drop","flask","pills","leaf","bolt","moon","sun","figure","scale","lungs","brain","fork","water","thermometer","clock","star"]
  static let csvPrefix="healthmore-icon:"
  static func normalized(_ token:String?)->String? {
    guard let token,token != "default",keys.contains(token) else{return nil}
    return token
  }
  static func csvToken(_ note:String)->String? {
    guard note.hasPrefix(csvPrefix) else{return nil}
    return normalized(String(note.dropFirst(csvPrefix.count)))
  }
}
enum ExchangeError: Error { case invalid, password, conflict, size }
enum FileKind: String, CaseIterable {
  case healthmore, json, csv, md
}

struct Archive: Codable, Equatable, Sendable {
  struct Definition: Codable, Equatable, Sendable {
    let id, title, unit: String
    var icon: String? = nil
  }
  struct Sample: Codable, Equatable, Sendable {
    let id, metric: String
    let raw: Double
    let unit: String
    let value: Double
    let base: String
    let time: Int64
    let note: String
    var mealContext: String? = nil
    var secondary: Double? = nil
  }
  struct Preferences: Codable, Equatable, Sendable {
    let pins: [String]
    let recent: Bool
    let units: [String: String]
    var reportPresets:[ReportPresetArchive]? = nil
  }
  struct ReportPresetArchive:Codable,Equatable,Sendable {
    let name:String
    let config:Config
    struct Config: Codable,Equatable,Sendable {
      let format,range,scope:String
      let ids:[String]
      let from,to:String
      let includeSystem,notes:Bool
      let language,units,template:String
      let aiPrompt,wide:Bool
      var local:Bool?=nil
      var prompt:String?=nil
      var statistics:Bool?=nil
      var trend:Bool?=nil
      var dark:Bool?=nil
      var square:Bool?=nil
      var compact:Bool?=nil
      var retain:Bool?=nil
      var paper:String?=nil
      var wideInterval:String?=nil
    }
    func valid()->Bool {
      !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && name.count<=200 &&
      ["pdf","md","csv","xlsx","json","png"].contains(config.format) &&
      ["today","week","month","threeMonths","sixMonths","year","thisMonth","thisYear","all","custom"].contains(config.range) &&
      ["all","pins","manual","categories"].contains(config.scope) && config.ids.count<=2000 && (config.prompt?.count ?? 0)<=20000 &&
      config.from.count==10 && config.to.count==10 && ["","zh-Hans","zh-Hant","en","ja","ko","de","fr","es","it"].contains(config.language) &&
      ["original","display","canonical"].contains(config.units) && ["medical","yearly","comparison"].contains(config.template)
    }
  }
  var version = 1
  var custom: [Definition]
  var records: [Sample]
  var settings: Preferences?
  static let limit = 64 * 1024 * 1024
  static let magic = Data("HSET1".utf8)
  static let header = [
    "type", "id", "metric", "name", "raw", "unit", "value", "base", "timeUTC", "note",
  ]
  static let sensitive = CharacterSet(charactersIn: "'=+-@\t\r\n")
  static func safe(_ text: String) -> String {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.unicodeScalars.first.map { sensitive.contains($0) } == true
      || text.hasPrefix("'") ? "'" + text : text
  }
  static func iso() -> ISO8601DateFormatter {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return f
  }
  func encode(_ format: FileKind, password: String = "", names: [String: String] = [:]) throws
    -> Data
  {
    guard version == 1 else { throw ExchangeError.invalid }
    var result: Data
    switch format {
    case .healthmore, .json:
      result = try JSONEncoder().encode(self)
      if format == .healthmore {
        guard password.count >= 8 else { throw ExchangeError.password }
        var rng = SystemRandomNumberGenerator()
        let salt = Data((0..<16).map { _ in UInt8.random(in: 0...255, using: &rng) })
        let box = try AES.GCM.seal(result, using: Self.key(password, salt))
        guard let combined = box.combined else { throw ExchangeError.invalid }
        result = Self.magic + salt + combined
      }
    case .csv, .md:
      let clock = Self.iso()
      let paired = records.contains { $0.secondary != nil }
      let contextual = paired || records.contains { $0.mealContext != nil }
      var lines = [Self.header + (contextual ? ["mealContext"] : []) + (paired ? ["secondary"] : [])]
      for m in custom { lines.append(["metric", m.id, "", m.title, "", m.unit, "", "", "", CustomIconKey.normalized(m.icon).map{CustomIconKey.csvPrefix+$0} ?? ""] + (contextual ? [""] : []) + (paired ? [""] : [])) }
      for r in records {
        let date = clock.string(from: Date(timeIntervalSince1970: Double(r.time) / 1000))
        lines.append([
          "reading", r.id, r.metric, names[r.metric] ?? r.metric, String(r.raw), r.unit,
          String(r.value), r.base, date, r.note,
        ] + (contextual ? [r.mealContext ?? ""] : []) + (paired ? [r.secondary.map { String($0) } ?? ""] : []))
      }
      if format == .csv {
        let text = lines.map { line in
          line.enumerated().map { i, v in
            let cell = [3, 5, 7, 9].contains(i) ? Self.safe(v) : v
            return "\"" + cell.replacingOccurrences(of: "\"", with: "\"\"") + "\""
          }.joined(separator: ",")
        }.joined(separator: "\r\n")
        result = Data(("\u{FEFF}" + text + "\r\n").utf8)
      } else {
        var md = ["# HealthMore", ""]
        for (index, line) in lines.enumerated() {
          let cells = line.map {
            $0.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(
              of: "<", with: "&lt;"
            ).replacingOccurrences(of: "|", with: "&#124;").replacingOccurrences(
              of: "\n", with: "<br>"
            ).replacingOccurrences(of: "\r", with: "")
          }
          md.append("| " + cells.joined(separator: " | ") + " |")
          if index == 0 { md.append(String(repeating: "| --- ", count: line.count) + "|") }
        }
        result = Data(md.joined(separator: "\n").utf8)
      }
    }
    guard result.count <= Self.limit else { throw ExchangeError.size }
    return result
  }
  private static func key(_ password: String, _ salt: Data) throws -> SymmetricKey {
    let pass = Array(password.utf8)
    var bytes = [UInt8](repeating: 0, count: 32)
    let status = pass.withUnsafeBytes { p in
      salt.withUnsafeBytes { s in
        CCKeyDerivationPBKDF(
          CCPBKDFAlgorithm(kCCPBKDF2), p.bindMemory(to: Int8.self).baseAddress, pass.count,
          s.bindMemory(to: UInt8.self).baseAddress, salt.count,
          CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 600000, &bytes, 32)
      }
    }
    guard status == kCCSuccess else { throw ExchangeError.invalid }
    return SymmetricKey(data: bytes)
  }
  static func decode(_ input: Data, password: String = "") throws -> Archive {
    guard input.count <= limit else { throw ExchangeError.size }
    var data = input
    if data.starts(with: magic) {
      guard data.count >= 49, !password.isEmpty else { throw ExchangeError.password }
      do {
        let box = try AES.GCM.SealedBox(combined: data.dropFirst(21))
        data = try AES.GCM.open(box, using: key(password, data.subdata(in: 5..<21)))
      } catch { throw ExchangeError.password }
    } else {
      if data.starts(with: [0xef, 0xbb, 0xbf]) { data.removeFirst(3) }
      if data.first(where: { ![9, 10, 13, 32].contains($0) }) != 123 {
        guard let s = String(data: data, encoding: .utf8) else { throw ExchangeError.invalid }
        return try parseCSV(s)
      }
    }
    let decoded = try JSONDecoder().decode(Archive.self, from: data)
    guard decoded.version == 1 else { throw ExchangeError.invalid }
    return decoded
  }
  static func parseCSV(_ text: String) throws -> Archive {
    var fields = [String]()
    var cell = ""
    var quoted = false
    var closed = false
    var first = true
    var contextual = false
    var paired = false
    var archive = Archive(custom: [], records: [])
    let iso = iso()
    let basic = ISO8601DateFormatter()
    func row() throws {
      fields.append(cell)
      defer {
        fields = []
        cell = ""
        closed = false
      }
      if fields == [""] { return }
      if first {
        paired = fields == header + ["mealContext", "secondary"]
        guard paired || fields == header || fields == header + ["mealContext"] else { throw ExchangeError.invalid }
        contextual = fields.count > header.count
        first = false
        return
      }
      guard fields.count == header.count + (paired ? 2 : contextual ? 1 : 0) else { throw ExchangeError.invalid }
      for i in [3, 5, 7, 9] where fields[i].hasPrefix("'") { fields[i].removeFirst() }
      if fields[0] == "metric" {
        guard !paired || fields[11].isEmpty, !contextual || fields[10].isEmpty else { throw ExchangeError.invalid }
        archive.custom.append(Definition(id: fields[1], title: fields[3], unit: fields[5],icon:CustomIconKey.csvToken(fields[9])))
      } else {
        guard fields[0] == "reading", let raw = Double(fields[4]), let value = Double(fields[6]),
          let date = iso.date(from: fields[8]) ?? basic.date(from: fields[8])
        else { throw ExchangeError.invalid }
        let second = paired && !fields[11].isEmpty ? Double(fields[11]) : nil
        if paired && !fields[11].isEmpty && second == nil { throw ExchangeError.invalid }
        archive.records.append(
          Sample(
            id: fields[1], metric: fields[2], raw: raw, unit: fields[5], value: value,
            base: fields[7], time: Int64((date.timeIntervalSince1970 * 1000).rounded()),
            note: fields[9], mealContext: contextual && !fields[10].isEmpty ? fields[10] : nil, secondary:second))
      }
    }
    var chars = text.makeIterator()
    while let c = chars.next() {
      if quoted {
        if c == "\"" {
          quoted = false
          closed = true
        } else {
          cell.append(c)
        }
      } else if c == "\"" && (cell.isEmpty || closed) {
        if closed { cell.append(c) }
        quoted = true
        closed = false
      } else if c == "," {
        fields.append(cell)
        cell = ""
        closed = false
        if fields.count >= header.count + (first || paired ? 2 : contextual ? 1 : 0) { throw ExchangeError.invalid }
      } else if c == "\r" || c == "\n" || c == "\r\n" {
        try row()
      } else if closed {
        throw ExchangeError.invalid
      } else {
        cell.append(c)
      }
    }
    guard !quoted else { throw ExchangeError.invalid }
    try row()
    guard !first else { throw ExchangeError.invalid }
    return archive
  }

  struct Plan {
    var custom = [Definition]()
    var records = [Sample]()
    var skipped = 0
    var conflicts = 0
    var settings: Preferences?
  }
  func plan(local: Archive, catalog: [String: [String: Double]], bases: [String: String], pairedIDs: Set<String> = []) throws
    -> Plan
  {
    var defs = Dictionary(uniqueKeysWithValues: local.custom.map { ($0.id, $0) })
    var seen = Dictionary(uniqueKeysWithValues: local.records.map { ($0.id.lowercased(), $0) })
    var plan = Plan(settings: settings)
    for d in custom {
      guard UUID(uuidString: d.id) != nil,
        !d.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      else { throw ExchangeError.invalid }
      if let old = defs[d.id] {
        // Legacy and newer files can describe the same existing definition.
        // A merge never overwrites the user's existing icon choice.
        guard old.title == d.title && old.unit == d.unit else { throw ExchangeError.conflict }
      } else {
        var portable=d;portable.icon=CustomIconKey.normalized(d.icon)
        defs[d.id] = portable
        plan.custom.append(portable)
      }
    }
    func factor(_ key: String, _ unit: String) -> Double? {
      if let d = defs[key] { return d.unit == unit ? 1 : nil }
      return catalog[key]?[unit]
    }
    for r in records {
      if let context = r.mealContext {
        guard ["GLU", "FPG", "PPG"].contains(r.metric), ["unspecified", "fasting", "before_meal", "after_meal"].contains(context) else { throw ExchangeError.invalid }
      }
      guard pairedIDs.contains(r.metric) == (r.secondary != nil), r.secondary?.isFinite != false, UUID(uuidString: r.id) != nil,
        (-62_135_596_800_000...253_402_300_799_999).contains(r.time),
        let f = factor(r.metric, r.unit), r.base == (bases[r.metric] ?? defs[r.metric]?.unit),
        r.value.isFinite, (r.raw * f).isFinite,
        abs(r.value - r.raw * f) <= max(abs(r.value), abs(r.raw * f)) * 1e-12
      else { throw ExchangeError.invalid }
      let id = r.id.lowercased()
      if let old = seen[id] {
        if old.metric == r.metric && old.time == r.time && old.unit == r.unit && old.raw == r.raw
          && old.note == r.note && old.mealContext == r.mealContext && old.secondary == r.secondary
        {
          plan.skipped += 1
        } else {
          plan.conflicts += 1
        }
      } else {
        seen[id] = r
        plan.records.append(r)
      }
    }
    if let s = settings {
      guard Set(s.pins).count == s.pins.count,
        s.pins.allSatisfy({ catalog[$0] != nil || defs[$0] != nil }),
        s.units.allSatisfy({ factor($0.key, $0.value) != nil }),
        s.reportPresets.map({$0.count<=100 && $0.allSatisfy{$0.valid()}}) ?? true
      else { throw ExchangeError.invalid }
    }
    return plan
  }
}
