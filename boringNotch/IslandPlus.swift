// Boring Notch Plus • local modifications to TheBoredTeam/boring.notch 2.7.3, GPL-3.0
import Foundation

struct IslandClock: Codable, Equatable {
    var end: Date?
    var paused: TimeInterval?
    var total: TimeInterval = 0
    var finished = false
    var alarm = false
    var active: Bool { end != nil || paused != nil || finished }
    func left(_ now: Date = Date()) -> TimeInterval { max(0, end?.timeIntervalSince(now) ?? paused ?? 0) }
    mutating func start(_ seconds: TimeInterval, now: Date = Date(), alarm: Bool = false) {
        self = IslandClock(end: now.addingTimeInterval(seconds), total: seconds, alarm: alarm)
    }
    mutating func toggle(_ now: Date = Date()) {
        if let paused { end = now.addingTimeInterval(paused); self.paused = nil }
        else if end != nil, left(now) > 0 { paused = left(now); end = nil }
    }
    mutating func extend() {
        if let end { self.end = end.addingTimeInterval(60) }
        else if let paused { self.paused = paused + 60 }
        else { return }
        total += 60
    }
    mutating func expire(_ now: Date = Date()) -> Bool {
        guard let end, end <= now else { return false }
        self.end = nil
        finished = true
        return true
    }
    static func format(_ duration: TimeInterval) -> String {
        let n = max(0, Int(ceil(duration)))
        return n >= 3600 ? String(format: "%d:%02d:%02d", n/3600, n/60%60, n%60) : String(format: "%02d:%02d", n/60, n%60)
    }
    static func next(_ hour: Int, _ minute: Int, now: Date = Date(), calendar: Calendar = .current) -> Date? {
        calendar.nextDate(after: now, matching: DateComponents(hour: hour, minute: minute, second: 0), matchingPolicy: .nextTime)
    }
}

struct IslandBadges {
    var previous: [String:Int]?
    mutating func changes(_ current: [String:Int]) -> [String] {
        defer { previous = current }
        guard let previous else { return [] }
        return current.keys.filter { current[$0,default:0] > previous[$0,default:0] }.sorted()
    }
}

import SwiftUI
import Defaults

