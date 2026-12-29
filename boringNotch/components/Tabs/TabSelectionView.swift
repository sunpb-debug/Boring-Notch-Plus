//
//  TabSelectionView.swift
//  boringNotch
//
//  Created by Hugo Persson on 2024-08-25.
//

import SwiftUI
import Defaults

struct TabModel: Identifiable {
    let id = UUID()
    let label: String
    let icon: String
    let view: NotchViews
}

let tabs = [
    TabModel(label: "主页", icon: "house.fill", view: .home),
    TabModel(label: "文件暂存", icon: "tray.fill", view: .shelf),
    TabModel(label: "计时与定点提醒", icon: "timer", view: .countdown),
    TabModel(label: "消息与交互", icon: "bell.fill", view: .messages)
]

struct TabSelectionView: View {
    @ObservedObject var coordinator = BoringViewCoordinator.shared
    @Namespace var animation
    @ObservedObject var plus = IslandPlus.shared
    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs.filter { $0.view != .shelf || Defaults[.boringShelf] }) { tab in
                    TabButton(label: tab.label, icon: tab.icon, selected: coordinator.currentView == tab.view) {
                        withAnimation(.smooth) {
                            coordinator.currentView = tab.view
                        }
                    }
                    .frame(height: 27)
                     .overlay(alignment:.topTrailing) {
                        if tab.view == .countdown && plus.clock.active {
                            Circle().fill(plus.clock.finished ? .orange : Color.mint).frame(width:7,height:7).padding(3)
                        } else if tab.view == .messages && (plus.peek != nil || !plus.badges.isEmpty) {
                            Circle().fill(.cyan).frame(width:7,height:7).padding(3)
                        }
                    }.allowsHitTesting(true)
                    .help(tab.label)
                    .accessibilityLabel(tab.label)
                    .foregroundStyle(tab.view == coordinator.currentView ? .white : .gray)
                    .background {
                        if tab.view == coordinator.currentView {
                            Capsule()
                                .fill(coordinator.currentView == tab.view ? Color(nsColor: .secondarySystemFill) : Color.clear)
                                .matchedGeometryEffect(id: "capsule", in: animation)
                        } else {
                            Capsule()
                                .fill(coordinator.currentView == tab.view ? Color(nsColor: .secondarySystemFill) : Color.clear)
                                .matchedGeometryEffect(id: "capsule", in: animation)
                                .hidden()
                        }
                    }
            }
        }
        .clipShape(Capsule())
    }
}

#Preview {
    BoringHeader().environmentObject(BoringViewModel())
}
