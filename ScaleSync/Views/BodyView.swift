//
//  BodyView.swift
//  ScaleSync
//
//  One reading's body composition: the whole weight as a crayon column split
//  into fat, muscle, bone and the rest, then every number. Apple Health is
//  only mentioned when the reading hasn't reached it.
//

import SwiftUI

struct BodyView: View {
    let measurement: ScaleMeasurement
    @AppStorage("heightCm") private var heightCm = 0.0
    @AppStorage(Sex.defaultsKey) private var sexRaw = ""
    @AppStorage("myUserSlot") private var myUserSlot = 0
    @AppStorage(UserProfiles.defaultsKey) private var userNamesJSON = "{}"

    private var title: String {
        let cal = Calendar.current
        if cal.isDateInToday(measurement.date) { return "Today's body" }
        if cal.isDateInYesterday(measurement.date) { return "Yesterday's body" }
        return "\(measurement.date.formatted(.dateTime.weekday(.wide)))'s body"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.screenTitle).tracking(-0.6)
                Text(meta)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.ink2)
                    .monospacedDigit()
                    .padding(.top, Space.xs)

                if let c = Composition(measurement) {
                    CompositionColumn(composition: c)
                        .padding(.top, Space.xxl - 4)
                }

                VStack(spacing: 0) {
                    if let fat = measurement.fatPercent {
                        row("Body fat", value: percent(fat))
                    }
                    if let lean = measurement.leanBodyMassKg {
                        row("Lean mass", value: Units.weightString(lean))
                    }
                    if let bmi = measurement.bmi(heightCm: heightCm),
                       let index = measurement.massIndexes(heightCm: heightCm) {
                        // BMI can't tell muscle from fat; its two halves can.
                        if let sex = Sex(rawValue: sexRaw) {
                            let bands = IndexBands.fatMass(sex: sex)
                            VStack(alignment: .leading, spacing: 10) {
                                row("Fat mass index", detail: bands.sentence(for: index.fat),
                                    value: one(index.fat), rule: false)
                                IndexBand(name: "Fat mass index", value: index.fat, bands: bands)
                                    .padding(.bottom, Space.xs)
                            }
                            .overlay(alignment: .top) { Hairline() }
                        } else {
                            row("Fat mass index", detail: "choose your sex in Household for the healthy band",
                                value: one(index.fat))
                        }
                        row("Fat-free mass index", detail: "muscle, bone, organs and water for your height",
                            value: one(index.fatFree))
                        row("BMI", detail: "the two added up", value: one(bmi))
                    } else if let bmi = measurement.bmi(heightCm: heightCm) {
                        VStack(alignment: .leading, spacing: 10) {
                            row("BMI", detail: IndexBands.bmi.sentence(for: bmi), value: one(bmi), rule: false)
                            IndexBand(name: "BMI", value: bmi, bands: .bmi)
                                .padding(.bottom, Space.xs)
                        }
                        .overlay(alignment: .top) { Hairline() }
                    } else {
                        row("BMI", detail: "add your height in Household", value: "–")
                    }
                    if let water = measurement.waterPercent {
                        row("Water", detail: "overlaps muscle, so it's not in the column", value: percent(water))
                    }
                    if let kcal = measurement.kcal, kcal > 0 {
                        row("Daily energy", detail: "what the scale estimates you burn",
                            value: "\(kcal.formatted()) kcal")
                    }
                    Hairline()
                }
                .padding(.top, Space.xxl)

                if notInHealth {
                    Text("This reading hasn't reached Apple Health yet.")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.ink2)
                        .padding(.top, Space.m)
                }
            }
            .padding(.horizontal, Space.margin)
            .padding(.bottom, Space.rest)
        }
        .background(Color.ground)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func one(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)))
    }

    private var meta: String {
        var parts = [measurement.date.formatted(date: .omitted, time: .shortened)]
        // Your own name goes without saying; someone else's reading says whose.
        if measurement.userId > 0 && myUserSlot > 0 && measurement.userId != myUserSlot {
            parts.append(UserProfiles.displayName(slot: measurement.userId, json: userNamesJSON))
        }
        if measurement.source == "csv" { parts.append("from VitaDock") }
        return parts.joined(separator: " · ")
    }

    /// Only this phone's own readings go to Apple Health, and a fresh one
    /// gets a moment to arrive before anything is said about it.
    private var notInHealth: Bool {
        let mine = myUserSlot == 0 ? !Household.isGuest(measurement.userId) : measurement.userId == myUserSlot
        return mine && !measurement.healthSynced && measurement.date < Date.now.addingTimeInterval(-120)
    }

    private func row(_ title: String, detail: String? = nil, value: String, rule: Bool = true) -> some View {
        HStack(spacing: Space.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body)
                if let detail {
                    Text(detail).font(.footnote.weight(.medium)).foregroundStyle(.ink2)
                }
            }
            Spacer(minLength: Space.s)
            Text(value)
                .font(.system(.body, design: .rounded, weight: .semibold))
                .monospacedDigit()
        }
        .frame(minHeight: 56)
        .overlay(alignment: .top) { if rule { Hairline() } }
        .accessibilityElement(children: .combine)
    }
}