@MainActor final class IslandPlus: ObservableObject {
    static let shared = IslandPlus()
    @Published private(set) var clock: IslandClock
    @Published var watching: Bool { didSet {
        UserDefaults.standard.set(watching, forKey: "plus.watch")
        if !watching { clearMessages() }
        watch()
    }}
    @Published var status = "未开启"
    @Published var badges = [String:Int]()
    @Published var peek: String?
    @Published var locked = false { didSet {
        if locked { clearMessages() }
        watch()
    }}
    @Published var minutes = 25
    @Published var alarmMode = false
    @Published var hour = Calendar.current.component(.hour, from: Date().addingTimeInterval(1800))
    @Published var minute = Calendar.current.component(.minute, from: Date().addingTimeInterval(1800))
    private var comparison = IslandBadges()
    private var monitor: Task<Void,Never>?
    private var hide: Task<Void,Never>?
    private var ticker: Timer?
    private var sound: NSSound?
    private let storage = "plus.clock.v1"
    var hasDisplay: Bool { clock.active || peek != nil }
    private init() {
        let d = UserDefaults.standard
        watching = d.bool(forKey: "plus.watch")
        clock = d.data(forKey: storage).flatMap { try? JSONDecoder().decode(IslandClock.self, from:$0) } ?? IslandClock()
        NotificationCenter.default.addObserver(forName:NSNotification.Name.NSSystemClockDidChange, object:nil, queue:.main) { [weak self] _ in
            Task { @MainActor in self?.save() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName:NSWorkspace.didWakeNotification, object:nil, queue:.main) { [weak self] _ in
            Task { @MainActor in self?.save() }
        }
        save()
        watch()
    }
    func start() {
        guard !clock.active else { return }
        if alarmMode {
            let now = Date()
            guard let due = IslandClock.next(hour, minute, now: now) else { return }
            clock.start(due.timeIntervalSince(now), now:now, alarm:true)
        } else { clock.start(Double(minutes * 60)) }
        save()
    }
    func toggle() { clock.toggle(); save() }
    func extend() { clock.extend(); save() }
    func stop() { sound?.stop(); clock = IslandClock(); save() }
    func snooze() { stop(); clock.start(300); save() }
    private func save() {
        ticker?.invalidate()
        ticker = nil
        if clock.expire(), UserDefaults.standard.object(forKey:"plus.sound") as? Bool != false {
            sound = NSSound(named: "Glass")
            sound?.play()
        }
        UserDefaults.standard.set(try? JSONEncoder().encode(clock), forKey:storage)
        if let end = clock.end {
            let t = Timer(fire:end, interval:0, repeats:false) { [weak self] _ in
                Task { @MainActor in self?.save() }
            }
            RunLoop.main.add(t, forMode:.common)
            ticker = t
        }
    }
    func announce(_ message:String) {
        guard !locked else { return }
        hide?.cancel()
        withAnimation(.smooth) { peek = message }
        hide = Task {
            try? await Task.sleep(for:.seconds(6))
            if !Task.isCancelled { withAnimation(.smooth) { peek = nil } }
        }
    }
    private func clearMessages() {
        hide?.cancel(); peek = nil; badges = [:]; comparison = IslandBadges()
    }
    func requestAccess() {
        XPCHelperClient.shared.requestAccessibilityAuthorization()
        if let url = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") { NSWorkspace.shared.open(url) }
    }
    private func watch() {
        monitor?.cancel()
        guard watching, !locked else { status = "未开启"; return }
        status = "正在检查权限…"
        monitor = Task {
            while !Task.isCancelled {
                let result = await XPCHelperClient.shared.chatBadges()
                if Task.isCancelled { return }
                if let result {
                    let changed = comparison.changes(result)
                    let unread = result.filter { $0.value > 0 }
                    if badges != unread { badges = unread }
                    let next = result.isEmpty ? "未找到支持的程序坞应用" : "已连接 · \(result.count) 个应用"
                    if next != status { status = next }
                    if let name = changed.first {
                        announce(changed.count > 1 ? "\(changed.count) 个应用" : name)
                    }
                } else {
                    if status != "需辅助功能权限" { clearMessages(); status = "需辅助功能权限" }
                }
                try? await Task.sleep(for:.seconds(3))
            }
        }
    }
}

private let melon = Color(red:0.41, green:0.94, blue:0.78)
private let peach = Color(red:1, green:0.69, blue:0.46)

// The existing black notch is the cat. Only the eyes and the end of its tail catch light.
private let honey = Color(red:1.0, green:0.81, blue:0.42)

struct IslandTail: Shape {
    var sway: CGFloat
    var animatableData: CGFloat {
        get { sway }
        set { sway = newValue }
    }
    func path(in r:CGRect) -> Path {
        var p = Path()
        p.move(to:CGPoint(x:33,y:16))
        p.addCurve(to:CGPoint(x:10,y:13), control1:CGPoint(x:26,y:13+sway*2), control2:CGPoint(x:15,y:23))
        p.addCurve(to:CGPoint(x:15+sway*3,y:6-sway*2), control1:CGPoint(x:7,y:8), control2:CGPoint(x:11+sway*2,y:3-sway*2))
        return p
    }
}
struct IslandTailView: View {
    let reacting:Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var sway:CGFloat = 0
    var body: some View {
        IslandTail(sway: reduce ? 0 : reacting ? 1 : sway)
            .stroke(LinearGradient(stops:[.init(color:honey,location:0),.init(color:honey.opacity(0.82),location:0.27),.init(color:honey.opacity(0.28),location:0.64),.init(color:.clear,location:1)],startPoint:.leading,endPoint:.trailing),style:StrokeStyle(lineWidth:2.8,lineCap:.round))
            .frame(width:34,height:22)
            .animation(.easeInOut(duration:0.35),value:reacting)
            .task(id:reduce) {
                guard !reduce else {return}
                while !Task.isCancelled {
                    do {
                        try await Task.sleep(for:.seconds(Double.random(in:5...11)))
                        for move:CGFloat in [-0.9,0.8,-0.25,0] {
                            withAnimation(.easeInOut(duration:0.6)) { sway = move }
                            try await Task.sleep(for:.milliseconds(615))
                        }
                    } catch { return }
                }
            }.accessibilityHidden(true)
    }
}

// The eyelid moves over a full-size iris. Its lower edge becomes the sleeping arc.
struct CatEyelid: Shape {
    var closed: CGFloat
    var outline: Bool
    var animatableData: CGFloat {
        get { closed }
        set { closed = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let t = min(1, max(0, closed))
        let y = rect.height * (0.41 * t - 0.07)
        let depth = rect.height * (0.70 * t - 0.12)
        var path = Path()
        path.move(to: CGPoint(x: 0, y: y))
        path.addQuadCurve(to: CGPoint(x: rect.width, y: y),
                          control: CGPoint(x: rect.midX, y: y + depth))
        if !outline {
            let bottom = rect.height * (0.55 - 0.21 * t)
            let curve = rect.height * (1.65 - 1.07 * t)
            path.addLine(to: CGPoint(x: rect.width, y: bottom))
            path.addQuadCurve(to: CGPoint(x: 0, y: bottom),
                              control: CGPoint(x: rect.midX, y: bottom + curve))
            path.closeSubpath()
        }
        return path
    }
}

struct IslandEye: View, Animatable {
    var closed: CGFloat
    var curious: Bool
    var dx: CGFloat
    var dy: CGFloat
    var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(closed, .init(dx, dy)) }
        set { closed = newValue.first; dx = newValue.second.first; dy = newValue.second.second }
    }
    var body: some View {
        let t = min(1, max(0, closed))
        let fold = min(1, max(0, (t - 0.52) / 0.48))
        ZStack {
            ZStack {
                Ellipse().fill(LinearGradient(colors: [honey, Color(red: 1, green: 0.91, blue: 0.61)],
                                              startPoint: .top, endPoint: .bottom))
                Capsule().fill(.black)
                    .frame(width: curious ? 4.6 : 3.6, height: curious ? 8.4 : 7.5)
                    .offset(x: dx * 1.55, y: dy * 1.15)
                Circle().fill(.white).frame(width: 1.8, height: 1.8)
                    .offset(x: dx * 1.55 - 0.95, y: dy * 1.15 - 1.65)
            }
            .clipShape(Ellipse())
            .clipShape(CatEyelid(closed: t, outline: false))

            CatEyelid(closed: t, outline: true)
                .stroke(honey, style: StrokeStyle(lineWidth: 1.65, lineCap: .round))
                .opacity(Double(fold))
        }
        .frame(width: 9.6, height: curious ? 11.4 : 9.8)
    }
}

