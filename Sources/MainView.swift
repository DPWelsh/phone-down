import AVFoundation
import SwiftUI

struct MainView: View {
    @ObservedObject var state: AppState
    let session: AVCaptureSession

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HeroCard(state: state)
                StatsRow(state: state)
                PickupsCard(state: state)
                CameraCard(state: state, session: session)
                VoiceRow(state: state)
                Text("Frames are read in memory and dropped. Nothing is recorded or sent anywhere.")
                    .font(Brand.body(11)).foregroundStyle(Brand.cloud.opacity(0.4))
                    .padding(.horizontal, 4)
            }
            .padding(.horizontal, 20).padding(.top, 36).padding(.bottom, 22)
        }
        .scrollIndicators(.never)
        .background(Brand.core)
        .foregroundStyle(Brand.cloud)
        .frame(minWidth: 460, idealWidth: 460, maxWidth: 560, minHeight: 560, idealHeight: 640)
        .preferredColorScheme(.dark)
    }
}

private struct Card<Content: View>: View {
    var fill: Color = Brand.cloud.opacity(0.05)
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Brand.cloud.opacity(0.08), lineWidth: 1))
    }
}

// MARK: - The big status

private struct HeroCard: View {
    @ObservedObject var state: AppState

    private var kicker: String {
        switch state.mode {
        case .starting: return "Starting"
        case .watching: return "Watching"
        case .onPhone: return state.nudged ? "On your phone" : "Phone spotted"
        case .paused: return "Paused"
        case .noCamera: return "Camera off"
        case .asleep: return "Screen asleep"
        }
    }

    private var headline: String {
        switch state.mode {
        case .starting: return "Waking the camera."
        case .watching: return "Eyes on the work."
        case .onPhone: return state.nudged ? "Phone down." : "Phone spotted."
        case .paused: return "Off the clock."
        case .noCamera: return "Can't see you."
        case .asleep: return "Screen's asleep."
        }
    }

    private var detail: String {
        switch state.mode {
        case .starting: return "One moment."
        case .watching: return state.reason + "."
        case .onPhone:
            if !state.nudged { return "Chime at \(shortClock(Tuning.chimeAfter)). Touch the Mac or put it down." }
            if !state.voiceOn { return "Voice is off. Touch the Mac or put it down." }
            return state.phoneSeconds < Tuning.voiceAfter
                ? "It'll say it out loud at \(shortClock(Tuning.voiceAfter))."
                : "Saying it every \(Int(Tuning.voiceEvery))s until you put it down."
        case .paused:
            guard let until = state.pausedUntil else { return "" }
            return "Watching again at \(until.formatted(date: Calendar.current.isDateInToday(until) ? .omitted : .abbreviated, time: .shortened))."
        case .noCamera: return "Turn on Phone Down in System Settings → Privacy & Security → Camera."
        case .asleep: return "Watching again when the screen wakes."
        }
    }

    private var fill: Color {
        switch state.mode {
        case .onPhone: return Brand.blackberry
        case .paused: return Brand.indigo
        default: return Brand.cloud.opacity(0.05)
        }
    }

    private var dot: Color {
        switch state.mode {
        case .watching: return Brand.prompt
        case .onPhone: return Brand.cloud
        default: return Brand.cloud.opacity(0.35)
        }
    }

    var body: some View {
        Card(fill: fill) {
            HStack(spacing: 8) {
                Circle().fill(dot).frame(width: 8, height: 8)
                Kicker(text: kicker)
            }
            Text(headline)
                .font(Brand.headline(44)).tracking(-2)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            if state.mode == .onPhone {
                Text(shortClock(state.phoneSeconds)).font(Brand.mono(54, bold: true)).monospacedDigit()
            }
            Text(detail).font(Brand.body(14)).foregroundStyle(Brand.cloud.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
            controls.padding(.top, 4)
        }
        .animation(.easeOut(duration: 0.2), value: state.mode)
    }

    @ViewBuilder private var controls: some View {
        switch state.mode {
        case .paused:
            Button("Resume watching") { state.resume() }.buttonStyle(PillButton(primary: true))
        case .noCamera:
            Button("Open Camera settings") { state.allowCamera() }.buttonStyle(PillButton(primary: true))
        case .watching, .onPhone:
            HStack(spacing: 8) {
                Button("Pause 30 min") { state.pause(30 * 60) }.buttonStyle(PillButton())
                Button("Pause 1 hour") { state.pause(60 * 60) }.buttonStyle(PillButton())
                Button("Until tomorrow") { state.pauseUntilTomorrow() }.buttonStyle(PillButton())
            }
        case .starting, .asleep:
            EmptyView()
        }
    }
}

// MARK: - Today in numbers

private struct StatsRow: View {
    @ObservedObject var state: AppState
    var body: some View {
        HStack(spacing: 10) {
            stat("\(state.pickups.count)", state.pickups.count == 1 ? "pickup today" : "pickups today")
            stat(clock(state.total), "on the phone")
            stat(state.longest > 0 ? clock(state.longest) : "–", "longest")
        }
    }
    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(Brand.mono(26, bold: true)).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(Brand.body(12)).foregroundStyle(Brand.cloud.opacity(0.55))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Brand.cloud.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Brand.cloud.opacity(0.08), lineWidth: 1))
    }
}

// MARK: - Each pickup

private struct PickupsCard: View {
    @ObservedObject var state: AppState
    var body: some View {
        Card {
            Kicker(text: "Today's pickups")
            if state.pickups.isEmpty {
                Text("None yet. Keep it that way.").font(Brand.body(14)).foregroundStyle(Brand.cloud.opacity(0.6))
            } else {
                let longest = max(state.longest, 1)
                VStack(spacing: 8) {
                    ForEach(state.pickups.reversed()) { p in
                        HStack(spacing: 12) {
                            Text(p.start.formatted(date: .omitted, time: .shortened))
                                .font(Brand.mono(13)).foregroundStyle(Brand.cloud.opacity(0.7))
                                .frame(width: 74, alignment: .leading)
                            GeometryReader { g in
                                Capsule().fill(Brand.prompt)
                                    .frame(width: max(6, g.size.width * p.seconds / longest), height: 6)
                                    .frame(maxHeight: .infinity, alignment: .center)
                            }
                            .frame(height: 14)
                            Text(clock(p.seconds)).font(Brand.mono(13, bold: true))
                                .frame(width: 70, alignment: .trailing)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - The camera, folded away by default

private struct CameraCard: View {
    @ObservedObject var state: AppState
    let session: AVCaptureSession
    var body: some View {
        Card {
            Button {
                state.showCamera.toggle()
            } label: {
                HStack {
                    Kicker(text: "What the camera sees")
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Brand.cloud.opacity(0.55))
                        .rotationEffect(.degrees(state.showCamera ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if state.showCamera {
                CameraPreview(session: session)
                    .frame(height: 230)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                SignalsView(model: state.live)
            }
        }
    }
}

private struct VoiceRow: View {
    @ObservedObject var state: AppState
    var body: some View {
        Toggle(isOn: Binding(get: { state.voiceOn }, set: { state.setVoice($0) })) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Say \u{201C}Phone down\u{201D} out loud").font(Brand.body(14, weight: .medium))
                Text("Your eyes are on the phone, so the sound is what reaches you.")
                    .font(Brand.body(12)).foregroundStyle(Brand.cloud.opacity(0.55))
            }
        }
        .toggleStyle(.switch)
        .tint(Brand.prompt)
        .padding(.horizontal, 4)
    }
}
