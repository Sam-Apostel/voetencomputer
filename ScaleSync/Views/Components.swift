//
//  Components.swift
//  ScaleSync
//
//  Drawn components shared by the screens: the composition bar and column,
//  the BMI band, the crayon line chart and sparkline, the range picker.
//  Composition fills always mean the same thing: solid = fat, hatched =
//  muscle, wash = bone, empty = the rest. Water overlaps muscle, so it is
//  never a slice.
//

import SwiftUI

// MARK: - Composition

struct Composition {
    let fatPercent: Double
    let musclePercent: Double
    let bonePercent: Double
    let boneKg: Double
    let waterPercent: Double?
    let weightKg: Double

    init?(_ m: ScaleMeasurement) {
        guard m.weightKg > 0, let fat = m.fatPercent, let muscle = m.musclePercent else { return nil }
        weightKg = m.weightKg
        fatPercent = fat
        musclePercent = muscle
        boneKg = m.boneKg ?? 0
        bonePercent = boneKg / m.weightKg * 100
        waterPercent = m.waterPercent
    }

    var restPercent: Double { max(0, 100 - fatPercent - musclePercent - bonePercent) }
    var fatKg: Double { weightKg * fatPercent / 100 }
    var muscleKg: Double { weightKg * musclePercent / 100 }
    var restKg: Double { max(0, weightKg - fatKg - muscleKg - boneKg) }
}

/// One crayon bar, left to right: fat, muscle, bone, rest.
struct CompositionBar: View {
    let composition: Composition

    var body: some View {
        GeometryReader { geo in
            let gap: CGFloat = 3
            let usable = geo.size.width - gap * 3
            HStack(spacing: gap) {
                CrayonCell(fill: .solid).frame(width: max(10, usable * composition.fatPercent / 100))
                CrayonCell(fill: .hatched).frame(width: max(10, usable * composition.musclePercent / 100))
                CrayonCell(fill: .wash).frame(width: max(10, usable * composition.bonePercent / 100))
                CrayonCell(fill: .empty)
            }
        }
        .frame(height: 28)
        .crayon(2.4, scale: 20)
        .accessibilityHidden(true)
    }
}

/// The legend under the bar; each value with a swatch of its fill.
struct CompositionLegend: View {
    let composition: Composition