struct IslandCat: View {
    var reacting: Bool
    var gaze: CGPoint = .zero
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var blink:CGFloat = 1
    @State private var look:CGFloat = 0
    @State private var breathe = false
    var body: some View {
        let curious = reacting && !reduce
        let dx = reduce ? 0 : (curious ? gaze.x : look)
        let dy:CGFloat = curious ? gaze.y : 0
        HStack(spacing:6.5) {
            ForEach(0..<2) { _ in
                IslandEye(closed: reduce ? 0 : 1 - blink, curious: curious, dx: dx, dy: dy)
            }
        }
        .frame(width:34,height:22)
        .offset(y:curious ? -1.25 : (breathe && !reduce ? 0.7:0))
        .animation(.easeOut(duration:0.16), value:reacting)
        .animation(.easeOut(duration:0.12), value:gaze)
        .task(id:reduce) {
            guard !reduce else { return }
            while !Task.isCancelled {
                do {
                    withAnimation(.easeInOut(duration:1.85)) { breathe = true }
                    try await Task.sleep(for:.seconds(1.9))
                    withAnimation(.easeInOut(duration:2.1)) { breathe = false }
                    try await Task.sleep(for:.seconds(2.2))
                } catch {return}
            }
        }
        .task(id:reduce) {
            guard !reduce else { blink = 1; look = 0; return }
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for:.seconds(Double.random(in:4...9)))
                    guard !reacting else {continue}
                    withAnimation(.easeIn(duration:0.14)) { blink = 0 }
                    try await Task.sleep(for:.milliseconds(225))
                    withAnimation(.easeOut(duration:0.21)) { blink = 1 }
                    try await Task.sleep(for:.milliseconds(600))
                    if Bool.random() && !reacting {
                        withAnimation(.easeInOut(duration:0.22)) { look = Bool.random() ? 0.8 : -0.8 }
                        try await Task.sleep(for:.seconds(1.1))
                        withAnimation(.easeInOut(duration:0.32)) { look = 0 }
                    }
                } catch {return}
            }
        }.accessibilityLabel("刘海黑猫")
    }
}

