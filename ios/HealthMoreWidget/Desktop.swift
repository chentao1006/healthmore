import SwiftUI
import AppIntents
import WidgetKit

struct DesktopItem: Codable, Equatable {
  struct Point: Codable, Equatable {
    let time: Date
    let value: Double
    var secondary: Double? = nil
  }
  let id: String
  let name: String
  let reading: String
  let unit: String?
  var aliases: [String]? = nil
  let points: [Point]
  static let group = "group.com.ct106.healthmore"
  static var file: URL? {
    FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:group)?
      .appendingPathComponent("desktop-v1.json")
  }
  static func selected(_ id: String?, in items: [DesktopItem]) -> DesktopItem? {
    guard let id else { return nil }
    return items.first { $0.id == id }
  }
  static func load() -> [DesktopItem] {
    guard let file, let bytes = try? Data(contentsOf:file) else {return []}
    return (try? JSONDecoder().decode([DesktopItem].self,from:bytes)) ?? []
  }
}

@MainActor final class DesktopRouter: ObservableObject {
  static let shared = DesktopRouter()
  struct Request: Identifiable {
    let id=UUID()
    let metric:String
    let add:Bool
  }
  @Published var request:Request?
  func open(_ metric:String, add:Bool) { request=Request(metric:metric,add:add) }
}

struct DesktopOpen:AppIntent {
  static let title:LocalizedStringResource="Open HealthMore"
  static let isDiscoverable=false
  static let openAppWhenRun=true
  @Parameter(title:"Metric") var key:String
  @Parameter(title:"Quick record") var add:Bool
  init() {}
  init(_ key:String,add:Bool) { self.key=key;self.add=add }
  @MainActor func perform() async throws -> some IntentResult {
    DesktopRouter.shared.open(key,add:add)
    return .result()
  }
}
