//
//  AddAccountView.swift
//  NetNewsWire-iOS
//
//  Created by Brent Simmons on 9/18/26.
//

import SwiftUI
import AuthenticationServices
import RSCore
import Account

/// The list of account types the user picks from. Pushed onto the Settings navigation stack.
struct AddAccountView: View {

	/// Window the Feedly OAuth sheet attaches to. Feedly can’t be added without one.
	let presentationAnchor: ASPresentationAnchor?
	/// Called after an account is added so the host can pop this screen.
	let didAddAccount: () -> Void

	@State private var presentedSheet: AccountSheet?
	@State private var errorMessage: String?
	@State private var oauthHandler = OAuthAuthorizationHandler()
	@State private var searchText = ""

	private enum AccountGroup: Int, CaseIterable {
		case local
		case icloud
		case web
		case selfhosted

		var header: String {
			switch self {
			case .local:
				return NSLocalizedString("Local", comment: "Local Account")
			case .icloud:
				return NSLocalizedString("iCloud", comment: "iCloud Account")
			case .web:
				return NSLocalizedString("Web", comment: "Web Account")
			case .selfhosted:
				return NSLocalizedString("Self-hosted", comment: "Self hosted Account")
			}
		}

		var footer: String {
			switch self {
			case .local:
				return NSLocalizedString("Local accounts do not sync your feeds across devices.", comment: "Local")
			case .icloud:
				return NSLocalizedString("Your iCloud account syncs your feeds across your Mac and iOS devices.", comment: "iCloud Account")
			case .web:
				return NSLocalizedString("Web accounts sync your feeds across all your devices.", comment: "Web Account")
			case .selfhosted:
				return NSLocalizedString("Self-hosted accounts sync your feeds across all your devices.", comment: "Self hosted Account")
			}
		}

		var accountTypes: [AccountType] {
			switch self {
			case .local:
				return [.onMyMac]
			case .icloud:
				return [.cloudKit]
			case .web:
				return [.bazQux, .feedbin, .feedly, .inoreader, .newsBlur, .theOldReader]
			case .selfhosted:
				return [.freshRSS]
			}
		}
	}

	private struct AccountSheet: Identifiable {
		let accountType: AccountType

		var id: Int {
			accountType.rawValue
		}
	}

	var body: some View {
		List {
			ForEach(visibleGroups, id: \.self) { group in
				Section {
					ForEach(visibleAccountTypes(in: group), id: \.rawValue) { accountType in
						accountRow(accountType)
					}
				} header: {
					Text(group.header)
				} footer: {
					Text(group.footer)
				}
			}
		}
		.overlay {
			if visibleGroups.isEmpty && !searchQuery.isEmpty {
				ContentUnavailableView.search(text: searchQuery)
			}
		}
		.searchable(text: $searchText, prompt: NSLocalizedString("Search Account Types", comment: "Add Account: search field prompt"))
		.navigationTitle(NSLocalizedString("Add Account", comment: "Add Account"))
		.sheet(item: $presentedSheet) { sheet in
			switch sheet.accountType {
			case .onMyMac:
				LocalAccountView(didAddAccount: didAddAccount)
			case .cloudKit:
				CloudKitAccountView(didAddAccount: didAddAccount)
			default:
				CredentialsAccountView(accountType: sheet.accountType, account: nil, didAddAccount: didAddAccount)
			}
		}
		.errorAlert(message: $errorMessage)
	}

	private func accountRow(_ accountType: AccountType) -> some View {
		AccountTypeRow(
			accountType: accountType,
			subtitle: subtitle(for: accountType),
			badge: isDisabled(accountType) ? nil : badge(for: accountType),
			isDisabled: isDisabled(accountType)
		) {
			select(accountType)
		}
	}

	/// Groups with at least one account type to show. Developer builds hide the restricted types, as the Mac app does, and search hides types whose names don’t match.
	private var visibleGroups: [AccountGroup] {
		AccountGroup.allCases.filter { !visibleAccountTypes(in: $0).isEmpty }
	}

	private func visibleAccountTypes(in group: AccountGroup) -> [AccountType] {
		group.accountTypes.filter { accountType in
			!(AppDefaults.shared.isDeveloperBuild && accountType.isDeveloperRestricted) && matchesSearch(accountType)
		}
	}

	private var searchQuery: String {
		searchText.trimmingCharacters(in: .whitespacesAndNewlines)
	}

	private func matchesSearch(_ accountType: AccountType) -> Bool {
		searchQuery.isEmpty || accountType.displayName.localizedStandardContains(searchQuery)
	}

	private func isDisabled(_ accountType: AccountType) -> Bool {
		accountType == .cloudKit && AccountManager.shared.hasiCloudAccount
	}

