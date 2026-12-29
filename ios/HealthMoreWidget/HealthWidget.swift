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
  var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct WidgetMetricQuery: EntityStringQuery {
  func entities(for identifiers: [String]) async throws -> [WidgetMetric] {
    let items = DesktopItem.load()
    return identifiers.map { id in
      WidgetMetric(id: id, name: DesktopItem.selected(id, in: items)?.name ?? String(localized: "Metric"))
    }
  }
  func suggestedEntities() async throws -> [WidgetMetric] {
    DesktopItem.load().map { WidgetMetric(id: $0.id, name: $0.name, aliases: $0.aliases ?? []) }
      .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
  }
  func entities(matching string: String) async throws -> [WidgetMetric] {
    try await suggestedEntities().filter {
      string.isEmpty || $0.name.localizedCaseInsensitiveContains(string) || $0.id.localizedCaseInsensitiveContains(string)
        || $0.aliases.contains { $0.localizedCaseInsensitiveContains(string) }
    }
  }
}

struct WidgetChoice: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "HealthMore"
  @Parameter(title: "Metric") var metric: WidgetMetric?
}

struct Snapshot: TimelineEntry {
  let date: Date
  let item: DesktopItem?
  let enabled: Bool
}

struct Provider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> Snapshot { Snapshot(date: .now, item: nil, enabled: false) }
  private func entry(_ configuration: WidgetChoice) -> Snapshot {
    let items = DesktopItem.load()
    return Snapshot(date: .now, item: DesktopItem.selected(configuration.metric?.id, in: items), enabled: !items.isEmpty)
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
          VStack(alignment:.leading,spacing:4) {
            HStack {
              Text(item.name).font(.headline).minimumScaleFactor(0.7).lineLimit(2)
              Spacer()
              Button(intent:DesktopOpen(item.id,add:true)) {
                Image(systemName:"plus.circle.fill").font(.title2).foregroundStyle(.orange)
              }.buttonStyle(.plain).accessibilityLabel(Text("Quick record"))
            }
            Button(intent:DesktopOpen(item.id,add:false)) {
              VStack(alignment:.leading,spacing:4) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                  Text(item.reading)
                    .font(family == .systemSmall ? .title2.bold() : .largeTitle.bold())
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.62).layoutPriority(1)
                  if let unit = item.unit, !unit.isEmpty {
                    Text(unit)
                      .font(family == .systemSmall ? .caption : .subheadline)
                      .fontWeight(.regular).foregroundStyle(.secondary)
                      .lineLimit(2).minimumScaleFactor(0.8)
                  }
                }.accessibilityElement(children: .combine)
                if let date=item.points.last?.time {
                  Text(date.formatted(date:.numeric,time:.shortened)).font(.caption2).foregroundStyle(.secondary)
                  Chart(Array(item.points.enumerated()),id:\.offset) { _,point in
                    if let second = point.secondary {
                      RuleMark(x: .value("Date",point.time), yStart: .value(item.name,second), yEnd: .value(item.name,point.value))
                        .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                    } else {
                      LineMark(x:.value("Date",point.time),y:.value(item.name,point.value))
                    }
                    PointMark(x:.value("Date",point.time),y:.value(item.name,point.value)).symbolSize(13)
                  }.chartXAxis(.hidden).chartYAxis(.hidden).chartYScale(domain:.automatic(includesZero:false))
                    .foregroundStyle(.orange).padding(.vertical,4).accessibilityHidden(true)
                }
              }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
          }
      } else if entry.enabled {
        Label("Edit the widget to choose a metric", systemImage:"slider.horizontal.3").font(.subheadline)
      } else {
        Button(intent:DesktopOpen("",add:false)) {
          VStack(alignment:.leading,spacing:8) {
            Label("HealthMore",systemImage:"heart.fill").font(.headline).foregroundStyle(.orange)
            Text("Open HealthMore to set up your widget").font(.caption)
          }
        }.buttonStyle(.plain)
      }
    }.privacySensitive().containerBackground(.background,for:.widget)
  }
}
@main struct HealthWidget:Widget {
  var body:some WidgetConfiguration {
    AppIntentConfiguration(kind:"HealthMoreDesktop",intent:WidgetChoice.self,provider:Provider()) { DesktopView(entry:$0) }
      .configurationDisplayName("HealthMore")
      .description("Quick record and recent local measurements")
      .supportedFamilies([.systemSmall,.systemMedium,.systemLarge])
  }
}
