//
//  TabbarController.swift
//  feather
//
//  Created by samara on 5/17/24.
//  Copyright (c) 2024 Samara M (khcrysalis)
//

import SwiftUI

@available(iOS 18, *)
struct ExtendedTabbarView: View {
	private enum Selection: Hashable {
		case tab(TabEnum)
	}
	
	@Environment(\.horizontalSizeClass) var horizontalSizeClass
	@Environment(\.scenePhase) private var _scenePhase
	@AppStorage("Feather.tabCustomization") var customization = TabViewCustomization()
	@StateObject private var updateManager = UpdateManager.shared
	@AppStorage(UpdateManager.showAvailableUpdatesKey) private var _showAvailableUpdates: Bool = true

	@AppStorage("Feather.useFilledSymbols") private var _useFilledSymbols: Bool = true
	@AppStorage(TabEnum.tabBarStorageKey) private var _tabBarTabs: String = ""
	
	private var _tabs: [TabEnum] { TabEnum.tabs(from: _tabBarTabs) }
	private var _hiddenTabs: [TabEnum] { TabEnum.allCases.filter { !_tabs.contains($0) } }

	@State private var _selection: Selection
		
	init() {
		let defaults = UserDefaults.standard
		let tabs = TabEnum.tabs(from: defaults.string(forKey: TabEnum.tabBarStorageKey) ?? "")
		let startTab = defaults.string(forKey: TabEnum.startTabStorageKey) ?? ""
		__selection = State(initialValue: .tab(TabEnum.startTab(from: startTab, in: tabs)))
	}
	
	var body: some View {
		TabView(selection: $_selection) {
			ForEach(_tabs, id: \.self) { tab in
				Tab(value: Selection.tab(tab)) {
					TabEnum.view(for: tab)
				} label: {
					_tabLabel(tab.title, systemImage: tab.icon)
				}
				.badge(tab == .library ? updateManager.updateCount(showingAppUpdates: _showAvailableUpdates) : 0)
			}

			ForEach(_hiddenTabs, id: \.self) { tab in
				Tab(value: Selection.tab(tab)) {
					TabEnum.view(for: tab)
				} label: {
					_tabLabel(tab.title, systemImage: tab.icon)
				}
				.customizationID("tab.\(tab.rawValue)")
				.defaultVisibility(.hidden, for: .tabBar)
				.customizationBehavior(.reorderable, for: .tabBar, .sidebar)
				.hidden(horizontalSizeClass == .compact)
			}
		}
		.tabViewStyle(.sidebarAdaptable)
		.tabViewCustomization($customization)
		.task {
			await updateManager.checkForUpdatesIfNeeded()
		}
		// back from another app: check again, at most every 5 minutes
		.onChange(of: _scenePhase) { phase in
			guard phase == .active else { return }
			Task { await updateManager.checkForUpdatesIfNeeded(interval: 60 * 5) }
		}
	}
	
	private func _tabLabel(_ title: String, systemImage: String) -> some View {
		Label(title, systemImage: systemImage)
			.environment(\.symbolVariants, _useFilledSymbols ? .fill : .none)
	}
}

