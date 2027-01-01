import SwiftUI
import WidgetKit
import Charts
import AppIntents

struct WidgetMetric: AppEntity {
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Metric"
  static let defaultQuery = WidgetMetricQuery()
  let id: String
  let name: String
  var aliases: [String] = []
  var source: String = "supplement"
  var category: String = ""
  var categoryRank: Int = 50
  var pinRank: Int? = nil
  var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct WidgetMetricQuery: EntityStringQuery {
  typealias Result = IntentItemCollection<WidgetMetric>
  private struct CatalogEntry: Decodable {
    let id: String
    let name: [String]
    let group: [String]
    let aliases: [String]?
    let supplemental: Bool?
  }
  // Only public built-in supplements may be listed before the first app launch,
  // when the device is locked, or when the app lock has removed its projection.
  // Never infer private/custom metrics or system authorization from the catalog.
  private func options() -> [WidgetMetric] {
    let items = DesktopItem.load()
    let catalog = Bundle.main.url(forResource: "v1", withExtension: "json")
      .flatMap { try? Data(contentsOf: $0) }
      .flatMap { try? JSONDecoder().decode([CatalogEntry].self, from: $0) } ?? []
    let locale = Locale.preferredLanguages.first ?? "en"
    let trad = locale.contains("Hant") || locale.contains("TW") || locale.contains("HK") || locale.contains("MO")
    let index = locale.hasPrefix("zh") ? (trad ? 1 : 0) : 2
    let lang = String(locale.prefix(2))
    let translations = Bundle.main.url(forResource: "translations", withExtension: "json")
      .flatMap { try? Data(contentsOf: $0) }
      .flatMap { try? JSONDecoder().decode([String: [String: String]].self, from: $0) }?[lang] ?? [:]
    func localized(_ values: [String]) -> String {
      guard values.count >= 3 else { return values.first ?? "" }
      return index == 2 ? translations[values[2]] ?? values[2] : values[index]
    }
    if !items.isEmpty {
      let byID = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, $0) })
      return items.map { item in
        let definition = byID[item.id]
        let source = item.source ?? (definition.map {$0.supplemental == true ? "supplement" : "system"} ?? "custom")
        let category = item.category ?? definition.map {localized($0.group)} ?? ""
        return WidgetMetric(id: item.id, name: item.name, aliases: (item.aliases ?? []) + (definition?.name ?? []),
                            source: source, category: category, categoryRank: item.categoryRank ?? 50,pinRank:item.pinRank)
      }
    }
    return catalog.filter { $0.supplemental == true && $0.name.count >= 3 }.map { item in
      WidgetMetric(id: item.id, name: localized(item.name), aliases: item.name + (item.aliases ?? []),
                   source: "supplement", category: localized(item.group))
    }
  }
  func entities(for identifiers: [String]) async throws -> [WidgetMetric] {
    let items = options()
    return identifiers.compactMap { id in items.first { $0.id == id } }
  }
  private func collection(_ metrics: [WidgetMetric]) -> Result {
    let sections: [(String,LocalizedStringResource)] = [("system","Widget system metrics"),("supplement","Widget supplemental metrics"),("custom","Widget custom metrics")]
    var result: [IntentItemSection<WidgetMetric>] = []
    let pinned=metrics.filter{$0.pinRank != nil}.sorted{($0.pinRank ?? Int.max)<($1.pinRank ?? Int.max)}
    if !pinned.isEmpty {result.append(IntentItemSection("Widget pinned metrics",items:pinned))}
    // An entity appears once in the native picker; pinned entries remain
    // searchable by name, alias and original category.
    let pinnedIDs=Set(pinned.map(\.id))
    let remaining=metrics.filter{!pinnedIDs.contains($0.id)}
    for (source, label) in sections {
      let sourceTitle = String(localized:label)
      let byCategory = Dictionary(grouping:remaining.filter {$0.source == source}) {source == "custom" ? "" : $0.category}
      let groups = byCategory.sorted { a,b in
        let ar = a.value.first?.categoryRank ?? 50, br = b.value.first?.categoryRank ?? 50
        return ar == br ? a.key.localizedStandardCompare(b.key) == .orderedAscending : ar < br
      }
      for (category, rows) in groups {
        let title = category.isEmpty ? sourceTitle : "\(sourceTitle) · \(category)"
        let sorted = rows.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        result.append(IntentItemSection(LocalizedStringResource(stringLiteral:title),items:sorted))
      }
    }
    return IntentItemCollection(sections:result)
  }
  func suggestedEntities() async throws -> Result { collection(options()) }
  func entities(matching string: String) async throws -> Result {
    collection(options().filter {
      string.isEmpty || $0.name.localizedCaseInsensitiveContains(string) || $0.id.localizedCaseInsensitiveContains(string)
        || $0.category.localizedCaseInsensitiveContains(string) || $0.aliases.contains { $0.localizedCaseInsensitiveContains(string) }
    })
  }
}

struct WidgetChoice: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "HealthMore"
  @Parameter(title: "Metric") var metric: WidgetMetric?
  @Parameter(title: "Show record button", default: true) var showsQuickRecord: Bool
}

struct Snapshot: TimelineEntry {
  let date: Date
  let item: DesktopItem?
  let hasSelection: Bool
  let showsQuickRecord: Bool
}

