/*
 * Copyright (c) 2026 Telrei Technologies LLC.
 *
 * This file is part of Telrei for iPhone, based on Linphone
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

#if DEBUG
import SwiftUI
import linphonesw

/// Test builds only. The build machine starts the app with these launch arguments to take pictures of
/// every page with made up people and a pretend phone server on the same machine:
/// -telrei_demo YES  -telrei_tab <page>  -telrei_open contact|chat|call|detail  -telrei_number <digits>
enum TelreiDemo {
	private static let domain = "demo.telrei.com"
	
	static var isOn: Bool { UserDefaults.standard.bool(forKey: "telrei_demo") }
	/// Taking pictures: don't ask for the phone's contacts, the question would cover the page
	static var skipsPhoneContacts: Bool { isOn || UserDefaults.standard.bool(forKey: "telrei_shots") }
	static var open: String { isOn ? (UserDefaults.standard.string(forKey: "telrei_open") ?? "") : "" }
	
	static func start() {
		guard isOn else { return }
		
		if let tab = UserDefaults.standard.string(forKey: "telrei_tab"), let page = Int(tab) {
			SharedMainViewModel.shared.indexView = page
		}
		
		CoreContext.shared.doOnCoreQueue { core in
			core.ipv6Enabled = false
			if core.accountList.isEmpty {
				do {
					try addAccount(core)
				} catch {
					NSLog("TELREI_DEMO account: %@", "\(error)")
				}
			}
		}
		
		DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
			switch open {
			case "contact":
				SharedMainViewModel.shared.displayedFriend = ContactsManager.shared.avatarListModel.first
			case "call":
				CoreContext.shared.doOnCoreQueue { core in
					if let address = core.interpretUrl(url: "202", applyInternationalPrefix: false) {
						TelecomManager.shared.doCallOrJoinConf(address: address)
					}
				}
			default:
				break
			}
		}
	}
	
	/// Pretend lights for the made up people
	static func status(of friend: Friend) -> TelreiDirectory.Status? {
		guard isOn, let address = friend.address, address.domain == domain else { return nil }
		switch address.username {
		case "202", "204", "206": return .online
		case "203", "208": return .onCall
		case "207": return .ringing
		default: return .offline
		}
	}
	
	private static func addAccount(_ core: Core) throws {
		let params = try core.createAccountParams()
		let identity = try Factory.Instance.createAddress(addr: "\"Alex Carter\" <sip:201@\(domain)>")
		try params.setIdentityaddress(newValue: identity)
		let server = try Factory.Instance.createAddress(addr: "sip:127.0.0.1:5099;transport=udp")
		try params.setServeraddress(newValue: server)
		try params.setRoutesaddresses(newValue: [server])
		params.registerEnabled = true
		let account = try core.createAccount(params: params)
		try core.addAccount(account: account)
		core.defaultAccount = account
	}
	
	/// Made up people, shown in place of the phone's own contacts
	static var people: [Contact] {
		guard isOn else { return [] }
		let names: [(first: String, last: String, number: String, job: String)] = [
			("Amy", "Brooks", "202", "Front office"), ("David", "Kim", "203", "IT"), ("Sofia", "Perez", "204", "Nurse"),
			("James", "Turner", "205", "Principal"), ("Lily", "Nguyen", "206", "Library"), ("Marcus", "Owens", "207", "Security"),
			("Grace", "Hall", "208", "Accounting"), ("Noah", "Reed", "209", "Athletics")
		]
		return names.map { person -> Contact in
			return Contact(
				identifier: "demo-\(person.number)", firstName: person.first, lastName: person.last, organizationName: "",
				jobTitle: person.job, displayName: "", sipAddresses: ["\(person.number)@\(domain)"], phoneNumbers: [], imageData: ""
			)
		}
	}
}
#endif
