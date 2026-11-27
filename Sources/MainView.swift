import AVFoundation
import SwiftUI

struct MainView: View {
    @ObservedObject var state: AppState
    let session: AVCaptureSession

    var body: some View {
        ScrollView {
            MainContent(state: state, session: session)
        }
        .scrollIndicators(.never)
        .background(Brand.ground)
        .frame(minWidth: 520, idealWidth: 520, maxWidth: 620, minHeight: 560, idealHeight: 700)
        .preferredColorScheme(.light)
    }
}

/// Everything in the window, outside the scroll view (so it can also be rendered to a picture).
struct MainContent: View {
    @ObservedObject var state: AppState
    let session: AVCaptureSession

    var body: some View {
            VStack(spacing: 0) {
                TopBar()
                Hero(state: state)
                VStack(spacing: 0) {
                    Rule(width: 2)
                    StatsRow(state: state)
                    Rule()
                    PickupsSection(state: state)
                    Rule()
                    CameraSection(state: state, session: session)
                    Rule()
                    VoiceRow(state: state)
                    Rule(width: 2)
                    Text("Frames are read in memory and dropped. Nothing is recorded or sent anywhere.")
                        .font(Brand.body(14)).foregroundStyle(Brand.inkMuted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 12)
                }
                .padding(.horizontal, 28).padding(.top, 22).padding(.bottom, 24)
            }
            .background(Brand.ground)
            .foregroundStyle(Brand.ink)
    }
}

private struct Rule: View {
    var width: CGFloat = 1
    var body: some View { Rectangle().fill(width > 1 ? Brand.ink : Brand.rule).frame(height: width) }
}

/// The wordmark, top centre, level with the window buttons.
private struct TopBar: View {
    var body: some View {
        Group {
            if let mark = Brand.wordmark {
                Image(nsImage: mark).resizable().interpolation(.none).scaledToFit().frame(height: 13)
            } else {
                Text("Phone Down").font(Brand.body(15, .semibold))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 34)
        .padding(.top, 2)
    }
}

// MARK: - The scan room: the big status on a white panel under the light

private struct Hero: View {
    @ObservedObject var state: AppState
    private var found: Bool { state.mode == .onPhone }

    private var label: String {
        switch state.mode {
        case .starting: return "Starting"
        case .watching: return "Watching"
        case .onPhone: return state.nudged ? "On your phone" : "Phone spotted"
        case .paused: return "Paused"
        case .noCamera: return "Camera off"
        case .asleep: return "Screen asleep"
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
                ? "It says it out loud at \(shortClock(Tuning.voiceAfter))."
                : "Saying it every \(Int(Tuning.voiceEvery))s until you put it down."
        case .paused:
            guard let until = state.pausedUntil else { return "" }
            return "Watching again at \(until.formatted(date: Calendar.current.isDateInToday(until) ? .omitted : .abbreviated, time: .shortened))."
        case .noCamera: return "Turn on Phone Down in System Settings, Privacy & Security, Camera."
        case .asleep: return "Watching again when the screen wakes."
        }
    }

    var body: some View {
        ZStack {
            Tiles().opacity(0.4)
            // UV is light only: a glow under the panel while the phone is in view.
            if found {
                RadialGradient(colors: [Brand.uv.opacity(0.55), Brand.uv.opacity(0)], center: .center, startRadius: 10, endRadius: 300)
                    .blendMode(.multiply)
            }
            panel
                .padding(.horizontal, 28).padding(.vertical, 26)
        }
        .animation(.easeOut(duration: 0.25), value: found)
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Rectangle().fill(found ? Brand.find : (state.mode == .watching ? Brand.ink : Brand.inkMuted.opacity(0.4)))
                    .frame(width: 8, height: 8)
                Text(label).font(Brand.body(16, .semibold)).foregroundStyle(Brand.inkMuted)
            }
            headline
            if found {
                Text(shortClock(state.phoneSeconds))
                    .font(Brand.pixel(80)).monospacedDigit()
            }
            Text(detail).font(Brand.body(18)).foregroundStyle(Brand.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            controls.padding(.top, 4)
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Rectangle().fill(Brand.panel))
        .overlay {
            if found { Brackets(arm: 22, width: 5).fill(Brand.find).padding(-11) }
        }
    }

