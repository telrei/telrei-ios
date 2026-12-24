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
import Contacts
import SwiftUI
import linphonesw

/// Test builds only. The build machine starts the app with these launch arguments to take pictures of
/// every page with made up people and a pretend phone server on the same machine:
/// -telrei_demo YES  -telrei_tab <page>  -telrei_open contact|chat|call|detail  -telrei_number <digits>
enum TelreiDemo {
	private static let domain = "demo.telrei.com"
	
	static var isOn: Bool { UserDefaults.standard.bool(forKey: "telrei_demo") }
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
	
	private static func addAccount(_ core: Core) throws {
		addContacts()
		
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
	
	private static func addContacts() {
		let people = [
			("Amy", "Brooks", "202", "Front office"), ("David", "Kim", "203", "IT"), ("Sofia", "Perez", "204", "Nurse"),
			("James", "Turner", "205", "Principal"), ("Lily", "Nguyen", "206", "Library"), ("Marcus", "Owens", "207", "Security"),
			("Grace", "Hall", "208", "Accounting"), ("Noah", "Reed", "209", "Athletics")
		]
		let request = CNSaveRequest()
		for person in people {
			let contact = CNMutableContact()
			contact.givenName = person.0
			contact.familyName = person.1
			contact.jobTitle = person.3
			contact.instantMessageAddresses = [
				CNLabeledValue(label: CNLabelWork, value: CNInstantMessageAddress(username: "\(person.2)@\(domain)", service: "SIP"))
			]
			request.add(contact, toContainerWithIdentifier: nil)
		}
		do {
			try CNContactStore().execute(request)
		} catch {
			NSLog("TELREI_DEMO contacts: %@", "\(error)")
		}
	}
}
#endif
