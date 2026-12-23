import SwiftUI
import AppKit
import ImageIO

/// The units New Canvas sizes can be typed in. Print units turn into pixels at the chosen DPI.
nonisolated enum NewCanvasUnit: String, CaseIterable, Sendable {
    case pixels = "px", inches = "in", centimeters = "cm", millimeters = "mm"

    /// The unit written out, for its menu.
    var name: String {
        switch self {
        case .pixels: String(localized: "Pixels")
        case .inches: String(localized: "Inches")
        case .centimeters: String(localized: "Centimeters")
        case .millimeters: String(localized: "Millimeters")
        }
    }
    private var perInch: Double? {
        switch self {
        case .pixels: nil
        case .inches: 1
        case .centimeters: 2.54
        case .millimeters: 25.4
        }
    }
    /// Whole pixels for a typed size, or nil when it isn't a size a canvas can have.
    func pixels(_ text: String, resolution: Double) -> Int? {
        guard let value = Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")),
              value.isFinite, value > 0 else { return nil }
        let pixels = perInch.map { (value / $0 * resolution).rounded() } ?? value
        guard pixels == pixels.rounded(), (1...Double(DocumentLimits.maxSide)).contains(pixels) else { return nil }
        return Int(pixels)
    }
    /// A pixel size written in this unit: whole pixels, or print sizes to two decimals at most.
    func text(_ pixels: Int, resolution: Double) -> String {
        guard let perInch else { return String(pixels) }
        return (Double(pixels) / resolution * perInch).formatted(.number.precision(.fractionLength(0...2)).grouping(.never)
            .locale(Locale(identifier: "en_US_POSIX")))
    }
}

/// What a new canvas starts as: see-through, or a Background layer of white or black.
nonisolated enum NewCanvasBackground: String, CaseIterable, Sendable {
    case transparent, white, black
    var title: String {
        switch self {
        case .transparent: String(localized: "Transparent")
        case .white: String(localized: "White")
        case .black: String(localized: "Black")
        }
    }
    var color: CGColor? {
        switch self {
        case .transparent: nil
        case .white: CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
        case .black: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
        }
    }
}

