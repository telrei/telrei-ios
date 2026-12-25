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
import UIKit

/// The company directory: every extension of the client's own domain, shown in Contacts,
/// with a light that says who is connected and who is on a call.
/// The app asks the Telrei server the account is connected to, right after it registers,
/// and then about once a minute, only while the app is open on the screen.
/// The password is never sent, only a one time SHA-256 made from it (same as the Windows app).
/// Everything here except the download runs on the core queue.
enum TelreiDirectory {
	static let listName = "Telrei directory"
	
	private static let path = "/app/telrei_directory/directory.php"
	private static let refKeyPrefix = "telrei-"
	private static let secondsBetweenLoads: TimeInterval = 20
	private static let statusTooOld: TimeInterval = 180
	private static var lastTries: [String: Date] = [:]
	private static var failures: [String: Int] = [:]
	private static let firstRetry: TimeInterval = 30
	private static let maxRetries = 6
	
	/// What the light next to a contact shows.
	enum Status { case offline, online, ringing, onCall }
	
	private static var statuses: [String: Status] = [:]
	private static var statusTimes: [String: Date] = [:]
	private static var turns: [String: Int] = [:]
	private static let models = NSHashTable<ContactAvatarModel>.weakObjects()
	private static var watching = false
	
	private struct Answer: Decodable {
		struct Item: Decodable {
			let name: String?
			let number: String?
		}
		struct Light: Decodable {
			let number: String?
			let status: String?
		}
		let items: [Item]
		let presence: [Light]? // missing when the phone system couldn't be asked: the lights then stay as they were
		let refresh: Int?
	}
	
	static func isCompanyContact(_ friend: Friend) -> Bool {
#if DEBUG
		if TelreiDemo.status(of: friend) != nil { return true }
#endif
		return (friend.refKey ?? "").hasPrefix(refKeyPrefix)
	}
	
	/// The status of a company contact, nil when nothing is known.
	static func status(of friend: Friend) -> Status? {
#if DEBUG
		if let status = TelreiDemo.status(of: friend) { return status }
#endif
		return statuses[String((friend.refKey ?? "").dropFirst(refKeyPrefix.count))]
	}
	
	/// The contact is told when its light changes. It is only held weakly, there is nothing to unregister.
	static func follow(_ model: ContactAvatarModel) {
		models.add(model)
	}
	
	private static func applyStatuses(domain: String, received: [String: Status]) {
		statusTimes[domain] = Date()
		let before = statuses.filter { $0.key.hasSuffix("@\(domain)") }
		let after = Swift.Dictionary(uniqueKeysWithValues: received.map { ("\($0.key)@\(domain)", $0.value) })
		guard before != after else { return }
		before.keys.forEach { statuses[$0] = nil }
		statuses.merge(after) { _, new in new }
		models.allObjects.forEach { $0.updateCompanyStatus() }
	}
	
	/// Never show who was connected a long time ago.
	private static func forgetOldStatuses(domain: String) {
		guard let time = statusTimes[domain], abs(time.timeIntervalSinceNow) > statusTooOld else { return }
		applyStatuses(domain: domain, received: [:])
		statusTimes[domain] = nil
	}
	
