/*
 * Copyright (c) 2010-2023 Belledonne Communications SARL.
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

import SwiftUI
import Combine

struct LoginFragment: View {
	
	@ObservedObject private var coreContext = CoreContext.shared
	
	@StateObject private var accountLoginViewModel = AccountLoginViewModel()
	@StateObject private var keyboard = KeyboardResponder()
	
	@State private var isSecured: Bool = true
	
	@FocusState var isNameFocused: Bool
	@FocusState var isPasswordFocused: Bool
	@FocusState var isDomainFocused: Bool
	
	@State private var isShowPopup = false
	
	@State private var linkActive = ""
	
	@State private var isLinkSIPActive = false
	@State private var isLinkREGActive = false
	
	@State var isShowHelpFragment = false
	
	var isShowBack = false
	
	var onBackPressed: (() -> Void)?

	var body: some View {
		NavigationView {
			ZStack {
				SignalBackground(image: "telrei-signal")
				
				GeometryReader { geometry in
					if #available(iOS 16.4, *) {
						ScrollView(.vertical) {
							innerScrollView(geometry: geometry)
						}
						.scrollBounceBehavior(.basedOnSize)
					} else {
						ScrollView(.vertical) {
							innerScrollView(geometry: geometry)
						}
					}
					
					if self.isShowPopup {
						let generalTerms = String(format: "[%@](%@)", String(localized: "assistant_dialog_general_terms_label"), "https://telrei.com")
						let privacyPolicy = String(format: "[%@](%@)", String(localized: "assistant_dialog_privacy_policy_label"), "https://telrei.com/privacy")
						let splitMsg = String(localized: "assistant_dialog_general_terms_and_privacy_policy_message").components(separatedBy: "%@")
						if splitMsg.count == 3 { // We expect form of  STRING %A STRING %@ STRING
							let contentPopup1 = Text(.init(splitMsg[0]))
							let contentPopup2 = Text(.init(generalTerms)).underline()
							let contentPopup3 = Text(.init(splitMsg[1]))
							let contentPopup4 = Text(.init(privacyPolicy)).underline()
							let contentPopup5 = Text(.init(splitMsg[2]))
							PopupView(
								isShowPopup: $isShowPopup,
								title: Text("assistant_dialog_general_terms_and_privacy_policy_title"),
								content: contentPopup1 + contentPopup2 + contentPopup3 + contentPopup4 + contentPopup5,
								titleFirstButton: nil,
								actionFirstButton: {},
								titleSecondButton: Text("dialog_accept"),
								actionSecondButton: { acceptGeneralTerms() },
								titleThirdButton: Text("dialog_deny"),
								actionThirdButton: { self.isShowPopup.toggle() }
							)
							.background(.black.opacity(0.65))
							.onTapGesture {
								self.isShowPopup.toggle()
							}
						} else {  // backup just in case
							PopupView(
								isShowPopup: $isShowPopup,
								title: Text("assistant_dialog_general_terms_and_privacy_policy_title"),
								content: Text(.init(String(format: String(localized: "assistant_dialog_general_terms_and_privacy_policy_message"), generalTerms, privacyPolicy))),
								titleFirstButton: nil,
								actionFirstButton: {},
								titleSecondButton: Text("dialog_accept"),
								actionSecondButton: { acceptGeneralTerms() },
								titleThirdButton: Text("dialog_deny"),
								actionThirdButton: { self.isShowPopup.toggle() }
							)
							.background(.black.opacity(0.65))
							.onTapGesture {
								self.isShowPopup.toggle()
							}
						}
					}
				}
				
				if isShowHelpFragment {
					HelpFragment(
						isShowHelpFragment: $isShowHelpFragment
					)
					.transition(.move(edge: .trailing))
					.zIndex(3)
				}
				
				if coreContext.loggingInProgress {
					PopupLoadingView()
						.background(.black.opacity(0.65))
				}
			}
			.navigationTitle("")
			.navigationBarHidden(true)
			.edgesIgnoringSafeArea(.bottom)
			.edgesIgnoringSafeArea(.horizontal)
		}
		.navigationViewStyle(StackNavigationViewStyle())
	}
	
	private var canSignIn: Bool {
		!accountLoginViewModel.username.isEmpty && !accountLoginViewModel.passwd.isEmpty && !accountLoginViewModel.domain.isEmpty
	}
	
	private func signIn() {
		guard canSignIn else { return }
		isNameFocused = false
		isPasswordFocused = false
		isDomainFocused = false
		coreContext.loggingInProgress = true
		accountLoginViewModel.login()
	}
	
	func innerScrollView(geometry: GeometryProxy) -> some View {
		let isTyping = keyboard.currentHeight > 0
		let isShort = geometry.size.height < 700
		
		return VStack(spacing: 0) {
			HStack {
				if isShowBack {
					Button {
						withAnimation {
							onBackPressed?()
						}
					} label: {
						TelreiRoundIcon(icon: "caret-left")
					}
				}
				
				Spacer()
				
				Button {
					withAnimation {
						isShowHelpFragment = true
					}
				} label: {
					Text("help_title")
						.font(.telreiSemi(15))
						.foregroundStyle(Color(hex: "#C0D1EE"))
						.padding(.horizontal, 6)
						.frame(height: 42)
				}
			}
			.padding(.horizontal, 20)
			.padding(.top, 4)
			
			if !isTyping {
				Spacer(minLength: 0)
			}
			
			VStack(spacing: 0) {
				TelreiLogo(width: isTyping || isShort ? 150 : 232)
				
				if !isTyping {
					Text("telrei_tagline_1")
						.font(.telreiTitle(isShort ? 17 : 20))
						.foregroundStyle(Color.telreiText)
						.padding(.top, isShort ? 8 : 18)
					Text("telrei_tagline_2")
						.font(.telreiTitle(isShort ? 25 : 30))
						.tracking(-0.6)
						.foregroundStyle(LinearGradient.telreiTagline)
						.lineLimit(1)
						.minimumScaleFactor(0.7)
					SignalSweep(width: 262)
				}
			}
			.padding(.horizontal, 20)
			
			VStack(alignment: .leading, spacing: 0) {
				Text("assistant_account_login")
					.font(.telreiSemi(24))
					.foregroundStyle(Color.telreiText)
				
				fieldLabel("telrei_extension")
				TextField("", text: $accountLoginViewModel.username, prompt: Text(verbatim: "201").foregroundColor(Color.gray300))
					.textContentType(.username)
					.keyboardType(.asciiCapable)
					.disableAutocorrection(true)
					.textInputAutocapitalization(.never)
					.submitLabel(.next)
					.focused($isNameFocused)
					.onSubmit { isPasswordFocused = true }
					.telreiField(focused: isNameFocused)
					.accessibilityIdentifier("login_extension")
				
				fieldLabel("password")
				HStack(spacing: 8) {
					Group {
						if isSecured {
							SecureField("", text: $accountLoginViewModel.passwd)
						} else {
							TextField("", text: $accountLoginViewModel.passwd)
								.keyboardType(.asciiCapable)
						}
					}
					.textContentType(.password)
					.disableAutocorrection(true)
					.textInputAutocapitalization(.never)
					.submitLabel(.next)
					.focused($isPasswordFocused)
					.onSubmit { isDomainFocused = true }
					.accessibilityIdentifier("login_password")
					
					Button {
						isSecured.toggle()
					} label: {
						Image(isSecured ? "eye-slash" : "eye")
							.renderingMode(.template)
							.resizable()
							.foregroundStyle(Color.telreiSoft)
							.frame(width: 21, height: 21)
							.frame(width: 34, height: 44)
							.contentShape(Rectangle())
					}
					.accessibilityLabel(Text("telrei_show_password"))
				}
				.telreiField(focused: isPasswordFocused)
				
				fieldLabel("telrei_company_domain")
				TextField("", text: $accountLoginViewModel.domain, prompt: Text(verbatim: "yourcompany.telrei.com").foregroundColor(Color.gray300))
					.keyboardType(.URL)
					.disableAutocorrection(true)
					.textInputAutocapitalization(.never)
					.submitLabel(.go)
					.focused($isDomainFocused)
					.onSubmit { signIn() }
					.telreiField(focused: isDomainFocused)
					.accessibilityIdentifier("login_domain")
				
				Button {
					signIn()
				} label: {
					Text("assistant_account_login")
						.font(.telreiSemi(17))
						.foregroundStyle(Color.telreiText)
						.frame(maxWidth: .infinity)
						.frame(height: 52)
						.background(Capsule().fill(Color.telreiBlue))
						.shadow(color: Color.telreiBlue.opacity(0.35), radius: 13, y: 8)
				}
				.buttonStyle(TelreiPressStyle())
				.disabled(!canSignIn)
				.opacity(canSignIn ? 1 : 0.55)
				.padding(.top, 22)
				.accessibilityIdentifier("login_button")
				
				HStack(spacing: 7) {
					Image("lock-simple")
						.renderingMode(.template)
						.resizable()
						.frame(width: 15, height: 15)
					Text("telrei_every_call_encrypted")
						.font(.telreiBody(13))
				}
				.foregroundStyle(Color.telreiSoft)
				.frame(maxWidth: .infinity)
				.padding(.top, 15)
			}
			.padding(.horizontal, 20)
			.padding(.top, 22)
			.padding(.bottom, 18)
			.telreiGlass()
			.frame(maxWidth: 440)
			.padding(.horizontal, 20)
			.padding(.top, isTyping ? 14 : (isShort ? 14 : 26))
			
			Spacer(minLength: 16)
			if !isTyping {
				Spacer(minLength: 0)
			}
		}
		.frame(maxWidth: .infinity)
		.frame(minHeight: geometry.size.height)
		.padding(.bottom, keyboard.currentHeight)
	}
	
	private func fieldLabel(_ title: LocalizedStringKey) -> some View {
		Text(title)
			.font(.telreiBody(13))
			.foregroundStyle(Color.telreiSoft)
			.padding(.top, 14)
			.padding(.bottom, 6)
	}
	
	func acceptGeneralTerms() {
		SharedMainViewModel.shared.changeGeneralTerms()
		self.isShowPopup.toggle()
		switch linkActive {
		case "SIP":
			self.isLinkSIPActive = true
		case "REG":
			self.isLinkREGActive = true
		default:
			print("Link Not Active")
		}
	}
}

#Preview {
	LoginFragment()
}