struct IslandStrip: View {
    @ObservedObject var plus = IslandPlus.shared
    let gap: CGFloat
    var body: some View {
        let clock = plus.clock
        let message = clock.finished ? nil : plus.peek
        let width:CGFloat = message == nil ? 72 : 92
        HStack(spacing:0) {
            Group {
                if clock.finished { Image(systemName:"bell.fill").symbolEffect(.bounce, value:clock.finished) }
                else if message != nil { Image(systemName:"bubble.left.and.bubble.right.fill") }
                else { Image(systemName:clock.paused != nil ? "pause.fill" : clock.alarm ? "alarm.fill" : "timer") }
            }.frame(width:width)
            Color.clear.frame(width:gap)
            Group {
                if clock.finished { Text("时间到") }
                else if let message { Text(message).lineLimit(1).minimumScaleFactor(0.75) }
                else { TimelineView(.periodic(from:.now,by:1)) { time in Text(IslandClock.format(clock.left(time.date))).monospacedDigit() } }
            }.frame(width:width)
        }
        .font(.system(size:13,weight:.semibold,design:.rounded))
        .foregroundStyle(clock.finished ? peach : message != nil ? .cyan : melon)
    }
}

private struct IslandKey: ButtonStyle {
    var accent: Color? = nil
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.rounded))
            .padding(.horizontal,12).frame(minHeight:31)
            .foregroundStyle(accent == nil ? Color.white : Color.black)
            .background(accent ?? Color.white.opacity(0.12),in:Capsule())
            .opacity(enabled ? configuration.isPressed ? 0.62 : 1 : 0.4)
            .contentShape(Capsule())
    }
}

struct IslandTimerPanel: View {
    @ObservedObject var plus = IslandPlus.shared
    @AppStorage("plus.sound") var sound = true
    var body: some View {
        HStack(spacing:22) {
            VStack(alignment:.leading,spacing:8) {
                if !plus.clock.active {
                    HStack(spacing:6) {
                        Button("倒计时") { plus.alarmMode = false }.buttonStyle(IslandKey(accent:plus.alarmMode ? nil : melon))
                        Button("定点提醒") { plus.alarmMode = true }.buttonStyle(IslandKey(accent:plus.alarmMode ? melon : nil))
                    }
                    if plus.alarmMode {
                        HStack(spacing:8) {
                            number($plus.hour, limit:24)
                            Text(":").font(.title)
                            number($plus.minute, limit:60)
                        }
                    } else {
                        HStack(spacing:12) {
                            Button { plus.minutes = max(1,plus.minutes-1) } label:{ Image(systemName:"minus") }
                                .buttonRepeatBehavior(.enabled).disabled(plus.minutes<=1)
                            Text("\(plus.minutes) 分钟").font(.system(size:24,weight:.semibold,design:.rounded)).monospacedDigit().frame(width:106)
                            Button { plus.minutes = min(599,plus.minutes+1) } label:{ Image(systemName:"plus") }
                                .buttonRepeatBehavior(.enabled).disabled(plus.minutes>=599)
                        }.frame(height:51)
                    }
                } else {
                    Text(plus.clock.finished ? "时间到啦" : plus.clock.paused != nil ? "已暂停" : plus.clock.alarm ? "定点提醒" : "倒计时").foregroundStyle(melon)
                    TimelineView(.periodic(from:.now,by:1)) { time in
                        let left = plus.clock.left(time.date)
                        VStack(alignment:.leading,spacing:6) {
                            Text(IslandClock.format(left)).font(.system(size:40,weight:.semibold,design:.rounded)).monospacedDigit()
                            ProgressView(value:min(1, left/max(1,plus.clock.total))).tint(melon)
                        }
                    }
                }
            }.frame(width:224,alignment:.leading)
            Divider().overlay(Color.white.opacity(0.15)).frame(height:84)
            VStack(alignment:.leading,spacing:12) {
                HStack {
                    if plus.clock.active {
                        if let end = plus.clock.end {
                            Text("预计 " + Self.due(end)).monospacedDigit()
                        } else { Text(plus.clock.finished ? "提醒已到" : "等待继续") }
                    } else if plus.alarmMode, let due = IslandClock.next(plus.hour,plus.minute) {
                        Text(Self.due(due)).monospacedDigit()
                    } else { Text("快速选择") }
                    Spacer()
                    Button { sound.toggle() } label:{Image(systemName:sound ? "speaker.wave.2.fill":"speaker.slash.fill").frame(width:32,height:28).contentShape(Rectangle())}
                        .buttonStyle(.plain).help(sound ? "关闭到时提示音" : "开启到时提示音")
                }.foregroundStyle(.white.opacity(0.78))
                HStack(spacing:7) {
                    if plus.clock.finished {
                        Button("再等 5 分钟"){ plus.snooze() }
                        Button("完成"){ plus.stop() }.buttonStyle(IslandKey(accent:melon))
                    } else if plus.clock.active {
                        Button(plus.clock.paused == nil ? "暂停":"继续"){ plus.toggle() }.buttonStyle(IslandKey(accent:melon))
                        Button("+1 分钟"){ plus.extend() }
                        Button("结束"){ plus.stop() }
                    } else {
                        if !plus.alarmMode {
                            ForEach([5,15,25,45],id:\.self) { m in
                                Button("\(m)") { plus.minutes = m }.help("\(m) 分钟")
                            }
                        } else {
                            Button("+10 分钟") { plus.minute = (plus.minute+10)%60; if plus.minute<10 { plus.hour = (plus.hour+1)%24 } }
                        }
                        Button(plus.alarmMode ? "设定" : "开始"){ plus.start() }.buttonStyle(IslandKey(accent:melon))
                    }
                }
            }.frame(width:274,alignment:.leading)
        }.frame(width:552,height:116).foregroundStyle(.white).buttonStyle(IslandKey())
    }
    static func due(_ date:Date)->String {
        (Calendar.current.isDateInToday(date) ? "今天 " : "明天 ") + date.formatted(.dateTime.hour(.twoDigits(amPM:.omitted)).minute(.twoDigits).locale(Locale(identifier:"zh_CN")))
    }
    func number(_ value:Binding<Int>, limit:Int)->some View {
        VStack(spacing:0) {
            Button { value.wrappedValue = (value.wrappedValue+1)%limit } label:{ Image(systemName:"chevron.up").frame(width:65,height:21).contentShape(Rectangle()) }
            Text(String(format:"%02d",value.wrappedValue)).font(.system(size:22,weight:.semibold,design:.rounded)).monospacedDigit()
            Button { value.wrappedValue = (value.wrappedValue+limit-1)%limit } label:{ Image(systemName:"chevron.down").frame(width:65,height:21).contentShape(Rectangle()) }
        }.buttonRepeatBehavior(.enabled).buttonStyle(.plain).background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:12))
    }
}

