//
//  HTTPLinkPagingInfo.swift
//  RSWeb
//
//  Created by Maurice Parker on 5/12/19.
//  Copyright © 2019 Ranchero Software. All rights reserved.
//

import Foundation

public struct HTTPLinkPagingInfo {
	public let nextPage: String?
	public let lastPage: String?

	public init(nextPage: String?, lastPage: String?) {
		self.nextPage = nextPage
		self.lastPage = lastPage
	}

	public init(urlResponse: HTTPURLResponse) {
		guard let linkHeader = urlResponse.valueForHTTPHeaderField(HTTPResponseHeader.link) else {
			self.init(nextPage: nil, lastPage: nil)
			return
		}

		var nextPage: String?
		var lastPage: String?
		for linkValue in Self.split(linkHeader, separator: ",") {
			guard let link = Self.parseLinkValue(linkValue) else {
				continue
			}
			if link.relations.contains("next") {
				nextPage = link.url
			}
			if link.relations.contains("last") {
				lastPage = link.url
			}
		}

		self.init(nextPage: nextPage, lastPage: lastPage)
	}
}

// MARK: - Private

private extension HTTPLinkPagingInfo {

	/// Parses a single RFC 8288 link-value such as `<https://example.com/?page=2>; rel="next"`.
	static func parseLinkValue(_ linkValue: String) -> (url: String, relations: [String])? {
		let trimmedLinkValue = linkValue.trimmingCharacters(in: .whitespacesAndNewlines)
		guard trimmedLinkValue.hasPrefix("<"), let urlEnd = trimmedLinkValue.firstIndex(of: ">") else {
			return nil
		}

		let urlStart = trimmedLinkValue.index(after: trimmedLinkValue.startIndex)
		let url = trimmedLinkValue[urlStart..<urlEnd].trimmingCharacters(in: .whitespaces)
		let parameters = split(String(trimmedLinkValue[trimmedLinkValue.index(after: urlEnd)...]), separator: ";")
		return (url, relations(in: parameters))
	}

	/// Returns the lowercased relation types of the first `rel` parameter. Later `rel` parameters are ignored, per RFC 8288.
	static func relations(in parameters: [String]) -> [String] {
		for parameter in parameters {
			let nameAndValue = parameter.split(separator: "=", maxSplits: 1)
			guard nameAndValue.count == 2, nameAndValue[0].trimmingCharacters(in: .whitespaces).lowercased() == "rel" else {
				continue
			}
			let value = nameAndValue[1].trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
			return value.split(whereSeparator: \.isWhitespace).map { $0.lowercased() }
		}
		return []
	}

	/// Splits on `separator`, ignoring separators inside `<...>` URLs and quoted strings.
	static func split(_ string: String, separator: Character) -> [String] {
		var parts = [String]()
		var currentPart = ""
		var state = LinkHeaderScanState()
		for character in string {
			if character == separator && state.isAtTopLevel {
				parts.append(currentPart)
				currentPart = ""
			} else {
				state.consume(character)
				currentPart.append(character)
			}
		}
		parts.append(currentPart)
		return parts
	}
}

/// Tracks whether a scan of a Link header is inside a `<...>` URL or a quoted string.
private struct LinkHeaderScanState {
	private var isInsideURL = false
	private var isInsideQuotes = false
	private var isEscaped = false

	var isAtTopLevel: Bool {
		!isInsideURL && !isInsideQuotes
	}

	mutating func consume(_ character: Character) {
		if isEscaped {
			isEscaped = false
		} else if isInsideQuotes {
			isEscaped = character == "\\"
			isInsideQuotes = character != "\""
		} else if isInsideURL {
			isInsideURL = character != ">"
		} else {
			isInsideURL = character == "<"
			isInsideQuotes = character == "\""
		}
	}
}
