/*
 * Telrei company directory.
 *
 * This file is part of Telrei for iPhone, a modified version of linphone-iphone.
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 */

import CryptoKit
import Foundation
import linphonesw

/// The company directory: every extension of the client's own domain, shown in Contacts.
/// The app asks the Telrei server the account is connected to, right after it registers.
/// The password is never sent, only a one time SHA-256 made from it (same as the Windows app).
/// Everything here except the download runs on the core queue.
enum TelreiDirectory {
	static let listName = "Telrei directory"
	
	private static let path = "/app/telrei_directory/directory.php"
	private static let secondsBetweenLoads: TimeInterval = 600
	private static var lastTries: [String: Date] = [:]
	private static var failures: [String: Int] = [:]
	private static let firstRetry: TimeInterval = 30
	private static let maxRetries = 6
	
	private struct Answer: Decodable {
		struct Item: Decodable {
			let name: String?
			let number: String?
		}
		let items: [Item]
	}
	
	/// Call when an account is registered.
	static func onRegistered(core: Core, account: Account) {
		let domain = domainOf(account)
		let username = account.params?.identityAddress?.username ?? ""
		let ext = username.lowercased()
		let host = (account.params?.serverAddress?.domain ?? "").lowercased()
		guard !ext.isEmpty, !domain.isEmpty, TelreiServerLookup.allowed(host) else { return }
		
		let key = "\(ext)@\(domain)"
		if let last = lastTries[key], abs(last.timeIntervalSinceNow) < secondsBetweenLoads { return }
		
		let authInfo = core.authInfoList.first {
			($0.username ?? "").lowercased() == ext
				&& (($0.domain ?? "").lowercased() == domain || ($0.realm ?? "").lowercased() == domain)
		}
		guard let authInfo, let (secret, kind) = secretOf(authInfo, domain: domain) else {
			Log.warn("[Telrei Directory] No sign in details found for [\(key)]")
			return
		}
		lastTries[key] = Date()
		
		let ts = String(Int(Date().timeIntervalSince1970))
		let token = SHA256.hash(data: Data("\(ext):\(domain):\(ts):\(secret)".utf8))
			.map { String(format: "%02x", $0) }.joined()
		var components = URLComponents()
		components.scheme = "https"
		components.host = host
		components.path = path
		components.queryItems = [
			URLQueryItem(name: "v", value: "1"), URLQueryItem(name: "domain", value: domain),
			URLQueryItem(name: "ext", value: ext), URLQueryItem(name: "ts", value: ts),
			URLQueryItem(name: "token", value: token)
		]
		if !kind.isEmpty { components.queryItems?.append(URLQueryItem(name: "h", value: kind)) }
		components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
		guard let url = components.url else { return }
		
		var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
		request.setValue("TelreiiPhone", forHTTPHeaderField: "User-Agent")
		URLSession.shared.dataTask(with: request) { data, response, error in
			let code = (response as? HTTPURLResponse)?.statusCode ?? 0
			guard code == 200, let data, let answer = try? JSONDecoder().decode(Answer.self, from: data) else {
				Log.warn("[Telrei Directory] No contacts for [\(key)], server answered [\(code)]")
				retry(key)
				return
			}
			var people: [String: String] = [:]
			for item in answer.items {
				let number = (item.number ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
				let name = (item.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
				if !number.isEmpty { people[number] = name.isEmpty ? number : name }
			}
			Log.info("[Telrei Directory] Loaded [\(people.count)] contacts for [\(key)]")
			CoreContext.shared.doOnCoreQueue { core in
				failures[key] = nil
				apply(core: core, domain: domain, people: people)
			}
		}.resume()
	}
	
	/// The list did not load: try again soon, not after the usual ten minutes.
	private static func retry(_ key: String) {
		CoreContext.shared.doOnCoreQueue { _ in
			let count = failures[key] ?? 0
			guard count < maxRetries else {
				failures[key] = nil
				return
			}
			failures[key] = count + 1
			DispatchQueue.global().asyncAfter(deadline: .now() + firstRetry * pow(2, Double(count))) {
				CoreContext.shared.doOnCoreQueue { core in
					let account = core.accountList.first {
						$0.state == .Ok && "\(($0.params?.identityAddress?.username ?? "").lowercased())@\(domainOf($0))" == key
					}
					guard let account else { return }
					lastTries[key] = nil
					onRegistered(core: core, account: account)
				}
			}
		}
	}
	
	/// Call when an account is removed: the contacts of a company nobody is signed in to go away.
	static func onAccountRemoved(core: Core) {
		let domains = Set(core.accountList.map { domainOf($0) })
		lastTries = lastTries.filter { domains.contains($0.key.components(separatedBy: "@").last ?? "") }
		guard let list = core.getFriendListByName(name: listName) else { return }
		let old = list.friends.filter { !domains.contains(($0.address?.domain ?? "").lowercased()) }
		guard !old.isEmpty else { return }
		old.forEach { _ = list.removeFriend(linphoneFriend: $0) }
		refresh()
	}
	
	private static func domainOf(_ account: Account) -> String {
		return (account.params?.identityAddress?.domain ?? "").lowercased()
	}
	
	/// The app keeps the SIP digest (HA1) instead of the password once it has signed in.
	private static func secretOf(_ authInfo: AuthInfo, domain: String) -> (String, String)? {
		if let password = authInfo.password, !password.isEmpty { return (password, "") }
		let ha1 = (authInfo.ha1 ?? "").lowercased()
		let realm = (authInfo.realm ?? "").lowercased()
		guard realm.isEmpty || realm == domain else { return nil }
		switch ha1.count {
		case 32: return (ha1, "md5")
		case 64: return (ha1, "sha256")
		default: return nil
		}
	}
	
	private static func apply(core: Core, domain: String, people: [String: String]) {
		// Signed out while the list was loading
		guard core.accountList.contains(where: { domainOf($0) == domain }) else { return }
		do {
			let list: FriendList
			if let existing = core.getFriendListByName(name: listName) {
				list = existing
			} else {
				list = try core.createFriendList()
				list.databaseStorageEnabled = false // the server has the list, it is loaded again at each start
				list.displayName = listName
				core.addFriendList(list: list)
			}
			
			var missing = people
			var changed = false
			for friend in list.friends {
				guard let address = friend.address, (address.domain ?? "").lowercased() == domain else { continue }
				let number = address.username ?? ""
				if let name = missing[number], name == friend.name {
					missing[number] = nil
				} else {
					_ = list.removeFriend(linphoneFriend: friend)
					changed = true
				}
			}
			
			for (number, name) in missing {
				guard let address = core.interpretUrl(url: "sip:\(number)@\(domain)", applyInternationalPrefix: false) else { continue }
				let friend = try core.createFriend()
				friend.refKey = "telrei-\(number)@\(domain)"
				try friend.setName(newValue: name)
				try friend.setSubscribesenabled(newValue: false)
				try friend.setIncsubscribepolicy(newValue: .SPDeny)
				friend.addAddress(address: address)
				_ = list.addLocalFriend(linphoneFriend: friend)
				changed = true
			}
			if changed { refresh() }
		} catch {
			Log.error("[Telrei Directory] Can't store the contacts: \(error)")
		}
	}
	
	private static func refresh() {
		MagicSearchSingleton.shared.magicSearch?.resetSearchCache()
		MagicSearchSingleton.shared.searchForContacts()
	}
}