	/// The line under the account type’s name: why it can’t be picked, or else what it is and how it signs in.
	private func subtitle(for accountType: AccountType) -> String {
		if isDisabled(accountType) {
			return NSLocalizedString("Already added", comment: "Add Account: shown under iCloud when an iCloud account already exists")
		}
		return description(for: accountType)
	}

	private func description(for accountType: AccountType) -> String {
		switch accountType {
		case .onMyMac:
			return NSLocalizedString("Stored on this device only", comment: "Add Account: description of the local account type")
		case .cloudKit:
			return NSLocalizedString("Uses your iCloud account", comment: "Add Account: description of the iCloud account type")
		case .feedly:
			return NSLocalizedString("Sign in with your browser", comment: "Add Account: description of account types that sign in on a web page")
		case .bazQux, .feedbin, .inoreader, .newsBlur, .theOldReader:
			return NSLocalizedString("Sign in with your account", comment: "Add Account: description of account types that sign in with a username and password")
		case .freshRSS:
			return NSLocalizedString("Enter your server address", comment: "Add Account: description of self-hosted account types")
		}
	}

	/// How many active accounts of this type the user already has, or nil when there are none.
	private func badge(for accountType: AccountType) -> String? {
		let count = AccountManager.shared.activeAccounts.filter { $0.type == accountType }.count
		switch count {
		case 0:
			return nil
		case 1:
			return NSLocalizedString("1 account", comment: "Add Account: badge when the user already has one account of this type")
		default:
			let format = NSLocalizedString("%ld accounts", comment: "Add Account: badge when the user already has several accounts of this type")
			return String.localizedStringWithFormat(format, count)
		}
	}

	private func select(_ accountType: AccountType) {
		switch accountType {
		case .feedly:
			startOAuth(for: accountType)
		default:
			presentedSheet = AccountSheet(accountType: accountType)
		}
	}

	private func startOAuth(for accountType: AccountType) {
		guard let presentationAnchor else {
			return
		}

		oauthHandler.didCreateAccount = { account in
			account.triggerRefreshAll()
			didAddAccount()
		}
		oauthHandler.didFail = { error in
			errorMessage = error.localizedDescription
		}

		let operation = OAuthAccountAuthorizationOperation(accountType: accountType)
		operation.delegate = oauthHandler
		operation.presentationAnchor = presentationAnchor
		MainThreadOperationQueue.shared.add(operation)
	}
}

/// One account type in the Add Account list: icon, name, a line about how it signs in, and how many accounts of that type already exist.
private struct AccountTypeRow: View {

	let accountType: AccountType
	/// What the account type is and how it signs in — or, when it can’t be picked, why.
	let subtitle: String
	/// How many accounts of this type already exist, or nil when there are none.
	let badge: String?
	let isDisabled: Bool
	let action: () -> Void

	@ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 25

	private static let rowSpacing: CGFloat = 16

	var body: some View {
		Button(action: action) {
			HStack(spacing: Self.rowSpacing) {
				Image(uiImage: Assets.accountImage(accountType))
					.resizable()
					.scaledToFit()
					.frame(width: iconSize, height: iconSize)
					.accessibilityHidden(true)
				VStack(alignment: .leading) {
					Text(verbatim: accountType.displayName)
						.font(.body)
					Text(verbatim: subtitle)
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
				if let badge {
					Spacer()
					Text(verbatim: badge)
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
			}
			.accessibilityElement(children: .combine)
		}
		.foregroundStyle(isDisabled ? .secondary : .primary)
		.disabled(isDisabled)
		.accessibilityLabel(Text(verbatim: accountType.displayName))
		.accessibilityValue(Text(verbatim: accessibilityValueText))
		.accessibilityHint(Text(verbatim: hintText))
	}

	private var accessibilityValueText: String {
		[subtitle, badge].compactMap { $0 }.joined(separator: ", ")
	}

	private var hintText: String {
		isDisabled ? "" : NSLocalizedString("Adds an account", comment: "Add Account: VoiceOver hint for an account type row")
	}
}

/// Forwards the OAuth operation’s delegate callbacks to closures, since a View can’t be the delegate.
@MainActor private final class OAuthAuthorizationHandler: OAuthAccountAuthorizationOperationDelegate {

	var didCreateAccount: ((Account) -> Void)?
	var didFail: ((Error) -> Void)?

	func oauthAccountAuthorizationOperation(_ operation: OAuthAccountAuthorizationOperation, didCreate account: Account) {
		didCreateAccount?(account)
	}

	func oauthAccountAuthorizationOperation(_ operation: OAuthAccountAuthorizationOperation, didFailWith error: Error) {
		didFail?(error)
	}
}