struct NewCanvasSheet: View {
    @Environment(\.colorScheme) private var colorScheme
    let session: EditorSession
    var onOpen: (() -> Void)? = nil
    /// The projects offered under the form, newest first.
    var recentProjects: [URL] = []
    var onOpenRecent: ((URL) -> Void)? = nil
    @AppStorage("newCanvas.width") private var lastWidth = 1920
    @AppStorage("newCanvas.height") private var lastHeight = 1080
    @State private var width = "1920"
    @State private var height = "1080"
    /// Remember dimensions in pixels, even when the last canvas was entered in print units.
    @State private var unit = NewCanvasUnit.pixels
    @State private var resolution = 72.0
    @State private var background = NewCanvasBackground.transparent
    @State private var initializedSize = false
    @FocusState private var focusedField: Field?
    private enum Field { case width, height }
    private var pixelWidth: Int? { unit.pixels(width, resolution: resolution) }
    private var pixelHeight: Int? { unit.pixels(height, resolution: resolution) }
    private var valid: Bool { pixelWidth != nil && pixelHeight != nil }
    /// In print units, the pixels the size comes to: what's typed doesn't say.
    private var printPixels: String? {
        guard unit != .pixels, let w = pixelWidth, let h = pixelHeight else { return nil }
        return "\(w) × \(h) px"
    }
    /// Shows the sizes in another unit, the same canvas written differently.
    private func switchUnit(to new: NewCanvasUnit) {
        if let w = pixelWidth, let h = pixelHeight {
            width = new.text(w, resolution: resolution)
            height = new.text(h, resolution: resolution)
        }
        unit = new
    }
    /// Fills in a size given in pixels, written in the unit in use.
    private func setPixels(_ w: Int, _ h: Int) {
        width = unit.text(w, resolution: resolution)
        height = unit.text(h, resolution: resolution)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("New canvas").font(.title2.weight(.semibold))
            HStack(spacing: 16) {
                dimension("Width", text: $width, field: .width)
                Image(systemName: "multiply").foregroundStyle(.tertiary).padding(.top, 20)
                dimension("Height", text: $height, field: .height)
            }
            presets
            HStack(alignment: .top, spacing: 12) {
                setting("Background", selection: $background, options: NewCanvasBackground.allCases) { $0.title }
                    .help("Start see-through, or with a white or black Background layer")
                    .accessibilityIdentifier("canvasBackground")
                setting("Units", selection: Binding(get: { unit }, set: { switchUnit(to: $0) }), options: NewCanvasUnit.allCases) { $0.name }
                    .accessibilityIdentifier("canvasUnit")
                // In print units the pixels follow the DPI; in pixels, the DPI is just stored with the file.
                setting("Resolution", selection: $resolution, options: [72, 300]) {
                    $0 == 300 ? String(localized: "300 DPI (print)") : String(localized: "72 DPI (screen)")
                }
                .accessibilityIdentifier("canvasResolution")
            }
            if let printPixels {
                Text(printPixels).font(CompositorText.control.monospacedDigit()).foregroundStyle(.secondary)
                    .accessibilityIdentifier("canvasPrintPixels")
            }
            if !valid {
                Text(unit == .pixels ? "Enter whole numbers from 1 to \(DocumentLimits.maxSide.formatted()) pixels."
                                     : "Enter a size up to \(DocumentLimits.maxSide.formatted()) pixels at this DPI.")
                    .font(.callout).foregroundStyle(.orange)
            }
            HStack(spacing: 10) {
                Button("Open project") { onOpen?() }.buttonStyle(.bordered)
                Button("Import") { session.showsImporter = true }.buttonStyle(.bordered)
                Spacer()
                Button("Create canvas") {
                    guard let w = pixelWidth, let h = pixelHeight,
                          session.createNewProject(width: w, height: h, resolution: resolution, background: background.color) else { return }
                    lastWidth = w
                    lastHeight = h
                }
                .configuredNativeShortcut(.return).buttonStyle(.borderedProminent)
                .disabled(!valid).accessibilityIdentifier("createCanvas")
            }
            // Left out of a window too short for both: the form comes first.
            if !recentProjects.isEmpty, let onOpenRecent {
                ViewThatFits(in: .vertical) {
                    VStack(alignment: .leading, spacing: 20) {
                        Divider()
                        RecentProjectCards(urls: recentProjects, open: onOpenRecent)
                    }
                    Color.clear.frame(height: 0)
                }
            }
        }
        .padding(28).frame(maxWidth: 500)
        .disabled(session.isImporting || session.showsBusy)
        .onAppear {
            if !initializedSize {
                initializedSize = true
                setPixels(lastWidth, lastHeight)
                if session.skipsInitialClipboardCanvasSize {
                    session.skipsInitialClipboardCanvasSize = false
                } else if let size = Self.clipboardDimensions() {
                    setPixels(size.width, size.height)
                }
            }
            focusedField = .width
        }
    }
    /// The preset the fields match, or nil (Custom); choosing one fills them in, in the unit in use.
    private var preset: Binding<CanvasPreset?> {
        Binding(get: { CanvasPreset.all.first { $0.width == pixelWidth && $0.height == pixelHeight } },
                set: { if let chosen = $0 { setPixels(chosen.width, chosen.height) } })
    }

    /// The sizes most often wanted, a click each, and a menu of them all; the one in use is lit.
    private var presets: some View {
        ViewThatFits(in: .horizontal) {
            presetRow(CanvasPreset.featured)
            presetRow(Array(CanvasPreset.featured.prefix(3)))
            presetRow(Array(CanvasPreset.featured.prefix(2)))
        }
    }
    private func presetRow(_ shown: [CanvasPreset]) -> some View {
        HStack(spacing: 6) {
            ForEach(shown) { item in
                let selected = preset.wrappedValue == item
                Button { preset.wrappedValue = item } label: {
                    Text(L10n.text(item.title)).font(CompositorText.control).lineLimit(1).fixedSize()
                        .foregroundStyle(selected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                        .padding(.horizontal, 10).frame(height: 24)
                        .background(selected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(CompositorAppearance.ink.opacity(0.09)),
                                    in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help(Text(verbatim: "\(item.width) × \(item.height) px"))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Menu("More sizes") {
                Picker("Size", selection: preset) {
                    Text("Custom").tag(CanvasPreset?.none)
                    ForEach(CanvasPreset.groups.indices, id: \.self) { group in
                        Divider()
                        ForEach(CanvasPreset.groups[group]) { Text(L10n.text($0.title)).tag(CanvasPreset?.some($0)) }
                    }
                }
                .pickerStyle(.inline).labelsHidden()
            }
            .font(CompositorText.control).fixedSize()
            .help("Preset sizes for screens and common formats")
            .accessibilityLabel("Preset sizes")
        }
    }

    /// A choice under its name, as the size fields are.
    private func setting<Value: Hashable>(_ title: LocalizedStringKey, selection: Binding<Value>, options: [Value],
                                          name: @escaping (Value) -> String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(CompositorText.control.weight(.medium))
            Picker(title, selection: selection) {
                ForEach(options, id: \.self) { Text(name($0)).tag($0) }
            }
            .labelsHidden().pickerStyle(.menu).buttonSizing(.flexible)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    static func clipboardDimensions(_ pasteboard: NSPasteboard = .general) -> (width: Int, height: Int)? {
        for type in [NSPasteboard.PasteboardType.png, .tiff] {
            guard let data = pasteboard.data(forType: type),
                  let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                  var width = properties[kCGImagePropertyPixelWidth] as? Int,
                  var height = properties[kCGImagePropertyPixelHeight] as? Int else { continue }
            if let orientation = properties[kCGImagePropertyOrientation] as? Int, (5...8).contains(orientation) {
                swap(&width, &height)
            }
            guard CanvasDocument.validDimension(String(width)) != nil,
                  CanvasDocument.validDimension(String(height)) != nil else { continue }
            return (width, height)
        }
        return nil
    }
    private func dimension(_ title: LocalizedStringResource, text: Binding<String>, field: Field) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(CompositorText.control.weight(.medium))
            HStack {
                TextField(String(localized: title), text: text).textFieldStyle(.plain)
                    .focused($focusedField, equals: field)
                    .accessibilityIdentifier(title.key.lowercased() + "Input")
                Text(unit.rawValue).foregroundStyle(.secondary)
            }
            // In Light, white at 60% over the surround: a gray field read as disabled, and solid white glared. Dark keeps
            // its faint tint.
            .padding(12).background(colorScheme == .light ? AnyShapeStyle(Color.white.opacity(0.6)) : AnyShapeStyle(.quaternary.opacity(0.5)),
                                    in: RoundedRectangle(cornerRadius: 7))
        }
    }
}

/// New Canvas sizes: common screens and resolutions, in pixels, upright as the device is usually held.
struct CanvasPreset: Identifiable, Hashable {
    let title: String
    let width: Int
    let height: Int
    var id: String { title }
    /// Resolutions, Apple screens, then social formats; the menu divides them.
    static let groups: [[CanvasPreset]] = [
        [
            CanvasPreset(title: "4K", width: 3840, height: 2160),
            CanvasPreset(title: "1440p", width: 2560, height: 1440),
            CanvasPreset(title: "1080p", width: 1920, height: 1080),
        ],
        [
            CanvasPreset(title: "iPhone 18 Pro", width: 1206, height: 2622),
            CanvasPreset(title: "iPhone 18 Pro Max", width: 1320, height: 2868),
            CanvasPreset(title: "MacBook Pro 14\"", width: 3024, height: 1964),
            CanvasPreset(title: "MacBook Pro 16\"", width: 3456, height: 2234),
            CanvasPreset(title: "Studio Display", width: 5120, height: 2880),
        ],
        [
            CanvasPreset(title: "Instagram Square", width: 1080, height: 1080),
            CanvasPreset(title: "Instagram Portrait", width: 1080, height: 1350),
            CanvasPreset(title: "Instagram Story", width: 1080, height: 1920),
            CanvasPreset(title: "YouTube Thumb", width: 1080, height: 608),
        ],
    ]
    static let all = groups.flatMap { $0 }
    /// The ones shown as buttons, the likeliest first.
    static let featured = ["1080p", "4K", "Instagram Square", "Instagram Story"].compactMap { title in all.first { $0.title == title } }
}
