import ActivityKit
import ImageIO
import SwiftUI
import UIKit
import WidgetKit

@main
struct DocYaLiveActivitiesBundle: WidgetBundle {
    var body: some Widget {
        DocYaConsultationLiveActivity()
    }
}

struct DocYaConsultationLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DocYaConsultationAttributes.self) { context in
            LockScreenLiveActivityView(context: context)
                .activityBackgroundTint(Color(red: 0.02, green: 0.05, blue: 0.07))
                .activitySystemActionForegroundColor(.white)
                .widgetURL(URL(string: "docya://consulta/\(context.attributes.consultationId)"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    BrandLogo(width: 78, height: 30)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(distanceText(context.state.distanceKilometers))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.cyan)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.status)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(1)
                        Text(context.attributes.patientName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Label(shortAddress(context.attributes.address, city: context.attributes.city), systemImage: "mappin.and.ellipse")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            } compactLeading: {
                BrandIcon(size: 20)
            } compactTrailing: {
                Text(compactDistanceText(context.state.distanceKilometers))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.cyan)
            } minimal: {
                BrandIcon(size: 16)
            }
            .widgetURL(URL(string: "docya://consulta/\(context.attributes.consultationId)"))
            .keylineTint(.cyan)
        }
    }
}

private struct LockScreenLiveActivityView: View {
    let context: ActivityViewContext<DocYaConsultationAttributes>

    private var address: String {
        shortAddress(context.attributes.address, city: context.attributes.city)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                BrandLogo(width: 82, height: 30)
                Text("· \(context.state.status)")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(patientLabel)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Label(address, systemImage: "mappin.and.ellipse")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.68))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 1) {
                    Text("\(context.state.etaMinutes) min")
                        .font(.system(size: 27, weight: .bold))
                        .foregroundStyle(.cyan)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(String(format: "%.1f km", context.state.distanceKilometers))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.58))
                }
            }

        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private var patientLabel: String {
        guard context.attributes.patientAge > 0 else { return context.attributes.patientName }
        return "\(context.attributes.patientName) · \(context.attributes.patientAge) años"
    }
}

private struct BrandIcon: View {
    var size: CGFloat

    var body: some View {
        Image("Icon-App-1024x1024@1x")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityLabel("DocYa Pro")
    }
}

private struct BrandLogo: View {
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        Group {
            if let logo = loadLoginLogo() {
                Image(uiImage: logo)
                    .resizable()
                    .scaledToFit()
                    .frame(width: width, height: height)
                    .accessibilityLabel("DocYa Pro")
            }
        }
    }

    private func loadLoginLogo() -> UIImage? {
        guard let url = Bundle.main.url(forResource: "docyapro_definitivo", withExtension: "png"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(
                source,
                0,
                [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 700
                ] as CFDictionary
              ) else {
            return nil
        }
        return UIImage(cgImage: image)
    }
}

private func shortAddress(_ address: String, city: String) -> String {
    let parts = address.split(separator: ",").map { cleanAddressPart(String($0)) }
        .filter { !$0.isEmpty }
    let street = parts.first ?? cleanAddressPart(address)
    let locality = parts.dropFirst().last(where: { !isAddressUnit($0) })
    let fallbackCity = cleanAddressPart(city)
    let area = locality ?? (fallbackCity.isEmpty ? "CABA" : fallbackCity)

    guard !street.isEmpty else { return area }
    guard !area.isEmpty, area.caseInsensitiveCompare(street) != .orderedSame else {
        return street
    }
    return "\(street) · \(area)"
}

private func cleanAddressPart(_ value: String) -> String {
    var result = value
    let patterns = [
        #"(?i)\bC\d{4,5}\b"#,
        #"(?i)\bciudad\s+aut[oó]noma\s+de\s+buenos\s+aires\b"#,
        #"(?i)\bcdad\.?\s*aut[oó]noma\s+de\s+buenos\s+aires\b"#,
        #"(?i)\bbuenos\s+aires\b"#,
        #"(?i)\bargentina\b"#,
        #"(?i)\bCABA\b"#,
        #"^[\s,·-]+|[\s,·-]+$"#
    ]
    for pattern in patterns {
        result = result.replacingOccurrences(of: pattern, with: "", options: .regularExpression)
    }
    return result.trimmingCharacters(in: .whitespacesAndNewlines)
}

private func isAddressUnit(_ value: String) -> Bool {
    value.range(of: #"(?i)\b(piso|depto|departamento|unidad|dpto|apto)\b"#, options: .regularExpression) != nil
}

private func distanceText(_ kilometers: Double) -> String {
    String(format: "%.1f km", max(kilometers, 0))
}

private func compactDistanceText(_ kilometers: Double) -> String {
    String(format: "%.1fkm", max(kilometers, 0))
}
