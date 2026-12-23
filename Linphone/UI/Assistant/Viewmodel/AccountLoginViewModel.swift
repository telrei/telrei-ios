/*
 * Copyright (c) 2010-2023 Belledonne Communications SARL.
 *
 * This file is part of Linphone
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

import linphonesw
import SwiftUI

class AccountLoginViewModel: ObservableObject {
	
	private var coreContext = CoreContext.shared
	
	@Published var username: String = ""
	@Published var passwd: String = ""
	@Published var domain: String = ""
	@Published var displayName: String = ""
	@Published var transportType: String = "TLS"
	@Published var authId: String = ""
	@Published var sipProxyUrl: String = ""
	@Published var outboundProxy: String = ""
	
	private var mCoreDelegate: CoreDelegate!
	
	init() {}
	
	// Telrei: the client only types the domain, DNS says which server it lives on
	@MainActor
	func login() {
		var user = TelreiServerLookup.stripInvisible(username)
		if user.lowercased().hasPrefix("sips:") {
			user = String(user.dropFirst(5))
		} else if user.lowercased().hasPrefix("sip:") {
			user = String(user.dropFirst(4))
		}
		user = user.components(separatedBy: "@").first ?? user
		// Pasted or typed text can carry spaces or characters nobody can see, even in the middle
		let password = TelreiServerLookup.stripInvisible(passwd)
		let typedDomain = TelreiServerLookup.clean(domain)
		
		guard coreContext.networkStatusIsConnected else {
			coreContext.loggingInProgress = false
			ToastViewModel.shared.show("Unavailable_network")
			return
		}
		
		DispatchQueue.global(qos: .userInitiated).async {
			guard let server = TelreiServerLookup.find(typedDomain) else {
				DispatchQueue.main.async {
					self.coreContext.loggingInProgress = false
					ToastViewModel.shared.show("Failed_telrei_domain_not_found", duration: 5.0)
				}
				return
			}
			self.coreContext.doOnCoreQueue { core in
				do {
					try self.loginOnServer(core: core, user: user, password: password, domain: typedDomain, server: server)
				} catch {
					Log.error("Telrei sign in failed: \(error)")
					DispatchQueue.main.async {
						self.coreContext.loggingInProgress = false
						ToastViewModel.shared.show("Registration_failed")
					}
				}
			}
		}
	}
	
	/// Telrei: removes every saved password for this extension. Once a server has answered, the SDK can
	/// keep an entry with the realm filled in, and it prefers that one over a newer entry.
	private func forgetSavedPasswords(core: Core, user: String, domain: String) {
		for info in core.authInfoList where (info.username ?? "") == user {
			if (info.domain ?? "").lowercased() == domain || (info.realm ?? "").lowercased() == domain {
				core.removeAuthInfo(info: info)
			}
		}
	}
	
	private func loginOnServer(core: Core, user: String, password: String, domain: String, server: TelreiServerLookup.Server) throws {
		if let defaults = Bundle.main.path(forResource: "assistant_third_party_default_values", ofType: nil) {
			core.loadConfigFromXml(xmlUri: defaults)
		}
		
		// Telrei is encrypted only: TLS for signaling, SRTP for audio
		try core.setMediaencryption(newValue: .SRTP)
		core.mediaEncryptionMandatory = true
		
		let identity = try Factory.Instance.createAddress(addr: "sip:" + user + "@" + domain)
		if core.accountList.contains(where: { $0.params?.identityAddress?.weakEqual(address2: identity) == true }) {
			Log.warn("This extension is already signed in, do not add it again")
			DispatchQueue.main.async {
				self.coreContext.loggingInProgress = false
			}
			return
		}
		
		let accountParams = try core.createAccountParams()
		try accountParams.setIdentityaddress(newValue: identity)
		let serverAddress = try TelreiServerLookup.serverAddress(server)
		try accountParams.setServeraddress(newValue: serverAddress)
		try accountParams.setRoutesaddresses(newValue: [serverAddress])
		accountParams.registerEnabled = true
		
		// Always use the password that was just entered, never one left from an earlier try
		forgetSavedPasswords(core: core, user: user, domain: domain)
		let authInfo = try Factory.Instance.createAuthInfo(
			username: user, userid: "", passwd: password, ha1: "", realm: "", domain: domain
		)
		
		self.mCoreDelegate = CoreDelegateStub(onAccountRegistrationStateChanged: { (core: Core, account: Account, state: RegistrationState, message: String) in
			guard account.params?.identityAddress?.weakEqual(address2: identity) == true else { return }
			Log.info("Sign in state is \(state): \(message)")
			switch state {
			case .Ok:
				core.removeDelegate(delegate: self.mCoreDelegate)
				DispatchQueue.main.async {
					self.passwd = ""
				}
			case .Failed:
				core.removeDelegate(delegate: self.mCoreDelegate)
				core.removeAuthInfo(info: authInfo)
				core.removeAccountWithData(account: account)
				self.forgetSavedPasswords(core: core, user: user, domain: domain)
				if self.coreContext.networkStatusIsConnected {
					DispatchQueue.main.async {
						ToastViewModel.shared.show("Registration_failed")
					}
				}
			default:
				break
			}
		})
		core.addDelegate(delegate: self.mCoreDelegate)
		
		let account = try core.createAccount(params: accountParams)
		core.addAuthInfo(info: authInfo)
		try core.addAccount(account: account)
		core.defaultAccount = account
	}
	
	func unregister() {
		coreContext.doOnCoreQueue { core in
			// Here we will disable the registration of our Account
			if let account = core.defaultAccount {
				
				let params = account.params
				// Returned params object is const, so to make changes we first need to clone it
				let clonedParams = params?.clone()
				
				// Now let's make our changes
				clonedParams?.registerEnabled = false
				
				// And apply them
				account.params = clonedParams
			}
		}
	}
	
	func delete() {
		coreContext.doOnCoreQueue { core in
			// To completely remove an Account
			if let account = core.defaultAccount {
				core.removeAccountWithData(account: account)
				
				// To remove all accounts use
				core.clearAccounts()
				
				// Same for auth info
				core.clearAllAuthInfo()
			}
		}
	}
}
