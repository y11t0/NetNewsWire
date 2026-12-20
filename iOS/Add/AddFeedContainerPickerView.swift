//
//  AddFeedContainerPickerView.swift
//  NetNewsWire-iOS
//
//  Created by Brent Simmons on 9/18/26.
//

import SwiftUI
import RSCore
import Account

/// List of accounts and their folders, pushed from Add Feed. Choosing one also makes it the default for next time.
struct AddFeedContainerPickerView: View {

	@Binding var selectedContainer: Container?

	@Environment(\.dismiss) private var dismiss

	@State private var searchText = ""

	private let rows: [Row]

	private static let folderIndent: CGFloat = 30
	private static let checkmarkSymbolName = "checkmark"

	private struct Row: Identifiable {
		let container: Container

		var id: ObjectIdentifier {
			ObjectIdentifier(container)
		}
	}

	init(selectedContainer: Binding<Container?>) {
		self._selectedContainer = selectedContainer

		var rows = [Row]()
		for account in AccountManager.shared.sortedActiveAccounts {
			rows.append(Row(container: account))
			for folder in account.sortedFolders ?? [] {
				rows.append(Row(container: folder))
			}
		}
		self.rows = rows
	}

	var body: some View {
		List(filteredRows) { row in
			Button {
				select(row.container)
			} label: {
				HStack {
					if let icon = (row.container as? SmallIconProvider)?.smallIcon {
						IconImageView(icon: icon)
					}
					Text(verbatim: displayName(row.container))
					Spacer()
					if isSelected(row.container) {
						Image(systemName: Self.checkmarkSymbolName)
							.foregroundStyle(.tint)
					}
				}
				.padding(.leading, row.container is Folder ? Self.folderIndent : 0)
			}
			.foregroundStyle(canSelect(row.container) ? .primary : .secondary)
			.disabled(!canSelect(row.container))
			.accessibilityAddTraits(isSelected(row.container) ? .isSelected : [])
		}
		.searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .automatic), prompt: NSLocalizedString("Search Folders", comment: "Search prompt in Choose Folder"))
		.overlay {
			if filteredRows.isEmpty && !trimmedSearchText.isEmpty {
				Text(NSLocalizedString("No Results", comment: "No Results"))
					.foregroundStyle(.secondary)
			}
		}
		.navigationTitle(NSLocalizedString("Choose Folder", comment: "Choose Folder"))
		.navigationBarTitleDisplayMode(.inline)
	}

	private var trimmedSearchText: String {
		searchText.trimmingCharacters(in: .whitespacesAndNewlines)
	}

	/// Rows whose names match the search text. An account stays visible when any of its folders match, so folders keep their account context.
	private var filteredRows: [Row] {
		let query = trimmedSearchText
		guard !query.isEmpty else {
			return rows
		}

		let accountsWithMatchingFolders = rows.compactMap { row -> Account? in
			guard let folder = row.container as? Folder, displayName(folder).localizedStandardContains(query) else {
				return nil
			}
			return folder.account
		}

		return rows.filter { row in
			if displayName(row.container).localizedStandardContains(query) {
				return true
			}
			guard let account = row.container as? Account else {
				return false
			}
			return accountsWithMatchingFolders.contains { $0 === account }
		}
	}

	private func displayName(_ container: Container) -> String {
		(container as? DisplayNameProvider)?.nameForDisplay ?? ""
	}

	private func isSelected(_ container: Container) -> Bool {
		selectedContainer === container
	}

	/// Some accounts don’t allow feeds at the top level, so those rows are disabled.
	private func canSelect(_ container: Container) -> Bool {
		guard let account = container as? Account else {
			return true
		}
		return !account.behaviors.contains(.disallowFeedInRootFolder)
	}

	private func select(_ container: Container) {
		selectedContainer = container
		AddFeedDefaultContainer.saveDefaultContainer(container)
		dismiss()
	}
}