    /// Scanline once a screen. The one green highlighter touch sits behind "WORK." while all is well.
    @ViewBuilder private var headline: some View {
        switch state.mode {
        case .watching:
            HStack(spacing: 0) {
                Text("EYES ON THE ")
                Text("WORK.").background(alignment: .bottom) {
                    Rectangle().fill(Brand.green).frame(height: 20).offset(y: 3)
                }
            }
            .font(Brand.headline(40))
        default:
            Text(headlineText).font(Brand.headline(40)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var headlineText: String {
        switch state.mode {
        case .starting: return "WAKING UP."
        case .watching: return "EYES ON THE WORK."
        case .onPhone: return state.nudged ? "PHONE DOWN." : "PHONE SPOTTED."
        case .paused: return "OFF THE CLOCK."
        case .noCamera: return "CAN'T SEE YOU."
        case .asleep: return "SCREEN ASLEEP."
        }
    }

    @ViewBuilder private var controls: some View {
        switch state.mode {
        case .paused:
            Button("Resume watching") { state.resume() }.buttonStyle(SquareButton(primary: true))
        case .noCamera:
            Button("Open Camera settings") { state.allowCamera() }.buttonStyle(SquareButton(primary: true))
        case .watching, .onPhone:
            HStack(spacing: 8) {
                Button("Pause 30 min") { state.pause(30 * 60) }.buttonStyle(SquareButton())
                Button("Pause 1 hour") { state.pause(60 * 60) }.buttonStyle(SquareButton())
                Button("Until tomorrow") { state.pauseUntilTomorrow() }.buttonStyle(SquareButton())
            }
        case .starting, .asleep:
            EmptyView()
        }
    }
}

// MARK: - Today in numbers, one ruled row

private struct StatsRow: View {
    @ObservedObject var state: AppState
    var body: some View {
        HStack(spacing: 0) {
            stat("\(state.pickups.count)", state.pickups.count == 1 ? "pickup today" : "pickups today")
            Rectangle().fill(Brand.rule).frame(width: 1)
            stat(clock(state.total), "on the phone").padding(.leading, 16)
            Rectangle().fill(Brand.rule).frame(width: 1)
            stat(state.longest > 0 ? clock(state.longest) : "–", "longest").padding(.leading, 16)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 14)
    }
    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(Brand.body(34, .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(Brand.body(15)).foregroundStyle(Brand.inkMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Each pickup

private struct PickupsSection: View {
    @ObservedObject var state: AppState
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Today's pickups").font(Brand.body(18, .semibold)).padding(.vertical, 12)
            if state.pickups.isEmpty {
                Text("None yet. Keep it that way.").font(Brand.body(17)).foregroundStyle(Brand.inkMuted).padding(.bottom, 14)
            } else {
                let longest = max(state.longest, 1)
                ForEach(state.pickups.reversed()) { p in
                    Rule()
                    HStack(spacing: 14) {
                        Text(p.start.formatted(date: .omitted, time: .shortened))
                            .font(Brand.body(17)).foregroundStyle(Brand.inkMuted).monospacedDigit()
                            .frame(width: 76, alignment: .leading)
                        GeometryReader { g in
                            Rectangle().fill(Brand.ink)
                                .frame(width: max(6, g.size.width * p.seconds / longest), height: 6)
                                .frame(maxHeight: .infinity, alignment: .center)
                        }
                        .frame(height: 14)
                        Text(clock(p.seconds)).font(Brand.body(17, .bold)).monospacedDigit()
                            .frame(width: 70, alignment: .trailing)
                    }
                    .padding(.vertical, 9)
                }
            }
        }
    }
}

// MARK: - The camera, folded away by default

private struct CameraSection: View {
    @ObservedObject var state: AppState
    let session: AVCaptureSession
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                state.showCamera.toggle()
            } label: {
                HStack {
                    Text("What the camera sees").font(Brand.body(18, .semibold))
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .rotationEffect(.degrees(state.showCamera ? 180 : 0))
                }
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if state.showCamera {
                CameraPreview(session: session).frame(height: 250)
                SignalsView(model: state.live).padding(.bottom, 14)
            }
        }
    }
}

private struct VoiceRow: View {
    @ObservedObject var state: AppState
    var body: some View {
        Toggle(isOn: Binding(get: { state.voiceOn }, set: { state.setVoice($0) })) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Say \u{201C}Phone down\u{201D} out loud").font(Brand.body(18, .semibold))
                Text("Your eyes are on the phone, so the sound is what reaches you.")
                    .font(Brand.body(15)).foregroundStyle(Brand.inkMuted)
            }
        }
        .toggleStyle(SquareToggle())
        .padding(.vertical, 12)
    }
}
