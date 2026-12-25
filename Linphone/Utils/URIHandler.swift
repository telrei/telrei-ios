/*
 * Copyright (c) 2010-2024 Belledonne Communications SARL.
 *
 * This file is part of linphone-iphone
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

import Foundation
import linphonesw
import Combine
import SwiftUI
import UIKit

class URIHandler {
	
	// Need to cover all Info.plist URL schemes.
	private static let callSchemes = ["sip", "sip-telrei", "telrei-sip", "tel", "callto"]
	private static let secureCallSchemes = ["sips", "sips-telrei", "telrei-sips"]
	private static let sharedExtensionSchemes = ["telrei-message"]
	private static let mentionSchemes = ["telrei-mention"]

	private static var uriHandlerCoreDelegate: CoreDelegateStub?
	
	static func addCoreDelegate() {
		uriHandlerCoreDelegate = CoreDelegateStub(
			onCallStateChanged: { (_: Core, _: Call, state: Call.State, _: String) in
				if state == .Error {
					toast("Failed_uri_handler_call_failed")
					CoreContext.shared.removeCoreDelegateStub(delegate: uriHandlerCoreDelegate!)
				}
				if state == .End {
					CoreContext.shared.removeCoreDelegateStub(delegate: uriHandlerCoreDelegate!)
				}
			})
		CoreContext.shared.addCoreDelegateStub(delegate: uriHandlerCoreDelegate!)
	}
	
	static func handleURL(url: URL) {
		Log.info("[URIHandler] handleURL: \(url)")
		if let scheme = url.scheme {
			if secureCallSchemes.contains(scheme) {
				initiateCall(url: url, withScheme: "sips")
			} else if callSchemes.contains(scheme) {
				initiateCall(url: url, withScheme: "sip")
			} else if sharedExtensionSchemes.contains(scheme) {
				processReceivedFiles(url: url)
			} else if mentionSchemes.contains(scheme) {
				openContact(url: url)
			} else if scheme == SingleSignOnManager.shared.ssoRedirectUri.scheme {
				continueSSO(url: url)
			} else {
				Log.error("[URIHandler] unhandled URL \(url) (check Info.plist)")
			}
		} else {
			Log.error("[URIHandler] invalid scheme for URL \(url)")
		}
	}
	
	private static func initiateCall(url: URL, withScheme newScheme: String) {
		CoreContext.shared.doOnCoreQueue { core in
			if let newSchemeUrl = url.withNewScheme(newScheme),
			   let address = core.interpretUrl(url: newSchemeUrl.absoluteString,
											   applyInternationalPrefix: LinphoneUtils.applyInternationalPrefix(core: core)) {
				// The number itself, never the name in the link: that can say anything
				let shown = address.username ?? address.asStringUriOnly()
				askBeforeCalling(shown) {
					CoreContext.shared.doOnCoreQueue { _ in
						Log.info("[URIHandler] initiating call to address : \(address.asString())")
						addCoreDelegate()
						TelecomManager.shared.doCallWithCore(addr: address, isVideo: false, isConference: false)
					}
				}
			} else {
				Log.error("[URIHandler] unable to call with \(url.resourceSpecifier)")
				toast("Failed_uri_handler_bad_call_address")
			}
		}
	}
	
	/// Telrei: a link on a web page or in a message never calls by itself, the person has to say yes.
	/// The page may still be opening when the link starts the app, so it is tried for a few seconds.
	private static func askBeforeCalling(_ shown: String, triesLeft: Int = 10, call: @escaping () -> Void) {
		DispatchQueue.main.async {
			let window = UIApplication.shared.connectedScenes
				.compactMap { $0 as? UIWindowScene }
				.flatMap { $0.windows }
				.first { $0.isKeyWindow }
			var top = window?.rootViewController
			while let next = top?.presentedViewController { top = next }
			guard let top, !top.isBeingPresented, !top.isBeingDismissed, !(top is UIAlertController) else {
				if triesLeft > 0 {
					DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
						askBeforeCalling(shown, triesLeft: triesLeft - 1, call: call)
					}
				} else {
					Log.warn("[URIHandler] can't ask before calling, the link is ignored")
				}
				return
			}
			let alert = UIAlertController(title: "Call \(shown)?", message: "A link wants to start this call.", preferredStyle: .alert)
			alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
			alert.addAction(UIAlertAction(title: "Call", style: .default) { _ in call() })
			top.present(alert, animated: true)
		}
	}
	
	private static func processReceivedFiles(url: URL) {
		Log.info("[URIHandler] processing received files from URL: \(url.path)")
		
		var urlString = url.path
		if urlString.starts(with: "//") {
			urlString = String(urlString.dropFirst(2))
		}
		
		for urlFile in urlString.components(separatedBy: ",") {
			SharedMainViewModel.shared.fileUrlsToShare.append(urlFile)
		}
		
		SharedMainViewModel.shared.changeIndexView(indexViewInt: 2)
	}
	
	private static func openContact(url: URL) {
		Log.info("[URIHandler] open contact from URL: \(url.resourceSpecifier)")
		
		var urlString = url.resourceSpecifier
		if urlString.starts(with: "//") {
			urlString = String(urlString.dropFirst(2))
		}
		
		print("[URIHandler] urlStringurlString : \(urlString)")
		
		let friendIndex = ContactsManager.shared.avatarListModel.first(
			where: {$0.addresses.contains(where: {$0 == urlString})})
		
		if friendIndex != nil {
			SharedMainViewModel.shared.displayedConversation = nil
			SharedMainViewModel.shared.changeIndexView(indexViewInt: 0)
			withAnimation {
				SharedMainViewModel.shared.displayedFriend = friendIndex
			}
		}
	}
	
	private static func continueSSO(url: URL) {
		if let authorizationFlow = SingleSignOnManager.shared.currentAuthorizationFlow,
		   authorizationFlow.resumeExternalUserAgentFlow(with: url) {
			SingleSignOnManager.shared.currentAuthorizationFlow = nil
		}
	}
	
	private static func toast(_ message: String) {
		DispatchQueue.main.async {
			ToastViewModel.shared.show(message)
		}
	}
}