    var body: some View {
        HStack(alignment: .top) {
            item(percent(composition.fatPercent), "fat", .solid)
            Spacer(minLength: 4)
            item(percent(composition.musclePercent), "muscle", .hatched)
            Spacer(minLength: 4)
            item(Units.weightString(composition.boneKg), "bone", .wash)
            Spacer(minLength: 4)
            if let water = composition.waterPercent {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(percent(water)).font(.system(.body, design: .rounded, weight: .bold))
                    Text("water").font(.footnote.weight(.medium)).foregroundStyle(.ink2)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .monospacedDigit()
    }

    private func item(_ value: String, _ label: String, _ fill: CrayonFill) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(.body, design: .rounded, weight: .bold))
            HStack(spacing: 5) {
                CrayonCell(fill: fill, radius: 3, lineWidth: 2).frame(width: 12, height: 12)
                Text(label).font(.footnote.weight(.medium)).foregroundStyle(.ink2)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

func percent(_ value: Double) -> String {
    value.formatted(.number.precision(.fractionLength(1))) + "%"
}

/// Body's hero: the whole weight as one column, split into the fills.
struct CompositionColumn: View {
    let composition: Composition

    private var bands: [(fill: CrayonFill, kg: Double, title: String, detail: String)] {
        [
            (.dashed, composition.restKg, Units.weightString(composition.restKg), "the rest: organs, blood, skin"),
            (.solid, composition.fatKg, Units.weightString(composition.fatKg), "fat · \(percent(composition.fatPercent))"),
            (.hatched, composition.muscleKg, Units.weightString(composition.muscleKg), "muscle · \(percent(composition.musclePercent))"),
            (.wash, composition.boneKg, Units.weightString(composition.boneKg), "bone"),
        ]
    }

    var body: some View {
        GeometryReader { geo in
            let gap: CGFloat = 4
            let minBand: CGFloat = 24
            let total = bands.map(\.kg).reduce(0, +)
            let usable = geo.size.height - gap * CGFloat(bands.count - 1) - minBand
            HStack(alignment: .top, spacing: Space.l) {
                VStack(spacing: gap) {
                    ForEach(bands.indices, id: \.self) { i in
                        CrayonCell(fill: bands[i].fill, radius: 9)
                            .frame(height: height(i, total, usable, minBand))
                    }
                }
                .frame(width: 112)
                .crayon(2.4, scale: 22)
                VStack(alignment: .leading, spacing: gap) {
                    ForEach(bands.indices, id: \.self) { i in
                        label(i)
                            .frame(height: height(i, total, usable, minBand), alignment: .leading)
                    }
                }
            }
        }
        .frame(height: 360)
    }

    private func height(_ i: Int, _ total: Double, _ usable: CGFloat, _ minBand: CGFloat) -> CGFloat {
        max(minBand, usable * bands[i].kg / max(total, 1))
    }

    @ViewBuilder private func label(_ i: Int) -> some View {
        if bands[i].fill == .wash {
            HStack(spacing: 8) {
                Text(bands[i].title).font(.system(.body, design: .rounded, weight: .bold)).monospacedDigit()
                Text(bands[i].detail).font(.subheadline.weight(.medium)).foregroundStyle(.ink2)
            }
            .accessibilityElement(children: .combine)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text(bands[i].title).font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit()
                Text(bands[i].detail).font(.subheadline.weight(.medium)).foregroundStyle(.ink2)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Index bands

/// Where the healthy band of an index lies. BMI's is the same for everyone;
/// the fat mass index has one per sex (Kelly et al. 2009, from NHANES DXA
/// scans): 3 to 6 for men, 5 to 9 for women.
struct IndexBands {
    let low: Double, healthyTop: Double, high: Double
    let span: ClosedRange<Double>

    static let bmi = IndexBands(low: 18.5, healthyTop: 25, high: 30, span: 15...40)

    static func fatMass(sex: Sex) -> IndexBands {
        switch sex {
        case .male: IndexBands(low: 3, healthyTop: 6, high: 9, span: 0...15)
        case .female: IndexBands(low: 5, healthyTop: 9, high: 13, span: 2...19)
        }
    }

    static func number(_ v: Double) -> String {
        v.formatted(.number.precision(.fractionLength(v == v.rounded() ? 0 : 1)))
    }

    /// "above the healthy band, 3 to 6"
    func sentence(for value: Double) -> String {
        let band = "the healthy band, \(Self.number(low)) to \(Self.number(healthyTop))"
        switch value {
        case ..<low: return "under \(band)"
        case ..<healthyTop: return "in \(band)"
        case ..<high: return "above \(band)"
        default: return "well above \(band)"
        }
    }
}

/// The bands as outlines, only the healthy one washed, a marker at the value.
/// Never borrows the fat or muscle fills, never traffic-light colours.
struct IndexBand: View {
    let name: String
    let value: Double
    let bands: IndexBands

    var body: some View {
        let span = bands.span
        GeometryReader { geo in
            let w = geo.size.width
            let x: (Double) -> CGFloat = { v in
                CGFloat((min(max(v, span.lowerBound), span.upperBound) - span.lowerBound)
                        / (span.upperBound - span.lowerBound)) * w
            }
            ZStack(alignment: .topLeading) {
                HStack(spacing: 3) {
                    CrayonCell(fill: .empty, radius: 4, lineWidth: 2).frame(width: x(bands.low) - 3)
                    CrayonCell(fill: .wash, radius: 4, lineWidth: 2).frame(width: x(bands.healthyTop) - x(bands.low) - 3)
                    CrayonCell(fill: .empty, radius: 4, lineWidth: 2).frame(width: x(bands.high) - x(bands.healthyTop) - 3)
                    CrayonCell(fill: .empty, radius: 4, lineWidth: 2)
                }
                .frame(height: 12)
                .crayon(1.6, scale: 16)
                Capsule()
                    .fill(Color.ink)
                    .frame(width: 4, height: 24)
                    .overlay(Capsule().stroke(Color.ground, lineWidth: 2))
                    .offset(x: x(value) - 2, y: -6)
                ForEach([bands.low, bands.healthyTop, bands.high], id: \.self) { v in
                    Text(IndexBands.number(v))
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.ink2)
                        .fixedSize()
                        .position(x: x(v), y: 28)
                }
            }
        }
        .frame(height: 40)
        .accessibilityElement()
        .accessibilityLabel("\(name) \(value.formatted(.number.precision(.fractionLength(1)))), bands at \(IndexBands.number(bands.low)), \(IndexBands.number(bands.healthyTop)) and \(IndexBands.number(bands.high))")
    }
}

// MARK: - Charts

/// A smoothed line through readings: a centred moving average over
/// `windowDays`, sampled every few days, so the crayon line is a trend and
/// the readings are dots on both sides of it.
func smoothed(_ points: [TrendPoint], windowDays: Double = 7) -> [TrendPoint] {
    guard let first = points.first?.date, let last = points.last?.date, points.count > 2 else { return points }
    let half = windowDays * 86400 / 2
    let total = last.timeIntervalSince(first)
    let steps = max(2, min(30, Int(total / (3 * 86400))))
    var out: [TrendPoint] = []
    for i in 0...steps {
        let t = first.addingTimeInterval(total * Double(i) / Double(steps))
        let near = points.filter { abs($0.date.timeIntervalSince(t)) <= half }
        let values = near.isEmpty ? [points.min { abs($0.date.timeIntervalSince(t)) < abs($1.date.timeIntervalSince(t)) }!.value] : near.map(\.value)
        out.append(TrendPoint(date: t, value: values.reduce(0, +) / Double(values.count)))
    }
    // End exactly on the latest reading so the circle sits on the line.
    out[out.count - 1] = TrendPoint(date: last, value: points.last!.value)
    return out
}

struct CrayonChart: View {
    let points: [TrendPoint]
    var height: CGFloat = 200
    var unit: String = ""

    /// The reading under the finger while scrubbing.
    @State private var scrubbed: Int?

    var body: some View {
        let line = smoothed(points)
        let values = points.map(\.value)
        let lo = floor((values.min() ?? 0) - 0.2), hi = ceil((values.max() ?? 1) + 0.2)
        let step = Self.gridStep(hi - lo)
        let grid = stride(from: (lo / step).rounded(.up) * step, through: hi, by: step).map { $0 }
        let start = points.first?.date ?? .now, end = points.last?.date ?? .now

        GeometryReader { geo in
            let leftPad: CGFloat = 34, rightPad: CGFloat = 22, bottomPad: CGFloat = 26
            let w = geo.size.width - leftPad - rightPad, h = geo.size.height - bottomPad - 8
            let span = max(end.timeIntervalSince(start), 1)
            let pt: (TrendPoint) -> CGPoint = { p in
                CGPoint(x: leftPad + w * CGFloat(p.date.timeIntervalSince(start) / span),
                        y: 8 + h * CGFloat((hi - p.value) / max(hi - lo, 0.001)))
            }
            ZStack(alignment: .topLeading) {
                ForEach(grid, id: \.self) { g in
                    let y = 8 + h * CGFloat((hi - g) / max(hi - lo, 0.001))
                    Rectangle().fill(Color.rule).frame(width: w + rightPad, height: 1).offset(x: leftPad, y: y)
                    Text(g.formatted(.number.precision(.fractionLength(step < 1 ? 1 : 0))))
                        .font(.footnote.weight(.medium)).foregroundStyle(.ink3)
                        .offset(y: y - 9)
                }
                ForEach(Self.dateTicks(start, end), id: \.date) { tick in
                    Text(tick.label)
                        .font(.footnote.weight(.medium)).foregroundStyle(.ink3)
                        .fixedSize()
                        .offset(x: leftPad + w * CGFloat(tick.date.timeIntervalSince(start) / span), y: h + 14)
                }
                Canvas { ctx, _ in
                    for p in points {
                        let c = pt(p)
                        ctx.fill(Path(ellipseIn: CGRect(x: c.x - 2.4, y: c.y - 2.4, width: 4.8, height: 4.8)),
                                 with: .color(.crayon.opacity(0.45)))
                    }
                }
                Canvas { ctx, _ in
                    var path = Path()
                    let pts = line.map(pt)
                    guard let first = pts.first else { return }
                    path.move(to: first)
                    for i in 1..<pts.count {
                        let mid = CGPoint(x: (pts[i - 1].x + pts[i].x) / 2, y: (pts[i - 1].y + pts[i].y) / 2)
                        path.addQuadCurve(to: mid, control: pts[i - 1])
                    }
                    path.addLine(to: pts.last!)
                    ctx.stroke(path, with: .color(.crayon), style: StrokeStyle(lineWidth: 3.6, lineCap: .round, lineJoin: .round))
                    // The latest reading, circled by hand.
                    let c = pts.last!
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 3.6, y: c.y - 3.6, width: 7.2, height: 7.2)), with: .color(.crayon))
                    var ring = Path()
                    ring.addArc(center: CGPoint(x: c.x + 1, y: c.y), radius: 11, startAngle: .degrees(-100), endAngle: .degrees(250), clockwise: false)
                    ctx.stroke(ring, with: .color(.crayon), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                }
                .crayon(3, scale: 26)

                if let i = scrubbed, points.indices.contains(i) {
                    let c = pt(points[i])
                    Rectangle().fill(Color.ink2)
                        .frame(width: 1.5, height: h + 8)
                        .offset(x: c.x - 0.75)
                    Circle().fill(Color.ink)
                        .overlay(Circle().stroke(Color.ground, lineWidth: 2))
                        .frame(width: 11, height: 11)
                        .offset(x: c.x - 5.5, y: c.y - 5.5)
                    Text("\(valueText(points[i].value)) · \(points[i].date.formatted(.dateTime.day().month(.abbreviated).year()))")
                        .font(.system(.footnote, design: .rounded, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(.ink)
                        .fixedSize()
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(Color.raised, in: .capsule)
                        .overlay(Capsule().strokeBorder(Color.rule, lineWidth: 1))
                        .position(x: min(max(c.x, 92), geo.size.width - 92), y: -14)
                }
            }
            .contentShape(.rect)
            // Slide sideways (or hold still) to read any day; up and down still scrolls the page.
            .gesture(ScrubGesture(pan: true) { x in scrub(to: x, leftPad: leftPad, width: w) })
            .gesture(ScrubGesture(pan: false) { x in scrub(to: x, leftPad: leftPad, width: w) })
        }
        .frame(height: height)
        .sensoryFeedback(.selection, trigger: scrubbed) { _, new in new != nil }
        .accessibilityElement()
        .accessibilityLabel(accessibilitySummary)
    }

    /// Picks the reading nearest to the finger; nil ends the scrub.
    private func scrub(to x: CGFloat?, leftPad: CGFloat, width: CGFloat) {
        guard let x, let start = points.first?.date, let end = points.last?.date, width > 0 else {
            scrubbed = nil
            return
        }
        let fraction = Double(min(max((x - leftPad) / width, 0), 1))
        let date = start.addingTimeInterval(end.timeIntervalSince(start) * fraction)
        let nearest = points.indices.min {
            abs(points[$0].date.timeIntervalSince(date)) < abs(points[$1].date.timeIntervalSince(date))
        }
        if nearest != scrubbed { scrubbed = nearest }
    }

    private func valueText(_ value: Double) -> String {
        let number = value.formatted(.number.precision(.fractionLength(1)))
        if unit.isEmpty { return number }
        return unit == "%" ? number + "%" : number + " " + unit
    }

    private var accessibilitySummary: String {
        guard let first = points.first, let last = points.last else { return "No readings" }
        return "\(points.count) readings, from \(first.value.formatted(.number.precision(.fractionLength(1)))) to \(last.value.formatted(.number.precision(.fractionLength(1)))) \(unit)"
    }

    static func gridStep(_ range: Double) -> Double {
        switch range {
        case ..<3: return 1
        case ..<8: return 2
        case ..<20: return 5
        default: return 10
        }
    }

    struct DateTick {
        let date: Date
        let label: String
    }

    /// Labels along the bottom, in the unit the span calls for: weeks for a
    /// month or so, months up to a couple of years, years beyond that.
    static func dateTicks(_ start: Date, _ end: Date) -> [DateTick] {
        let cal = Calendar.current
        let days = (cal.dateComponents([.day], from: start, to: end).day ?? 0)
        let months = cal.dateComponents([.month], from: start, to: end).month ?? 0
        var ticks: [DateTick] = []

        if months >= 30 {
            let years = cal.component(.year, from: end) - cal.component(.year, from: start)
            let every = [1, 2, 5, 10, 20, 50].first { years / $0 <= 5 } ?? 100
            var year = cal.component(.year, from: start)
            year += (every - year % every) % every
            while let d = cal.date(from: DateComponents(year: year, month: 1, day: 1)), d <= end {
                if d >= start { ticks.append(DateTick(date: d, label: String(year))) }
                year += every
            }
            return ticks
        }

        if days <= 45 {
            let every = days <= 28 ? 7 : 14
            var d = cal.startOfDay(for: start)
            if d < start { d = cal.date(byAdding: .day, value: 1, to: d) ?? end }
            while d <= end {
                ticks.append(DateTick(date: d, label: d.formatted(.dateTime.day().month(.abbreviated))))
                d = cal.date(byAdding: .day, value: every, to: d) ?? end.addingTimeInterval(1)
            }
            return ticks
        }

        var d = cal.date(from: cal.dateComponents([.year, .month], from: start)) ?? start
        if d < start { d = cal.date(byAdding: .month, value: 1, to: d) ?? end }
        let every = max(1, months / 4 + (months % 4 == 0 ? 0 : 1))
        while d <= end {
            // The first label in a new year says which year the line walked into.
            let year = cal.component(.year, from: d)
            let label: String
            if cal.component(.month, from: d) == 1 {
                label = d.formatted(.dateTime.year())
            } else if let before = ticks.last, cal.component(.year, from: before.date) != year {
                label = d.formatted(.dateTime.month(.abbreviated).year())
            } else {
                label = d.formatted(.dateTime.month(.abbreviated))
            }
            ticks.append(DateTick(date: d, label: label))
            d = cal.date(byAdding: .month, value: every, to: d) ?? end.addingTimeInterval(1)
        }
        return ticks
    }
}

/// Reports the finger's x while it scrubs a chart, nil when it lifts. As a
/// pan it only begins on sideways movement, so the page under the chart keeps
/// scrolling; as a press it begins when the finger rests.
struct ScrubGesture: UIGestureRecognizerRepresentable {
    let pan: Bool
    let onChange: (CGFloat?) -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let v = pan.velocity(in: pan.view)
            return abs(v.x) > abs(v.y)
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIGestureRecognizer {
        let recognizer: UIGestureRecognizer
        if pan {
            recognizer = UIPanGestureRecognizer()
        } else {
            let press = UILongPressGestureRecognizer()
            press.minimumPressDuration = 0.18
            recognizer = press
        }
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed: onChange(context.converter.localLocation.x)
        default: onChange(nil)
        }
    }
}

struct Sparkline: View {
    let points: [TrendPoint]
    var body: some View {
        Canvas { ctx, size in
            let line = smoothed(points, windowDays: 21)
            guard line.count > 1, let lo = line.map(\.value).min(), let hi = line.map(\.value).max(),
                  let start = line.first?.date, let end = line.last?.date else { return }
            let span = max(end.timeIntervalSince(start), 1)
            // A flat metric stays a flat line in the middle.
            let range = max(hi - lo, 1.5)
            let mid = (hi + lo) / 2
            var path = Path()
            for (i, p) in line.enumerated() {
                let c = CGPoint(x: 2 + (size.width - 4) * CGFloat(p.date.timeIntervalSince(start) / span),
                                y: size.height / 2 - (size.height - 6) * CGFloat((p.value - mid) / range))
                i == 0 ? path.move(to: c) : path.addLine(to: c)
            }
            ctx.stroke(path, with: .color(.crayon), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 72, height: 26)
        .crayon(1.4, scale: 12)
        .accessibilityHidden(true)
    }
}

// MARK: - Range picker

struct RangePicker: View {
    @Binding var range: TrendRange

    var body: some View {
        HStack(spacing: 4) {
            ForEach(TrendRange.allCases) { r in
                Button {
                    range = r
                } label: {
                    Text(r.title)
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(range == r ? Color.onCrayon : Color.ink2)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(range == r ? Color.crayon : .clear, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(range == r ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Color.raised, in: .capsule)
        .overlay(Capsule().strokeBorder(Color.rule, lineWidth: 1))
        .sensoryFeedback(.selection, trigger: range)
        .animation(.snappy(duration: 0.25), value: range)
    }
}
