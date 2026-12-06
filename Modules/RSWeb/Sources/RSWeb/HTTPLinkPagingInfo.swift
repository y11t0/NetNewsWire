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
		for linkValue in Self.split(linkHeader[...], separator: ",") {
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

	/// Parses a single RFC 8288 link-value: `<URI-Reference> *( OWS ";" OWS link-param )`.
	/// Returns the target URL and its lowercased relation types, or nil when there is no `<...>` target.
	private static func parseLinkValue(_ linkValue: Substring) -> (url: String, relations: [String])? {
		let trimmed = linkValue.trimmingCharacters(in: .whitespacesAndNewlines)
		guard trimmed.hasPrefix("<"), let urlEnd = trimmed.firstIndex(of: ">") else {
			return nil
		}

		let urlStart = trimmed.index(after: trimmed.startIndex)
		let url = trimmed[urlStart..<urlEnd].trimmingCharacters(in: .whitespaces)

		let parameters = split(trimmed[trimmed.index(after: urlEnd)...], separator: ";").dropFirst()
		for parameter in parameters {
			guard let equalsIndex = parameter.firstIndex(of: "=") else {
				continue
			}
			let name = parameter[..<equalsIndex].trimmingCharacters(in: .whitespaces)
			guard name.caseInsensitiveCompare("rel") == .orderedSame else {
				continue
			}
			// Per RFC 8288, only the first rel parameter is used.
			let value = unquoted(parameter[parameter.index(after: equalsIndex)...].trimmingCharacters(in: .whitespaces))
			let relations = value.split(whereSeparator: \.isWhitespace).map { $0.lowercased() }
			return (url, relations)
		}

		return (url, [])
	}

	/// Splits on `separator`, ignoring separators inside `<...>` or quoted strings.
	private static func split(_ string: Substring, separator: Character) -> [Substring] {
		var components = [Substring]()
		var componentStart = string.startIndex
		var isInsideURL = false
		var isInsideQuotes = false
		var isEscaped = false

		for index in string.indices {
			let character = string[index]
			if isInsideQuotes {
				if isEscaped {
					isEscaped = false
				} else if character == "\\" {
					isEscaped = true
				} else if character == "\"" {
					isInsideQuotes = false
				}
				continue
			}
			if isInsideURL {
				if character == ">" {
					isInsideURL = false
				}
				continue
			}
			switch character {
			case "<":
				isInsideURL = true
			case "\"":
				isInsideQuotes = true
			case separator:
				components.append(string[componentStart..<index])
				componentStart = string.index(after: index)
			default:
				break
			}
		}

		components.append(string[componentStart...])
		return components
	}

	private static func unquoted(_ value: String) -> String {
		guard value.count >= 2, value.hasPrefix("\""), value.hasSuffix("\"") else {
			return value
		}
		return String(value.dropFirst().dropLast())
	}
}