struct IslandMessagePanel: View {
    @ObservedObject var plus = IslandPlus.shared
    @Default(.showNotHumanFace) var pet
    @Default(.openNotchOnHover) var hover
    @AppStorage("plus.grace") var grace = 0.65
    @EnvironmentObject var vm:BoringViewModel
    var body: some View {
        HStack(spacing:20) {
            VStack(alignment:.leading,spacing:9) {
                HStack {
                    Toggle("消息提醒",isOn:$plus.watching)
                    Spacer()
                    Button("试一下") { plus.announce("新消息"); vm.isPinned = false; vm.close() }.buttonStyle(IslandKey()).help("收起刘海，模拟一条提醒")
                }
                if plus.watching && plus.status == "需辅助功能权限" {
                    HStack {
                        Text("需辅助功能权限").foregroundStyle(peach)
                        Button("前往授权"){ plus.requestAccess() }.buttonStyle(IslandKey(accent:peach))
                    }
                } else if !plus.badges.isEmpty {
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack {
                            ForEach(plus.badges.keys.sorted(),id:\.self) { name in
                                Button("\(name)  \(plus.badges[name] ?? 0)") {
                                    NSWorkspace.shared.runningApplications.first { $0.localizedName == name }?.activate()
                                }.buttonStyle(IslandKey())
                            }
                        }
                    }
                } else {
                    Text(plus.watching ? plus.status : "支持微信、QQ、信息、邮件等").foregroundStyle(.secondary)
                }
                Text("仅检测程序坞角标增加，不读取聊天内容").font(.caption).foregroundStyle(.white.opacity(0.64))
            }.frame(width:274,alignment:.leading)
            Divider().overlay(.white.opacity(0.15)).frame(height:94)
            VStack(alignment:.leading,spacing:9) {
                HStack { Toggle("刘海黑猫",isOn:$pet); Spacer(); if pet { IslandCat(reacting:false) } }
                Toggle("悬停展开",isOn:$hover)
                HStack {
                    Text("延迟收起")
                    Slider(value:$grace,in:0.25...2.0,step:0.05).frame(width:98)
                    Text(String(format:"%.2f 秒",grace)).monospacedDigit().font(.caption)
                }
            }.frame(width:225,alignment:.leading)
        }.frame(width:552,height:116).toggleStyle(.switch).controlSize(.small).tint(melon).foregroundStyle(.white).environment(\.colorScheme,.dark)
    }
}