	/// Ask again when the app comes back on the screen.
	private static func watchForeground() {
		guard !watching else { return }
		watching = true
		NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
			CoreContext.shared.doOnCoreQueue { core in
				for account in core.accountList where lastTries[keyOf(account)] != nil {
					forgetOldStatuses(domain: domainOf(account))
					if account.state == .Ok { onRegistered(core: core, account: account) }
				}
			}
		}
	}
	
	/// Asks again after the time the server wants, as long as the app is open on the screen.
	private static func scheduleRefresh(_ key: String, seconds: Int) {
		let turn = (turns[key] ?? 0) + 1
		turns[key] = turn
		DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(min(max(seconds, 30), 3600))) {
			guard UIApplication.shared.applicationState != .background else { return }
			CoreContext.shared.doOnCoreQueue { core in
				guard turns[key] == turn, let account = core.accountList.first(where: { keyOf($0) == key }) else { return }
				forgetOldStatuses(domain: domainOf(account))
				if account.state == .Ok {
					load(core: core, account: account)
				} else {
					scheduleRefresh(key, seconds: seconds)
				}
			}
		}
	}
	
	/// Call when an account is registered.
	static func onRegistered(core: Core, account: Account) {
		watchForeground()
		// The list itself goes away when the phone part of the app stops in the background
		if let last = lastTries[keyOf(account)], abs(last.timeIntervalSinceNow) < secondsBetweenLoads,
		   core.getFriendListByName(name: listName) != nil { return }
		load(core: core, account: account)
	}
	
	private static func load(core: Core, account: Account) {
		let domain = domainOf(account)
		let username = account.params?.identityAddress?.username ?? ""
		let ext = username.lowercased()
		let host = (account.params?.serverAddress?.domain ?? "").lowercased()
		guard !ext.isEmpty, !domain.isEmpty, TelreiServerLookup.allowed(host) else { return }
		
		let key = "\(ext)@\(domain)"
		let authInfo = core.authInfoList.first {
			($0.username ?? "").lowercased() == ext
				&& (($0.domain ?? "").lowercased() == domain || ($0.realm ?? "").lowercased() == domain)
		}
		guard let authInfo, let (secret, kind) = secretOf(authInfo, domain: domain) else {
			Log.warn("[Telrei Directory] No sign in details found for [\(key)]")
			return
		}
		lastTries[key] = Date()
		turns[key] = (turns[key] ?? 0) + 1 // any refresh that was waiting is replaced by this one
		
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
			var lights: [String: Status]?
			if let presence = answer.presence {
				var received: [String: Status] = [:]
				for light in presence {
					let number = (light.number ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
					guard !number.isEmpty else { continue }
					switch light.status {
					case "online": received[number] = .online
					case "phone": received[number] = .onCall
					case "ring": received[number] = .ringing
					default: received[number] = .offline
					}
				}
				lights = received
			}
			Log.info("[Telrei Directory] Loaded [\(people.count)] contacts and [\(lights?.count ?? 0)] lights for [\(key)]")
			CoreContext.shared.doOnCoreQueue { core in
				failures[key] = nil
				guard core.accountList.contains(where: { keyOf($0) == key }) else { return }
				// First the lights, so new contacts start with the right one
				if let lights { applyStatuses(domain: domain, received: lights) }
				apply(core: core, domain: domain, people: people)
				scheduleRefresh(key, seconds: answer.refresh ?? 60)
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
					guard let account = core.accountList.first(where: { $0.state == .Ok && keyOf($0) == key }) else { return }
					forgetOldStatuses(domain: domainOf(account))
					load(core: core, account: account)
				}
			}
		}
	}
	
	/// Call when an account is removed: the contacts of a company nobody is signed in to go away.
	static func onAccountRemoved(core: Core) {
		let domains = Set(core.accountList.map { domainOf($0) })
		lastTries = lastTries.filter { domains.contains($0.key.components(separatedBy: "@").last ?? "") }
		statuses = statuses.filter { domains.contains($0.key.components(separatedBy: "@").last ?? "") }
		guard let list = core.getFriendListByName(name: listName) else { return }
		let old = list.friends.filter { !domains.contains(($0.address?.domain ?? "").lowercased()) }
		guard !old.isEmpty else { return }
		old.forEach { _ = list.removeFriend(linphoneFriend: $0) }
		refresh()
	}
	
	private static func keyOf(_ account: Account) -> String {
		return "\((account.params?.identityAddress?.username ?? "").lowercased())@\(domainOf(account))"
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
				friend.refKey = "\(refKeyPrefix)\(number)@\(domain)"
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