struct Provider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> Snapshot { Snapshot(date: .now, item: nil, hasSelection: false, showsQuickRecord: false) }
  private func entry(_ configuration: WidgetChoice) -> Snapshot {
    let items = DesktopItem.load()
    return Snapshot(date: .now, item: DesktopItem.selected(configuration.metric?.id, in: items), hasSelection: configuration.metric != nil, showsQuickRecord: configuration.showsQuickRecord)
  }
  func snapshot(for configuration: WidgetChoice, in context: Context) async -> Snapshot {
    context.isPreview ? placeholder(in: context) : entry(configuration)
  }
  func timeline(for configuration: WidgetChoice, in context: Context) async -> Timeline<Snapshot> {
    Timeline(entries: [entry(configuration)], policy: .after(Date.now.addingTimeInterval(1800)))
  }
}

struct DesktopView:View {
  @Environment(\.widgetFamily) var family
  let entry:Snapshot
  var body:some View {
    Group {
      if let item = entry.item {
          let ink = DesktopMetricPalette.color(categoryKey:item.colorKey ?? "",isSupplemental:item.source == "supplement")
          VStack(alignment:.leading,spacing:5) {
            HStack(spacing:5) {
              let symbol = item.source == "system"
                ? DesktopMetricIcon.systemSymbol(id:item.id,categoryKey:item.colorKey ?? "")
                : DesktopMetricIcon.availableSymbol(item.iconSymbol)
              Image(systemName:symbol).font(.subheadline).foregroundStyle(ink).accessibilityHidden(true)
              ViewThatFits(in:.horizontal) {
                Text(item.name).font(.headline).fixedSize(horizontal:true,vertical:false)
                Text(item.name).font(.subheadline.weight(.semibold)).fixedSize(horizontal:true,vertical:false)
                Text(item.name).font(.subheadline.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.75)
              }.foregroundStyle(.primary).layoutPriority(1)
              Spacer(minLength:0)
            }
            Button(intent:DesktopOpen(item.id,add:false)) {
              VStack(alignment:.leading,spacing:3) {
                if item.points.isEmpty {
                  Text(item.reading).font(.subheadline).foregroundStyle(.secondary)
                } else {
                  HStack(alignment:.firstTextBaseline,spacing:3) {
                    Text(item.reading)
                      .font(family == .systemSmall ? .title2.bold() : .largeTitle.bold())
                      .monospacedDigit().lineLimit(1).minimumScaleFactor(0.55).layoutPriority(1)
                    if let unit=item.unit,!unit.isEmpty {
                      Text(unit).font(family == .systemSmall ? .caption2 : .subheadline)
                        .foregroundStyle(.secondary).lineLimit(2).minimumScaleFactor(0.65)
                    }
                  }.accessibilityElement(children:.combine)
                }
              }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
            if let trend=item.cardTrend,trend.latest != nil {
                Button(intent:DesktopOpen(item.id,add:false)) {
                  CardMiniChart(data:trend,color:ink)
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                }.buttonStyle(.plain)
            } else { Spacer(minLength:0) }
            HStack(alignment:.center,spacing:3) {
              if let date=item.points.last?.time {
                Text(date.formatted(date:.numeric,time:.shortened)).font(.caption2).foregroundStyle(.secondary)
                  .lineLimit(1).minimumScaleFactor(0.65)
              }
              Spacer(minLength:0)
              if entry.showsQuickRecord && item.canQuickRecord != false {
                Button(intent:DesktopOpen(item.id,add:true)) {
                  Image(systemName:"plus.circle.fill").font(family == .systemSmall ? .system(size:23) : .system(size:25))
                    .foregroundStyle(ink).frame(width:29,height:29)
                }.buttonStyle(.plain).accessibilityLabel(Text("Quick record"))
              }
            }.frame(maxWidth:.infinity).frame(height:29,alignment:.center)
          }.privacySensitive()
      } else if !entry.hasSelection {
        emptyState(Text("Edit the widget to choose a metric"))
      } else {
        Button(intent:DesktopOpen("",add:false)) {
          emptyState(Text("Open HealthMore to view this metric"))
        }.buttonStyle(.plain)
      }
    }.containerBackground(.background,for:.widget)
  }
  private func emptyState(_ instruction: Text) -> some View {
    VStack(alignment:.leading,spacing:10) {
      HStack(spacing:7) {
        Image("WidgetBrand").resizable().scaledToFit()
          .frame(width:29,height:29).clipShape(RoundedRectangle(cornerRadius:7))
          .accessibilityHidden(true)
        Text("HealthMore").font(.headline).fontWeight(.semibold).lineLimit(1)
          .minimumScaleFactor(0.75)
      }
      instruction.font(.caption).foregroundStyle(.secondary)
        .fixedSize(horizontal:false,vertical:true)
    }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
      .unredacted() // This contains no user data; render branding even in WidgetKit placeholders.
  }
}
@main struct HealthWidget:Widget {
  var body:some WidgetConfiguration {
    AppIntentConfiguration(kind:"HealthMoreDesktop",intent:WidgetChoice.self,provider:Provider()) { DesktopView(entry:$0) }
      .configurationDisplayName("HealthMore")
      .description("Recent readings and trends")
      .supportedFamilies([.systemSmall,.systemMedium,.systemLarge])
  }
}
