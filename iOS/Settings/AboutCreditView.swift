//
//  AboutCreditView.swift
//  NetNewsWire-iOS
//
//  Created by Stuart Breckenridge on 15/09/2025.
//  Copyright © 2025 Ranchero Software. All rights reserved.
//

import SwiftUI

struct AboutCreditView: View {

	let contributorType: String
	let contributors: [Contributors]

    var body: some View {
		HStack(alignment: .top) {
			Spacer()
			Text(verbatim: contributorType)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity, alignment: .trailing)
				.lineLimit(3)
				.multilineTextAlignment(.trailing)
				.minimumScaleFactor(0.8)
				.accessibilityHidden(true)
			VStack {
				ForEach(contributors, id: \.self) { item in
					Link(destination: item.contributor.url) {
						Text(verbatim: item.contributor.name)
							.frame(maxWidth: .infinity, alignment: .leading)
							.lineLimit(2)
							.multilineTextAlignment(.leading)
							.minimumScaleFactor(0.8)
							.foregroundStyle(.link)
					}
					.contextMenu {
						Button {
							UIPasteboard.general.string = item.contributor.url.absoluteString
						} label: {
							Label(NSLocalizedString("Copy Link", comment: "Context menu item to copy a contributor's URL"), systemImage: "link")
						}
					}
					.accessibilityLabel(String(format: NSLocalizedString("%1$@, %2$@", comment: "Contributor role, then contributor name, read by VoiceOver in About credits"), contributorType, item.contributor.name))
					.accessibilityHint(NSLocalizedString("Opens the contributor's website", comment: "VoiceOver hint for a contributor link in About credits"))
				}
			}
			Spacer()
		}

    }
}

#Preview {
	AboutCreditView(contributorType: "Contributing Developers", contributors: [Contributors.mauriceParker, Contributors.stuartBreckenridge])
}
